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
const UNDER := -1
static func bake(root: Node3D, chunk: float = 0.0, skip: Array = []) -> Array:
	var groups := {}   # key -> {mat, shadow, parts: [[mesh, xform]]}
	var deep := chunk > 0.0 and root.is_in_group("has_tunnels")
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
		var cell := Vector3i.ZERO
		if chunk > 0.0:
			var box: AABB = xf * mi.mesh.get_aabb()
			var c := box.get_center()
			# (down in the tunnels: its own chunks, which scenery.gd hides while nobody can see them)
			cell = Vector3i(floori(c.x / chunk), UNDER if deep and c.y < -1.0 and box.end.y < -0.5 else 0, floori(c.z / chunk))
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
	# (2026-12-27: worked out on every core at once, then made into meshes here, in the same order)
	var meshes := {}
	var jobs: Array = []   # [mesh key, material, parts, with tangents, with LODs]
	var casters := {}   # cell -> the parts whose shadow a simple stand-in casts
	for key in groups:
		var g: Dictionary = groups[key]
		if chunk > 0.0 and g["shadow"] == GeometryInstance3D.SHADOW_CASTING_SETTING_ON and _solid(g["mat"]):
			if g["cell"].y != UNDER:   # (the sun never gets down there)
				if not casters.has(g["cell"]):
					casters[g["cell"]] = []
				casters[g["cell"]].append_array(g["parts"])
			g["shadow"] = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mkey := "%s|%d" % [g["cell"], g["shadow"]]
		if not meshes.has(mkey):
			meshes[mkey] = {"mesh": ArrayMesh.new(), "shadow": g["shadow"], "under": g["cell"].y == UNDER}
		var tan := g["mat"] is BaseMaterial3D and (g["mat"] as BaseMaterial3D).normal_enabled
		jobs.append([mkey, g["mat"], g["parts"], tan, chunk > 0.0])
		for p in g["parts"]:   # (only this thread may ask the renderer)
			_mesh_arrays(p[0], p[1])
			if not (p[0] is PrimitiveMesh):
				_lod_edges(p[0], p[1])
	var made: Array = []
	made.resize(jobs.size())
	spread(func(i: int) -> void:
		var arrays := _merge_arrays(jobs[i][2], jobs[i][3])
		made[i] = [arrays, _merge_lods(jobs[i][2], arrays[Mesh.ARRAY_INDEX].size()) if jobs[i][4] else {}], jobs.size())
	for i in jobs.size():
		var am: ArrayMesh = meshes[jobs[i][0]]["mesh"]
		if am.get_surface_count() >= RenderingServer.MAX_MESH_SURFACES:
			continue   # never hit in this game; parts would just stay unmerged
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, made[i][0], [], made[i][1])
		am.surface_set_material(am.get_surface_count() - 1, jobs[i][1])
		if chunk > 0.0:
			fresh.get_or_add(am, []).append(made[i][0])
	for mi in to_free:
		mi.get_parent().remove_child(mi)
		mi.free()
	var out: Array = []
	for mkey in meshes:
		var mi := MeshInstance3D.new()
		mi.mesh = meshes[mkey]["mesh"]
		mi.cast_shadow = meshes[mkey]["shadow"]
		if meshes[mkey]["under"]:
			mi.add_to_group("tunnel_chunks")
		root.add_child(mi)
		out.append(mi)
	for am in _shadow_meshes(casters.values()):   # (see "Shadow stand-ins")
		if am != null:
			var mi := MeshInstance3D.new()
			mi.mesh = am
			mi.material_override = _shadow_mat()
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			root.add_child(mi)
			out.append(mi)
	return out

## work(i) for every i below n, on every core at once; waits for all of it. No nodes, no renderer in there
static func spread(work: Callable, n: int) -> void:
	if n > 0:
		WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(work, n, -1, true))
static var fresh := {}   # mesh -> its surfaces' arrays, as just merged (reading them back from the renderer is slow). Until clear_cache
static var _lock := Mutex.new()   # for the lists below that fill up meanwhile

# ---- Level of detail when merging ----
# Imported models (the nature kit) carry simplified versions of themselves (LODs). Merging
# used to keep only the full-detail version, so a 0.6 m shelf fungus cost 3,200 triangles
# (shelves alone were 60% of the map). Now each part uses the simplest version whose shape
# error, at the size it is placed, stays under LOD_TOL metres: too small to see.
const LOD_TOL := 0.05   # (models that must stay round up close have their own, below)
static var fine: Dictionary = {}   # mesh -> its own LOD_TOL: round models that must stay smooth up close (plants.gd)
static var lod_bias := 1.0   # >1 picks coarser LODs (the ankle-high undergrowth uses 3)
static var _lod_cache: Dictionary = {}   # "mesh rid|surface|lod" -> PackedInt32Array

## Index list of the simplest LOD that is close enough at this scale, or empty for full detail
static var _lod_info: Dictionary = {}   # "mesh rid|surface" -> [edge lengths, surface data]
static func _lod_edges(mesh: Mesh, si: int) -> Array:
	# mesh_get_surface copies the whole surface off the GPU side, so ask once per mesh
	var ikey := "%d|%d" % [mesh.get_rid().get_id(), si]
	if not _lod_info.has(ikey):
		var sd0: Dictionary = RenderingServer.mesh_get_surface(mesh.get_rid(), si)
		var edges: Array = []
		for l in sd0.get("lods", []):
			edges.append(float(l["edge_length"]))
		_lod_info[ikey] = [edges, sd0 if not edges.is_empty() else {}]
	return _lod_info[ikey][0]

static func _lod_indices(mesh: Mesh, si: int, scale: float, tol := LOD_TOL * lod_bias) -> PackedInt32Array:
	var ikey := "%d|%d" % [mesh.get_rid().get_id(), si]
	var edges: Array = _lod_edges(mesh, si)
	var pick := -1
	for i in edges.size():   # listed from finest to coarsest
		if edges[i] * scale <= tol:
			pick = i
		else:
			break
	return _lod_list(ikey, pick)

static func _lod_list(ikey: String, pick: int) -> PackedInt32Array:
	if pick < 0:
		return PackedInt32Array()
	var key := "%s|%d" % [ikey, pick]
	_lock.lock()
	var had = _lod_cache.get(key)
	_lock.unlock()
	if had != null:
		return had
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
	_lock.lock()
	_lod_cache[key] = out
	_lock.unlock()
	return out

# ---- LODs of the merged chunks (2026-12-23, 240 fps) ----
# The merged pieces keep their models' simpler versions as LODs of the whole chunk, so far-away
# chunks draw with fewer triangles (the engine picks: the change is under a pixel on screen).
const LOD_STEPS := [0.025, 0.05, 0.1, 0.2, 0.4, 0.8]   # shape error in metres

## Triangle list of a part, simplified to `tol` metres
static func _part_indices(p: Array, tol: float) -> PackedInt32Array:
	var src = _mesh_arrays(p[0], p[1])[Mesh.ARRAY_INDEX]
	if src == null:
		return PackedInt32Array()
	if not src.is_empty() and not (p[0] is PrimitiveMesh):
		var s3 := (p[2] as Transform3D).basis.get_scale().abs()
		var lod := _lod_indices(p[0], p[1], maxf(s3.x, maxf(s3.y, s3.z)), tol)
		if not lod.is_empty():
			return lod
	return src

static func _merge_lods(parts: Array, full: int) -> Dictionary:
	var out := {}
	var had := full
	var least := LOD_TOL * lod_bias
	var any_fine := parts.any(func(p: Array) -> bool: return fine.has(p[0]))
	for tol: float in LOD_STEPS:
		if tol <= least and not any_fine:
			continue
		var idx := PackedInt32Array()
		var base := 0
		for p in parts:
			var verts: int = _mesh_arrays(p[0], p[1])[Mesh.ARRAY_VERTEX].size()
			var src := _part_indices(p, tol if fine.has(p[0]) else maxf(tol, least))
			if src.is_empty():
				return {}   # (a part without an index list: never in this game)
			_append_indices(idx, src, base, (p[2] as Transform3D).basis.determinant() < 0.0)
			base += verts
		if idx.size() < had * 0.8:   # (worth another list)
			out[tol] = idx
			had = idx.size()
	return out

static func _append_indices(idx: PackedInt32Array, src: PackedInt32Array, base: int, flip: bool) -> void:
	var start := idx.size()
	idx.resize(start + src.size())
	if flip:   # mirrored part: keep faces pointing out
		for tri in range(0, src.size(), 3):
			idx[start + tri] = base + src[tri]
			idx[start + tri + 1] = base + src[tri + 2]
			idx[start + tri + 2] = base + src[tri + 1]
	else:
		for i in src.size():
			idx[start + i] = base + src[i]

# ---- Shadow stand-ins (2026-12-23, 240 fps) ----
# The sun drew every triangle of the map again for each of its four shadow maps. Each chunk now
# casts its shadow with one plain mesh made of the parts' simpler versions; the soft edges hide it.
const SHADOW_TOL := 0.12
const SHADOW_STEPS := [0.3, 0.7]
const SHADOW_MIN := 0.4   # things smaller than this cast none (the undergrowth never did)
static var _shadow_m: StandardMaterial3D
static func _shadow_mat() -> StandardMaterial3D:
	if _shadow_m == null:
		_shadow_m = StandardMaterial3D.new()
	return _shadow_m

## Does this material cover its whole surface? (cut-out leaves cast their own shadows)
static func _solid(m: Material) -> bool:
	if m is BaseMaterial3D:
		return m.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED and m.cull_mode == BaseMaterial3D.CULL_BACK
	return m == null or m is ShaderMaterial and m.shader.resource_path.get_file() in ["vcolor.gdshader", "fungus.gdshader",
		"sediment.gdshader", "ruin.gdshader", "altar.gdshader", "altar_cap.gdshader", "altar_door.gdshader", "crystal.gdshader", "kit_solid.gdshader", "cavern_floor.gdshader"]

## The simpler versions of a mesh for shadows: [[shape error, points, indices], ...] finest first. Points that
## only differ in normal or colour are one here, so it simplifies much further than the visible one
static var _shadow_parts: Dictionary = {}
static func _shadow_key(p: Array) -> String:
	return "%d|%d" % [p[0].get_instance_id(), p[1]]

static func _shadow_list(arr: Array) -> Array:
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var src = arr[Mesh.ARRAY_INDEX]
	if src == null or src.is_empty():
		src = PackedInt32Array(range(v.size()))
	var welded := _compact(v, src)
	var list := [[0.0, welded[0], welded[1]]]
	if welded[1].size() > 90:
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = welded[0]
		a[Mesh.ARRAY_INDEX] = welded[1]
		var im := ImporterMesh.new()
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a)
		im.generate_lods(180.0, 180.0, [])
		for i in im.get_surface_lod_count(0):
			var c := _compact(welded[0], im.get_surface_lod_indices(0, i))
			list.append([im.get_surface_lod_size(0, i), c[0], c[1]])
	return list

static func _shadow_part(p: Array, tol: float) -> Array:
	var key := _shadow_key(p)
	var s3 := (p[2] as Transform3D).basis.get_scale().abs()
	var s := maxf(s3.x, maxf(s3.y, s3.z))
	var best: Array = _shadow_parts[key][0]
	for e: Array in _shadow_parts[key]:
		if e[0] * s > tol:
			break
		best = e
	return [best[1], best[2]]

## Only the points these triangles use, each once: [points, indices]
static func _compact(v: PackedVector3Array, src: PackedInt32Array) -> Array:
	var at := {}
	var pts := PackedVector3Array()
	var ix := PackedInt32Array()
	ix.resize(src.size())
	for i in src.size():
		var q := v[src[i]]
		var k: int = at.get(q, -1)
		if k < 0:
			k = pts.size()
			at[q] = k
			pts.append(q)
		ix[i] = k
	return [pts, ix]

## One for each list of parts (null: nothing big enough in it)
static func _shadow_meshes(lists: Array) -> Array:
	var todo := {}
	for i in lists.size():
		lists[i] = lists[i].filter(func(p): return ((p[2] as Transform3D) * (p[0] as Mesh).get_aabb()).get_longest_axis_size() >= SHADOW_MIN)
		for p in lists[i]:
			var key := _shadow_key(p)
			if not _shadow_parts.has(key):
				todo[key] = _mesh_arrays(p[0], p[1])
	var keys := todo.keys()
	var got: Array = []
	got.resize(keys.size())
	spread(func(i: int) -> void: got[i] = _shadow_list(todo[keys[i]]), keys.size())
	for i in keys.size():
		_shadow_parts[keys[i]] = got[i]
	var made: Array = []
	made.resize(lists.size())
	spread(func(i: int) -> void: made[i] = _shadow_arrays(lists[i]), lists.size())
	return made.map(func(a):
		if a.is_empty():
			return null
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a[0], [], a[1])
		return am)

static func _shadow_arrays(parts: Array) -> Array:
	var verts := PackedVector3Array()
	var lists: Array = []
	for tol: float in [SHADOW_TOL] + SHADOW_STEPS:
		var idx := PackedInt32Array()
		var pts := PackedVector3Array()
		for p in parts:
			var e := _shadow_part(p, tol)
			_append_indices(idx, e[1], verts.size() + pts.size(), (p[2] as Transform3D).basis.determinant() < 0.0)
			pts.append_array((p[2] as Transform3D) * (e[0] as PackedVector3Array))
		if lists.is_empty() or idx.size() < lists[-1][1].size() * 0.7:
			lists.append([tol, idx])
			verts.append_array(pts)
	if verts.is_empty():
		return []
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_INDEX] = lists[0][1]
	var lods := {}
	for l in lists.slice(1):
		lods[l[0]] = l[1]
	return [arr, lods]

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
	_shadow_parts.clear()
	fresh.clear()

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
			var lod := _lod_indices(p[0], p[1], maxf(absf(s3.x), maxf(absf(s3.y), absf(s3.z))), fine.get(p[0], LOD_TOL * lod_bias))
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
