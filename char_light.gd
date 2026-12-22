class_name CharLight
## A soft light that follows the camera and only touches heroes and enemies (2026-12-22). The
## cavern's own light mostly comes from behind them, so the side you see was nearly black.
## The world isn't lit by it, so the caves stay as dark and moody as they were.

const LAYER := 1 << 17      # render layer the characters are also on (nothing else uses it)
const ENERGY := 0.75        # raise for brighter characters, 0 turns it off

## Puts every mesh under `n` on the characters' layer
static func mark(n: Node) -> void:
	for g in n.find_children("*", "GeometryInstance3D", true, false):
		g.layers |= LAYER

## Adds the light to a camera
static func follow(cam: Camera3D) -> void:
	var l := DirectionalLight3D.new()
	l.name = "CharLight"
	l.light_color = Color(1.0, 0.95, 0.86)
	l.light_energy = ENERGY
	l.light_specular = 0.3
	l.light_cull_mask = LAYER
	l.shadow_enabled = false
	l.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	l.rotation_degrees = Vector3(-28, 24, 0)   # from above your left shoulder
	cam.add_child(l)
