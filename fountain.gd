extends Node3D
## The mushroom fountain south-east of the start (2026-12-23; it was a frozen, slippery pool): three upturned
## caps with water falling from each to the next, in a shallow pool you walk through like any floor. The caps
## are solid and you can jump up them. Models: models/caverns/fountain.glb (tools/blender/cavern_fountain.py).

const CavernKit := preload("res://cavern_kit.gd")
const WATER := preload("res://shaders/fountain.gdshader")
const TEAL := Color(0.3, 1.0, 0.8)
const PINK := Color(0.95, 0.45, 0.6)
const TIERS := [[3.05, 0.0, 1.45], [2.05, 1.45, 3.1], [1.2, 3.1, 4.65]]        # radius, from, to: what you bump into
const FALLS := [[3.0, 3.25, 0.1, 1.5], [2.0, 2.2, 1.4, 3.15], [1.15, 1.3, 3.0, 4.7]]   # radius above, below, from, to

func build(sc: Node3D, pos: Vector3, radius: float) -> void:
	position = pos
	var pool := CylinderMesh.new()
	pool.top_radius = radius + 0.3
	pool.bottom_radius = radius + 0.3
	pool.height = 0.04
	pool.radial_segments = 64
	pool.rings = 1
	_mesh(pool, _water(false), Vector3(0, 0.1, 0))
	for f in FALLS:
		var sheet := CylinderMesh.new()
		sheet.top_radius = f[0]
		sheet.bottom_radius = f[1]
		sheet.height = f[3] - f[2]
		sheet.cap_top = false
		sheet.cap_bottom = false
		sheet.radial_segments = 48
		sheet.rings = 1
		_mesh(sheet, _water(true), Vector3(0, (f[2] + f[3]) * 0.5, 0))
	for part in [["FountainRim", CavernKit.fungus(TEAL, true)], ["Fountain", CavernKit.fungus(PINK)]]:
		var mi: MeshInstance3D = CavernKit.node(part[0], part[1], Vector3.ZERO)
		if mi != null:
			add_child(mi)
	var body := StaticBody3D.new()   # (for enemies; heroes have the caps' own shape, scenery.gd _fit_heroes)
	body.add_to_group(Scenery.WRAPS)
	add_child(body)
	var post := CollisionShape3D.new()
	var pole := CylinderShape3D.new()
	pole.radius = 0.4
	pole.height = 4.0
	post.shape = pole
	post.position.y = 2.0
	Scenery.hero_body(self).add_child(post)
	for t in TIERS:
		var cs := CollisionShape3D.new()
		var cy := CylinderShape3D.new()
		cy.radius = t[0]
		cy.height = t[2] - t[1]
		cs.shape = cy
		cs.position.y = (t[1] + t[2]) * 0.5
		body.add_child(cs)
	sc._omni(self, Vector3(0, 6.2, 0), Color(0.6, 1.0, 0.9), 2.0, 14.0).light_specular = 0.0
	sc._omni(self, Vector3(0, 1.4, 5.0), TEAL, 1.2, 9.0).light_specular = 0.0
	_spray()
	sc._reserve(pos, radius + 1.8, false)
	sc._reserve(pos, 3.8, true)

func _water(fall: bool) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = WATER
	m.set_shader_parameter("fall", fall)
	return m

func _mesh(me: Mesh, mat: Material, at: Vector3) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = me
	mi.material_override = mat
	mi.position = at
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

## Droplets jumping where the lowest sheet lands
func _spray() -> void:
	var p := CPUParticles3D.new()
	p.amount = 40
	p.lifetime = 0.7
	p.preprocess = 1.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	p.emission_ring_axis = Vector3.UP
	p.emission_ring_radius = 3.4
	p.emission_ring_inner_radius = 3.1
	p.emission_ring_height = 0.05
	p.direction = Vector3.UP
	p.spread = 35.0
	p.initial_velocity_min = 1.2
	p.initial_velocity_max = 2.6
	p.gravity = Vector3(0, -7.0, 0)
	p.scale_amount_min = 0.5
	p.mesh = Gfx.shared_sphere(0.05, 6, 3)
	p.material_override = Gfx.material(Color(0.75, 1.0, 0.95), true)
	p.position.y = 0.15
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_range_end = 40.0
	add_child(p)
