class_name BossLook
## Small boss props (models/enemies/bosses.glb, tools/blender/boss_kit.py): the soul lantern he hides in (soul_lantern.gd)

const FILE := "res://models/enemies/bosses.glb"
static var _meshes := {}
static var _mat: ShaderMaterial

static func mesh(id: String) -> Mesh:
	if _meshes.is_empty() and ResourceLoader.exists(FILE):
		var g: Node = (load(FILE) as PackedScene).instantiate()
		for mi: MeshInstance3D in g.find_children("*", "MeshInstance3D", true, false):
			_meshes[String(mi.name)] = mi.mesh
		g.free()
	return _meshes.get(id)

static func mat() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = load("res://shaders/hero_grown.gdshader")
		_mat.set_shader_parameter("hero", Color(1.0, 0.95, 0.85))
	return _mat

static func part(id: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh(id)
	mi.material_override = mat()
	return mi

