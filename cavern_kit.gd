extends RefCounted
## The models made in Blender for the Fungal Caverns (models/caverns/*.glb, 2026-12-22; made by
## tools/blender/cavern_kit.py). Loaded by path, no class_name. Every getter returns null when a file is
## missing, and the callers fall back to the old shapes.
##
## Repeated things come in variants ("Rock_Big_1_a", "_b"...). Which one is used comes from WHERE it
## stands (a hash), never from the map's dice: joined players must roll exactly the same dice.

const DIR := "res://models/caverns/"
const FILES := ["shrooms", "rocks", "ruins", "props", "trees", "ground", "landmarks", "ring", "toys", "fountain", "ledges", "extra", "crystals", "moves", "polish", "finer", "sculpt", "caves", "marks", "giant", "gate", "rim", "rotling"]   # (extra, crystals, polish, sculpt: newer versions of a few, so last)

static var _meshes: Dictionary = {}     # name -> Mesh
static var _variants: Dictionary = {}   # base name -> [names]
static var _loaded := false
static var _mats: Dictionary = {}
static var _shared: ShaderMaterial   # every tint in one, for merged meshes (Gfx.pack_info)
static var _blocks: Dictionary = {}

static func _load() -> void:
	_loaded = true
	for f in FILES + ["plants"]:   # (rounder greenery, plants.gd)
		var path: String = DIR + f + ".glb"
		if not ResourceLoader.exists(path):
			continue
		var ps = load(path)
		if not (ps is PackedScene):
			continue
		var root: Node = ps.instantiate()
		for mi in root.find_children("*", "MeshInstance3D", true, false):
			var n := String(mi.name)
			_meshes[n] = mi.mesh
			if n.length() > 2 and n[n.length() - 2] == "_" and n[n.length() - 1] in ["a", "b", "c", "d"]:
				var base := n.left(-2)
				if not _variants.has(base):
					_variants[base] = []
				_variants[base].append(n)
		root.free()
	for b in _variants:
		_variants[b].sort()

## The mesh called `name`, or one of its variants picked by `at` (its place on the map)
static func mesh(name: String, at: Vector3 = Vector3.ZERO) -> Mesh:
	if not _loaded:
		_load()
	if _meshes.has(name):
		return _meshes[name]
	if _variants.has(name):
		var v: Array = _variants[name]
		return _meshes[v[posmod(hash(Vector3i((at * 20.0).round())), v.size())]]
	return null

## Finer looks for the models that have one ("Finer_X" for X), put in when the collision is built (2026-12-28,
## tools/blender/cavern_finer.py): what is solid stays as it was. Lump: only the ones marked "shelf".
static func finer(root: Node) -> void:
	var to := {}
	for n: String in _meshes:
		if _meshes.has("Finer_" + n):
			to[_meshes[n]] = [_meshes["Finer_" + n], n.begins_with("Lump")]
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var f = to.get(mi.mesh)
		if f != null and (not f[1] or mi.has_meta("shelf")):
			mi.mesh = f[0]

static func has(name: String) -> bool:
	return mesh(name) != null

## Every mesh of these names, variants too
static func meshes(names: Array) -> Array:
	if not _loaded:
		_load()
	var out := []
	for n: String in names:
		for v: String in _variants.get(n, [n]):
			if _meshes.has(v):
				out.append(_meshes[v])
	return out

## Material for the kit's own-colored models. No tint: natural colors.
static func fungus(tint := Color(0, 0, 0, 0), strong := false) -> ShaderMaterial:
	var key := "%s|%s" % [tint.to_html(), strong]
	if not _mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/fungus.gdshader")
		m.set_shader_parameter("detail", load("res://models/nature/Rocks_Diffuse.png"))
		m.set_shader_parameter("tint", Color(tint, 1.0))
		m.set_shader_parameter("tint_amount", 0.0 if tint.a == 0.0 else (1.0 if strong else 0.7))
		m.set_shader_parameter("glow", (1.8 if strong else 0.85) if tint.a > 0.0 else 0.22)
		_mats[key] = m
		if _shared == null:
			_shared = m.duplicate()
			_shared.set_shader_parameter("packed", true)
		Gfx.pack_info[m] = [_shared, Gfx.pack(tint, roundf(float(m.get_shader_parameter("glow")) * 100.0) + float(m.get_shader_parameter("tint_amount")) * 0.5)]
	return _mats[key]

static func tinted(m: ShaderMaterial) -> bool:
	return float(m.get_shader_parameter("tint_amount")) > 0.0

## The same fungus without its light: earthy, and it hardly glows (scenery.gd _calm)
static func dull(m: ShaderMaterial) -> ShaderMaterial:
	if not tinted(m):
		return m
	var t: Color = m.get_shader_parameter("tint")
	var key := "dull|" + t.to_html()
	if not _mats.has(key):
		var d: ShaderMaterial = m.duplicate()
		t = t.lerp(Color(0.24, 0.2, 0.13), 0.5).darkened(0.35)
		t.a = 1.0
		d.set_shader_parameter("tint", t)
		d.set_shader_parameter("tint_amount", 0.98)
		d.set_shader_parameter("glow", 0.22)
		_mats[key] = d
		Gfx.pack_info[d] = [_shared, Gfx.pack(t, 22.0 + 0.49)]
	return _mats[key]

static func is_fungus(m: Material) -> bool:
	return m is ShaderMaterial and _mats.values().has(m)

## A kit model as a mesh node stretched by `size`, or null
static func node(name: String, mat: Material, pos: Vector3, size := Vector3.ONE, yaw := 0.0, at := Vector3.INF) -> MeshInstance3D:
	var me := mesh(name, pos if at == Vector3.INF else at)
	if me == null:
		return null
	var mi := MeshInstance3D.new()
	mi.mesh = me
	mi.material_override = mat
	mi.transform = Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(size), pos)
	return mi

## A box of worked stone with worn edges and chipped corners. The corners keep their size however
## long the box is (only the middle stretches). A plain box when the models are missing.
static func block(size: Vector3) -> Mesh:
	var key := Vector3i((size * 100.0).round())
	if _blocks.has(key):
		return _blocks[key]
	var src := mesh("Block", size)
	if src == null:
		return Gfx.box(size)
	var arr := Gfx.STORE.arrays(src, 0).duplicate()
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX].duplicate()   # (the kept one stays as it is)
	var u := clampf(minf(size.x, minf(size.y, size.z)) * 1.1, 0.05, 1.3)
	for i in v.size():
		var p := v[i]
		for a in 3:
			p[a] = signf(p[a]) * (size[a] * 0.5 - minf((0.5 - absf(p[a])) * u, size[a] * 0.5))
		v[i] = p
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_TANGENT] = null
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	Gfx.STORE.know(am, arr, true)
	_blocks[key] = am
	return am
