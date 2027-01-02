extends Node3D
## Cavern upgrades (2027-01-01): cards that change what the living things of the map do for the hero who has them, and
## bring some of them along wherever that hero goes. The combos made from them are here too (prototypes.gd EVOS lists them).
## Who has what is prototypes.gd state(p)["picked"], so there is nothing else to send or to keep for a rejoin. The host
## does it all and tells the others what to show ("toy" events starting with "c"); only floating down (Puffball) is
## the hero's own screen's. Made by playthings.gd, loaded by path.

const Models := preload("res://ring_models.gd")
const Looks := preload("res://ring_looks.gd")
const Crowd := preload("res://crowd.gd")
const CavernKit := preload("res://cavern_kit.gd")

# ---------------- The cards ----------------
const MOST := {"Boom garden": 3, "Hungry ground": 3, "Shy cap": 2}   # (the others: once)
const GARDEN := [0.0, 8.0, 6.0, 4.5]     # seconds from one boom shroom behind you to the next, by how many cards
const GARDEN_DMG := 2.2
const GARDEN_R := 3.4
const GARDEN_STAYS := 7.0                # it goes off by itself after this long
const JAW := [0.0, 6.0, 4.5, 3.5]
const JAW_DMG := 4.0
const JAW_SEES := 10.0
const JAW_FEEDS := 0.02                  # of your health a bite
const HEELS := 3.0
const HEELS_R := 4.0
const SLAM_FALL := 2.4                   # metres down that make a slam (a double jump is 3.4)
const SLAM_DMG := 1.6
const SLAM_R := 4.2
const BLOOM_KILLS := 30
const BLOOM_MIGHT := 8.0
const LING_DMG := 0.02
const LING_MOST := 12
const FLOAT_SPEED := 2.2
const FLOAT_LONG := 2.6
const RAIN := 0.45
const RAIN_DMG := 0.35
const RAIN_R := 4.0
const CAP_STAYS := 9.0
const GUST_R := 8.0
const SHY := 16.0                        # a hit eaten this often (Bulwark: his own shield comes back this much sooner)
const BOOM_COL := Color(1.0, 0.72, 0.28)
const JAW_COL := Color(0.75, 0.95, 0.25)
const CAP_COL := Color(0.35, 0.95, 0.85)
const SLAM_COL := Color(1.0, 0.45, 0.75)
const BLOOM_COL := Color(1.0, 0.45, 0.65)
const AIR_COL := Color(0.45, 0.9, 1.0)
const PUFF_COL := Color(0.8, 0.85, 1.0)

var toys: Node3D                         # playthings.gd
var sc: Node3D
var _mine := {}                          # host: hero -> its clocks and what it did last
var _later: Array = []                   # host: [seconds left, hero id, what]
var _next := 0
var shrooms := {}                        # every screen: id -> {node, at, t, fuse}
var _garden: Array = []                  # host: {id, p, at, t, fuse}
var _buds: Array = []                    # host: {id, p, at}
var _bud_nodes := {}
var _jaws: Array = []                    # {node, head, up, low, stem, at, t}
var _army: Array = []                    # {node, from, to, t}
var _float := {}                         # own screen: hero -> seconds floated since it left the ground

## What the level-up list has for hero p (main.gd _upgrade_pool)
func cards(p) -> Array:
	var k: float = p.aura_share()
	var g := has(p, "Boom garden")
	var j := has(p, "Hungry ground")
	var list := [
		_card("Blast cap", "Boom shrooms can't hurt you\nYours blast 40% wider", "boom", BOOM_COL),
		_card("Boom garden", "Leave boom shrooms\n%s damage, every %s s" % [_x(GARDEN_DMG * k), _n(GARDEN[mini(g + 1, 3)])], "boom", BOOM_COL),
		_card("Hungry ground", "Jaws bite from below\n%s damage, every %s s\nA bite heals %d%%" % [_x(JAW_DMG * k), _n(JAW[mini(j + 1, 3)]), roundi(JAW_FEEDS * 100)], "jaw", JAW_COL),
		_card("Spring heels", "Jumps blast around you\n%s damage. More off a bounce cap" % _x(k), "bounce", CAP_COL),
		_card("Meteor cap", "Double jumps slam\n%s damage\nToy landings 2x" % _x(SLAM_DMG * k), "slam", SLAM_COL),
		_card("Bloom heart", "Kills grow blooms\nOne per %d kills\n+25%% damage for %d s" % [BLOOM_KILLS, int(BLOOM_MIGHT)], "bloom", BLOOM_COL),
		_card("Shroom piper", "Shroomlings run to you\n+%d%% damage for each you catch, up to %d%%" % [roundi(LING_DMG * 100), roundi(LING_DMG * LING_MOST * 100)], "ling", Color(1.0, 0.75, 0.25)),
		_card("Puffball", "Hold jump to float\nSpores rain on enemies below", "puff", PUFF_COL),
		_card("Pocket cap", "Moves leave bounce caps\nFor anyone, %d s" % int(CAP_STAYS), "bounce", CAP_COL),
		_card("Shy cap", ("Shield back 30% sooner" if p.shield_every > 0.0 else "Shrug off a hit\nOne every %d s" % int(SHY)), "shy", Color(0.62, 0.7, 1.0), func(): p.shield_every = SHY if p.shield_every <= 0.0 else p.shield_every * 0.7),
		_card("Updraft", "Ability blows enemies off\nWithin %d m, and slows them" % int(GUST_R), "wind", AIR_COL),
	]
	return list.filter(func(ch): return has(p, ch["name"]) < int(MOST.get(ch["name"], 1)))

static func _card(name: String, desc: String, icon: String, col: Color, apply := func(): pass) -> Dictionary:
	return {"name": name, "desc": desc, "icon": icon, "color": col, "wild": true, "tag": "cavern", "apply": apply}

static func _x(m: float) -> String:
	return ("%.1fx" % m).replace(".0x", "x")

static func _n(s: float) -> String:
	return ("%.1f" % s).trim_suffix(".0")

func has(p, name: String) -> int:
	var main = toys._main()
	return 0 if main == null or p == null else int(main.proto.state(p)["picked"].get(name, 0))

func _evo(p, name: String) -> bool:
	var main = toys._main()
	return main != null and main.proto.state(p)["evolved"].has(name)

## For threat.gd power(): what these add, in multiples of the hero's damage a second
func worth(p) -> float:
	var g: float = GARDEN[mini(has(p, "Boom garden"), 3)]
	var j: float = JAW[mini(has(p, "Hungry ground"), 3)]
	var w := 0.0
	if g > 0.0:
		w += (GARDEN_DMG * 1.6 + (2.0 if _evo(p, "Cluster shrooms") else 0.0)) / g
	if j > 0.0:
		w += JAW_DMG * (2.4 if _evo(p, "Maw of the deep") else 1.0) / j
	w += 0.35 * has(p, "Spring heels") + 0.5 * has(p, "Meteor cap") + 0.3 * has(p, "Puffball")
	w += 0.5 if _evo(p, "Moon stomp") else 0.0
	w += 1.2 if _evo(p, "Tiny army") else 0.0
	w += 0.4 if _evo(p, "Spore storm") else 0.0
	w += 0.5 if _evo(p, "Pinball") else 0.0
	w += 0.7 if _evo(p, "Eye of the storm") else 0.0
	return w * p.aura_share()

# ---------------- Every tick (playthings.gd calls it) ----------------
func tick(main, rot: float, delta: float) -> void:
	for p in Player.all_heroes(get_tree()):
		if not p.net_puppet:
			_floats(p, delta)
	if Net.is_client():
		return
	for l in _later.duplicate():
		l[0] -= delta
		if l[0] <= 0.0:
			_later.erase(l)
			var p = instance_from_id(l[1])
			if p != null and not p.is_queued_for_deletion() and not main.game_over:
				l[2].call(p)
	_tick_garden(main, delta)
	_tick_buds(main)
	for p in main.players:
		if is_instance_valid(p):
			_tick_hero(main, p, rot, delta)

## Puffball: hold jump on the way down
func _floats(p, delta: float) -> void:
	var id: int = p.get_instance_id()
	if p.is_dead or p.is_on_floor() or has(p, "Puffball") == 0:
		_float.erase(id)
		return
	if p.velocity.y > -FLOAT_SPEED or p.moves.busy() or toys._fly.has(id) or p.input_blocked:
		return
	if p.is_local and not Input.is_action_pressed("jump"):
		return
	_float[id] = float(_float.get(id, 0.0)) + delta
	if _float[id] < FLOAT_LONG:
		p.velocity.y = -FLOAT_SPEED
		p.soft_land = true
		p._fall_top = p.global_position.y

func _tick_hero(main, p, rot: float, delta: float) -> void:
	var id: int = p.get_instance_id()
	if not _mine.has(id):
		_mine[id] = {"garden": 3.0, "jaw": 3.0, "heels": 0.0, "slam": 0.0, "rain": 0.0, "pin": 0.0, "army": 3.0, "bite": 0.0, "top": p.global_position.y,
			"vy": 0.0, "kills": p.kills, "cd": p.ability_cd, "shield": p.shield_cd, "hurt": p.hurt_sum, "slid": false, "worth": 0.0}
	var M: Dictionary = _mine[id]
	var at: Vector3 = p.global_position
	var vy: float = p.velocity.y
	var was: Dictionary = M.duplicate()
	M["vy"] = vy
	M["cd"] = p.ability_cd
	M["shield"] = p.shield_cd
	M["hurt"] = p.hurt_sum
	var down: bool = absf(vy) < 0.5 if p.net_puppet else p.is_on_floor()
	M["top"] = at.y if down else maxf(M["top"], at.y)
	var sliding: bool = p.net_anim == "slide" or p.net_anim in p.moves.ANIMS if p.net_puppet else p.sliding or p.moves.busy()
	M["slid"] = sliding
	M["worth"] -= delta
	if M["worth"] <= 0.0:
		M["worth"] = 1.0
		p.wild = worth(p)
	if p.is_dead:
		M["kills"] = p.kills
		return
	for c in ["garden", "jaw", "heels", "slam", "rain", "pin", "army", "bite"]:
		M[c] -= delta
	var k: float = p.aura_share()
	var n := has(p, "Boom garden")
	if n > 0 and M["garden"] <= 0.0 and down and rot <= 0.0:
		M["garden"] = 0.5
		if not Crowd.near(get_tree(), at, 22.0).is_empty():
			M["garden"] = GARDEN[n]
			_sprout(p, at - Basis(Vector3.UP, p.body.rotation.y) * Vector3(0, 0, 1.3))
	n = has(p, "Hungry ground")
	if n > 0 and M["jaw"] <= 0.0:
		M["jaw"] = 0.4
		var maw := _evo(p, "Maw of the deep")
		var prey := _walkers(at, JAW_SEES)
		if not prey.is_empty():
			M["jaw"] = JAW[n]
			prey.sort_custom(func(a, b): return a.global_position.distance_squared_to(at) < b.global_position.distance_squared_to(at))
			for i in mini(3 if maw else 1, prey.size()):
				_bite(main, p, prey[i], JAW_DMG * k * (0.7 if maw else 1.0))
	if _evo(p, "Maw of the deep") and p.hurt_sum > was["hurt"] and M["bite"] <= 0.0:   # whoever got you is bitten back
		var who := _walkers(at, 4.0)
		if not who.is_empty():
			M["bite"] = 2.0
			who.sort_custom(func(a, b): return a.global_position.distance_squared_to(at) < b.global_position.distance_squared_to(at))
			_bite(main, p, who[0], JAW_DMG * k)
	if has(p, "Spring heels") > 0 and vy > 5.0 and was["vy"] < 3.0:
		var thrown: bool = vy > 12.0
		if M["heels"] <= 0.0 or (thrown and M["heels"] < HEELS - 0.6):
			M["heels"] = HEELS
			_hits(main, p, at, HEELS_R + (1.0 if thrown else 0.0), k * (2.5 if thrown else 1.0), CAP_COL)
	if has(p, "Meteor cap") > 0 and down and float(was["top"]) - at.y > SLAM_FALL and M["slam"] <= 0.0:
		M["slam"] = 0.8
		_hits(main, p, at, SLAM_R, SLAM_DMG * k, SLAM_COL)
		toys._sound(main, at, "land_slam", -6.0, 1.15)
		if _evo(p, "Moon stomp"):   # two more rings, further out each time
			for i in 2:
				_after(p, 0.28 * (i + 1), func(q):
					_hits(main, q, at, SLAM_R + 2.0 * (i + 1), SLAM_DMG * 0.6 * k, SLAM_COL.lightened(0.2 * (i + 1))))
	if has(p, "Puffball") > 0 and not down and vy < -1.0 and vy > -3.2 and M["rain"] <= 0.0:
		M["rain"] = RAIN
		_rain(main, p, at, k)
	if has(p, "Pocket cap") > 0:
		if sliding and not M.get("slid_was", false) and rot <= 0.0:
			_plant(p, at)
		if M["pin"] <= 0.0 and _evo(p, "Pinball"):
			M["pin"] = 0.7
			_pinball(main, p, k)
	M["slid_was"] = sliding
	if has(p, "Bloom heart") > 0:
		if p.kills - int(M["kills"]) >= BLOOM_KILLS:
			M["kills"] = p.kills
			_bud(main, p)
	else:
		M["kills"] = p.kills
	if has(p, "Updraft") > 0 and p.ability_cd > float(was["cd"]) + 1.0:
		_gust(main, p, at, k)
	if p.shield_cd > float(was["shield"]) + 1.0 and _evo(p, "Startle"):
		_hits(main, p, at, 6.0, 2.5 * k, Color(0.62, 0.7, 1.0))
	if M["army"] <= 0.0 and _evo(p, "Tiny army"):
		M["army"] = 0.5
		var foes := _walkers(at, 14.0)
		if not foes.is_empty():
			M["army"] = 5.0
			foes.shuffle()
			_march(main, p, at, foes.slice(0, 3), k)

## A little later, if the hero is still about. (what gets the hero: one kept inside it may be gone by then)
func _after(p, secs: float, what: Callable) -> void:
	_later.append([secs, p.get_instance_id(), what])

func _walkers(at: Vector3, r: float) -> Array:   # (a jaw can't reach what flies)
	return Crowd.near(get_tree(), at, r).filter(func(e): return not e.flyer() and absf(e.global_position.y - at.y) < 3.5)

func _hits(main, p, at: Vector3, r: float, mult: float, col: Color) -> void:
	for e in Crowd.near(get_tree(), at, r):
		p._hit(e, p.damage * mult)
	Fx.shockwave(main, at + Vector3(0, 0.1, 0), r, col)

## The ground under a place, or INF if there is none close by
func _floor(at: Vector3) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(at + Vector3(0, 0.8, 0), at - Vector3(0, 4.0, 0), 1, Player.hero_rids(get_tree()))
	var h := get_world_3d().direct_space_state.intersect_ray(q)
	return h["position"] if not h.is_empty() and h["normal"].y > 0.75 else Vector3.INF

## Host: everyone sees this
func _say(a: Array) -> void:
	on_net(a)
	Net.event_all("toy", ["c"] + a)

# ---------------- Boom garden ----------------
func _sprout(p, at: Vector3) -> void:
	var g := _floor(at)
	if not g.is_finite():
		return
	_next += 1
	_garden.append({"id": _next, "p": p, "at": g, "t": 0.0, "fuse": -1.0})
	_say(["sprout", _next, g])

func _tick_garden(main, delta: float) -> void:
	for b in _garden.duplicate():
		b["t"] += delta
		var p = b["p"]
		if not is_instance_valid(p) or main.game_over:
			_garden.erase(b)
			_say(["pop", b["id"]])
			continue
		if b["fuse"] < 0.0:
			if b["t"] > GARDEN_STAYS or (b["t"] > 0.5 and Engine.get_physics_frames() % 5 == 0 and not Crowd.near(get_tree(), b["at"], 1.8).is_empty()):
				b["fuse"] = 0.35
				_say(["fuse", b["id"]])
			continue
		b["fuse"] -= delta
		if b["fuse"] > 0.0:
			continue
		_garden.erase(b)
		_say(["pop", b["id"]])
		var r := GARDEN_R * (1.4 if has(p, "Blast cap") > 0 else 1.0)
		var k: float = p.aura_share()
		_bang(main, p, b["at"], r, GARDEN_DMG * k)
		if _evo(p, "Cluster shrooms"):   # three little ones fly off it
			for i in 3:
				var to: Vector3 = b["at"] + Vector3(cos(i * TAU / 3.0 + b["t"]), 0, sin(i * TAU / 3.0 + b["t"])) * r * 1.1
				Fx.lob(main, b["at"] + Vector3(0, 0.5, 0), to, BOOM_COL, 0.5)
				_after(p, 0.5, func(q):
					_bang(main, q, to, r * 0.6, GARDEN_DMG * 0.45 * k))

func _bang(main, p, at: Vector3, r: float, mult: float) -> void:
	_hits(main, p, at, r, mult, BOOM_COL)
	Fx.burst(main, at + Vector3(0, 0.7, 0), BOOM_COL, 16, 7.0, 0.15)
	toys._sound(main, at, "boom", -12.0, 1.35)

# ---------------- Hungry ground ----------------
func _bite(main, p, e, mult: float) -> void:
	var at: Vector3 = e.global_position
	_say(["jaw", at])
	var foe: int = e.get_instance_id()
	_after(p, 0.16, func(q):
		var it = instance_from_id(foe)
		if it == null or it.dead:
			return
		q._hit(it, q.damage * mult)
		if not q.is_dead:
			q.leech(q.max_hp * JAW_FEEDS)
		Fx.burst(main, at + Vector3(0, 0.8, 0), JAW_COL, 12, 5.0, 0.12)
		toys._sound(main, at, "snap", -9.0, 1.1))

# ---------------- Puffball ----------------
func _rain(main, p, at: Vector3, k: float) -> void:
	var under: Array = Crowd.near(get_tree(), at, RAIN_R + 5.0).filter(func(e):
		var d: Vector3 = e.global_position - at
		return d.y < 0.5 and d.y > -14.0 and Vector2(d.x, d.z).length() < RAIN_R + e.hit_r)
	var storm := _evo(p, "Spore storm")
	Fx.burst(main, at, AIR_COL if storm else PUFF_COL, 8, 3.0, 0.1, Vector3(0, -1, 0))
	for e in under:
		p._hit(e, p.damage * RAIN_DMG * k)
	if storm:
		under.shuffle()
		for e in under.slice(0, 2):
			if is_instance_valid(e) and not e.dead:
				Fx.beam(main, at, e.global_position + Vector3(0, e.center_y, 0), AIR_COL)
				p._hit(e, p.damage * 1.2 * k)

# ---------------- Pocket cap ----------------
## Every screen has it among the bounce caps (playthings.gd pads), so whoever steps on it is thrown by their own screen
func _plant(p, at: Vector3) -> void:
	var g := _floor(at)
	if not g.is_finite():
		return
	_next += 1
	var mine: Array = toys.pads.filter(func(s): return s.get("by", 0) == p.get_instance_id())
	if mine.size() >= 2:
		_say(["uncap", mine[0]["id"]])
	_say(["cap", _next, g, p.get_instance_id()])

func _pinball(main, p, k: float) -> void:
	for s in toys.pads:
		if s.get("by", 0) != p.get_instance_id() or s["grow"] < 1.0:
			continue
		var hit := false
		for e in Crowd.near(get_tree(), s["pos"], 1.7):
			hit = true
			p._hit(e, p.damage * 0.9 * k)
			_shove(e, s["pos"], 9.0)
		if hit:
			s["hit"] = 0.0
			Fx.burst(main, s["pos"] + Vector3(0, 0.5, 0), CAP_COL, 10, 6.0, 0.1)

func _shove(e, from: Vector3, hard: float) -> void:
	if not is_instance_valid(e) or e.dead or e.is_boss() or e.rank == 2:
		return
	var d: Vector3 = e.global_position - from
	d.y = 0.0
	if d.length() > 0.05:
		e._knock = d.normalized() * hard

# ---------------- Blooms ----------------
func _bud(main, p) -> void:
	if _buds.filter(func(b): return b["p"] == p).size() >= 2:
		return
	for tries in 14:
		var a := randf() * TAU
		var g := _floor(p.global_position + Vector3(cos(a), 0.3, sin(a)) * randf_range(4.0, 8.0))
		if g.is_finite() and absf(g.y - p.global_position.y) < 2.5:
			_next += 1
			_buds.append({"id": _next, "p": p, "at": g})
			_say(["bud", _next, g])
			Fx.burst(main, g + Vector3(0, 0.6, 0), BLOOM_COL, 14, 3.5, 0.1)
			return

func _tick_buds(main) -> void:
	if _buds.is_empty() or Engine.get_physics_frames() % 6 != 0:
		return
	for b in _buds.duplicate():
		var p = toys._touching(main, b["at"], 1.8)
		if p != null or not is_instance_valid(b["p"]):
			_buds.erase(b)
			_say(["unbud", b["id"]])
			if p != null:
				sc.finds._take_bloom(main, p, b["at"])

## How much of a bloom's healing hero p gets, and what comes with it (map_finds.gd _take_bloom; host)
func on_bloom(main, p, at: Vector3) -> float:
	if has(p, "Bloom heart") == 0:
		return 1.0
	p.add_spore_buff("might", maxf(0.0, BLOOM_MIGHT - p.spore_buff("might")))
	if _evo(p, "Evergreen"):   # it goes off: friends near are healed too, and everything is slowed
		for h in main.players:
			if is_instance_valid(h) and h != p and not h.is_dead and h.global_position.distance_to(at) < 14.0:
				h.hp = minf(h.max_hp, h.hp + h.max_hp * 0.1)
				Fx.burst(main, h.global_position + Vector3(0, 1.0, 0), BLOOM_COL, 12, 3.5, 0.1)
		for e in Crowd.near(get_tree(), at, 9.0):
			e.chill(3.0)
		Fx.shockwave(main, at + Vector3(0, 0.1, 0), 9.0, BLOOM_COL)
	return 1.5

# ---------------- Shroomlings ----------------
func on_ling(main, p, at: Vector3) -> void:   # (host: p caught one)
	if has(p, "Shroom piper") == 0:
		return
	var S: Dictionary = main.proto.state(p)
	if int(S.get("lings", 0)) >= LING_MOST:
		return
	S["lings"] = int(S.get("lings", 0)) + 1
	p.add_damage(LING_DMG)
	Fx.popup(main, at + Vector3(0, 2.4, 0), "+%d%% damage" % roundi(LING_DMG * 100), Color(1.0, 0.8, 0.35), 32)

func _march(main, p, at: Vector3, foes: Array, k: float) -> void:
	var to := PackedVector3Array()
	for e in foes:
		to.append(e.global_position + e.velocity * 0.4)
	_say(["army", at, to])
	_after(p, 0.7, func(q):
		for g in to:
			_hits(main, q, g, 2.4, 1.5 * k, Color(1.0, 0.75, 0.25)))

# ---------------- Updraft ----------------
func _gust(main, p, at: Vector3, k: float) -> void:
	for e in Crowd.near(get_tree(), at, GUST_R):
		_shove(e, at, 13.0)
		e.chill(2.0)
	Fx.shockwave(main, at + Vector3(0, 0.1, 0), GUST_R, AIR_COL)
	if not _evo(p, "Eye of the storm"):
		return
	for i in 6:   # a whirlwind stays where you were, drags them in and cuts
		_after(p, 0.35 + 0.35 * i, func(q):
			for e in Crowd.near(get_tree(), at, 6.0):
				q._hit(e, q.damage * 0.45 * k)
				_shove(e, at, -5.0)
			for j in 3:
				var a := i * 1.1 + j * TAU / 3.0
				Fx.burst(main, at + Vector3(cos(a) * 2.2, 0.5 + j * 0.9, sin(a) * 2.2), AIR_COL, 7, 5.0, 0.1, Vector3(-sin(a), 0.7, cos(a)))
			if i % 2 == 0:
				Fx.shockwave(main, at + Vector3(0, 0.1, 0), 6.0, AIR_COL))

# ---------------- On every screen ----------------
func on_net(a: Array) -> void:
	match a[0]:
		"sprout":
			var n: Node3D = toys._node(a[2], float(a[1]) * 2.4)
			toys._part(n, "Boom", Models._lit(BOOM_COL, 1.2))
			n.scale = Vector3.ONE * 0.01
			shrooms[a[1]] = {"node": n, "t": 0.0, "lit": -1.0}
		"fuse":
			if shrooms.has(a[1]):
				shrooms[a[1]]["lit"] = 0.0
		"pop":
			if shrooms.has(a[1]):
				shrooms[a[1]]["node"].queue_free()
				shrooms.erase(a[1])
		"bud":
			var n: Node3D = toys._node(a[2])
			Looks.bloom(n)
			n.scale = Vector3.ONE * 0.05
			n.create_tween().tween_property(n, "scale", Vector3.ONE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			_bud_nodes[a[1]] = n
		"unbud":
			if _bud_nodes.has(a[1]):
				_bud_nodes[a[1]].queue_free()
				_bud_nodes.erase(a[1])
		"cap":
			toys.small_pad(a[1], a[2], a[3], CAP_STAYS)
		"uncap":
			for s in toys.pads:
				if s.get("id", -1) == a[1]:
					s["life"] = minf(s["life"], 0.3)
		"jaw":
			_jaw_up(a[1])
		"army":
			for to in a[2]:
				var n: Node3D = toys._node(a[1])
				toys._part(n, "Ling", CavernKit.fungus([Color(1.0, 0.75, 0.25), Color(1.0, 0.5, 0.7), Color(0.5, 0.9, 1.0)][_army.size() % 3], true))
				var d: Vector3 = to - a[1]
				n.rotation.y = atan2(d.x, d.z)
				_army.append({"node": n, "from": a[1], "to": to, "t": 0.0})

## Host: someone came in: what stands about now
func catch_up(id: int) -> void:
	for b in _garden:
		Net.event_to(id, "toy", ["c", "sprout", b["id"], b["at"]])
	for b in _buds:
		Net.event_to(id, "toy", ["c", "bud", b["id"], b["at"]])

func _jaw_up(at: Vector3) -> void:
	var J = null
	for o in _jaws:
		if o["t"] > 1.0:
			J = o
	if J == null:
		var n: Node3D = toys._node(at)
		var mat: Material = CavernKit.fungus(JAW_COL, true)
		toys._part(n, "SnapStem", mat)
		var head := Node3D.new()
		n.add_child(head)
		J = {"node": n, "head": head, "up": toys._part(head, "SnapUp", mat), "low": toys._part(head, "SnapLow", mat), "t": 0.0}
		_jaws.append(J)
	J["t"] = 0.0
	J["node"].visible = true
	J["node"].position = at
	J["node"].rotation.y = randf() * TAU

func _process(delta: float) -> void:
	for id in shrooms:
		var s: Dictionary = shrooms[id]
		s["t"] += delta
		var size := 0.62 * ease(clampf(s["t"] / 0.4, 0.0, 1.0), 0.4)
		if s["lit"] >= 0.0:
			s["lit"] += delta
			size *= 1.0 + s["lit"] * 1.2
		s["node"].scale = Vector3.ONE * maxf(size, 0.01)
	for J in _jaws:
		if J["t"] > 1.0:
			continue
		J["t"] += delta
		var t: float = J["t"]
		J["node"].visible = t <= 1.0
		var up := smoothstep(0.0, 0.14, t) * (1.0 - smoothstep(0.6, 1.0, t))   # bursts up, shuts, chews, sinks
		J["head"].position = Vector3(0, lerpf(-1.2, 1.2, up), 0)
		J["head"].rotation.x = -PI * 0.5   # (mouth to the sky)
		J["node"].get_child(0).position.y = lerpf(-1.9, -0.35, up)
		var gape := 1.0 * (1.0 - smoothstep(0.12, 0.2, t)) + (0.1 * maxf(0.0, sin(t * 26.0)) if t > 0.2 else 0.0)
		J["up"].rotation.x = -gape * 0.75
		J["low"].rotation.x = gape * 0.55
	for l in _army.duplicate():
		l["t"] += delta / 0.7
		if l["t"] >= 1.0:
			l["node"].queue_free()
			_army.erase(l)
			continue
		l["node"].position = (l["from"] as Vector3).lerp(l["to"], l["t"]) + Vector3(0, absf(sin(l["t"] * PI * 3.0)) * 0.7, 0)
		l["node"].rotation.z = sin(l["t"] * 19.0) * 0.25
