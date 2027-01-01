extends SkeletonModifier3D
## Points a hero's weapon arm at what they're shooting (2026-12-22), on top of whatever the body
## is doing: Emily's wand tip leads to the target and flicks with every bolt. The clips alone
## swung the arm about while the bolts appeared beside her. Runs after the animation each frame.

const HOLD := 1.1        # seconds the arm stays up after a shot
const FLICK := 0.24      # the snap up after a bolt leaves
const RAISE := 14.0      # how fast the arm comes up (per second)

var target := Vector3.ZERO      # world position it points at
var up_arm := -1
var low_arm := -1
var hand := -1
var axis := Vector3.UP          # the weapon's long axis in the hand bone's space
var weight := 0.0
var _hold := 0.0
var _flick := 0.0
var _sky := 0.0                 # >0: raised to the sky (Starfall, Moon ward)

func setup(sk: Skeleton3D, hand_axis: Vector3) -> bool:
	up_arm = sk.find_bone("upperarm_r")
	low_arm = sk.find_bone("lowerarm_r")
	hand = sk.find_bone("hand_r")
	axis = hand_axis.normalized()
	return up_arm >= 0 and low_arm >= 0 and hand >= 0

func aim_at(at: Vector3) -> void:
	target = at
	_hold = HOLD

func flick() -> void:
	_flick = FLICK

func raise_up(secs: float) -> void:
	_sky = secs
	_hold = maxf(_hold, secs)

func ready_to_shoot() -> bool:
	return weight > 0.75

func _process(delta: float) -> void:
	_hold -= delta
	_flick = maxf(0.0, _flick - delta)
	_sky = maxf(0.0, _sky - delta)
	weight = move_toward(weight, 1.0 if _hold > 0.0 else 0.0, delta * (RAISE if _hold > 0.0 else 4.0))

func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null or up_arm < 0 or weight <= 0.001:
		return
	var w := smoothstep(0.0, 1.0, weight)
	var inv := sk.global_transform.affine_inverse()
	var shoulder := sk.get_bone_global_pose(up_arm).origin
	var up := (inv.basis * Vector3.UP).normalized()
	var aim := (inv * target - shoulder).normalized()
	# her front: across the shoulders, so she never bends the arm back through herself
	var right := (shoulder - sk.get_bone_global_pose(sk.get_bone_parent(up_arm)).origin)
	right = (right - up * right.dot(up)).normalized()
	var front := up.cross(right)
	if front.dot(sk.global_basis.inverse() * get_parent().get_parent().global_basis.z) < 0.0:
		front = -front
	if aim.dot(front) < 0.15:
		aim = (aim + front * (0.15 - aim.dot(front)) * 1.6).normalized()
	if _sky > 0.0:
		aim = (up * 1.6 + front * 0.5 + right * 0.9).normalized()   # (clear of the brim of her hat)
	var k := _flick / FLICK
	var snap := sin(k * PI) * 0.55 if _flick > 0.0 else 0.0   # up and back down
	var side := aim.cross(up)
	side = side.normalized() if side.length() > 0.05 else right
	var wand := aim.rotated(side, snap)
	_turn(sk, up_arm, low_arm, (aim * 0.85 - up * 0.55 + right * 0.15).normalized(), w)
	_fold(sk, (aim + up * 0.45).normalized(), w)
	_turn(sk, low_arm, hand, (aim + up * 0.45).normalized().rotated(side, snap * 0.35), w)
	var pose := sk.get_bone_global_pose(hand)
	var now := (pose.basis.orthonormalized() * axis).normalized()
	_spin(sk, hand, pose, now, wand, w)

func _turn(sk: Skeleton3D, bone: int, child: int, to: Vector3, w: float) -> void:
	var pose := sk.get_bone_global_pose(bone)
	_spin(sk, bone, pose, (sk.get_bone_global_pose(child).origin - pose.origin).normalized(), to, w)

## The elbow folds about the arm's own X, as elbows do: the upper arm rolls to suit where the forearm goes
## (2026-12-29: at a run it kept the roll of the swinging arm and bent sideways)
func _fold(sk: Skeleton3D, fore: Vector3, w: float) -> void:
	var p := sk.get_bone_global_pose(up_arm)
	var limb := (sk.get_bone_global_pose(low_arm).origin - p.origin).normalized()
	var hinge := p.basis.x - limb * p.basis.x.dot(limb)
	var fold := limb.cross(fore)
	if hinge.length() < 0.0001 * p.basis.x.length() or fold.length() < 0.02:
		return
	p.basis = Basis(limb, hinge.signed_angle_to(fold, limb) * w) * p.basis
	sk.set_bone_global_pose(up_arm, p)

func _spin(sk: Skeleton3D, bone: int, pose: Transform3D, from: Vector3, to: Vector3, w: float) -> void:
	if from.dot(to) < -0.999:
		return
	var q := Quaternion.IDENTITY.slerp(Quaternion(from, to), w)
	sk.set_bone_global_pose(bone, Transform3D(Basis(q) * pose.basis, pose.origin))
