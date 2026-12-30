extends Node3D
## A small lasting reason to be on each level (2026-12-23):
##   down    ore veins in the tunnels: a few hold coins each round, all of them during a rockfall
##   ground  blooms: walk through one for a little health and all your stamina; back every round
##   up      clear air (HIGH_Y and higher): your Shift, Ctrl and ability come back half as fast again
## And the puff caps: flat caps lying about the floor that float up on the rising rot (round_events.gd).
## Placed with the map's dice. The host hands things out and says what is ripe and how deep the caps sit.

const Looks := preload("res://ring_looks.gd")
const PUFFS := 9
const PUFF_R := 2.7
const SINK := 0.075           # a cap goes down this fast with someone on it...
const SINK_BACK := 0.2        # ...and up again
# Only while the rot is up (2026-12-26): small caps that sprout all over as it comes, a jump apart, somewhere
# else every time. They go under fast with someone on them: keep moving.
const PADS := 64
const PAD_R := [1.7, 2.0, 2.3]    # one size after another
const PAD_APART := 8.4            # middle to middle, at least
const PAD_OUT := 49.0
const PAD_SINK := 0.24
const PAD_GROW := 0.7
const ORE := 7
const ORE_RIPE := 3           # veins with coins in a round
const ORE_COINS := 2          # each, and one more every 10 rounds
const MOTHER_FROM := 6        # the mother vein, furthest from the ways out: full this round...
const MOTHER_EVERY := 3       # ...and every third, until the round ends. Coins, and an upgrade for every hero
const MOTHER_COINS := 6
const MOTHER_COL := Color(0.8, 0.55, 1.0)
const BLOOMS := 6
const BLOOM_HEAL := 0.1       # of full health
const HIGH_Y := 5.5
const CLEAR_AIR := 0.5        # extra cooldown recovery
var sc: Node3D
var puffs: Array = []         # {body, rest, sink}
var pads: Array = []          # {body, shape, look, r, rest, sink, on, grow}
var _pads_up := false
var things: Array = []        # [node, position, ripe, is ore]
var _round := -1
var _high := {}
var _t := 0.0
var _told := -1
var _mother := -1             # which of the things it is
var _say := 0.0

func build(scenery: Node3D) -> void:
	sc = scenery
	for ring in [[4, 24.0, 33.0], [PUFFS - 4, 36.0, 48.0]]:   # spread round the map, near and far
		var off := randf() * TAU
		for k in ring[0]:
			for tries in 24:
				var a: float = off + (k + randf_range(-0.3, 0.3)) * TAU / ring[0]
				var r: float = randf_range(ring[1], ring[2])
				var p := Vector3(clampf(cos(a) * r, -50, 50), 0, clampf(sin(a) * r, -50, 50))
				if sc._is_free(p, PUFF_R * 0.8) and sc.ground_y(p.x, p.z) < 0.05:
					_puff(p)
					break
	for k in PADS:
		_pad(PAD_R[k % PAD_R.size()])
	for tries in 80:
		if things.size() >= BLOOMS:
			break
		var p := Vector3(randf_range(-46, 46), 0, randf_range(-46, 46))
		if sc._is_free(p, 1.4) and not things.any(func(b): return b[1].distance_to(p) < 22.0):
			p.y = sc.ground_y(p.x, p.z)
			_thing(p, false)
			sc._reserve(p, 1.4, false)
	var tn = sc.tunnels
	if tn != null and not tn.cells.is_empty():
		var spots: Array = tn.find_spots()   # (in the nooks first: something to look in for; then along the walls)
		var cells: Array = tn.cells.keys().filter(func(c): return tn.cells[c]["ramp"] < 0)
		var step := maxf(cells.size() / float(ORE), 1.0)
		for k in mini(ORE, cells.size()):
			if spots.size() >= ORE:
				break
			var c: Vector2i = cells[int(k * step)]
			for dv: Vector2i in tn.DIRS:
				if not tn.cells.has(c + dv) and not tn.alcoves.has(c + dv):   # against a wall
					spots.append(tn._center(c, -tn.DEPTH) + Vector3(dv.x, 0, dv.y) * (tn.C * 0.5 - 0.65))
					break
		var deep := -1
		var far := 0.0
		for i in mini(spots.size(), ORE):
			var near := INF
			for r in tn.ramps:
				near = minf(near, (r["bottom"] as Vector3).distance_to(spots[i]))
			if near > far:
				far = near
				deep = i
		for i in mini(spots.size(), ORE):
			if i == deep and spots.size() > 3:
				_mother = things.size()
			_thing(spots[i], true, i == deep and spots.size() > 3)

func _puff(p: Vector3) -> void:
	var b := AnimatableBody3D.new()
	b.sync_to_physics = true
	b.position = p   # (before it goes in: set later, it stays at the middle of the map while the game is paused, on the title hero)
	add_child(b)
	Looks.puff(b)
	var cs := CollisionShape3D.new()
	var cy := CylinderShape3D.new()
	cy.radius = PUFF_R * 0.9
	cy.height = 0.42
	cs.shape = cy
	cs.position.y = 0.2
	for m in b.find_children("*", "MeshInstance3D", true, false):   # the dome you see (2026-12-26: you sank in up to the shins)
		var hull: ConvexPolygonShape3D = m.mesh.create_convex_shape(true, false)
		if hull != null and m.mesh is ArrayMesh:
			cs.shape = hull
			cs.transform = m.transform
			break
	b.add_child(cs)
	puffs.append({"body": b, "rest": p.y, "sink": 0.0})
	sc._reserve(p, PUFF_R, true)

func _pad(r: float) -> void:
	var b := AnimatableBody3D.new()
	b.sync_to_physics = false
	b.position = Vector3(0, -30, 0)
	var look := Node3D.new()
	b.add_child(look)
	Looks.pad(look, r)
	var cs := CollisionShape3D.new()
	cs.shape = _pad_shape(r, look)
	cs.disabled = true
	b.add_child(cs)
	b.visible = false
	add_child(b)
	pads.append({"body": b, "shape": cs, "look": look, "r": r, "rest": 0.0, "sink": 0.0, "on": false, "grow": 0.0})

static var _pad_shapes := {}
static func _pad_shape(r: float, look: Node3D) -> Shape3D:
	if not _pad_shapes.has(r):
		var s: Shape3D = null
		for m in look.find_children("*", "MeshInstance3D", true, false):
			if m.mesh is ArrayMesh:
				var hull: ConvexPolygonShape3D = m.mesh.create_convex_shape(true, false)
				if hull != null:
					var pts := hull.points
					for i in pts.size():
						pts[i] = m.transform * pts[i]   # (its size is in there)
					hull.points = pts
					s = hull
				break
		if s == null:
			s = CylinderShape3D.new()
			s.radius = r * 0.9
			s.height = 0.42
		_pad_shapes[r] = s
	return _pad_shapes[r]

## Host: where they come up this time. Nothing in the way from the floor to over the rot's highest, and not under anybody
func scatter(top: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	var space := get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	var cy := CylinderShape3D.new()
	cy.radius = 2.6
	cy.height = top + 1.6
	q.shape = cy
	q.collision_mask = 1
	var heroes: Array = Player.all_heroes(get_tree()).map(func(p): return p.global_position)
	for tries in 900:
		if out.size() >= PADS:
			break
		var p := Vector3(randf_range(-PAD_OUT, PAD_OUT), 0, randf_range(-PAD_OUT, PAD_OUT))
		var near := false
		for o in out:
			if Vector2(o.x - p.x, o.z - p.z).length_squared() < PAD_APART * PAD_APART:
				near = true
				break
		if near or heroes.any(func(h): return Vector2(h.x - p.x, h.z - p.z).length() < 3.2):
			continue
		p.y = sc.ground_y(p.x, p.z)
		if p.y > 0.6 or puffs.any(func(f): return Vector2(f["body"].position.x - p.x, f["body"].position.z - p.z).length() < 6.5):
			continue
		q.transform.origin = Vector3(p.x, 0.9 + cy.height * 0.5, p.z)
		if space.intersect_shape(q, 1).is_empty():
			out.append(p)
	return out

## They sprout (every screen)
func pads_up(at: PackedVector3Array) -> void:
	_pads_up = true
	for i in pads.size():
		var f: Dictionary = pads[i]
		f["on"] = i < at.size()
		f["grow"] = -randf() * 0.8   # (not all in the same moment)
		f["sink"] = 0.0
		if f["on"]:
			f["rest"] = at[i].y
			f["body"].position = at[i]
			f["look"].rotation.y = i * 2.4
			f["body"].reset_physics_interpolation()

func pads_down() -> void:
	_pads_up = false

func pad_spots() -> PackedVector3Array:
	var out := PackedVector3Array()
	for f in pads:
		if f["on"]:
			out.append(Vector3(f["body"].position.x, f["rest"], f["body"].position.z))
	return out

func _pads_tick(level: float, delta: float, heroes: Array) -> void:
	for f in pads:
		if not f["on"]:
			continue
		f["grow"] = f["grow"] + delta if _pads_up else minf(f["grow"], PAD_GROW) - delta
		var k := clampf(f["grow"] / PAD_GROW, 0.0, 1.0)
		var b: AnimatableBody3D = f["body"]
		if b.visible != (k > 0.0):
			b.visible = k > 0.0
		if f["shape"].disabled != (k < 0.6):
			f["shape"].disabled = k < 0.6
		if k <= 0.0:
			if not _pads_up:
				f["on"] = false
				b.position.y = -30.0
			continue
		if k < 1.0 or f["look"].scale.x != 1.0:
			f["look"].scale = Vector3.ONE * (1.0 if k >= 1.0 else maxf(0.02, ease(k, 0.4) * (1.0 + 0.25 * sin(k * PI))))
		_ride(f, f["r"], PAD_SINK, level, delta, heroes)

func _thing(p: Vector3, is_ore: bool, mother := false) -> void:
	var n := Node3D.new()
	add_child(n)
	n.position = p
	if mother:
		Looks.mother_vein(n, MOTHER_COL)
		n.set_meta("map_mark", MOTHER_COL)
	elif is_ore:
		Looks.ore(n)
	else:
		Looks.bloom(n)
	n.visible = not is_ore
	things.append([n, p, not is_ore, is_ore])

# ---------------- Puff caps ----------------
## The rot is at `level` now: float the caps on it. The host lets the loaded ones settle.
func float_to(level: float, delta: float) -> void:
	var heroes: Array = [] if Net.is_client() else Player.living(get_tree())
	for f in puffs:
		_ride(f, PUFF_R, SINK, level, delta, heroes)
	_pads_tick(level, delta, heroes)

func _ride(f: Dictionary, r: float, down: float, level: float, delta: float, heroes: Array) -> void:
	var b: AnimatableBody3D = f["body"]
	if not Net.is_client():
		var on := false
		for p in heroes:
			var d: Vector3 = p.global_position - b.global_position
			on = on or (d.y > -0.3 and d.y < 1.6 and d.x * d.x + d.z * d.z < r * r)
		f["sink"] = clampf(f["sink"] + (down if on else -SINK_BACK) * delta, 0.0, 0.9)
	b.position.y = maxf(f["rest"], level + 0.12 - f["sink"])

func sinks() -> PackedFloat32Array:
	return PackedFloat32Array((puffs + pads).map(func(f): return f["sink"]))

func set_sinks(a: PackedFloat32Array) -> void:
	for i in mini(a.size(), puffs.size() + pads.size()):
		(puffs[i] if i < puffs.size() else pads[i - puffs.size()])["sink"] = a[i]

func puff_tops() -> Array:
	return puffs.filter(func(f): return f["sink"] < 0.5).map(func(f): return f["body"].global_position + Vector3(0, 0.45, 0))

# ---------------- Ore and blooms ----------------
## Host: a new round's blooms and ore (every vein, when the roof comes down)
func ripen(all_ore: bool) -> void:
	var ore: Array = range(things.size()).filter(func(i): return things[i][3] and i != _mother)
	ore.shuffle()
	var some: Array = ore if all_ore else ore.slice(0, ORE_RIPE)
	for i in things.size():
		things[i][2] = not things[i][3] or i in some
	if _mother >= 0:
		var r: int = sc.get_parent().round_num
		things[_mother][2] = r >= MOTHER_FROM and r % MOTHER_EVERY == 0
		_say = 9.0 if things[_mother][2] else 0.0
	_show()

func _mask() -> int:
	var m := 0
	for i in things.size():
		m |= int(things[i][2]) << i
	return m

func _show() -> void:
	for o in things:
		o[0].visible = o[2]
	if _mother >= 0:   # (on the minimap while it is full)
		var n: Node3D = things[_mother][0]
		if n.visible and not n.is_in_group("proto_marks"):
			n.add_to_group("proto_marks")
		elif not n.visible and n.is_in_group("proto_marks"):
			n.remove_from_group("proto_marks")
	if Net.is_host() and _mask() != _told:
		_told = _mask()
		Net.event_all("finds", [_told])

func catch_up(id: int) -> void:
	Net.event_to(id, "finds", [_mask()])

func on_net(mask: int) -> void:
	for i in things.size():
		things[i][2] = mask & (1 << i) != 0
	_show()

func _physics_process(delta: float) -> void:
	var main = sc.get_parent()
	if main == null or main.get("player") == null:
		return
	for p in Player.living(get_tree()):   # clear air: each screen for the hero it moves, the host for abilities
		var up: bool = p.global_position.y > HIGH_Y and (absf(p.velocity.y) < 0.5 if p.net_puppet else p.is_on_floor())
		var id: int = p.get_instance_id()
		var was: float = _high.get(id, 0.0)
		_high[id] = minf(was + delta, 3.0) if up else maxf(was - delta * 0.4, 0.0)   # (lasts a few seconds after)
		if _high[id] <= 0.3:
			continue
		if was <= 0.3 and p.is_local:
			_popup_here(main, p.global_position + Vector3(0, 2.4, 0), "Clear air: moves come back faster")
		for i in 2:
			p.moves.cd[i] = maxf(0.0, p.moves.cd[i] - CLEAR_AIR * delta)
			p.moves._h_cd[i] = maxf(0.0, p.moves._h_cd[i] - CLEAR_AIR * delta)
		if not Net.is_client():
			p.ability_cd = maxf(0.0, p.ability_cd - CLEAR_AIR * delta)
	if Net.is_client():
		return
	if main.round_num != _round:
		_round = main.round_num
		ripen(false)
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.1
	if _mother >= 0 and things[_mother][2]:
		if not main.round_active and _say <= 0.0:
			things[_mother][2] = false
			_show()
		elif _say > 0.0 and main.round_active:
			_say -= 0.1
			if _say <= 0.0:
				main._banner("The mother vein is full\nDeep in the tunnels: an upgrade for everyone", 3.0)
	for p in Player.living(get_tree()):
		for o in things:
			if o[2] and o[1].distance_to(p.global_position) < 1.8:
				o[2] = false
				_show()
				if _mother >= 0 and o == things[_mother]:
					_take_mother(main, o[1])
				elif o[3]:
					_take_ore(main, o[1])
				else:
					_take_bloom(main, p, o[1])

## Only on this screen
func _popup_here(main, at: Vector3, text: String) -> void:
	var q: bool = Net.quiet
	Net.quiet = true
	Fx.popup(main, at, text, Color(0.7, 1.0, 0.95), 30, 0.6)
	Net.quiet = q

func _take_ore(main, at: Vector3) -> void:
	for k in ORE_COINS + int(main.round_num / 10.0):
		main._spawn_pickup("coin", at + Vector3(randf_range(-0.6, 0.6), 1.0, randf_range(-0.6, 0.6)))
	Fx.burst(main, at + Vector3(0, 0.8, 0), Color(1.0, 0.8, 0.3), 16, 5.0, 0.1)
	Sfx.play("ore", -3.0, 1.0, at)

## Three strong ones wake where you came from
func _take_mother(main, at: Vector3) -> void:
	for k in MOTHER_COINS + int(main.round_num / 2.0):
		main._spawn_pickup("coin", at + Vector3(randf_range(-1.0, 1.0), 1.0, randf_range(-1.0, 1.0)))
	Fx.burst(main, at + Vector3(0, 1.0, 0), MOTHER_COL, 40, 7.0, 0.14)
	Fx.shockwave(main, at + Vector3(0, 0.1, 0), 6.0, MOTHER_COL)
	Sfx.play("ore", 0.0, 0.7, at)
	Sfx.play("gift")
	for p in Player.living(get_tree()):
		main._offer(p, "pouch")
	var tn = sc.tunnels
	var c: Vector2i = tn.cell_of(at)
	for k in 3:
		main._spawn_enemy("grunt", 1, tn._center(c, -tn.DEPTH) + Vector3((k - 1) * 1.3, 0.1, (k % 2) * 1.2))

func _take_bloom(main, p, at: Vector3) -> void:
	p.hp = minf(p.max_hp, p.hp + p.max_hp * BLOOM_HEAL)
	p.stamina = p.STAMINA_MAX
	if main.is_remote(p):   # (their screen keeps their stamina)
		Net.event_to(p.net_peer, "event", ["breath", []])
	Fx.burst(main, at + Vector3(0, 0.8, 0), Color(1.0, 0.5, 0.7), 18, 4.0, 0.12)
	Fx.popup(main, at + Vector3(0, 2.0, 0), "+%d" % roundi(p.max_hp * BLOOM_HEAL), Color(1.0, 0.6, 0.75), 40)
	p._sfx("heal", -4.0)
