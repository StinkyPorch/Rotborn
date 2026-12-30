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
##
## UPnP (2026-12-19): when you host, the game asks your router to open the port for it
## (on a background thread, it takes a second or two) and shows your public address for
## friends over the internet. The port is closed again when you stop hosting or quit. If the
## router has UPnP switched off, the status says so: forward the port by hand, or use a
## virtual LAN (Tailscale, ZeroTier) or a tunnel (playit.gg). Add --no-upnp to skip it.

signal status_changed(text: String)
signal lobby_changed   # the lobby's player list or ready states changed (menus.gd redraws it)

const PORT := 7000
const MAX_PLAYERS := 4
const SNAP_EVERY := 1.0 / 15.0
const SPARE_SEATS := 2          # connections past MAX_PLAYERS, only to tell them the game is full
# How long a player who has gone quiet is waited for (ms). A slow or busy PC freezes while it
# builds the map, and with ENet's own limits a long freeze got it thrown out on joining ("The
# host left the game").
const PATIENCE_MIN := 30000
const PATIENCE_MAX := 60000
const ANSWER_WAIT := 30.0       # joined, but not a word from the host for this long: give up

enum Mode { OFF, HOST, CLIENT }
var mode := Mode.OFF
var status := ""                 # last message for the title screen ("Hosting on ...", "Can't reach ...")
var news := false                # a run ended under us: the title screen opens on Play together, where status says why
var welcome: Dictionary = {}     # joined player: what the host sent (seed, map look, slot) for the next load
var ready_peers: Dictionary = {} # host: peer id -> true once their game has built the map and made a hero
var quiet := false               # true while a joined game replays a change the host already showed (no double sounds)
var public_address := ""         # host: the router's internet address, when UPnP found it
var _snap_t := 0.0
var _host_port := 0
var _lan_text := ""
var finding_address := false     # host: still asking the router (the lobby shows "Finding your address")
var _seated: Dictionary = {}     # host: peer id -> true for everyone let in (in the lobby or the run)
var _answer_t := 0.0             # joined: seconds left for the host's first answer (0: it came)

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
		if a == "--no-upnp":
			use_upnp = false
		elif a.begins_with("--port="):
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
	if text != "":
		print("net: ", text)

# ---------------- Hosting and joining ----------------
func host(port: int = PORT, bind: String = "") -> bool:
	leave()
	var peer := ENetMultiplayerPeer.new()
	if bind != "":
		peer.set_bind_ip(bind)
	var err := peer.create_server(port, MAX_PLAYERS - 1 + SPARE_SEATS)
	if err != OK:
		_set_status("Couldn't host. Is another game already hosting on this PC?")
		return false
	multiplayer.multiplayer_peer = peer
	mode = Mode.HOST
	ready_peers.clear()
	_host_port = port
	public_address = ""
	online_note = ""
	_lan_text = "On your network: %s" % ", ".join(local_addresses())
	finding_address = use_upnp and not bind.begins_with("127.")
	# (2026-12-22: no port numbers in the messages any more; README.md has them)
	if finding_address:
		_set_status("Getting ready for friends online...\n" + _lan_text)
		_upnp_open(port)
	else:
		_set_status(_lan_text)
	return true

## address: an IP or a name, with its own port if it has one ("name.gl.at.ply.gg:51234", as
## playit.gg gives out)
func join(address: String, port: int = PORT) -> bool:
	leave()
	address = address.strip_edges()
	var at := address
	if at.count(":") == 1:   # (more than one: an IPv6 address)
		port = at.get_slice(":", 1).to_int()
		at = at.get_slice(":", 0)
	var peer := ENetMultiplayerPeer.new()
	if at == "" or port < 1 or port > 65535 or peer.create_client(at, port) != OK:
		_set_status("Couldn't find %s. Check the address for typos." % address)
		return false
	multiplayer.multiplayer_peer = peer
	mode = Mode.CLIENT
	_set_status("Joining %s ..." % address)
	return true

## Stop hosting or leave the host's game
func leave() -> void:
	in_lobby = false
	lobby.clear()
	lobby_changed.emit()
	if status != "":   # (what it said was about the game we're leaving)
		_set_status("")
	if mode == Mode.OFF:
		return
	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	if mode == Mode.HOST:
		_upnp_close()
	mode = Mode.OFF
	ready_peers.clear()
	_seated.clear()
	_answer_t = 0.0
	welcome = {}

# ---------------- UPnP: the router opens the port by itself ----------------
var use_upnp := true
var _upnp: UPNP              # the router we opened a port on (to close it again)
var _upnp_port := 0          # the port it has open for us, 0 for none
var _upnp_thread: Thread
var _upnp_try := 0           # bumps on each attempt, so a late answer for an old one is ignored

func _upnp_open(port: int) -> void:
	_upnp_try += 1
	if _upnp_thread != null:
		_upnp_thread.wait_to_finish()   # (an earlier attempt still asking: let it finish first)
	_upnp_thread = Thread.new()
	_upnp_thread.start(_upnp_work.bind(port, _upnp_try))

## Background thread: find the router, ask for the port, ask for our public address
func _upnp_work(port: int, attempt: int) -> void:
	var u := UPNP.new()
	var err := u.discover(2000, 2, "InternetGatewayDevice")
	var gw := u.get_gateway()
	if err != UPNP.UPNP_RESULT_SUCCESS or gw == null or not gw.is_valid_gateway():
		_upnp_done.call_deferred(attempt, null, port, false, "")
		return
	var ok := u.add_port_mapping(port, port, "Rotborn", "UDP", 0) == UPNP.UPNP_RESULT_SUCCESS
	_upnp_done.call_deferred(attempt, u, port, ok, u.query_external_address() if ok else "")

func _upnp_done(attempt: int, u: UPNP, port: int, ok: bool, address: String) -> void:
	if _upnp_thread != null:
		_upnp_thread.wait_to_finish()
		_upnp_thread = null
	if attempt != _upnp_try or mode != Mode.HOST or port != _host_port:
		if ok:   # we stopped hosting while it was still asking: give the port back
			u.delete_port_mapping(port, "UDP")
		return
	finding_address = false
	if not ok:
		online_note = "Your router didn't let friends in from the internet. Turn on UPnP on it, or use Tailscale."
		_set_status(online_note + "\n" + _lan_text)
		return
	_upnp = u
	_upnp_port = port
	public_address = address
	var text := "Friends on the internet join with: %s\n%s" % [address, _lan_text]
	if _shared_address(address):
		public_address = ""   # (no use to friends)
		online_note = "Your internet provider shares your address, so friends online need Tailscale or playit.gg to join."
		text = online_note + "\n" + _lan_text
	_set_status(text)

## Close the port we opened (quick: the router is already known)
func _upnp_close() -> void:
	_upnp_try += 1   # an attempt still running closes its own port when it finishes
	if _upnp != null and _upnp_port != 0:
		_upnp.delete_port_mapping(_upnp_port, "UDP")
	_upnp = null
	_upnp_port = 0
	public_address = ""

## True for an address the router got from a provider that shares it between customers
## (100.64.0.0/10), or a private one (a second router in between): forwarding can't work there
func _shared_address(a: String) -> bool:
	var p := a.split(".")
	if p.size() != 4:
		return false
	var b0 := p[0].to_int()
	var b1 := p[1].to_int()
	return (b0 == 100 and b1 >= 64 and b1 <= 127) or b0 == 10 or (b0 == 192 and b1 == 168) or (b0 == 172 and b1 >= 16 and b1 <= 31)

func _exit_tree() -> void:   # quitting the game: don't leave the port open on the router
	if _upnp_thread != null:
		_upnp_thread.wait_to_finish()
		_upnp_thread = null
	if mode == Mode.HOST:
		_upnp_close()

var online_note := ""   # host: why friends on the internet can't get in ("" = they can, or still asking)

## Host: the one address to give friends: the public one if the router let us through,
## otherwise this PC's address on the home network
func share_address() -> String:
	if public_address != "":
		return public_address
	var all := local_addresses()
	for start in ["192.168.", "10."]:   # (home networks before virtual ones)
		for a in all:
			if str(a).begins_with(start):
				return str(a)
	return str(all[0])

## This computer's addresses on the local network (to tell friends; over the internet they
## need your public address, and port 7000 (UDP) open: UPnP above, or forwarded by hand)
func local_addresses() -> Array:
	var out := []
	for a in IP.get_local_addresses():
		if a.count(".") == 3 and not a.begins_with("127.") and not a.begins_with("169.254."):
			out.append(a)
	return out if not out.is_empty() else ["127.0.0.1"]

func _world():
	var s := get_tree().current_scene
	return s.get("net_world") if s != null else null

func _on_peer_connected(id: int) -> void:   # (the joined player says hello first: see _hello below)
	if is_host():
		_be_patient(id)

func _be_patient(id: int) -> void:
	var peer := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	var link := peer.get_peer(id) if peer != null else null
	if link != null:
		link.set_timeout(32, PATIENCE_MIN, PATIENCE_MAX)   # (32: ENet's own number of tries)
		_measure(id, true)

## Building the map freezes a game for seconds. Measured across that, the line looked seconds slow, and a
## lost message was only sent again after that long: the omens or the rot came up to 9 s late. So measure
## often, but never while either side is loading (2026-12-23).
func _measure(id: int, on: bool) -> void:
	var peer := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	var link := peer.get_peer(id) if peer != null else null
	if link != null:
		link.ping_interval(20 if on else 60000)

## The run is over: everyone loads the next one soon (main.gd)
func rest() -> void:
	for id in ready_peers:
		_measure(id, false)
	if is_client():
		_measure(1, false)

func _on_peer_disconnected(id: int) -> void:
	if is_host():
		_seated.erase(id)
		if lobby.erase(id):
			_send_lobby()
		ready_peers.erase(id)
		var w = _world()
		if w != null:
			w.peer_left(id)

func _on_connected() -> void:
	_be_patient(1)
	_answer_t = ANSWER_WAIT
	_set_status("Connected. Waiting for the host ...")
	_hello.rpc_id(1, my_name(), my_hero(), my_version())

func my_version() -> String:
	return str(ProjectSettings.get_setting("application/config/version", "dev"))

func _process(delta: float) -> void:
	if _answer_t > 0.0 and is_client():
		_answer_t -= delta
		if _answer_t <= 0.0:   # (too different a version can't even read our hello)
			leave()
			_set_status("The host didn't answer. Check that you both have the same version of the game.")

# ---------------- Lobby (2026-12-20) ----------------
# Hosting from the title screen opens a lobby instead of starting the run: friends who join
# show up in a list with their name and hero, mark themselves ready, and the host presses
# Start. Only then does everyone load the host's map. Once the run has started, players who
# join later still drop straight in (as before). Hosting with --host on the command line
# skips the lobby.
var in_lobby := false        # host: waiting in the lobby; joined player: in the host's lobby
var lobby: Dictionary = {}   # peer id -> {"name", "hero", "ready"} (the host's copy is the real one)

const SAFE_CFG := preload("res://safe_cfg.gd")
## This player's name, as the lobby shows it (saved in user://player.cfg)
func my_name() -> String:
	var c := SAFE_CFG.load_file("user://player.cfg")
	var n := str(c.get_value("player", "name", "")).strip_edges()
	return n if n != "" else "Player"

func set_my_name(n: String) -> void:
	n = n.strip_edges().left(16)
	var c := SAFE_CFG.load_file("user://player.cfg")
	c.set_value("player", "name", n)
	SAFE_CFG.save_file(c, "user://player.cfg")
	lobby_update_me()

func my_hero() -> String:
	var s := get_tree().current_scene
	return str(s.call("lobby_hero_id")) if s != null and s.has_method("lobby_hero_id") else ""

## Host: open the lobby (after host() succeeded)
func open_lobby() -> void:
	if not is_host():
		return
	in_lobby = true
	lobby = {1: {"name": my_name(), "hero": my_hero(), "ready": true}}
	_send_lobby()

## True when every joined player has pressed Ready (the host is always ready)
func lobby_all_ready() -> bool:
	for id in lobby:
		if not lobby[id]["ready"]:
			return false
	return true

## Host: leave the lobby and send everyone into the run (main.gd builds it; see menus.gd)
func start_lobby_game() -> void:
	if not is_host() or not in_lobby:
		return
	in_lobby = false   # (main.start_net() made net_world, whose start() welcomes every connected player)
	lobby.clear()
	lobby_changed.emit()

## Joined player: press Ready (or not); either side: my hero or name changed
func lobby_set_ready(on: bool) -> void:
	if is_client() and in_lobby:
		_lobby_update.rpc_id(1, my_name(), my_hero(), on)

func lobby_update_me() -> void:
	if not in_lobby:
		return
	if is_host():
		lobby[1] = {"name": my_name(), "hero": my_hero(), "ready": true}
		_send_lobby()
	elif is_client():
		var me: Dictionary = lobby.get(my_id(), {})
		_lobby_update.rpc_id(1, my_name(), my_hero(), bool(me.get("ready", false)))

func _send_lobby() -> void:
	lobby_changed.emit()
	if not is_host() or not in_lobby:
		return
	for id in lobby:
		if id != 1:
			_lobby_state.rpc_id(id, lobby)

## Joined player -> host, right after connecting: who I am. In the lobby they're added to the
## list; once the run has started they drop straight in.
@rpc("any_peer", "call_remote", "reliable")
func _hello(pname: String, hero: String, version: String) -> void:
	if not is_host():
		return
	var id := multiplayer.get_remote_sender_id()
	var mine := my_version()
	if version != mine and version != "dev" and mine != "dev":   # ("dev": run from the editor, which may be testing with a release)
		_turn_away(id, "The host has version %s of the game and you have %s. You both need the same one." % [mine, version])
		return
	var w = _world()
	if w != null and not in_lobby:   # back after a crash or a dead line: the old connection still had the seat ("That game is full")
		w._free_ghost(id, hero, pname.strip_edges().left(16))
	if not _seated.has(id) and _seated.size() >= MAX_PLAYERS - 1:
		_turn_away(id, "That game is full (%d players)." % MAX_PLAYERS)
		return
	_seated[id] = true
	if in_lobby:
		lobby[id] = {"name": pname.strip_edges().left(16), "hero": hero, "ready": false}
		_send_lobby()
	else:
		send_welcome(id)

## Host: tell someone why they can't come in. Their game leaves when it hears; if it doesn't, it's dropped.
func _turn_away(id: int, why: String) -> void:
	_refused.rpc_id(id, why)
	await get_tree().create_timer(3.0).timeout
	if is_host() and id in multiplayer.get_peers() and not _seated.has(id):
		multiplayer.multiplayer_peer.disconnect_peer(id)

@rpc("authority", "call_remote", "reliable")
func _refused(why: String) -> void:
	await get_tree().process_frame   # (not in the middle of reading the host's messages)
	leave()
	_set_status(why)

## Host: everyone let in, loaded or not (net_world.gd start)
func seated() -> Array:
	return _seated.keys()

@rpc("any_peer", "call_remote", "reliable")
func _lobby_update(pname: String, hero: String, ready_on: bool) -> void:
	var id := multiplayer.get_remote_sender_id()
	if is_host() and in_lobby and lobby.has(id):
		lobby[id] = {"name": pname.strip_edges().left(16), "hero": hero, "ready": ready_on}
		_send_lobby()

@rpc("authority", "call_remote", "reliable")
func _lobby_state(state: Dictionary) -> void:
	var first := not in_lobby
	_answer_t = 0.0
	in_lobby = true
	lobby = state
	if first:
		_set_status("In the host's lobby. Press Ready up when you are.")
	lobby_changed.emit()

func _on_failed() -> void:
	leave()
	_set_status("Couldn't reach the host. Check the address, and that their game is still open.")

func _on_server_gone() -> void:
	var in_run := not welcome.is_empty()
	var s := get_tree().current_scene
	if in_run and s != null and s.has_method("quit_payout"):   # (your spores and your run count, as if you had left yourself)
		s.call("quit_payout")
	leave()
	_set_status("The host left the game.")
	if not in_run:   # (from the lobby: still on our own title screen, nothing to load again)
		return
	news = true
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
	_measure(id, false)
	_welcome.rpc_id(id, s.net_welcome_data(id))

@rpc("authority", "call_remote", "reliable")
func _welcome(data: Dictionary) -> void:
	welcome = data
	_answer_t = 0.0
	in_lobby = false   # (the host pressed Start, or the run had already begun)
	lobby.clear()
	_measure(1, false)
	await get_tree().create_timer(0.3).timeout   # (our answers get out before the freeze)
	if not is_client():
		return
	Engine.set_meta("skip_title", true)
	get_tree().paused = false
	Engine.time_scale = 1.0
	get_tree().reload_current_scene.call_deferred()

## Joined player: the map is built and our hero exists; ask the host for a hero of our own there
func client_loaded(hero_id: String, meta_levels: Dictionary, pname: String) -> void:
	_measure(1, true)
	_client_ready.rpc_id(1, hero_id, meta_levels, pname)

@rpc("any_peer", "call_remote", "reliable")
func _client_ready(hero_id: String, meta_levels: Dictionary, pname: String) -> void:
	var id := multiplayer.get_remote_sender_id()
	var w = _world()
	if is_host() and w != null and _seated.has(id) and not ready_peers.has(id):   # (once per welcome)
		_measure(id, true)
		ready_peers[id] = true   # (first, so messages about their new hero reach them)
		w.add_remote_hero(id, hero_id, meta_levels, pname.strip_edges().left(16))

# ---------------- Snapshots and hero states ----------------
func _physics_process(delta: float) -> void:
	if not is_host() or ready_peers.is_empty():
		_fast.clear()
		return
	_send_fast()
	_snap_t -= delta
	if _snap_t > 0.0:
		return
	_snap_t = SNAP_EVERY
	var w = _world()
	if w == null:
		return
	for part in [w.build_snapshot()] + w.enemy_parts():   # (a big swarm goes in parts that each fit a packet)
		var raw := var_to_bytes(part)
		var packed := raw.compress(FileAccess.COMPRESSION_ZSTD)   # (about half the size with a big crowd)
		for id in ready_peers:
			_snap.rpc_id(id, raw.size(), packed)

@rpc("authority", "call_remote", "unreliable_ordered", 1)
func _snap(raw_size: int, packed: PackedByteArray) -> void:
	var w = _world()
	if w == null:
		return
	var data = bytes_to_var(packed.decompress(raw_size, FileAccess.COMPRESSION_ZSTD))
	if data is Array:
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
		if not _fast.has(id):
			_fast[id] = []
		_fast[id].append([kind, args])

## Effects, sounds and shots wait for the next physics tick and go out a handful to a packet
## (a big fight made hundreds of tiny packets a second)
const FAST_PER_PACKET := 8
var _fast := {}   # peer id -> [[kind, args], ...]
func _send_fast() -> void:
	for id in _fast:
		var list: Array = _fast[id]
		if ready_peers.has(id):
			for i in range(0, list.size(), FAST_PER_PACKET):
				_events_fast.rpc_id(id, list.slice(i, i + FAST_PER_PACKET))
	_fast.clear()

func event_others(skip_id: int, kind: String, args: Array = [], reliable: bool = true) -> void:
	for id in ready_peers:
		if id != skip_id:
			event_to(id, kind, args, reliable)

@rpc("authority", "call_remote", "reliable")
func _event(kind: String, args: Array) -> void:
	_on_event(kind, args)

@rpc("authority", "call_remote", "unreliable", 3)
func _events_fast(list: Array) -> void:
	for e in list:
		_on_event(e[0], e[1])

func _on_event(kind: String, args: Array) -> void:
	var w = _world()
	if w != null:
		w.on_event(kind, args)

## Effects and sounds the host makes, shown on joined players' screens too (fx.gd, sfx.gd)
func fx_all(fx_name: String, args: Array) -> void:
	if quiet:
		return
	if is_host() and not ready_peers.is_empty():
		event_all("fx", [fx_name, args], fx_name == "warn")   # (a boss's warning circle must not get lost: it stays for seconds and hurts)

func sound_all(sound: String, db: float, pitch: float, at := Vector3.INF) -> void:
	if is_host() and not ready_peers.is_empty():
		event_all("sound", [sound, db, pitch] if at == Vector3.INF else [sound, db, pitch, at], false)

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
