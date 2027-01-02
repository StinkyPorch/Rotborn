extends Node
## Extra features (2026-12-22): these started as prototypes and are now part of the game, all ON.
## The testing panel (F1 > Extra features) switches them; a debug launch can pick just some:
##   -- --proto=look1,heart   (only those)      -- --proto=none   (all off, the old look)
##
##   look1..look3  three other ways to light the maps
##   heart         Rot Hearts: enemies take half damage until you find it and kill it
##   shrine        Cursed shrine between rounds: stand in it to make the next round nastier, for coins, and every second time an upgrade (never a relic)
##   evolve        Evolutions: two certain upgrades together unlock a new power
##   intro         Boss entrance: the game stops, the camera goes to the boss, its name (boss_intro.gd)
##   lastkill      The last kill of a round plays in slow motion
##
## Online the host runs all of it and tells joined players what to show ("extra" events,
## on_net below). The slow motion is for playing alone only.
## Loaded by path from main.gd (no class_name, like dev_tools.gd).

const SIGN := preload("res://world_sign.gd")
const IDS := ["thief", "shrine", "evolve", "intro", "lastkill"]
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
		"shrine":
			_drop_shrine()
			_curses = a[1]
			_build_shrine(a[0])
		"shrine_t":
			_shrine_t = a[0]
		"shrine_end":
			_drop_shrine()
		"thief":
			thief_news[a[0]] = a[1]
		"evo":   # your upgrades so far, and what they turned into
			set_state(main.player, a[0])
		"board":   # a teammate's, for the Tab board
			_boards[a[0]] = a[1]
		"slain":   # what took you down
			main.player.slain_by = a[0]

## Host: someone just came in: what is standing on the map now
func catch_up(id: int) -> void:
	if _shrine != null:
		Net.event_to(id, "extra", ["shrine", [_shrine.global_position, _curses]])
	for n in thief_news:
		Net.event_to(id, "extra", ["thief", [n, thief_news[n]]])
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
		_show_shrine()
		return
	if main.game_over:
		return
	_tell_t -= delta
	if _tell_t <= 0.0:   # a few times a second: how full the circles are
		_tell_t = 0.15
		if _shrine != null:
			_tell("shrine_t", [_shrine_t], false)
	var active: bool = main.round_active
	if active and not _was_active:
		_round_started()
	elif _was_active and not active:
		_round_cleared()
	_was_active = active
	if on("thief"):
		_tick_thief(delta)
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
		if main.round_kind == "boss":   # (its blows are big enough as they are)
			pool.erase("Brittle bones")
		pool.shuffle()
		var mine: Array = pool.slice(0, mini(2, 1 + int(main.round_num >= CURSE_TWO_FROM) + int(big)))
		var all := {}   # (instead of the round's own: never more than two things at once)
		for n in mine:
			all[n] = 1
		main.set_omens(all)
		main.announce_omens()
		main.warn.status("cursed", {"name": "Cursed round", "col": main.warn.CURSE})
	if on("thief") and main.round_kind in ["normal", "swarm"] and not main.round_ev.special() and main.round_num >= THIEF_FROM and main.round_num % 2 == 0:
		_thief_in = main.warn.SECS + THIEF_WAIT   # (its sign comes up with it)

func _round_cleared() -> void:
	_thief_in = 0.0
	for T in _thieves.duplicate():   # (caught, or the round ended round it: either way you get it back)
		_thief_caught(T)
	if _cursed:
		_cursed = false
		var prize := _prize()
		for h in main.players:
			h.coins += _curse_coins()
		_curses += 1
		main.feats.tell_all("curse")
		main._banner("THE CURSE LIFTS\n%s%s" % [prize, " each" if main.players.size() > 1 else ""], 3.0)
	if on("lastkill") and main.round_kind != "boss":
		_slowmo()
	if on("shrine"):   # (after every round, before a boss too: the user wants it always there)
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

func _tag(parent: Node3D, y: float, col: Color, icon := "") -> Node3D:
	return SIGN.put(parent, y, col, icon)

# ---------------- Thieves ----------------
# In even rounds (not boss or hound rounds) a thief digs itself up some way off (2027-01-01, in place of the Rot Heart).
# It runs at whoever has the most coins, takes a share of them and makes for its hole. Kill it on the way and you have
# them back with more on top; let it dig itself in and they are gone. It hurts nobody. Look: thief.gd, the body is
# tools/blender/thief_body.py. An enemy of kind "grunt", variant "thief"; enemy.gd walks it to `errand`.
const THIEF_FROM := 4
const THIEF_WAIT := 9.0       # seconds into the round (by then there is something to take)
const THIEF_HP := 0.17        # of a mini boss's health that round
const THIEF_MORE_AT := [14, 26]   # one more from each of these rounds (and one more for 3+ heroes)
const THIEF_MAX := 3
const THIEF_RUN := 9.6        # coming for you...
const THIEF_LADEN := 6.3      # ...and away with a full sack (you walk 8)
const THIEF_SHARE := 0.4      # of your coins
const THIEF_DIG := 3.0        # seconds it takes to get the sack down its hole
const THIEF_COINS := 8        # on top when you kill it, and one more every other round
const THIEF_COL := Color(1.0, 0.8, 0.3)
var _thieves: Array = []      # host: {foe, at, hole, prey, loot, dig, age}
var _thief_in := 0.0
var thief_news := {}          # every screen: net id -> [loot, hole, name of whom it is after]

func _tick_thief(delta: float) -> void:
	if _thief_in > 0.0:
		_thief_in -= delta
		if _thief_in <= 0.0:
			for i in _thief_count():
				_spawn_thief()
			if not _thieves.is_empty():
				main.warn.coming("thief", {"name": "Thief", "line": "Kill it before it takes your coins", "secs": 3.0})
	for T in _thieves.duplicate():
		var e = T["foe"]
		if not is_instance_valid(e) or e.dead:
			_thief_caught(T)
			continue
		T["at"] = e.global_position
		T["age"] += delta
		if T["loot"] < 0:
			if not is_instance_valid(T["prey"]) or T["prey"].is_dead:
				T["prey"] = _richest()
			var prey = T["prey"]
			if prey == null:
				continue
			e.errand = prey.global_position
			e.speed = THIEF_RUN + T["age"] * 0.12   # (running from it only puts it off)
			if prey.global_position.distance_to(e.global_position) < 2.0:
				_thief_grabs(T)
		elif Vector2(e.global_position.x - T["hole"].x, e.global_position.z - T["hole"].z).length() > 1.5 and T["dig"] <= 0.0:
			e.errand = T["hole"]
			e.speed = THIEF_LADEN
			if T["age"] > 45.0:   # (it lost its way: it digs where it stands)
				T["hole"] = e.global_position
		else:
			e.errand = e.global_position
			e.speed = 0.0
			T["dig"] += delta
			if int(T["dig"] * 4.0) != int((T["dig"] - delta) * 4.0):
				Fx.burst(main, e.global_position + Vector3(0, 0.3, 0), Color(0.4, 0.28, 0.18), 7, 3.5)
			if T["dig"] >= THIEF_DIG:
				_thieves.erase(T)
				thief_news.erase(e.net_id)
				if _thieves.is_empty():
					main.warn.done("thief")
				e.vanish()
				if T["loot"] > 0:
					main._banner("THE THIEF GOT AWAY\n%d coins gone" % T["loot"], 2.4)

func _thief_count() -> int:
	var n := 1 + int(main.players.size() >= 3 and main.round_num >= 6)
	for r in THIEF_MORE_AT:
		n += int(main.round_num >= r)
	return mini(n, THIEF_MAX)

## Whoever has the most in their purse; one each, if there are several thieves
func _richest():
	var best = null
	for p in main.players:
		if not is_instance_valid(p) or p.is_dead:
			continue
		var free: bool = not _thieves.any(func(T): return T["prey"] == p and T["loot"] < 0)
		var is_free: bool = best != null and not _thieves.any(func(T): return T["prey"] == best and T["loot"] < 0)
		if best == null or (free and not is_free) or (free == is_free and p.coins > best.coins):
			best = p
	return best

func _spawn_thief() -> void:
	var prey = _richest()
	var at := _spot(30.0, 46.0, 2.0)
	if at == Vector3.INF:
		at = _spot(18.0, 60.0, 1.5)
	if at == Vector3.INF or prey == null:
		return
	var e: Enemy = main._spawn_enemy("grunt", 0, at + Vector3(0, 0.3, 0), "thief")
	if e == null:
		return
	e.pays = false
	e.hp = main.mini_health() * THIEF_HP
	e.max_hp = e.hp
	_thieves.append({"foe": e, "at": at, "hole": at, "prey": prey, "loot": -1, "dig": 0.0, "age": 0.0})
	_thief_says(_thieves[-1])

func _thief_says(T: Dictionary) -> void:
	var e = T["foe"]
	thief_news[e.net_id] = [maxi(T["loot"], 0), T["hole"], T["prey"].display_name() if main.players.size() > 1 else ""]
	_tell("thief", [e.net_id, thief_news[e.net_id]])

func _thief_grabs(T: Dictionary) -> void:
	var p = T["prey"]
	var n := ceili(p.coins * THIEF_SHARE)
	p.coins -= n
	T["loot"] = n
	T["foe"]._play_attack()
	p.add_trauma(0.35)
	Fx.burst(main, p.global_position + Vector3(0, 1.1, 0), THIEF_COL, 18, 5.0, 0.12)
	Sfx.play("coin", -1.0, 0.7, p.global_position)
	if n > 0:
		main._banner("THIEF!\n%d coins taken. Kill it before its hole" % n, 2.2)
	_thief_says(T)

func _thief_caught(T: Dictionary) -> void:
	_thieves.erase(T)
	for n in thief_news.keys():
		if thief_news[n][1] == T["hole"]:
			thief_news.erase(n)
	if _thieves.is_empty():
		main.warn.done("thief")
	if is_instance_valid(T["foe"]) and not T["foe"].dead:
		T["foe"].vanish()
	if main.game_over:
		return
	if not is_instance_valid(T["foe"]) or T["foe"].hp <= 0.0:
		main.feats.tell_all("thief")
	var at: Vector3 = T["at"]
	var back: int = maxi(T["loot"], 0)
	if back > 0 and is_instance_valid(T["prey"]):   # (straight back into the purse: what flew about, a friend might get)
		T["prey"].coins += back
	Fx.burst(main, at + Vector3(0, 0.9, 0), THIEF_COL, 26, 6.0, 0.14)
	for i in THIEF_COINS + main.round_num / 2:
		main._spawn_pickup("coin", at + Vector3(randf_range(-1.2, 1.2), 1.0, randf_range(-1.2, 1.2)))
	main._spawn_pickup("potion", at + Vector3(0, 1.2, 0))
	main._banner("THIEF CAUGHT\n%s" % ("%d coins back, and its own" % back if back > 0 else "Its sack is yours"), 2.2)

# ---------------- Cursed shrine ----------------
# Every break between rounds, a shrine stands nearby. Hold its circle for a moment and the next
# round is cursed: more enemies, tougher, faster and stronger, one or more curses (main.gd OMENS
# "curse"). A relic each and a chest if you live. Walk past it and nothing happens.
# Index of the tables: heroes in the run - 1.
const SHRINE_R := 2.2
const SHRINE_SECS := 2.0
const CURSE_COUNT := [1.35, 1.35, 1.4, 1.45]   # (2027-01-01: eased, it pays far less now; was 1.6) (2026-12-31: was 1.4 and a mini boss: with the shrine there after every round, one came every other round)
const CURSE_SPEED := 1.1
const CURSE_POWER := [1.15, 1.2, 1.25, 1.3]
const CURSE_HP := [1.15, 1.2, 1.3, 1.4]
const CURSE_TWO_FROM := 8       # two curses at once from this round (3+ heroes: always)
const SHRINE_COL := Color(0.72, 0.3, 1.0)
var _shrine: Node3D
var _shrine_disc: MeshInstance3D
var _shrine_flame: Node3D
var _shrine_tag: Node3D
var _shrine_t := 0.0
# What surviving one pays: coins, a few more each time. Never an upgrade or a relic (the user, 2027-01-01)
const CURSE_COINS := 15
const CURSE_MORE := 3
var _curses := 0              # survived so far
func _curse_coins() -> int:
	return CURSE_COINS + CURSE_MORE * _curses

func _prize() -> String:
	return "%d coins" % _curse_coins()

var _cursed_next := false
var _cursed := false

func _tick_shrine(delta: float) -> void:
	if _cursed and not main.warn.is_coming("cursed"):
		for e in get_tree().get_nodes_in_group("enemies"):
			if not e.has_meta("cursed"):
				e.set_meta("cursed", true)
				e.speed *= CURSE_SPEED
				if e != main.boss:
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
		main.warn.status("cursed", {"name": "Cursed round", "col": main.warn.CURSE}, "next")
		Fx.shockwave(main, _shrine.global_position + Vector3(0, 0.1, 0), 7.0, SHRINE_COL)
		Sfx.play("curse", -3.0)
		_shake_all(0.35)
		main._banner("CURSE ACCEPTED\nA far worse round, then %s" % _prize(), 3.0)
		_drop_shrine()

func _show_shrine() -> void:
	if _shrine == null:
		return
	_shrine_tag.visible = not main._banner_on
	_shrine_flame.rotation.y = Time.get_ticks_msec() * 0.0014
	_shrine_flame.position.y = 2.55 + sin(Time.get_ticks_msec() * 0.003) * 0.1
	var k := clampf(_shrine_t / SHRINE_SECS, 0.01, 1.0)
	_shrine_tag.k = k if _shrine_t > 0.0 else -1.0
	_shrine_disc.scale = Vector3(k, 1, k)

func _spawn_shrine() -> void:
	_drop_shrine()
	var at := _spot(9.0, 18.0, 2.0)
	if at == Vector3.INF:   # (crowded, or you are out at the edge or underground: further off then)
		at = _spot(6.0, 45.0, 1.4)
	if at == Vector3.INF:
		return
	_build_shrine(at)
	_tell("shrine", [at, _curses])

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
	_shrine_tag = _tag(_shrine, 3.9, Color(0.76, 0.42, 1.0), "skull")
	_shrine_tag.text = "Cursed Shrine\nStand here: harder round, %s if you live" % _prize()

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
	"Comet heels": {"needs": ["Swift boots", "Feather cloak"], "icons": ["speed", "jump"], "desc": "Your two hero moves explode", "color": Color(1.0, 0.6, 0.25)},
	"Golden rain": {"needs": ["Scavenger", "Lodestone"], "icons": ["potion", "magnet"], "desc": "Every 15 coins: a golden blast", "color": Color(1.0, 0.82, 0.25)},
	# (2027-01-01: with the cavern upgrades; what they do is in cavern_cards.gd. No card is in two of them)
	"Cluster shrooms": {"needs": ["Boom garden", "Blast cap"], "icons": ["boom", "boom"], "desc": "Your boom shrooms split into three more", "color": Color(1.0, 0.66, 0.25)},
	"Moon stomp": {"needs": ["Meteor cap", "Spring heels"], "icons": ["slam", "bounce"], "desc": "Your slams send out two more rings", "color": Color(1.0, 0.55, 0.8)},
	"Maw of the deep": {"needs": ["Hungry ground", "Thick hide"], "icons": ["jaw", "jump"], "desc": "Three jaws. What hurts you is bitten too", "color": Color(0.75, 0.95, 0.3)},
	"Tiny army": {"needs": ["Shroom piper", "Giant slayer"], "icons": ["ling", "damage"], "desc": "Every 5 s, 3 shroomlings charge and burst", "color": Color(1.0, 0.75, 0.3)},
	"Spore storm": {"needs": ["Puffball", "Whetstone"], "icons": ["puff", "damage"], "desc": "Floating: lightning strikes under you", "color": Color(0.7, 0.85, 1.0)},
	"Evergreen": {"needs": ["Bloom heart", "Stout heart"], "icons": ["bloom", "health"], "desc": "Blooms heal friends and slow enemies near", "color": Color(1.0, 0.5, 0.68)},
	"Pinball": {"needs": ["Pocket cap", "Quick hands"], "icons": ["bounce", "rate"], "desc": "Your bounce caps hit and fling enemies", "color": Color(0.4, 0.95, 0.85)},
	"Startle": {"needs": ["Shy cap", "Second wind"], "icons": ["shy", "potion"], "desc": "Shrugging off a hit blasts all within 6 m", "color": Color(0.65, 0.72, 1.0)},
	"Eye of the storm": {"needs": ["Updraft", "Focus"], "icons": ["wind", "rate"], "desc": "Your ability leaves a pulling whirlwind", "color": Color(0.5, 0.9, 1.0)},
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
			p._sfx("evolve", -1.0)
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
				out.append({"evo": evo, "half": E["needs"][i], "icon": E["icons"][i], "need": E["needs"][1 - i], "need_icon": E["icons"][1 - i], "color": E["color"]})
	# (only the newest few: with this many combos the row ran off the screen)
	var took: Array = S["picked"].keys()
	out.sort_custom(func(a, b): return took.find(a["half"]) > took.find(b["half"]))
	return out.slice(0, HALVES_SHOWN)
const HALVES_SHOWN := 3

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
					_blast(p, p.global_position, 5.0, 1.2, c)   # (2027-01-01: was 2x within 6 m)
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
