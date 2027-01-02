extends Node3D
## Down, but not out (2027-01-01): while a friend is still fighting, a downed hero runs about as a small rotling until
## they are brought back. It sprouts from the body, hurts nobody and nothing hurts it. What it can do:
##   burst (Q or Shift)   knocks ordinary enemies near it off their feet and slows them for a moment
##   toys                 it sets off boom shrooms, catches shroomlings (the coins are for the others), bounces on caps
##   its own body         standing by it while a friend gets you up makes that a bit quicker
## It floats on the risen rot. Each player's own screen moves theirs (steer, from player.gd); the place goes to the host
## with the hero's state and on to the others with the snapshots (Player.ling_at), the burst is the host's (net_world.gd
## "ling"). Looks: models/caverns/rotling.glb, made by tools/blender/rotling.py. Loaded by path from main.gd (main.lings).

const Kit := preload("res://cavern_kit.gd")
const Crowd := preload("res://crowd.gd")
const SIGN := preload("res://world_sign.gd")
const SPROUT := 1.5            # seconds on the ground before it comes up
const RUN := 9.0
const JUMP := 9.0
const BURST_R := 4.0
const BURST_REST := 5.0
const SLOW := 2.0              # seconds the ordinary ones are slowed for...
const SLOW_MINI := 0.5         # ...and a mini boss (bosses don't notice)
const HELP := 1.2              # your own revive, with you beside the body
const HELP_R := 3.0
const EYE := 1.0               # the camera looks at it this high up

var main
var watching := false          # you look at a friend instead (E or a click)
var _down := 0.0               # seconds you have been on the ground
var _me: CharacterBody3D       # yours, while it is out
var _yaw := 0.0
var _cd := 0.0
var _jumps := 0
var _rest := 0.0
var _looks := {}               # hero -> Look, on every screen
var _bursts := {}              # host: hero -> when they last did it (ms)

func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   # (the looks are placed every frame)

# ---------------- Yours ----------------
## Is there a rotling to be: you are down and a friend isn't
func wanted() -> bool:
	return main.player.is_dead and not main.game_over and not Player.living(get_tree()).is_empty()

func out() -> bool:
	return _me != null

## The camera is yours (or still on your body, before it sprouts), not on a friend
func holds_view() -> bool:
	return wanted() and not watching

func piloting() -> bool:
	return out() and holds_view()

## Where your eyes are, for the minimap and the signs
func eye_at() -> Vector3:
	return _me.global_position if piloting() else main.hud_hero().global_position

## E or a click looks at a friend, E comes back
func takes(event: InputEvent) -> bool:
	var click: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	var key: bool = main.BINDS.hit(event, "interact")
	if not out() or not (key or (click and not watching)):
		return false
	watching = not watching
	return true

func hint() -> String:
	if not out():
		return ""
	var b = main.BINDS
	var p: Player = main.player
	if p.revive_progress > 0.01:
		return "Reviving you: %.1f / %d s" % [minf(p.revive_progress, p.revive_need()), roundi(p.revive_need())] + ("" if help(p) > 1.0 else "      Faster if you stand by your body")
	return "%s: %s      %s: watch a friend" % [b.label("ability"), "trip enemies" if _cd <= 0.0 else "ready in %d" % ceili(_cd), b.label("interact")]

## From player.gd, every tick you are down, with your keys still fresh
func steer(p: Player, delta: float) -> void:
	_cd -= delta
	_rest -= delta
	if not wanted():
		return
	_down += delta
	if _me == null:
		if _down >= SPROUT:
			_sprout(p)
		return
	var v := p.move_input.limit_length(1.0) if not watching else Vector2.ZERO
	var dir := Basis(Vector3.UP, p.yaw) * Vector3(v.x, 0.0, v.y)
	var b := _me
	var rot: float = main.round_ev.level
	var floats: bool = rot > b.global_position.y - 0.05 and b.global_position.y > -1.0
	var grounded := b.is_on_floor() or floats
	var accel := (70.0 if grounded else (28.0 if _rest <= 0.0 else 2.0)) * delta
	b.velocity.x = move_toward(b.velocity.x, dir.x * RUN, accel)
	b.velocity.z = move_toward(b.velocity.z, dir.z * RUN, accel)
	if grounded and b.velocity.y <= 0.0:
		_jumps = 2
	if floats:   # it bobs up through the rot and stays on top
		b.velocity.y = maxf(b.velocity.y, clampf((rot - b.global_position.y) * 8.0, 0.0, 6.0))
	else:
		b.velocity.y = maxf(b.velocity.y - p.gravity * delta, -32.0)
	if p.want_jump and _jumps > 0 and not watching:
		_jumps -= 1
		b.velocity.y = JUMP
		_quietly(func(): Sfx.play("jump", -11.0, 1.5))
	elif b.is_on_wall() and b.is_on_floor() and dir.dot(b.get_wall_normal()) < -0.4:   # a small step: it hops up
		b.velocity.y = 5.0
	if (p.want_ability or p.want_slide) and _cd <= 0.0 and not watching:
		_cd = BURST_REST
		p.ling_at = b.global_position
		if Net.is_client():
			pop(p)
			Net.request("ling")
		else:
			burst(p)
	_toys(b)
	b.move_and_slide()
	var lim := Scenery.ARENA - 0.8
	if b.global_position.y < -11.5:   # (fell through something)
		_put(p.global_position + Vector3(0, 0.6, 0))
	b.global_position.x = clampf(b.global_position.x, -lim, lim)
	b.global_position.z = clampf(b.global_position.z, -lim, lim)
	if dir.length() > 0.1:
		_yaw = lerp_angle(_yaw, atan2(dir.x, dir.z), minf(1.0, delta * 14.0))
	p.ling_at = b.global_position
	p.ling_yaw = _yaw
	if not watching:
		p.view_from(b.global_position + Vector3(0, EYE, 0))

func _sprout(p: Player) -> void:
	_me = CharacterBody3D.new()
	_me.collision_layer = 0
	_me.collision_mask = 1 | Ledge.RIM_LAYER
	_me.floor_max_angle = deg_to_rad(52.0)
	_me.floor_snap_length = 0.35
	_me.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	var cs := CollisionShape3D.new()
	var ball := SphereShape3D.new()
	ball.radius = 0.3
	cs.shape = ball
	cs.position.y = 0.3
	_me.add_child(cs)
	add_child(_me)
	_cd = 0.4
	_yaw = p.yaw + PI   # (away from you, as you look)
	_put(p.global_position + Vector3(0, 0.35, 0))
	_me.velocity = Vector3(sin(_yaw) * 5.0, 7.5, cos(_yaw) * 5.0)   # (out of the body and clear of it)
	_rest = 0.55
	p.ling_at = _me.global_position
	p.ling_yaw = _yaw

func _put(at: Vector3) -> void:
	_me.global_position = at
	_me.velocity = Vector3.ZERO
	_me.reset_physics_interpolation()

func _toys(b: CharacterBody3D) -> void:
	if _rest > 0.0 or main.round_ev.level > 0.0:
		return
	var toys = main.scenery.toys
	for s in toys.pads:
		var d: Vector3 = b.global_position - s["pos"]
		if b.velocity.y < 1.0 and d.y > -0.4 and d.y < 0.9 and Vector2(d.x, d.z).length() < toys.PAD_TOUCH:
			s["hit"] = 0.0
			_thrown(toys.PAD_UP[0], "boing")
			return
	for s in toys.booms:
		if s["rest"] > toys.BOOM_REST - 0.25 and b.global_position.distance_to(s["pos"]) < 3.0:
			_thrown(16.0, "")
			return

func _thrown(up: float, sound: String) -> void:
	_me.velocity.y = up
	_rest = 0.4
	_jumps = 1
	if sound != "":
		_quietly(func(): Sfx.play(sound, -6.0, 1.3))

func _quietly(what: Callable) -> void:   # on this screen only
	var q: bool = Net.quiet
	Net.quiet = true
	what.call()
	Net.quiet = q

# ---------------- Host ----------------
## The rotlings running about now
func spots() -> Array:
	return main.players.filter(func(p): return is_instance_valid(p) and p.is_dead and p.ling_at.is_finite()).map(func(p): return p.ling_at)

func near(at: Vector3, r: float) -> bool:
	return spots().any(func(s): return absf(s.y - at.y) < 1.6 and Vector2(s.x - at.x, s.z - at.z).length() < r)

func help(d: Player) -> float:
	return HELP if d.ling_at.is_finite() and d.ling_at.distance_to(d.global_position) < HELP_R else 1.0

func burst(p: Player) -> void:
	var now := Time.get_ticks_msec()
	if not p.is_dead or not p.ling_at.is_finite() or main.game_over or now - int(_bursts.get(p, -99999)) < (BURST_REST - 0.4) * 1000.0:
		return
	_bursts[p] = now
	var at := p.ling_at
	var col: Color = p.hero.get("color", Color(0.6, 0.9, 0.4))
	pop(p)
	Net.event_others(p.net_peer, "ling", [p.net_peer])
	Fx.shockwave(main, at + Vector3(0, 0.15, 0), BURST_R, col)
	Fx.burst(main, at + Vector3(0, 0.4, 0), col.lerp(Color(0.5, 0.4, 0.3), 0.5), 14, 6.0, 0.12)
	Sfx.play("land_slam", -9.0, 1.5, at)
	for e in Crowd.near(get_tree(), at, BURST_R):
		if absf(e.global_position.y - at.y) > 2.5 or e.is_boss():
			continue
		if e.rank == 2:
			e.chill(SLOW_MINI)
			continue
		e.chill(SLOW)
		e.trip(at)

# ---------------- Everyone's, on every screen ----------------
func pop(p: Player) -> void:
	if _looks.has(p):
		_looks[p].burst = 0.0

func _process(delta: float) -> void:
	if main == null or main.player == null:
		return
	if not wanted():
		_down = 0.0
		watching = false
		if _me != null:
			_me.queue_free()
			_me = null
			main.player.ling_at = Vector3.INF
			main.spectating = null
			main.player.spectate(null)   # (your own eyes again)
	for p in main.players:
		if not is_instance_valid(p):
			continue
		if not p.is_dead and not Net.is_client() or main.game_over:   # (joined: the snapshots say when a friend's is gone)
			p.ling_at = Vector3.INF
		if p.is_dead and p.ling_at.is_finite():
			if not _looks.has(p):
				var l := Look.new()
				l.setup(p)
				add_child(l)
				l.global_position = p.ling_at
				_looks[p] = l
				_dust(p.ling_at, p)
			var mine: bool = p == main.player and _me != null
			_looks[p].go(_me.get_global_transform_interpolated().origin if mine else p.ling_at, p.ling_yaw, mine, delta)
	for p in _looks.keys():
		if not is_instance_valid(p) or not p.is_dead or not p.ling_at.is_finite():
			var l = _looks[p]
			_looks.erase(p)
			if is_instance_valid(p):
				_dust(l.global_position, p)
			l.queue_free()
	for p in _bursts.keys():
		if not is_instance_valid(p):
			_bursts.erase(p)

func _dust(at: Vector3, p: Player) -> void:
	_quietly(func():
		Fx.burst(main, at + Vector3(0, 0.3, 0), Color(0.42, 0.32, 0.22), 14, 4.0, 0.12)
		Fx.burst(main, at + Vector3(0, 0.5, 0), p.hero.get("color", Color.WHITE), 8, 3.0, 0.08))

## One rotling to look at: waddles, hops, blinks
class Look extends Node3D:
	var burst := 9.0
	var _root := Node3D.new()
	var _cap: Node3D
	var _sprout: Node3D
	var _eyes: Array = []
	var _arms: Array = []
	var _feet: Array = []
	var _t := 0.0
	var _age := 0.0
	var _step := 0.0
	var _was := Vector3.INF
	var _v := Vector3.ZERO
	var _land := 9.0
	var _air := 0.0
	var _blink := 2.0

	func setup(p: Player) -> void:
		var col: Color = p.hero.get("color", Color(0.6, 0.9, 0.4))
		var mat: ShaderMaterial = Kit.fungus(col, true).duplicate()
		mat.set_shader_parameter("glow", 0.9)
		add_child(_root)
		_part(_root, "RotBody", mat, Vector3.ZERO)
		_cap = _part(_root, "RotCap", mat, Vector3(0, 0.50, 0))
		_sprout = _part(_cap, "RotSprout", mat, Vector3(0.02, 0.27, -0.03))
		for x in [-1.0, 1.0]:
			var e := _part(_root, "RotEye", mat, Vector3(x * 0.085, 0.325, 0.185))
			e.rotation.y = x * 0.28
			e.rotation.x = -0.2
			_eyes.append(e)
			var a := _part(_root, "RotArm", mat, Vector3(x * 0.20, 0.31, 0.02))
			a.scale.x = x
			_arms.append(a)
			_feet.append(_part(_root, "RotFoot", mat, Vector3(x * 0.11, 0, 0.01)))
		_root.scale = Vector3.ONE * 0.01
		if not p.is_local:
			var s = SIGN.put(self, 1.45, col)
			s.title = p.display_name()
			s.bare = true
			s.near = 16.0
			s.far = 16.0

	func _part(into: Node3D, what: String, mat: Material, at: Vector3) -> Node3D:
		var n := Node3D.new()
		n.position = at
		into.add_child(n)
		var m := Kit.node(what, mat, Vector3.ZERO)
		if m != null:
			n.add_child(m)
		return n

	func go(to: Vector3, yaw: float, mine: bool, delta: float) -> void:
		_t += delta
		_age += delta
		_land += delta
		burst += delta
		if mine or global_position.distance_to(to) > 6.0:
			global_position = to
		else:
			global_position = global_position.lerp(to, 1.0 - exp(-14.0 * delta))
		rotation.y = lerp_angle(rotation.y, yaw, 1.0 - exp(-16.0 * delta))
		if _was.is_finite() and delta > 0.0:
			_v = _v.lerp((global_position - _was) / delta, 1.0 - exp(-14.0 * delta))
		_was = global_position
		var pace := clampf(Vector2(_v.x, _v.z).length() / 9.0, 0.0, 1.2)
		var air := absf(_v.y) > 2.2
		if air:
			_air += delta
		elif _air > 0.12:
			_land = 0.0
			_air = 0.0
		else:
			_air = 0.0
		_step += delta * (4.0 + 15.0 * pace)
		var s := sin(_step)
		var flying := clampf(_air * 8.0, 0.0, 1.0)
		# grow in, breathe, squash on landing, puff up for the burst
		var grow := clampf(_age / 0.45, 0.01, 1.0)
		grow = grow * (1.0 + 0.3 * sin(grow * PI))
		var y := 1.0 + 0.025 * sin(_t * 3.0) - 0.28 * exp(-_land * 9.0) * cos(_land * 20.0) + flying * clampf(_v.y * 0.02, -0.12, 0.16)
		var puff := 0.45 * exp(-burst * 7.0) * cos(burst * 15.0)
		_root.scale = Vector3(grow * (1.0 + (1.0 - y) * 0.5 + puff), grow * (y + puff * 0.6), grow * (1.0 + (1.0 - y) * 0.5 + puff))
		_root.position.y = absf(s) * 0.07 * pace * (1.0 - flying)
		_root.rotation = Vector3(0.20 * pace, 0.0, 0.11 * s * pace)
		_cap.rotation = Vector3(-0.12 * pace + 0.10 * sin(_step * 2.0 - 0.9) * pace - 0.22 * flying * signf(_v.y), 0.0, 0.05 * sin(_t * 1.9) - 0.10 * sin(_step - 0.7) * pace)
		_cap.position.y = 0.50 + 0.05 * exp(-_land * 7.0) * sin(_land * 22.0) + 0.10 * exp(-burst * 5.0)
		_sprout.rotation = Vector3(-0.5 * pace + 0.15 * sin(_t * 2.6), 0.0, 0.25 * sin(_t * 1.7) + 0.35 * sin(_step - 1.4) * pace)
		for i in 2:
			var side := -1.0 if i == 0 else 1.0
			var f: Node3D = _feet[i]
			var k := s * side
			f.position = Vector3(side * 0.11, maxf(0.0, cos(_step) * side) * 0.10 * pace + 0.05 * flying, 0.01 + k * 0.13 * pace)
			f.rotation.x = -0.5 * k * pace + 0.5 * flying
			_arms[i].rotation = Vector3(-k * 0.8 * pace, 0.0, side * (0.15 + 0.06 * sin(_t * 2.4 + i) + 1.9 * flying + 1.6 * exp(-burst * 4.0) + 0.35 * pace))
		_blink -= delta
		if _blink < -0.13:
			_blink = randf_range(1.6, 4.5)
		for e in _eyes:
			e.scale = Vector3(1.0, 0.12 if _blink < 0.0 else 1.0, 1.0)
