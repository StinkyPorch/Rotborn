extends MeshyRig
## Moves the Pack Leader's bones (models/enemies/pack_leader.glb, tools/blender/pack_leader.py): trot and gallop
## with paws that stay where they are set down, and a pose for each of its attacks (pack_leader.gd). The same
## calls as MeshyRig, so enemy.gd treats both alike. The marks on the floor for blows that follow its body (a
## bite, the tail) hang here, so every screen shows them where the wolf is.

const FILE := "res://models/enemies/pack_leader.glb"
const TALL := 2.86               # how high the model stands, horns and all
const MID := Vector3(0, 1.4, 0.1)   # it tips and rolls round here
enum { PELVIS, SPINE, CHEST, NECK, HEAD, JAW, TAIL1, TAIL2, TAIL3 }
const NAMES := ["pelvis", "spine", "chest", "neck", "head", "jaw", "tail1", "tail2", "tail3"]
const LEGS := ["f%d_l", "f%d_r", "b%d_l", "b%d_r"]
const TROT := [0.0, 0.5, 0.5, 1.0]        # when each paw comes down (shares of a stride)
const GALLOP := [0.0, 0.14, 0.5, 0.62]
# How long after a pose's `secs` (when the blow lands) it still runs
const AFTER := {"bite_l": 0.42, "bite_r": 0.42, "bite_big": 0.6, "sweep": 0.75, "paw": 0.4}
const HOT := Color(1.0, 0.42, 0.16)
const RAGE := Color(1.0, 0.16, 0.05)

static var _scene_: PackedScene
static var _mats := {}
var _b := PackedInt32Array()              # NAMES -> bone
var _leg := PackedInt32Array()            # leg * 3 + joint -> bone
var _rest := PackedVector3Array()         # each bone from its parent
var _paw := PackedVector3Array()          # where each ankle stands
var _k := 1.0
var _mesh_i: MeshInstance3D
var _mark: MeshInstance3D
var _mark_t := 0.0
var _mark_len := 1.0
var raging := false
# what the pose asks for now, and where the body is on its way there
var _want := PackedVector3Array()         # turn per NAMES
var _have := PackedVector3Array()
var _want_paw := PackedVector3Array()     # each paw, from where it stands
var _have_paw := PackedVector3Array()
var _want_hold := PackedFloat32Array()    # 1: the paw is where the pose says, 0: it walks
var _have_hold := PackedFloat32Array()
var _want_pos := Vector3.ZERO
var _have_pos := Vector3.ZERO
var _want_turn := Vector3.ZERO
var _have_turn := Vector3.ZERO
var _spin := 0.0
var _snap := 16.0                         # how fast it gets there
var _stride := 0.0
var _down := [false, false, false, false]
var _wag := randf() * 9.0

func setup(_id: String, height: float) -> bool:
	if _scene_ == null:
		if not ResourceLoader.exists(FILE):
			return false
		_scene_ = load(FILE)
	_k = height / TALL
	_root = _scene_.instantiate()
	_root.scale = Vector3.ONE * _k
	add_child(_root)
	skeleton = _root.find_children("*", "Skeleton3D", true, false)[0]
	_mesh_i = _root.find_children("*", "MeshInstance3D", true, false)[0]
	_mesh_i.material_override = _mat(false)
	_mesh_i.extra_cull_margin = 2.0
	for n in NAMES:
		_b.append(skeleton.find_bone(n))
	for l in 4:
		for j in 3:
			_leg.append(skeleton.find_bone(LEGS[l] % (j + 1)))
		_paw.append(skeleton.get_bone_global_rest(_leg[l * 3 + 2]).origin)
	for i in skeleton.get_bone_count():
		_rest.append(skeleton.get_bone_rest(i).origin)
	_want.resize(NAMES.size())
	_have.resize(NAMES.size())
	_want_paw.resize(4)
	_have_paw.resize(4)
	_want_hold.resize(4)
	_have_hold.resize(4)
	_mark = ItemKit.zone(1.0, HOT, false)
	_mark.visible = false
	_mark.position.y = 0.07
	add_child(_mark)
	_stride = randf()
	return true

static func _mat(hot: bool) -> ShaderMaterial:
	if not _mats.has(hot):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/foe_grown.gdshader")
		m.set_shader_parameter("detail", load("res://textures/boss_detail.png"))
		m.set_shader_parameter("tile", Vector3(1.9, 1.9, 0.7))
		m.set_shader_parameter("along", 1.0)
		m.set_shader_parameter("hero", RAGE * 2.2 if hot else Color(1.0, 0.6, 0.42))
		_mats[hot] = m
	return _mats[hot]

func reuse() -> void:
	_state = "idle"
	_dead_t = -1.0
	_pose = ""
	rage(false)

func rage(on: bool) -> void:
	raging = on
	_mesh_i.material_override = _mat(on)

func attack(period: float = 0.6, hit_at: float = 0.22) -> void:
	pose("bite_l" if randf() < 0.5 else "bite_r", hit_at if hit_at > 0.0 else period * 0.5)

func rock(k: Vector2) -> void:
	_kick_v += k * 6.0

func pose(id: String, secs: float) -> void:
	if id == "rage":
		rage(true)
		id = "roar"
	if id.begins_with("swing"):
		id = "bite_big"
	_pose = id
	_pose_t = 0.0
	_pose_len = secs
	match id:   # what it is about to hit: the same numbers as pack_leader.gd
		"bite_l", "bite_r": mark(0.0, 0.62, 4.3, secs)
		"bite_big": mark(0.0, 0.7, 4.9, secs)
		"sweep": mark(PI, 1.75, 4.6, secs)
		_: _mark_t = minf(_mark_t, 0.0)

## A slice of the floor in front of it (or behind: yaw), `r` metres deep, for `secs`
func mark(yaw: float, wide: float, r: float, secs: float) -> void:
	_mark_t = secs
	_mark_len = maxf(secs, 0.01)
	var s := r / maxf(global_basis.get_scale().x, 0.01)
	_mark.rotation.y = yaw
	_mark.scale = Vector3(s, 1.0, s)
	var m: ShaderMaterial = _mark.material_override
	m.set_shader_parameter("radius", r)
	m.set_shader_parameter("wide", wide)
	m.set_shader_parameter("fade", 1.0)
	m.set_shader_parameter("grow", 0.05)
	_mark.visible = true

func set_state(st: String) -> void:
	if st == "dead" and _state != "dead":
		_dead_t = 0.0
		_pose = ""
		_mark.visible = false
	_state = st

static func _s(a: float, b: float, t: float) -> float:
	return smoothstep(a, b, t)

func _process(delta: float) -> void:
	if skeleton == null or not is_inside_tree():
		return
	_acc += delta
	if _mark.visible:
		_mark_t -= delta
		if _mark_t <= 0.0:
			_mark.visible = false
		else:
			_mark.material_override.set_shader_parameter("grow", clampf(1.0 - _mark_t / _mark_len, 0.05, 0.99))
	if _acc < _gap:
		return
	var cam := get_viewport().get_camera_3d()
	_gap = Crowd.gap(cam, cam.global_position, global_position) * 0.5 if cam != null and _dead_t < 0.0 and _pose == "" else 0.0
	delta = minf(_acc, 0.1)
	_acc = 0.0
	var gp := global_position
	var gone := Vector3(gp.x - _last_pos.x, 0, gp.z - _last_pos.z)
	_last_pos = gp
	var v := gone.length() / maxf(delta, 0.001)
	_speed = lerpf(_speed, minf(v, 26.0) if v < 60.0 else 0.0, minf(1.0, delta * 9.0))
	_wag += delta
	_want.fill(Vector3.ZERO)
	_want_paw.fill(Vector3.ZERO)
	_want_hold.fill(0.0)
	_want_pos = Vector3.ZERO
	_want_turn = Vector3.ZERO
	_snap = 14.0
	var ik := 1.0
	if _dead_t >= 0.0:
		_dead_t += delta
		_die(_dead_t)
		ik = 1.0 - _s(0.15, 0.5, _dead_t)
	elif _pose != "":
		_pose_t += delta
		if _pose_t >= _pose_len + float(AFTER.get(_pose, 0.0)):
			_pose = ""
			_spin = 0.0
		else:
			_strike_pose(_pose, _pose_t, _pose_len)
	_kick_v += (-_kick * 170.0 - _kick_v * 15.0) * minf(delta, 0.04)
	_kick = (_kick + _kick_v * minf(delta, 0.04)).limit_length(0.35)
	var k := 1.0 - exp(-delta * _snap)
	for i in _want.size():
		_have[i] = _have[i].lerp(_want[i], k)
	for l in 4:
		_have_paw[l] = _have_paw[l].lerp(_want_paw[l], k)
		_have_hold[l] = lerpf(_have_hold[l], _want_hold[l], k)
	_have_pos = _have_pos.lerp(_want_pos, k)
	_have_turn = _have_turn.lerp(_want_turn, k)
	_put(delta, ik)

# ---------------- Walking ----------------
var _go_at := PackedVector3Array([Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO])
var _curl := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
func _put(delta: float, ik: float) -> void:
	var sp := _speed / maxf(_k * global_basis.get_scale().x, 0.01)      # in its own metres
	var moves := _s(0.25, 1.1, sp) * (1.0 if _dead_t < 0.0 else 0.0)
	var g := _s(3.6, 6.4, sp)                                             # 0 trot, 1 gallop
	var long := lerpf(1.7, 4.3, g) * clampf(sp / 3.0, 0.6, 1.0) + maxf(0.0, sp - 9.0) * 0.16
	_stride = fposmod(_stride + delta * sp / maxf(long, 0.4), 1.0)
	var duty := lerpf(0.58, 0.34, g)
	var reach := duty * long * 0.5
	var ph := _stride * TAU
	for l in 4:
		var u := fposmod(_stride + lerpf(TROT[l], GALLOP[l], g), 1.0)
		var on := u < duty
		if on:
			_go_at[l] = Vector3(0, 0, reach * (1.0 - 2.0 * u / duty)) * moves
			_curl[l] = 0.0
			if not _down[l] and g > 0.5 and moves > 0.9:
				_dust(l)
		else:
			var q := (u - duty) / (1.0 - duty)
			_go_at[l] = Vector3(0, sin(q * PI) * lerpf(0.26, 0.5, g), reach * (2.0 * q * q * (3.0 - 2.0 * q) - 1.0)) * moves
			_curl[l] = sin(q * PI) * (1.5 if l < 2 else 1.0) * moves
		_down[l] = on
	var breath := sin(_wag * 2.1)
	var gal := g * moves
	var flex := cos(ph - 0.45 * TAU) * gal
	var pitch := 0.15 * cos(ph - 0.12 * TAU) * gal
	var lift := (0.13 * cos(ph * 1.0 - 0.72 * TAU)) * gal + 0.035 * absf(sin(ph)) * (moves - gal)
	# body
	var turn := _have_turn + Vector3(pitch + _kick.y * 0.5, 0.0, _kick.x * 0.6 + 0.035 * sin(ph) * (moves - gal))
	var q0 := Quaternion.from_euler(turn)
	if _spin != 0.0:
		q0 = Quaternion(Vector3.UP, _spin) * q0
	var pel := _b[PELVIS]
	var pos := MID + q0 * (_rest[pel] - MID) + _have_pos + Vector3(0, lift - 0.03 + 0.012 * breath * (1.0 - moves), 0)
	skeleton.set_bone_pose_position(pel, pos)
	var qp := q0 * Quaternion.from_euler(_have[PELVIS] + Vector3(-0.2 * flex, 0.07 * sin(ph) * (moves - gal), 0))
	skeleton.set_bone_pose_rotation(pel, qp)
	var qs := Quaternion.from_euler(_have[SPINE] + Vector3(0.2 * flex, -0.05 * sin(ph) * (moves - gal), 0))
	skeleton.set_bone_pose_rotation(_b[SPINE], qs)
	var qc := Quaternion.from_euler(_have[CHEST] + Vector3(0.2 * flex + 0.012 * breath, -0.05 * sin(ph) * (moves - gal), 0))
	skeleton.set_bone_pose_rotation(_b[CHEST], qc)
	# the head stays level while the body rocks under it
	_turn_bone(NECK, Vector3(0.16 * moves - (pitch + 0.2 * flex) * 0.55 + 0.02 * breath, 0, 0))
	_turn_bone(HEAD, Vector3(-0.05 * moves - (pitch + 0.2 * flex) * 0.35 + 0.03 * sin(_wag * 2.1 - 0.7), 0.05 * sin(_wag * 0.6) * (1.0 - moves), 0) - Vector3(turn.x * 0.4, 0, 0))
	_turn_bone(JAW, Vector3(0.1 + 0.05 * breath + 0.16 * gal, 0, 0))
	for i in 3:
		_turn_bone(TAIL1 + i, Vector3((0.1 - 0.14 * i) * (1.0 - moves) - 0.06 * gal + 0.16 * gal * cos(ph - i * 0.9), 0.13 * sin(_wag * (1.3 if moves < 0.5 else 5.0) - i * 0.8), 0))
	# paws: over the ground, two bones each
	var chest_q := qp * qs * qc
	var chest_at := pos + qp * _rest[_b[SPINE]] + (qp * qs) * _rest[_b[CHEST]]
	for l in 4:
		var pq := chest_q if l < 2 else qp
		var pa := chest_at if l < 2 else pos
		var goal := _paw[l] + _go_at[l].lerp(_have_paw[l], _have_hold[l])
		if _spin != 0.0:
			goal = Quaternion(Vector3.UP, _spin) * goal
		_reach(l, pq, pa, goal, _curl[l] * (1.0 - _have_hold[l]) + maxf(0.0, _have_paw[l].y) * 0.9 * _have_hold[l], ik)

func _turn_bone(i: int, add: Vector3) -> void:
	skeleton.set_bone_pose_rotation(_b[i], Quaternion.from_euler(_have[i] + add))

## Bends one leg so its ankle comes to `goal`; pq, pa: how its shoulder or hip is turned, and where
func _reach(l: int, pq: Quaternion, pa: Vector3, goal: Vector3, curl: float, ik: float) -> void:
	var b1 := _leg[l * 3]
	var b2 := _leg[l * 3 + 1]
	var b3 := _leg[l * 3 + 2]
	var t := pq.inverse() * (goal - pa) - _rest[b1]
	var u := _rest[b2]
	var v := _rest[b3]
	var a := u.y * v.y + u.z * v.z
	var b := u.z * v.y - u.y * v.z
	var far := sqrt(a * a + b * b)
	var delta := atan2(b, a)
	var c := clampf((t.length_squared() - u.length_squared() - v.length_squared()) * 0.5 - u.x * v.x, -far * 0.97, far * 0.985)
	var bend := delta - signf(delta) * acos(c / far)
	var q2 := Quaternion(Vector3.RIGHT, bend)
	var w := u + q2 * v
	var q1 := Quaternion(w.normalized(), t.normalized())
	var q3 := (pq * q1 * q2).inverse() * Quaternion.from_euler(Vector3(curl, _spin, 0))
	if ik < 1.0:   # down and out: the legs just hang there
		q1 = Quaternion.from_euler(Vector3(-0.5 if l < 2 else -0.7, 0, 0)).slerp(q1, ik)
		q2 = Quaternion.from_euler(Vector3(-0.7 if l < 2 else 0.9, 0, 0)).slerp(q2, ik)
		q3 = Quaternion.from_euler(Vector3(0.8 if l < 2 else -0.5, 0, 0)).slerp(q3, ik)
	skeleton.set_bone_pose_rotation(b1, q1)
	skeleton.set_bone_pose_rotation(b2, q2)
	skeleton.set_bone_pose_rotation(b3, q3)

func _dust(l: int) -> void:
	var main := get_tree().current_scene
	if main == null or global_position.y < -1.0 or l == 1 or l == 3:
		return
	var q: bool = Net.quiet   # (each screen makes its own)
	Net.quiet = true
	Fx.burst(main, global_transform * (_paw[l] * _k) * Vector3(1, 0, 1) + Vector3(0, global_position.y + 0.1, 0), DungeonTheme.c("floor_a").lightened(0.2), 5, 2.6, 0.12)
	Net.quiet = q

# ---------------- Poses ----------------
func _plant(a := 1.0) -> void:   # all four paws where they are
	for l in 4:
		_want_hold[l] = a

func _strike_pose(id: String, t: float, w: float) -> void:
	match id:
		"bite_l", "bite_r", "bite_big":
			var big := 1.35 if id == "bite_big" else 1.0
			var side := 1.0 if id == "bite_l" else (-1.0 if id == "bite_r" else 0.0)
			var c := _s(0.0, w * 0.6, t) * (1.0 - _s(w - 0.11, w - 0.01, t)) * big
			var s := _s(w - 0.11, w - 0.01, t) * (1.0 - _s(w + 0.1, w + 0.38, t)) * big
			_snap = 40.0 if t > w - 0.12 and t < w + 0.1 else 16.0
			_want_pos = Vector3(0, -0.2 * c - 0.12 * s, -0.34 * c + 0.62 * s)
			_want_turn = Vector3(-0.1 * c + 0.1 * s, 0.18 * side * c, 0)
			_want[CHEST] = Vector3(-0.1 * c + 0.05 * s, 0.16 * side * c - 0.12 * side * s, 0)
			_want[NECK] = Vector3(-0.62 * c + 0.42 * s, 0.4 * side * c - 0.3 * side * s, 0)
			_want[HEAD] = Vector3(0.3 * c - 0.2 * s, 0.25 * side * c - 0.15 * side * s, 0.5 * side * s)
			_want[JAW] = Vector3(0.95 * _s(w * 0.15, w * 0.7, t) * (1.0 - _s(w - 0.03, w + 0.03, t)) * minf(big, 1.15), 0, 0)
			_want[TAIL1] = Vector3(0.35 * c - 0.3 * s, 0, 0)
			_plant(0.75 if t < w - 0.1 else 0.5)
			_want_paw[0] = Vector3(0.05, 0.0, 0.3 * s)
			_want_paw[1] = Vector3(-0.05, 0.0, 0.3 * s)
		"crouch":   # about to spring: down in front, haunches loaded and working, tail up
			var c := _s(0.0, w * 0.45, t)
			var low := _s(w - 0.14, w, t)
			_want_pos = Vector3(0, -0.5 * c + 0.25 * low, -0.35 * c + 0.3 * low)
			_want_turn = Vector3(0.12 * c - 0.3 * low, 0.05 * c * sin(t * 21.0) * _s(w * 0.35, w * 0.6, t), 0)
			_want[NECK] = Vector3(-0.1 * c, 0, 0)
			_want[HEAD] = Vector3(-0.12 * c, 0, 0)
			_want[JAW] = Vector3(0.22 * c, 0, 0)
			_want[TAIL1] = Vector3(0.75 * c, 0, 0)
			_want[TAIL2] = Vector3(0.35 * c, 0.3 * c * sin(t * 9.0), 0)
			_plant()
			_want_paw[0] = Vector3(0.12, 0, 0.3 * c)
			_want_paw[1] = Vector3(-0.12, 0, 0.3 * c)
		"leap":
			var u := clampf(t / maxf(w, 0.01), 0.0, 1.0)
			var out := 1.0 - _s(0.55, 0.95, u)
			_snap = 20.0
			_want_turn = Vector3(lerpf(-0.42, 0.42, _s(0.15, 0.95, u)), 0, 0)
			_want[SPINE] = Vector3(-0.12 * out + 0.2 * (1.0 - out), 0, 0)
			_want[NECK] = Vector3(-0.1 - 0.2 * (1.0 - out), 0, 0)
			_want[HEAD] = Vector3(0.05, 0, 0)
			_want[JAW] = Vector3(0.9, 0, 0)
			_want[TAIL1] = Vector3(0.1 + 0.5 * (1.0 - out), 0, 0)
			_plant()
			for l in 2:
				_want_paw[l] = Vector3(0.12 - 0.24 * l, 0.75 * out + 0.12, 0.75)
				_want_paw[l + 2] = Vector3(0, 0.45 + 0.1 * out, -0.75 * out + 0.55 * (1.0 - out))
		"land":
			var s := 1.0 - _s(0.05, w, t)
			_snap = 34.0
			_want_pos = Vector3(0, -0.52 * s, 0.1 * s)
			_want_turn = Vector3(0.2 * s, 0, 0)
			_want[NECK] = Vector3(0.3 * s, 0, 0)
			_want[JAW] = Vector3(0.5 * s, 0, 0)
			_plant(_s(0.0, 0.3, s))
			_want_paw[0] = Vector3(0.2, 0, 0.3) * s
			_want_paw[1] = Vector3(-0.2, 0, 0.3) * s
		"stalk_l", "stalk_r":   # it circles, low, and never takes its eyes off you
			var side := 1.0 if id == "stalk_l" else -1.0
			var c := _s(0.0, 0.25, t)
			_snap = 9.0
			_want_pos = Vector3(0, -0.2 * c, 0)
			_want[CHEST] = Vector3(0.05, 0.22 * side, 0) * c
			_want[NECK] = Vector3(0.28, 0.55 * side, 0) * c
			_want[HEAD] = Vector3(-0.3, 0.6 * side, 0.12 * side) * c
			_want[JAW] = Vector3(0.12 + 0.08 * sin(t * 17.0), 0, 0) * c
			_want[TAIL1] = Vector3(0.3, 0, 0) * c
		"paw":   # reared back, one paw up: it is about to run you through
			var c := _s(0.0, w * 0.5, t) * (1.0 - _s(w, w + 0.1, t))
			var s := _s(w - 0.02, w + 0.08, t) * (1.0 - _s(w + 0.1, w + 0.4, t))
			_want_pos = Vector3(0, -0.22 * c, -0.4 * c)
			_want_turn = Vector3(-0.2 * c, 0, 0.12 * c - 0.12 * s)
			_want[NECK] = Vector3(0.2 * c, 0, 0)
			_want[HEAD] = Vector3(0.12 * c, 0, 0)
			_want[JAW] = Vector3(0.55 * c + 0.4 * s, 0, 0)
			_want[TAIL1] = Vector3(0.5 * c, 0, 0)
			_plant(maxf(c, s))
			_want_paw[0] = Vector3(0.2 * c, 1.1 * c + 0.4 * s, 0.45 * c + 1.0 * s)
		"rake":   # running through: flat out, claws first
			_snap = 20.0
			_want_pos = Vector3(0, -0.12, 0)
			_want_turn = Vector3(0.03, 0, 0.12 * sin(t * 16.0))
			_want[NECK] = Vector3(0.15, 0, 0)
			_want[JAW] = Vector3(0.7, 0, 0)
			_want[TAIL1] = Vector3(-0.1, 0, 0)
		"howl":
			var c := _s(0.0, 0.35, t) * (1.0 - _s(w - 0.25, w, t))
			var up := _s(0.12, 0.5, t) * (1.0 - _s(w - 0.3, w, t))
			_want_pos = Vector3(0, -0.28 * c, -0.25 * c)
			_want_turn = Vector3(-0.42 * c, 0, 0)
			_want[CHEST] = Vector3(-0.12 * up, 0, 0)
			_want[NECK] = Vector3(-0.42 * up, 0, 0.05 * sin(t * 5.0))
			_want[HEAD] = Vector3(-0.62 * up + 0.02 * sin(t * 40.0) * up, 0, 0)
			_want[JAW] = Vector3(0.62 * up + 0.05 * sin(t * 33.0) * up, 0, 0)
			_want[TAIL1] = Vector3(-0.3 * c, 0, 0)
			_plant()
		"roar":
			var c := _s(0.0, 0.2, t) * (1.0 - _s(w - 0.25, w, t))
			_want_pos = Vector3(0, -0.24 * c, 0.1 * c)
			_want_turn = Vector3(0.06 * c, 0.05 * c * sin(t * 26.0), 0)
			_want[NECK] = Vector3(-0.15 * c, 0.16 * c * sin(t * 15.0), 0)
			_want[HEAD] = Vector3(-0.15 * c, 0.1 * c * sin(t * 15.0 + 0.8), 0.14 * c * sin(t * 13.0))
			_want[JAW] = Vector3(0.95 * c, 0, 0)
			_want[TAIL1] = Vector3(0.6 * c, 0.2 * sin(t * 12.0), 0)
			_plant()
			_want_paw[0] = Vector3(0.25 * c, 0, 0.15 * c)
			_want_paw[1] = Vector3(-0.25 * c, 0, 0.15 * c)
		"sweep":   # looks back over its shoulder, cocks the tail, and comes right round with it
			var c := _s(0.0, w * 0.6, t) * (1.0 - _s(w - 0.08, w + 0.02, t))
			var s := _s(w - 0.1, w, t) * (1.0 - _s(w + 0.42, w + 0.7, t))
			_spin = -TAU * _s(w - 0.12, w + 0.42, t)
			if t > w + 0.42:
				_spin = 0.0
			_snap = 26.0
			_want_pos = Vector3(0, -0.3 * maxf(c, s), 0)
			_want_turn = Vector3(0, 0.3 * c, 0.12 * s)
			_want[SPINE] = Vector3(0, 0.25 * c - 0.2 * s, 0)
			_want[CHEST] = Vector3(0, 0.25 * c - 0.2 * s, 0)
			_want[NECK] = Vector3(0.1, 0.65 * c - 0.3 * s, 0)
			_want[HEAD] = Vector3(0, 0.6 * c, 0)
			_want[JAW] = Vector3(0.35 * maxf(c, s), 0, 0)
			_want[TAIL1] = Vector3(0.45 * c - 0.32 * s, -0.5 * c + 0.4 * s, 0)
			_want[TAIL2] = Vector3(0.35 * c - 0.1 * s, -0.5 * c + 0.35 * s, 0)
			_want[TAIL3] = Vector3(0.1 * c, -0.4 * c + 0.3 * s, 0)
			_plant()
			if s > 0.1:
				for l in 4:
					_want_paw[l] = Vector3(0, 0.1 * absf(sin(t * 20.0 + l * PI)), 0)
		"spent":   # out of breath: head down, sides heaving
			var c := _s(0.0, 0.25, t) * (1.0 - _s(w - 0.25, w, t))
			_snap = 9.0
			_want_pos = Vector3(0, (-0.26 + 0.045 * sin(t * 11.0)) * c, 0)
			_want_turn = Vector3(0.14 * c, 0, 0)
			_want[NECK] = Vector3((0.42 + 0.05 * sin(t * 11.0)) * c, 0, 0)
			_want[HEAD] = Vector3(-0.12 * c, 0, 0)
			_want[JAW] = Vector3((0.5 + 0.16 * sin(t * 11.0)) * c, 0, 0)
			_want[TAIL1] = Vector3(-0.45 * c, 0, 0)
			_plant()
			_want_paw[0] = Vector3(0.18 * c, 0, 0.12 * c)
			_want_paw[1] = Vector3(-0.18 * c, 0, 0.12 * c)
		"stagger":   # knocked off its feet for a moment
			var c := _s(0.0, 0.12, t) * (1.0 - _s(w - 0.45, w, t))
			_snap = 18.0
			_want_pos = Vector3(0.12 * sin(t * 6.0), -0.62, -0.2) * c
			_want_turn = Vector3(0.2, 0.1 * sin(t * 5.0), 0.26 + 0.06 * sin(t * 7.0)) * c
			_want[NECK] = Vector3(0.4, 0.4 * sin(t * 4.5), 0.2) * c
			_want[HEAD] = Vector3(0.15, 0.3 * sin(t * 4.5 - 0.7), 0.35 * sin(t * 4.5)) * c
			_want[JAW] = Vector3(0.45, 0, 0) * c
			_want[TAIL1] = Vector3(-0.5, 0, 0) * c
			_plant()
			_want_paw[0] = Vector3(0.3, 0, 0.35) * c
			_want_paw[1] = Vector3(-0.1, 0, -0.25) * c

## The forelegs go, it throws its head up once, and rolls over on its side
func _die(t: float) -> void:
	var knees := _s(0.0, 0.3, t)
	var over := _s(0.28, 0.8, t)
	over *= over
	var bump := sin(clampf((t - 0.8) / 0.25, 0.0, 1.0) * PI) * 0.07
	_snap = 30.0
	_want_pos = Vector3(0.35 * over, -0.45 * knees * (1.0 - over) - 0.98 * over + bump, 0.25 * knees)
	_want_turn = Vector3(0.28 * knees * (1.0 - over), 0, -1.5 * over)
	_want[NECK] = Vector3(-0.8 * knees * (1.0 - over) + 0.12 * over, 0, -0.18 * over)
	_want[HEAD] = Vector3(-0.4 * knees * (1.0 - over) + 0.2 * over, 0, 0)
	_want[JAW] = Vector3(0.8 * knees * (1.0 - 0.45 * over), 0, 0)
	_want[TAIL1] = Vector3(0.3 * (1.0 - over), 0, 0)
	_want[TAIL2] = Vector3(0, 0.3 * over, 0)
