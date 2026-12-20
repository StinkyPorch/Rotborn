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
	viewport.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(viewport)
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
	var floor_disc := Gfx.part(Gfx.cyl(1.1, 0.06), Color(0.08, 0.1, 0.12), Vector3(0, -0.03, 0))
	turntable.add_child(floor_disc)
	var ring := TorusMesh.new()
	ring.inner_radius = 1.08
	ring.outer_radius = 1.14
	turntable.add_child(Gfx.part(ring, DungeonTheme.c("light"), Vector3(0, 0.0, 0), true))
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

func show_hero(look_id: String, weapon: String, hat := Color(0, 0, 0, 0), gear: Dictionary = {}) -> void:
	clear()
	var m := HeroModel.new()
	m.process_mode = Node.PROCESS_MODE_ALWAYS
	m.hat_color = hat
	m.gear = gear
	stage.add_child(m)
	m.setup(look_id, weapon)
	_hero = m
	frame(2.0)
	_demo_t = 0.8

## Any node (an enemy model); height used to frame it
func show_node(n: Node3D, height: float) -> void:
	clear()
	stage.add_child(n)
	frame(height)

func _process(delta: float) -> void:
	if spin:
		turntable.rotation.y += delta * 0.6
	if _hero != null:   # swing the weapon every couple of seconds
		_demo_t -= delta
		if _demo_t <= 0.0:
			_demo_t = 2.2
			_hero.attack(0.8)
