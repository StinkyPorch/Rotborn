extends Node3D
## A soul lantern (boss_tricks.gd): what the Lantern Keeper and the Rot King hide in. Grows out of the
## ground, sways, and a thread of light runs from it to the boss, so you see what it feeds. On every
## screen by itself (Enemy kind "lantern" builds it).

const COL := Color(0.45, 1.0, 0.72)
static var _thread_mat: StandardMaterial3D
var foe                 # the enemy it is
var _t := randf() * 9.0
var _up := 0.0
var _model: MeshInstance3D
var _thread: MeshInstance3D
var _light: OmniLight3D

func _ready() -> void:
	_model = BossLook.part("lantern")
	add_child(_model)
	rotation.y = randf() * TAU
	_light = OmniLight3D.new()
	_light.light_color = COL
	_light.omni_range = 8.0
	_light.shadow_enabled = false
	_light.position = Vector3(0.28, 1.4, 0.4)
	add_child(_light)
	if _thread_mat == null:
		_thread_mat = StandardMaterial3D.new()
		_thread_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_thread_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_thread_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_thread_mat.albedo_color = Color(COL, 0.4)
	_thread = MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.03
	cyl.bottom_radius = 0.03
	cyl.height = 1.0
	cyl.radial_segments = 6
	cyl.rings = 1
	_thread.mesh = cyl
	_thread.material_override = _thread_mat
	_thread.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_thread.top_level = true
	foe.add_child.call_deferred(_thread)   # (beside the body, or it gets the enemies' outline)
	_process(0.0)

func _process(delta: float) -> void:
	if not is_instance_valid(foe) or foe.dead:   # broken: its light goes out as it falls (the thread went with the enemy)
		_light.light_energy = maxf(0.0, _light.light_energy - delta * 6.0)
		return
	_t += delta
	_up = minf(1.0, _up + delta * 2.2)
	var k := 1.0 - pow(1.0 - _up, 3.0)
	_model.scale = Vector3(k, k * (1.0 + 0.25 * sin(_up * PI)), k).max(Vector3.ONE * 0.01)
	_model.rotation.z = sin(_t * 1.7) * 0.035
	_light.light_energy = (1.7 + 0.35 * sin(_t * 9.0) * sin(_t * 5.3)) * k
	var main = foe.get_parent()
	var boss = main.get("boss") if main != null else null
	_thread.visible = boss != null and is_instance_valid(boss) and boss.veiled
	if _thread.visible and _thread.is_inside_tree():
		var a := to_global(Vector3(0.28, 1.35, 0))
		var b: Vector3 = boss.global_position + Vector3(0, boss.center_y, 0)
		var y := b - a
		var x := y.cross(Vector3.UP).normalized() if absf(y.normalized().y) < 0.99 else Vector3.RIGHT
		var w := 1.0 + 0.6 * sin(_t * 11.0)
		_thread.global_transform = Transform3D(Basis(x * w, y, x.cross(y.normalized()) * w), (a + b) * 0.5)
