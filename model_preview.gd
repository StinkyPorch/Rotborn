class_name ModelPreview
extends Control
## A small 3D stage for menus: shows a hero or enemy model turning slowly in its own
## little world (its own light, no fog), so you can pick models without leaving the game.
## Keeps running while the game is paused.
## Drawn at the real pixels it covers (2026-12-29): a SubViewportContainer renders at the menu's 1280x720 units,
## which was stretched 1.5x at 1080p and 3x at 4K. Heroes also get the good light, soft shadows and a clean edge;
## the round's enemy card (round_intro.gd, in the middle of play) keeps the plain, cheap one.

var viewport: SubViewport
var stage: Node3D       # the model goes here
var turntable: Node3D
var cam: Camera3D
var spin := true
var demo := true        # swing the weapon every couple of seconds
var floor_disc: MeshInstance3D
var floor_ring: MeshInstance3D
var _demo_t := 0.0
var _hero: HeroModel
var _fine := false      # heroes: studio light, shadows, smoothing on top of MSAA
var _shape := Transform2D()   # where it is on the screen, in real pixels
var _want := Vector2i.ZERO
var _table: Node3D      # sways a little under a hero that stands still
var _sway := 0.0
var _we: WorldEnvironment
var _plain_lights: Array = []
static var _studio: Environment

const LONG := {"spin": 1.3, "slam": 1.2, "cleave": 1.15}
const EDGE := 1.1            # the dark edge, in menu units
const MOST_PIXELS := 1.6e6   # up to 2x2 samples a pixel (on top of MSAA), less on big screens

func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_PASS
	viewport = SubViewport.new()
	viewport.own_world_3d = true
	viewport.transparent_bg = true
	viewport.msaa_3d = Viewport.MSAA_2X
	viewport.size = Vector2i(2, 2)
	add_child(viewport)
	visibility_changed.connect(func():   # (asleep while its screen is closed: the lobby's four heroes kept animating all run)
		process_mode = Node.PROCESS_MODE_ALWAYS if is_visible_in_tree() else Node.PROCESS_MODE_DISABLED
		if is_visible_in_tree():
			_fit())
	resized.connect(_fit)
	draw.connect(_draw_view)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.6, 0.7)
	env.ambient_light_energy = 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.glow_enabled = true
	_we = WorldEnvironment.new()
	_we.environment = env
	viewport.add_child(_we)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-35, 35, 0)
	key.light_energy = 1.3
	viewport.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-20, 200, 0)
	rim.light_color = DungeonTheme.c("light")
	rim.light_energy = 1.2
	viewport.add_child(rim)
	_plain_lights = [key, rim]
	_table = Node3D.new()
	viewport.add_child(_table)
	turntable = Node3D.new()
	_table.add_child(turntable)
	stage = Node3D.new()
	turntable.add_child(stage)
	floor_disc = Gfx.part(Gfx.cyl(1.1, 0.06), Color(0.08, 0.1, 0.12), Vector3(0, -0.03, 0))
	turntable.add_child(floor_disc)
	var ring := TorusMesh.new()
	ring.inner_radius = 1.08
	ring.outer_radius = 1.14
	ring.rings = 128
	floor_ring = Gfx.part(ring, DungeonTheme.c("light"), Vector3(0, 0.0, 0), true)
	turntable.add_child(floor_ring)
	cam = Camera3D.new()
	cam.fov = 32.0
	viewport.add_child(cam)
	frame(1.85)

## The real pixels it covers now (window size, UI scale, a menu growing in)
func _fit() -> void:
	if not is_inside_tree() or size.x < 1.0 or size.y < 1.0:
		return
	var shape := get_viewport().get_final_transform() * get_global_transform_with_canvas()
	var px := Vector2i((size * shape.get_scale()).round()).clamp(Vector2i(2, 2), Vector2i(4096, 4096))
	if px != viewport.size and (px == _want or viewport.size.x <= 2):   # (once it holds still: new buffers every frame of a menu growing in would stutter)
		viewport.size = px
		viewport.scaling_3d_scale = clampf(sqrt(MOST_PIXELS / (px.x * px.y)), 1.0, 2.0) if _fine and Settings.quality_now() != 0 else 1.0
		queue_redraw()
	_want = px
	if shape != _shape:
		_shape = shape
		queue_redraw()

func _draw_view() -> void:
	var k := _shape.get_scale()
	if k.x <= 0.0 or k.y <= 0.0:
		return
	if material != null:
		material.set_shader_parameter("width", EDGE * k.x)
	# on whole pixels, or every pixel is a mix of two
	draw_texture_rect(viewport.get_texture(), Rect2((_shape.origin.round() - _shape.origin) / k, Vector2(viewport.size) / k if viewport.size == _want else size), false)

## Heroes: a warm key light with a soft shadow, a cool fill, a rim from behind on both sides, something for metal
## to reflect, and a dark edge (shaders/preview.gdshader)
func _studio_light() -> void:
	if _fine:
		return
	_fine = true
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.mesh_lod_threshold = 0.0   # (always the full model)
	viewport.size = Vector2i(2, 2)      # (_fit picks the smoothing)
	for l in _plain_lights:
		l.queue_free()
	_plain_lights.clear()
	if _studio == null:
		var sky := ProceduralSkyMaterial.new()
		sky.sky_top_color = Color(0.62, 0.68, 0.82)
		sky.sky_horizon_color = Color(0.36, 0.38, 0.48)
		sky.ground_horizon_color = Color(0.30, 0.27, 0.34)
		sky.ground_bottom_color = Color(0.10, 0.08, 0.13)
		sky.sun_angle_max = 0.0
		var e := Environment.new()
		e.background_mode = Environment.BG_CLEAR_COLOR
		e.sky = Sky.new()
		e.sky.sky_material = sky
		e.sky.radiance_size = Sky.RADIANCE_SIZE_128
		e.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
		e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		e.ambient_light_color = Color(0.60, 0.62, 0.74)
		e.ambient_light_energy = 0.55
		e.tonemap_mode = Environment.TONE_MAPPER_ACES
		_studio = e
	_we.environment = _studio
	for a: Array in [[Vector3(-27, 30, 0), Color(1.0, 0.94, 0.84), 1.5, 0.6], [Vector3(0, -22, 0), Color(0.80, 0.84, 1.0), 0.75, 0.0],
			[Vector3(-24, 152, 0), Color(0.72, 1.0, 0.90), 1.1, 0.5], [Vector3(-24, -148, 0), Color(1.0, 0.80, 0.92), 0.8, 0.5]]:
		var l := DirectionalLight3D.new()
		l.rotation_degrees = a[0]
		l.light_color = a[1]
		l.light_energy = a[2]
		l.light_specular = a[3]
		viewport.add_child(l)
		if a[2] == 1.5:
			l.shadow_enabled = true
			l.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
			l.directional_shadow_max_distance = 9.0
			l.shadow_bias = 0.03
			l.shadow_normal_bias = 1.0
			l.shadow_blur = 1.6
	var under := GradientTexture2D.new()   # where the feet meet the ground
	under.fill = GradientTexture2D.FILL_RADIAL
	under.fill_from = Vector2(0.5, 0.5)
	under.fill_to = Vector2(0.5, 0.0)
	under.gradient = Gradient.new()
	under.gradient.set_color(0, Color(0, 0, 0, 0.6))
	under.gradient.set_color(1, Color(0, 0, 0, 0))
	var dark := StandardMaterial3D.new()
	dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dark.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dark.albedo_texture = under
	var patch := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(1.1, 1.1)
	patch.mesh = plane
	patch.material_override = dark
	patch.position.y = 0.012
	patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	turntable.add_child(patch)
	var ring := StandardMaterial3D.new()   # (the ring burned out to plain white)
	ring.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring.albedo_color = DungeonTheme.c("light").darkened(0.15)
	var disc := StandardMaterial3D.new()
	disc.albedo_color = DungeonTheme.c("light").darkened(0.8)
	disc.metallic_specular = 0.15
	floor_disc.material_override = disc
	floor_ring.material_override = ring
	var edge := ShaderMaterial.new()
	edge.shader = preload("res://shaders/preview.gdshader")
	material = edge
	_fit()

## Points the camera at a model about `height` meters tall
func frame(height: float) -> void:
	var d := height * 2.2 + 1.2
	var eye := Vector3(0, height * 0.55, d)
	cam.transform = Transform3D(Basis.looking_at(Vector3(0, height * 0.5, 0) - eye, Vector3.UP), eye)

func clear() -> void:
	for c in stage.get_children():
		stage.remove_child(c)
		c.queue_free()
	_hero = null

func show_hero(look_id: String, weapon: String, hat := Color(0, 0, 0, 0), gear: Dictionary = {}, reframe := true) -> void:
	_studio_light()
	clear()
	var m := HeroModel.new()
	m.hat_color = hat
	m.gear = gear
	stage.add_child(m)
	m.setup(look_id, weapon)
	_hero = m
	if reframe:
		frame(2.0)
		if weapon in LONG:   # (it turns and swings: a step back, or the blade is cut off at the edge)
			cam.position = Vector3(0, 1.0, 0) + (cam.position - Vector3(0, 1.0, 0)) * float(LONG[weapon])
	_demo_t = 0.8

## Any node (an enemy model); height used to frame it
func show_node(n: Node3D, height: float) -> void:
	clear()
	stage.add_child(n)
	frame(height)

## The co-op lobby: the hero stands still on a spotted toadstool cap
func on_toadstool(cap: Color) -> void:
	spin = false
	demo = false
	floor_disc.visible = false
	floor_ring.visible = false
	var dome := SphereMesh.new()
	dome.radius = 1.0
	dome.height = 1.0
	dome.is_hemisphere = true
	var top := Gfx.part(dome, cap, Vector3(0, -0.5, 0))
	top.scale = Vector3(1.15, 0.5, 1.15)
	turntable.add_child(top)
	for i in 11:   # cream spots round the sloping part
		var a := i * TAU / 11.0 + 0.2
		var r := 0.8 + 0.18 * float(i % 2)
		var spot := SphereMesh.new()
		spot.radius = 0.09 + 0.03 * float(i % 3)
		spot.height = spot.radius * 0.8
		turntable.add_child(Gfx.part(spot, Color(0.97, 0.91, 0.78), Vector3(cos(a) * r, -0.5 + 0.5 * sqrt(1.0 - pow(r / 1.15, 2.0)), sin(a) * r)))
	turntable.add_child(Gfx.part(Gfx.cyl(0.42, 0.9), Color(0.93, 0.88, 0.76), Vector3(0, -0.95, 0)))
	var eye := Vector3(0, 1.15, 5.6)
	cam.transform = Transform3D(Basis.looking_at(Vector3(0, 0.78, 0) - eye, Vector3.UP), eye)

func cheer() -> void:
	if _hero != null:
		_hero.attack(0.8)

func _process(delta: float) -> void:
	_fit()
	if spin:
		turntable.rotation.y += delta * 0.6
	elif _fine:
		_sway += delta
		_table.rotation.y = 0.09 * sin(_sway * 0.7)
	if _hero != null and demo:
		_demo_t -= delta
		if _demo_t <= 0.0:
			_demo_t = 2.2
			_hero.attack(0.8)
