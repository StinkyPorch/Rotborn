extends Node3D
## The way round, up there (2026-12-30): a cave through each corner of the map joins the ledges on both sides, with
## openings that look out over the floor. Out of the widest one a great root reaches to a lookout, and from two of
## those you walk onto the dragon. Nobody is safe up there: enemies come up the cliff and in through the openings,
## and follow you along inside (enemy.gd, climb.gd). No vines, and nobody gets on top of the caves (over()).
## Models: models/caverns/caves.glb (tools/blender/ring_caves.py), one corner, turned for the others and stretched to
## the map's size (Scenery.WIDER). Corner i lies between side i and the next (ledge.gd).

const CavernKit := preload("res://cavern_kit.gd")
const Models := preload("res://ring_models.gd")
# (printed by ring_caves.py: the floor of the cave from ledge to ledge, and of the root from the cave outwards)
const PATH := [Vector3(8.5, 13.0, -61.4), Vector3(9.9, 13.0, -59.4), Vector3(12.1, 13.0, -56.8), Vector3(14.6, 13.0, -55.0), Vector3(17.5, 12.9, -53.9), Vector3(20.7, 13.0, -53.3), Vector3(24.1, 13.3, -53.0), Vector3(27.7, 13.7, -53.0), Vector3(31.2, 14.1, -53.0), Vector3(34.8, 14.6, -53.1), Vector3(38.3, 14.9, -52.7), Vector3(41.7, 15.3, -51.2), Vector3(44.9, 15.5, -49.0), Vector3(47.7, 15.6, -46.3), Vector3(50.2, 15.4, -43.3), Vector3(52.1, 15.1, -40.0), Vector3(53.0, 14.8, -36.6), Vector3(53.0, 14.3, -33.0), Vector3(53.0, 13.9, -29.5), Vector3(53.0, 13.5, -25.9), Vector3(53.0, 13.1, -22.3), Vector3(53.6, 12.9, -19.1), Vector3(54.4, 13.0, -16.0), Vector3(55.8, 13.0, -13.3), Vector3(58.1, 13.0, -10.9), Vector3(60.6, 13.0, -9.1)]
const ROOT := [Vector3(44.2, 15.6, -43.8), Vector3(41.1, 15.4, -41.5), Vector3(38.3, 15.0, -38.8), Vector3(36.0, 14.5, -35.5), Vector3(33.6, 14.2, -33.6)]
const MID := 13                       # the root leaves the cave here
const OPEN := [5, 8, 17, 20]          # openings, but for the one with the root
const SILL := [0.0, 0.45, 0.45, 0.0]
const NEST := Vector3(32.2, 14.0, -32.2)
const WIDE := Vector3(Scenery.WIDER, 1.0, Scenery.WIDER)

static var current
var giant: Node3D = null   # the dragon between two of the lookouts (bone_giant.gd)

var ledge: Ledge
var sc: Node3D
var pts: Array = []       # per corner: the floor of its cave, on the map
var root: Array = []      # ...and of its root, the lookout last
var _ways: Array = []     # per corner, per opening: [index inside, points up the cliff]; made when first needed
var _rocks: Array = []

func _enter_tree() -> void:
	current = self

func _exit_tree() -> void:
	if current == self:
		current = null

static func ok() -> bool:
	return CavernKit.has("CaveRock")

static func turned(i: int) -> Basis:
	return Basis(Vector3.UP, -i * PI / 2.0)

func build(l: Ledge) -> void:
	ledge = l
	sc = l.sc
	var solid: Array = ["CaveRock", "CaveRoot"].map(func(n): return Gfx.STORE.faces(CavernKit.mesh(n)))   # (what you see is what stops a shot or the camera)
	for i in 4:
		var b := turned(i).scaled(Vector3.ONE) * Basis.from_scale(WIDE)
		pts.append(PATH.map(func(p): return b * p))
		root.append(ROOT.map(func(p): return b * p) + [b * NEST])
		_ways.append([])
		var n := Node3D.new()
		n.basis = b
		add_child(n)
		_rocks.append(_mesh(n, "CaveRock", null))
		_mesh(n, "CaveRoot", _bark())
		_mesh(n, "CaveGrowA", _growth(i))
		_mesh(n, "CaveGrowB", _growth((i + 1) % 4))
		for q: Array in [[1, 0], [5, 0], [9, 0], [13, 1], [16, 1], [20, 1], [24, 1]]:   # soft light inside, each half in its side's colour
			var o: OmniLight3D = sc._omni(self, (pts[i][q[0]] as Vector3) + Vector3(0, 2.0, 0), Models.TINT[(i + q[1]) % 4].lerp(Color(1.0, 0.8, 0.55), 0.55), 2.6, 8.0)
			o.shadow_enabled = false
			o.distance_fade_enabled = true
			o.distance_fade_begin = 55.0
			o.distance_fade_length = 15.0
		var body := StaticBody3D.new()
		for f: PackedVector3Array in solid:
			var sh := ConcavePolygonShape3D.new()
			sh.set_faces(Transform3D(b, Vector3.ZERO) * f)
			var cs := CollisionShape3D.new()
			cs.shape = sh
			body.add_child(cs)
		add_child(body)
		ledge.safe_spots.append((b * NEST) + Vector3(0, 0.1, 0))
	_curtains(_vine(1.0))
	var G := load("res://bone_giant.gd")
	if G.ok():
		giant = G.new()
		add_child(giant)
		giant.build(self)

func _mesh(into: Node3D, what: String, mat: Material) -> MeshInstance3D:
	var mi := CavernKit.node(what, mat, Vector3.ZERO)
	mi.set_meta("fits", true)   # (scenery.gd _fit_heroes: it has its own)
	into.add_child(mi)
	return mi

## The cliffs' own rock, when it's made (scenery.gd)
func dress(rock: Material) -> void:
	rock = rock.duplicate()
	rock.set_shader_parameter("moss_color", Color(0.17, 0.21, 0.10))   # (underfoot it lay there like black holes)
	for mi in _rocks:
		mi.material_override = rock

static var _bark_mat: ShaderMaterial
static func _bark() -> ShaderMaterial:
	if _bark_mat == null:
		_bark_mat = ShaderMaterial.new()
		_bark_mat.shader = load("res://shaders/cave_bark.gdshader")
		_bark_mat.set_shader_parameter("noises", load("res://textures/caverns/noises.png"))
	return _bark_mat

static func _growth(side: int) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/cave_growth.gdshader")
	m.set_shader_parameter("tint", Models.TINT[side])
	return m

static func _vine(sway: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/cave_vine.gdshader")
	m.set_shader_parameter("sway", sway)
	return m

## Vines over the edge of every ledge, thin in front of what stands there (none of the map's dice)
func _curtains(mat: Material) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	for k in 3:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = CavernKit.mesh("CaveStrand%d" % k)
		var at: Array = []
		for side in 4:
			for j in 11:
				var a := rng.randf_range(-Ledge.LEDGE_HALF + 0.5, Ledge.LEDGE_HALF - 0.5)
				var size := rng.randf_range(0.8, 1.25)
				at.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * size), Ledge.side_point(side, a, _edge(side, a) - 0.05, Ledge.H - 0.35)))
		mm.instance_count = at.size()
		for j in at.size():
			mm.set_instance_transform(j, at[j])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)

## How far out the ledge reaches there
static func _edge(side: int, a: float) -> float:
	var d := -Ledge.RIM
	for c: Array in Ledge.RIMS[side]:
		var x: float = absf(a - c[0])
		if x < c[1]:
			d = minf(d, c[2] - sqrt(c[1] * c[1] - x * x))
	return d

# ---------------- Finding the way ----------------
## Where p is in here: [corner, 0 cave or 1 root, place along it], or nothing
func spot(p: Vector3) -> Array:
	if p.y < 11.8 or p.y > 19.5:
		return []
	var i := 0
	if p.x >= 0.0:
		i = 0 if p.z < 0.0 else 1
	else:
		i = 3 if p.z < 0.0 else 2
	var best := 9.6   # (3.1 m)
	var out: Array = []
	for part in 2:
		var line: Array = root[i] if part == 1 else pts[i]
		for k in line.size():
			var q: Vector3 = line[k]
			var d := (q.x - p.x) * (q.x - p.x) + (q.z - p.z) * (q.z - p.z)
			if d < best and absf(p.y - q.y - 1.0) < 3.2:
				best = d
				out = [i, part, k]
	return out

## The next place to go from `from` on the way to `to`, for whoever is up here or after someone who is
func next(from: Vector3, to: Vector3) -> Vector3:
	if giant != null:
		var g: int = giant.spot(to)
		var h: int = giant.spot(from)
		if h >= 0:   # on the dragon's back
			if g >= 0:
				return to if absi(g - h) <= 1 else giant.step(h, g)
			if to.y < from.y - 3.0 and to.y < 11.0:   # they're below: over the side
				return to
			var last: int = giant.pts.size() - 1
			var c := _corner_for(to, h)
			var end: int = 0 if c == giant.TAIL else last
			return giant.step(h, end) if h != end else root[c][-1]
		if g >= 0:   # they are on it: by its tail or its jaws
			var at := spot(from)
			if from.y < 11.8:
				return to
			var c: int = giant.TAIL if g < giant.pts.size() / 2 else giant.JAW
			if at.is_empty():   # from a ledge: each of them has one of the two corners beside it
				var best := INF
				var mouth := to
				for i: int in [giant.TAIL, giant.JAW]:
					for e: int in [0, -1]:
						var d: float = (pts[i][e] as Vector3).distance_squared_to(from)
						if d < best:
							best = d
							mouth = pts[i][e]
				return mouth
			if at[0] != giant.TAIL and at[0] != giant.JAW:   # the wrong corner: out at the end nearer to theirs
				var e := 0 if (at[0] == (c + 1) % 4) else PATH.size() - 1
				return _step(at, e) if at[2] != e or at[1] == 1 else _nearest_mouth(c, from)
			if at[1] == 1 and at[2] >= ROOT.size():
				return giant.pts[0] if at[0] == giant.TAIL else giant.pts[-1]
			if at[1] == 1:
				return _step(at, ROOT.size())
			return root[at[0]][0] if at[2] == MID else _step(at, MID)
	var b := spot(to)
	var a := spot(from)
	if a.is_empty():
		if b.is_empty() or from.y < 11.8:
			return to
		var ends: Vector3 = pts[b[0]][0]   # on a ledge: in by the mouth on this side
		var other: Vector3 = pts[b[0]][-1]
		if other.distance_squared_to(from) < ends.distance_squared_to(from):
			ends = other
		return ends if ends.distance_to(from) < 26.0 else to
	var i: int = a[0]
	var k: int = a[2]
	if not b.is_empty() and b[0] == i:
		if a[1] == b[1]:
			return to if absi(k - int(b[2])) <= 1 else _step(a, b[2])
		if a[1] == 1:   # off the root first
			return _step(a, -1)
		return root[i][0] if k == MID else _step(a, MID)
	if a[1] == 1:   # on the root, they aren't: over the edge if they're below, or through the cave
		return to if to.y < from.y - 3.0 else _step(a, -1)
	if to.y > 11.0:   # to a ledge: out by the nearer mouth
		var end := 0 if (pts[i][0] as Vector3).distance_squared_to(to) < (pts[i][-1] as Vector3).distance_squared_to(to) else PATH.size() - 1
		return to if k == end else _step(a, end)
	var hole := 0   # down again: out by the nearest opening
	for q in OPEN.size():
		if absi(OPEN[q] - k) < absi(OPEN[hole] - k):
			hole = q
	return (pts[i][k] as Vector3) + _out(i, k) * 7.0 if k == OPEN[hole] else _step(a, OPEN[hole])

func _nearest_mouth(i: int, from: Vector3) -> Vector3:
	var a: Vector3 = pts[i][0]
	var b: Vector3 = pts[i][-1]
	return a if a.distance_squared_to(from) < b.distance_squared_to(from) else b

## Which end of the dragon to leave by for somebody up at `to`
func _corner_for(to: Vector3, h: int) -> int:
	var s := spot(to)
	if not s.is_empty() and (s[0] == giant.TAIL or s[0] == giant.JAW):
		return s[0]
	var tail: float = (root[giant.TAIL][-1] as Vector3).distance_to(to) + h * 2.0
	var jaw: float = (root[giant.JAW][-1] as Vector3).distance_to(to) + (giant.pts.size() - 1 - h) * 2.0
	return giant.TAIL if tail < jaw else giant.JAW

func _step(a: Array, goal: int) -> Vector3:
	if a[1] == 1:
		return pts[a[0]][MID] if a[2] == 0 and goal < 0 else root[a[0]][clampi(a[2] + signi(goal - a[2]), 0, ROOT.size())]
	return pts[a[0]][clampi(a[2] + signi(goal - a[2]), 0, PATH.size() - 1)]

## Out of the cave, over the map
func _out(i: int, k: int) -> Vector3:
	var d: Vector3 = pts[i][mini(k + 1, PATH.size() - 1)] - pts[i][maxi(k - 1, 0)]
	var o := Vector3(d.z, 0, -d.x).normalized()
	return o if o.dot(pts[i][k]) < 0.0 else -o

## Up the cliff to an opening: along the rock, whatever its shape
func _make_ways(i: int) -> void:
	var space := get_world_3d().direct_space_state
	for q in OPEN.size():
		var k: int = OPEN[q]
		var c: Vector3 = pts[i][k]
		var o := _out(i, k)
		var line := PackedVector3Array()
		var y := 0.7
		while y < c.y - 0.2:
			var a := Vector3(c.x, y, c.z) + o * 6.2
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(a, a - o * 16.0, 1))
			if not hit.is_empty():
				line.append((hit["position"] as Vector3) + o * 0.6)
			y += 1.0
		line.append(c + o * 3.6 + Vector3(0, SILL[q] + 0.3, 0))
		line.append(c + o * 1.2 + Vector3(0, 0.2, 0))
		_ways[i].append([k, line])

## The best way up from the floor to a hero in here: points to climb, or nothing
func way_in(from: Vector3, hero: Vector3) -> PackedVector3Array:
	var g: int = giant.spot(hero) if giant != null and from.y <= 9.0 else -1
	if g >= 0:   # on the dragon: up one of its legs, or up to a lookout and along its back
		var w: Array = giant.way_up(from, g)
		for c: int in [giant.TAIL, giant.JAW]:
			var end: Vector3 = root[c][-1]
			var line := _way_to(from, [c, 1, ROOT.size()])
			var d: float = Vector2(from.x - line[0].x, from.z - line[0].z).length() + 14.0 + 2.0 * (g if c == giant.TAIL else giant.pts.size() - 1 - g) + (0.0 if line[-1].distance_to(end) < 4.0 else 40.0)
			if d < w[0]:
				w = [d, line]
		return w[1]
	var b := spot(hero)
	if b.is_empty() or from.y > 9.0:
		return PackedVector3Array()
	return _way_to(from, b)

func _way_to(from: Vector3, b: Array) -> PackedVector3Array:
	var i: int = b[0]
	if _ways[i].is_empty():
		_make_ways(i)
	var best := INF
	var out := PackedVector3Array()
	var deep: float = b[2] if b[1] == 0 else MID
	for w: Array in _ways[i]:
		var line: PackedVector3Array = w[1]
		var inside: float
		if w[0] < 0:
			inside = absf(ROOT.size() - (b[2] if b[1] == 1 else 0)) + absf(deep - MID)
		else:
			inside = absf(w[0] - deep) + (b[2] + 1 if b[1] == 1 else 0)
		var d := Vector2(from.x - line[0].x, from.z - line[0].z).length() + inside * 3.2
		if d < best:
			best = d
			out = line
	return out

## On top of the caves, where nobody has any business (the user's: through them and along the ledges, not over them)
const ROOF := 5.2
func under(p: Vector3) -> Vector3:
	var best: Vector3 = pts[0][0]
	for line: Array in pts:
		for q: Vector3 in line:
			if Vector2(q.x - p.x, q.z - p.z).length_squared() < Vector2(best.x - p.x, best.z - p.z).length_squared():
				best = q
	return best + Vector3(0, 0.3, 0)
func over(p: Vector3) -> bool:
	if p.y < 17.0:
		return false
	for line: Array in pts:
		for q: Vector3 in line:
			if (q.x - p.x) * (q.x - p.x) + (q.z - p.z) * (q.z - p.z) < 30.0 and p.y > q.y + ROOF:
				return true
	return false
