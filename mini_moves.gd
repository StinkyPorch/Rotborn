extends RefCounted
## Mini bosses' own attacks, and what bosses and mini bosses do on top when there are more
## heroes (2026-12-22). One of these hangs on every boss and mini boss (Enemy.moves), on the
## host and playing alone. Loaded by path from enemy.gd. Health per team size: main.gd
## BOSS_TEAM_HP / MINI_TEAM_HP. Every attack here warns first: circles that land after a
## moment, or a wave along the floor that you jump over (rounds_extra.gd zone / wave).

# id -> the kind it's built on, its name, colour, hp (times the usual: the ones that keep away have less). "hound", "grunt" and "spitter" are the three
# from before (their moves are in enemy.gd; the Pack Leader's in pack_leader.gd).
const MINIS := {
	"alpha": {"kind": "hound", "name": "The Pack Leader", "color": Color(1.0, 0.45, 0.3)},
	"brute": {"kind": "grunt", "name": "The Rot Brute", "color": Color(1.0, 0.35, 0.25)},
	"matron": {"kind": "spitter", "hp": 0.8, "name": "The Spore Matron", "color": Color(1.0, 0.66, 0.28)},
	"thorn": {"kind": "grunt", "name": "The Bramble King", "color": Color(0.35, 0.95, 0.35)},     # rings of thorns: stay close or far
	"bile": {"kind": "bloater", "name": "The Bilemother", "color": Color(0.75, 0.9, 0.15)},       # lobs bile at everyone, pools stay
	"maw": {"kind": "burrower", "hp": 0.8, "name": "The Deep Maw", "color": Color(1.0, 0.6, 0.2)},           # cracks race over the floor at you
	"prophet": {"kind": "shaman", "hp": 0.75, "name": "The Pale Prophet", "color": Color(0.7, 0.45, 1.0)},    # turning cross of rot, raises small ones
	"moth": {"kind": "bug", "hp": 0.55, "name": "The Dusk Moth", "color": Color(0.45, 0.75, 1.0)},            # bombing runs from above
}

# By heroes in the run (index = heroes - 1)
const TARGETS := [1, 2, 3, 4]              # heroes attacked at once by each volley
const ADDS := [0, 2, 3, 4]                 # small ones called in with each call...
const ADDS_EVERY := [99.0, 20.0, 18.0, 16.0]   # ...this often (s)
const COOLDOWN := [1.0, 0.92, 0.82, 0.74]  # times each cooldown
const EXTRA_EVERY := [0.0, 13.0, 9.5, 7.5] # a boss's extra pattern (0 = none)...
const EXTRA_SOLO_FROM := 10                # ...alone only from this round, every EXTRA_SOLO s
const EXTRA_SOLO := 12.0

# Dragging the fight out: past these seconds it gets angrier in steps
const ENRAGE_BOSS := 140.0
const ENRAGE_LONG := {"boss3": 170.0, "king": 230.0}   # (their fights are longer)
const ENRAGE_MINI := 75.0
const ENRAGE_STEP := 15.0      # seconds between steps
const ENRAGE_MAX := 6
const ENRAGE_POWER := 1.15     # damage per step
const ENRAGE_SPEED := 1.07     # walk speed per step

const EVERY := {"brute": 5.4, "matron": 5.0, "thorn": 4.4, "bile": 4.0, "maw": 4.2, "prophet": 4.8, "moth": 5.0}
const DMG := {"brute": 15.0, "matron": 12.0, "thorn": 17.0, "bile": 14.0, "maw": 16.0, "prophet": 16.0, "moth": 13.0}

# Standing still (2026-12-26): whoever stays within ROOT_FREE of one spot for ROOT_AFTER seconds is found there,
# by an attack of the boss's own that lands on that very spot, again and again until they move. Always a circle
# or beam first (ROOT_WARN), so one step or roll is enough. It takes a share of a hero's health, so it means
# the same in round 5 and round 40, for a thin hero and a fat one.
const ROOT_FREE := 3.0
const ROOT_AFTER := 2.4
const ROOT_EVERY := 2.8         # a boss...
const ROOT_EVERY_MINI := 2.4    # ...and a mini boss (only one of them at a time does this)
const ROOT_WARN := 1.0
const ROOT_SHARE := 0.2        # of their health at first...
const ROOT_MORE := 0.02         # ...and more with every one that is let through, up to...
const ROOT_MOST := 0.27
const ROOT_FAR := 34.0
var _root_cd := 3.0

var e                 # the enemy (enemy.gd)
var id := ""
var cd := 1.8
var adds_cd := 9.0
var extra_cd := 6.0
var age := 0.0
var anger := 0
var _turn := 0.0
var _run := 0.0       # Dusk Moth: seconds left of a bombing run
var _drop := 0.0
var _beat := 0

func _init(enemy) -> void:
	e = enemy
	id = e.variant

func _main():
	return e.get_parent()

func _team() -> int:
	return clampi(_main().players.size(), 1, 4)

## The heroes this volley goes for: its own target first, then the others nearest to it
func targets() -> Array:
	var list: Array = _main().players.filter(func(p): return is_instance_valid(p) and not p.is_dead)
	var here: Vector3 = e.global_position
	list.sort_custom(func(a, b):
		if a == e.target or b == e.target:
			return a == e.target and b != e.target
		return a.global_position.distance_squared_to(here) < b.global_position.distance_squared_to(here))
	return list.slice(0, TARGETS[_team() - 1])

func _hurt(base: float) -> float:
	return base * e._hit_power()

## How long hero p has been in one place, counted once a frame for all bosses together
static var _stay := {}   # hero -> [spot, seconds, frame last counted, how many landed on them]
static func stood(p, delta: float) -> Array:
	var f := Engine.get_physics_frames()
	var s: Array = _stay.get(p.get_instance_id(), [])
	if s.is_empty() or f - s[2] > 30:   # (a new fight)
		s = [p.global_position, 0.0, f, 0]
		_stay[p.get_instance_id()] = s
	elif s[2] != f:
		s[2] = f
		var off: Vector3 = p.global_position - s[0]
		if Vector2(off.x, off.z).length() > ROOT_FREE:
			s[0] = p.global_position
			s[1] = 0.0
			s[3] = maxi(0, s[3] - 1)
		else:
			s[1] += delta
	return s

static var _root_last := -999   # frame of the last one, from anybody
func _root(R, delta: float) -> void:
	_root_cd -= delta
	var found: Array = []
	for p in _main().players:
		if is_instance_valid(p) and not p.is_dead:
			var s := stood(p, delta)
			if s[1] > ROOT_AFTER and e.global_position.distance_to(p.global_position) < ROOT_FAR:
				found.append([p, s])
	if _root_cd > 0.0 or found.is_empty() or e.climbing:
		return
	var f := Engine.get_physics_frames()
	if f - _root_last < Engine.physics_ticks_per_second * 1.6:   # (two of them don't take turns on you)
		return
	_root_last = f
	_root_cd = (ROOT_EVERY if e.is_boss() else ROOT_EVERY_MINI) * pow(0.95, anger)
	for x in found:
		var p = x[0]
		var part: float = minf(ROOT_SHARE + ROOT_MORE * x[1][3], ROOT_MOST)
		x[1][3] += 1
		_root_out(R, p, part * p.max_hp * clampf(e.omen_dmg, 1.0, 1.3) / p.THREAT.bite(p) / p.THREAT.square(p) / p.THREAT.lasts(p.THREAT.sturdy(p)))   # (health is already in it)

## What finds them there: everyone's own
func _root_out(R, p, dmg: float) -> void:
	var at: Vector3 = p.global_position
	var a := randf() * TAU
	var o := {"col": _col(), "by": e}
	if e._tell_t <= 0.0 and e._lunge_t <= 0.0 and (e.pack == null or e.pack.now == ""):
		_wind(0.4)
	match id if id != "" else str(e.kind):
		"alpha":   # three claw marks across the spot
			for i in 3:
				R.zone(at + Vector3(cos(a), 0, sin(a)) * (i - 1) * 2.4, 1.9, ROOT_WARN + 0.08 * i, dmg, o)
		"brute":   # a slab of rock
			R.zone(at, 3.3, ROOT_WARN + 0.25, dmg * 1.1, o)
		"matron":   # a puddle that stays
			R.zone(at, 2.4, ROOT_WARN, dmg * 0.7, {"col": _col(), "by": e, "pool": 3.5, "dps": dmg * 0.25})
		"thorn":   # briars: from outside in
			for i in 6:
				R.zone(at + Vector3(cos(a + i * TAU / 6.0), 0, sin(a + i * TAU / 6.0)) * 3.2, 1.2, ROOT_WARN - 0.25, dmg * 0.6, o)
			R.zone(at, 2.1, ROOT_WARN + 0.3, dmg, o)
		"bile":
			R.zone(at, 2.7, ROOT_WARN + 0.1, dmg * 0.7, {"col": _col(), "by": e, "pool": 4.5, "dps": dmg * 0.22})
		"maw":   # up from below, twice
			R.zone(at, 2.2, ROOT_WARN, dmg * 0.6, o)
			R.zone(at, 2.8, ROOT_WARN + 0.7, dmg * 0.6, o)
		"prophet":   # a cross
			for k in 4:
				R.zone(at + Vector3(cos(a + k * PI / 2.0), 0, sin(a + k * PI / 2.0)) * 2.7, 1.4, ROOT_WARN, dmg * 0.8, o)
			R.zone(at, 1.7, ROOT_WARN, dmg, o)
		"moth":   # a string of bombs
			for i in 4:
				R.zone(at + Vector3(cos(a), 0, sin(a)) * (i - 1.0) * 1.8, 1.7, ROOT_WARN + 0.18 * i, dmg * 0.8, o)
		"boss":   # she spits a nest of spores
			R.zone(at, 2.8, ROOT_WARN + 0.1, dmg * 0.8, {"col": _col(), "by": e, "pool": 3.0, "dps": dmg * 0.2})
		"boss2":   # a crystal grows and burns through the spot
			var from: Vector3 = at + Vector3(cos(a), 0, sin(a)) * 7.5
			e.arts._prism(from, atan2(at.x - from.x, at.z - from.z), ROOT_WARN, 0.4, dmg / maxf(0.1, e._hit_power()))
		"boss3":   # hands, one after another
			R.zone(at, 2.1, ROOT_WARN - 0.1, dmg * 0.55, o)
			R.zone(at, 2.1, ROOT_WARN + 0.4, dmg * 0.55, o)
		_:   # the King: the floor breaks open, and the crack runs on
			var d: Vector3 = (at - e.global_position) * Vector3(1, 0, 1)
			d = d.normalized() if d.length() > 0.5 else Vector3.BACK
			R.rip(at - d * 3.5, d, 13.0, 1.9, ROOT_WARN, dmg, o)

func tick(delta: float) -> void:
	var R = _main().get("rounds")
	if R == null or e.target == null or e.veiled:   # (hiding in its lanterns: boss_tricks.gd)
		return
	age += delta
	_enrage()
	_root(R, delta)
	var n := _team()
	var quick: float = COOLDOWN[n - 1] * pow(0.93, anger)
	adds_cd -= delta
	if n > 1 and adds_cd <= 0.0:
		adds_cd = ADDS_EVERY[n - 1]
		R.call_small(e.global_position, ADDS[n - 1] if e.is_boss() else ceili(ADDS[n - 1] * 0.5))
	if e.is_boss():
		var every: float = EXTRA_EVERY[n - 1]
		if n == 1 and _main().round_num >= EXTRA_SOLO_FROM:
			every = EXTRA_SOLO
		extra_cd -= delta
		if every > 0.0 and extra_cd <= 0.0 and not e.climbing and e._tell_t <= 0.0 and e._lunge_t <= 0.0:
			extra_cd = every * pow(0.93, anger)
			_boss_extra(R, n)
		return
	if e.pack != null:
		return
	if _run > 0.0:
		_moth_run(R, delta)
	cd -= delta
	if cd > 0.0 or e._tell_t > 0.0 or e.climbing:
		return
	var far: float = e.global_position.distance_to(e.target.global_position)
	if far > 26.0:
		return
	cd = EVERY[id] * quick
	_beat += 1
	match id:
		"brute":   # stamps a ring across the floor (jump it), or throws rocks
			if _beat % 2 == 0:
				_wind(0.7)
				R.wave(e.global_position, 9.0, 17.0, _hurt(DMG[id]), 0.8, _col(), e)
			elif _beat % 4 == 3:   # both fists: a tear runs at you and forks where you stood
				_wind(0.9)
				for p in targets():
					var to: Vector3 = (R.ahead(p, 0.3) - e.global_position) * Vector3(1, 0, 1)
					var run := clampf(to.length(), 5.0, 16.0)
					var way: Vector3 = to.normalized() if to.length() > 0.5 else Vector3.BACK
					R.rip(e.global_position + way, way, run, 1.5, 0.9, _hurt(DMG[id]), {"col": _col(), "by": e})
					for s: float in [-1.0, 1.0]:
						R.rip(e.global_position + way * (run + 0.5), way.rotated(Vector3.UP, s * 0.95), 8.0, 1.2, 1.25, _hurt(DMG[id] * 0.8), {"col": _col(), "by": e})
			else:
				_wind(0.5)
				for p in targets():
					for k in 3:
						R.zone(R.ahead(p, 0.35 * k), 2.3, 1.0 + k * 0.4, _hurt(DMG[id]), {"col": _col(), "by": e})
		"matron" when _beat % 2 == 1:   # rears up and stamps: the ground tears open towards you and to both sides, and rot wells up in it
			e._tell("moves", 0.95)
			e.art_pose("stomp", 0.95)
			for p in targets():
				var to: Vector3 = R.ahead(p, 0.35) - e.global_position
				to.y = 0.0
				if to.length() < 0.5:
					to = Vector3.BACK
				var arms := 1 if n > 2 else (2 + mini(anger, 1))
				for k in arms * 2 - 1 if n <= 2 else 1:
					R.rip(e.global_position + to.normalized() * 1.2, to.normalized().rotated(Vector3.UP, (k - (arms - 1)) * 0.42), 17.0, 1.35, 0.95, _hurt(DMG[id] * 1.15),
						{"col": _col(), "by": e, "spread": 2.6, "dps": _hurt(6.0)})
		"matron":   # a ring of spores closes round you, with one gap: she throws them from her hands
			_wind(0.5)
			for p in targets():
				var gap := randi() % 8
				for i in 8:
					if i != gap:
						var at: Vector3 = R.ahead(p, 0.3) + Vector3(cos(i * TAU / 8.0), 0, sin(i * TAU / 8.0)) * 4.4
						Fx.lob(_main(), e.global_position + Vector3(0, e.center_y * 2.0, 0), at, _col(), 0.95)
						R.zone(at, 1.7, 0.95, _hurt(DMG[id]), {"col": _col(), "by": e, "pool": 2.6, "dps": _hurt(6.0)})
				R.zone(p.global_position, 2.2, 1.9, _hurt(DMG[id]), {"col": _col(), "by": e})
		"thorn":
			_wind(0.5)
			for k in (1 if n < 3 else 2):   # far enough out or right up against it is safe
				var r := 6.2 + k * 4.6
				var m := 11 + k * 6
				for i in m:
					var a := i * TAU / m + _turn
					R.zone(e.global_position + Vector3(cos(a) * r, 0, sin(a) * r), 2.1, 1.05 + k * 0.6, _hurt(DMG[id]), {"col": _col(), "by": e})
			_turn += 0.3
		"bile":
			_wind(0.5)
			for p in targets():
				R.zone(R.ahead(p, 0.7), 2.5, 1.15, _hurt(DMG[id]), {"col": _col(), "by": e, "pool": 4.0, "dps": _hurt(7.0)})
				for k in (1 if n == 1 else 2):
					var a := randf() * TAU
					R.zone(p.global_position + Vector3(cos(a), 0, sin(a)) * randf_range(3.5, 5.5), 2.2, 1.35, _hurt(DMG[id]), {"col": _col(), "by": e, "pool": 3.0, "dps": _hurt(7.0)})
		"maw":
			_wind(0.6)
			for p in targets():
				var to: Vector3 = R.ahead(p, 0.5) - e.global_position
				to.y = 0.0
				var dir := to.normalized()
				for k in (3 if _beat % 2 == 0 else 1):   # (something digs straight for you; every other time three of them)
					R.rip(e.global_position + dir * 1.6, dir.rotated(Vector3.UP, (k - (1 if _beat % 2 == 0 else 0)) * 0.5), 20.0, 1.4, 0.85, _hurt(DMG[id]), {"col": _col(), "by": e})
		"prophet" when _beat % 3 == 2:   # the ring of bone stands still, and pale light turns out of it
			_wind(3.3)   # (he stands still under it)
			R.beam({"at": R.floor_at(e.global_position, e.global_position.y), "y": e.center_y * 1.5, "yaw": randf() * TAU, "sweep": 1.3 * (1.0 if randf() < 0.5 else -1.0), "n": 3 if n < 3 else 4, "delay": 1.1, "secs": 2.3, "len": 20.0, "w": 0.45, "col": _col()}, _hurt(DMG[id]), e)
		"prophet":
			_wind(0.7)
			var arms := 4 if n < 3 else 6
			for k in arms:
				var a := _turn + k * TAU / arms
				for i in 5:
					R.zone(e.global_position + Vector3(cos(a), 0, sin(a)) * (2.6 + i * 2.7), 1.6, 1.1 + i * 0.06, _hurt(DMG[id]), {"col": _col(), "by": e})
			_turn += PI / arms
			if randf() < 0.5:
				R.call_small(e.global_position, 2 + n)
		"moth":
			e.art_pose("flare", 0.5)
			_run = 2.6
			_drop = 0.0
			for p in targets():   # and a fan of dust at each of them
				var keep = e.target
				e.target = p
				var from: Vector3 = e.global_position
				var aim: Vector3 = e._aim_at(from, 15.0, 0.5)
				for i in 3:
					e._hostile_shot(from, aim.rotated(Vector3.UP, (i - 1) * 0.2), 9.0, 15.0, 2.5, "spore")
				e.target = keep

## Dusk Moth: bombs fall under its path while the run lasts
const FLOOD_MOTH := 0.55   # softer while the rot is up: you have one cap to stand on, and everything else flies at you too
func _moth_run(R, delta: float) -> void:
	_run -= delta
	_drop -= delta
	if _drop <= 0.0:
		_drop = 0.34
		var at: Vector3 = e.global_position + Vector3(e.velocity.x, 0, e.velocity.z) * 0.4
		R.zone(Vector3(at.x, e.target.global_position.y, at.z), 2.0, 0.95, _hurt(DMG["moth"]) * (FLOOD_MOTH if R.main.round_ev.airborne() else 1.0), {"col": _col(), "by": e})

## A boss's extra pattern, each its own: the Matriarch's spores fall round everyone and stay, a crystal
## fires at everyone from the side, the Keeper's hands follow, the King cracks the ground open
func _boss_extra(R, n: int) -> void:
	_wind(0.7)
	for p in targets():
		match e.kind:
			"boss":
				for k in 3:
					var a := randf() * TAU
					R.zone(R.ahead(p, 0.6) + Vector3(cos(a), 0, sin(a)) * (0.0 if k == 0 else randf_range(3.6, 5.5)), 2.3, 1.1 + k * 0.2, _hurt(14.0), {"col": _col(), "by": e, "pool": 3.5, "dps": _hurt(7.0)})
			"boss2":
				var a := randf() * TAU
				var from: Vector3 = p.global_position + Vector3(cos(a), 0, sin(a)) * 9.0
				var to: Vector3 = R.ahead(p, 0.4)
				e.arts._prism(from, atan2(to.x - from.x, to.z - from.z), 1.0, 0.4, 16.0)
			"boss3":
				e.tricks._hands_at(R, p, 3 + int(n > 2))
			_:
				var to: Vector3 = R.ahead(p, 0.5) - e.global_position
				to.y = 0.0
				R.rip(e.global_position + to.normalized() * 2.5, to, 26.0, 1.8, 1.0, _hurt(14.0), {"col": _col(), "by": e})

func _wind(secs: float) -> void:
	e._tell("moves", secs)

func _col() -> Color:
	return MINIS[id]["color"] if MINIS.has(id) else DungeonTheme.c("boss_trim")

func _enrage() -> void:
	var from: float = ENRAGE_LONG.get(e.kind, ENRAGE_BOSS) if e.is_boss() else ENRAGE_MINI
	if anger >= ENRAGE_MAX or age < from + anger * ENRAGE_STEP:
		return
	anger += 1
	e.power *= ENRAGE_POWER
	e.speed *= ENRAGE_SPEED
	Fx.shockwave(_main(), e.global_position + Vector3(0, 0.1, 0), 7.0, Color(1.0, 0.15, 0.1))
	Sfx.play("roar_beast", -4.0, 0.95 + anger * 0.06, e.global_position)
	if anger == 1:
		var who: String = e.title if e.title != "" else str(_main().boss_title)
		_main()._banner("%s IS ENRAGED\nIt grows stronger. Finish it" % who.to_upper(), 3.0)

# ---------------- Looks (every screen) ----------------
static func dress(enemy) -> void:
	if not MINIS.has(enemy.variant):
		return
	var M: Dictionary = MINIS[enemy.variant]
	var col: Color = M["color"]
	for mi in enemy.visual.find_children("*", "MeshInstance3D", true, false):   # its colour washes over the model
		if mi.mesh == null:
			continue
		for i in mi.mesh.get_surface_count():
			var src: Material = mi.get_active_material(i)   # (the ones with a body of their own have a shader: they keep their colours)
			if src is BaseMaterial3D:
				var m: BaseMaterial3D = src.duplicate()
				m.albedo_color = src.albedo_color.lerp(src.albedo_color * col * 1.7, 0.6)
				mi.set_surface_override_material(i, m)
	var top: float = enemy.center_y * 1.9
	var s: float = enemy.hit_r
	match enemy.variant:   # what they wear (all the others have bodies of their own)
		"moth":
			_worn(enemy, "moth_mantle", Vector3(0, 0.05 * s, 0.35 * s), 0.8 * s)
	var tag := Label3D.new()
	tag.text = str(M["name"]).to_upper()
	tag.font = preload("res://mush_ui.gd").font()
	tag.font_size = 22   # (the bar at the top has it big)
	tag.pixel_size = 0.012
	tag.modulate = col.lightened(0.35)
	tag.outline_size = 7
	tag.visibility_range_begin = 5.0   # (right at the camera it covered the screen)
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.position.y = top + (1.9 if enemy.variant == "prophet" else 1.0)
	enemy.add_child(tag)

const WEAR := "res://models/enemies/minis.glb"   # (tools/blender/mini_bodies.py)
static var _wear := {}
static var _wear_mat: ShaderMaterial
## Puts one on: at `at` in the enemy's own metres, on its head bone if it has one and `on_head`
static func _worn(enemy, what: String, at: Vector3, size: float, on_head := false) -> void:
	if _wear.is_empty() and ResourceLoader.exists(WEAR):
		var g: Node = (load(WEAR) as PackedScene).instantiate()
		for mi: MeshInstance3D in g.find_children("*", "MeshInstance3D", true, false):
			_wear[String(mi.name)] = mi.mesh
		g.free()
	if not _wear.has(what):
		return
	if _wear_mat == null:
		_wear_mat = ShaderMaterial.new()
		_wear_mat.shader = load("res://shaders/foe_grown.gdshader")
		_wear_mat.set_shader_parameter("detail", load("res://textures/boss_detail.png"))
		_wear_mat.set_shader_parameter("hero", Color(1.0, 0.95, 0.9))
	var n := MeshInstance3D.new()
	n.name = "Worn"
	n.mesh = _wear[what]
	n.material_override = _wear_mat
	var k: float = maxf(enemy.base_scale.x, 0.01)   # (the visual is scaled up)
	var x := Transform3D(Basis.from_scale(Vector3.ONE * size / k), at / k)
	var all: Array = enemy.visual.find_children("*", "Skeleton3D", true, false) if on_head else []
	var bone := -1
	if not all.is_empty():
		for i in all[0].get_bone_count():
			if bone < 0 and all[0].get_bone_name(i).to_lower().ends_with("head"):
				bone = i
	if bone < 0:   # (on the body itself, so it moves with it; a body in the round intro goes back to its pool without)
		var body = enemy.get("skin")
		(body if body != null else enemy.visual).add_child(n)
		n.transform = x
		return
	var att := BoneAttachment3D.new()
	enemy.visual.add_child(att)
	att.set_use_external_skeleton(true)
	att.set_external_skeleton(att.get_path_to(all[0]))
	att.bone_name = all[0].get_bone_name(bone)
	att.add_child(n)
	var rest: Transform3D = all[0].get_bone_global_rest(bone)
	var up: Node = all[0]
	while up != null and up != enemy.visual:
		if up is Node3D:
			rest = up.transform * rest
		up = up.get_parent()
	n.transform = rest.affine_inverse() * x
