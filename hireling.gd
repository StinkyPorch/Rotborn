extends Node3D
## The merchant's nephew (wares.gd "w_hire"): a little mushroom man who follows the hero that
## hired him and hurls spores at the nearest enemy. Nothing can hurt him. Each screen moves its
## own copy; the host's does the damage (Fx and sounds reach joined screens by themselves).

const DMG := 0.6      # of his hero's damage per throw (crits and other on-hit upgrades count)...
const EVERY := 1.2    # ...one throw this often (s)
const RANGE := 14.0
const SIZE := 0.55

var boss_man: Player
var _cd := 1.0
var _hop := 0.0
var _body: Node3D

func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_body = TradeHead.keeper()
	if _body == null:
		_body = Node3D.new()
	var holder := Node3D.new()   # (the keeper's own bobbing sets his scale)
	holder.scale = Vector3.ONE * SIZE
	holder.add_child(_body)
	add_child(holder)
	CharLight.mark(holder)   # (lit from the front like the heroes: he was a black shape)
	global_position = _want()
	Fx.burst(get_parent(), global_position + Vector3(0, 0.5, 0), Color(0.6, 1.0, 0.5), 14, 3.0, 0.08)

func _want() -> Vector3:   # behind his hero's left shoulder
	return boss_man.global_position + Basis(Vector3.UP, boss_man.body.rotation.y) * Vector3(1.3, 0, -1.1)

func _process(delta: float) -> void:
	if boss_man == null or not is_instance_valid(boss_man) or boss_man.is_queued_for_deletion():
		queue_free()
		return
	var to := _want() - global_position
	if to.length() > 12.0:
		global_position = _want()
		to = Vector3.ZERO
	global_position += to * (1.0 - exp(-5.0 * delta))
	var flat := Vector2(to.x, to.z)
	if flat.length() > 0.4:
		rotation.y = lerp_angle(rotation.y, atan2(to.x, to.z), 8.0 * delta)
		_hop += delta * 11.0
	else:
		_hop = move_toward(_hop, roundf(_hop / PI) * PI, delta * 11.0)
	get_child(0).position.y = absf(sin(_hop)) * 0.22

func _physics_process(delta: float) -> void:
	if boss_man == null or not is_instance_valid(boss_man) or not boss_man.sim_combat or boss_man.is_dead:
		return
	_cd -= delta
	if _cd > 0.0:
		return
	_cd = 0.25   # (nobody about: look again soon)
	var list: Array = boss_man._visible_nearest(RANGE, 1)
	if list.is_empty():
		return
	_cd = EVERY
	var e = list[0]
	var at: Vector3 = e.global_position + Vector3(0, e.center_y, 0)
	var col := Color(0.6, 1.0, 0.45)
	Fx.beam(get_parent(), global_position + Vector3(0, 0.7, 0), at, col)
	boss_man._hit(e, boss_man.damage * DMG)
