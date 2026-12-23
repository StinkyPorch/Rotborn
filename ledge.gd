class_name Ledge
extends Node3D
## The upper level: a raised ring that runs all the way round the map, between the cliff
## at FLOOR and the outer walls at ARENA (14 m wide, 6.5 m up). One ramp climbs the
## cliff on each side. Until it is opened (40 coins with E on the landing at a ramp top, or
## free at 150 kills) a heap of rubble blocks each ramp top and an invisible barrier along the
## cliff edge keeps everyone off it. A low rock wall runs along the whole inner edge.
## Once open you can walk to the edge, look down on the ground floor and jump down
## (fall damage, player.gd). Up top you hit harder (high ground). Enemies follow you up
## the nearest ramp and walk round the ring's corners; flyers just fly up.
## Built by scenery.gd; main.gd handles E and the free unlock.
##
## Sides: 0 north (-Z), 1 east (+X), 2 south (+Z), 3 west (-X). Positions on a side use
## (along, depth): along runs along the cliff, depth is outward from the cliff edge
## (negative = out over the ground floor).

const CavernKit := preload("res://cavern_kit.gd")   # Blender-made models
const FLOOR := Scenery.FLOOR
const ARENA := Scenery.ARENA
const H := Scenery.RING_H
const RAMP_W := 5.0
const RAMP_A0 := -14.0      # ramp foot (along): 42 m long now the ring is 13 m up (about 17 degrees)
const RAMP_A1 := 28.0       # ramp top
const RAMP_LANDING := 2.0   # flat bit at the top, level with the ring, so you can step straight on
const UNLOCK_COST := 40
const FREE_AT_KILLS := 150
const HIGH_GROUND_DMG := 1.0   # (2026-12-21: no damage bonus up top any more; was 1.2)
const MID := (FLOOR + ARENA) * 0.5   # the ring's center line

static var current: Ledge

var unlocked := false
var T: Dictionary
var _barriers: Array = []    # collision bodies along the cliff edge (removed on unlock)
var _piles: Array = []       # rubble barricade at each ramp top (crumbles on unlock)

## The way onto the ring from a ramp: the stretch of cliff edge (along) beside the ramp's top,
## where the ramp is close enough to ring height to step or jump across. The rubble pile
## blocks it while the ring is shut; the inner rim wall leaves it open.
const GATE_A0 := RAMP_A1 - 7.0
const GATE_A1 := RAMP_A1 + 0.6
## Low rock wall along the ring's inner edge (2026-12-19), so it's plain you can't hop from a
## ramp onto the ring round the barricade. Only the player bumps into it (physics layer 4), so
## enemies still drop off the edge to chase you, and once the ring is open you can jump it.
const RIM_H := 1.2
const RIM_T := 0.6
const RIM_LAYER := 1 << 3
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
	if CavernKit.has("Rim"):   # rough stones laid along the slope
		var stones: Array = []
		var n := int(a.distance_to(b) / 2.4)
		for k in n:
			var p := a.lerp(b, (k + 0.5) / n)
			stones.append([CavernKit.mesh("Rim", p), 0, Transform3D(curb.basis * Basis.from_scale(Vector3(a.distance_to(b) / n + 0.06, 0.52, 0.5)), p - curb.basis.y * 0.26)])
		curb.mesh = ArrayMesh.new()
		(curb.mesh as ArrayMesh).add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, Gfx._merge_arrays(stones, false))
		curb.transform = Transform3D.IDENTITY
	body.add_child(curb)

## The low rock wall along the inner edge of the ring (RIM_H high, RIM_T thick), broken into
## uneven blocks so it reads as rough rock, with gaps at each ramp top (GATE_A0..GATE_A1) and
## where the bridge-tree branches meet the ring. Called by scenery.gd once the bridges exist.
func build_rim() -> void:
	var body := StaticBody3D.new()
	body.collision_layer = RIM_LAYER   # only the player's mask has this layer (player.gd)
	body.collision_mask = 0
	add_child(body)
	for side in 4:
		# all of a side's blocks go into one mesh (the ring isn't merged by Gfx.bake): 4 draws in all
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var kit := CavernKit.has("Rim")
		var stones: Array = []   # [mesh, surface, place] of the Blender stones
		var gaps: Array = [Vector2(GATE_A0, GATE_A1)]
		for b in bridges:
			var a: Vector3 = b[0]
			var e: Vector3 = b[1]
			if a.is_equal_approx(e):
				continue   # a tree platform, not a branch
			var depth := e.dot(normal(side)) - FLOOR   # the branch's ring end, measured on this side
			var along := e.dot(tangent(side))
			if depth > -0.5 and depth < 4.0 and absf(along) < FLOOR + 1.0:
				gaps.append(Vector2(along - b[2] - 0.9, along + b[2] + 0.9))
		gaps.sort_custom(func(x, y): return x.x < y.x)
		# the runs of wall between the gaps, from corner to corner (corners overlap by RIM_T)
		var runs: Array = []
		var start := -FLOOR - RIM_T
		for g: Vector2 in gaps:
			if g.x > start:
				runs.append(Vector2(start, g.x))
			start = maxf(start, g.y)
		if start < FLOOR + RIM_T:
			runs.append(Vector2(start, FLOOR + RIM_T))
		for run: Vector2 in runs:
			# collision: one box for the run, a little taller than it looks
			var cs := CollisionShape3D.new()
			var bs := BoxShape3D.new()
			var length := run.y - run.x
			bs.size = Vector3(length, RIM_H + 0.2, RIM_T) if side % 2 == 0 else Vector3(RIM_T, RIM_H + 0.2, length)
			cs.shape = bs
			cs.position = side_point(side, (run.x + run.y) * 0.5, RIM_T * 0.5, H + (RIM_H + 0.2) * 0.5)
			body.add_child(cs)
			# looks: uneven blocks of wall rock along the run
			var a := run.x
			while a < run.y - 0.05:
				var w := minf(randf_range(1.6, 3.2), run.y - a)
				var h := RIM_H * randf_range(0.85, 1.12)
				var t := RIM_T * randf_range(0.9, 1.25)
				var xf := Transform3D(Basis(tangent(side), Vector3.UP, -normal(side)) * Basis(Vector3.UP, randf_range(-0.04, 0.04)),
					side_point(side, a + w * 0.5, RIM_T * 0.5 + randf_range(-0.08, 0.08), H + h * 0.5 - 0.05))
				if kit:
					stones.append([CavernKit.mesh("Rim", xf.origin), 0, xf * Transform3D(Basis.from_scale(Vector3(w + 0.08, h + 0.05, t * 1.12)), Vector3(0, -h * 0.5, 0))])
				else:
					st.append_from(Gfx.box(Vector3(w + 0.15, h, t)), 0, xf)
				a += w
		# plain wall color: scenery.gd's _texture_rock turns it into the cliffs' sediment rock
		var mi := MeshInstance3D.new()
		if kit:
			mi.mesh = ArrayMesh.new()
			(mi.mesh as ArrayMesh).add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, Gfx._merge_arrays(stones, false))
		else:
			mi.mesh = st.commit()
		mi.material_override = Gfx.material(T["wall"])
		body.add_child(mi)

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
	_build_barricade(side)

## Rubble heaped across the way onto the ring at a ramp top (2026-12-19: replaces the glowing
## film). Big boulders at the bottom, smaller ones stacked on top, two planks wedged across
## and a few mushrooms growing out of it. Looks only: the barrier above does the blocking.
## The boulders are the nature-kit rocks (scenery.gd gives them sediment rock).
func _build_barricade(side: int) -> void:
	var pile := Node3D.new()
	add_child(pile)
	_piles.append(pile)
	var span := GATE_A1 - GATE_A0
	# rows: [count, height range, depth range, y lift]
	var rows := [[5, Vector2(1.7, 2.3), Vector2(0.6, 2.0), 0.0],
		[4, Vector2(1.1, 1.5), Vector2(0.8, 1.8), 1.3],
		[3, Vector2(0.7, 1.0), Vector2(0.9, 1.6), 2.2]]
	for r in rows:
		var n: int = r[0]
		var hr: Vector2 = r[1]
		var dr: Vector2 = r[2]
		for k in n:
			var a := GATE_A0 + span * (k + 0.5) / n + randf_range(-0.4, 0.4)
			var h := randf_range(hr.x, hr.y)
			var p := side_point(side, a, randf_range(dr.x, dr.y), H - 0.15 + float(r[3]))
			var rk: Node3D = CavernFlora.placed(("Rock_Big_%d" % randi_range(1, 2)) if h > 1.6 else ("Rock_Medium_%d" % randi_range(1, 4)), h, p, randf() * TAU)
			if rk == null:
				rk = Gfx.part(Gfx.box(Vector3(h * 1.3, h, h * 1.1)), T["wall"], p + Vector3(0, h * 0.5, 0))
				rk.rotation = Vector3(randf_range(-0.15, 0.15), randf() * TAU, randf_range(-0.15, 0.15))
			pile.add_child(rk)
	# two planks wedged across the face of the heap, crossed, so it reads as "barred"
	var wood := Color(0.36, 0.25, 0.16)
	for k in 2:
		var mid := side_point(side, GATE_A0 + span * 0.5, 0.1 + 0.12 * k, H + 1.4)   # same centre: an X
		var plank := Gfx.part(Gfx.box(Vector3(span * 0.75, 0.32, 0.12)), wood, mid)
		# (tangent, up, -normal) is right-handed; with +normal the box would be mirrored inside out
		plank.basis = Basis(tangent(side), Vector3.UP, -normal(side)) * Basis(Vector3(0, 0, 1), 0.45 if k == 0 else -0.45)
		pile.add_child(plank)
	# a few glowing caps sprouting from the rubble
	var col := CavernFlora.palette(T)
	for k in 3:
		var m := CavernFlora.placed(["Mushroom_RedCap", "Mushroom_Common", "Mushroom_Oyster"][k], randf_range(0.5, 0.9),
			side_point(side, GATE_A0 + span * randf_range(0.15, 0.85), randf_range(0.4, 1.2), H + randf_range(1.6, 2.6)), randf() * TAU)
		if m != null:
			CavernFlora.glow_model(m, col, 0.4)
			pile.add_child(m)
	for mi in pile.find_children("*", "GeometryInstance3D", true, false):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON

## Opens the ring (paid or free). Returns false if it was already open.
func unlock() -> bool:
	if unlocked:
		return false
	unlocked = true
	for b in _barriers:
		b.queue_free()
	_barriers.clear()
	# the rubble crumbles: each piece shrinks and sinks into the ring top, in a cloud of dust
	for pile: Node3D in _piles:
		var k := 0
		for c in pile.get_children():
			if not (c is Node3D):
				continue
			var piece := c as Node3D
			if k % 3 == 0:
				Fx.burst(get_parent(), piece.global_position + Vector3(0, 0.6, 0), T.get("wall", Color(0.4, 0.35, 0.3)).lightened(0.25), 10, 5.0, 0.14)
			var tw: Tween = piece.create_tween()
			tw.set_parallel(true)
			tw.tween_property(piece, "position:y", piece.position.y - 2.2, 0.7).set_delay(k * 0.03).set_ease(Tween.EASE_IN)
			tw.tween_property(piece, "scale", piece.scale * 0.2, 0.7).set_delay(k * 0.03)
			k += 1
		get_tree().create_timer(1.2, false).timeout.connect(pile.queue_free)
	_piles.clear()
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

## Where you pay to open the ring (2026-12-19: moved from the ramp foot to the top): the flat
## landing at the head of each ramp, right in front of the rubble.
func gate_of(side: int) -> Vector3:
	return side_point(side, RAMP_A1 - 1.1, -RAMP_W * 0.5, H)

func near_gate(p: Vector3) -> bool:
	for i in 4:
		var g := gate_of(i)
		if Vector2(p.x - g.x, p.z - g.z).length() < 3.0 and p.y > H - 1.5 and p.y < H + 5.0:
			return true
	return false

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
	# 2026-12-20: the player standing on a ramp (most of all its top landing, where you pay to
	# open the ring) isn't "on the ring", so enemies used to walk straight at the spot under them
	# and pile up at the cliff's foot. The ramps are there before the ring opens, so this is too.
	var gr := _ramp_of(goal)
	if gr >= 0:
		return _to_ramp(from, goal, gr)
	if not unlocked or not on_top(goal):
		return goal
	var r := _on_ramp(from)
	if on_top(from) or (from.y > H - 0.8 and r < 0):   # up on the ring (a ramp's last metres are still the ramp)
		return _ring_route(from, goal)
	var best := _best_ramp(from, goal)
	if r >= 0 and (r == best or from.y > 0.8):   # (a ramp you only walk past doesn't count)
		# 2026-12-19: straight up the middle, and only turn onto the ring at the flat landing.
		# (Aiming at the ring from halfway up walked them into the cliff beside the ramp.)
		if from.dot(tangent(r)) > RAMP_A1 - 0.3:
			return side_point(r, RAMP_A1 + 1.0, 3.0, H)
		return side_point(r, RAMP_A1 + 1.0, -RAMP_W * 0.5, H)
	return _to_foot(from, best)

## Which ramp p stands on, up off the ground (its slope or the flat landing at the top), -1 for none
func _ramp_of(p: Vector3) -> int:
	if p.y < 1.5:
		return -1
	var am := RAMP_A1 - RAMP_LANDING
	for i in 4:
		var along := p.dot(tangent(i))
		var depth := p.dot(normal(i)) - FLOOR
		if depth < -RAMP_W - 0.5 or depth > 0.5 or along < RAMP_A0 or along > RAMP_A1 + 0.5:
			continue
		var surface := H * clampf((along - RAMP_A0) / (am - RAMP_A0), 0.0, 1.0)
		if p.y > surface - 1.2 and p.y < surface + 4.0:
			return i
	return -1

## Getting to a player who stands on ramp `gr`: on that ramp (or at its foot) straight at them,
## up on the ring round to its top landing and down, partway up another ramp carry on up to the
## ring first, and on the ground to that ramp's foot.
func _to_ramp(from: Vector3, goal: Vector3, gr: int) -> Vector3:
	var r := _on_ramp(from)
	if r == gr or _ramp_of(from) == gr:
		return goal
	if on_top(from) or (from.y > H - 0.8 and r < 0):
		var beside := side_point(gr, RAMP_A1 - 1.0, 2.0, H)   # the ring, right next to its landing
		if Vector2(from.x - beside.x, from.z - beside.z).length() < 2.5:
			return goal
		return _ring_route(from, beside)
	if r >= 0 and from.y > 0.8:
		if from.dot(tangent(r)) > RAMP_A1 - 0.3:
			return side_point(r, RAMP_A1 + 1.0, 3.0, H)
		return side_point(r, RAMP_A1 + 1.0, -RAMP_W * 0.5, H)
	return _to_foot(from, gr)

## The ramp that gets an enemy at `from` to `goal` (up on the ring) soonest: walk to its foot,
## climb it, then round the ring. (2026-12-19: they used to take the ramp nearest themselves
## and often came up on the far side, then had to walk round the whole ring.)
func _best_ramp(from: Vector3, goal: Vector3) -> int:
	var best := 0
	var bd := INF
	var gs := _loop_s(goal)
	for i in 4:
		var f := foot_of(i)
		var top := side_point(i, RAMP_A1 + 1.0, 3.0, H)
		var ds := absf(_loop_s(top) - gs)
		var d := Vector2(from.x - f.x, from.z - f.z).length() + (RAMP_A1 - RAMP_A0) + minf(ds, LOOP - ds)
		if d < bd:
			bd = d
			best = i
	return best

## Position along the ring's centre line (a square of half size MID), 0 .. LOOP, for distances
## round the ring. Starts at the (-, -) corner and runs along z = -MID first.
const LOOP := MID * 8.0
func _loop_s(p: Vector3) -> float:
	var x := clampf(p.x, -MID, MID)
	var z := clampf(p.z, -MID, MID)
	if absf(p.z) >= absf(p.x):
		return (x + MID) if p.z < 0.0 else (MID * 4.0 + MID - x)
	return (MID * 2.0 + z + MID) if p.x > 0.0 else (MID * 6.0 + MID - z)

# Ground level, heading for the nearest ramp foot without walking into the ramp's side
# (from behind its high end the straight line runs along the cliff, through the ramp)
func _to_foot(from: Vector3, side: int) -> Vector3:
	var f := foot_of(side)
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
			var ds := absf(_loop_s(c) - _loop_s(goal))   # the rest of the way round the ring (straight across, two corners tied and enemies paced between them for good)
			var d := from.distance_to(c) + minf(ds, LOOP - ds)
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
