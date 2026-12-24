extends SkeletonModifier3D
## (Loaded by path: const MOTION := preload("res://hero_motion.gd"))
## What the clips can't know, added on top of them every frame (2026-12-24):
##  - the legs go where the hero really goes (sideways or backwards while shooting), at the speed they
##    really go, with the shoulders still on the target;
##  - the body leans into starts, stops and turns, the knees give on a landing, a hit rocks them;
##  - the longbow is raised, an arrow is drawn and let go; the scythe takes the whole body round.
## Works the same for you and for other players' heroes: it only looks at where the hero is.

const JOG_STRIDE := 5.8        # metres per loop of the Jog_Fwd and Sprint clips (measured)
const SPRINT_STRIDE := 6.1
const TWIST_MAX := 1.2         # how far the hips turn from the shoulders (radians)
const LEAN_MAX := 0.2
const DIP_MAX := 0.32          # metres the hips sink on a hard landing

var model: Node3D              # the HeroModel
var host: Node3D               # the Player, null in the menus
var _b := {}
var _v := Vector3.ZERO         # world velocity, smoothed a little...
var _slow := Vector3.ZERO      # ...and a lot: the difference is the lean
var _was := Vector3.INF
var _fall := 0.0
var _hp := -1.0
var _twist := 0.0
var _back := false
var _dip := 0.0
var _dip_v := 0.0
var _rock := Vector3.ZERO      # tilt of the upper body (world direction, radians)
var _rock_v := Vector3.ZERO
var _whirl := -1.0
var _whirl_len := 0.4
var _shot := 9.0               # seconds since the last arrow...
var _shot_len := 0.6           # ...and until the next
var _bow := 0.0                # how far the bow is up
var _arrow: Node3D
var bow_grip := Vector3.UP     # the bow's long axis and the way it shoots, in the hand's space
var bow_front := Vector3.FORWARD
var bow_at := Vector3.ZERO

func setup(m: Node3D, sk: Skeleton3D) -> bool:
	model = m
	for n in ["root", "pelvis", "spine_01", "spine_02", "spine_03", "Head", "thigh_l", "calf_l", "foot_l", "thigh_r", "calf_r", "foot_r",
			"upperarm_l", "lowerarm_l", "hand_l", "upperarm_r", "lowerarm_r", "hand_r"]:
		_b[n] = sk.find_bone(n)
		if _b[n] < 0:
			return false
	return true

## Which way the hero faces, in the world
func _facing() -> Vector3:
	var p := model.get_parent() as Node3D
	return (p if p != null else model).global_basis.z

func rock(dir: Vector3, k: float) -> void:
	dir.y = 0.0
	_rock_v += dir.normalized() * k * 9.0

func shot(period: float) -> void:
	_shot = 0.0
	_shot_len = clampf(period, 0.12, 1.2)

func whirl(period: float) -> void:
	_whirl_len = clampf(period * 0.7, 0.22, 0.45)
	_whirl = 0.0

func _physics_process(delta: float) -> void:
	if model == null or not model.is_inside_tree():
		return
	if host == null:
		var p: Node = model.get_parent()
		host = p.get_parent() as Player if p != null else null
		if host == null:
			set_physics_process(false)
			return
	var at := host.global_position
	var v := (at - _was) / delta if _was != Vector3.INF else Vector3.ZERO
	_was = at
	if v.length() > 45.0:   # a blink, not a run
		v = _v
	if model._state == "jump":
		_fall = minf(_fall, v.y)
	elif _fall < 0.0:   # landed
		if model._state in ["idle", "run"]:
			_dip_v += clampf(-_fall / 14.0, 0.0, 1.0) * 3.4
		_fall = 0.0
	v.y = 0.0
	_v = _v.lerp(v, 1.0 - exp(-18.0 * delta))
	_slow = _slow.lerp(_v, 1.0 - exp(-5.0 * delta))
	var hp: float = host.hp
	if _hp >= 0.0 and hp < _hp - 0.5:
		var back: Vector3 = -_facing()
		rock(back + back.cross(Vector3.UP) * randf_range(-0.8, 0.8), clampf((_hp - hp) / 25.0, 0.25, 0.6))
	_hp = hp

func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	_dip_v += (-_dip * 170.0 - _dip_v * 19.0) * delta
	_dip = clampf(_dip + _dip_v * delta, -0.03, DIP_MAX)
	_rock_v += (-_rock * 190.0 - _rock_v * 17.0) * delta
	_rock = (_rock + _rock_v * delta).limit_length(0.5)
	_shot += delta
	if _whirl >= 0.0:
		_whirl += delta / _whirl_len
		if _whirl >= 1.0:
			_whirl = -1.0
	if model == null or model.tree == null:
		return
	var legs: bool = model._state in ["run", "idle"]
	var sp := _v.length()
	var want := 0.0
	if legs and sp > 1.0:
		var f: Vector3 = _facing()
		var a := Vector3(f.x, 0, f.z).signed_angle_to(_v, Vector3.UP)
		_back = absf(a) > (1.5 if _back else 1.85)
		want = clampf(wrapf(a - PI, -PI, PI) if _back else a, -TWIST_MAX, TWIST_MAX)
	else:
		_back = false
	_twist = lerpf(_twist, want, 1.0 - exp(-13.0 * delta))
	if model._state == "run" and model.paced:
		var w := clampf((sp - 7.2) / 2.6, 0.0, 1.0) if not _back else 0.0
		var hz := maxf(sp, 2.0) / lerpf(JOG_STRIDE, SPRINT_STRIDE, w) * (-1.0 if _back else 1.0)
		hz = clampf(hz, -2.1, 2.1)
		model.tree.set("parameters/run_jog/scale", hz * model.jog_len)
		model.tree.set("parameters/run_sprint/scale", hz * model.sprint_len)
		model.tree.set("parameters/run/blend_amount", move_toward(float(model.tree.get("parameters/run/blend_amount")), w, delta * 5.0))
	_bow = move_toward(_bow, 1.0 if model.weapon == "bow" and _shot < maxf(0.9, _shot_len + 0.25) and model._state in ["run", "idle", "jump"] else 0.0, delta * (9.0 if _shot < 0.5 else 4.0))

func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null or model == null or model._state == "dead":
		if _arrow != null:
			_arrow.visible = false
		return
	var inv := sk.global_basis.orthonormalized().inverse()
	var up := (inv * Vector3.UP).normalized()
	var fwd: Vector3 = (inv * _facing()).normalized()
	var unit := 1.0 / maxf(sk.global_basis.get_scale().x, 0.0001)   # a metre in the skeleton's space
	var upright: bool = model._state in ["run", "idle", "jump"]
	if upright:   # lean, about the feet
		var lean := inv * (((_v - _slow) * 0.035 + _v * 0.007) as Vector3)
		if lean.length() > 0.004:
			_tip(sk, _b["root"], up, lean, minf(lean.length(), LEAN_MAX), Vector3.ZERO)
	if _whirl >= 0.0:   # once round, quick in the middle
		var root: Transform3D = sk.get_bone_global_pose(_b["root"])
		var q := Basis(up, -smoothstep(0.0, 1.0, _whirl) * TAU)
		var mid := sk.get_bone_global_pose(_b["pelvis"]).origin
		mid -= up * mid.dot(up)
		sk.set_bone_global_pose(_b["root"], Transform3D(q * root.basis, mid + q * (root.origin - mid)))
	if absf(_twist) > 0.01:
		_yaw(sk, _b["pelvis"], up, _twist)
		for s in [["spine_01", 0.4], ["spine_02", 0.35], ["spine_03", 0.25]]:
			_yaw(sk, _b[s[0]], up, -_twist * s[1])
	if upright and absf(_dip) > 0.004:
		var fl := sk.get_bone_global_pose(_b["foot_l"])
		var fr := sk.get_bone_global_pose(_b["foot_r"])
		var pv := sk.get_bone_global_pose(_b["pelvis"])
		pv.origin -= up * _dip * unit
		sk.set_bone_global_pose(_b["pelvis"], pv)
		_limb(sk, _b["thigh_l"], _b["calf_l"], _b["foot_l"], fl.origin, fwd, 1.0)
		_limb(sk, _b["thigh_r"], _b["calf_r"], _b["foot_r"], fr.origin, fwd, 1.0)
		_keep(sk, _b["foot_l"], fl.basis)
		_keep(sk, _b["foot_r"], fr.basis)
		_tip(sk, _b["spine_01"], up, fwd, _dip * 1.3)
	if _rock.length() > 0.004:
		var d := inv * _rock
		_tip(sk, _b["spine_01"], up, d, _rock.length() * 0.6)
		_tip(sk, _b["spine_03"], up, d, _rock.length() * 0.6)
		_tip(sk, _b["Head"], up, d, _rock.length() * -0.5)
	if _bow > 0.001:
		_draw_bow(sk, up, fwd, unit, smoothstep(0.0, 1.0, _bow))
	elif _arrow != null:
		_arrow.visible = false

## Bow arm straight at the target, the other hand on the string: let go, reach, draw
func _draw_bow(sk: Skeleton3D, up: Vector3, fwd: Vector3, unit: float, w: float) -> void:
	var side := up.cross(fwd).normalized()   # her left
	for s in ["spine_02", "spine_03"]:       # the bow's shoulder comes forward
		_yaw(sk, _b[s], up, 0.38 * w)
	_yaw(sk, _b["Head"], up, -0.6 * w)
	var sh := sk.get_bone_global_pose(_b["upperarm_r"]).origin
	var t := clampf(_shot / _shot_len, 0.0, 1.0)
	var kick := exp(-t * 9.0) if _shot < _shot_len else 0.0
	var grip := sh + (fwd * (0.5 - 0.05 * kick) + side * 0.1 - up * 0.02) * unit
	_limb(sk, _b["upperarm_r"], _b["lowerarm_r"], _b["hand_r"], grip, -up - side * 0.4, w)
	# the hand: bow upright, facing the target
	var tilt := up.rotated(fwd, 0.16)
	var from := Basis(bow_grip, bow_front, bow_grip.cross(bow_front))
	var to := Basis(tilt, fwd, tilt.cross(fwd))
	var hand := sk.get_bone_global_pose(_b["hand_r"])
	var sc := hand.basis.get_scale()
	var goal := (to * from.inverse()).orthonormalized().get_rotation_quaternion()
	var q := hand.basis.get_rotation_quaternion().slerp(goal, w)
	hand.basis = Basis(q).scaled_local(sc)
	sk.set_bone_global_pose(_b["hand_r"], hand)
	var mid := hand * bow_at
	var pull := 0.0
	if t < 0.12:
		pull = 1.0 + t                       # the string is gone, the hand follows through
	elif t < 0.45:
		pull = 1.12 * (1.0 - smoothstep(0.12, 0.45, t))
	else:
		pull = smoothstep(0.5, 0.95, t)
	var string := mid - fwd * lerpf(0.17, 0.5, pull) * unit
	_limb(sk, _b["upperarm_l"], _b["lowerarm_l"], _b["hand_l"], string - fwd * 0.08 * unit + side * 0.03 * unit, side - up * 0.15, w)
	if _arrow == null:
		_make_arrow(sk)
	if _arrow != null:
		_arrow.visible = t > 0.42 and w > 0.6
		if _arrow.visible:
			var x := side
			_arrow.transform = Transform3D(Basis(x, fwd, x.cross(fwd)).scaled(Vector3.ONE * unit), string)

## A plain arrow, its nock at the origin, pointing up +Y
func _make_arrow(sk: Skeleton3D) -> void:
	_arrow = Node3D.new()
	sk.add_child(_arrow)
	for p in [[0.007, 0.007, 0.62, 0.31, Color(0.42, 0.28, 0.16), false], [0.0, 0.02, 0.07, 0.65, Color(0.6, 1.0, 0.95), true], [0.022, 0.012, 0.1, 0.06, Color(0.25, 0.85, 0.8), false]]:
		var c := CylinderMesh.new()
		c.top_radius = p[0]
		c.bottom_radius = p[1]
		c.height = p[2]
		c.radial_segments = 6
		c.rings = 1
		var mi := MeshInstance3D.new()
		mi.mesh = c
		mi.material_override = Gfx.material(p[4], p[5])
		mi.position.y = p[3]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.layers |= CharLight.LAYER
		_arrow.add_child(mi)

# ---- Small tools, all in the skeleton's space ----
## Tips a bone (and all above it) towards `dir` about its own spot, or about `pivot`
func _tip(sk: Skeleton3D, bone: int, up: Vector3, dir: Vector3, a: float, pivot := Vector3.INF) -> void:
	var axis := up.cross(dir)
	if axis.length() < 0.0001:
		return
	var q := Basis(axis.normalized(), a)
	var p := sk.get_bone_global_pose(bone)
	sk.set_bone_global_pose(bone, Transform3D(q * p.basis, p.origin if pivot == Vector3.INF else pivot + q * (p.origin - pivot)))

func _yaw(sk: Skeleton3D, bone: int, up: Vector3, a: float) -> void:
	var p := sk.get_bone_global_pose(bone)
	sk.set_bone_global_pose(bone, Transform3D(Basis(up, a) * p.basis, p.origin))

func _keep(sk: Skeleton3D, bone: int, b: Basis) -> void:
	sk.set_bone_global_pose(bone, Transform3D(b, sk.get_bone_global_pose(bone).origin))

## Two-bone reach: the end of the limb goes to `to`, the joint bends towards `pole`
func _limb(sk: Skeleton3D, a: int, b: int, c: int, to: Vector3, pole: Vector3, w: float) -> void:
	var pa := sk.get_bone_global_pose(a).origin
	var pb := sk.get_bone_global_pose(b).origin
	var pc := sk.get_bone_global_pose(c).origin
	to = pc.lerp(to, w)
	var la := pa.distance_to(pb)
	var lb := pb.distance_to(pc)
	var line := to - pa
	var d := clampf(line.length(), absf(la - lb) + 0.001 * la, (la + lb) * 0.999)
	if line.length() < 0.0001:
		return
	line = line.normalized()
	# halfway in, bend from where the joint already is, so nothing snaps
	pole = (pb - pa).normalized().lerp(pole.normalized(), w)
	var bend := pole - line * pole.dot(line)
	if bend.length() < 0.001:
		return
	var ca := clampf((la * la + d * d - lb * lb) / (2.0 * la * d), -1.0, 1.0)
	var joint := pa + line * ca * la + bend.normalized() * sqrt(1.0 - ca * ca) * la
	_point(sk, a, pb - pa, joint - pa)
	var pb2 := sk.get_bone_global_pose(b).origin
	_point(sk, b, sk.get_bone_global_pose(c).origin - pb2, pa + line * d - pb2)

func _point(sk: Skeleton3D, bone: int, from: Vector3, to: Vector3) -> void:
	from = from.normalized()
	to = to.normalized()
	if from.dot(to) < -0.999 or from.dot(to) > 0.99999:
		return
	var p := sk.get_bone_global_pose(bone)
	sk.set_bone_global_pose(bone, Transform3D(Basis(Quaternion(from, to)) * p.basis, p.origin))
