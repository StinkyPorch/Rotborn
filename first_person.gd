extends Node
## (Loaded by path: const EYES := preload("res://first_person.gd"))
## How near your camera is (2026-12-29): the mouse wheel brings it in and out, and all the way in you look through
## the hero's own eyes, with their arms and weapon in front of you (view_arms.gd). V or the left stick pressed in goes
## straight there and back. Remembered between games (settings "view_first", "view_dist").
## player.gd makes one for your own hero. Lying down, watching a teammate and boss entrances show the world from
## outside, and then it goes back to how you had it. Teammates see you as always.

const ARMS := preload("res://view_arms.gd")
const NEAREST := 3.6         # metres behind the hero; nearer than this is the hero's eyes
const FARTHEST := 10.5
const NOTCH := 0.9           # one click of the wheel
const WIDER := 8.0           # added to the field of view
const WIDEST := 104.0
const LEVEL := 0.24          # from behind you look down at the hero; from the eyes, more ahead (radians)
const LOOK_UP := 1.25
const SEEN := 0.95           # radians to either side: what counts as in view for the aim

var p: Player
var first := false           # what you chose
var inside := false          # what it is just now
var arms: Node3D
var _to := 8.0
var _level := 0.0            # still to tilt
var _yaw := 0.0
var _pitch := 0.0
var _attacks := 0
var _cd := 0.0
var _hp := 0.0
var _orb_t := 0.0
var _air := false
var _vy := 0.0
var _lamp: SpotLight3D
var _lamp_was: Transform3D
var _look_t := 0.0
var _no_arms := false

func _ready() -> void:
	p = get_parent() as Player
	process_mode = Node.PROCESS_MODE_ALWAYS   # (a boss's entrance stops the game and has a camera of its own)
	first = Settings.get_value("view_first")
	_to = clampf(float(Settings.get_value("view_dist")), NEAREST, FARTHEST)
	p.cam_want = _to
	if first:   # (no flight in at the start of a run)
		p._cam_d = 0.0
		p._cam_was = 0.0
		p.pitch += LEVEL
	if DisplayServer.get_name() != "headless":
		_make_arms.call_deferred()   # (now, while the map loads: it takes a twelfth of a second)

# ---------------- Choosing ----------------
func _unhandled_input(event: InputEvent) -> void:
	if not _playing():
		return
	if event is InputEventMouseButton and event.pressed and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			if not first:
				if _to <= NEAREST + 0.01:
					choose(true)
				else:
					_zoom(_to - NOTCH)
			return
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			if first:
				choose(false)
				_zoom(NEAREST)
			else:
				_zoom(_to + NOTCH)
			return
	if Settings.BINDS.hit(event, "view"):
		for a in ["jump", "slide", "move2", "ability", "interact"]:   # (somebody may have put one of those on V before there was this)
			if event.is_action(a):
				return
		choose(not first)

func _playing() -> bool:
	return p != null and not p.is_dead and not p.input_blocked and not p.board_pad and not get_tree().paused and p.cam.current

func _zoom(to: float) -> void:
	_to = clampf(to, NEAREST, FARTHEST)
	Settings.set_value("view_dist", _to)

func choose(on: bool) -> void:
	if on == first:
		return
	first = on
	Settings.set_value("view_first", on)
	_level += LEVEL if on else -LEVEL

# ---------------- Every frame ----------------
func _process(delta: float) -> void:
	if p == null or p.cam == null:
		return
	if get_tree().paused or not p.cam.current:
		if arms != null:
			arms.visible = inside and p.cam.current
		return
	var now := first and not p.is_dead and not p.pivot.top_level
	if now != inside:
		_change(now)
	p.cam_want = lerpf(p.cam_want, _to, 1.0 - exp(-11.0 * delta))
	if absf(_level) > 0.0005:
		var by := _level * (1.0 - exp(-9.0 * delta))
		_level -= by
		p.pitch = clampf(p.pitch + by, -1.3, maxf(p.look_up, p.pitch))
	if not inside and p.pitch > p.look_up:
		p.pitch = lerpf(p.pitch, p.look_up - 0.01, 1.0 - exp(-9.0 * delta))
	var turn := Vector2(wrapf(p.yaw - _yaw, -PI, PI), p.pitch - _pitch).limit_length(0.3)
	_yaw = p.yaw
	_pitch = p.pitch
	if inside:
		_through(delta)
	if arms != null:
		arms.visible = inside
		if inside:
			_feel(delta)
			arms.step(p, delta, turn, p._cam_d < 0.9)

func _change(now: bool) -> void:
	inside = now
	p.eyes_in = now
	p.look_up = LOOK_UP if now else 0.1
	p.cam.near = 0.02 if now else 0.05
	if now and arms == null and not _no_arms and p.model != null:
		_make_arms()
	if arms != null:
		arms._up = 0.0
		arms._since = 99.0
	_attacks = p.net_attacks
	_cd = p.ability_cd
	_hp = p.hp
	if not now:
		p._cam_wait = 0.0
	_light(now)

func _make_arms() -> void:
	if arms != null or p.model == null:
		return
	arms = ARMS.new()
	arms.visible = false
	arms.name = "ViewArms"
	p.cam.add_child(arms)
	if not arms.build(p.model.look_id, p.weapon):
		arms.queue_free()
		arms = null
		_no_arms = true
		return
	p.muzzle.light_cull_mask &= ~(ARMS.LAYER | CharLight.LAYER)   # (as near as this they would be white)

## Your headlamp shines the way you look, not the way the body behind the camera has turned
func _light(on: bool) -> void:
	if _lamp == null:
		for l in p.body.get_children():
			if l is SpotLight3D:
				_lamp = l
				_lamp_was = l.transform
				l.light_cull_mask &= ~(ARMS.LAYER | CharLight.LAYER)
				break
	if _lamp == null:
		return
	_lamp.top_level = on
	_lamp.light_energy = 3.0 if on else 6.0
	_lamp.spot_angle = 50.0 if on else 38.0
	_lamp.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF if on else Node.PHYSICS_INTERPOLATION_MODE_INHERIT
	if not on:
		_lamp.transform = _lamp_was
		_lamp.reset_physics_interpolation()

func _through(delta: float) -> void:
	var tall: float = p.model.GROWTH.height(p.hero_id) if p.model != null else 1.0
	var near := 1.0 - clampf(p._cam_d / 2.0, 0.0, 1.0)
	p.cam.global_position.y += clampf((tall - 1.0) * 1.7, -0.12, 0.05) * near
	if arms != null and Settings.shake > 0.0:   # a breath of the walk in the view itself
		p.cam.global_position.y -= absf(sin(arms._bob)) * 0.022 * arms._bob_w * Settings.shake * near
	if _lamp != null:
		_lamp.global_transform = p.cam.global_transform.translated_local(Vector3(0, 0.3, 2.2))   # (from behind you: right at your eyes it burned a white hole into whatever is close)
	_look_t -= delta
	if _look_t <= 0.0 and p._aside:   # what has been put on the hero since goes out of sight too
		_look_t = 0.5
		for v: VisualInstance3D in p.body.find_children("*", "GeometryInstance3D", true, false):
			if not v.has_meta("layers_was"):
				v.set_meta("layers_was", v.layers)
				v.layers = p.HIDDEN_LAYER

## What happens to the hero, for the arms
func _feel(delta: float) -> void:
	if p.net_attacks != _attacks:
		_attacks = p.net_attacks
		arms.hit(p._period())
	if p.hero_id == "sellsword" and p.ability_time > 0.0:   # Whirlwind: round and round
		_orb_t -= delta
		if _orb_t <= 0.0:
			_orb_t = 0.25
			arms.hit(0.25)
	elif p.weapon == "orbs":   # (hers circle by themselves: she leads them while there is somebody to hit)
		_orb_t -= delta
		if _orb_t <= 0.0:
			_orb_t = maxf(p._period(), 0.3)
			if not p.Crowd.near(get_tree(), p.global_position, p.attack_range + 1.5).is_empty():
				arms.hit(_orb_t)
	if p.ability_cd > _cd + 0.5:
		arms.flourish()
	_cd = p.ability_cd
	if p.hp < _hp - 0.5:
		arms.knock(Vector3(randf_range(-0.5, 0.5), -0.5, 0.7))
	_hp = p.hp
	var air: bool = not p.is_on_floor()
	if air and not _air and p.velocity.y > 3.0:
		arms.knock(Vector3(0, -0.55, 0))
	elif _air and not air:
		arms.knock(Vector3(0, -clampf(-_vy / 9.0, 0.0, 1.8), 0))
	elif air and p.velocity.y > _vy + 4.0:   # the second jump
		arms.knock(Vector3(0, -0.6, 0))
	_air = air
	_vy = p.velocity.y

func fov() -> float:
	return minf(Settings.fov + WIDER, WIDEST) if inside else Settings.fov

# ---------------- Aim ----------------
## The hero still picks the targets, but looking through their eyes you want to see it happen: among enemies it
## could just as well shoot at, those in front of you come first. A sword's sweep turns that way only if it reaches
## as many. (The host asks this for joined players too: Player.eyes_in travels with their position.)
static func in_view_first(who: Player, near: Array) -> Array:
	if not who.eyes_in or near.size() < 2 or not who.weapon in ["bow", "knives", "stars", "cleave"]:
		return near
	var ahead := Vector3(-sin(who.yaw), 0, -cos(who.yaw))
	var seen: Array = []
	var rest: Array = []
	for e in near:
		var to: Vector3 = e.global_position - who.global_position
		to.y = 0.0
		(seen if to.length() < 0.3 or ahead.angle_to(to) < SEEN else rest).append(e)
	if seen.is_empty() or rest.is_empty():
		return near
	if who.weapon == "cleave" and _swept(who, seen[0], near) < _swept(who, near[0], near):
		return near
	seen.append_array(rest)
	return seen

static func _swept(who: Player, at, near: Array) -> int:
	var way: Vector3 = (at.global_position - who.global_position) * Vector3(1, 0, 1)
	var n := 0
	for e in near:
		var to: Vector3 = (e.global_position - who.global_position) * Vector3(1, 0, 1)
		if to.length() < 0.8 or way.angle_to(to) < deg_to_rad(75.0):
			n += 1
	return n
