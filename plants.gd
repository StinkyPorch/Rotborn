extends RefCounted
## The rounder greenery (models/caverns/plants.glb, made by tools/blender/cavern_plants.py), 2026-12-29.
## "Finer_X" models are put in by CavernKit.finer(); this keeps their detail through the merge and lays the grass.

const CavernKit := preload("res://cavern_kit.gd")
const CHUNK := 29.0       # grass comes in squares of this size
const NEAR := 35.0        # beyond this (from a square's middle) the clumps are drawn with a few blades
const TOL := 0.02        # how far a merged model may stray from its shape up close (m); further off Gfx.LOD_STEPS
const SCULPT := ["Finer_Mushroom_Laetiporus"]   # (sculpt.glb; its logs and rocks keep their shape well enough without)
const SCULPT_TOL := 0.022
const ROUND := ["Finer_Deadwood", "Finer_Sporewood", "Finer_Plant_1", "Finer_Plant_7", "Finer_Plant_2", "Finer_Fern_1", "Finer_Fern_2",
	"Finer_Pebble_Round_1", "Finer_Pebble_Round_2", "Finer_Pebble_Round_3", "Finer_Mushroom_Common", "Finer_Mushroom_RedCap", "Finer_Mushroom_Oyster",
	"Finer_Coral", "Finer_TinyCap", "Finer_GlowCap", "Finer_Puffball", "Finer_Vent"]

## Tells the merge which models stay smooth up close, and gives the plain drums, tables and stalks rounder sides.
## Called after the collision is built: only looks change.
static func keep_fine(root: Node) -> void:
	for m: Mesh in CavernKit.meshes(ROUND):
		Gfx.fine[m] = TOL
	for m: Mesh in CavernKit.meshes(SCULPT):
		Gfx.fine[m] = SCULPT_TOL
	var made := {}
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var c := mi.mesh as CylinderMesh
		if c != null and mi.has_meta("flag") and CavernKit.has("Flag"):
			mi.scale *= Vector3(c.bottom_radius, c.height, c.bottom_radius)
			mi.mesh = CavernKit.mesh("Flag", mi.global_position)
			Gfx.fine[mi.mesh] = TOL
			continue
		if c == null or c.radial_segments != 12:   # (Gfx.cyl and Gfx.cone)
			continue
		var s := mi.global_basis.get_scale()
		var r := maxf(c.bottom_radius, c.top_radius) * maxf(s.x, s.z)
		if r < 0.3:
			continue
		if not made.has(c):
			made[c] = c.duplicate()
			(made[c] as CylinderMesh).radial_segments = 24 if r < 1.2 else 40
		mi.mesh = made[c]

## parts: [Transform3D, Color] for each tuft. False: no models, the caller lays its own
static func grass(root: Node3D, parts: Array) -> bool:
	if not CavernKit.has("GrassBlades") or not CavernKit.has("GrassFar"):
		return false
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/grass.gdshader")
	var cells := {}
	for p in parts:
		var o: Vector3 = p[0].origin
		cells.get_or_add(Vector2i(floori(o.x / CHUNK), floori(o.z / CHUNK)), []).append(p)
	for c: Vector2i in cells:
		var n: int = cells[c].size()
		var kind: String = "_" + "abc"[posmod(c.x + c.y * 2, 3)]
		for far in [false, true]:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = true
			mm.mesh = CavernKit.mesh(("GrassFar" if far else "GrassBlades") + kind)
			mm.instance_count = n
			for i in n:
				mm.set_instance_transform(i, cells[c][i][0])
				mm.set_instance_color(i, cells[c][i][1])
			var mmi := MultiMeshInstance3D.new()
			mmi.multimesh = mm
			mmi.material_override = mat
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if far:
				mmi.visibility_range_begin = NEAR
			else:
				mmi.visibility_range_end = NEAR
			root.add_child(mmi)
	return true

## The moss cushions already laid (scenery.gd _multi): tufted instead of plain green
static func moss(root: Node3D) -> void:
	var pad := CavernKit.mesh("MossPad")
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/moss_pad.gdshader")
	mat.set_shader_parameter("detail", load("res://models/nature/Rocks_Diffuse.png"))
	for c in root.get_children():
		if c is MultiMeshInstance3D and pad != null and c.multimesh.mesh == pad:
			c.material_override = mat
