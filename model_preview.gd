class_name ModelPreview
extends SubViewportContainer
## A small 3D stage for menus: shows a hero or enemy model turning slowly in its own
## little world (its own light, no fog), so you can pick models without leaving the game.
## Keeps running while the game is paused.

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

func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_PASS
	viewport = SubViewport.new()
	viewport.own_world_3d = true
	viewport.transparent_bg = true
	viewport.msaa_3d = Viewport.MSAA_2X
	add_child(viewport)
	visibility_changed.connect(func():   # (asleep while its screen is closed: the lobby's four heroes kept animating all run)
		process_mode = Node.PROCESS_MODE_ALWAYS if is_visible_in_tree() else Node.PROCESS_MODE_DISABLED)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.6, 0.7)
	env.ambient_light_energy = 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.glow_enabled = true
	var we := WorldEnvironment.new()
	we.environment = env
	viewport.add_child(we)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-35, 35, 0)
	key.light_energy = 1.3
	viewport.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-20, 200, 0)
	rim.light_color = DungeonTheme.c("light")
	rim.light_energy = 1.2
	viewport.add_child(rim)
	turntable = Node3D.new()
	viewport.add_child(turntable)
	stage = Node3D.new()
	turntable.add_child(stage)
	floor_disc = Gfx.part(Gfx.cyl(1.1, 0.06), Color(0.08, 0.1, 0.12), Vector3(0, -0.03, 0))
	turntable.add_child(floor_disc)
	var ring := TorusMesh.new()
	ring.inner_radius = 1.08
	ring.outer_radius = 1.14
	floor_ring = Gfx.part(ring, DungeonTheme.c("light"), Vector3(0, 0.0, 0), true)
	turntable.add_child(floor_ring)
	cam = Camera3D.new()
	cam.fov = 32.0
	viewport.add_child(cam)
	frame(1.85)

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
	clear()
	var m := HeroModel.new()
	m.hat_color = hat
	m.gear = gear
	stage.add_child(m)
	m.setup(look_id, weapon)
	_hero = m
	if reframe:
		frame(2.0)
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
	if spin:
		turntable.rotation.y += delta * 0.6
	if _hero != null and demo:
		_demo_t -= delta
		if _demo_t <= 0.0:
			_demo_t = 2.2
			_hero.attack(0.8)
