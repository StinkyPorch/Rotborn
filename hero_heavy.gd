extends SkeletonModifier3D
## (Loaded by path: const HEAVY := preload("res://hero_heavy.gd"))
## Sellsword and Bulwark are strongmen (2026-12-24, the user's pick of four): barrels of men. Their bodies are made
## that way (tools/blender/hero_sellsword.py, hero_bulwark.py); this adds how such a body carries itself: shorter
## legs, arms held out round the bulk, weight that goes over the foot that is down, and a sink into every step.
## (2026-12-27: there was a belly on a spring of its own. It wobbled like a balloon; the trunk is one solid piece now.)

const WHO := ["sellsword", "bulwark"]
const LEGS := 0.86         # leg length, 1 = as modelled
const DROP := 0.8         # how much of that the hips come down
const LYING := 0.09       # metres
const ARMS_OUT := 0.5      # radians, for an arm hanging down
const ARMS_SLIM := 0.26    # ...the Sellsword's: he looked stuffed with his arms that far out
const SHIELD_OUT := 0.75   # the shield is held in front of the belly
# The shield arm is carried, not swung (2026-12-26): the clips wave it about, and the shield with it. Which way
# the upper arm, the forearm and the shield's face point, as seen from the trunk (X left, Y up, Z ahead):
# at his side, and braced in front (Shield rush, Shield wall)
const CARRY := [Vector3(0.85, -0.47, 0.22), Vector3(-0.22, -0.22, 0.95), Vector3(0.90, 0.14, 0.42)]
const BRACE := [Vector3(0.72, -0.42, 0.55), Vector3(-0.50, 0.02, 0.86), Vector3(0.28, 0.12, 0.95)]
const CARRIED_IN := ["idle", "run", "jump", "charge", "leap"]
# the bulk that arms and weapons go round (rest pose, metres): middle and half sizes
const BULK_AT := Vector3(0, 1.17, 0.09)
const BULK := Vector3(0.42, 0.36, 0.39)
const SLIM_AT := Vector3(0, 1.14, 0.05)     # the Sellsword's (2026-12-31: with the other one his arms stood off him, and the
const SLIM := Vector3(0.32, 0.37, 0.29)     # left one never got to the claymore's handle)
const WADDLE := 0.42
const SINK := 0.03         # metres, how far the whole weight comes down on a landing foot

var model: Node3D
var _b := {}
var _roll := 0.0
var _sink := 0.0
var _carry := 1.0          # 0: the clip has the shield arm, 1: it is carried
var _brace := 0.0

static func has(id: String) -> bool:
	return id in WHO

static func feed(hm: HeroModel) -> void:
	var sk: Skeleton3D = hm.skeleton
	if sk.find_bone("spine_01") < 0:
		return
	for s in ["_l", "_r"]:
		sk.set_bone_pose_scale(sk.find_bone("thigh" + s), Vector3(1.0, LEGS, 1.0))
	var me = load("res://hero_heavy.gd").new()
	me.model = hm
	for n in ["pelvis", "spine_01", "spine_02", "spine_03", "neck_01", "foot_l", "foot_r", "upperarm_l", "lowerarm_l", "upperarm_r", "lowerarm_r", "hand_l", "hand_r"]:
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
		_sink = lerpf(_sink, SINK * (1.0 - smoothstep(0.05, 0.35, absf(lift))), 1.0 - exp(-14.0 * dt))
	else:
		_sink = lerpf(_sink, 0.0, 1.0 - exp(-8.0 * dt))
	_roll = lerpf(_roll, want, 1.0 - exp(-13.0 * dt))
	pv.origin -= up * _sink
	pv.origin -= side * _roll * 0.35
	pv.basis = Basis(fwd, _roll * 0.5) * pv.basis
	sk.set_bone_global_pose(_b["pelvis"], pv)
	_barrel(sk, Basis(fwd, _roll * 0.6))
	if model.motion != null and model._state != "dead":   # (the jump's open hands held nothing)
		model.motion._fist(sk, "r", 1.0)
		model.motion._fist(sk, "l", 1.0 if model.weapon == "slam" else 0.65)
	if model._state != "dead":
		if model.weapon == "slam":
			var host = model.motion.host if model.motion != null else null
			var wall: bool = model._state == "charge" or (host != null and is_instance_valid(host) and host.ability_time > 0.0)
			_brace = move_toward(_brace, 1.0 if wall else 0.0, dt * 7.0)
			_carry = move_toward(_carry, 1.0 if model._state in CARRIED_IN else 0.0, dt * 8.0)
		var body := sk.get_bone_global_pose(_b["spine_02"]) * sk.get_bone_global_rest(_b["spine_02"]).affine_inverse()   # from the rest pose to now
		for s in ["l", "r"]:
			_arm(sk, s, up, fwd, side, 1.0 if s == "l" else -1.0)
			if s == "l" and model.weapon == "slam" and _carry > 0.0:
				_hold_shield(sk)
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
	a.basis = Basis(fwd, (ARMS_OUT if model.weapon == "slam" else ARMS_SLIM) * k * clampf(-e.dot(up), 0.0, 1.0)) * a.basis
	if s == "l" and model.weapon == "slam":
		a.basis = Basis(side, -SHIELD_OUT) * a.basis
	sk.set_bone_global_pose(_b["upperarm_" + s], a)

## The shield arm keeps its place on the trunk, whatever the clip does
func _hold_shield(sk: Skeleton3D) -> void:
	var rest := sk.get_bone_global_rest(_b["spine_03"]).basis
	var trunk := sk.get_bone_global_pose(_b["spine_03"]).basis.orthonormalized() * rest.orthonormalized().inverse()
	var k := smoothstep(0.0, 1.0, _brace)
	var way := []
	for i in 3:
		way.append(((CARRY[i] as Vector3).lerp(BRACE[i], k)).normalized())
	var turn := Basis()
	for i in 2:   # each bone from its rest pose, so nothing twists along the way
		var bone: int = _b[["upperarm_l", "lowerarm_l"][i]]
		var next: int = _b[["lowerarm_l", "hand_l"][i]]
		var r := sk.get_bone_global_rest(bone)
		var along := turn * (sk.get_bone_global_rest(next).origin - r.origin).normalized()
		turn = Basis(Quaternion(along, way[i])) * turn
		_set_turn(sk, bone, trunk * turn * r.basis.orthonormalized())
	var face: Vector3 = way[2]
	var knuckles: Vector3 = (way[1] - face * face.dot(way[1])).normalized()
	var hand := Basis(knuckles, face.cross(knuckles), face)
	_set_turn(sk, _b["hand_l"], trunk * hand * (model.shield_hand as Basis).orthonormalized().inverse())

func _set_turn(sk: Skeleton3D, bone: int, to: Basis) -> void:
	var a := sk.get_bone_global_pose(bone)
	var size := a.basis.get_scale()
	var q := a.basis.get_rotation_quaternion().slerp(to.get_rotation_quaternion(), smoothstep(0.0, 1.0, _carry))
	sk.set_bone_global_pose(bone, Transform3D(Basis(q).scaled_local(size), a.origin))

## How far (and which way) a spot has to go to be out of the bulk, with r to spare. Rest pose, metres.
static func out_of_bulk(p: Vector3, r: float, slim := false) -> Vector3:
	var size := (SLIM if slim else BULK) + Vector3.ONE * r
	var q := (p - (SLIM_AT if slim else BULK_AT)) / size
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

## After the smoothing (hero_life.gd Settle), which eases every joint by itself: in the middle of a quick cut that bent
## a wrist to 90 degrees and put a forearm in his chest for a frame
func tidy(sk: Skeleton3D, mo, s: String) -> void:
	if model._state == "dead":
		return
	var b := sk.find_bone("spine_02")
	var body := sk.get_bone_global_pose(b) * sk.get_bone_global_rest(b).affine_inverse()
	_clear(sk, s, body)
	mo._spare_wrist(sk, s, 0.92)

## Turns a bone so that the deepest of the points comes out
func _push(sk: Skeleton3D, bone: int, pts: Array, body: Transform3D, inv: Transform3D) -> bool:
	var a := sk.get_bone_global_pose(bone)
	var deep := 0.004
	var from := Vector3.ZERO
	var to := Vector3.ZERO
	for p in pts:
		var o := out_of_bulk(inv * (p[0] as Vector3), p[1], model.weapon == "cleave")
		if o.length() > deep and (p[0] - a.origin).length() > 0.12:
			deep = o.length()
			from = p[0] - a.origin
			to = from + body.basis * o
	if from == Vector3.ZERO:
		return false
	a.basis = Basis(Quaternion(from.normalized(), to.normalized())) * a.basis
	sk.set_bone_global_pose(bone, a)
	return true
