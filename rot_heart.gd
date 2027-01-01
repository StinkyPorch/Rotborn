extends Node3D
## The Rot Heart (prototypes.gd): an enemy that stands where it grew, kind "lantern", variant "heart", so every
## weapon can hit it. While one beats, all other enemies take less (threat.gd HEART_TAKES); red threads run from it
## to the ones near you, so you see what it feeds. On every screen by itself (enemy.gd _build_lantern).

const COL := Color(1.0, 0.18, 0.32)
const THREADS := 8
const REACH := 26.0
var foe                 # the enemy it is
var _t := 0.0
var _up := 0.0
var _pick := 0.0
var _core := Node3D.new()
var _light := OmniLight3D.new()
var _tag: Node3D
var _threads: Array = []     # [mesh, the enemy it goes to]
static var _mat: StandardMaterial3D

func _ready() -> void:
	add_child(_core)
	_core.position.y = 1.5
	ItemKit.rot_heart(self, _core)
	_light.light_color = COL
	_light.light_specular = 0.15
	_light.omni_range = 11.0
	_light.shadow_enabled = false
	_light.position.y = 2.2
	add_child(_light)
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_mat.albedo_color = Color(COL, 0.5)
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.025
	cyl.bottom_radius = 0.045
	cyl.height = 1.0
	cyl.radial_segments = 5
	cyl.rings = 1
	for i in THREADS:
		var m := MeshInstance3D.new()
		m.mesh = cyl
		m.material_override = _mat
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.top_level = true
		m.visible = false
		foe.add_child.call_deferred(m)   # (beside the body, or it gets the enemies' outline)
		_threads.append([m, null])
	_sign.call_deferred()
	_process(0.0)

func _sign() -> void:
	if is_instance_valid(foe) and not foe.dead:
		_tag = preload("res://world_sign.gd").put(foe, 4.2, Color(1.0, 0.34, 0.42), "heart")
		_tag.text = "Rot Heart\nKill it: it protects the others"

func _process(delta: float) -> void:
	if not is_instance_valid(foe) or foe.dead:   # its light goes out as it falls
		_light.light_energy = maxf(0.0, _light.light_energy - delta * 6.0)
		return
	_t += delta
	_up = minf(1.0, _up + delta * 1.6)
	var left := clampf(foe.hp / maxf(foe.max_hp, 0.01), 0.0, 1.0)
	var beat := pow(maxf(0.0, sin(_t * lerpf(8.0, 5.0, left))), 6.0)   # (it races when it is nearly done)
	_core.scale = Vector3.ONE * maxf(0.01, _up * (1.0 + 0.16 * beat) * lerpf(0.6, 1.0, left))
	_light.light_energy = (1.4 + 1.6 * beat) * _up
	var main = foe.get_parent()
	if _tag != null and main != null:
		_tag.k = 1.0 - left if left < 0.995 else -1.0
		_tag.visible = not main._banner_on
	_pick -= delta
	if _pick <= 0.0 and main != null and main.get("player") != null:
		_pick = 0.4
		_choose(main.player.global_position)
	var a := global_position + Vector3(0, 1.5, 0)
	for th in _threads:
		var e = th[1]
		var m: MeshInstance3D = th[0]
		m.visible = m.is_inside_tree() and is_instance_valid(e) and not e.dead and not e.burrowed
		if not m.visible:
			continue
		var b: Vector3 = e.global_position + Vector3(0, e.center_y, 0)
		var y := b - a
		if y.length_squared() < 0.04:
			m.visible = false
			continue
		var x := y.cross(Vector3.UP).normalized() if absf(y.normalized().y) < 0.99 else Vector3.RIGHT
		var w := 0.8 + 1.4 * beat
		m.global_transform = Transform3D(Basis(x * w, y, x.cross(y.normalized()) * w), (a + b) * 0.5)

## The ones closest to you
func _choose(you: Vector3) -> void:
	var near := get_tree().get_nodes_in_group("enemies").filter(
		func(e): return e != foe and not e.dead and e.kind != "lantern" and e.global_position.distance_to(global_position) < REACH)
	near.sort_custom(func(p, q): return p.global_position.distance_squared_to(you) < q.global_position.distance_squared_to(you))
	for i in THREADS:
		_threads[i][1] = near[i] if i < near.size() else null
