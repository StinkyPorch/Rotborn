class_name Ledge
extends Node3D
## The upper level: a raised ring that runs all the way round the map, between the cliff
## at FLOOR and the outer walls at ARENA (14 m wide, 6.5 m up). One ramp climbs the
## cliff on each side. Until it is opened (40 coins with E at a ramp foot, or free at 150
## kills) an invisible barrier along the cliff edge keeps everyone off it.
## Once open you can walk to the edge, look down on the ground floor and jump down
## (fall damage, player.gd). Up top you hit harder (high ground). Enemies follow you up
## the nearest ramp and walk round the ring's corners; flyers just fly up.
## Built by scenery.gd; main.gd handles E and the free unlock.
##
## Sides: 0 north (-Z), 1 east (+X), 2 south (+Z), 3 west (-X). Positions on a side use
## (along, depth): along runs along the cliff, depth is outward from the cliff edge
## (negative = out over the ground floor).

const FLOOR := Scenery.FLOOR
const ARENA := Scenery.ARENA
const H := Scenery.RING_H
const RAMP_W := 5.0
const RAMP_A0 := -14.0      # ramp foot (along): 42 m long now the ring is 13 m up (about 17 degrees)
const RAMP_A1 := 28.0       # ramp top
const RAMP_LANDING := 2.0   # flat bit at the top, level with the ring, so you can step straight on
const UNLOCK_COST := 40
const FREE_AT_KILLS := 150
const HIGH_GROUND_DMG := 1.2
const MID := (FLOOR + ARENA) * 0.5   # the ring's center line

static var current: Ledge

var unlocked := false
var T: Dictionary
var _barriers: Array = []    # collision bodies along the cliff edge (removed on unlock)
var _veils: Array = []       # glowing film over each ramp top
var _top_mat: Material       # the floor look, also used on the ramps' walking surface

func _enter_tree() -> void:
	current = self

func _exit_tree() -> void:
	if current == self:
		current = null

static func normal(side: int) -> Vector3:
	return [Vector3(0, 0, -1), Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(-1, 0, 0)][side]

static func tangent(side: int) -> Vector3:
	return [Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(-1, 0, 0), Vector3(0, 0, -1)][side]

static func side_point(side: int, along: float, depth: float, y: float = 0.0) -> Vector3:
	return normal(side) * (FLOOR + depth) + tangent(side) * along + Vector3(0, y, 0)

## Caves cut into the cliff under the ring (scenery.gd _pick_grottos chooses them before
## build). Each: {side, along (centre), width, depth (into the rock), height}. The side's solid
## block is split into pieces around them.
var grottos: Array = []

## The solid pieces of side i: boxes in (along, y, depth) space as [center, size]
func _side_pieces(i: int, len: float, w: float) -> Array:
	var cuts: Array = []
	for g in grottos:
		if g["side"] == i:
			cuts.append(g)
	cuts.sort_custom(func(a, b): return a["along"] < b["along"])
	var out: Array = []
	var a := -len * 0.5
	for g in cuts:
		var a0: float = g["along"] - g["width"] * 0.5
		var a1: float = g["along"] + g["width"] * 0.5
		var d: float = g["depth"]
		var hc: float = g["height"]
		out.append([Vector3((a + a0) * 0.5, H * 0.5, w * 0.5), Vector3(a0 - a, H, w)])
		out.append([Vector3(g["along"], H * 0.5, (d + w) * 0.5), Vector3(a1 - a0, H, w - d)])              # behind it
		out.append([Vector3(g["along"], (hc + H) * 0.5, d * 0.5), Vector3(a1 - a0, H - hc, d)])           # its roof
		a = a1
	out.append([Vector3((a + len * 0.5) * 0.5, H * 0.5, w * 0.5), Vector3(len * 0.5 - a, H, w)])
	return out

func build(theme: Dictionary, top_mat: Material) -> void:
	T = theme
	_top_mat = top_mat if top_mat != null else Gfx.material(T["floor_b"], false)
	var w := ARENA - FLOOR
	for i in 4:
		# the ring itself: one solid block per side (they overlap in the corners)
		var body := StaticBody3D.new()
		add_child(body)
		var len := ARENA * 2.0 if i % 2 == 0 else FLOOR * 2.0
		var size := Vector3(len, H, w) if i % 2 == 0 else Vector3(w, H, len)
		body.position = normal(i) * (FLOOR + w * 0.5) + Vector3(0, H * 0.5, 0)
		for pc in _side_pieces(i, len, w):   # solid rock, with any cliff caves left hollow
			var c: Vector3 = pc[0]
			var sz: Vector3 = pc[1]
			var cs := CollisionShape3D.new()
			var bs := BoxShape3D.new()
			bs.size = Vector3(sz.x, sz.y, sz.z) if i % 2 == 0 else Vector3(sz.z, sz.y, sz.x)
			cs.shape = bs
			cs.position = side_point(i, c.x, c.z, c.y) - body.position
			body.add_child(cs)
		var top := MeshInstance3D.new()   # walkable top, same floor look as the ground
		top.mesh = Gfx.box(Vector3(size.x, 0.1, size.z))
		top.position = Vector3(0, H * 0.5 - 0.04, 0)
		top.material_override = _top_mat
		body.add_child(top)
		_build_ramp(i)
		_build_barrier(i, len)
		for a in [-36.0, 0.0, 36.0]:   # a few lights along the ring so it isn't a black shelf
			var o := OmniLight3D.new()
			o.light_color = T["light"]
			o.light_energy = 1.2
			o.omni_range = 14.0
			o.position = side_point(i, a, w * 0.5, H + 3.5)
			add_child(o)

# Ramp: a solid wedge against the cliff, rising along it from RAMP_A0 to RAMP_A1
func _build_ramp(side: int) -> void:
	var d0 := -RAMP_W
	var d1 := 0.4   # tucks into the cliff
	var am := RAMP_A1 - RAMP_LANDING   # the slope ends here; a flat landing level with the ring follows
	var pts := PackedVector3Array([
		side_point(side, RAMP_A0, d0), side_point(side, RAMP_A0, d1),
		side_point(side, RAMP_A1, d0), side_point(side, RAMP_A1, d1),
		side_point(side, RAMP_A1, d0, H), side_point(side, RAMP_A1, d1, H),
		side_point(side, am, d0, H), side_point(side, am, d1, H)])
	var body := StaticBody3D.new()
	add_child(body)
	var cs := CollisionShape3D.new()
	var cps := ConvexPolygonShape3D.new()
	cps.points = pts
	cs.shape = cps
	body.add_child(cs)
	# walking surface in the floor's look; the sides and the tall end face are cliff rock
	# (scenery.gd textures anything in the wall color)
	var walk := MeshInstance3D.new()
	walk.mesh = _wedge_mesh(pts, [[0, 1, 7], [0, 7, 6], [6, 7, 5], [6, 5, 4]])
	walk.material_override = _top_mat
	walk.layers = 1 | Scenery.FLOOR_DECAL_LAYER
	body.add_child(walk)
	body.add_child(Gfx.part(_wedge_mesh(pts, [[0, 2, 3], [0, 3, 1], [2, 4, 5], [2, 5, 3], [0, 2, 4], [0, 4, 6], [1, 3, 5], [1, 5, 7]]), T["wall"]))
	# rock curb along the open side so the ramp reads as a path cut into the cliff
	var a := side_point(side, RAMP_A0, d0 - 0.1, 0.2)
	var b := side_point(side, am, d0 - 0.1, H + 0.2)
	var dir := (b - a).normalized()
	var z := dir.cross(Vector3.UP).normalized()
	var curb := Gfx.part(Gfx.box(Vector3(a.distance_to(b), 0.45, 0.45)), T["wall"], (a + b) * 0.5)
	curb.basis = Basis(dir, z.cross(dir), z)
	body.add_child(curb)

## The chosen faces of the wedge, each wound so it faces out (Godot draws clockwise faces)
func _wedge_mesh(p: PackedVector3Array, tris: Array) -> ArrayMesh:
	var center := Vector3.ZERO
	for v in p:
		center += v
	center /= p.size()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for t in tris:
		var a: Vector3 = p[t[0]]
		var b: Vector3 = p[t[1]]
		var c: Vector3 = p[t[2]]
		var n := (b - a).cross(c - a).normalized()
		if n.dot((a + b + c) / 3.0 - center) > 0.0:   # counter-clockwise from outside: swap
			var tmp := b
			b = c
			c = tmp
		else:
			n = -n
		for v in [a, b, c]:
			st.set_normal(n)
			st.add_vertex(v)
	return st.commit()

# Invisible wall along the cliff edge while the ring is closed, with a glowing film over
# the ramp top so you can see where the way up is.
## (2026-12-17 fix: the cliff's rock columns jut out up to 1.6 m and are flush with the ring
## top, and the barrier only ran along the cliff line. From a ramp top you could jump onto the
## columns and walk round the whole edge before paying. Now the barrier also covers the
## column tops, and a wall stands at each ramp's high end.)
const BARRIER_OUT := 1.9   # how far out over the ground floor the barrier reaches (m)

func _build_barrier(side: int, len: float) -> void:
	var b := StaticBody3D.new()
	add_child(b)
	_barriers.append(b)
	# [along from, along to, depth from, depth to, y from, y to]
	var a0 := RAMP_A0 - 1.5
	var a1 := RAMP_A1 + 1.5
	var boxes := [
		[-len * 0.5, a0, -BARRIER_OUT, 0.6, H, H + 8.0],   # over the column tops
		[a1, len * 0.5, -BARRIER_OUT, 0.6, H, H + 8.0],
		[a0, a1, 0.0, 0.6, H, H + 8.0],                     # over the ramp: just the cliff line
		[RAMP_A1 + 0.05, RAMP_A1 + 0.65, -RAMP_W - 1.0, 0.6, 0.0, H + 8.0],   # the ramp's high end
	]
	for x in boxes:
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		var length: float = x[1] - x[0]
		var depth: float = x[3] - x[2]
		bs.size = Vector3(length, x[5] - x[4], depth) if side % 2 == 0 else Vector3(depth, x[5] - x[4], length)
		cs.shape = bs
		cs.position = side_point(side, (x[0] + x[1]) * 0.5, (x[2] + x[3]) * 0.5, (x[4] + x[5]) * 0.5)
		b.add_child(cs)
	var glow: Color = T.get("accent", Color(0.4, 1.0, 0.7))
	var film := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(6.0, 3.2)
	film.mesh = q
	var fm := StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fm.cull_mode = BaseMaterial3D.CULL_DISABLED
	fm.albedo_color = Color(glow.r, glow.g, glow.b, 0.3)
	film.material_override = fm
	film.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var n := normal(side)
	film.transform = Transform3D(Basis(tangent(side), Vector3.UP, n), side_point(side, RAMP_A1 - 3.0, 0.2, H + 1.6))
	add_child(film)
	_veils.append(film)

## Opens the ring (paid or free). Returns false if it was already open.
func unlock() -> bool:
	if unlocked:
		return false
	unlocked = true
	for b in _barriers:
		b.queue_free()
	_barriers.clear()
	for v in _veils:
		Fx.burst(get_parent(), v.global_position, T.get("accent", Color.WHITE), 25, 6.0, 0.12)
		var tw: Tween = v.create_tween()
		tw.tween_property(v, "scale", Vector3(1, 0.01, 1), 0.6)
		tw.tween_callback(v.queue_free)
	_veils.clear()
	return true

## Foot of a ramp (where E opens the ring): the nearest one to p
func foot(p: Vector3 = Vector3.ZERO) -> Vector3:
	var best := Vector3.ZERO
	var bd := INF
	for i in 4:
		var f := foot_of(i)
		var d := f.distance_squared_to(p)
		if d < bd:
			bd = d
			best = f
	return best

func foot_of(side: int) -> Vector3:
	return side_point(side, RAMP_A0 - 1.5, -RAMP_W * 0.5)

func near_foot(p: Vector3) -> bool:
	var f := foot(p)
	return Vector2(p.x - f.x, p.z - f.z).length() < 3.0 and p.y < 1.5

## Walkable branch bridges out from the ring (scenery.gd _bridge_tree): [from, to, half width],
## both ends at ring height. They count as ring for high ground and enemy routing.
var bridges: Array = []

func on_bridge(p: Vector3) -> bool:
	for b in bridges:
		var a: Vector3 = b[0]
		var c: Vector3 = b[1]
		var ab := Vector2(c.x - a.x, c.z - a.z)
		var t := clampf(Vector2(p.x - a.x, p.z - a.z).dot(ab) / maxf(ab.length_squared(), 0.001), 0.0, 1.0)
		if Vector2(p.x - a.x - ab.x * t, p.z - a.z - ab.y * t).length() < b[2] + 0.4:
			return true
	return false

## Up on the ring (not on a ramp)? Its bridges and tree platforms count too.
func on_top(p: Vector3) -> bool:
	return p.y > H - 0.8 and (absf(p.x) > FLOOR - 0.2 or absf(p.z) > FLOOR - 0.2 or on_bridge(p))

# Which ramp p is on (its surface, not beside it) or at the foot of; -1 for none
func _on_ramp(p: Vector3) -> int:
	for i in 4:
		var along := p.dot(tangent(i))
		var depth := p.dot(normal(i)) - FLOOR
		if depth < -RAMP_W - 0.4 or depth > 0.4:
			continue
		if along > RAMP_A0 - 2.5 and along < RAMP_A0 + 1.0:
			return i   # at the foot
		if along < RAMP_A0 or along > RAMP_A1 + 0.3:
			continue
		var surface := H * clampf((along - RAMP_A0) / (RAMP_A1 - RAMP_A0), 0.0, 1.0)
		if p.y > surface - 0.8:
			return i
	return -1

## Enemy pathing. Player up on the ring and the enemy below: to the nearest ramp foot,
## up the ramp, onto the ring. Both on the ring: round the corners instead of walking off
## into the drop. Anything else goes straight (enemies just drop off the edge).
func waypoint(from: Vector3, goal: Vector3) -> Vector3:
	if not unlocked or not on_top(goal):
		return goal
	if on_top(from) or from.y > H - 0.8:   # up at ring height, even at the very top of a ramp
		return _ring_route(from, goal)
	var r := _on_ramp(from)
	if r >= 0:
		return side_point(r, RAMP_A1 - 1.0, 3.0, H)
	return _to_foot(from)

# Ground level, heading for the nearest ramp foot without walking into the ramp's side
# (from behind its high end the straight line runs along the cliff, through the ramp)
func _to_foot(from: Vector3) -> Vector3:
	var f := foot(from)
	var side := 0
	for i in 4:
		if foot_of(i).is_equal_approx(f):
			side = i
	var along := from.dot(tangent(side))
	var depth := from.dot(normal(side)) - FLOOR
	if along > RAMP_A0 - 0.5 and depth > -RAMP_W - 1.2:
		return side_point(side, clampf(along, RAMP_A0, RAMP_A1 + 4.0), -RAMP_W - 3.0)   # step out from the cliff first
	if along > RAMP_A0 + 0.5:
		return side_point(side, RAMP_A0 - 2.5, -RAMP_W - 1.0)   # then round the low end
	return f

func _ring_route(from: Vector3, goal: Vector3) -> Vector3:
	if not _crosses_hole(from, goal):
		return goal
	var best := goal
	var bd := INF
	for cx in [-1.0, 1.0]:
		for cz in [-1.0, 1.0]:
			var c := Vector3(cx * MID, from.y, cz * MID)
			if from.distance_to(c) < 1.5 or _crosses_hole(from, c):
				continue
			var d := from.distance_to(c) + c.distance_to(goal)
			if d < bd:
				bd = d
				best = c
	return best

func _crosses_hole(a: Vector3, b: Vector3) -> bool:
	for k in range(1, 10):
		var p := a.lerp(b, k / 10.0)
		if absf(p.x) < FLOOR - 0.5 and absf(p.z) < FLOOR - 0.5 and not on_bridge(p):
			return true
	return false
