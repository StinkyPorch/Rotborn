extends SkeletonModifier3D
## (Loaded by path: const HEAVY := preload("res://hero_heavy.gd"))
## Sellsword and Bulwark are strongmen (2026-12-24, the user's pick of four): a great round belly, arms and
## chest like barrels, a small head and thin legs. Their bodies are the ordinary ones rounded out by
## tools/bake_heavy.gd (models/heroes/heavy); this adds what a bake can't: shorter legs, arms held out
## round the bulk, a waddle, and a belly that comes along a little late.

const DIR := "res://models/heroes/heavy/"
const WHO := ["sellsword", "bulwark"]
const BELLY_AT := Vector3(0, 1.13, 0.15)   # the extra bone the belly hangs on, in the body's rest pose
const LEGS := 0.86         # leg length, 1 = as modelled
const DROP := 0.8         # how much of that the hips come down
const LYING := 0.09       # metres
const ARMS_OUT := 0.5      # radians, for an arm hanging down
const SHIELD_OUT := 0.75   # the shield is held in front of the belly
# the bulk that arms and weapons go round (rest pose, metres): middle and half sizes
const BULK_AT := Vector3(0, 1.17, 0.09)
const BULK := Vector3(0.42, 0.36, 0.39)
const WADDLE := 0.6
const WOBBLE := 0.6
const WOBBLE_MAX := 0.085  # metres

var model: Node3D
var _b := {}
var _at := Vector3.INF     # where the belly is in the world, and where it should be
var _last := Vector3.INF
var _vel := Vector3.ZERO
var _drift := Vector3.ZERO
var _roll := 0.0

static func has(id: String) -> bool:
	return id in WHO and ResourceLoader.exists(DIR + id + ".res")

## Swaps the hero's body for the rounded one and hangs the belly on its bone
static func feed(hm: HeroModel) -> void:
	var sk: Skeleton3D = hm.skeleton
	var par := sk.find_bone("spine_01")
	if par < 0 or hm._outfit_meshes.is_empty():
		return
	var mi: MeshInstance3D = hm._outfit_meshes[0]
	var belly := sk.add_bone("belly")
	sk.set_bone_parent(belly, par)
	var at := Transform3D(Basis(), BELLY_AT)
	sk.set_bone_rest(belly, sk.get_bone_global_rest(par).affine_inverse() * at)
	sk.reset_bone_pose(belly)
	var skin: Skin = mi.skin.duplicate()
	skin.add_named_bind("belly", at.affine_inverse())
	mi.mesh = load(DIR + hm.look_id + ".res")
	mi.skin = skin
	for s in ["_l", "_r"]:
		sk.set_bone_pose_scale(sk.find_bone("thigh" + s), Vector3(1.0, LEGS, 1.0))
	var me = load("res://hero_heavy.gd").new()
	me.model = hm
	for n in ["pelvis", "spine_01", "spine_02", "spine_03", "neck_01", "belly", "foot_l", "foot_r", "upperarm_l", "lowerarm_l", "upperarm_r", "lowerarm_r", "hand_l", "hand_r"]:
		me._b[n] = sk.find_bone(n)
	sk.add_child(me)
	sk.move_child(me, 0)   # before hero_motion.gd and the aiming arm, which build on it

func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null or model == null:
		return
	var dt := clampf(get_process_delta_time(), 0.001, 0.05)
	var world := sk.get_global_transform_interpolated() if sk.is_inside_tree() else sk.transform
	var inv := world.basis.orthonormalized().inverse()
	var up := (inv * Vector3.UP).normalized()
	var par := model.get_parent() as Node3D
	var fwd: Vector3 = (inv * (par if par != null else model).global_basis.z).normalized()
	var side := up.cross(fwd).normalized()
	# shorter legs: the hips come down by as much, standing or lying
	var pv := sk.get_bone_global_pose(_b["pelvis"])
	var hip := pv.origin.dot(up)
	pv.origin -= up * hip * (1.0 - LEGS) * DROP
	pv.origin += up * LYING * smoothstep(0.55, 0.2, hip)   # (a back this round doesn't sink into the floor)
	# the waddle: over the foot that is down
	var want := 0.0
	if model._state == "run":
		var lift := (sk.get_bone_global_pose(_b["foot_l"]).origin - sk.get_bone_global_pose(_b["foot_r"]).origin).dot(up)
		want = clampf(lift * 0.55, -0.2, 0.2) * WADDLE
	_roll = lerpf(_roll, want, 1.0 - exp(-16.0 * dt))
	pv.origin -= side * _roll * 0.35
	pv.basis = Basis(fwd, _roll * 0.5) * pv.basis
	sk.set_bone_global_pose(_b["pelvis"], pv)
	_barrel(sk, Basis(fwd, _roll * 0.6))
	# the belly
	var home := sk.get_bone_global_pose(_b["spine_02"]) * (sk.get_bone_global_rest(_b["spine_02"]).affine_inverse() * sk.get_bone_global_rest(_b["belly"]))
	var goal := world * home.origin
	if _at == Vector3.INF or _at.distance_to(goal) > 1.5:   # just made, or a blink
		_at = goal
		_last = goal
		_vel = Vector3.ZERO
		_drift = Vector3.ZERO
	_drift = _drift.lerp((goal - _last) / dt, 1.0 - exp(-10.0 * dt))   # (a steady run doesn't leave it behind)
	_last = goal
	var steps := 1 + int(dt / 0.009)
	for i in steps:
		_vel += ((goal - _at) * 260.0 - (_vel - _drift) * 9.0) * (dt / steps)
		_at += _vel * (dt / steps)
	var off := ((_at - goal) * WOBBLE).limit_length(WOBBLE_MAX)
	home.origin += inv * off / maxf(world.basis.get_scale().x, 0.001)
	home.basis = Basis(side, -off.y * 2.2) * home.basis
	sk.set_bone_global_pose(_b["belly"], home)
	if model._state != "dead":
		var body := home * sk.get_bone_global_rest(_b["belly"]).affine_inverse()   # from the rest pose to now
		for s in ["l", "r"]:
			_arm(sk, s, up, fwd, side, 1.0 if s == "l" else -1.0)
			_clear(sk, s, body)

## A barrel doesn't fold in the middle: the trunk bends as one piece, from the hips. The neck and the arms
## keep where they point.
func _barrel(sk: Skeleton3D, tilt: Basis) -> void:
	var turn := {}
	for n in ["spine_01", "spine_03"]:
		turn[n] = (sk.get_bone_global_pose(_b[n]).basis.orthonormalized() * sk.get_bone_global_rest(_b[n]).basis.inverse()).get_rotation_quaternion()
	var keep := {}
	for n in ["neck_01", "upperarm_l", "upperarm_r"]:
		keep[n] = sk.get_bone_global_pose(_b[n]).basis
	for s in [["spine_01", 0.36], ["spine_02", 0.42], ["spine_03", 0.52]]:
		var p := sk.get_bone_global_pose(_b[s[0]])
		var size := p.basis.get_scale()
		var q: Quaternion = (turn["spine_01"] as Quaternion).slerp(turn["spine_03"], s[1])
		sk.set_bone_global_pose(_b[s[0]], Transform3D((tilt * Basis(q) * sk.get_bone_global_rest(_b[s[0]]).basis).orthonormalized().scaled_local(size), p.origin))
	for n in keep:
		sk.set_bone_global_pose(_b[n], Transform3D(tilt * keep[n], sk.get_bone_global_pose(_b[n]).origin))

func _arm(sk: Skeleton3D, s: String, up: Vector3, fwd: Vector3, side: Vector3, k: float) -> void:
	var a := sk.get_bone_global_pose(_b["upperarm_" + s])
	var e := (sk.get_bone_global_pose(_b["lowerarm_" + s]).origin - a.origin).normalized()
	a.basis = Basis(fwd, ARMS_OUT * k * clampf(-e.dot(up), 0.0, 1.0)) * a.basis
	if s == "l" and model.weapon == "slam":
		a.basis = Basis(side, -SHIELD_OUT) * a.basis
	sk.set_bone_global_pose(_b["upperarm_" + s], a)

## How far (and which way) a spot has to go to be out of the bulk, with r to spare. Rest pose, metres.
static func out_of_bulk(p: Vector3, r: float) -> Vector3:
	var size := BULK + Vector3.ONE * r
	var q := (p - BULK_AT) / size
	var h := 1.0 - q.y * q.y * q.y * q.y
	if h <= 0.0:
		return Vector3.ZERO
	var flat := Vector2(q.x, q.z)
	var l := flat.length()
	var rim := sqrt(h)
	if l >= rim:
		return Vector3.ZERO
	flat = flat / l if l > 0.01 else Vector2(0, 1)
	return Vector3(flat.x * size.x, 0, flat.y * size.z) * (rim - l)

## The arm, then what the hand holds, go round the belly and not through it
func _clear(sk: Skeleton3D, s: String, body: Transform3D) -> void:
	var inv := body.affine_inverse()
	var ua: int = _b["upperarm_" + s]
	var la: int = _b["lowerarm_" + s]
	var ha: int = _b["hand_" + s]
	var held: Array = model.held[s]
	var shield: bool = s == "l" and model.weapon == "slam"
	for i in 4:
		var hp := sk.get_bone_global_pose(ha)
		var el := sk.get_bone_global_pose(la).origin
		var pts := [[el, 0.08], [el.lerp(hp.origin, 0.5), 0.08], [hp.origin, 0.08]]
		if shield:
			for h in held:
				pts.append([hp * (h as Vector3), 0.03])
		if not _push(sk, ua, pts, body, inv):
			break
	if shield or held.is_empty():
		return
	for i in 4:
		var hp := sk.get_bone_global_pose(ha)
		var pts := []
		for k in held.size():
			pts.append([hp * (held[k] as Vector3), 0.14 if model.weapon == "slam" and k > 5 else 0.05])
		if not _push(sk, ha, pts, body, inv):
			break

## Turns a bone so that the deepest of the points comes out
func _push(sk: Skeleton3D, bone: int, pts: Array, body: Transform3D, inv: Transform3D) -> bool:
	var a := sk.get_bone_global_pose(bone)
	var deep := 0.004
	var from := Vector3.ZERO
	var to := Vector3.ZERO
	for p in pts:
		var o := out_of_bulk(inv * (p[0] as Vector3), p[1])
		if o.length() > deep and (p[0] - a.origin).length() > 0.12:
			deep = o.length()
			from = p[0] - a.origin
			to = from + body.basis * o
	if from == Vector3.ZERO:
		return false
	a.basis = Basis(Quaternion(from.normalized(), to.normalized())) * a.basis
	sk.set_bone_global_pose(bone, a)
	return true
