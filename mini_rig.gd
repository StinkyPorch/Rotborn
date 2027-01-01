extends MeshyRig
## Moves the bones of five mini bosses (2026-12-30; models/enemies/mini_<id>.glb, tools/blender/mini_bosses.py):
## the Rot Brute, the Spore Matron, the Bilemother, the Deep Maw and the Pale Prophet. Every one has its own way
## of walking, drawing back, letting go and falling. The same calls as MeshyRig, so enemy.gd treats them alike.

const TALL := {"brute": 2.77, "matron": 3.98, "bile": 2.21, "maw": 3.06, "prophet": 4.18}
const AFTER := 0.45          # a blow swings on this long after it lands
const DIVE := 0.42

static var _scenes := {}
static var _mat_: ShaderMaterial
var _id := ""
var _k := 1.0
var _bone := {}              # name -> bone
var _rest := PackedVector3Array()
var _want := {}              # name -> turn
var _have := {}
var _move := {}              # name -> moved from where it sits
var _moved := {}
var _size := {}              # name -> size
var _step := randf()
var _age := randf() * 9.0
var _what := ""              # which cast
var _swing := 0              # 0: the pose is a cast, 1 and -1: a blow with that hand
var _come := 9.0             # seconds since it came up out of the ground
var _go := -1.0              # ...since it began to go down

func setup(id: String, height: float) -> bool:
	var file := "res://models/enemies/mini_%s.glb" % id
	if not _scenes.has(id):
		if not ResourceLoader.exists(file):
			return false
		_scenes[id] = load(file)
	_id = id
	_k = height / float(TALL[id])
	_root = _scenes[id].instantiate()
	_root.scale = Vector3.ONE * _k
	add_child(_root)
	skeleton = _root.find_children("*", "Skeleton3D", true, false)[0]
	if _mat_ == null:
		_mat_ = ShaderMaterial.new()
		_mat_.shader = load("res://shaders/mini_boss.gdshader")
		_mat_.set_shader_parameter("detail", load("res://textures/boss_detail.png"))
	for mi: MeshInstance3D in _root.find_children("*", "MeshInstance3D", true, false):
		mi.material_override = _mat_
		mi.extra_cull_margin = 2.0
	for i in skeleton.get_bone_count():
		var n := skeleton.get_bone_name(i)
		_bone[n] = i
		_rest.append(skeleton.get_bone_rest(i).origin)
		_want[n] = Vector3.ZERO
		_have[n] = Vector3.ZERO
		_move[n] = Vector3.ZERO
		_moved[n] = Vector3.ZERO
		_size[n] = 1.0
	return true

func reuse() -> void:
	_state = "idle"
	_dead_t = -1.0
	_pose = ""

func attack(period: float = 0.6, hit_at: float = 0.22) -> void:
	_swing = 1 if randf() < 0.5 else -1
	_what = ""
	_pose = "blow"
	_pose_t = 0.0
	_pose_len = hit_at if hit_at > 0.0 else period * 0.5

func pose(what: String, secs: float) -> void:
	_what = what
	_swing = 0
	_pose = "cast"
	_pose_t = 0.0
	_pose_len = maxf(secs, 0.1)

func rock(k: Vector2) -> void:
	_kick_v += k * 8.0

func set_state(st: String) -> void:
	if st == "dead" and _state != "dead":
		_dead_t = 0.0
		_pose = ""
	_state = st

## The Deep Maw goes under (enemy.gd set_burrowed), and comes up when it's shown again
func dive() -> void:
	_go = 0.0

func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and _id == "maw" and is_inside_tree() and is_visible_in_tree():
		_come = 0.0
		_go = -1.0

func _process(delta: float) -> void:
	if skeleton == null or not is_inside_tree():
		return
	_acc += delta
	if _acc < _gap:
		return
	var cam := get_viewport().get_camera_3d()
	_gap = Crowd.gap(cam, cam.global_position, global_position) * 0.5 if cam != null and _dead_t < 0.0 and _pose == "" else 0.0
	delta = minf(_acc, 0.1)
	_acc = 0.0
	var gp := global_position
	var v := Vector2(gp.x - _last_pos.x, gp.z - _last_pos.z).length() / maxf(delta, 0.001)
	_last_pos = gp
	_speed = lerpf(_speed, minf(v, 20.0) if v < 60.0 else 0.0, minf(1.0, delta * 9.0))
	_age += delta
	_come += delta
	if _go >= 0.0:
		_go += delta
	var sp := _speed / maxf(_k * global_basis.get_scale().x, 0.01)   # in its own metres
	var walk := smoothstep(0.2, 1.2, sp)
	_step = fposmod(_step + delta * sp / {"brute": 2.3, "bile": 2.1, "maw": 3.0, "matron": 1.9}.get(_id, 2.6), 1.0)
	for n: String in _want:
		_want[n] = Vector3.ZERO
		_move[n] = Vector3.ZERO
	var up := 0.0      # drawn back
	var hit := 0.0     # let go
	var fast := 11.0
	if _dead_t >= 0.0:
		_dead_t += delta
		walk = 0.0
	elif _pose != "":
		_pose_t += delta
		if _pose_t > _pose_len + AFTER:
			_pose = ""
		elif _pose_t < _pose_len:
			up = smoothstep(0.0, _pose_len * 0.7, _pose_t)
		else:
			hit = 1.0 - smoothstep(0.12, AFTER, _pose_t - _pose_len)
			fast = 30.0
	_kick_v += (-_kick * 150.0 - _kick_v * 14.0) * minf(delta, 0.04)
	_kick = (_kick + _kick_v * minf(delta, 0.04)).limit_length(0.3)
	var fall := smoothstep(0.0, 0.7, _dead_t) if _dead_t >= 0.0 else 0.0
	call("_" + _id, _step * TAU, walk, up, hit, fall * fall)
	_want["pelvis"] += Vector3(_kick.y, 0.0, _kick.x) * 0.6
	var k := 1.0 - exp(-delta * fast)
	for n: String in _want:
		_have[n] = (_have[n] as Vector3).lerp(_want[n], k)
		_moved[n] = (_moved[n] as Vector3).lerp(_move[n], k)
		var b: int = _bone[n]
		skeleton.set_bone_pose_rotation(b, Quaternion.from_euler(_have[n]))
		skeleton.set_bone_pose_position(b, _rest[b] + _moved[n])
		if n == "sacs" or n == "orb" or n == "sac":
			skeleton.set_bone_pose_scale(b, Vector3.ONE * float(_size[n]))

# x tips forward, y turns to its left, z leans to its right. An arm goes forward and up with x below 0.
## Knuckles nearly on the floor; it heaves itself along, and brings both boulders down
func _brute(ph: float, walk: float, up: float, hit: float, fall: float) -> void:
	var s := sin(ph)
	var breath := sin(_age * 1.7) * 0.03
	_move["pelvis"] = Vector3(0, absf(cos(ph)) * 0.10 * walk - 0.04 * walk - 0.12 * hit - 0.45 * fall, 0)
	_want["pelvis"] = Vector3(0.06 * walk + 1.25 * fall, 0.16 * s * walk, 0.09 * s * walk)
	_want["chest"] = Vector3(breath + 0.10 * walk - 0.40 * up + 0.55 * hit, -0.26 * s * walk, -0.06 * s * walk)
	_want["head"] = Vector3(-0.08 * walk + 0.25 * up - 0.30 * hit - 0.3 * fall, 0.12 * s * walk, 0.0)
	_want["jaw"] = Vector3(0.06 + breath + 0.45 * up + 0.55 * hit, 0, 0)
	for m: float in [1.0, -1.0]:
		var c := "_l" if m > 0.0 else "_r"
		var mine := 1.0 if _swing == 0 or _swing == int(m) else 0.25
		_want["arm" + c] = Vector3(-m * s * 0.50 * walk - 2.5 * up * mine - 0.75 * hit * mine + 0.5 * fall, 0, m * (0.05 + 0.18 * up - 0.12 * hit) + m * 0.5 * fall)
		_want["fore" + c] = Vector3(-0.15 * walk - 0.55 * up * mine + 0.10 * hit, 0, 0)
		_want["thigh" + c] = Vector3(m * s * 0.55 * walk - 0.25 * hit - 0.9 * fall, 0, 0)
		_want["shin" + c] = Vector3(maxf(0.0, -m * cos(ph)) * 0.75 * walk + 0.35 * hit + 0.6 * fall, 0, 0)

## Six roots carry her, three at a time; above them she hangs in the air and hardly moves. To tear the ground open she
## rears up on the hind four and brings the front two down
const LEGS := [[1.0, 0.663], [-1.0, 0.663], [1.0, 1.606], [-1.0, 1.606], [1.0, 2.548], [-1.0, 2.548]]   # side, radians from straight ahead
func _matron(ph: float, walk: float, up: float, hit: float, fall: float) -> void:
	var a := sin(_age * 1.3)
	var stomp := 1.0 if _what == "stomp" else 0.0
	var cast := 1.0 - stomp
	_move["pelvis"] = Vector3(0, 0.05 * a + 0.05 * absf(sin(ph * 2.0)) * walk + (0.30 * stomp + 0.10) * up - 0.42 * hit * stomp - 0.75 * fall, -0.25 * up * stomp + 0.30 * hit * stomp)
	_want["pelvis"] = Vector3(0.05 * walk - 0.42 * up * stomp + 0.26 * hit * stomp + 0.10 * fall, 0.07 * sin(ph) * walk, 0.03 * a + 0.05 * sin(ph) * walk + 0.25 * fall)
	_want["sac"] = Vector3(0.10 * sin(_age * 1.9) - 0.10 * walk, 0, 0.05 * sin(_age * 1.4) + 0.06 * sin(ph) * walk)
	_size["sac"] = lerpf(_size["sac"], 1.0 + 0.035 * sin(_age * 2.6) + 0.14 * up * cast - 0.16 * hit * cast, 0.3)
	_want["chest"] = Vector3(0.05 - 0.20 * up + 0.38 * hit, 0.10 * a - 0.10 * sin(ph) * walk, 0.04 * a)
	_want["head"] = Vector3(0.12 + 0.05 * a - 0.30 * up + 0.16 * hit + 0.5 * fall, 0.22 * sin(_age * 0.7), 0.10 * sin(_age * 0.53))
	_want["hat"] = Vector3(0.04 * sin(_age * 1.3 - 0.8) - 0.08 * up + 0.14 * hit, 0, 0.04 * sin(_age * 1.1 - 0.6))
	_move["orb"] = Vector3(0, 0.05 * sin(_age * 2.3) + 0.75 * up * cast, 0.10 * up + 0.65 * hit * cast)
	_want["orb"] = Vector3(0, fmod(_age * 1.6, TAU), 0)
	_have["orb"] = _want["orb"]
	_size["orb"] = lerpf(_size["orb"], (1.0 + 1.5 * up * cast - 0.75 * hit - 0.8 * up * stomp) * (1.0 - fall), 0.25)
	for m: float in [1.0, -1.0]:
		var c := "_l" if m > 0.0 else "_r"
		# the long pair reaches, the short pair never stops kneading
		_want["arm" + c] = Vector3(-0.95 * up * cast - 0.45 * hit + 0.07 * a + 0.3 * fall + 0.25 * up * stomp, 0, m * (0.45 * up * cast + 1.15 * up * stomp - 0.10 * hit))
		_want["fore" + c] = Vector3(-0.35 * up + 0.30 * hit + 0.06 * sin(_age * 1.9 + m), m * (0.25 * up * cast - 0.45 * up * stomp), 0)
		_want["low" + c] = Vector3(0.10 * sin(_age * 2.3 + m * 1.2) - 0.30 * up, 0, m * (0.08 * sin(_age * 1.7) + 0.35 * up))
		_want["paw" + c] = Vector3(0.16 * sin(_age * 3.1 + m * 1.6) - 0.25 * up + 0.2 * hit, 0, 0)
	for i in 6:
		var way := Vector3(sin(LEGS[i][1]) * LEGS[i][0], 0, cos(LEGS[i][1]))
		var hinge := Vector3(-way.z, 0, way.x)          # turning about this lifts the far end
		var p := ph + (PI if (i % 2 == 0) != (i / 2 == 1) else 0.0)
		var lift := maxf(0.0, cos(p)) * walk
		var front := float(i < 2) * stomp
		var tap := 0.05 * maxf(0.0, sin(_age * 0.9 + i * 1.9) - 0.8) * 5.0 * (1.0 - walk)    # (standing, one of them feels about now and then)
		var h := 0.34 * lift + 0.30 * tap + front * (1.05 * up - 0.34 * hit) - (1.0 - front) * stomp * 0.16 * up + 0.10 * hit * (1.0 - front) * stomp - 0.35 * fall
		var k := -0.16 * lift - 0.25 * tap + front * (0.35 * up + 0.30 * hit) + 0.55 * fall
		_want["hip%d" % i] = hinge * h + Vector3(0, -LEGS[i][0] * 0.30 * sin(p) * walk * (1.0 if i < 4 else 0.8), 0)
		_want["foot%d" % i] = hinge * k

## On all fours, heavy; what she carries swells before she lets it fly
func _bile(ph: float, walk: float, up: float, hit: float, fall: float) -> void:
	var s := sin(ph)
	var breath := sin(_age * 1.5)
	_move["pelvis"] = Vector3(0, (absf(s) * 0.16 - 0.05) * walk - 0.10 * up + 0.10 * hit - 0.35 * fall, -0.12 * up + 0.35 * hit)
	_want["pelvis"] = Vector3(0.07 * cos(ph * 2.0) * walk - 0.12 * up + 0.12 * hit, 0.10 * s * walk, 0.07 * s * walk + 0.25 * fall)
	_want["chest"] = Vector3(0.02 * breath - 0.14 * up + 0.10 * hit, 0.06 * s * walk, 0)
	_want["head"] = Vector3(-0.03 - 0.02 * breath - 0.42 * up - 0.16 * hit + 0.10 * fall, 0, 0)
	_want["jaw"] = Vector3(0.03 * breath + 0.10 * up + 0.40 * hit + 0.2 * fall, 0, 0)
	_size["sacs"] = lerpf(_size["sacs"], 1.0 + 0.025 * breath + 0.12 * up - 0.10 * hit - 0.25 * fall, 0.3)
	for m: float in [1.0, -1.0]:
		var c := "_l" if m > 0.0 else "_r"
		_want["arm" + c] = Vector3(m * s * 0.55 * walk + 0.15 * up, 0, m * 0.35 * fall)
		_want["fore" + c] = Vector3(-maxf(0.0, -m * cos(ph)) * 0.55 * walk - 0.15 * up, 0, 0)   # (each folds as it comes forward, and is straight under the weight)
		_want["thigh" + c] = Vector3(-m * s * 0.42 * walk + 0.1 * up, 0, m * 0.25 * fall)
		_want["shin" + c] = Vector3(maxf(0.0, m * cos(ph)) * 0.35 * walk, 0, 0)

## A neck of rings that never holds still; the four jaws breathe, gape and snap shut
func _maw(ph: float, walk: float, up: float, hit: float, fall: float) -> void:
	var rise := smoothstep(0.0, 0.55, _come) if _go < 0.0 else 1.0 - smoothstep(0.0, DIVE, _go)
	_move["pelvis"] = Vector3(0, -3.2 * (1.0 - rise) - 0.8 * fall, 0)
	if rise < 1.0:   # (right where it is: it shoots up, it isn't eased up)
		_moved["pelvis"] = _move["pelvis"]
	var i := 0
	for n: String in ["pelvis", "s1", "s2", "s3", "head"]:
		var a := _age * 1.5 - i * 0.75
		_want[n] = Vector3(0.05 * sin(a) + 0.05 * sin(ph - i) * walk - [0.05, 0.13, 0.18, 0.16, 0.12][i] * up * 1.4 + [0.05, 0.16, 0.20, 0.16, -0.10][i] * hit * 1.5 + [0.1, 0.35, 0.4, 0.3, 0.2][i] * fall,
			0.09 * sin(a * 0.7), 0.06 * sin(a * 0.9 + 1.0))
		i += 1
	var open := 0.06 * sin(_age * 2.4) - 0.10 + 0.42 * up - 0.55 * hit + 0.25 * (1.0 - smoothstep(0.4, 1.0, _come)) - 0.3 * fall
	for q in 4:   # (they sit at the four corners of its mouth: each opens away from the middle)
		var at := q * TAU / 4.0 + TAU / 8.0
		_want["p%d" % q] = Vector3(-_jaw[q].y, _jaw[q].x, 0) * (open + 0.05 * sin(_age * 3.1 + at))

## (which way each jaw leans out, in its own x and y: see mini_bosses.py maw, k * 90 + 45 degrees)
var _jaw: Array[Vector2] = [Vector2(-0.707, 0.707), Vector2(0.707, 0.707), Vector2(0.707, -0.707), Vector2(-0.707, -0.707)]

## It never touches the ground: robes trailing, the ring of bone turning behind it
func _prophet(_ph: float, walk: float, up: float, hit: float, fall: float) -> void:
	var a := sin(_age * 1.2)
	_move["pelvis"] = Vector3(0, 0.16 + 0.09 * a + 0.35 * up - 1.3 * fall, 0)
	_want["pelvis"] = Vector3(0.14 * walk - 0.12 * up + 0.14 * hit + 0.5 * fall, 0.06 * sin(_age * 0.8), 0.03 * a)
	_want["skirt"] = Vector3(0.26 * walk + 0.06 * sin(_age * 1.9) + 0.10 * up - 0.10 * hit, 0, 0.06 * sin(_age * 1.4))
	_want["chest"] = Vector3(-0.14 * up + 0.24 * hit, 0.05 * a, 0)
	_want["head"] = Vector3(0.10 - 0.25 * up + 0.12 * hit + 0.6 * fall, 0.12 * sin(_age * 0.6), 0.05 * sin(_age * 0.9))
	_halo_a += get_process_delta_time() * (0.35 + 2.6 * up + 1.5 * hit)
	_want["halo"] = Vector3(0, 0, _halo_a)
	_have["halo"] = _want["halo"]
	for m: float in [1.0, -1.0]:
		var c := "_l" if m > 0.0 else "_r"
		_want["arm" + c] = Vector3(-1.05 * up - 0.50 * hit + 0.06 * a + 0.4 * fall, 0, m * (0.45 * up - 0.05 * hit))
		_want["fore" + c] = Vector3(-0.30 * up + 0.35 * hit + 0.07 * sin(_age * 1.6 + m), 0, 0)
var _halo_a := 0.0
