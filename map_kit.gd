extends RefCounted
## Blender models for the altar tower, the sealed room and the tunnels (2026-12-22).
## Source: tools/blender/b_altar.py -> models/altar/Altar.glb and b_tunnel.py -> models/tunnel/Tunnel.glb, sets of named meshes: "altar/ward" is
## the mesh ward in it. The map is still laid out by the old code (its shapes decide the collision
## and use up the shared random numbers, which co-op needs to be the same on every screen); this
## only swaps what they look like. A missing model leaves the old shape in place.
## Nothing here may call randf()/randi().

const FILES := {"altar": "res://models/altar/Altar.glb", "tunnel": "res://models/tunnel/Tunnel.glb"}
static var _meshes := {}   # "altar/ward" -> Mesh
static var _plain := {}    # the same without painted colours, single surfaces (see split)
static var _loaded := {}
static var _mats := {}

static func _material(kind: String) -> ShaderMaterial:
	if not _mats.has(kind):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/kit_%s.gdshader" % ("glow" if kind in ["glow", "flame"] else "solid"))
		match kind:
			"stone", "metal":
				m.set_shader_parameter("detail", load("res://models/nature/Rocks_Diffuse.png"))
				if kind == "metal":
					m.set_shader_parameter("rough", 0.42)
					m.set_shader_parameter("metal", 0.45)
					m.set_shader_parameter("grain", 0.35)
			"flame":
				m.set_shader_parameter("sway", 1.0)
		_mats[kind] = m
	return _mats[kind]

static func mesh(name: String) -> Mesh:
	var file := name.get_slice("/", 0)
	if not _loaded.has(file):
		_loaded[file] = true
		var path: String = FILES.get(file, "")
		var ps := load(path) as PackedScene if ResourceLoader.exists(path) else null
		if ps != null:
			var root := ps.instantiate()
			for mi in root.find_children("*", "MeshInstance3D", true, false):
				var me: Mesh = mi.mesh
				for si in me.get_surface_count():
					var src := me.surface_get_material(si)
					var kind := src.resource_name if src != null else "stone"
					me.surface_set_material(si, _material(kind if kind in ["stone", "metal", "glow", "flame"] else "stone"))
				_meshes["%s/%s" % [file, mi.name]] = me
			root.free()
	return _meshes.get(name)

static func has(name: String) -> bool:
	return mesh(name) != null

static func clear(node: Node3D) -> void:
	for c in node.get_children():
		if c is MeshInstance3D:
			node.remove_child(c)
			c.queue_free()

## One surface of a model without its painted colours, for parts that take a map colour
static func plain(name: String, kind: String) -> Mesh:
	var key := name + "#" + kind
	if not _plain.has(key):
		var me := mesh(name)
		if me == null:
			return null
		for si in me.get_surface_count():
			if me.surface_get_material(si) == _material(kind):
				var arr := me.surface_get_arrays(si)
				arr[Mesh.ARRAY_COLOR] = null
				var am := ArrayMesh.new()
				am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
				_plain[key] = am
	return _plain.get(key)

## Adds a model with some of its surfaces in map colours: {"stone": Color, "glow": Color}
static func split(parent: Node3D, name: String, cols: Dictionary, pos := Vector3.ZERO, yaw := 0.0, scl := Vector3.ONE) -> void:
	for kind: String in cols:
		var me := plain(name, kind)
		if me != null:
			var mi := Gfx.part(me, cols[kind], pos, kind == "glow")
			mi.transform = Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(scl), pos)
			parent.add_child(mi)

## Adds a model in its own painted colours. False when it is missing
static func add(parent: Node3D, name: String, pos := Vector3.ZERO, yaw := 0.0, scl := Vector3.ONE) -> bool:
	var me := mesh(name)
	if me == null:
		return false
	var mi := MeshInstance3D.new()
	mi.mesh = me
	mi.transform = Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(scl), pos)
	parent.add_child(mi)
	return true
