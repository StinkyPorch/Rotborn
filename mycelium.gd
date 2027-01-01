class_name Mycelium
extends Node3D
## A few throbbing fungal roots (2027-01-01, the user's wish, then cut right back at the user's word: "way too much"). Keep it
## rare, thin and dim: three spots on the floor, round the obelisks, a strand or two at the ways down, on the cliffs and the bones.
## A heartbeat runs through them (shaders/mycelium.gdshader). Looks only: flat, nobody bumps into them, and none of the
## map's dice are used. They feel their way over what is really there with rays, a little each physics frame, so they
## are all grown a second or two after the map is up.

const TINT := preload("res://ring_models.gd").TINT
const CavernKit := preload("res://cavern_kit.gd")
const STEP := 0.42
const SIDES := 6
const BUDGET := 3500           # microseconds a frame
const SEES := 1 | (1 << 3)     # the ground, and the shapes that fit what you see (scenery.gd _fit_heroes)

var sc: Node3D
var hearts: Array = []         # where the bulbs on the floor are
var _dice := RandomNumberGenerator.new()
var _jobs: Array = []
var _mat: ShaderMaterial
var _rim_mat: ShaderMaterial
var _skip: Array[RID] = []
var _wait := 3
var _spots: Array = []
var _v := PackedVector3Array()
var _n := PackedVector3Array()
var _uv := PackedVector2Array()
var _uv2 := PackedVector2Array()
var _c := PackedColorArray()
var _i := PackedInt32Array()

func build(scenery: Node3D) -> void:
	sc = scenery
	_dice.seed = 4127
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://shaders/mycelium.gdshader")
	_mat.set_shader_parameter("noises", load("res://textures/caverns/noises.png"))
	_plan()

func _plan() -> void:
	for n in sc.find_children("*", "CollisionObject3D", true, false) + sc.toys.get_children():
		if n is Node3D and n != sc.ground_body:
			_spots.append(n.global_position)
	# bulbs on the open floor, well apart
	for k in 260:
		if hearts.size() >= 3:
			break
		var p := Vector3(_dice.randf_range(-1, 1), 0, _dice.randf_range(-1, 1)) * (Scenery.FLOOR - 7.0)
		if p.length() < 15.0 or not sc._is_free(p, 1.3) or _taken(p) or hearts.any(func(h): return h.distance_to(p) < 40.0):
			continue
		p.y = sc.ground_y(p.x, p.z)
		hearts.append(p)
		_jobs.append(_heart.bind(p))
	for q in sc.poi_spots:
		if q[0] != "obelisk":
			continue
		_jobs.append(_on_ruin.bind(q[0], q[1]))
	if sc.tunnels != null:
		for r in sc.tunnels.ramps:
			_jobs.append(_ramp.bind(r))
	for side in 4:
		for half in 2:
			_jobs.append(_cliff.bind(side, half))
		if CavernKit.has("RimShelf"):
			for k in 20:
				_jobs.append(_shelf.bind(side, k))
			for k in 9:
				_jobs.append(_grove.bind(side, k))
			_jobs.append(_plant.bind())
	if sc.ledge != null and sc.ledge.caves != null and sc.ledge.caves.giant != null:
		for k in 2:
			_jobs.append(_dragon.bind(sc.ledge.caves.giant, k))

## The bounce caps, flowers and the like stand in their own lists
func _taken(p: Vector3) -> bool:
	var hit := _spots.any(func(q): return Vector2(q.x - p.x, q.z - p.z).length() < 4.2)
	return hit

## The colour of the cliffs there: the four areas' own, running softly into each other round the ring
static func round_tint(p: Vector3) -> Color:
	var t := fposmod(atan2(p.x, -p.z) / (PI * 0.5), 4.0)
	var i := int(t)
	return TINT[i].lerp(TINT[(i + 1) % 4], smoothstep(0.25, 0.75, t - i))

func _physics_process(_delta: float) -> void:
	_wait -= 1
	if _wait > 0:
		return
	if _skip.is_empty():
		for b in get_tree().get_nodes_in_group(Scenery.WRAPS):   # (plain boxes round finer shapes: not what you see)
			if b is CollisionObject3D:
				_skip.append(b.get_rid())
		for b in get_tree().get_nodes_in_group("player"):
			if b is CollisionObject3D:
				_skip.append(b.get_rid())
	var t := Time.get_ticks_usec()
	while not _jobs.is_empty() and Time.get_ticks_usec() - t < BUDGET:
		(_jobs.pop_front() as Callable).call()
		_commit()
	if _jobs.is_empty():
		set_physics_process(false)

static func tint(p: Vector3) -> Color:
	return TINT[preload("res://cavern_regions.gd").at(p)]

# ---------------- What grows where ----------------
func _heart(p: Vector3) -> void:
	var hit := _ray(p + Vector3(0, 2.0, 0), p - Vector3(0, 1.0, 0))
	if hit.is_empty() or hit.normal.y < 0.8 or hit.position.y > p.y + 0.6:
		return
	var col := tint(p)
	var r := _dice.randf_range(0.36, 0.48)
	_bulb(hit.position, hit.normal, r, col, 0.0)
	var n := _dice.randi_range(3, 4)
	for k in n:
		var a := TAU * (k + _dice.randf_range(-0.3, 0.3)) / n
		var d := Vector3(cos(a), 0, sin(a))
		_root(hit.position + d * r * 0.5, hit.normal, d, _dice.randf_range(4.0, 7.5), r * 0.26, col, r * 0.5, Callable(), 1)

func _on_ruin(kind: String, at: Vector3) -> void:
	var col := tint(at)
	var tall: float = {"obelisk": 6.0, "colonnade": 4.5, "arch": 5.5}.get(kind, 3.0)
	var n: int = {"obelisk": 3, "ruinwall": 5, "colonnade": 5, "arch": 4, "rotunda": 4, "fallen": 3}.get(kind, 2)
	var turn := 1.0 if _dice.randf() < 0.5 else -1.0
	for k in n:
		var a := TAU * (k + _dice.randf() * 0.6) / n
		var d := Vector3(cos(a), 0, sin(a))
		var hit := _ray(at + d * 6.0 + Vector3(0, 0.35, 0), at + Vector3(0, 0.35, 0))
		if hit.is_empty() or absf(hit.normal.y) > 0.6:
			continue
		var side: Vector3 = Vector3.UP.cross(hit.normal).normalized()
		var wind := 0.75 if kind == "obelisk" else _dice.randf_range(-0.4, 0.4)
		_root(hit.position, hit.normal, Vector3.UP, _dice.randf_range(0.7, 1.25) * tall * (1.3 if kind == "obelisk" else 1.0), 0.15, col, 2.0,
			func(p: Vector3, nn: Vector3) -> Vector3: return Vector3.UP + Vector3.UP.cross(nn) * wind * turn if nn.y < 0.7 else Vector3(at.x - p.x, 0, at.z - p.z), 2)
		var g := _ray(hit.position + hit.normal * 0.5 + Vector3(0, 1, 0), hit.position + hit.normal * 0.5 - Vector3(0, 2, 0))
		if not g.is_empty():   # and away over the floor
			_root(g.position - hit.normal * 0.5, Vector3.UP, (hit.normal + side * _dice.randf_range(-0.6, 0.6)).normalized(), _dice.randf_range(1.5, 3.0), 0.11, col, 2.0, Callable(), 0)
	if kind == "obelisk":
		var tip := _ray(at + Vector3(0, 14, 0), at)
		if not tip.is_empty():   # a bulb sits on its point, like a lantern
			_bulb(tip.position - Vector3(0, 0.25, 0), Vector3.UP, 0.48, col, 9.0)

## Thick cords over the rim of a way down and along its walls
func _ramp(r: Dictionary) -> void:
	var dn := Vector3(r["dir"].x, 0, r["dir"].y)
	var side := Vector3(dn.z, 0, dn.x)
	var C: float = sc.tunnels.C
	var mid: Vector3 = sc.tunnels._center(r["cells"][1], 0.0)
	var col: Color = sc.tunnels.tint[r["cells"][0]].lerp(tint(mid), 0.5)
	for s: float in [-1.0, 1.0]:
		for k in 1:
			var at := mid + dn * C * _dice.randf_range(-0.9, 0.9) + side * s * (C * 0.5 + 2.2)
			var g := _ray(at + Vector3(0, 2.5, 0), at - Vector3(0, 1, 0))
			if g.is_empty():
				continue
			var goal := mid - dn * C * 1.5 - Vector3(0, 8.0, 0)
			var inn := -side * s
			_root(g.position, g.normal, inn, _dice.randf_range(5.0, 8.0), 0.11, col, 3.0,
				func(p: Vector3, _nn: Vector3) -> Vector3: return inn * (1.0 if p.y > -0.3 else 0.0) + (Vector3.DOWN + (goal - p).normalized() * 0.8 if p.y < 1.4 else Vector3.ZERO), 2)

## Down the cliffs from the ledge to the floor
func _cliff(side: int, half: int) -> void:
	var out := Ledge.normal(side)
	for k in 2:
		var along := (k + _dice.randf()) / 2.0 * (Scenery.FLOOR - 4.0) * (1.0 if half == 0 else -1.0)
		var y := _dice.randf_range(9.0, 24.0) if absf(along) > Ledge.LEDGE_HALF + 2.0 else _dice.randf_range(7.0, 11.0)
		var from := Ledge.side_point(side, along, -9.0, y)
		var hit := _ray(from, from + out * 24.0)
		if hit.is_empty():
			continue
		var col := round_tint(hit.position)
		for q in 1:
			var lean := _dice.randf_range(-0.5, 0.5)
			_root(hit.position, hit.normal, Vector3.DOWN, _dice.randf_range(6.0, 12.0), _dice.randf_range(0.12, 0.18), col, 0.0,
				func(_p: Vector3, nn: Vector3) -> Vector3: return Vector3.DOWN + Vector3.UP.cross(nn) * lean, 2)

## Great bracket fungi in two or three rows along the top of the cliffs, all the way round, and groves of thin caps on
## the ledges and the brink (models/caverns/rim.glb, tools/blender/rim_growth.py)
var _rim := {}   # model -> [[where, colour], ...]
func _shelf(side: int, k: int) -> void:
	var along := (k + _dice.randf_range(0.1, 0.9)) / 20.0 * 2.0 * (Scenery.FLOOR - 3.0) - (Scenery.FLOOR - 3.0)
	var by_ledge := absf(along) < Ledge.LEDGE_HALF + 2.0
	var y: float = [12.0, 17.5, 14.5, 21.0][k % 4] + _dice.randf_range(-1.6, 1.6)
	if by_ledge:
		y = _dice.randf_range(8.6, 11.2)   # (under the ledge's rim)
	var out := Ledge.normal(side)
	var from := Ledge.side_point(side, along, -16.0, y)
	var hit := _ray(from, from + out * 34.0)
	if hit.is_empty() or absf(hit.normal.y) > 0.75 or (hit.position - from).dot(out) < 9.0:
		return
	var size := _dice.randf_range(1.5, 2.6) if by_ledge else _dice.randf_range(1.9, 4.3)
	var away := (-out + Vector3(hit.normal.x, 0, hit.normal.z) * 0.7).normalized()
	var b := Basis(Vector3.UP, atan2(away.x, away.z) + _dice.randf_range(-0.25, 0.25)) * Basis(Vector3.RIGHT, _dice.randf_range(0.02, 0.16))
	_rim.get_or_add(CavernKit.mesh("RimShelf", hit.position), []).append([Transform3D(b.scaled(Vector3.ONE * size), hit.position - away * size * 0.05), round_tint(hit.position)])

func _grove(side: int, k: int) -> void:
	var along := (k + _dice.randf_range(0.1, 0.9)) / 9.0 * 2.0 * (Scenery.FLOOR - 6.0) - (Scenery.FLOOR - 6.0)
	var by_ledge := absf(along) < Ledge.LEDGE_HALF - 1.0
	var at := Ledge.side_point(side, along, _dice.randf_range(1.0, 4.0) if by_ledge else _dice.randf_range(2.0, 7.0), 36.0)
	var hit := _ray(at, at - Vector3(0, 27.0, 0))
	if hit.is_empty() or hit.normal.y < 0.55 or hit.position.y > 30.0:
		return
	var size := _dice.randf_range(2.2, 4.0) if by_ledge else _dice.randf_range(4.0, 8.5)
	var inn := -Ledge.normal(side)
	var b := Basis(Vector3.UP, atan2(inn.x, inn.z) + _dice.randf_range(-0.5, 0.5))
	_rim.get_or_add(CavernKit.mesh("RimGrove", hit.position), []).append([Transform3D(b.scaled(Vector3.ONE * size), hit.position), round_tint(hit.position)])

func _plant() -> void:   # (a side at a time, so what is behind you isn't drawn)
	if _rim_mat == null:
		_rim_mat = ShaderMaterial.new()
		_rim_mat.shader = load("res://shaders/cave_growth.gdshader")
		_rim_mat.set_shader_parameter("many", true)
	for mesh: Mesh in _rim:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = mesh
		mm.instance_count = _rim[mesh].size()
		for i in mm.instance_count:
			mm.set_instance_transform(i, _rim[mesh][i][0])
			mm.set_instance_custom_data(i, _rim[mesh][i][1])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = _rim_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
	_rim.clear()

## A few along the dragon's bones, for a little colour
func _dragon(giant: Node3D, k: int) -> void:
	var pts: Array = giant.pts
	var at := 9 + k * 13
	var col: Color = [TINT[1], TINT[2], TINT[3]][k].lerp(Color(1.0, 0.5, 0.2), 0.25)
	var top := _ray(pts[at] + Vector3(0, 6, 0), pts[at] - Vector3(0, 4, 0))
	if top.is_empty():
		return
	var along: Vector3 = (pts[at + 1] - pts[at - 1]).normalized()
	for q in 2:
		var way := along * (1.0 if q % 2 == 0 else -1.0)
		var swing := _dice.randf_range(-0.55, 0.55)
		_root(top.position, top.normal, way, _dice.randf_range(6.0, 10.0), 0.15, col, 0.3,
			func(_p: Vector3, nn: Vector3) -> Vector3: return way + nn.cross(way) * swing, 2)

# ---------------- Growing ----------------
func _ray(a: Vector3, b: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, b, SEES, _skip)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return {} if hit.is_empty() or not hit.collider is StaticBody3D or hit.normal.is_zero_approx() else hit

## Crawls `length` metres over whatever is there from p (surface normal n), heading d; `pull` says where it would rather go
func _root(p: Vector3, n: Vector3, d: Vector3, length: float, r: float, col: Color, from: float, pull: Callable, forks: int) -> void:
	var at: Array = [p]
	var up: Array = [n]
	var bend := 0.0
	var gone := 0.0
	while gone < length:
		bend = clampf(bend * 0.86 + _dice.randf_range(-0.17, 0.17), -0.34, 0.34)
		d = d.rotated(n, bend)
		if pull.is_valid():
			d = d.lerp((pull.call(p, n) as Vector3).normalized(), 0.35)
		d = d.slide(n)
		if d.length() < 0.05:
			break
		d = d.normalized()
		var hit := _ray(p + n * 0.12, p + n * 0.12 + d * (STEP + 0.1))   # a wall ahead: up it
		if hit.is_empty():
			hit = _ray(p + n * 0.35 + d * STEP, p - n * 0.55 + d * STEP)
			if hit.is_empty():   # over an edge
				hit = _ray(p - n * 0.3 + d * STEP, p - n * 0.3 - d * 0.2)
		if hit.is_empty() or _wet(hit.position):
			break
		var nn: Vector3 = hit.normal
		if nn.dot(n) < 0.95 and absf(nn.dot(d)) > 0.3:   # round the corner with it
			d = (d - n * 0.6 * signf(nn.dot(d))).slide(nn)
			d = d.normalized() if d.length() > 0.05 else nn.cross(Vector3.RIGHT).normalized()
		var was := p
		p = hit.position
		n = (n + nn * 1.5).normalized()
		gone += maxf(was.distance_to(p), 0.1)
		at.append(p)
		up.append(n)
		if forks > 0 and at.size() > 3 and _dice.randf() < 0.11:
			var s := 1.0 if _dice.randf() < 0.5 else -1.0
			var thin := r * lerpf(1.0, 0.35, gone / length) * 0.68
			_root(p, n, d.rotated(n, s * _dice.randf_range(0.5, 0.95)), (length - gone) * _dice.randf_range(0.4, 0.8), thin, col, from + gone, pull, forks - 1)
			n = n.normalized()
	if at.size() > 3:
		_cord(at, up, r, col, from)

func _wet(p: Vector3) -> bool:
	return false if p.y > 0.3 or p.y < -0.4 else sc.keepout.any(func(k): return k.z > 5.0 and Vector2(p.x - k.x, p.z - k.y).length() < k.z - 1.6)

func _cord(at: Array, up: Array, r: float, col: Color, from: float) -> void:
	var m := at.size()
	var soft := at.duplicate()
	for k in range(1, m - 1):
		soft[k] = (at[k] as Vector3) * 0.5 + (at[k - 1] + at[k + 1]) * 0.25
	var base := _v.size()
	var far := 0.0
	for k in m:
		if k > 0:
			far += (soft[k] as Vector3).distance_to(soft[k - 1])
		var t := float(k) / (m - 1)
		var rad := r * lerpf(1.0, 0.22, t) * (1.0 + 0.16 * sin(far * 3.1 + from) + 0.1 * sin(far * 7.3))
		var d: Vector3 = (soft[mini(k + 1, m - 1)] - soft[maxi(k - 1, 0)]).normalized()
		var side := d.cross(up[k]).normalized()
		var top := side.cross(d).normalized()
		var c: Vector3 = soft[k] + top * rad * 0.30
		for j in SIDES + 1:
			var a := TAU * j / SIDES - PI * 0.5   # (0.5 of the way round is its back)
			var o := top * sin(a) + side * cos(a)
			_v.append(c + o * rad)
			_n.append(o)
			_uv.append(Vector2(float(j) / SIDES, far))
			_uv2.append(Vector2(from + far, rad))
			_c.append(Color(col.r, col.g, col.b, 0.0))
	for k in m - 1:
		for j in SIDES:
			var q := base + k * (SIDES + 1) + j
			_i.append_array([q, q + 1, q + SIDES + 1, q + 1, q + SIDES + 2, q + SIDES + 1])

func _bulb(p: Vector3, n: Vector3, r: float, col: Color, from: float) -> void:
	var b := Basis(Quaternion(Vector3.UP, n)) if n.y > -0.99 else Basis(Vector3.RIGHT, PI)
	var rings := 7 if r > 0.25 else 4
	var segs := 12 if r > 0.25 else 7
	var base := _v.size()
	var odd := _dice.randf() * 9.0
	for k in rings + 1:
		var t := PI * 0.62 * k / rings
		for j in segs + 1:
			var a := TAU * j / segs
			var o := Vector3(sin(t) * cos(a), cos(t), sin(t) * sin(a))
			var lump := 1.0 + 0.10 * sin(a * 3.0 + odd) * sin(t) + 0.07 * sin(a * 5.0 - odd + t * 4.0) * sin(t)
			_v.append(p + b * (o * Vector3(1.0, 0.82, 1.0) * r * lump + Vector3(0, r * 0.12, 0)))
			_n.append((b * (o * Vector3(1.0, 1.2, 1.0))).normalized())
			_uv.append(Vector2(float(j) / segs * 2.0, t * r * 2.0 + odd))
			_uv2.append(Vector2(from, r * 0.45))
			_c.append(Color(col.r, col.g, col.b, 1.0))
	for k in rings:
		for j in segs:
			var q := base + k * (segs + 1) + j
			_i.append_array([q, q + segs + 1, q + 1, q + 1, q + segs + 1, q + segs + 2])

func _commit() -> void:
	if _v.is_empty():
		return
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = _v
	arr[Mesh.ARRAY_NORMAL] = _n
	arr[Mesh.ARRAY_TEX_UV] = _uv
	arr[Mesh.ARRAY_TEX_UV2] = _uv2
	arr[Mesh.ARRAY_COLOR] = _c
	arr[Mesh.ARRAY_INDEX] = _i
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mi := MeshInstance3D.new()
	mi.mesh = am
	mi.material_override = _mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	for a in [_v, _n, _uv, _uv2, _c, _i]:
		a.clear()
