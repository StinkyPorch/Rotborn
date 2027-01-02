extends RefCounted
## Model shapes the map building needs on the processor (2027-01-01). Asking the graphics card for one takes about
## 3 ms, and building the cave asks for some 800 of them: that was a third of the loading time. So what was asked for
## once is kept in a file: one that comes with the game (tools/mesh_store.gd makes it while a release is built), and
## one of your own for whatever that one lacks. Without either everything still works, only slower.
## Names no game classes: save_migrate.gd starts it before anything else is there. Loaded by path.

const SHIPPED := "res://mesh_store.bin"
const OWN := "user://mesh_store.bin"
const FORMAT := 1
const MOST := 160 * 1024 * 1024   # a file past this is thrown away and begun again

static var _had := {}             # key -> what was asked for
static var _more := {}            # the ones that are in neither file yet
static var _ever := {}            # (the ones that stay)
static var _own := {}             # shapes the game made up itself: mesh -> its arrays, a surface each
enum {SHUT, READING, OPEN}
static var _state := SHUT
static var _task := -1
static var asked := 0             # (for tests) from the graphics card...
static var waited := 0            # ...and how long that took, in microseconds

## Before a map is built (every time: it is all put away again in between)
static func begin() -> void:
	if _state == SHUT:
		_state = READING
		_task = WorkerThreadPool.add_task(_read, true, "mesh store")

static func _wait() -> void:
	if _state == READING:
		WorkerThreadPool.wait_for_task_completion(_task)
		_state = OPEN

static func _read() -> void:
	for path in [SHIPPED, OWN]:
		_had.merge(_file(path))

static func _file(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null or f.get_length() < 24 or f.get_length() > MOST:
		return {}
	if f.get_32() != FORMAT:
		return {}
	var full := f.get_64()
	var sum := f.get_buffer(16)
	var packed := f.get_buffer(f.get_length() - f.get_position())
	if full <= 0 or full > MOST * 4 or _sum(packed) != sum:   # (cut off while it was written, or damaged)
		return {}
	var got = bytes_to_var(packed.decompress(full, FileAccess.COMPRESSION_ZSTD))
	return got if got is Dictionary else {}

static func _sum(b: PackedByteArray) -> PackedByteArray:
	var h := HashingContext.new()
	h.start(HashingContext.HASH_MD5)
	h.update(b)
	return h.finish()

## Only models from files are kept (what the game makes up itself is different every run). How many points and how
## big it is go into the name, so a model that was changed is asked for again
static func _key(what: String, mesh: Mesh, si := 0) -> String:
	var m := mesh as ArrayMesh
	if m == null or not m.resource_path.contains("::"):
		return ""
	var n := ""
	for i in m.get_surface_count():
		n += "%d,%d;" % [m.surface_get_array_len(i), m.surface_get_array_index_len(i)]
	return "%s|%d|%s|%s|%s" % [what, si, m.resource_path, n, m.get_aabb()]

static func _take(key: String, ask: Callable) -> Variant:
	if key != "":
		_wait()
		if _had.has(key):
			return _had[key]
	var t := Time.get_ticks_usec()
	var v = ask.call()
	asked += 1
	waited += Time.get_ticks_usec() - t
	if key != "" and _state == OPEN:
		_had[key] = v
		_more[key] = v
	return v

## The mesh a SurfaceTool made, and its arrays kept: asking for them back is what takes so long
static func made(st: SurfaceTool) -> ArrayMesh:
	var m := ArrayMesh.new()
	var arr := st.commit_to_arrays()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	know(m, arr)
	return m

## ever: a mesh that stays for the next map too
static func know(mesh: ArrayMesh, arr: Array, ever := false) -> void:
	if ever:
		_ever.get_or_add(mesh, []).append(arr)
	elif _state != SHUT:
		_own.get_or_add(mesh, []).append(arr)

static func _mine(mesh: Mesh) -> bool:
	return _own.has(mesh) or _ever.has(mesh)

## Boxes, balls and posts: the graphics card has those as well (get_mesh_arrays asks it). A box is the same box, stretched
static var _shapes := {}
static func _simple(mesh: PrimitiveMesh) -> Array:
	var b := mesh as BoxMesh
	if b != null and b.subdivide_width + b.subdivide_height + b.subdivide_depth == 0 and not b.flip_faces and not b.add_uv2:
		if not _shapes.has("box"):
			_shapes["box"] = BoxMesh.new().get_mesh_arrays()
		var out: Array = _shapes["box"].duplicate()
		out[Mesh.ARRAY_VERTEX] = Transform3D(Basis.from_scale(b.size), Vector3.ZERO) * (out[Mesh.ARRAY_VERTEX] as PackedVector3Array)
		return out
	return mesh.get_mesh_arrays()

static func arrays(mesh: Mesh, si: int) -> Array:
	if mesh is PrimitiveMesh:
		return _simple(mesh)
	if _mine(mesh):
		return (_own if _own.has(mesh) else _ever)[mesh][si]
	return _take(_key("arrays", mesh, si), func(): return mesh.surface_get_arrays(si))

static func faces(mesh: Mesh) -> PackedVector3Array:
	if mesh is PrimitiveMesh or _mine(mesh):
		var out := PackedVector3Array()
		for si in mesh.get_surface_count():
			var arr := arrays(mesh, si)
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var ix = arr[Mesh.ARRAY_INDEX]
			if ix == null or ix.is_empty():
				out.append_array(v)
				continue
			var at := out.size()
			out.resize(at + ix.size())
			for i in ix.size():
				out[at + i] = v[ix[i]]
		return out
	return _take(_key("faces", mesh), func(): return mesh.get_faces())

## The points of its hull
static func hull(mesh: Mesh, simplify := false) -> PackedVector3Array:
	return _take(_key("hull", mesh, int(simplify)), func():
		var s: ConvexPolygonShape3D = mesh.create_convex_shape(true, simplify)
		return s.points if s != null else PackedVector3Array())

## Its simpler versions: [[how far off, the indices], ...], finest first
static func lods(mesh: Mesh, si: int) -> Array:
	if mesh is PrimitiveMesh or _mine(mesh):
		return []
	return _take(_key("lods", mesh, si), func():
		var sd: Dictionary = RenderingServer.mesh_get_surface(mesh.get_rid(), si)
		var wide: bool = sd.get("index_count", 0) > 0 and sd.get("index_data", PackedByteArray()).size() == sd["index_count"] * 4
		var out: Array = []
		for l in sd.get("lods", []):
			var bytes: PackedByteArray = l["index_data"]
			var ix := PackedInt32Array()
			if wide:
				ix = bytes.to_int32_array()
			else:   # (meshes under 65,536 points)
				ix.resize(bytes.size() / 2)
				for i in ix.size():
					ix[i] = bytes.decode_u16(i * 2)
			out.append([float(l["edge_length"]), ix])
		return out)

## The map stands: put it all away, and write down what was new, on another thread
static var to := OWN
static func keep() -> int:
	_wait()
	_state = SHUT
	_had = {}
	_own = {}
	var new := _more
	_more = {}
	if new.is_empty():
		return -1
	return WorkerThreadPool.add_task(_write.bind(to, new), false, "mesh store")

static func _write(path: String, new: Dictionary) -> void:
	var all := _file(path)
	all.merge(new, true)
	var raw := var_to_bytes(all)
	var packed := raw.compress(FileAccess.COMPRESSION_ZSTD)
	if packed.size() > MOST - 64:
		DirAccess.remove_absolute(path)
		return
	var part := path + ".new"
	var f := FileAccess.open(part, FileAccess.WRITE)
	if f == null:
		return
	f.store_32(FORMAT)
	f.store_64(raw.size())
	f.store_buffer(_sum(packed))
	f.store_buffer(packed)
	f.close()
	if f.get_error() == OK:
		DirAccess.rename_absolute(part, path)
