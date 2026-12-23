class_name Gfx
extends RefCounted
## Helpers for building shapes in code. Materials are shared (cached) so lots of
## objects stay cheap. Swap these for real models later.

static var _mats: Dictionary = {}
static var _mat_info: Dictionary = {}   # material -> [color, glow, rim, rough, metal] (for bake)
## Tinted materials that can share one when merged: material -> [the shared one, its own numbers for UV2] (2026-12-22)
static var pack_info: Dictionary = {}
static func pack(tint: Color, y: float) -> Vector2:
	tint = tint.clamp()   # (some crystals are brighter than 1)
	return Vector2(tint.r8 * 65536 + tint.g8 * 256 + tint.b8, y)
static var _vc_mats: Dictionary = {}    # shared vertex-color materials, one per look settings

static func material(color: Color, glow: bool = false, rim: float = 0.0, rough: float = 0.85, metal: float = 0.0) -> StandardMaterial3D:
	var key := "%s|%s|%s|%s|%s" % [color.to_html(), glow, rim, rough, metal]
	if _mats.has(key):
		return _mats[key]
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = rough
	mat.metallic = metal
	if glow:
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = 1.8
	if rim > 0.0:
		mat.rim_enabled = true
		mat.rim = rim
		mat.rim_tint = 0.4
	_mats[key] = mat
	_mat_info[mat] = [color, glow, rim, rough, metal]
	return mat

## One shared material per (glow, rim, rough, metal); the color comes from the vertices
static func vc_material(glow: bool, rim: float, rough: float, metal: float) -> ShaderMaterial:
	var key := "%s|%s|%s|%s" % [glow, rim, rough, metal]
	if not _vc_mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/vcolor.gdshader")
		m.set_shader_parameter("glow", 1.0 if glow else 0.0)
		m.set_shader_parameter("rim_amount", rim)
		m.set_shader_parameter("rough", rough)
		m.set_shader_parameter("metal", metal)
		_vc_mats[key] = m
	return _vc_mats[key]

static func part(mesh: Mesh, color: Color, pos: Vector3 = Vector3.ZERO, glow: bool = false,
		rim: float = 0.0, rough: float = 0.85, metal: float = 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material(color, glow, rim, rough, metal)
	mi.position = pos
	return mi

# Same as part() but with a rim light so characters stand out against the dark floor
static func actor(mesh: Mesh, color: Color, pos: Vector3 = Vector3.ZERO, glow: bool = false) -> MeshInstance3D:
	return part(mesh, color, pos, glow, 0.6, 0.6)

static func sphere(r: float) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 16
	s.rings = 8
	return s

static func cone(r: float, h: float) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = 0.0
	c.bottom_radius = r
	c.height = h
	c.radial_segments = 12
	return c

static func cyl(r: float, h: float) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = h
	c.radial_segments = 12
	return c

static func box(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b

## Soft round dot (bright centre fading to clear edges) for motes and spores, so they read as
## glowing specks instead of hard squares. One shared texture.
static var _dot: GradientTexture2D
static func dot_texture() -> GradientTexture2D:
	if _dot == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		g.add_point(0.35, Color(1, 1, 1, 0.55))
		_dot = GradientTexture2D.new()
		_dot.gradient = g
		_dot.fill = GradientTexture2D.FILL_RADIAL
		_dot.fill_from = Vector2(0.5, 0.5)
		_dot.fill_to = Vector2(0.5, 0.0)
		_dot.width = 32
		_dot.height = 32
	return _dot

# ---------------- Performance helpers ----------------
# Shared meshes for things spawned many times a second (shots, drops, hit sparks).
# Never change a mesh you get from here: every user shares it.
static var _meshes: Dictionary = {}

static func shared_sphere(r: float, segments: int = 16, rings: int = 8) -> SphereMesh:
	var key := "s|%s|%d|%d" % [r, segments, rings]
	if not _meshes.has(key):
		var s := sphere(r)
		s.radial_segments = segments
		s.rings = rings
		_meshes[key] = s
	return _meshes[key]

static func shared_cyl(r: float, h: float) -> CylinderMesh:
	var key := "c|%s|%s" % [r, h]
	if not _meshes.has(key):
		_meshes[key] = cyl(r, h)
	return _meshes[key]

static func shared_box(size: Vector3) -> BoxMesh:
	var key := "b|%s" % size
	if not _meshes.has(key):
		_meshes[key] = box(size)
	return _meshes[key]

## Merges every MeshInstance3D under `root` into a few big meshes: one surface per
## material, so a model made of 20 parts draws in a handful of calls instead of 20
## (and the same again for each shadow pass). Looks exactly the same.
## chunk > 0 splits the result into a grid of that size (meters) so parts of the
## map that are off screen still get culled. Lights, collision and anything under
## a node in `skip` are left alone. Returns the merged MeshInstance3Ds, added to root.
static func bake(root: Node3D, chunk: float = 0.0, skip: Array = []) -> Array:
	var groups := {}   # key -> {mat, shadow, parts: [[mesh, xform]]}
	var to_free: Array = []
	var inv := root.global_transform.affine_inverse()
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var skipped := false
		for s in skip:
			if s == mi or s.is_ancestor_of(mi):
				skipped = true
				break
		if skipped or not mi.is_visible_in_tree() or mi.mesh == null:
			continue
		var xf: Transform3D = inv * mi.global_transform
		var cell := Vector2i.ZERO
		if chunk > 0.0:
			var c: Vector3 = xf * mi.mesh.get_aabb().get_center()
			cell = Vector2i(floori(c.x / chunk), floori(c.z / chunk))
		for si in mi.mesh.get_surface_count():
			var mat: Material = mi.material_override if mi.material_override != null else mi.get_active_material(si)
			var col := Color.WHITE
			var key: String
			var own = null
			if _mat_info.has(mat):   # a plain Gfx color: share one vertex-color material
				var info: Array = _mat_info[mat]
				col = info[0]
				mat = vc_material(info[1], info[2], info[3], info[4])
				key = "vc|%d|%d|%s" % [mat.get_instance_id(), mi.cast_shadow, cell]
			elif pack_info.has(mat):   # a tinted fungus or crystal: the tint goes into the vertices
				own = pack_info[mat][1]
				mat = pack_info[mat][0]
				key = "pk|%d|%d|%s" % [mat.get_instance_id(), mi.cast_shadow, cell]
			else:
				key = "%d|%d|%s" % [mat.get_instance_id() if mat else 0, mi.cast_shadow, cell]
			if not groups.has(key):
				groups[key] = {"mat": mat, "shadow": mi.cast_shadow, "cell": cell, "parts": []}
			groups[key]["parts"].append([mi.mesh, si, xf, col] if own == null else [mi.mesh, si, xf, col, own])
		to_free.append(mi)
	# one ArrayMesh per (cell, shadow mode), one surface per material
	var meshes := {}
	for key in groups:
		var g: Dictionary = groups[key]
		var mkey := "%s|%d" % [g["cell"], g["shadow"]]
		if not meshes.has(mkey):
			meshes[mkey] = {"mesh": ArrayMesh.new(), "shadow": g["shadow"]}
		var am: ArrayMesh = meshes[mkey]["mesh"]
		if am.get_surface_count() >= RenderingServer.MAX_MESH_SURFACES:
			continue   # never hit in this game; parts would just stay unmerged
		var tan := g["mat"] is BaseMaterial3D and (g["mat"] as BaseMaterial3D).normal_enabled
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _merge_arrays(g["parts"], tan))
		am.surface_set_material(am.get_surface_count() - 1, g["mat"])
	for mi in to_free:
		mi.get_parent().remove_child(mi)
		mi.free()
	var out: Array = []
	for mkey in meshes:
		var mi := MeshInstance3D.new()
		mi.mesh = meshes[mkey]["mesh"]
		mi.cast_shadow = meshes[mkey]["shadow"]
		root.add_child(mi)
		out.append(mi)
	return out

# ---- Level of detail when merging ----
# Imported models (the nature kit) carry simplified versions of themselves (LODs). Merging
# used to keep only the full-detail version, so a 0.6 m shelf fungus cost 3,200 triangles
# (shelves alone were 60% of the map). Now each part uses the simplest version whose shape
# error, at the size it is placed, stays under LOD_TOL metres: too small to see.
const LOD_TOL := 0.05   # a quarter-detail shelf fungus looks the same from 3 m
static var lod_bias := 1.0   # >1 picks coarser LODs (the ankle-high undergrowth uses 3)
static var _lod_cache: Dictionary = {}   # "mesh rid|surface|lod" -> PackedInt32Array

## Index list of the simplest LOD that is close enough at this scale, or empty for full detail
static var _lod_info: Dictionary = {}   # "mesh rid|surface" -> [edge lengths, surface data]
static func _lod_indices(mesh: Mesh, si: int, scale: float) -> PackedInt32Array:
	# mesh_get_surface copies the whole surface off the GPU side, so ask once per mesh
	var ikey := "%d|%d" % [mesh.get_rid().get_id(), si]
	if not _lod_info.has(ikey):
		var sd0: Dictionary = RenderingServer.mesh_get_surface(mesh.get_rid(), si)
		var edges: Array = []
		for l in sd0.get("lods", []):
			edges.append(float(l["edge_length"]))
		_lod_info[ikey] = [edges, sd0 if not edges.is_empty() else {}]
	var edges: Array = _lod_info[ikey][0]
	var pick := -1
	for i in edges.size():   # listed from finest to coarsest
		if edges[i] * scale <= LOD_TOL * lod_bias:
			pick = i
		else:
			break
	if pick < 0:
		return PackedInt32Array()
	var key := "%s|%d" % [ikey, pick]
	if _lod_cache.has(key):
		return _lod_cache[key]
	var sd: Dictionary = _lod_info[ikey][1]
	var bytes: PackedByteArray = sd["lods"][pick]["index_data"]
	var out := PackedInt32Array()
	var count: int = sd.get("index_count", 0)
	var full: PackedByteArray = sd.get("index_data", PackedByteArray())
	if count > 0 and full.size() == count * 4:   # 32-bit indices
		out = bytes.to_int32_array()
	else:   # 16-bit indices (meshes under 65,536 vertices)
		out.resize(bytes.size() / 2)
		for i in out.size():
			out[i] = bytes.decode_u16(i * 2)
	_lod_cache[key] = out
	return out

# Joins mesh surfaces into one set of arrays, moved by their transforms.
# Normals use the inverse-transpose so squashed spheres light the same as before.
# UVs and tangents are kept too, so textured and normal-mapped models (the nature kit)
# still look right after merging. Parts without them get neutral values.
## A mesh surface's arrays, read once. (2026-12-18: surface_get_arrays reads the mesh back
## from the GPU, about 3 ms a call, and the map merges ~1,500 parts: that alone was most of a
## 10 s load. Primitive shapes are generated on the CPU instead, and everything is cached.)
static var _arrays: Dictionary = {}
static func _mesh_arrays(mesh: Mesh, si: int) -> Array:
	var key := "%d|%d" % [mesh.get_instance_id(), si]
	if not _arrays.has(key):
		_arrays[key] = (mesh as PrimitiveMesh).get_mesh_arrays() if mesh is PrimitiveMesh else mesh.surface_get_arrays(si)
	return _arrays[key]

## Forget cached arrays (the map is rebuilt from scratch on each new map)
static func clear_cache() -> void:
	_arrays.clear()
	_lod_info.clear()   # keyed by mesh RIDs, which can be reused once a mesh is freed
	_lod_cache.clear()

static func _merge_arrays(parts: Array, tangents: bool = true) -> Array:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var tans := PackedFloat32Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	var uv2 := PackedVector2Array()
	for p in parts:
		var arr: Array = _mesh_arrays(p[0], p[1])
		var xf: Transform3D = p[2]
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var base := verts.size()
		verts.append_array(xf * v)
		# inverse-transpose keeps squashed shapes lit right; the renderer normalizes per pixel
		norms.append_array(Transform3D(xf.basis.inverse().transposed(), Vector3.ZERO) * n)
		if p.size() > 4:
			var u2 := PackedVector2Array()
			u2.resize(v.size())
			u2.fill(p[4])
			uv2.append_array(u2)
		var vc = arr[Mesh.ARRAY_COLOR]
		if vc != null and vc.size() == v.size():
			var own: Color = p[3] if p.size() > 3 else Color.WHITE
			if own == Color.WHITE:
				cols.append_array(vc)
			else:   # a shaded model in a plain Gfx color (cavern_kit.gd): both
				for c: Color in vc:
					cols.append(Color(c.r * own.r, c.g * own.g, c.b * own.b, own.a))
		else:
			var tint: Color = p[3] if p.size() > 3 else Color.WHITE
			var cc := PackedColorArray()
			cc.resize(v.size())
			cc.fill(tint)
			cols.append_array(cc)
		var uv = arr[Mesh.ARRAY_TEX_UV]
		if uv != null and uv.size() == v.size():
			uvs.append_array(uv)
		else:
			var z := PackedVector2Array()
			z.resize(v.size())
			uvs.append_array(z)
		if tangents:   # only normal-mapped materials need them
			var tg = arr[Mesh.ARRAY_TANGENT]
			if tg != null and tg.size() == v.size() * 4:
				var b := xf.basis
				for i in v.size():
					var t3: Vector3 = (b * Vector3(tg[i * 4], tg[i * 4 + 1], tg[i * 4 + 2])).normalized()
					tans.append(t3.x); tans.append(t3.y); tans.append(t3.z); tans.append(tg[i * 4 + 3])
			else:
				for i in v.size():
					tans.append(1.0); tans.append(0.0); tans.append(0.0); tans.append(1.0)
		var src = arr[Mesh.ARRAY_INDEX]
		if src != null and not src.is_empty() and not (p[0] is PrimitiveMesh):   # primitives have no LODs
			var s3 := xf.basis.get_scale()
			var lod := _lod_indices(p[0], p[1], maxf(absf(s3.x), maxf(absf(s3.y), absf(s3.z))))
			if not lod.is_empty():
				src = lod
		if src == null or src.is_empty():
			for i in v.size():
				idx.append(base + i)
		else:
			var flip := xf.basis.determinant() < 0.0   # mirrored part: keep faces pointing out
			var start := idx.size()
			idx.resize(start + src.size())
			var tri := 0
			if flip:
				while tri < src.size():
					idx[start + tri] = base + src[tri]
					idx[start + tri + 1] = base + src[tri + 2]
					idx[start + tri + 2] = base + src[tri + 1]
					tri += 3
			else:
				for i in src.size():
					idx[start + i] = base + src[i]
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = verts
	out[Mesh.ARRAY_NORMAL] = norms
	out[Mesh.ARRAY_TEX_UV] = uvs
	if not uv2.is_empty():
		out[Mesh.ARRAY_TEX_UV2] = uv2
	out[Mesh.ARRAY_TANGENT] = tans if tangents else null
	out[Mesh.ARRAY_COLOR] = cols
	out[Mesh.ARRAY_INDEX] = idx
	return out
