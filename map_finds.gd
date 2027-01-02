extends Node3D
## A small lasting reason to be on each level (2026-12-23):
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
const PAD_OUT := 54.0
const PAD_SINK := 0.24
const PAD_GROW := 0.7
const BLOOMS := 6
const BLOOM_HEAL := 0.1       # of full health
const HIGH_Y := 5.5
const CLEAR_AIR := 0.5        # extra cooldown recovery
var sc: Node3D
var puffs: Array = []         # {body, rest, sink}
var pads: Array = []          # {body, shape, look, r, rest, sink, on, grow}
var _pads_up := false
var dry: Array = []           # [middle, radius] of the dry ring (round_events.gd "island")
var bursting := false         # the caps swell under you and burst (round_events.gd "burst")
const FUSE := 1.9             # seconds on one till it does...
const GONE := 5.0             # ...and till it has grown back
const POP := 9.0              # "sink" of one that has burst
var things: Array = []        # [node, position, ripe]
var _round := -1
var _high := {}
var _t := 0.0
var _told := -1

func build(scenery: Node3D) -> void:
	sc = scenery
	for ring in [[4, 25.0, 37.0], [PUFFS - 4, 40.0, 53.0]]:   # spread round the map, near and far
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
			_thing(p)
			sc._reserve(p, 1.4, false)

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
		if m.mesh is ArrayMesh:
			var hull := ConvexPolygonShape3D.new()
			hull.points = Gfx.STORE.hull(m.mesh)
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
				var pts: PackedVector3Array = Gfx.STORE.hull(m.mesh)
				if not pts.is_empty():
					s = ConvexPolygonShape3D.new()
					s.points = m.transform * pts   # (its size is in there)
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
		var there: bool = f["sink"] < POP
		if b.visible != (k > 0.0 and there):
			b.visible = k > 0.0 and there
		if f["shape"].disabled != (k < 0.6 or not there):
			f["shape"].disabled = k < 0.6 or not there
		if k <= 0.0:
			if not _pads_up:
				f["on"] = false
				b.position.y = -30.0
			continue
		if k < 1.0 or f["look"].scale.x != 1.0 and not bursting:
			f["look"].scale = Vector3.ONE * (1.0 if k >= 1.0 else maxf(0.02, ease(k, 0.4) * (1.0 + 0.25 * sin(k * PI))))
		_ride(f, f["r"], PAD_SINK, level, delta, heroes)

func _thing(p: Vector3) -> void:
	var n := Node3D.new()
	add_child(n)
	n.position = p
	Looks.bloom(n)
	things.append([n, p, true])

# ---------------- Puff caps ----------------
## The rot is at `level` now: float the caps on it. The host lets the loaded ones settle.
func float_to(level: float, delta: float) -> void:
	var heroes: Array = [] if Net.is_client() else Player.living(get_tree())
	for f in puffs:
		_ride(f, PUFF_R, SINK, level, delta, heroes)
	_pads_tick(level, delta, heroes)

func _ride(f: Dictionary, r: float, down: float, level: float, delta: float, heroes: Array) -> void:
	var b: AnimatableBody3D = f["body"]
	if not dry.is_empty() and Vector2(b.position.x - dry[0].x, b.position.z - dry[0].z).length() < dry[1] + r * 0.5:   # (it lies on the floor in there)
		b.position.y = move_toward(b.position.y, f["rest"], delta * 4.0)
		return
	if bursting:
		_swell(f, r, level, delta, heroes)
		return
	if f.has("gone"):   # (a flood of bursting caps is over)
		_dress(f, 0.0)
		f.erase("gone")
	if not Net.is_client():
		var on := false
		for p in heroes:
			var d: Vector3 = p.global_position - b.global_position
			on = on or (d.y > -0.3 and d.y < 1.6 and d.x * d.x + d.z * d.z < r * r)
		f["sink"] = clampf(f["sink"] + (down if on else -SINK_BACK) * delta, 0.0, 0.9)
	b.position.y = maxf(f["rest"], level + 0.12 - f["sink"])

## One that bursts: it floats, swells while someone is on it ("sink" 0 to 1), throws them up as it goes, and grows back
func _swell(f: Dictionary, r: float, level: float, delta: float, heroes: Array) -> void:
	var b: AnimatableBody3D = f["body"]
	b.position.y = maxf(f["rest"], level + 0.12)
	if not Net.is_client():
		if f["sink"] >= POP:
			f["back"] = float(f.get("back", GONE)) - delta
			if f["back"] <= 0.0 or not bursting:
				f["sink"] = 0.0
		elif b.position.y > f["rest"] + 0.3:   # (only once it floats)
			var on: Array = heroes.filter(func(p):
				var d: Vector3 = p.global_position - b.global_position
				return d.y > -0.3 and d.y < 1.6 and d.x * d.x + d.z * d.z < r * r)
			f["sink"] = maxf(0.0, f["sink"] + (delta / FUSE if not on.is_empty() else -delta * 0.5))
			if f["sink"] >= 1.0:
				f["sink"] = POP
				f["back"] = GONE
				for p in on:
					Ledge.throw(p, 14.0)
	_dress(f, f["sink"])

## How a bursting cap looks: 0 as always, up to 1 swelling, POP gone
func _dress(f: Dictionary, k: float) -> void:
	var b: AnimatableBody3D = f["body"]
	var gone := k >= POP
	if gone != f.get("gone", false):
		f["gone"] = gone
		if not f.has("look"):   # (the big puff caps: the pads' are switched in _pads_tick)
			b.visible = not gone
			for c in b.find_children("*", "CollisionShape3D", true, false):
				c.set_deferred("disabled", gone)
		if gone:
			var q: bool = Net.quiet   # (every screen sees to its own)
			Net.quiet = true
			Fx.burst(sc.get_parent(), b.global_position + Vector3(0, 0.4, 0), Color(1.0, 0.72, 0.25), 26, 8.0, 0.18)
			Net.quiet = q
	if gone or k == f.get("swell", 0.0):
		return
	f["swell"] = k
	var big := Vector3(1.0 + 0.16 * k * k, 1.0 + 0.9 * k * k, 1.0 + 0.16 * k * k) * (1.0 + 0.03 * k * sin(Time.get_ticks_msec() * 0.03))
	if f.has("look"):
		if f["grow"] >= PAD_GROW:
			f["look"].scale = big
		return
	for m in b.get_children():
		if m is Node3D and not m is CollisionShape3D:
			if not m.has_meta("full"):
				m.set_meta("full", m.scale)
			m.scale = m.get_meta("full") * big

func sinks() -> PackedFloat32Array:
	return PackedFloat32Array((puffs + pads).map(func(f): return f["sink"]))

func set_sinks(a: PackedFloat32Array) -> void:
	for i in mini(a.size(), puffs.size() + pads.size()):
		(puffs[i] if i < puffs.size() else pads[i - puffs.size()])["sink"] = a[i]

func puff_tops() -> Array:
	return puffs.filter(func(f): return f["sink"] < 0.5).map(func(f): return f["body"].global_position + Vector3(0, 0.45, 0))

# ---------------- Blooms ----------------
## Host: a new round's blooms
func ripen() -> void:
	for o in things:
		o[2] = true
	_show()

func _mask() -> int:
	var m := 0
	for i in things.size():
		m |= int(things[i][2]) << i
	return m

func _show() -> void:
	for o in things:
		o[0].visible = o[2]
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
		ripen()
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.1
	for p in Player.living(get_tree()):
		for o in things:
			if o[2] and o[1].distance_to(p.global_position) < 1.8:
				o[2] = false
				_show()
				_take_bloom(main, p, o[1])

## Only on this screen
func _popup_here(main, at: Vector3, text: String) -> void:
	var q: bool = Net.quiet
	Net.quiet = true
	Fx.popup(main, at, text, Color(0.7, 1.0, 0.95), 30, 0.6)
	Net.quiet = q

func _take_bloom(main, p, at: Vector3) -> void:
	var heal: float = p.max_hp * BLOOM_HEAL * sc.toys.cards.on_bloom(main, p, at)
	p.hp = minf(p.max_hp, p.hp + heal)
	p.stamina = p.STAMINA_MAX
	if main.is_remote(p):   # (their screen keeps their stamina)
		Net.event_to(p.net_peer, "event", ["breath", []])
	Fx.burst(main, at + Vector3(0, 0.8, 0), Color(1.0, 0.5, 0.7), 18, 4.0, 0.12)
	Fx.popup(main, at + Vector3(0, 2.0, 0), "+%d" % roundi(heal), Color(1.0, 0.6, 0.75), 40)
	p._sfx("heal", -4.0)
