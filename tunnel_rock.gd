extends RefCounted
## The rock of the underground tunnels (2026-12-29): one smooth skin over walls, vault, nooks and
## alcoves, instead of a box and a curved panel per cell side.
##
## How far a spot is from the rock ("room", metres, 0 at the foot of the wall) is worked out once on a
## fine grid from the tunnels' cells and alcoves, then softened, so every corner comes out round. The
## skin is where that room runs out at each height (the vault leans in, the roof closes it), and what you
## bump into is cut from the same line at the floor: nothing sticks out of it.
##
## The skin's UV is (metres along the wall, metres up it) and its colour the tunnel's own: the mycelium
## in shaders/tunnel.gdshader runs along those. No dice in here: joined players get the same rock.

const H := 0.5              # grid step (m)
const UP := 18              # layers of it, from just under the floor to over the roof
const TALL := 7.35          # floor to roof
const VAULT_IN := 1.9       # how far the vault leans in at the top
const WANDER := 0.3         # the walls wander this far out of the straight (never in)
const KNEE := 4.4           # up to here what you bump into is upright; above, it leans in with the vault
const BLOCK := 36          # grid steps in one piece of skin (18 m)

var tn: Node3D              # tunnels.gd
var lo := Vector2.ZERO      # world x/z of grid node 0, 0
var nx := 0
var nz := 0
var room := PackedFloat32Array()
var ramp := PackedByteArray()   # node in a ramp's hole (its walls are masonry: tunnels.gd builds them)
var lines: Array = []       # [points, normals into the open, metres along, length, first metre]
var _near := {}             # Vector2i (1 m cells) -> [[line, index], ...]
var _cols := {}             # tunnel cell -> colour

func _init(tunnels: Node3D) -> void:
	tn = tunnels

func shape(cell_cols: Dictionary) -> void:
	_cols = cell_cols
	var a := Vector2(INF, INF)
	var b := -a
	for c: Vector2i in tn.cells:
		a = a.min(Vector2(c) * tn.C)
		b = b.max(Vector2(c + Vector2i.ONE) * tn.C)
	lo = a - Vector2.ONE * 4.0
	nx = int(round((b.x - a.x + 8.0) / H)) + 1
	nz = int(round((b.y - a.y + 8.0) / H)) + 1
	var rows: Array = []
	rows.resize(nz)
	Gfx.spread(func(j: int) -> void: rows[j] = _row(j), nz)
	var raw := PackedFloat32Array()
	for r in rows:
		raw.append_array(r[0])
		ramp.append_array(r[1])
	# soften it: straight walls stay where they are, corners come out round
	for pass_n in 2:
		var src := raw
		Gfx.spread(func(j: int) -> void:
			var out := src.slice(j * nx, (j + 1) * nx)
			if j > 0 and j < nz - 1:
				for i in range(1, nx - 1):
					var k := j * nx + i
					out[i] = src[k] * 0.25 + (src[k - 1] + src[k + 1] + src[k - nx] + src[k + nx]) * 0.125 \
						+ (src[k - 1 - nx] + src[k + 1 - nx] + src[k - 1 + nx] + src[k + 1 + nx]) * 0.0625
			rows[j] = out, nz)
		raw = PackedFloat32Array()
		for r in rows:
			raw.append_array(r)
	room = raw
	_trace()

func _row(j: int) -> Array:
	var out := PackedFloat32Array()
	var hole := PackedByteArray()
	out.resize(nx)
	hole.resize(nx)
	var z := lo.y + j * H
	var c_size: float = tn.C
	for i in nx:
		var x := lo.x + i * H
		var c := Vector2i(floori(x / c_size), floori(z / c_size))
		var open: bool = tn.cells.has(c)
		var d := 4.5
		var by_ramp := false
		for dz in range(-1, 2):
			for dx in range(-1, 2):
				var q := Vector2i(c.x + dx, c.y + dz)
				var has: bool = tn.cells.has(q)
				if has and tn.cells[q]["ramp"] >= 0:
					by_ramp = true
				if has == open:
					continue
				var ox := maxf(maxf(q.x * c_size - x, x - (q.x + 1) * c_size), 0.0)
				var oz := maxf(maxf(q.y * c_size - z, z - (q.y + 1) * c_size), 0.0)
				d = minf(d, sqrt(ox * ox + oz * oz))
		if not open:
			d = -d
		if not by_ramp:   # (straight by the ramps, where it meets their masonry)
			d += WANDER * (0.5 + 0.5 * sin(x * 0.83 + sin(z * 0.61) * 1.7) * sin(z * 0.77 + sin(x * 0.53) * 1.9))
		for dz in range(-1, 2):   # the alcoves: round hollows in the wall, with a wide mouth
			for dx in range(-1, 2):
				var al = tn.alcoves.get(Vector2i(c.x + dx, c.y + dz))
				if al != null:
					var e: float = al["r"] - Vector2(x - al["at"].x, z - al["at"].z).length()
					var h := clampf(0.5 + 0.5 * (e - d) / 0.9, 0.0, 1.0)
					d = lerpf(d, e, h) + 0.9 * h * (1.0 - h)
		out[i] = d
		hole[i] = 1 if open and tn.cells[c]["ramp"] >= 0 else 0
	return [out, hole]

## The room at a spot
func at(x: float, z: float) -> float:
	var fx := clampf((x - lo.x) / H, 0.0, nx - 1.001)
	var fz := clampf((z - lo.y) / H, 0.0, nz - 1.001)
	var i := int(fx)
	var j := int(fz)
	var k := j * nx + i
	fx -= i
	fz -= j
	return lerpf(lerpf(room[k], room[k + 1], fx), lerpf(room[k + nx], room[k + nx + 1], fx), fz)

func slope(x: float, z: float) -> Vector2:
	return Vector2(at(x + 0.2, z) - at(x - 0.2, z), at(x, z + 0.2) - at(x, z - 0.2)) / 0.4

## The foot of the walls as closed lines (marching squares, then end to end), the open on their left
func _trace() -> void:
	var next := {}    # edge key -> [edge key, point]
	for j in nz - 1:
		for i in nx - 1:
			var k := j * nx + i
			var a := room[k]
			var b := room[k + 1]
			var c := room[k + nx + 1]
			var d := room[k + nx]
			var m := (1 if a > 0.0 else 0) | (2 if b > 0.0 else 0) | (4 if c > 0.0 else 0) | (8 if d > 0.0 else 0)
			if m == 0 or m == 15:
				continue
			var at4 := [k * 2, (k + 1) * 2 + 1, (k + nx) * 2, k * 2 + 1]   # its sides: top, right, bottom, left
			var va := [a, b, d, a]
			var vb := [b, c, c, d]
			var pts := []
			for s in 4:
				var f: float = va[s] / (va[s] - vb[s]) if (va[s] > 0.0) != (vb[s] > 0.0) else 0.0
				pts.append(lo + Vector2(i, j) * H + [Vector2(f, 0), Vector2(1, f), Vector2(f, 1), Vector2(0, f)][s] * H)
			for seg in SEGS[m]:
				next[at4[seg[0]]] = [at4[seg[1]], pts[seg[0]]]
	while not next.is_empty():
		var first: int = next.keys()[0]
		var pts := PackedVector2Array()
		var e := first
		while next.has(e):
			var n: Array = next[e]
			next.erase(e)
			if pts.is_empty() or pts[-1].distance_to(n[1]) > 0.06:
				pts.append(n[1])
			e = n[0]
		if pts.size() < 8:
			continue
		var norms := PackedVector2Array()
		var along := PackedFloat32Array()
		var u := 0.0
		for i in pts.size():
			norms.append(slope(pts[i].x, pts[i].y).normalized())
			along.append(u)
			var bin := Vector2i(pts[i].floor())
			if not _near.has(bin):
				_near[bin] = []
			_near[bin].append([lines.size(), i])
			u += pts[i].distance_to(pts[(i + 1) % pts.size()])
		lines.append([pts, norms, along, u, lines.size() * 600.0])
const SEGS := [[], [[0, 3]], [[1, 0]], [[1, 3]], [[2, 1]], [[0, 3], [2, 1]], [[2, 0]], [[2, 3]], [[3, 2]], [[0, 2]], [[1, 0], [3, 2]], [[1, 2]], [[3, 1]], [[0, 1]], [[3, 0]], []]

## [metres along the wall, from the nearest seam] for a spot with this much room
func _along(x: float, z: float, r: float) -> Vector2:
	var g := slope(x, z)
	var p := Vector2(x, z) - g.normalized() * r
	var bin := Vector2i(p.floor())
	var bd := INF
	var out := Vector2(0.0, 0.0)
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			for e in _near.get(bin + Vector2i(dx, dz), []):
				var line: Array = lines[e[0]]
				var q: Vector2 = line[0][e[1]]
				var d := q.distance_squared_to(p)
				if d < bd:
					bd = d
					var nn: Vector2 = line[1][e[1]]
					var u: float = line[2][e[1]] + (p - q).dot(Vector2(nn.y, -nn.x))
					out = Vector2(line[4] + u, minf(u, line[3] - u))
	return out

# ---------------- The skin ----------------
## Rocky bumps: soft, the same everywhere for the same spot (0..1)
static func bump(x: float, y: float, z: float) -> float:
	return 0.5 + 0.25 * sin(x * 1.5 + sin(z * 1.1 + y) * 1.2) * sin(y * 1.7 + z * 1.3) + 0.25 * sin(z * 2.1 + y * 1.4 + sin(x * 1.9)) * sin(x * 1.2 - y * 0.8)

## Every piece of skin, as mesh arrays
func skin() -> Array:
	var jobs: Array = []
	for bz in range(0, nz - 1, BLOCK):
		for bx in range(0, nx - 1, BLOCK):
			jobs.append(Vector2i(bx, bz))
	var out: Array = []
	out.resize(jobs.size())
	Gfx.spread(func(n: int) -> void: out[n] = _piece(jobs[n]), jobs.size())
	return out.filter(func(a): return a != null)

func _piece(from: Vector2i):
	var x0 := maxi(from.x - 1, 0)
	var z0 := maxi(from.y - 1, 0)
	var x1 := mini(from.x + BLOCK, nx - 2)    # last node of its own
	var z1 := mini(from.y + BLOCK, nz - 2)
	var w := x1 - x0 + 2
	var dn := z1 - z0 + 2
	# how open each node is (above 0: air)
	var f := PackedFloat32Array()
	f.resize(w * dn * UP)
	var any := false
	var insets := PackedFloat32Array()
	for y in UP:
		var yy := (y - 1) * H
		var t := clampf(yy / 7.6, 0.0, 1.0)
		insets.append(VAULT_IN * (1.0 - sqrt(1.0 - t * t)) if yy > 0.0 else 0.0)
	for j in dn:
		for i in w:
			var k := (z0 + j) * nx + x0 + i
			var r := room[k]
			var o := (j * w + i) * UP
			if r < -0.95:
				for y in UP:
					f[o + y] = -1.0
				continue
			any = true
			var x := lo.x + (x0 + i) * H
			var z := lo.y + (z0 + j) * H
			if ramp[k] == 1:
				for y in UP:
					f[o + y] = r + 0.15
				continue
			for y in UP:
				var yy := (y - 1) * H
				var b := bump(x, yy, z)
				var side := r - insets[y] + b * 0.3 - 0.22 * exp(-maxf(yy, 0.0) * 2.6) * (0.4 + b)
				var top := TALL - yy + (b - 0.5) * 0.24
				var h := clampf(0.5 + 0.5 * (top - side) / 1.1, 0.0, 1.0)   # (a round join)
				f[o + y] = lerpf(top, side, h) - 1.1 * h * (1.0 - h)
	if not any:
		return null
	# one corner in every cube the surface runs through
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var cols := PackedColorArray()
	var id := PackedInt32Array()
	id.resize(w * dn * UP)
	id.fill(-1)
	var step := [1, UP, w * UP]
	for j in dn - 1:
		for i in w - 1:
			for y in UP - 1:
				var o := (j * w + i) * UP + y
				var f0 := f[o]
				var f1 := f[o + 1]
				var f2 := f[o + UP]
				var f3 := f[o + UP + 1]
				var o2: int = o + step[2]
				var f4 := f[o2]
				var f5 := f[o2 + 1]
				var f6 := f[o2 + UP]
				var f7 := f[o2 + UP + 1]
				var plus := int(f0 > 0.0) + int(f1 > 0.0) + int(f2 > 0.0) + int(f3 > 0.0) + int(f4 > 0.0) + int(f5 > 0.0) + int(f6 > 0.0) + int(f7 > 0.0)
				if plus == 0 or plus == 8:
					continue
				var v := [f0, f1, f2, f3, f4, f5, f6, f7]   # bits: 1 up, 2 along x, 4 along z
				var sum := Vector3.ZERO
				var cnt := 0
				for e in EDGES:
					var a: float = v[e[0]]
					var b: float = v[e[1]]
					if (a > 0.0) == (b > 0.0):
						continue
					var p := Vector3((e[0] >> 1) & 1, e[0] & 1, e[0] >> 2)
					p[e[2]] = a / (a - b)
					sum += p
					cnt += 1
				var p := sum / cnt
				var g := Vector3(f2 + f3 + f6 + f7 - f0 - f1 - f4 - f5, f1 + f3 + f5 + f7 - f0 - f2 - f4 - f6, f4 + f5 + f6 + f7 - f0 - f1 - f2 - f3)
				id[o] = verts.size()
				var wx := lo.x + (x0 + i + p.x) * H
				var wz := lo.y + (z0 + j + p.z) * H
				var yy := (y - 1 + p.y) * H
				verts.append(Vector3(wx, yy - tn.DEPTH, wz))
				norms.append(g.normalized())
				var r := at(wx, wz)
				var al := _along(wx, wz, r)
				uvs.append(Vector2(al.x, yy + maxf(r, 0.0)))
				var col := _col_at(wx, wz)
				col.a = clampf((al.y - 0.4) / 1.2, 0.0, 1.0)
				cols.append(col)
	var idx := PackedInt32Array()
	for j in range(from.y - z0, dn - 1):
		for i in range(from.x - x0, w - 1):
			for y in range(0, UP - 1):
				var o := (j * w + i) * UP + y
				var open := f[o] > 0.0
				for ax in 3:
					if (f[o + step[ax]] > 0.0) == open:
						continue
					var s1: int = step[(ax + 1) % 3]
					var s2: int = step[(ax + 2) % 3]
					if o - s1 - s2 < 0 or (ax != 0 and y == 0):
						continue
					var a := id[o]
					var b := id[o - s1]
					var c := id[o - s1 - s2]
					var d := id[o - s2]
					if a < 0 or b < 0 or c < 0 or d < 0:
						continue
					if _masonry(verts[a]) and _masonry(verts[c]):
						continue   # (the ramps have walls of their own)
					# the wall's length jumps where two walls meet overhead: no veins there
					var umin := minf(minf(uvs[a].x, uvs[b].x), minf(uvs[c].x, uvs[d].x))
					var umax := maxf(maxf(uvs[a].x, uvs[b].x), maxf(uvs[c].x, uvs[d].x))
					if umax - umin > 1.5:
						for q in [a, b, c, d]:
							cols[q].a = 0.0
					# (steps go up, x, z, and Godot draws clockwise faces)
					if open:
						idx.append_array([a, c, b, a, d, c])
					else:
						idx.append_array([a, b, c, a, c, d])
	if idx.is_empty():
		return null
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_INDEX] = idx
	return arr
const EDGES := [[0, 1, 1], [2, 3, 1], [4, 5, 1], [6, 7, 1], [0, 2, 0], [1, 3, 0], [4, 6, 0], [5, 7, 0], [0, 4, 2], [1, 5, 2], [2, 6, 2], [3, 7, 2]]

## Well inside a ramp's hole
func _masonry(p: Vector3) -> bool:
	for d in [Vector2(0.55, 0.55), Vector2(-0.55, 0.55), Vector2(0.55, -0.55), Vector2(-0.55, -0.55)]:
		var i := int((p.x + d.x - lo.x) / H + 0.5)
		var j := int((p.z + d.y - lo.y) / H + 0.5)
		if ramp[clampi(j, 0, nz - 1) * nx + clampi(i, 0, nx - 1)] == 1:
			var c: Vector2i = Vector2i(floori(p.x / tn.C), floori(p.z / tn.C))
			if tn.cells.has(c) and tn.cells[c]["ramp"] < 0:
				return false
			for e in tn.DIRS:   # within 0.55 of the corridor at its foot: part of the arch round the mouth
				var q: Vector2i = Vector2i(floori((p.x + e.x * 0.55) / tn.C), floori((p.z + e.y * 0.55) / tn.C))
				if tn.cells.has(q) and tn.cells[q]["ramp"] < 0:
					return false
			return true
	return false

func _col_at(x: float, z: float) -> Color:
	var c := Vector2i(floori(x / tn.C), floori(z / tn.C))
	var sum := Color(0, 0, 0, 0)
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			var q := Vector2i(c.x + dx, c.y + dz)
			var col = _cols.get(q)
			if col == null:
				continue
			var w := maxf(1.0 - Vector2((q.x + 0.5) * tn.C - x, (q.y + 0.5) * tn.C - z).length() / 9.0, 0.02)
			w *= w
			sum += Color(col.r * w, col.g * w, col.b * w, w)
	return Color(sum.r / sum.a, sum.g / sum.a, sum.b / sum.a, 1.0) if sum.a > 0.0 else Color.WHITE

# ---------------- What you bump into ----------------
## The walls: upright to over your head, then leaning in with the vault (the camera keeps out of the rock)
func solids(body: StaticBody3D) -> void:
	var y0: float = -tn.DEPTH - 0.5
	var y1: float = -tn.DEPTH + KNEE
	var y2: float = -tn.DEPTH + 7.9
	for line in lines:
		var keep := _thin(line[0])
		for n in keep.size():
			var a: int = keep[n]
			var b: int = keep[(n + 1) % keep.size()]
			var pa: Vector2 = line[0][a]
			var pb: Vector2 = line[0][b]
			if _masonry(Vector3(pa.x, 0, pa.y)) and _masonry(Vector3(pb.x, 0, pb.y)):
				continue
			var na: Vector2 = line[1][a]
			var nb: Vector2 = line[1][b]
			_prism(body, pa, pb, na, nb, y0, y1, 0.0, 0.0)
			_prism(body, pa, pb, na, nb, y1, y2, 0.0, 1.0)

func _prism(body: StaticBody3D, a: Vector2, b: Vector2, na: Vector2, nb: Vector2, y0: float, y1: float, in0: float, in1: float) -> void:
	var pts := PackedVector3Array()
	for e in [[a, na], [b, nb]]:
		for h in [[y0, in0], [y1, in1]]:
			for off in [h[1], -0.8]:
				var p: Vector2 = e[0] + e[1] * off
				pts.append(Vector3(p.x, h[0], p.y))
	var s := ConvexPolygonShape3D.new()
	s.points = pts
	var cs := CollisionShape3D.new()
	cs.shape = s
	body.add_child(cs)

## Fewer points for the same line, to within 4 cm (never more than 2.5 m apart)
func _thin(p: PackedVector2Array) -> Array:
	var out := [0]
	var a := 0
	for b in range(2, p.size() + 1):
		var far := p[a].distance_to(p[b % p.size()]) > 2.5
		if not far:
			for k in range(a + 1, b):
				if Geometry2D.get_closest_point_to_segment(p[k], p[a], p[b % p.size()]).distance_to(p[k]) > 0.04:
					far = true
					break
		if far:
			a = b - 1
			out.append(a)
	return out
