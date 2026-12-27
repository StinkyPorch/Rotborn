extends Node3D
## The merchant's nephew (wares.gd "w_hire"): a little mushroom man who follows the hero that
## hired him and hurls spores at the nearest enemy. Nothing can hurt him. Each screen moves its
## own copy; the host's does the damage (Fx and sounds reach joined screens by themselves).

const DMG := 0.6      # of his hero's damage per throw (crits and other on-hit upgrades count)...
const EVERY := 1.2    # ...one throw this often (s)
const RANGE := 14.0
const SIZE := 0.55

var boss_man: Player
const THROW := 0.16   # the arm goes back this long, then he lets go
var _cd := 1.0
var _foe                       # what he's throwing at...
var _let_go := -1.0            # ...in this long
var _swing := 9.0              # seconds into a throw
var _face := 0.0               # which way he throws
var _arm: Node3D
var _hop := 0.0
var _body: Node3D

func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_body = TradeHead.keeper(false)
	if _body == null:
		_body = Node3D.new()
	var holder := Node3D.new()   # (the keeper's own bobbing sets his scale)
	holder.scale = Vector3.ONE * SIZE
	holder.add_child(_body)
	_arm = _body.find_child("arm_r*", true, false) as Node3D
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
	if _swing > 0.7:
		return
	_swing += delta   # a throw: turn, lean back with the arm up, hurl, settle
	rotation.y = lerp_angle(rotation.y, _face, 1.0 - exp(-22.0 * delta))
	var back := smoothstep(0.0, THROW, _swing) * (1.0 - smoothstep(THROW, THROW + 0.07, _swing))
	var fore := smoothstep(THROW, THROW + 0.07, _swing) * (1.0 - smoothstep(0.32, 0.7, _swing))
	get_child(0).rotation.x = -0.35 * back + 0.45 * fore
	get_child(0).position.y += 0.16 * back
	if _arm != null:
		_arm.rotation = Vector3(-1.5 * fore, 0.0, 0.35 + 2.3 * back + 1.1 * fore)

## The throw as you see it, towards `yaw` (joined screens: net_world.gd "hire")
func throw(yaw: float) -> void:
	_face = yaw
	_swing = 0.0

func _physics_process(delta: float) -> void:
	if boss_man == null or not is_instance_valid(boss_man) or not boss_man.sim_combat or boss_man.is_dead:
		return
	_cd -= delta
	if _let_go > 0.0:
		_let_go -= delta
		if _let_go <= 0.0 and _foe != null and is_instance_valid(_foe) and not _foe.dead:
			var at: Vector3 = _foe.global_position + Vector3(0, _foe.center_y, 0)
			Fx.beam(get_parent(), global_position + Vector3(0, 0.9, 0), at, Color(0.6, 1.0, 0.45))
			boss_man._hit(_foe, boss_man.damage * DMG)
		return
	if _cd > 0.0:
		return
	_cd = 0.25   # (nobody about: look again soon)
	var list: Array = boss_man._visible_nearest(RANGE, 1)
	if list.is_empty():
		return
	_cd = EVERY
	_foe = list[0]
	_let_go = THROW
	var way: Vector3 = _foe.global_position - global_position
	throw(atan2(way.x, way.z))
	if Net.is_host():
		Net.event_all("hire", [boss_man.net_peer, _face])
