extends Node
## Extra features (2026-12-22): these started as prototypes and are now part of the game, all ON.
## The testing panel (F1 > Extra features) switches them; a debug launch can pick just some:
##   -- --proto=look1,heart   (only those)      -- --proto=none   (all off, the old look)
##
##   look1..look3  three other ways to light the maps
##   heart         Rot Hearts: hold a circle somewhere on the map during a round, or the horde speeds up
##   shrine        Cursed shrine between rounds: stand in it to make the next round nastier, for a relic
##   evolve        Evolutions: two certain upgrades together unlock a new power
##   intro         Boss entrance: the game stops, the camera goes to the boss, its name (boss_intro.gd)
##   lastkill      The last kill of a round plays in slow motion
##
## Online the host runs all of it and tells joined players what to show ("extra" events,
## on_net below). The slow motion is for playing alone only.
## Loaded by path from main.gd (no class_name, like dev_tools.gd).

const IDS := ["heart", "shrine", "evolve", "intro", "lastkill"]
const LOOKS := ["Current look", "1  Deep glow", "2  Storybook", "3  Ink and ember"]

var main: Node

# kept across restarts, like the test run setup
static func on(id: String) -> bool:
	return bool((Engine.get_meta("protos", {}) as Dictionary).get(id, true))

static func set_on(id: String, v: bool) -> void:
	var d: Dictionary = Engine.get_meta("protos", {})
	d[id] = v
	Engine.set_meta("protos", d)

static func look() -> int:
	return int((Engine.get_meta("protos", {}) as Dictionary).get("look", 1))

static func set_look(i: int) -> void:
	var d: Dictionary = Engine.get_meta("protos", {})
	d["look"] = clampi(i, 0, LOOKS.size() - 1)
	Engine.set_meta("protos", d)

func _ready() -> void:
	process_priority = 100   # after scenery and weather have set the light for this frame
	if not OS.is_debug_build() or Engine.has_meta("protos"):
		return
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--proto="):
			set_look(0)   # (naming some switches the rest off)
			for id in IDS:
				set_on(id, false)
			for id in a.trim_prefix("--proto=").split(","):
				if id.begins_with("look"):
					set_look(id.trim_prefix("look").to_int())
				elif id in IDS:
					set_on(id, true)

func _exit_tree() -> void:
	if _slow:
		Engine.time_scale = 1.0

## Host: show something on the joined players' screens
func _tell(what: String, args: Array, reliable := true) -> void:
	if Net.is_host():
		Net.event_all("extra", [what, args], reliable)

func _shake_all(amount: float) -> void:
	for p in main.players:
		if is_instance_valid(p):
			p.add_trauma(amount)

## Joined: the host says what is on the map and how far along it is
func on_net(what: String, a: Array) -> void:
	match what:
		"heart":
			_build_heart(a[0], a[1], a[3])
			_hearts[-1]["t"] = a[2]
		"heart_t":
			for H in _hearts:
				if H["id"] == a[0]:
					H["t"] = a[1]
					H["held"] = a[2]
		"heart_end":
			_clear_heart(a[0])
		"shrine":
			_drop_shrine()
			_build_shrine(a[0])
		"shrine_t":
			_shrine_t = a[0]
		"shrine_end":
			_drop_shrine()
		"evo":   # your upgrades so far, and what they turned into
			set_state(main.player, a[0])
		"board":   # a teammate's, for the Tab board
			_boards[a[0]] = a[1]
		"slain":   # what took you down
			main.player.slain_by = a[0]

## Host: someone just came in: what is standing on the map now
func catch_up(id: int) -> void:
	for H in _hearts:
		Net.event_to(id, "extra", ["heart", [H["id"], H["node"].global_position, H["t"], H["secs"]]])
	if _shrine != null:
		Net.event_to(id, "extra", ["shrine", [_shrine.global_position]])
	for p in main.players:
		if is_instance_valid(p) and p.net_peer == id:
			tell_board(p)   # (rejoining: the others see their upgrades again too)
		elif is_instance_valid(p):
			Net.event_to(id, "extra", ["board", [p.net_peer, state(p)]])

var _tell_t := 0.0

var _was_active := false
func _process(delta: float) -> void:
	if main == null or main.player == null or main.scenery == null:
		return
	_tick_look()
	if Net.is_client():
		_show_heart(delta)
		_show_shrine()
		return
	if main.game_over:
		return
	_tell_t -= delta
	if _tell_t <= 0.0:   # a few times a second: how full the circles are
		_tell_t = 0.15
		for H in _hearts:
			_tell("heart_t", [H["id"], H["t"], H["held"]], false)
		if _shrine != null:
			_tell("shrine_t", [_shrine_t], false)
	var active: bool = main.round_active
	if active and not _was_active:
		_round_started()
	elif _was_active and not active:
		_round_cleared()
	_was_active = active
	if on("heart"):
		_tick_heart(delta)
	if on("shrine"):
		_tick_shrine(delta)
	if on("evolve"):
		_tick_evolved(delta)

# ---------------- Looks ----------------
# Numbers multiply what the map asks for, so day, night and weather still work.
#   fog: distance fog, vol: the hazy light shafts, amb / key: soft and direct light,
#   shade / lift: colours pushed into the dark and light parts of the picture
const LOOK := [
	{},
	{"fog": 0.55, "vol": 0.3, "amb": 0.62, "key": 1.1, "glow": 1.5, "sat": 1.22, "con": 1.12, "exp": 1.05, "lights": 1.6},
	{"fog": 0.4, "vol": 0.35, "amb": 1.35, "key": 1.5, "glow": 0.9, "sat": 1.28, "con": 1.04, "exp": 1.08, "lights": 1.1},
	{"fog": 1.0, "vol": 0.55, "amb": 0.8, "key": 1.7, "glow": 1.2, "sat": 1.1, "con": 1.26, "exp": 1.12, "lights": 1.35},
]
# fog colour for each look (null = the map's own), and the tint of the light shafts
const LOOK_FOG := [null, Color(0.03, 0.09, 0.13), Color(0.16, 0.2, 0.2), Color(0.09, 0.04, 0.13)]
const LOOK_HAZE := [null, Color(0.55, 0.86, 0.95), Color(0.9, 0.97, 0.95), Color(0.8, 0.62, 1.0)]
# Night light (2026-12-22, raised when the Gloweye spores went): soft light x this, and the
# direct light x NIGHT_KEY (0.75 and 0.2, then 1.1 and 0.5: still black away from the lights)
const NIGHT_AMB := 3.4
const NIGHT_KEY := 1.6
var _look_was := 0
var _look_age := 0
var _look_day := -1.0
var _look_dark := false
var _look_sc: Node = null
func _tick_look() -> void:
	var sc = main.scenery
	var i := look()
	if i == 0:
		if _look_was != 0:   # put the map's own look back
			_look_was = 0
			var T: Dictionary = sc.T
			sc.look_fog = null
			sc.look_haze = null
			sc.env.adjustment_saturation = T.get("saturation", 1.1)
			sc.env.adjustment_contrast = 1.18
			sc.env.tonemap_exposure = 0.95
			var d: float = sc.daylight
			sc.daylight = -1.0
			sc.set_daylight(d)
		return
	var d: float = clampf(sc.daylight, 0.0, 1.0)
	# nothing has changed: twice a second is plenty (it set 130 values every frame). The darkness omen
	# dims what this sets, so then it's every frame.
	_look_age += 1
	var dark: bool = main.rounds != null and main.rounds._dark > 0.0
	if i == _look_was and d == _look_day and sc == _look_sc and not dark and not _look_dark and _look_age < 120:
		return
	_look_age = 0
	_look_day = d
	_look_sc = sc
	_look_dark = dark
	_look_was = i
	var L: Dictionary = LOOK[i]
	var b: Dictionary = sc._base
	if b.is_empty():
		return
	var env: Environment = sc.env
	env.ambient_light_energy = b["amb"] * lerpf(NIGHT_AMB, 1.3 * L["amb"], d)   # (nights stay readable in every look)
	sc.weather.fog_base = b["fog"] * lerpf(1.6, 0.85, d) * L["fog"]
	env.fog_density = sc.weather.fog_base * sc.weather.fog_mult()
	sc.look_fog = LOOK_FOG[i]
	sc.look_haze = LOOK_HAZE[i]
	sc._tint()   # (with the evening's warmth on top)
	env.volumetric_fog_density = b["vol"] * lerpf(1.8, 0.9, d) * L["vol"]
	sc.key_light.light_energy = b["key"] * lerpf(NIGHT_KEY, 1.5, d) * L["key"]
	env.glow_intensity = b["glow"] * lerpf(1.45, 0.9, d) * L["glow"]
	env.adjustment_saturation = float(sc.T.get("saturation", 1.1)) * L["sat"]
	env.adjustment_contrast = 1.18 * L["con"] / 1.1
	env.tonemap_exposure = 0.95 * L["exp"]
	for e in sc._lights:
		if is_instance_valid(e[0]):
			e[0].light_energy = e[1] * lerpf(1.5, 0.85, d) * L["lights"]

# ---------------- Rounds ----------------
func _round_started() -> void:
	_drop_shrine()
	if _cursed_next:
		_cursed_next = false
		_cursed = true
		main.to_spawn = int(main.to_spawn * main._team(CURSE_COUNT))
		main._set_loot()   # (more of them, the same pay in all)
		var big: bool = main.players.size() >= 3
		var pool: Array = main.OMENS.keys().filter(func(n): return main.OMENS[n].has("curse"))
		if main.round_ev.special():   # (no quakes or darkness on top of rot or rocks)
			pool = pool.filter(func(n): return main.round_ev.goes_with(n))
		pool.shuffle()
		var mine: Array = pool.slice(0, mini(2, 1 + int(main.round_num >= CURSE_TWO_FROM) + int(big)))
		var all := {}   # (instead of the round's own: never more than two things at once)
		for n in mine:
			all[n] = 1
		main.set_omens(all)
		main.announce_omens()
		main._mini_due = maxi(main._mini_due, 2 if big or main.round_num >= CURSE_MINIS_FROM else 1)
		if not main.has_rule("minis", true):
			main.rounds.warn_mini()
		main.warn.coming("cursed", {"name": "Cursed round", "line": "Survive it for a relic", "col": main.warn.CURSE})
	if on("heart") and main.round_kind in ["normal", "swarm"] and not main.round_ev.special() and main.round_num >= HEART_FROM and main.round_num % 2 == 0:
		_heart_in = main.warn.SECS
		main.warn.coming("heart", {"name": "Rot Heart", "line": "Hold its circle or they speed up"})

func _round_cleared() -> void:
	_heart_in = 0.0
	for H in _hearts.duplicate():
		_end_heart(H, false)
	if _cursed:
		_cursed = false
		var lead = main._lead_hero()
		main._spawn_pickup("chest", lead.global_position + Basis(Vector3.UP, lead.yaw) * Vector3(1.5, 1.2, -3.0))
		if main.players.size() > 1:   # one each
			for h in main.players.duplicate():
				main._offer(h, "relic")
			main._banner("The curse lifts. A relic for each of you, and a chest.", 3.0)
		else:
			var p = main.player
			main._spawn_pickup("relic", p.global_position + Basis(Vector3.UP, p.yaw) * Vector3(0, 1.2, -3.0))
			main._banner("The curse lifts. A relic and a chest are yours.", 3.0)
	if on("lastkill") and main.round_kind != "boss":
		_slowmo()
	if on("shrine") and (main.round_num + 1) % 5 != 0 and main.round_num >= SHRINE_FROM and randf() < SHRINE_CHANCE:
		_spawn_shrine()

## A clear spot on the ground floor, between near and far metres from your hero
func _spot(near: float, far: float, room: float) -> Vector3:
	var me: Vector3 = main._lead_hero().global_position
	for i in 90:
		var a := randf() * TAU
		var r := randf_range(near, far)
		var p := Vector3(me.x + cos(a) * r, 0.0, me.z + sin(a) * r)
		if absf(p.x) < Scenery.FLOOR - 9.0 and absf(p.z) < Scenery.FLOOR - 9.0 and main._spot_is_clear(p, room) \
				and (i >= 70 or main.scenery._is_free(p, room)):   # (_is_free also keeps off the pool; props may be close at a pinch)
			return p + Vector3(0, main.scenery.ground_y(p.x, p.z), 0)
	return Vector3.INF

func _inside(at: Vector3, r: float) -> bool:
	return main.players.any(func(p): return is_instance_valid(p) and not p.is_dead \
		and Vector2(p.global_position.x - at.x, p.global_position.z - at.z).length() < r \
		and main.same_level(p.global_position, at.y))   # (not from the tunnels underneath)

## A flat glowing ring on the floor, and a disc inside it that fills as you hold the spot
func _ring(parent: Node3D, r: float, col: Color) -> MeshInstance3D:
	var ring := ItemKit.zone(r, col, true)   # (a calm dashed ring: solid hot ones mean danger)
	ring.position.y = 0.08
	parent.add_child(ring)
	var disc := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r
	cm.height = 0.02
	disc.mesh = cm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(col, 0.28)
	disc.material_override = m
	disc.position.y = 0.06
	disc.scale = Vector3(0.01, 1, 0.01)
	parent.add_child(disc)
	return disc

func _glow(col: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = energy
	return m

func _tag(parent: Node3D, y: float, col: Color) -> Label3D:
	var l := Label3D.new()
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.fixed_size = true
	l.pixel_size = 0.0011
	l.font_size = 40
	l.outline_size = 12
	l.modulate = col
	l.position.y = y
	parent.add_child(l)
	return l

# ---------------- Rot Hearts ----------------
# In even rounds (not boss or hound rounds) a heart of rot pushes up through the floor some way
# off; later in a run two or three. While one beats, the horde is faster. Stand in its circle to
# choke it. (2026-12-22: it fights back. An elite guards it, small ones crawl out of its roots,
# it sends rings along the floor that you jump over, later it spits bile at whoever holds the
# circle, and it grows back when nobody does.) Index of the tables: heroes in the run - 1.
const HEART_FROM := 2
const HEART_R := 5.0
const HEART_SECS := 12.0      # time to hold the circle...
const HEART_SECS_ROUND := 0.25   # ...plus this a round...
const HEART_SECS_MAX := 20.0
const HEART_TEAM := [1.0, 1.4, 1.8, 2.2]   # ...times this
const HEART_HELP := 0.6       # each hero more in the circle chokes this much faster
const HEART_GROW := 1.4       # seconds lost per second while nobody holds it...
const HEART_GRACE := 1.0      # ...after this long
const HEART_MORE_AT := [12, 24]   # one more heart from each of these rounds (and one more for 3+ heroes)
const HEART_MAX := 3
const HEART_RUSH := 1.25      # the horde's speed while any beats
const HEART_NEAR := 16.0      # it fights whoever is this close
const HEART_PULSE := [4.4, 4.0, 3.6, 3.2]     # seconds between rings
const HEART_PULSE_TWICE := 6  # from this round they come in pairs
const HEART_PULSE_DMG := 13.0
const HEART_BROOD := [6.0, 5.0, 4.2, 3.6]     # seconds between broods...
const HEART_BROOD_N := [2, 3, 4, 5]           # ...of this many (one more every 8 rounds)
const HEART_BILE_FROM := 9    # from this round: bile on everyone in the circle...
const HEART_BILE := 5.0       # ...this often
const HEART_BILE_DMG := 12.0
const HEART_COL := Color(1.0, 0.18, 0.32)
var _hearts: Array = []       # each: id, node, disc, core, tag, t, secs, held, away, pulse, brood, bile
var _heart_id := 0
var _heart_in := 0.0
var _heart_beat := 0.0
var _rushed := {}             # enemies already sped up

func _tick_heart(delta: float) -> void:
	if _heart_in > 0.0:
		_heart_in -= delta
		if _heart_in <= 0.0:
			_spawn_hearts()
	if _hearts.is_empty():
		return
	for e in get_tree().get_nodes_in_group("enemies"):
		if not _rushed.has(e.get_instance_id()):
			_rushed[e.get_instance_id()] = e
			e.speed *= HEART_RUSH
	_show_heart(delta)
	for H in _hearts.duplicate():
		_tick_one_heart(H, delta)

func _heroes_by(at: Vector3, r: float) -> Array:
	return main.players.filter(func(p): return is_instance_valid(p) and not p.is_dead and _by(p, at, r))

func _by(p, at: Vector3, r: float) -> bool:
	return Vector2(p.global_position.x - at.x, p.global_position.z - at.z).length() < r and absf(p.global_position.y - at.y) < 3.0

func _tick_one_heart(H: Dictionary, delta: float) -> void:
	var at: Vector3 = H["node"].global_position
	var team := clampi(main.players.size(), 1, 4) - 1
	var inside := _heroes_by(at, HEART_R)
	H["held"] = not inside.is_empty()
	if H["held"]:
		H["t"] += delta * (1.0 + HEART_HELP * (inside.size() - 1))
		H["away"] = 0.0
	else:
		H["away"] += delta
		if H["away"] > HEART_GRACE:
			H["t"] = maxf(0.0, H["t"] - delta * HEART_GROW)
	if H["t"] >= H["secs"]:
		_end_heart(H, true)
		return
	if _heroes_by(at, HEART_NEAR).is_empty():
		return
	H["pulse"] -= delta
	if H["pulse"] <= 0.0:
		H["pulse"] = HEART_PULSE[team]
		var dmg: float = main.rounds.hazard(HEART_PULSE_DMG)
		main.rounds.wave(at, 8.0, 15.0, dmg, 0.9, HEART_COL)
		if main.round_num >= HEART_PULSE_TWICE:
			main.rounds.wave(at, 8.0, 15.0, dmg, 1.75, HEART_COL)
		Sfx.play("boss_shoot", -6.0, 0.45)
	H["brood"] -= delta
	if H["brood"] <= 0.0:
		H["brood"] = HEART_BROOD[team]
		if get_tree().get_node_count_in_group("enemies") < 90:
			for i in HEART_BROOD_N[team] + main.round_num / 8:
				main.rounds.small_one("grunt", at, 2.5)
			Fx.burst(main, at + Vector3(0, 0.6, 0), HEART_COL, 14, 5.0, 0.12)
	if main.round_num >= HEART_BILE_FROM:
		H["bile"] -= delta
		if H["bile"] <= 0.0 and not inside.is_empty():
			H["bile"] = HEART_BILE
			for p in inside:
				main.rounds.zone(p.global_position, 1.9, 1.1, main.rounds.hazard(HEART_BILE_DMG), {"col": Color(0.75, 0.95, 0.2), "pool": 2.5, "dps": main.rounds.hazard(6.0)})

func _show_heart(delta: float) -> void:
	_heart_beat += delta
	var beat := pow(maxf(0.0, sin(_heart_beat * 5.0)), 6.0)
	for H in _hearts:
		var k := clampf(H["t"] / H["secs"], 0.0, 1.0)
		H["core"].scale = Vector3.ONE * (1.0 + 0.16 * beat) * lerpf(1.0, 0.45, k)
		H["tag"].visible = not main._banner_on   # (the banner says it first)
		if H["held"]:
			H["tag"].text = "Choking the heart  %d%%\njump the rings" % int(k * 100.0)
		elif k > 0.01:
			H["tag"].text = "ROT HEART  %d%%\ngrowing back!" % int(k * 100.0)
		else:
			var me: Node3D = main.player
			var close: bool = me != null and me.global_position.distance_to(H["tag"].global_position) < 24.0
			H["tag"].text = "ROT HEART\nstand in the circle" if close else "ROT HEART"
		H["disc"].scale = Vector3(maxf(k, 0.01), 1, maxf(k, 0.01))

func _heart_count() -> int:
	var n := 1 + int(main.players.size() >= 3 and main.round_num >= 6)
	for r in HEART_MORE_AT:
		n += int(main.round_num >= r)
	return mini(n, HEART_MAX)

func _spawn_hearts() -> void:
	var n := 0
	for i in _heart_count():
		if i > 0:   # (one a frame: three at once took 7 ms)
			await get_tree().process_frame
			if not is_inside_tree() or main.game_over or not main.round_active:
				return
		n += int(_spawn_heart())
	if n == 0:
		return
	Sfx.play("boss_roar", -8.0, 1.5)   # (the words are on the warning card)

func _spawn_heart() -> bool:
	var at := Vector3.INF
	for i in 6:   # (well apart from each other)
		at = _spot(14.0, 34.0, 3.0)
		if at == Vector3.INF or _hearts.all(func(H): return H["node"].global_position.distance_to(at) > 18.0):
			break
	if at == Vector3.INF:
		return false
	_heart_id += 1
	var secs: float = minf(HEART_SECS + HEART_SECS_ROUND * main.round_num, HEART_SECS_MAX) * main._team(HEART_TEAM)
	_build_heart(_heart_id, at, secs)
	_tell("heart", [_heart_id, at, 0.0, secs])
	Fx.shockwave(main, at + Vector3(0, 0.1, 0), HEART_R, HEART_COL)
	for i in 1 + int(main.players.size() >= 3):   # its guards
		var g: Enemy = main._spawn_enemy("grunt", 1, at + Vector3(2.2 - i * 4.4, 0.3, 1.5))
		if g != null:
			g.pays = false
	return true

func _clear_heart(id: int) -> void:
	for H in _hearts.duplicate():
		if H["id"] == id or id < 0:
			H["node"].queue_free()
			_hearts.erase(H)

func _build_heart(id: int, at: Vector3, secs: float) -> void:
	var _heart := Node3D.new()
	main.add_child(_heart)
	_heart.global_position = at
	_heart.set_meta("map_mark", HEART_COL)
	_heart.add_to_group("proto_marks")   # (minimap.gd)
	var _heart_disc := _ring(_heart, HEART_R, HEART_COL)
	var _heart_core := Node3D.new()
	_heart_core.position.y = 1.5
	_heart.add_child(_heart_core)
	var modelled := ItemKit.rot_heart(_heart, _heart_core)   # (the shapes below are for when it's missing)
	for part in [] if modelled else [[Vector3(-0.32, 0.25, 0), 0.72], [Vector3(0.36, 0.2, 0.05), 0.66], [Vector3(0.0, -0.35, 0), 0.68], [Vector3(0.05, 0.05, 0.3), 0.55]]:
		var s := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = part[1]
		sm.height = part[1] * 2.1
		s.mesh = sm
		var m := _glow(Color(0.2, 0.025, 0.05), 0.35)
		m.roughness = 0.45
		s.material_override = m
		s.position = part[0]
		_heart_core.add_child(s)
	for i in 0 if modelled else 16:   # veins and boils of rot that light up from inside
		var v := Vector3(randf_range(-1, 1), randf_range(-0.7, 1), randf_range(-1, 1)).normalized()
		var b := MeshInstance3D.new()
		var bm := SphereMesh.new()
		bm.radius = randf_range(0.07, 0.17)
		bm.height = bm.radius * 2.0
		b.mesh = bm
		b.material_override = _glow(Color(1.0, 0.32, 0.12) if i % 3 else Color(0.7, 1.0, 0.25), 1.6)
		b.position = v * randf_range(0.78, 0.95)
		_heart_core.add_child(b)
	for i in 0 if modelled else 5:   # shelf fungus growing out of it
		var cap := MeshInstance3D.new()
		var capm := CylinderMesh.new()
		capm.top_radius = 0.05
		capm.bottom_radius = randf_range(0.22, 0.4)
		capm.height = 0.16
		cap.mesh = capm
		cap.material_override = _glow(Color(0.5, 0.42, 0.3), 0.15)
		var ca := i * TAU / 5.0 + randf()
		cap.position = Vector3(cos(ca) * 0.75, randf_range(0.2, 0.85), sin(ca) * 0.75)
		_heart_core.add_child(cap)
	for i in 0 if modelled else 7:   # roots gripping the floor
		var a := i * TAU / 7.0
		var root := MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.top_radius = 0.05
		c.bottom_radius = 0.2
		c.height = 2.3
		root.mesh = c
		root.material_override = _glow(Color(0.22, 0.03, 0.07), 0.25)
		root.position = Vector3(cos(a) * 0.85, 0.7, sin(a) * 0.85)
		root.rotation = Vector3(sin(a) * -0.75, 0, cos(a) * 0.75)
		_heart.add_child(root)
	var l := OmniLight3D.new()
	l.light_color = HEART_COL
	l.light_energy = 3.0
	l.omni_range = 11.0
	l.position.y = 2.2
	_heart.add_child(l)
	_hearts.append({"id": id, "node": _heart, "disc": _heart_disc, "core": _heart_core, "tag": _tag(_heart, 4.2, Color(1.0, 0.75, 0.78)),
		"t": 0.0, "secs": secs, "held": false, "away": 0.0, "pulse": 1.5, "brood": 2.5, "bile": 3.0})

func _end_heart(H: Dictionary, won: bool) -> void:
	var at: Vector3 = H["node"].global_position
	_clear_heart(H["id"])
	_tell("heart_end", [H["id"]])
	if _hearts.is_empty():
		for e in _rushed.values():
			if is_instance_valid(e):
				e.speed /= HEART_RUSH
		_rushed.clear()
	if won:
		Fx.shockwave(main, at + Vector3(0, 0.1, 0), 9.0, Color(0.6, 1.0, 0.6))
		Fx.burst(main, at + Vector3(0, 1.4, 0), HEART_COL, 26, 7.0, 0.16)
		Sfx.play("mega")
		_shake_all(0.4)
		for e in get_tree().get_nodes_in_group("enemies"):
			if not e.dead and e.global_position.distance_to(at) < 9.0:
				main.player._hit(e, main.player.damage * 3.0)
		main._spawn_pickup("chest", at + Vector3(0, 1.2, 0))
		main._banner("The heart stops\n%sIt leaves a treasure chest." % ("The horde slows. " if _hearts.is_empty() else "%d still beating. " % _hearts.size()), 2.8)
	else:
		Fx.burst(main, at + Vector3(0, 1.4, 0), HEART_COL, 12, 3.0, 0.12)

# ---------------- Cursed shrine ----------------
# Some breaks between rounds, a shrine stands nearby. Hold its circle for a moment and the next
# round is cursed: more enemies, tougher, faster and stronger, one or more curses (main.gd OMENS
# "curse") and a mini boss. A relic each and a chest if you live. Walk past it and nothing happens.
# Index of the tables: heroes in the run - 1.
const SHRINE_FROM := 3
const SHRINE_CHANCE := 0.35
const SHRINE_R := 2.2
const SHRINE_SECS := 2.0
const CURSE_COUNT := [1.4, 1.4, 1.45, 1.5]
const CURSE_SPEED := 1.15
const CURSE_POWER := [1.25, 1.3, 1.35, 1.4]
const CURSE_HP := [1.3, 1.4, 1.5, 1.6]
const CURSE_TWO_FROM := 8       # two curses at once from this round (3+ heroes: always)
const CURSE_MINIS_FROM := 15    # two mini bosses from this round, or with 3+ heroes
const SHRINE_COL := Color(0.72, 0.3, 1.0)
var _shrine: Node3D
var _shrine_disc: MeshInstance3D
var _shrine_flame: Node3D
var _shrine_tag: Label3D
var _shrine_t := 0.0
var _cursed_next := false
var _cursed := false

func _tick_shrine(delta: float) -> void:
	if _cursed and not main.warn.is_coming("cursed"):
		for e in get_tree().get_nodes_in_group("enemies"):
			if not e.has_meta("cursed"):
				e.set_meta("cursed", true)
				e.speed *= CURSE_SPEED
				e.power *= main._team(CURSE_POWER)
				e.hp *= main._team(CURSE_HP)
				e.max_hp *= main._team(CURSE_HP)
	if _shrine == null:
		return
	if _inside(_shrine.global_position, SHRINE_R):
		_shrine_t += delta
	else:
		_shrine_t = maxf(0.0, _shrine_t - delta * 2.0)
	_show_shrine()
	if _shrine_t >= SHRINE_SECS:
		_cursed_next = true
		main.warn.next("cursed", {"name": "Cursed round", "line": "Survive it for a relic", "col": main.warn.CURSE})
		Fx.shockwave(main, _shrine.global_position + Vector3(0, 0.1, 0), 7.0, SHRINE_COL)
		Sfx.play("howl", -4.0, 0.6)
		_shake_all(0.35)
		main._banner("CURSE ACCEPTED\nThe next round is far worse: curses and a mini boss. Live through it for a relic.", 3.0)
		_drop_shrine()

func _show_shrine() -> void:
	if _shrine == null:
		return
	_shrine_tag.visible = not main._banner_on
	_shrine_flame.rotation.y = Time.get_ticks_msec() * 0.0014
	_shrine_flame.position.y = 2.55 + sin(Time.get_ticks_msec() * 0.003) * 0.1
	var k := clampf(_shrine_t / SHRINE_SECS, 0.01, 1.0)
	_shrine_disc.scale = Vector3(k, 1, k)

func _spawn_shrine() -> void:
	_drop_shrine()
	var at := _spot(9.0, 18.0, 2.0)
	if at == Vector3.INF:
		return
	_build_shrine(at)
	_tell("shrine", [at])
	Sfx.play("powerup", -8.0, 0.6)

func _build_shrine(at: Vector3) -> void:
	_shrine_t = 0.0
	_shrine = Node3D.new()
	main.add_child(_shrine)
	_shrine.global_position = at
	_shrine.set_meta("map_mark", SHRINE_COL)
	_shrine.add_to_group("proto_marks")
	_shrine_disc = _ring(_shrine, SHRINE_R, SHRINE_COL)
	var stone := Gfx.material(Color(0.2, 0.17, 0.24), false, 0.0, 0.85)
	_shrine_flame = Node3D.new()
	_shrine.add_child(_shrine_flame)
	var modelled := ItemKit.shrine(_shrine, _shrine_flame)
	for b in [] if modelled else [[Vector3(1.3, 0.35, 1.3), 0.17], [Vector3(0.9, 0.3, 0.9), 0.5], [Vector3(0.5, 1.2, 0.5), 1.25], [Vector3(0.85, 0.18, 0.85), 1.94]]:
		var mi := MeshInstance3D.new()
		mi.mesh = Gfx.box(b[0])
		mi.material_override = stone
		mi.position.y = b[1]
		_shrine.add_child(mi)
	for i in 0 if modelled else 4:   # four horns round the bowl
		var a := i * TAU / 4.0 + PI / 4.0
		var h := MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.top_radius = 0.0
		c.bottom_radius = 0.09
		c.height = 0.7
		h.mesh = c
		h.material_override = stone
		h.position = Vector3(cos(a) * 0.45, 2.3, sin(a) * 0.45)
		h.rotation = Vector3(sin(a) * 0.35, 0, -cos(a) * 0.35)
		_shrine.add_child(h)
	for i in 0 if modelled else 3:
		var f := MeshInstance3D.new()
		var pm := PrismMesh.new()
		pm.size = Vector3(0.34, 0.75, 0.12)
		f.mesh = pm
		f.material_override = _glow(SHRINE_COL.lightened(0.2), 3.0)
		f.rotation.y = i * TAU / 6.0
		_shrine_flame.add_child(f)
	var l := OmniLight3D.new()
	l.light_color = SHRINE_COL
	l.light_energy = 2.5
	l.omni_range = 8.0
	l.position.y = 2.8
	_shrine.add_child(l)
	_shrine_tag = _tag(_shrine, 3.9, Color(0.88, 0.75, 1.0))
	_shrine_tag.text = "CURSED SHRINE\nstand here: curses and a mini boss next round,\na relic each if you live"

func _drop_shrine() -> void:
	if _shrine != null:
		_shrine.queue_free()
		_shrine = null
		_tell("shrine_end", [])

# ---------------- Evolutions ----------------
# Two certain upgrades together turn into something new, once each per run. The second card of
# a pair says so, so you can build towards one.
const EVOS := {
	"Permafrost": {"needs": ["Frost rime", "Long reach"], "icons": ["frost", "area"], "desc": "Slows all within 10 m, every 5 s", "color": Color(0.55, 0.85, 1.0)},
	"Thunderhead": {"needs": ["Static field", "Lucky charm"], "icons": ["bolt", "crit"], "desc": "Lightning hits 3 enemies every 1.6 s", "color": Color(1.0, 0.95, 0.45)},
	"Red harvest": {"needs": ["Leech moss", "Bloodrush"], "icons": ["health", "rate"], "desc": "Every 10 kills: heal 10 and explode", "color": Color(1.0, 0.3, 0.35)},
	"Comet heels": {"needs": ["Swift boots", "Feather cloak"], "icons": ["speed", "jump"], "desc": "Shift and Ctrl moves explode", "color": Color(1.0, 0.6, 0.25)},
	"Golden rain": {"needs": ["Scavenger", "Lodestone"], "icons": ["potion", "magnet"], "desc": "Every 15 coins: a golden blast", "color": Color(1.0, 0.82, 0.25)},
}
var _states := {}   # hero instance id -> state (the host has everyone's, a joined player their own)

## picked: upgrade name -> times taken; evolved: evolution name -> timer
func state(p) -> Dictionary:
	var id: int = p.get_instance_id()
	if not _states.has(id):
		_states[id] = {"picked": {}, "evolved": {}, "kills": 0, "coins": 0, "slid": false}
	return _states[id]

var _boards := {}   # joined: teammate's peer id -> their state, as the host last sent it

## What the Tab board shows for hero p, on any screen
func board_state(p) -> Dictionary:
	if Net.is_client() and p != main.player:
		return _boards.get(p.net_peer, {"picked": {}, "evolved": {}})
	return state(p)

## Everything hero p took this run, for the end screen: [name, times, colour], the rare ones first
func picks_list(p) -> Array:
	var s := board_state(p)
	var kinds: Dictionary = s.get("kinds", {})
	var out: Array = []
	for n in s["evolved"]:
		out.append([n, 1, Color(1.0, 0.62, 0.3)])
	for k: Array in [["relic", Color(1.0, 0.8, 0.35)], ["milestone", Color(0.8, 0.58, 1.0)], ["", Color(0.6, 0.86, 0.45)]]:
		var some: Array = s["picked"].keys().filter(func(n): return kinds.get(n, "") == k[0])
		some.sort_custom(func(a, b): return s["picked"][a] > s["picked"][b] or (s["picked"][a] == s["picked"][b] and str(a) < str(b)))
		for n in some:
			out.append([n, int(s["picked"][n]), k[1]])
	return out

## Host: hero p's upgrades changed: tell them and everyone else
func tell_board(p) -> void:
	if not Net.is_host():
		return
	if main.is_remote(p):
		Net.event_to(p.net_peer, "extra", ["evo", [state(p)]])
	Net.event_others(p.net_peer, "extra", ["board", [p.net_peer, state(p)]])

## Coins from a teammate don't count as picked up (Golden rain)
func gift(p, n: int) -> void:
	state(p)["coins"] += n

func set_state(p, s: Dictionary) -> void:
	_states[p.get_instance_id()] = s

## main.gd _apply_pick: hero p took this upgrade
## (kind: the list it came from, "relic" and "milestone" are shown apart on the Tab board)
func on_pick(p, upgrade_name: String, kind: String = "") -> void:
	if Net.is_client():   # (the host counts, and says)
		return
	var S := state(p)
	var picked: Dictionary = S["picked"]
	picked[upgrade_name] = int(picked.get(upgrade_name, 0)) + 1
	if kind == "relic" or kind == "milestone":
		S.get_or_add("kinds", {})[upgrade_name] = kind
	if on("evolve"):
		_check_evolved(p, S)
	tell_board(p)

## Joined: your pick is on its way to the host. Counted here at once, so the next cards are marked right
func expect(upgrade_name: String) -> void:
	var picked: Dictionary = state(main.player)["picked"]
	picked[upgrade_name] = int(picked.get(upgrade_name, 0)) + 1

func _check_evolved(p, S: Dictionary) -> void:
	var picked: Dictionary = S["picked"]
	var evolved: Dictionary = S["evolved"]
	for evo in EVOS:
		if not evolved.has(evo) and EVOS[evo]["needs"].all(func(n): return picked.has(n)):
			evolved[evo] = 0.0
			S["kills"] = p.kills
			S["coins"] = p.coins
			var E: Dictionary = EVOS[evo]
			var c: Color = E["color"]
			Fx.shockwave(main, p.global_position + Vector3(0, 0.1, 0), 7.0, c)
			Fx.burst(main, p.global_position + Vector3(0, 1.2, 0), c, 30, 7.0, 0.14)
			Sfx.play("mega")
			var mine := "EVOLVED: %s\n%s" % [evo.to_upper(), E["desc"]]
			if p.is_local:
				main._banner_local(mine, 4.0)
			elif main.is_remote(p):
				Net.event_to(p.net_peer, "banner", [mine, 4.0])

## main.gd _roll_choices: what each card should say besides its text (combo_look.gd draws it): "have", how many
## you own; and if it is half of an evolution you don't have, "evo", "with", its icon, and "ready" = you own the other
func mark_cards(cards: Array) -> Array:
	var S := state(main.player)
	var picked: Dictionary = S["picked"]
	return cards.map(func(ch):
		var out: Dictionary = ch.duplicate()
		var m := {"have": int(picked.get(ch["name"], 0))}
		for evo in EVOS if on("evolve") else {}:
			var E: Dictionary = EVOS[evo]
			var i: int = E["needs"].find(ch["name"])
			if i < 0 or S["evolved"].has(evo) or m["have"] > 0 or E["needs"][1 - i] in S.get("banished", []) and not picked.has(E["needs"][1 - i]):
				continue
			m.merge({"evo": evo, "with": E["needs"][1 - i], "icon": E["icons"][1 - i], "desc": E["desc"], "color": E["color"], "ready": picked.has(E["needs"][1 - i])})
		out["mark"] = m
		return out)

## The evolutions your hero has one half of (the row over the cards)
func halves() -> Array:
	var out: Array = []
	var S := state(main.player)
	for evo in EVOS if on("evolve") else {}:
		var E: Dictionary = EVOS[evo]
		for i in 2:
			if S["picked"].has(E["needs"][i]) and not S["picked"].has(E["needs"][1 - i]) and not E["needs"][1 - i] in S.get("banished", []):
				out.append({"evo": evo, "icon": E["icons"][i], "need": E["needs"][1 - i], "need_icon": E["icons"][1 - i], "color": E["color"]})
	return out

func _near(at: Vector3, r: float) -> Array:
	return get_tree().get_nodes_in_group("enemies").filter(
		func(e): return not e.dead and e.global_position.distance_to(at) < r + e.hit_r)

func _blast(p, at: Vector3, r: float, mult: float, col: Color) -> void:
	for e in _near(at, r):
		p._hit(e, p.damage * mult)
	Fx.shockwave(main, at + Vector3(0, 0.1, 0), r, col)

func _tick_evolved(delta: float) -> void:
	if get_tree().paused:
		return
	for p in main.players:
		if is_instance_valid(p) and not p.is_dead and _states.has(p.get_instance_id()):
			_tick_hero(p, _states[p.get_instance_id()], delta)

func _tick_hero(p, S: Dictionary, delta: float) -> void:
	var evolved: Dictionary = S["evolved"]
	var sliding: bool = p.net_anim == "slide" or p.net_anim in p.moves.ANIMS if p.net_puppet else p.sliding or p.moves.busy()
	for evo in evolved:
		var c: Color = EVOS[evo]["color"]
		evolved[evo] += delta
		match evo:
			"Permafrost":
				if evolved[evo] >= 5.0:
					evolved[evo] = 0.0
					for e in _near(p.global_position, 10.0):
						e.chill(2.6)
					Fx.shockwave(main, p.global_position + Vector3(0, 0.1, 0), 10.0, c)
			"Thunderhead":
				if evolved[evo] >= 1.6:
					var list := _near(p.global_position, 14.0)
					if list.is_empty():
						continue
					evolved[evo] = 0.0
					list.shuffle()
					for e in list.slice(0, 3):
						Fx.beam(main, e.global_position + Vector3(randf_range(-1.5, 1.5), 13.0, randf_range(-1.5, 1.5)), e.global_position + Vector3(0, 0.6, 0), c)
						p._hit(e, p.damage * 1.5)
			"Red harvest":
				if p.kills - S["kills"] >= 10:
					S["kills"] = p.kills
					p.leech(10.0)
					_blast(p, p.global_position, 6.0, 2.0, c)
			"Comet heels":
				if sliding and not S["slid"]:
					_blast(p, p.global_position, 5.0, 3.0, c)   # (2026-12-22: was 4 m, 2x, when moves came back every second)
			"Golden rain":
				if p.coins < S["coins"]:   # (spent some)
					S["coins"] = p.coins
				elif p.coins - S["coins"] >= 15:
					S["coins"] = p.coins
					_blast(p, p.global_position, 8.0, 3.0, c)
	S["slid"] = sliding

# ---------------- Last kill (the boss entrance is boss_intro.gd) ----------------
var _slow := false

## The last kill of a round: a blink of slow motion
func _slowmo() -> void:
	if main.players.size() > 1 or Net.online():
		return
	_slow = true
	Engine.time_scale = 0.25
	get_tree().create_timer(0.55, true, false, true).timeout.connect(func():
		_slow = false
		Engine.time_scale = 1.0)
