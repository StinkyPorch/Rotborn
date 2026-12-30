extends SkeletonModifier3D
## (Loaded by path: const BLOWS := preload("res://hero_blows.gd"); put on by hero_life.gd)
## What the hands do in a fight, over the clips and hero_motion.gd (2026-12-30). The damage falls the moment a blow
## starts, so the weapon has to be up before it and through the enemy right after:
##  - the claymore goes round with the whole trunk, from one side to the other and back, both hands on it;
##    Whirlwind really turns him round and round;
##  - the hammer comes down within a twentieth of a second, rests on the ground and is lifted for the next;
##  - the scythe is held out flat while Reaper turns;
##  - the Spore Witch leads her orbs at whoever is nearest (she stood with her arms down), and throws both arms up in Bloom;
##  - both of them hold on to what carries them in a glide.
## Weapons are lifted when somebody comes near. Same for you and for other players' heroes.

const Crowd := preload("res://crowd.gd")
const NEAR := 2.2          # metres beyond the weapon's reach: up it goes
const STAY := 0.35         # seconds a pose is kept after the last blow
const TURN := 0.34         # seconds for one turn of the Whirlwind
const BLOOM := 0.75
# Hands from their shoulder in arm's lengths (ahead, up, outward), after the trunk has turned; the weapon (ahead, up, right)
const READY := [Vector3(0.30, 0.10, 0.72), Vector3(-0.45, 0.70, 0.55)]
const THROUGH := [Vector3(0.88, -0.12, 0.02), Vector3(1.0, 0.02, 0.0)]
const PAST := [Vector3(0.84, -0.22, -0.30), Vector3(0.30, -0.10, -0.95)]
const UP_LEFT := [Vector3(0.80, 0.12, -0.30), Vector3(-0.10, 0.75, -0.65)]
const OUT_RIGHT := [Vector3(0.52, -0.24, 0.66), Vector3(0.25, -0.10, 0.96)]
const LIFTED := [Vector3(0.10, 0.70, 0.42), Vector3(-0.45, 0.85, 0.10)]
const DOWN := [Vector3(0.74, -0.50, 0.10), Vector3(0.78, -0.72, -0.05)]
const LOW := [Vector3(0.62, -0.42, 0.22), Vector3(0.80, 0.45, 0.10)]

var model: Node3D
var _heavy = null
var _on := 0.0             # how much of all this
var _arms := 0.0           # the witch's
var _side := 1.0           # which way the last cut went: 1 from right to left
var _spin := 0.0           # Whirlwind: how far round
var _spin_w := 0.0
var _look_t := 0.0
var _foe := Vector3.INF
var _foe_at := Vector3.ZERO   # the same, gliding
var _bloom := 9.0
var _t := 0.0
var _hang := 0.0

func _ready() -> void:
	for c in get_parent().get_children():
		if c != self and c.has_method("_barrel"):
			_heavy = c

## A blow lands now
func blow() -> void:
	_side = -_side

func bloom() -> void:
	_bloom = 0.0

func whirling() -> bool:
	var h = model.motion.host
	return model.weapon == "cleave" and h != null and is_instance_valid(h) and h.ability_time > 0.0

func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	_t += delta
	_bloom += delta
	var mo = model.motion
	var h = mo.host
	_look_t -= delta
	if _look_t <= 0.0 and h != null and is_instance_valid(h):   # (nobody in the menus)
		_look_t = 0.15
		_foe = Vector3.INF
		var best := INF
		for e in Crowd.near(h.get_tree(), h.global_position, h.attack_range * h._area() + NEAR):
			var d: float = e.global_position.distance_squared_to(h.global_position)
			if d < best:
				best = d
				_foe = e.global_position + Vector3(0, e.center_y, 0)
		if _foe != Vector3.INF and _arms <= 0.0:
			_foe_at = _foe
	if _foe != Vector3.INF:
		_foe_at = _foe_at.lerp(_foe, 1.0 - exp(-9.0 * delta))
	var st: String = model._state
	var free: bool = st in ["idle", "run", "jump"]
	var busy: bool = free and (_foe != Vector3.INF or mo._shot < mo._shot_len + STAY)
	if model.weapon == "orbs":
		_arms = move_toward(_arms, 1.0 if free and _foe != Vector3.INF else 0.0, delta * 4.5)
	else:
		_on = move_toward(_on, 1.0 if busy else 0.0, delta * (22.0 if mo._shot < 0.1 else 5.0))
	_hang = move_toward(_hang, 1.0 if st == "float" else 0.0, delta * 5.0)
	if whirling() and st != "dead":
		_spin += delta * TAU / TURN
		_spin_w = move_toward(_spin_w, 1.0, delta * 9.0)
	elif _spin > 0.0:   # round to the front again, slower and slower
		var left := TAU - fmod(_spin, TAU)
		_spin += maxf(1.5, left * 7.0) * delta
		if left < 1.5 * delta * 1.5:
			_spin = 0.0
		_spin_w = move_toward(_spin_w, 0.0, delta * 3.0)
	else:
		_spin_w = move_toward(_spin_w, 0.0, delta * 3.0)

func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null or model == null or model.motion == null or model._state == "dead":
		return
	var mo = model.motion
	var inv := sk.global_basis.orthonormalized().inverse()
	var up := (inv * Vector3.UP).normalized()
	var fwd: Vector3 = (inv * mo._facing()).normalized()
	match model.weapon:
		"cleave": _cleave(sk, mo, up, fwd)
		"slam": _slam(sk, mo, up, fwd)
		"spin": _scythe(sk, mo, up, fwd)
		"orbs": _lead(sk, mo, up, fwd)
	if _hang > 0.01 and model.weapon in ["orbs", "stars"]:
		_float(sk, mo, up, fwd, smoothstep(0.0, 1.0, _hang))

func _turn(sk: Skeleton3D, mo, up: Vector3, a: float) -> void:
	for s in [["spine_01", 0.4], ["spine_02", 0.35], ["spine_03", 0.25]]:
		mo._yaw(sk, mo._b[s[0]], up, a * s[1])
	mo._yaw(sk, mo._b["Head"], up, -a * 0.8)

func _root_turn(sk: Skeleton3D, mo, up: Vector3, a: float) -> void:
	var root: Transform3D = sk.get_bone_global_pose(mo._b["root"])
	var q := Basis(up, a)
	var mid := sk.get_bone_global_pose(mo._b["pelvis"]).origin
	mid -= up * mid.dot(up)
	sk.set_bone_global_pose(mo._b["root"], Transform3D(q * root.basis, mid + q * (root.origin - mid)))

static func _mix(a: Array, b: Array, k: float) -> Array:
	return [(a[0] as Vector3).lerp(b[0], k), (a[1] as Vector3).normalized().slerp((b[1] as Vector3).normalized(), k)]

## The right hand and what it holds, `both`: the left one takes hold below it
func _hold(sk: Skeleton3D, mo, up: Vector3, f: Vector3, pose: Array, w: float, both: float) -> void:
	var left := up.cross(f).normalized()
	mo._reach(sk, "r", up, f, -left, pose[0], w)
	var d: Vector3 = pose[1]
	var way := (f * d.x + up * d.y - left * d.z).normalized()
	mo._hand(sk, way, w)
	if _heavy != null:   # round the belly, not through it
		var body: Transform3D = sk.get_bone_global_pose(mo._b["spine_02"]) * sk.get_bone_global_rest(mo._b["spine_02"]).affine_inverse()
		_heavy._clear(sk, "r", body)
	mo._ease_wrist(sk, "r", w)
	if both > 0.01:
		var unit := 1.0 / maxf(sk.global_basis.get_scale().x, 0.0001)
		var hand := sk.get_bone_global_pose(mo._b["hand_r"])
		var grip: Vector3 = hand.origin - (hand.basis * mo.grip_y).normalized() * 0.16 * unit
		var sh := sk.get_bone_global_pose(mo._b["upperarm_l"]).origin
		var el := sk.get_bone_global_pose(mo._b["lowerarm_l"]).origin
		var arm := sh.distance_to(el) + el.distance_to(sk.get_bone_global_pose(mo._b["hand_l"]).origin)
		var there := 1.0 - smoothstep(1.0, 1.25, sh.distance_to(grip) / arm)   # (too far: that hand balances instead)
		mo._reach(sk, "l", up, f, left, Vector3(0.45, -0.35, 0.60), both * (1.0 - there))
		mo._limb(sk, mo._b["upperarm_l"], mo._b["lowerarm_l"], mo._b["hand_l"], grip, (left - up * 0.6).normalized(), both * there)
		if _heavy != null:
			var body: Transform3D = sk.get_bone_global_pose(mo._b["spine_02"]) * sk.get_bone_global_rest(mo._b["spine_02"]).affine_inverse()
			_heavy._clear(sk, "l", body)

func _cleave(sk: Skeleton3D, mo, up: Vector3, fwd: Vector3) -> void:
	if _spin_w > 0.01 or _spin > 0.0:
		var w := smoothstep(0.0, 1.0, _spin_w)
		mo._tip(sk, mo._b["spine_01"], up, fwd, 0.12 * w)
		var left := up.cross(fwd).normalized()
		_hold(sk, mo, up, fwd, OUT_RIGHT, w, 0.0)
		mo._reach(sk, "l", up, fwd, left, Vector3(0.10, 0.05, 0.95), w)
		_root_turn(sk, mo, up, -_spin)
		return
	if _on < 0.01:
		return
	var w := smoothstep(0.0, 1.0, _on)
	var s: float = mo._shot
	var t := clampf(s / mo._shot_len, 0.0, 1.0)
	var cut := smoothstep(-0.02, 0.11, s)                      # from one side to the other...
	var back := smoothstep(0.55, 0.97, t) if s < mo._shot_len else 1.0   # ...and up on that side for the next
	var from: Array = READY if _side > 0.0 else UP_LEFT
	var to: Array = PAST if _side > 0.0 else OUT_RIGHT
	var next: Array = UP_LEFT if _side > 0.0 else READY
	var pose: Array
	if back > 0.0:
		pose = _mix(to, next, back)
	else:
		pose = _mix(from, THROUGH, cut * 2.0) if cut < 0.5 else _mix(THROUGH, to, cut * 2.0 - 1.0)
	var a := lerpf(-0.62, 0.72, cut)                           # the trunk goes with it (to his left: positive)
	a = lerpf(a, 0.55, back) * _side
	_turn(sk, mo, up, a * w)
	mo._tip(sk, mo._b["spine_01"], up, fwd, 0.16 * sin(clampf(s / 0.30, 0.0, 1.0) * PI) * w)
	_hold(sk, mo, up, fwd.rotated(up, a * w), pose, w, w * (0.9 if back <= 0.0 else 0.9 - 0.5 * back))

func _slam(sk: Skeleton3D, mo, up: Vector3, fwd: Vector3) -> void:
	if _on < 0.01 or mo._slam < 0.5:   # (a leap has its own: hero_motion.gd _strike)
		return
	var w := smoothstep(0.0, 1.0, _on)
	var s: float = mo._shot
	var t := clampf(s / mo._shot_len, 0.0, 1.0)
	var hit := smoothstep(0.0, 0.055, s)
	var rise := smoothstep(0.34, 0.60, t)
	var lift := smoothstep(0.58, 0.97, t) if s < mo._shot_len else 1.0
	var pose := _mix(LIFTED, DOWN, hit)
	if lift > 0.0:
		pose = _mix(LOW, LIFTED, lift)
	elif rise > 0.0:
		pose = _mix(DOWN, LOW, rise)
	var bow := lerpf(lerpf(lerpf(-0.10, 0.34, hit), 0.10, rise), -0.10, lift)
	mo._tip(sk, mo._b["spine_01"], up, fwd, bow * w)
	var a := lerpf(lerpf(-0.22, 0.20, hit), -0.22, lift)
	_turn(sk, mo, up, a * w)
	_hold(sk, mo, up, fwd.rotated(up, a * w), pose, w, 0.0)

func _scythe(sk: Skeleton3D, mo, up: Vector3, fwd: Vector3) -> void:
	if mo._whirl < 0.0:
		return
	var k: float = mo._whirl
	var w := smoothstep(0.0, 0.12, k) * (1.0 - smoothstep(0.72, 1.0, k))
	# (her whole body is already turned: hers is the way the hips face)
	var f := fwd.rotated(up, -mo.whirled())
	mo._tip(sk, mo._b["spine_01"], up, f, 0.14 * w)
	_hold(sk, mo, up, f, OUT_RIGHT, w, 0.0)

## The nearer hand sends the orbs at whoever is near, the other leads them round
func _lead(sk: Skeleton3D, mo, up: Vector3, fwd: Vector3) -> void:
	var left := up.cross(fwd).normalized()
	var w := smoothstep(0.0, 1.0, _arms)
	if w > 0.01:
		var to := sk.global_transform.affine_inverse() * _foe_at - sk.get_bone_global_pose(mo._b["spine_03"]).origin
		var flat := (to - up * to.dot(up)).normalized()
		var a := fwd.signed_angle_to(flat, up)
		# she turns to look, as far as a trunk goes; beyond that the arm on that side points
		var turn := clampf(a, -0.9, 0.9)
		_turn(sk, mo, up, turn * 0.75 * w)
		mo._yaw(sk, mo._b["Head"], up, turn * 0.8 * w)
		var f := fwd.rotated(up, clampf(a, -1.5, 1.5))
		var tall := clampf(to.dot(up) / maxf((to - up * to.dot(up)).length(), 0.3), -0.4, 0.7)
		var o := _t * 4.2
		var near := "l" if a > 0.0 else "r"
		var far := "r" if near == "l" else "l"
		var out := left if near == "l" else -left
		mo._reach(sk, near, up, f, out, Vector3(0.88 + 0.06 * sin(o), 0.10 + tall * 0.7 + 0.12 * cos(o), 0.05 + 0.10 * sin(o)), w)
		mo._reach(sk, far, up, fwd.rotated(up, turn * 0.6), -out, Vector3(0.30 + 0.12 * cos(o), 0.10 + 0.14 * sin(o), 0.68), w)
	if _bloom < BLOOM:
		var b := smoothstep(0.0, 0.10, _bloom) * (1.0 - smoothstep(0.45, BLOOM, _bloom))
		var lift := smoothstep(0.02, 0.20, _bloom)
		for s in ["l", "r"]:
			mo._reach(sk, s, up, fwd, left if s == "l" else -left, Vector3(0.45, -0.45, 0.30).lerp(Vector3(0.10, 0.80, 0.55), lift), b)
		mo._tip(sk, mo._b["spine_02"], up, fwd, lerpf(0.20, -0.22, lift) * b)
		mo._tip(sk, mo._b["Head"], up, fwd, -0.20 * lift * b)

## Under the cap, or on the stars: legs trailing, toes down
func _float(sk: Skeleton3D, mo, up: Vector3, fwd: Vector3, w: float) -> void:
	var left := up.cross(fwd).normalized()
	var sway := sin(_t * 2.6)
	for s in ["l", "r"]:
		var out := left if s == "l" else -left
		var hip := sk.get_bone_global_pose(mo._b["thigh_" + s]).origin
		var knee := sk.get_bone_global_pose(mo._b["calf_" + s]).origin
		var length := hip.distance_to(knee) + knee.distance_to(sk.get_bone_global_pose(mo._b["foot_" + s]).origin)
		var to := Vector3(-0.30 + 0.05 * sway, -0.90, 0.06) if s == "l" else Vector3(-0.08 - 0.05 * sway, -0.76, 0.08)
		mo._limb(sk, mo._b["thigh_" + s], mo._b["calf_" + s], mo._b["foot_" + s], hip + (fwd * to.x + up * to.y + out * to.z) * length, fwd + out * 0.15, w)
		if model.weapon == "orbs":
			mo._reach(sk, s, up, fwd, out, Vector3(0.12, 0.84, 0.30 + 0.04 * sway), w)
		elif s == "l":
			mo._reach(sk, s, up, fwd, out, Vector3(0.05, 0.12 + 0.10 * sway, 0.92), w)
