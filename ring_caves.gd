extends Node3D
## The caves through the corners of the cliffs, up by the ledges, and the great roots that reach out of them
## (2026-12-30). Scenery since 2027-01-01: nobody gets up there any more, so the vines and the ways in are gone.
## Models: models/caverns/caves.glb (tools/blender/ring_caves.py), one corner, turned for the others and stretched to
## the map's size (Scenery.WIDER). Corner i lies between side i and the next (ledge.gd).

const CavernKit := preload("res://cavern_kit.gd")
const Models := preload("res://ring_models.gd")
# (printed by ring_caves.py: the floor of the cave from ledge to ledge, and of the root from the cave outwards)
const PATH := [Vector3(8.5, 13.0, -61.4), Vector3(9.9, 13.0, -59.4), Vector3(12.1, 13.0, -56.8), Vector3(14.6, 13.0, -55.0), Vector3(17.5, 12.9, -53.9), Vector3(20.7, 13.0, -53.3), Vector3(24.1, 13.3, -53.0), Vector3(27.7, 13.7, -53.0), Vector3(31.2, 14.1, -53.0), Vector3(34.8, 14.6, -53.1), Vector3(38.3, 14.9, -52.7), Vector3(41.7, 15.3, -51.2), Vector3(44.9, 15.5, -49.0), Vector3(47.7, 15.6, -46.3), Vector3(50.2, 15.4, -43.3), Vector3(52.1, 15.1, -40.0), Vector3(53.0, 14.8, -36.6), Vector3(53.0, 14.3, -33.0), Vector3(53.0, 13.9, -29.5), Vector3(53.0, 13.5, -25.9), Vector3(53.0, 13.1, -22.3), Vector3(53.6, 12.9, -19.1), Vector3(54.4, 13.0, -16.0), Vector3(55.8, 13.0, -13.3), Vector3(58.1, 13.0, -10.9), Vector3(60.6, 13.0, -9.1)]
const WIDE := Vector3(Scenery.WIDER, 1.0, Scenery.WIDER)

static var current
var giant: Node3D = null   # the dragon between two of the lookouts (bone_giant.gd)

var ledge: Ledge
var sc: Node3D
var pts: Array = []       # per corner: the floor of its cave, on the map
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
	var solid: Array = ["CaveRock", "CaveRoot"].map(func(n): return CavernKit.mesh(n).get_faces())   # (what you see is what stops a shot or the camera)
	for i in 4:
		var b := turned(i).scaled(Vector3.ONE) * Basis.from_scale(WIDE)
		pts.append(PATH.map(func(p): return b * p))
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
