extends Node3D
## Things on the floor that answer you (2026-12-23):
##   bounce caps      throw you up; land on another one without touching the floor and you go higher still
##   cannon flowers   stand in one, the petals close and it fires you across the map (from a ledge: to the middle)
##                    Coming down from either lands with a slam that hurts what's near
##   boom shrooms     touch one: it swells, then blows. Hurts enemies, and you if you stay; right beside it you're thrown up
##   snapjaws         turn after what comes near and swallow an enemy now and then
##   shroomlings      little ones that run from you; catch one for coins. They're back next round
##   shy shrooms      duck when you come close (looks only)
## Placed with the map's dice. Being thrown happens on the screen that moves the hero; the rest is the
## host's, who tells the others ("toy" events). All of it sleeps under the risen rot (round_events.gd).
## What upgrades do with them, and the ones that go with a hero: cavern_cards.gd.
## Models: models/caverns/toys.glb, made by tools/blender/cavern_toys.py.

const CavernKit := preload("res://cavern_kit.gd")
const Models := preload("res://ring_models.gd")
const Regions := preload("res://cavern_regions.gd")
const Crowd := preload("res://crowd.gd")
const PADS := 8
const PAD_R := 1.3
const PAD_TOUCH := PAD_R + 0.6   # (heroes: the cap is solid, so walking up against it counts too)
const PAD_UP := [15.0, 18.5, 22.0]     # first bounce, second, third and later
const PAD_COL := Color(0.35, 0.95, 0.85)
const CANNONS := 4                     # on the floor; the ledges have one each (ledge.gd)
const CANNON_R := 1.25
const CANNON_WAIT := 0.55              # standing in it this long fires it
const CANNON_COL := Color(1.0, 0.45, 0.75)
const FLY_SPEED := 27.0
const SLAM_R := 4.5
const SLAM := 0.45                     # of a common enemy's full health
const SMALL_SLAM := 0.4                # ...x this off a cap a hero left behind
const BOOMS := 6
const BOOM_TOUCH := 1.6
const BOOM_R := 5.5
const BOOM_DMG := 0.85
const BOOM_FUSE := 1.1
const BOOM_HURTS := [0.30, 0.12]   # (2027-01-01, the user's: it gets you too if you stay) share of your health: beside it, at its edge
const BOOM_REST := 25.0
const BOOM_COL := Color(1.0, 0.45, 0.15)
const BOOM_RING := Color(1.0, 0.24, 0.10)   # (red, as all that hurts you)
const SNAPS := 4
const SNAP_R := 3.2
const SNAP_REST := 6.0
const LINGS := 5
const LING_SEES := 7.0
const LING_RUN := 7.0
const LING_TIRED := 3.4
const SHIES := 14
const FAR := 55.0                      # nothing here is drawn further off than this

var sc: Node3D
var cards: Node3D          # cavern_cards.gd
var pads: Array = []       # {pos, node, hit}, and a hero's own (small_pad) with {id, by, life, grow} too
var cannons: Array = []    # {pos, to, node, petals, shut, apex, inside}
var booms: Array = []      # {pos, node, fuse (< 0: not lit), rest}
var snaps: Array = []      # {pos, head, up, low, yaw, rest, bite}
var lings: Array = []      # {pos, node, out, dir, run, t, show}
var shies: Array = []      # {pos, node, down}
var _fly := {}             # hero -> [cannon, metres flown]
var _in := {}              # hero -> seconds standing in a cannon
var _rest := {}
var _combo := {}
var _high := {}            # host: hero -> [seconds since a toy threw it, was it up]
var _said := {}
var _round := -1
var _tell := 0.0
var _slow := 0
var _t := 0.0

# ---------------- Placing ----------------
func build(scenery: Node3D) -> void:
	sc = scenery
	for p in _spots(BOOMS, 1.6, 16.0, 47.0, 11.0):
		_boom(p)
	for p in _spots(PADS, 1.7, 14.0, 47.0, 8.0):
		_pad(p)
	for p in _spots(CANNONS, 2.0, 22.0, 51.0, 30.0):
		var best := Vector3.INF
		for q in _spots(6, 1.8, 12.0, 44.0, 4.0, false):   # somewhere open, well away
			if q.distance_to(p) > 34.0 and (best == Vector3.INF or q.distance_to(p) < best.distance_to(p)):
				best = q
		if best != Vector3.INF:
			sc._reserve(best, 1.8, true)
			_cannon(p, best)
	for p in _spots(SNAPS, 1.3, 15.0, 47.0, 16.0):
		_snap(p)
	for p in _spots(SHIES, 0.9, 10.0, 54.0, 5.0):
		_shy(p)
	for i in LINGS:
		_ling()
	for g in find_children("*", "GeometryInstance3D", true, false):
		g.visibility_range_end = FAR
	cards = load("res://cavern_cards.gd").new()
	cards.toys = self
	cards.sc = sc
	add_child(cards)

## Up to `count` free places on the flat floor between two distances from the middle, `apart` from each other
func _spots(count: int, room: float, from: float, to: float, apart: float, keep := true) -> Array:
	var out: Array = []
	for tries in count * 60:
		if out.size() >= count:
			break
		var a := randf() * TAU
		var r := sqrt(randf()) * (to * 1.25 - from) + from
		var p := Vector3(cos(a) * r, 0, sin(a) * r)
		if maxf(absf(p.x), absf(p.z)) > to or sc.ground_y(p.x, p.z) > 0.05 or not sc._is_free(p, room) \
				or out.any(func(o): return o.distance_to(p) < apart) \
				or sc.glow_at.any(func(g): return Vector2(g.x - p.x, g.z - p.z).length() < room + 1.2):
			continue
		out.append(p)
		if keep:
			sc._reserve(p, room, true)
	return out

func _node(p: Vector3, yaw := 0.0) -> Node3D:
	var n := Node3D.new()
	n.position = p
	n.rotation.y = yaw
	add_child(n)
	return n

func _part(into: Node3D, model: String, mat: Material, at := Vector3.ZERO, size := Vector3.ONE, turn := 0.0) -> Node3D:
	var m: MeshInstance3D = CavernKit.node(model, mat, at, size, turn, into.global_position if into.is_inside_tree() else into.position)
	if m == null:   # (model missing: a plain glowing ball, so it can still be found)
		m = Gfx.part(Gfx.shared_sphere(0.4), Color(1.0, 0.7, 0.4), at + Vector3(0, 0.4, 0), true)
	into.add_child(m)
	return m

## The model in this colour, glowing this much
static var _mats := {}
static func _tinted(col: Color, glow: float) -> Material:
	var key := "%s%s" % [col.to_html(), glow]
	if not _mats.has(key):
		var m: ShaderMaterial = CavernKit.fungus(col, true).duplicate()
		m.set_shader_parameter("glow", glow)
		_mats[key] = m
	return _mats[key]

func _pad(p: Vector3) -> void:
	var n := _node(p)
	_part(n, "Bounce", _tinted(PAD_COL.darkened(0.25), 0.6), Vector3.ZERO, Vector3.ONE * (PAD_R / 1.5))
	pads.append({"pos": p, "node": n, "hit": 9.0})

## One a hero leaves behind (Pocket cap, cavern_cards.gd): on every screen, for a while
func small_pad(id: int, p: Vector3, by: int, life: float) -> void:
	var n := _node(p)
	_part(n, "Bounce", _tinted(PAD_COL.darkened(0.25), 0.6), Vector3.ZERO, Vector3.ONE * (PAD_R / 1.5) * 0.72)
	n.scale = Vector3.ONE * 0.01
	pads.append({"pos": p, "node": n, "hit": 9.0, "id": id, "by": by, "life": life, "grow": 0.0})

func _cannon(p: Vector3, to: Vector3) -> void:
	var n := _node(p)
	_part(n, "CannonBase", _tinted(CANNON_COL, 1.2))
	var petals: Array = []
	for k in 6:
		var arm := Node3D.new()
		arm.rotation.y = k * TAU / 6.0
		n.add_child(arm)
		var hinge := Node3D.new()
		hinge.position = Vector3(0, 0.12, -1.05)
		arm.add_child(hinge)
		_part(hinge, "CannonPetal", CavernKit.fungus(CANNON_COL, true), Vector3.ZERO, Vector3(1.15, 1.0, 1.0))
		petals.append(hinge)
	var ring := ItemKit.zone(1.7, CANNON_COL, true)
	ring.position.y = 0.1
	n.add_child(ring)
	cannons.append({"pos": p, "to": to, "node": n, "petals": petals, "shut": 0.0, "apex": -1.0, "kick": 9.0})
	_petals(cannons[-1])

func _boom(p: Vector3) -> void:
	var n := _node(p, randf() * TAU)
	var solid := Scenery.hero_body(self)   # (not on the node: that swells)
	var ball := _part(n, "Boom", Models._lit(BOOM_COL, 1.5))
	if ball is MeshInstance3D and (ball as MeshInstance3D).mesh != null:
		sc.fit(ball, solid)
	var ring := ItemKit.zone(BOOM_R, BOOM_RING, true)
	ring.position = p + Vector3(0, 0.08, 0)
	ring.visible = false
	add_child(ring)
	booms.append({"ring": ring, "pos": p, "node": n, "fuse": -1.0, "rest": 0.0, "solid": solid})

func _snap(p: Vector3) -> void:
	var n := _node(p, randf() * TAU)
	var mat: Material = CavernKit.fungus(Color(0.75, 0.95, 0.25), true)
	_part(n, "SnapStem", mat)
	var stem := CollisionShape3D.new()   # (the head swings about: only the stem is solid)
	var pole := CylinderShape3D.new()
	pole.radius = 0.28
	pole.height = 1.5
	stem.shape = pole
	stem.position = p + Vector3(0, 0.75, 0)
	Scenery.hero_body(self).add_child(stem)
	var head := Node3D.new()
	head.position = Vector3(0, 1.75, 0.1)
	n.add_child(head)
	var up := _part(head, "SnapUp", mat)
	var low := _part(head, "SnapLow", mat)
	snaps.append({"pos": p, "node": n, "head": head, "up": up, "low": low, "yaw": n.rotation.y, "rest": 0.0, "bite": 9.0, "look": Vector3.INF})

func _shy(p: Vector3) -> void:
	var n := _node(p, randf() * TAU)
	var area: int = Regions.at(p)
	var m := _part(n, "Shy", CavernKit.fungus(Models.TINT[area] if area >= 0 else PAD_COL, true), Vector3.ZERO, Vector3.ONE * randf_range(0.8, 1.2))
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shies.append({"pos": p, "node": n, "down": 0.0, "near": false})

func _ling() -> void:
	var n := _node(Vector3.ZERO)
	_part(n, "Ling", CavernKit.fungus([Color(1.0, 0.75, 0.25), Color(1.0, 0.5, 0.7), Color(0.5, 0.9, 1.0)][lings.size() % 3], true))
	n.visible = false
	lings.append({"pos": Vector3.ZERO, "node": n, "out": false, "dir": 0.0, "run": 0.0, "t": 0.0, "step": 0.0})

# ---------------- Every tick ----------------
func _main():
	var m = sc.get_parent()
	return m if m != null and m.get("player") != null and m.get("round_ev") != null else null

func _physics_process(delta: float) -> void:
	var main = _main()
	if main == null:
		return
	var rot: float = main.round_ev.level
	for p in Player.all_heroes(get_tree()):
		if not p.net_puppet:
			_move(main, p, rot, delta)
	cards.tick(main, rot, delta)
	if Net.is_client():
		return
	_slams(main, rot, delta)
	_tick_booms(main, rot)
	_tick_snaps(main, rot)
	_tick_lings(main, rot, delta)

## A hero this screen moves: bounce caps and cannons
func _move(main, p, rot: float, delta: float) -> void:
	var id: int = p.get_instance_id()
	_rest[id] = float(_rest.get(id, 0.0)) - delta
	if p.is_dead:
		_fly.erase(id)
		_in.erase(id)
		return
	if _fly.has(id):
		_flying(main, p, id, delta)
		return
	if rot > 0.0:
		_in.erase(id)
		return
	var at: Vector3 = p.global_position
	var inside := -1
	for i in cannons.size():
		var d: Vector3 = at - cannons[i]["pos"]
		if absf(d.y) < 1.0 and Vector2(d.x, d.z).length() < CANNON_R:
			inside = i
	if inside >= 0 and _rest[id] <= 0.0:
		_hint(main, p, "cannon", "Cannon flower: hold still")
		_in[id] = float(_in.get(id, 0.0)) + delta
		if _in[id] >= CANNON_WAIT:
			_in.erase(id)
			_fly[id] = [inside, 0.0]
			p._sfx("cannon", -4.0)
			Fx.burst(main, at + Vector3(0, 0.8, 0), CANNON_COL, 24, 9.0, 0.14)
		return
	_in.erase(id)
	if _rest[id] > 0.0:
		return
	for s in pads:
		var d: Vector3 = at - s["pos"]
		if s.get("grow", 1.0) < 1.0 or d.y < -0.4 or d.y > 0.9 or p.velocity.y > 1.0 or Vector2(d.x, d.z).length() > PAD_TOUCH:
			continue
		var n: int = 0 if p.is_on_floor() else mini(int(_combo.get(id, 0)), PAD_UP.size() - 1)
		_combo[id] = n + 1
		Ledge.throw(p, PAD_UP[n])
		_rest[id] = 0.35
		Fx.burst(main, at + Vector3(0, 0.4, 0), PAD_COL, 12 + n * 6, 5.0 + n * 2.0, 0.1)
		p._sfx("boing", -3.0, 1.0 + n * 0.16)
		_hint(main, p, "pad", "Bounce cap: land on another to go higher")
		return
	if p.is_on_floor():
		_combo[id] = 0

func _hint(main, p, what: String, text: String) -> void:   # once a run, only on this screen
	if p.is_local and not _said.has(what):
		_said[what] = true
		sc.finds._popup_here(main, p.global_position + Vector3(0, 2.6, 0), text)

func _path(c: Dictionary, f: float) -> Vector3:
	return (c["pos"] as Vector3).lerp(c["to"], f) + Vector3(0, 0.3 + 4.0 * f * (1.0 - f) * float(c["apex"]), 0)

func _flying(main, p, id: int, delta: float) -> void:
	var c: Dictionary = cannons[_fly[id][0]]
	if c["apex"] < 0.0:
		c["apex"] = _clear_apex(c)
	var long: float = maxf((c["pos"] as Vector3).distance_to(c["to"]), 24.0)
	_fly[id][1] += FLY_SPEED * delta
	var f: float = _fly[id][1] / long
	var was: Vector3 = p.global_position
	p.moves.stop()
	p._fall_top = was.y
	if f >= 1.0:
		_fly.erase(id)
		_rest[id] = 1.0
		p.global_position = c["to"] + Vector3(0, 0.3, 0)
		p.velocity = Vector3(0, -6, 0)
		p.soft_land = true
		p.jumps_left = p.max_jumps
		return
	p.global_position = _path(c, f)
	p.velocity = (p.global_position - was).limit_length(1.0) * 4.0   # (only so it looks the right way)

## The lowest arc that hits nothing. Same map, same answer on every screen
func _clear_apex(c: Dictionary) -> float:
	var space := get_world_3d().direct_space_state
	var ball := SphereShape3D.new()
	ball.radius = 0.6
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = ball
	q.collision_mask = 1
	var ex: Array[RID] = Player.hero_rids(get_tree()).duplicate()
	q.exclude = ex
	var best := 16.0
	var least := 999
	for apex: float in [8.0, 10.0, 12.0, 14.0, 16.0, 18.0]:
		c["apex"] = apex
		var hits := 0
		for k in range(3, 38):
			q.transform = Transform3D(Basis(), _path(c, k / 40.0) + Vector3(0, 1.0, 0))
			hits += int(not space.intersect_shape(q, 1).is_empty())
		if hits < least:
			least = hits
			best = apex
	return best

# ---------------- Host ----------------
## Coming down after a toy threw you: a slam. Seen from where heroes are, so it's the same for everyone's
func _slams(main, rot: float, delta: float) -> void:
	for p in main.players:
		var id: int = p.get_instance_id()
		if p.is_dead or rot > 0.0:
			_high.erase(id)
			continue
		var at: Vector3 = p.global_position
		var up: float = at.y - sc.ground_y(at.x, at.z)
		for s in pads + cannons + sc.rides.spins:
			var d: Vector3 = at - s["pos"]
			if d.y < 1.5 and d.y > -0.5 and Vector2(d.x, d.z).length() < s.get("r", 1.5) and not (_high.has(id) and _high[id][1]):
				_high[id] = [0.0, false, SMALL_SLAM if s.has("life") else 1.0]   # (Pocket cap: you have one every few seconds)
				break
		if not _high.has(id):
			continue
		var h: Array = _high[id]
		h[0] += delta
		if up > 2.6:
			h[1] = true
		if h[0] > 4.0 or (h[0] > 1.0 and not h[1]):
			_high.erase(id)
		elif h[1] and up < 0.7:
			_high.erase(id)
			if sc.rides.spins.any(func(c): return Vector2(at.x - c["pos"].x, at.z - c["pos"].z).length() < c["r"] + 0.1):
				continue   # (hopping on a spinning cap is not being thrown by it)
			var hard: float = h[2] * (2.0 if cards.has(p, "Meteor cap") > 0 else 1.0)
			Fx.shockwave(main, at + Vector3(0, 0.15, 0), SLAM_R, CANNON_COL)
			Fx.burst(main, at + Vector3(0, 0.3, 0), Color(0.75, 0.65, 0.5), 18, 7.0, 0.14)
			_sound(main, at, "land_slam", -3.0, 1.0)
			_blast(at, SLAM_R, SLAM * hard, p)

func _blast(at: Vector3, r: float, part: float, by = null) -> void:
	for e in get_tree().get_nodes_in_group("enemies"):
		var d: Vector3 = e.global_position - at
		if e.dead or absf(d.y) > 4.0 or Vector2(d.x, d.z).length() > r + e.hit_r:
			continue
		if by != null and is_instance_valid(by):   # (whose work it was: the kill is theirs)
			e.last_hit_by = by
		e.take_damage(e.max_hp * (part if not e.is_boss() and e.rank < 2 else part * 0.08))

func _sound(main, at: Vector3, what: String, db: float, pitch: float) -> void:
	if main.player.global_position.distance_to(at) < 32.0:
		Sfx.play(what, db, pitch, at)

func _touching(main, at: Vector3, r: float):
	for p in main.players:
		var d: Vector3 = p.global_position - at
		if not p.is_dead and d.y > -0.6 and d.y < 2.0 and Vector2(d.x, d.z).length() < r:
			return p
	return null

func _light(i: int, fuse: float, by = null) -> void:
	booms[i]["fuse"] = fuse
	booms[i]["by"] = by
	booms[i]["r"] = BOOM_R * (1.4 if by != null and is_instance_valid(by) and cards.has(by, "Blast cap") > 0 else 1.0)
	Net.event_all("toy", ["boom", i, fuse, booms[i]["r"]])

func _tick_booms(main, rot: float) -> void:   # (the clock itself runs in _process, on every screen)
	for i in booms.size():
		var b: Dictionary = booms[i]
		if b["fuse"] < 0.0:
			if b["rest"] <= 0.0 and rot <= 0.0 and not main.game_over:
				var who = _touching(main, b["pos"], BOOM_TOUCH)
				if who == null and not main.lings.near(b["pos"], BOOM_TOUCH):   # (or a rotling: rotling.gd)
					continue
				_light(i, BOOM_FUSE, who)
				_sound(main, b["pos"], "fuse", -3.0, 1.0)
			continue
		if b["fuse"] > 0.0:
			continue
		var at: Vector3 = b["pos"]
		var by = b.get("by")
		var wide: float = b.get("r", BOOM_R)
		var rest := BOOM_REST * (0.5 if wide > BOOM_R else 1.0)
		b["fuse"] = -1.0
		b["rest"] = rest
		Net.event_all("toy", ["gone", i, rest])
		Fx.shockwave(main, at + Vector3(0, 0.2, 0), wide, BOOM_COL)
		for k in 3:
			Fx.burst(main, at + Vector3(0, 0.6 + k * 0.9, 0), [BOOM_COL, Color(1.0, 0.85, 0.4), Color(0.5, 0.3, 0.25)][k], 22, 11.0 - k * 2.0, 0.2)
		_sound(main, at, "boom", -1.0, 0.95)
		_blast(at, wide, BOOM_DMG, by)
		for p in main.players:
			var off: Vector3 = p.global_position - at
			var gap := Vector2(off.x, off.z).length()
			if not p.is_dead and gap < wide and absf(off.y) < 3.0 and cards.has(p, "Blast cap") == 0:
				p._struck_hint = at
				p.hurt(p.max_hp * lerpf(BOOM_HURTS[0], BOOM_HURTS[1], gap / wide), null, "a boom shroom")
			if not p.is_dead and p.global_position.distance_to(at) < 2.4:
				Ledge.throw(p, 15.0)
		for k in booms.size():   # it sets off the next
			if booms[k]["fuse"] < 0.0 and booms[k]["rest"] <= 0.0 and booms[k]["pos"].distance_to(at) < 13.0 and k != i:
				_light(k, 0.35, by)

func _tick_snaps(main, rot: float) -> void:
	if rot > 0.0 or snaps.is_empty() or Engine.get_physics_frames() % 6 != 0:
		return
	for i in snaps.size():
		var s: Dictionary = snaps[i]
		if s["rest"] > 0.0:
			continue
		for e in Crowd.near(get_tree(), s["pos"], SNAP_R):
			if not is_instance_valid(e) or e.dead or e.burrowed or e.global_position.y > 3.0:
				continue
			on_net(["snap", i, e.global_position])
			Net.event_all("toy", ["snap", i, e.global_position])
			Fx.burst(main, e.global_position + Vector3(0, 0.8, 0), Color(0.75, 0.95, 0.25), 14, 5.0, 0.12)
			_sound(main, s["pos"], "snap", -2.0, 1.0)
			e.take_damage(e.max_hp * (1.0 if e.rank == 0 and not e.is_boss() else 0.15 if not e.is_boss() else 0.01))
			break

func _tick_lings(main, rot: float, delta: float) -> void:
	if main.round_num != _round:   # a new round: the caught ones are back
		_round = main.round_num
		for l in lings:
			if not l["out"]:
				for tries in 30:
					var p := Vector3(randf_range(-42, 42), 0, randf_range(-42, 42))
					if _open(p) and p.length() > 14.0:
						l["pos"] = p
						l["out"] = true
						break
	for l in lings:
		if not l["out"] or rot > 0.0:
			continue
		var at: Vector3 = l["pos"]
		if main.lings.near(at + Vector3(0, sc.ground_y(at.x, at.z), 0), 1.1):   # (they don't run from a rotling: one of them)
			_catch(main, null, l)
			continue
		var near = null
		var nd := LING_SEES
		var tame := false   # (Shroom piper: it runs to them)
		for p in main.players:
			var d: float = p.global_position.distance_to(at)
			var piper: bool = not p.is_dead and d < LING_SEES * 2.5 and cards.has(p, "Shroom piper") > 0
			if not p.is_dead and (d < nd or piper) and not (tame and not piper):
				nd = d
				near = p
				tame = piper
		l["t"] -= delta
		var pace := 0.0
		if near != null:
			if nd < 1.25:
				_catch(main, near, l)
				continue
			l["run"] = minf(l["run"] + delta, 5.0)
			var off: Vector3 = at - near.global_position
			l["dir"] = lerp_angle(l["dir"], atan2(off.x, off.z) + sin(l["run"] * 5.0) * 0.7, minf(1.0, delta * 8.0))
			pace = LING_RUN if fmod(l["run"], 5.0) < 2.6 or tame else LING_TIRED   # out of breath after a while
			if tame:
				l["dir"] = atan2(-off.x, -off.z) + sin(l["run"] * 5.0) * 0.3
		else:
			l["run"] = maxf(l["run"] - delta, 0.0)
			if l["t"] <= 0.0:   # potter about: walk a little, stand a little
				l["t"] = randf_range(1.0, 3.0)
				l["dir"] += randf_range(-1.4, 1.4)
				l["go"] = randf() < 0.6
			pace = 1.3 if l.get("go", false) else 0.0
		if pace <= 0.0:
			continue
		for turn: float in [0.0, 0.7, -0.7, 1.5, -1.5, 2.4, -2.4, PI]:
			var a: float = l["dir"] + turn
			var step := Vector3(sin(a), 0, cos(a))
			if _open(at + step * 0.6):
				l["dir"] = a
				l["pos"] = at + step * pace * delta
				break
	_tell -= delta
	if _tell <= 0.0 and Net.is_host() and not Net.ready_peers.is_empty():
		_tell = 0.1
		var a := PackedFloat32Array()
		for l in lings:
			a.append_array([l["pos"].x if l["out"] else INF, l["pos"].z])
		Net.event_all("toy", ["lings", a], false)

func _open(p: Vector3) -> bool:
	if maxf(absf(p.x), absf(p.z)) > 47.0:
		return false
	for k in sc.blockers:
		if Vector2(p.x - k.x, p.z - k.y).length_squared() < k.z * k.z:
			return false
	return true

func _catch(main, p, l: Dictionary) -> void:
	l["out"] = false
	var at: Vector3 = l["pos"] + Vector3(0, sc.ground_y(l["pos"].x, l["pos"].z), 0)
	for k in 1 + int(main.round_num / 10.0):
		main._spawn_pickup("coin", at + Vector3(randf_range(-0.5, 0.5), 0.9, randf_range(-0.5, 0.5)))
	Fx.burst(main, at + Vector3(0, 0.6, 0), Color(1.0, 0.85, 0.4), 20, 5.0, 0.1)
	Fx.popup(main, at + Vector3(0, 1.8, 0), "Gotcha!", Color(1.0, 0.9, 0.5), 36)
	Sfx.play("ready", -2.0, 1.0, at)
	cards.on_ling(main, p, at)

# ---------------- Co-op ----------------
func on_net(a: Array) -> void:
	match a[0]:
		"boom":
			booms[a[1]]["fuse"] = a[2]
			booms[a[1]]["r"] = a[3]
		"c":
			cards.on_net(a.slice(1))
		"vent":
			sc.rides.on_net(a)
		"gone":
			booms[a[1]]["fuse"] = -1.0
			booms[a[1]]["rest"] = a[2]
		"snap":
			snaps[a[1]]["rest"] = SNAP_REST
			snaps[a[1]]["bite"] = 0.0
			snaps[a[1]]["look"] = a[2]
		"lings":
			for i in mini(lings.size(), a[1].size() / 2):
				lings[i]["out"] = is_finite(a[1][i * 2])
				if lings[i]["out"]:
					lings[i]["pos"] = Vector3(a[1][i * 2], 0, a[1][i * 2 + 1])

func catch_up(id: int) -> void:
	sc.rides.catch_up(id)
	cards.catch_up(id)
	for i in booms.size():
		if booms[i]["rest"] > 0.0:
			Net.event_to(id, "toy", ["gone", i, booms[i]["rest"]])

# ---------------- Moving parts, on every screen ----------------
func _petals(c: Dictionary) -> void:
	var y: float = lerpf(-1.15, 0.33, c["shut"])   # open flat-ish .. closed over you
	if c["kick"] < 0.5:
		y -= sin(c["kick"] / 0.5 * PI) * 0.4
	for k in c["petals"].size():
		c["petals"][k].rotation.x = y + 0.05 * sin(_t * 1.7 + k * 1.1)

func _process(delta: float) -> void:
	var main = _main()
	if main == null:
		return
	_t += delta
	var eye: Vector3 = main.player.global_position
	var heroes: Array = main.players.filter(func(p): return not p.is_dead)
	for s in pads.duplicate():
		s["hit"] += delta
		if s.has("life"):
			s["life"] -= delta
			s["grow"] = move_toward(s["grow"], 1.0 if s["life"] > 0.3 else 0.0, delta * (2.0 if s["life"] > 0.3 else 4.0))
			if s["life"] <= 0.0:
				s["node"].queue_free()
				pads.erase(s)
				continue
		if s["hit"] > 0.35:
			for p in heroes:
				var d: Vector3 = p.global_position - s["pos"]
				if d.y > -0.4 and d.y < 0.9 and Vector2(d.x, d.z).length() < PAD_R:
					s["hit"] = 0.0
		var h: float = s["hit"]
		var y := 1.0 + 0.05 * sin(_t * 3.2 + s["pos"].x)
		if h < 0.9:
			y = 1.0 - 0.62 * exp(-h * 5.0) * cos(h * 17.0)
		s["node"].scale = Vector3(1.0 + (1.0 - y) * 0.28, y, 1.0 + (1.0 - y) * 0.28) * maxf(0.01, s.get("grow", 1.0))
	for c in cannons:
		if eye.distance_squared_to(c["pos"]) > FAR * FAR:
			continue
		c["kick"] += delta
		var on := false
		for p in heroes:
			var d: Vector3 = p.global_position - c["pos"]
			on = on or (absf(d.y) < 1.0 and Vector2(d.x, d.z).length() < CANNON_R)
		var was: float = c["shut"]
		c["shut"] = move_toward(was, 1.0 if on else 0.0, delta / (CANNON_WAIT if on else 0.18))
		if was > 0.9 and not on:
			c["kick"] = 0.0
		c["node"].scale = Vector3(1.0 + 0.12 * c["shut"], 1.0 - 0.15 * c["shut"], 1.0 + 0.12 * c["shut"])
		_petals(c)
	for b in booms:
		var size := 1.0 + 0.03 * sin(_t * 2.4 + b["pos"].z)
		if b["rest"] > 0.0:
			b["rest"] = maxf(0.0, b["rest"] - delta)
			size = clampf(1.0 - b["rest"] / 4.0, 0.0, 1.0)   # grows back over the last seconds
		elif b["fuse"] >= 0.0:
			b["fuse"] = maxf(0.0, b["fuse"] - delta)
			var f: float = 1.0 - b["fuse"] / BOOM_FUSE
			size = 1.0 + f * 0.55 + 0.1 * sin(f * f * 40.0)
		var lit: bool = b["fuse"] >= 0.0 and b["rest"] <= 0.0
		b["ring"].visible = lit
		if lit:
			var w: float = float(b.get("r", BOOM_R)) * minf(1.0, 0.3 + 3.0 * (1.0 - b["fuse"] / BOOM_FUSE))
			b["ring"].scale = Vector3(w, 1.0, w)
		b["solid"].collision_layer = Ledge.RIM_LAYER if b["rest"] <= 1.0 else 0
		b["node"].visible = size > 0.01
		b["node"].scale = Vector3.ONE * maxf(size, 0.01)
	_slow = (_slow + 1) % 12
	for i in snaps.size():
		_snap_moves(snaps[i], heroes, delta, _slow == i * 2)
	for i in shies.size():
		var s: Dictionary = shies[i]
		if i % 12 == _slow:
			s["near"] = heroes.any(func(p): return p.global_position.distance_squared_to(s["pos"]) < 10.0)
		var to := 1.0 if s["near"] else 0.0
		if s["down"] != to:   # down in a blink, up again carefully
			s["down"] = move_toward(s["down"], to, delta * (7.0 if s["near"] else 0.8))
			var k: float = 1.0 - s["down"]
			s["node"].scale = Vector3(1.0 - 0.35 * s["down"], maxf(0.06, k * k * (3.0 - 2.0 * k)), 1.0 - 0.35 * s["down"])
	for l in lings:
		var n: Node3D = l["node"]
		if not l["out"] or main.round_ev.level > 0.0:
			n.visible = false
			continue
		var to: Vector3 = l["pos"] + Vector3(0, sc.ground_y(l["pos"].x, l["pos"].z), 0)
		if not n.visible:
			n.visible = true
			n.position = to
		var went := Vector3(to.x - n.position.x, 0, to.z - n.position.z)
		var pos := n.position.lerp(to, minf(1.0, delta * 14.0))
		var v := Vector2(pos.x - n.position.x, pos.z - n.position.z).length() / maxf(delta, 0.001)
		l["step"] += delta * (3.0 + v * 2.2)
		if went.length() > 0.02:
			n.rotation.y = lerp_angle(n.rotation.y, atan2(went.x, went.z), minf(1.0, delta * 12.0))
		var hop := absf(sin(l["step"])) * clampf(v * 0.06, 0.0, 0.35)
		n.position = Vector3(pos.x, to.y + hop, pos.z)
		n.rotation.z = sin(l["step"]) * clampf(v * 0.05, 0.02, 0.22)
		n.scale = Vector3(1.0, 1.0 + hop * 0.5 + 0.03 * sin(_t * 3.0 + n.position.x), 1.0)

## The head follows what's near, snaps shut on it, chews, then opens again
func _snap_moves(s: Dictionary, heroes: Array, delta: float, look: bool) -> void:
	s["rest"] = maxf(0.0, s["rest"] - delta)
	s["bite"] += delta
	if look and s["bite"] > 0.8:
		s["look"] = Vector3.INF
		var best := 9.0
		for e in Crowd.near(get_tree(), s["pos"], best):
			if is_instance_valid(e) and not e.dead and e.global_position.distance_to(s["pos"]) < best:
				best = e.global_position.distance_to(s["pos"])
				s["look"] = e.global_position
		if s["look"] == Vector3.INF:   # nobody to eat: it looks at you
			for p in heroes:
				if p.global_position.distance_to(s["pos"]) < 8.0:
					s["look"] = p.global_position
	var head: Node3D = s["head"]
	var yaw: float = s["yaw"] + 0.5 * sin(_t * 0.7 + s["pos"].x)
	if s["look"] != Vector3.INF:
		yaw = atan2(s["look"].x - s["pos"].x, s["look"].z - s["pos"].z)
	s["node"].rotation.y = lerp_angle(s["node"].rotation.y, yaw, minf(1.0, delta * (18.0 if s["bite"] < 0.3 else 4.0)))
	var b: float = s["bite"]
	var gape := 0.42 + 0.08 * sin(_t * 2.1 + s["pos"].z)
	var lunge := 0.0
	if b < 0.35:   # out and shut
		lunge = sin(b / 0.35 * PI)
		gape = 0.95 * (1.0 - smoothstep(0.08, 0.2, b))
	elif s["rest"] > 1.0:
		gape = 0.06 + 0.1 * maxf(0.0, sin(_t * 9.0))   # chewing
	head.position = Vector3(0, 1.75 - 0.9 * lunge + 0.05 * sin(_t * 1.9 + s["pos"].x), 0.1 + 1.3 * lunge)
	s["node"].get_child(0).basis.y = Vector3(0, head.position.y / 1.75, (head.position.z - 0.1) / 1.75)   # (the stem bends after the head)
	head.rotation.x = 0.15 + 0.55 * lunge
	s["up"].rotation.x = -gape * 0.75
	s["low"].rotation.x = gape * 0.55
