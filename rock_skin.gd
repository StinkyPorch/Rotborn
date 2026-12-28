extends RefCounted
## One soft, continuous rock face round the whole map (2026-12-23), in place of the look of the hundreds of
## slabs and columns the cliffs are built from: no seams between pieces, tiers or corners. Collision stays
## with those pieces; the skin follows their fronts, smoothed. Looks only, none of the map's dice.
##   var s := RockSkin.new(); s.take(node) for each wall piece (frees it); then s.build(...)

const F := Scenery.FLOOR
const DEEP := Scenery.ARENA - Scenery.FLOOR
const TOP := Scenery.CEILING_Y
const TIER := Scenery.RING_H      # the ledges' floor: the face below and above it may lie far apart
const CELL := 1.0
const STEP := 3.0                 # fronts further apart than this are a corner, not a bump
var pieces: Array = [[], [], [], []]   # per side: [a0, a1, y0, y1, front]
var _n := int(F * 2.0 / CELL)
var _rows := int(TOP / CELL)
var _v := PackedVector3Array()
var _soft := FastNoiseLite.new()

func _init() -> void:
	_soft.seed = 77
	_soft.frequency = 0.075
	_soft.fractal_octaves = 3
	_soft.fractal_gain = 0.42

## Takes over a wall piece if it lies in the band between the cliff line and the outer wall
func take(mi: MeshInstance3D) -> bool:
	if mi.mesh == null:
		return false
	var box: AABB = mi.global_transform * mi.mesh.get_aabb()
	for i in 4:
		var n := Ledge.normal(i)
		var t := Ledge.tangent(i)
		var p := box.position
		var q := box.end
		var d0 := minf(p.dot(n), q.dot(n)) - F
		var d1 := maxf(p.dot(n), q.dot(n)) - F
		if d0 < -3.2 or d1 < 0.0 or d1 > DEEP + 3.0:
			continue
		pieces[i].append([minf(p.dot(t), q.dot(t)), maxf(p.dot(t), q.dot(t)), p.y, q.y, d0])
		mi.get_parent().remove_child(mi)
		mi.queue_free()
		return true
	return false

func _fronts(side: int) -> PackedFloat32Array:
	var d := PackedFloat32Array()
	d.resize(_n * _rows)
	d.fill(DEEP)
	for b in pieces[side]:
		var c0 := clampi(int(floor((b[0] + F) / CELL + 0.5)), 0, _n)
		var c1 := clampi(int(floor((b[1] + F) / CELL + 0.5)), 0, _n)
		var r0 := clampi(int(floor(b[2] / CELL + 0.5)), 0, _rows)
		var r1 := clampi(int(floor(b[3] / CELL + 0.5)), 0, _rows)
		for r in range(r0, r1):
			for c in range(c0, c1):
				d[r * _n + c] = minf(d[r * _n + c], b[4])
	# smooth it, but never across a corner
	for turn in 3:
		for axis in 2:
			var o := d.duplicate()
			for r in _rows:
				for c in _n:
					var v := o[r * _n + c]
					var s := v * 2.0
					var w := 2.0
					for k in [-2, -1, 1, 2]:
						var cc: int = c + (k if axis == 0 else 0)
						var rr: int = r + (k if axis == 1 else 0)
						if cc < 0 or cc >= _n or rr < 0 or rr >= _rows:
							continue
						var u := o[rr * _n + cc]
						if absf(u - v) < STEP:
							var kw := 1.4 if absi(k) == 1 else 0.7
							s += u * kw
							w += kw
					d[r * _n + c] = s / w
	return d

## Depth at a grid corner, seen from the cell (c, r): the cells round it that belong to the same face
func _at(d: PackedFloat32Array, c: int, r: int, gc: int, gr: int) -> float:
	var v := d[r * _n + c]
	var s := 0.0
	var w := 0.0
	for cc in [gc - 1, gc]:
		for rr in [gr - 1, gr]:
			if cc < 0 or cc >= _n or rr < 0 or rr >= _rows:
				continue
			var u := d[rr * _n + cc]
			if absf(u - v) < STEP:
				s += u
				w += 1.0
	return s / maxf(w, 1.0)

const VEIL_FROM := 17.0   # the haze (shaders/sky_veil.gdshader) lies on the faces above this
## start(): works it out on another core while the rest of the map is built; build(): puts it in
var _job := -1
var _made: Array = []   # per chunk: [arrays, the triangles under the haze]
func start(grottos: Array = []) -> void:
	_job = WorkerThreadPool.add_task(_work.bind(grottos), true)

func _work(grottos: Array) -> void:
	var chunks: Array = []
	for i in 4:
		var d := _fronts(i)
		var hole := Rect2()
		for g in grottos:
			if g["side"] == i:
				hole = Rect2(g["along"] - g["width"] * 0.5, -1.0, g["width"], g["height"] + 1.0)
		for part in 4:   # along: pieces the camera can skip
			_v = PackedVector3Array()
			for c in range(_n * part / 4, _n * (part + 1) / 4):
				for r in _rows:
					_cell(i, d, c, r, hole)
			chunks.append(_v)
	# one normal for each spot, shared by every face and chunk that meets there: no seams in the light
	var ids := {}
	var sums := PackedVector3Array()
	var refs: Array = []
	for v: PackedVector3Array in chunks:
		var ref := PackedInt32Array()
		ref.resize(v.size())
		for k in v.size():
			var key := Vector3i((v[k] * 50.0).round())
			var id: int = ids.get(key, -1)
			if id < 0:
				id = sums.size()
				ids[key] = id
				sums.append(Vector3.ZERO)
			ref[k] = id
		for k in range(0, v.size(), 3):
			var n := (v[k + 2] - v[k]).cross(v[k + 1] - v[k])
			for j in 3:
				sums[ref[k + j]] += n
		refs.append(ref)
	for i in chunks.size():
		var at := {}
		var vs := PackedVector3Array()
		var ns := PackedVector3Array()
		var ix := PackedInt32Array()
		var ref: PackedInt32Array = refs[i]
		for k in ref.size():
			if not at.has(ref[k]):
				at[ref[k]] = vs.size()
				vs.append(chunks[i][k])
				ns.append(sums[ref[k]].normalized())
			ix.append(at[ref[k]])
		if vs.is_empty():
			continue
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = vs
		arr[Mesh.ARRAY_NORMAL] = ns
		arr[Mesh.ARRAY_INDEX] = ix
		var hazy := PackedInt32Array()
		for k in range(0, ix.size(), 3):
			if maxf(vs[ix[k]].y, maxf(vs[ix[k + 1]].y, vs[ix[k + 2]].y)) > VEIL_FROM:
				hazy.append_array(ix.slice(k, k + 3))
		_made.append([arr, hazy])

func build(parent: Node3D, mat: Material, veil: Material = null) -> void:
	WorkerThreadPool.wait_for_task_completion(_job)
	for made: Array in _made:
		var arr: Array = made[0]
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var mi := MeshInstance3D.new()
		mi.mesh = am
		mi.material_override = mat
		mi.set_meta("skin", true)
		parent.add_child(mi)
		if veil == null:
			continue
		var hazy: PackedInt32Array = made[1]
		if hazy.is_empty():
			continue
		arr[Mesh.ARRAY_INDEX] = hazy
		var vm := ArrayMesh.new()
		vm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var vi := MeshInstance3D.new()
		vi.mesh = vm
		vi.material_override = veil
		vi.set_meta("skin", true)
		vi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(vi)

func _snap(v: float, a: float, b: float) -> float:   # the grid lines next to the temple's mouth lie on its edges
	if b > a:
		if absf(v - a) <= CELL * 0.5:
			return a
		if absf(v - b) <= CELL * 0.5:
			return b
	return v

func _cell(side: int, d: PackedFloat32Array, c: int, r: int, hole: Rect2) -> void:
	var a := [0.0, 0.0]
	var y := [0.0, 0.0]
	for k in 2:
		a[k] = _snap((c + k) * CELL - F, hole.position.x, hole.end.x)
		y[k] = _snap((r + k) * CELL, -1.0, hole.end.y) if hole.size.x > 0.0 else (r + k) * CELL
	if hole.has_point(Vector2((a[0] + a[1]) * 0.5, (y[0] + y[1]) * 0.5)):
		return
	var v := d[r * _n + c]
	var p: Array = []
	for q: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
		p.append([a[q.x], y[q.y], _at(d, c, r, c + q.x, r + q.y)])
	_quad(side, p[0], p[1], p[2], p[3])
	# corners: the face that joins this one to its neighbour, standing further forward
	if c + 1 < _n:
		var u := d[r * _n + c + 1]
		if absf(u - v) >= STEP:
			_bridge(side, p[1], p[2], [a[1], y[0], _at(d, c + 1, r, c + 1, r)], [a[1], y[1], _at(d, c + 1, r, c + 1, r + 1)])
	if r + 1 < _rows and absf(y[1] - TIER) < 0.1 and d[(r + 1) * _n + c] - v >= STEP:   # a ledge: just the lip, back to its floor
		_quad(side, p[3], p[2], [a[1], y[1], 0.4], [a[0], y[1], 0.4])
	elif r + 1 < _rows:
		var u := d[(r + 1) * _n + c]
		if absf(u - v) >= STEP:
			_bridge(side, p[2], p[3], [a[1], y[1], _at(d, c, r + 1, c + 1, r + 1)], [a[0], y[1], _at(d, c, r + 1, c, r + 1)])
	# the rim of the temple's mouth goes back into the rock
	if hole.size.x > 0.0 and y[0] < hole.end.y - 0.01:
		if absf(a[1] - hole.position.x) < 0.01:
			_quad(side, p[1], [a[1], y[0], 1.2], [a[1], y[1], 1.2], p[2])
		elif absf(a[0] - hole.end.x) < 0.01:
			_quad(side, [a[0], y[0], 1.2], p[0], p[3], [a[0], y[1], 1.2])
	elif hole.size.x > 0.0 and absf(y[0] - hole.end.y) < 0.01 and a[0] > hole.position.x - 0.01 and a[1] < hole.end.x + 0.01:
		_quad(side, [a[0], y[0], 1.2], [a[1], y[0], 1.2], p[1], p[0])

func _bridge(side: int, p0: Array, p1: Array, q0: Array, q1: Array) -> void:
	var n := maxi(2, int(absf(q0[2] - p0[2]) / 1.4))
	for k in n:
		var f0 := float(k) / n
		var f1 := float(k + 1) / n
		var m := func(x: Array, z: Array, f: float) -> Array: return [lerpf(x[0], z[0], f), lerpf(x[1], z[1], f), lerpf(x[2], z[2], f)]
		_quad(side, m.call(p0, q0, f0), m.call(p0, q0, f1), m.call(p1, q1, f1), m.call(p1, q1, f0))

func _quad(side: int, p0: Array, p1: Array, p2: Array, p3: Array) -> void:
	var v: Array = []
	for p: Array in [p0, p1, p2, p3]:
		v.append(_place(side, p[0], p[1], p[2]))
	for k: int in [0, 2, 1, 0, 3, 2]:
		_v.append(v[k])

## Where a point of the face really lies: gentle swells, rounded corners
func _place(side: int, a: float, y: float, d: float) -> Vector3:
	var p := Ledge.side_point(side, a, d, y)
	var swell := _soft.get_noise_3d(p.x, p.y * 0.8, p.z)
	var room := lerpf(0.35, 1.5, smoothstep(2.5, 14.0, y))   # (close to the collision where you can touch it)
	var on_ledge := y >= TIER - 0.1 and d > 2.0
	if on_ledge:
		room = lerpf(0.35, 1.5, smoothstep(TIER + 2.5, TIER + 10.0, y))
	if y > TIER - 1.2 and y < TIER + 0.6 and d < 2.0:
		room = minf(room, 0.4)
	p += -Ledge.normal(side) * (swell * room + 0.12)
	if absf(y - TIER) < 0.1 and d < 2.0:   # just under the ledge's floor, or the two flicker
		p.y -= 0.1
	# the same push sideways for the ledges' side faces
	p += Ledge.tangent(side) * (_soft.get_noise_3d(p.z + 40.0, p.y, p.x) * room * 0.6)
	# round the four corners of the square
	var lim := F + 0.9
	if absf(p.x) < lim and absf(p.z) < lim:
		var c := Vector2(absf(p.x), absf(p.z)) - Vector2.ONE * (F - R)
		if c.x > 0.0 and c.y > 0.0 and maxf(c.x, c.y) > R * 0.6:
			var m := maxf(c.x, c.y)
			c *= m / c.length()
			p.x = signf(p.x) * (F - R + c.x)
			p.z = signf(p.z) * (F - R + c.y)
	return p

const R := 1.6   # radius of the corners (small: the collision behind them is square)
