extends RefCounted
## (Loaded by path: const GROWTH := preload("res://hero_growth.gd"))
## What makes each of the seven heroes a figure of their own (2026-12-24): a build (a broad Bulwark, a
## small Emily), softer light with their colour on the edges (shaders/hero.gdshaderinc), and one thing the
## cavern has grown on their back: shelves, fern wings, a red cap, bells, a shell, petals, ghost caps
## (models/heroes/growth, made by tools/blender/hero_growth.py).

const DIR := "res://models/heroes/growth/"
## look id -> [height, chest, arms, head, hands, calves], 1 = as modelled
const BUILD := {"delver": [1.0, 1.0, 1.0, 1.02, 1.05, 1.03], "huntress": [0.98, 0.96, 0.98, 1.02, 1.0, 1.0],
	"sellsword": [1.06, 1.12, 1.12, 0.92, 1.3, 1.0], "witch": [0.97, 0.96, 0.96, 1.05, 1.02, 1.0],
	"bulwark": [1.06, 1.12, 1.12, 0.92, 1.3, 1.0], "emily": [0.93, 0.95, 0.95, 1.07, 1.02, 1.0], "reaper": [1.05, 0.98, 0.98, 1.0, 1.05, 0.98]}

const HEAVY := preload("res://hero_heavy.gd")   # Sellsword and Bulwark, the strongmen
## how far out a strongman's back is
const GROWN := {"sellsword": Vector3(0, -0.02, -0.06), "bulwark": Vector3(0, 0, -0.085)}
static var _mats := {}

static func height(id: String) -> float:
	return BUILD[id][0] if BUILD.has(id) else 1.0

## Call once the model stands and its animations are set up
static func dress(hm: HeroModel) -> void:
	var id: String = hm.look_id
	if not BUILD.has(id):
		return
	var col: Color = Heroes.data(id).get("color", Color.WHITE)
	var sk: Skeleton3D = hm.skeleton
	var b: Array = BUILD[id]
	var heavy: bool = HEAVY.has(id)
	if heavy:
		HEAVY.feed(hm)
	_size(sk, "spine_02", Vector3.ONE * b[1])   # (all above grows with it: the next ones undo that)
	_size(sk, "neck_01", Vector3.ONE * (b[3] / b[1]))
	for s in ["_l", "_r"]:
		_size(sk, "upperarm" + s, Vector3.ONE * (b[2] / b[1]))
		_size(sk, "hand" + s, Vector3.ONE * (b[4] / b[2]))
		_size(sk, "calf" + s, Vector3(b[5], 1.0, b[5]))
	for mi: MeshInstance3D in hm._outfit_meshes + hm._hair_meshes:
		for i in mi.mesh.get_surface_count():
			var src := mi.get_active_material(i) as StandardMaterial3D
			if src != null and src.shading_mode != BaseMaterial3D.SHADING_MODE_UNSHADED:
				mi.set_surface_override_material(i, _paint(src, id, col))
	if not ResourceLoader.exists(DIR + id + ".glb"):
		return
	var g: Node = (load(DIR + id + ".glb") as PackedScene).instantiate()
	var to_root := hm._to_root(sk)
	for mi: MeshInstance3D in g.find_children("*", "MeshInstance3D", true, false):
		var bone := sk.find_bone(mi.name)
		if bone < 0:
			continue
		var att := BoneAttachment3D.new()
		att.bone_name = mi.name
		sk.add_child(att)
		var n := MeshInstance3D.new()
		n.mesh = mi.mesh
		n.material_override = _growth(id, col)
		var moved := Transform3D(Basis(), GROWN.get(id, Vector3.ZERO) if heavy and mi.name == "spine_03" else (Vector3(0.03, -0.025, 0) if heavy else Vector3.ZERO))
		n.transform = sk.get_bone_global_rest(bone).affine_inverse() * moved * to_root.affine_inverse()
		att.add_child(n)
	g.free()

static func _size(sk: Skeleton3D, bone: String, k: Vector3) -> void:
	var i := sk.find_bone(bone)
	if i >= 0:
		sk.set_bone_pose_scale(i, k)

static func _paint(src: StandardMaterial3D, id: String, col: Color) -> ShaderMaterial:
	var key := [src, id]
	if not _mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/hero_two.gdshader" if src.cull_mode == BaseMaterial3D.CULL_DISABLED else "res://shaders/hero.gdshader")
		if src.albedo_texture != null:
			m.set_shader_parameter("tex", src.albedo_texture)
		m.set_shader_parameter("base", src.albedo_color)
		if src.normal_enabled and src.normal_texture != null:
			m.set_shader_parameter("relief", src.normal_texture)
			m.set_shader_parameter("relief_amt", src.normal_scale)
		if src.emission_enabled and src.emission_texture != null:
			m.set_shader_parameter("em_tex", src.emission_texture)
			m.set_shader_parameter("em", minf(src.emission_energy_multiplier, 1.5))
		m.set_shader_parameter("metal", src.metallic * 0.7)
		m.set_shader_parameter("rough", src.roughness if src.metallic > 0.1 else maxf(src.roughness, 0.86))
		m.set_shader_parameter("hero", col)
		_mats[key] = m
	return _mats[key]

static func _growth(id: String, col: Color) -> ShaderMaterial:
	if not _mats.has(id):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/hero_grown.gdshader")
		m.set_shader_parameter("hero", col)
		_mats[id] = m
	return _mats[id]
