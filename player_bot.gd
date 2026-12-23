class_name PlayerBot
extends Node
## A stand-in teammate for testing co-op on one computer (COOP_PLAN.md, step 1). It drives its
## hero through the same input fields a real player fills (Player.move_input, want_jump...):
## stays near your hero, backs off from enemies that get close (the hero shoots on its own),
## jumps when stuck, dodges with its moves and uses its ability when a crowd is near.
##
## Turned on from the command line: Godot ... -- --bots=1  (1 to 3; see main.gd _bot_count)

const FOLLOW_DIST := 7.0     # walks back to you when farther than this
const KITE_DIST := 6.0       # backs away from enemies closer than this
const WARP_DIST := 45.0      # lost (fell off, wedged): pops back next to you

const Crowd := preload("res://crowd.gd")   # this tick's enemies
var hero: Player
var leader: Player           # the hero to stay with (yours)
var plain := false           # only walks and jumps (tests)
var _aim := Vector3.INF     # the cap it's jumping to, until it lands
var _jumping := false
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
	Crowd.refresh(get_tree())
	var at := Crowd.at
	for i in Crowd.n:
		var d := at[i].distance_squared_to(me)
		if d < 64.0 or d < close_d:
			var e = Crowd.list[i]
			if not is_instance_valid(e) or e.dead:
				continue
			if d < 64.0:
				crowd += 1
			if d < close_d:
				close_d = d
				close = e
	close_d = sqrt(close_d)
	var ev = hero.get_parent().get("round_ev")   # rot or rocks send it somewhere (round_events.gd)
	var safe: Vector3 = ev.bot_goal(hero) if ev != null else Vector3.INF
	var down := _downed_mate(me)   # a teammate is down: go and stand on them (main.gd revives them)
	var on_body := false
	if safe.is_finite() and me.distance_to(safe) > 3.0:
		if hero.is_on_floor() or not _jumping or me.y < _aim.y - 3.5:
			_aim = ev.steer(me, safe)
			_jumping = hero.is_on_floor() and _aim.y > 0.9   # (thrown by a spring: it steers in the air)
		var to: Vector3 = _aim - me
		var flat := Vector2(to.x, to.z).length()
		if to.y > 0.7 and to.y < 2.2 and flat < 8.6 and hero.is_on_floor():   # the next cap up
			hero.want_jump = true
		elif to.y > -0.4 and to.y < 2.2 and flat < 8.6 and flat > 1.0 and not hero.is_on_floor() and hero.velocity.y < -1.0 and hero.jumps_left > 0 and me.y > 0.5:
			hero.want_jump = true
		to.y = 0.0
		want = to.normalized()
	elif down != null and (close == null or close_d > REVIVE_KITE_DIST):
		var goal := down.global_position
		if Ledge.current != null:
			goal = Ledge.current.waypoint(me, goal)
		var to := goal - me
		to.y = 0.0
		on_body = goal == down.global_position and to.length() < Player.REVIVE_RANGE * 0.4
		if not on_body:
			want = to.normalized()
	elif close != null and close_d < KITE_DIST:
		var away := me - close.global_position
		away.y = 0.0
		want = away.normalized()
	elif leader != null and is_instance_valid(leader) and not leader.is_dead:
		var goal := leader.global_position
		if Ledge.current != null:   # up on the caps or a ledge
			goal = Ledge.current.waypoint(me, goal)
		var to := goal - me
		to.y = 0.0
		if me.distance_to(leader.global_position) > WARP_DIST:
			hero.global_position = leader.global_position + Vector3(2.0, 0.5, 2.0)
			hero.velocity = Vector3.ZERO
		elif to.length() > FOLLOW_DIST or goal != leader.global_position:
			want = to.normalized()
	if want == Vector3.ZERO and not on_body:   # nothing to do: drift about a little so it doesn't look frozen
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
	if crowd >= 3 and hero.ability_cd <= 0.0 and not plain:
		hero.want_ability = true
	if not plain:
		_use_moves(delta, want, close, close_d, crowd)

## The two movement moves (hero_moves.gd): Shift to get away, or into the fight for the heroes
## who hit up close; Ctrl to hop out of a crowd, land on one, or catch up.
var _move_t := 1.0
func _use_moves(delta: float, want: Vector3, close: Node3D, close_d: float, crowd: int) -> void:
	_move_t -= delta
	if _move_t > 0.0 or want.length() < 0.5:
		return
	var healthy := hero.hp > hero.max_hp * 0.5
	var far: bool = leader != null and is_instance_valid(leader) and leader.global_position.distance_to(hero.global_position) > 16.0
	var fighter: bool = hero.hero_id in ["sellsword", "bulwark", "reaper"]
	if hero.hero_id == "reaper" and not healthy and close_d < 12.0:   # (Shadow step goes to them)
		hero.want_move2 = crowd >= 1
	elif fighter and healthy and close != null and close_d < 9.0 and close_d > 3.0 and randf() < 0.5:
		var to := (close.global_position - hero.global_position) * Vector3(1, 0, 1)
		hero.move_input = Vector2(to.x, to.z).normalized()
		if randf() < 0.5:
			hero.want_slide = true
		else:
			hero.want_move2 = true
	elif crowd >= 4 and close_d < 4.0:
		hero.want_move2 = true
	elif close_d < 3.0 or far:
		hero.want_slide = true
	else:
		return
	_move_t = randf_range(0.4, 1.2)   # (the cooldowns do the rest)

const REVIVE_KITE_DIST := 2.5   # reviving, it only backs off from enemies this close

## The nearest downed hero (yours or another bot's), null if nobody is down
func _downed_mate(me: Vector3) -> Player:
	var best: Player = null
	var best_d := INF
	for p in Player.all_heroes(get_tree()):
		if p != hero and p.is_dead:
			var d: float = p.global_position.distance_to(me)
			if d < best_d:
				best_d = d
				best = p
	return best
