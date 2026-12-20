extends Node
## Online co-op (COOP_PLAN.md step 3, 2026-12-19). Autoload "Net".
##
## One player hosts; up to 3 more join by the host's address. The host's game is the real one:
## it runs the enemies, rounds, damage, drops and every hero's attacks and stats. A joined
## player's game builds the same map from the host's seed, moves its own hero (so movement
## feels instant) and shows everything else as the host reports it.
##
## This node only connects and carries messages. What they mean is in net_world.gd (one per
## run, a child of main). It names no game classes on purpose: autoloads are compiled before
## the game's own scripts can see them.
##
## Traffic:
##   host -> each joined player, ~15 a second: a snapshot (round, clock, heroes, enemies, drops)
##   joined player -> host, ~20 a second: their hero's position and pose
##   both ways, as they happen: banners, sounds, effects, shots, upgrade cards, button presses
##
## Testing on one PC: run two copies, one with  -- --host  and one with  -- --join=127.0.0.1
## (add --bind=127.0.0.1 to the host to keep it off the network).

signal status_changed(text: String)

const PORT := 7000
const MAX_PLAYERS := 4
const SNAP_EVERY := 1.0 / 15.0

enum Mode { OFF, HOST, CLIENT }
var mode := Mode.OFF
var status := ""                 # last message for the title screen ("Hosting on ...", "Can't reach ...")
var welcome: Dictionary = {}     # joined player: what the host sent (seed, map look, slot) for the next load
var ready_peers: Dictionary = {} # host: peer id -> true once their game has built the map and made a hero
var quiet := false               # true while a joined game replays a change the host already showed (no double sounds)
var _snap_t := 0.0

func is_host() -> bool:
	return mode == Mode.HOST

func is_client() -> bool:
	return mode == Mode.CLIENT

func online() -> bool:
	return mode != Mode.OFF

func my_id() -> int:
	return multiplayer.get_unique_id() if online() else 1

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(_on_failed)
	multiplayer.server_disconnected.connect(_on_server_gone)
	# command line (after Godot's own arguments and a "--"): --host, --join=ADDR, --port=N, --bind=IP
	var port := PORT
	var bind := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--port="):
			port = a.trim_prefix("--port=").to_int()
		elif a.begins_with("--bind="):
			bind = a.trim_prefix("--bind=")
	for a in OS.get_cmdline_user_args():
		if a == "--host":
			host(port, bind)
			Engine.set_meta("skip_title", true)
		elif a.begins_with("--join="):
			join(a.trim_prefix("--join="), port)

func _set_status(text: String) -> void:
	status = text
	status_changed.emit(text)
	print("net: ", text)

# ---------------- Hosting and joining ----------------
func host(port: int = PORT, bind: String = "") -> bool:
	leave()
	var peer := ENetMultiplayerPeer.new()
	if bind != "":
		peer.set_bind_ip(bind)
	var err := peer.create_server(port, MAX_PLAYERS - 1)
	if err != OK:
		_set_status("Couldn't host on port %d (is another game using it?)" % port)
		return false
	multiplayer.multiplayer_peer = peer
	mode = Mode.HOST
	ready_peers.clear()
	_set_status("Hosting on port %d. Friends join with your address: %s" % [port, ", ".join(local_addresses())])
	return true

func join(address: String, port: int = PORT) -> bool:
	leave()
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(address.strip_edges(), port)
	if err != OK:
		_set_status("Couldn't start joining %s" % address)
		return false
	multiplayer.multiplayer_peer = peer
	mode = Mode.CLIENT
	_set_status("Joining %s:%d ..." % [address, port])
	return true

## Stop hosting or leave the host's game
func leave() -> void:
	if mode == Mode.OFF:
		return
	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	mode = Mode.OFF
	ready_peers.clear()
	welcome = {}

## This computer's addresses on the local network (to tell friends; over the internet they
## need your public address and port 7000 (UDP) forwarded on your router)
func local_addresses() -> Array:
	var out := []
	for a in IP.get_local_addresses():
		if a.count(".") == 3 and not a.begins_with("127.") and not a.begins_with("169.254."):
			out.append(a)
	return out if not out.is_empty() else ["127.0.0.1"]

func _world():
	var s := get_tree().current_scene
	return s.get("net_world") if s != null else null

func _on_peer_connected(id: int) -> void:
	if is_host():
		send_welcome(id)

func _on_peer_disconnected(id: int) -> void:
	if is_host():
		ready_peers.erase(id)
		var w = _world()
		if w != null:
			w.peer_left(id)

func _on_connected() -> void:
	_set_status("Connected. Loading the host's map ...")

func _on_failed() -> void:
	_set_status("Couldn't reach the host. Check the address, and that port %d (UDP) is open on their side." % PORT)
	leave()

func _on_server_gone() -> void:
	leave()
	_set_status("The host left the game.")
	Engine.set_meta("skip_title", false)
	get_tree().paused = false
	Engine.time_scale = 1.0
	get_tree().reload_current_scene.call_deferred()

# ---------------- Joining a run ----------------
## Host: tell a player (or everyone, after a restart) which map to build
func send_welcome(id: int) -> void:
	var s := get_tree().current_scene
	if s == null or not s.has_method("net_welcome_data"):
		return
	ready_peers.erase(id)
	_welcome.rpc_id(id, s.net_welcome_data(id))

@rpc("authority", "call_remote", "reliable")
func _welcome(data: Dictionary) -> void:
	welcome = data
	Engine.set_meta("skip_title", true)
	Engine.set_meta("dungeon_theme", data["theme"])
	Engine.set_meta("map_offset", data["map_offset"])
	get_tree().paused = false
	Engine.time_scale = 1.0
	get_tree().reload_current_scene.call_deferred()

## Joined player: the map is built and our hero exists; ask the host for a hero of our own there
func client_loaded(hero_id: String, meta_levels: Dictionary) -> void:
	_client_ready.rpc_id(1, hero_id, meta_levels)

@rpc("any_peer", "call_remote", "reliable")
func _client_ready(hero_id: String, meta_levels: Dictionary) -> void:
	var id := multiplayer.get_remote_sender_id()
	var w = _world()
	if is_host() and w != null:
		ready_peers[id] = true   # (first, so messages about their new hero reach them)
		w.add_remote_hero(id, hero_id, meta_levels)

# ---------------- Snapshots and hero states ----------------
func _physics_process(delta: float) -> void:
	if not is_host() or ready_peers.is_empty():
		return
	_snap_t -= delta
	if _snap_t > 0.0:
		return
	_snap_t = SNAP_EVERY
	var w = _world()
	if w == null:
		return
	for id in ready_peers:
		_snap.rpc_id(id, w.build_snapshot(id))

@rpc("authority", "call_remote", "unreliable_ordered", 1)
func _snap(data: Array) -> void:
	var w = _world()
	if w != null:
		w.apply_snapshot(data)

func send_hero_state(data: Array) -> void:
	_hero_state.rpc_id(1, data)

@rpc("any_peer", "call_remote", "unreliable_ordered", 2)
func _hero_state(data: Array) -> void:
	var w = _world()
	if is_host() and w != null and ready_peers.has(multiplayer.get_remote_sender_id()):
		w.remote_hero_state(multiplayer.get_remote_sender_id(), data)

# ---------------- Events, host -> joined players ----------------
## Send an event to every joined player (or one), for net_world.gd's on_event()
func event_all(kind: String, args: Array = [], reliable: bool = true) -> void:
	if not is_host():
		return
	for id in ready_peers:
		event_to(id, kind, args, reliable)

func event_to(id: int, kind: String, args: Array = [], reliable: bool = true) -> void:
	if not is_host() or not ready_peers.has(id):
		return
	if reliable:
		_event.rpc_id(id, kind, args)
	else:
		_event_fast.rpc_id(id, kind, args)

func event_others(skip_id: int, kind: String, args: Array = [], reliable: bool = true) -> void:
	for id in ready_peers:
		if id != skip_id:
			event_to(id, kind, args, reliable)

@rpc("authority", "call_remote", "reliable")
func _event(kind: String, args: Array) -> void:
	_on_event(kind, args)

@rpc("authority", "call_remote", "unreliable", 3)
func _event_fast(kind: String, args: Array) -> void:
	_on_event(kind, args)

func _on_event(kind: String, args: Array) -> void:
	var w = _world()
	if w != null:
		w.on_event(kind, args)

## Effects and sounds the host makes, shown on joined players' screens too (fx.gd, sfx.gd)
func fx_all(fx_name: String, args: Array) -> void:
	if quiet:
		return
	if is_host() and not ready_peers.is_empty():
		event_all("fx", [fx_name, args], false)

func sound_all(sound: String, db: float, pitch: float) -> void:
	if is_host() and not ready_peers.is_empty():
		event_all("sound", [sound, db, pitch], false)

# ---------------- Requests, joined player -> host ----------------
## A button press or choice on a joined player's screen: interact, ability, pick, buy...
func request(kind: String, args: Array = []) -> void:
	if is_client():
		_request.rpc_id(1, kind, args)

@rpc("any_peer", "call_remote", "reliable")
func _request(kind: String, args: Array) -> void:
	var id := multiplayer.get_remote_sender_id()
	var w = _world()
	if is_host() and w != null and ready_peers.has(id):
		w.on_request(id, kind, args)
