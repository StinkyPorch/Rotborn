class_name BossLook
## How the Lantern Keeper and the Rot King are dressed (2026-12-24): the cartoon bodies in the cave's own
## colours, a halo of candles on him, a crown on the King, and what grows on both. Same on every screen,
## in the fight and on the sign between rounds. Models: models/enemies/bosses.glb (tools/blender/boss_kit.py).

const FILE := "res://models/enemies/bosses.glb"
# material name in the body's file -> its colour here
const PAINT := {
	"Mushroom_King": {"MushroomKing_Main": Color(0.44, 0.31, 0.31), "MushroomKing_Secondary": Color(0.40, 0.03, 0.045), "Orc_Main": Color(0.20, 0.07, 0.13), "Eye_White": Color(1.0, 0.5, 0.12)},
	"Ghost_Skull": {"Ghost_Main": Color(0.045, 0.085, 0.10), "Ghost_Secondary": Color(0.60, 0.55, 0.43)},
}
# what they wear: [part, bone, where (in the body file's own units, Y up, facing +Z), size, turned (x, y, z)]
const WORN := {
	"Mushroom_King": [["crown", "Head", Vector3(0, 3.0, 0.08), 1.32, Vector3(0.1, 0, 0.07)],
		["cluster", "UpperArm.L", Vector3(0.42, 1.78, -0.16), 0.62, Vector3(-0.2, 0.6, -0.5)],
		["cluster", "UpperArm.R", Vector3(-0.42, 1.78, -0.16), 0.5, Vector3(-0.2, 2.4, 0.5)],
		["cluster", "Torso", Vector3(0, 1.55, -0.52), 0.75, Vector3(-1.1, 0, 0)]],
	"Ghost_Skull": [["candles", "Head", Vector3(0, 2.86, 0.0), 1.42, Vector3(-0.1, 0, 0.07)],
		["eye", "Head", Vector3(0.28, 1.93, 0.55), 0.12, Vector3.ZERO], ["eye", "Head", Vector3(-0.28, 1.93, 0.55), 0.12, Vector3.ZERO],
		["cluster", "UpperArm.L", Vector3(0.45, 1.7, -0.12), 0.42, Vector3(0, 1.0, -0.6)],
		["cluster", "Torso", Vector3(-0.1, 1.5, -0.62), 0.55, Vector3(-1.2, 0, 0)]],
}
static var _meshes := {}
static var _mat: ShaderMaterial
static var _paints := {}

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
	if id == "eye":   # a soul burning in the socket
		return Gfx.part(Gfx.sphere(1.0), Color(0.45, 1.0, 0.72), Vector3.ZERO, true)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh(id)
	mi.material_override = mat()
	return mi

## m: the body as loaded and scaled (enemy_skins.gd build)
static func dress(file: String, m: Node3D) -> void:
	for mi: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(i) as BaseMaterial3D
			if src != null:
				mi.set_surface_override_material(i, _paint(file, src))
	var sks := m.find_children("*", "Skeleton3D", true, false)
	if sks.is_empty() or mesh("crown") == null:
		return
	var sk: Skeleton3D = sks[0]
	var into := Transform3D.IDENTITY   # the skeleton's space -> the file's
	var n: Node = sk
	while n != m:
		into = (n as Node3D).transform * into
		n = n.get_parent()
	for w: Array in WORN[file]:
		var b := sk.find_bone(w[1])
		if b < 0:
			b = sk.find_bone(String(w[1]).replace(".", "_"))
		if b < 0:
			continue
		var att := BoneAttachment3D.new()
		att.bone_name = sk.get_bone_name(b)
		sk.add_child(att)
		var p: Node3D = part(w[0]) if w[0] != "cluster" else ItemKit.add(att, "cluster", Vector3.ZERO, Color.WHITE, 1.0, 0.05, true)
		if p.get_parent() == null:
			att.add_child(p)
		p.transform = (into * sk.get_bone_global_rest(b)).affine_inverse() * Transform3D(Basis.from_euler(w[4]).scaled(Vector3.ONE * float(w[3])), w[2])

static func _paint(file: String, src: BaseMaterial3D) -> Material:
	var key := file + "|" + src.resource_name
	if not _paints.has(key):
		var c: BaseMaterial3D = src.duplicate()
		c.metallic = 0.0
		c.roughness = 0.85
		c.rim_enabled = true
		c.rim = 0.5
		c.rim_tint = 0.7
		if src.resource_name == "Eye_White" and file == "Mushroom_King":
			c.emission_enabled = true
			c.emission = Color(1.0, 0.35, 0.05)
			c.emission_energy_multiplier = 0.7
		c.albedo_color = PAINT[file].get(src.resource_name, src.albedo_color)
		_paints[key] = c
	return _paints[key]
