class_name PlayerBot
extends Node
## A stand-in teammate for testing co-op on one computer (COOP_PLAN.md, step 1). It drives its
## hero through the same input fields a real player fills (Player.move_input, want_jump...):
## stays near your hero, backs off from enemies that get close (the hero shoots on its own),
## jumps when stuck and uses its ability when a crowd is near.
##
## Turned on from the command line: Godot ... -- --bots=1  (1 to 3; see main.gd _bot_count)

const FOLLOW_DIST := 7.0     # walks back to you when farther than this
const KITE_DIST := 6.0       # backs away from enemies closer than this
const WARP_DIST := 45.0      # lost (fell off, wedged): pops back next to you

var hero: Player
var leader: Player           # the hero to stay with (yours)
var _stuck_t := 0.0
var _wander := Vector3.ZERO
var _wander_t := 0.0

func _physics_process(delta: float) -> void:
	if hero == null or hero.is_dead:
		return
	hero.yaw = 0.0   # so move_input is in world space (x = east, y = south)
	var me := hero.global_position
	var want := Vector3.ZERO
	# back away from the nearest enemy if it's close
	var close: Node3D = null
	var close_d := INF
	var crowd := 0
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.dead:
			continue
		var d: float = e.global_position.distance_to(me)
		if d < 8.0:
			crowd += 1
		if d < close_d:
			close_d = d
			close = e
	if close != null and close_d < KITE_DIST:
		var away := me - close.global_position
		away.y = 0.0
		want = away.normalized()
	elif leader != null and is_instance_valid(leader) and not leader.is_dead:
		var goal := leader.global_position
		if Sanctum.current != null:
			goal = Sanctum.current.waypoint(me, goal)
		if Ledge.current != null:   # you're up on the ring (or it is): go round by a ramp
			goal = Ledge.current.waypoint(me, goal)
		var to := goal - me
		to.y = 0.0
		if me.distance_to(leader.global_position) > WARP_DIST:
			hero.global_position = leader.global_position + Vector3(2.0, 0.5, 2.0)
			hero.velocity = Vector3.ZERO
		elif to.length() > FOLLOW_DIST or goal != leader.global_position:
			want = to.normalized()
	if want == Vector3.ZERO:   # nothing to do: drift about a little so it doesn't look frozen
		_wander_t -= delta
		if _wander_t <= 0.0:
			_wander_t = randf_range(1.0, 2.5)
			_wander = Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized() * 0.4 if randf() < 0.6 else Vector3.ZERO
		want = _wander
	hero.move_input = Vector2(want.x, want.z)
	# wanted to move but barely did: jump (it double-jumps if the first one isn't enough)
	var flat_v := Vector2(hero.velocity.x, hero.velocity.z).length()
	if want.length() > 0.5 and flat_v < 1.0:
		_stuck_t += delta
		if _stuck_t > 0.35 and hero.stamina >= Player.AIR_JUMP_COST:   # out of stamina: wait for it
			_stuck_t = 0.0
			hero.want_jump = true
	else:
		_stuck_t = 0.0
	if crowd >= 3 and hero.ability_cd <= 0.0:
		hero.want_ability = true
