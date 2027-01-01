extends SkeletonModifier3D
## (Loaded by path: const BLOWS := preload("res://hero_blows.gd"); put on by hero_life.gd)
## What the hands do in a fight, over the clips and hero_motion.gd (2026-12-30). The damage falls the moment a blow
## starts, so the weapon has to be up before it and through the enemy right after:
##  - the claymore goes round with the whole trunk, from one side to the other and back, in one hand;
##    Whirlwind really turns him round and round;
##  - the hammer comes down within a twentieth of a second, rests on the ground and is lifted for the next;
##  - the scythe stands beside Reaper, goes ahead of her at a run, and lies flat in both hands, the blade leading,
##    while she turns (2027-01-01: it lay across her, went through her head in a jump and had its blade any way round);
##  - the Spore Witch leads her orbs at whoever is nearest (she stood with her arms down), and throws both arms up in Bloom;
##  - both of them hold on to what carries them in a glide.
## Weapons are lifted when somebody comes near. Same for you and for other players' heroes.

const Crowd := preload("res://crowd.gd")
const NEAR := 2.2          # metres beyond the weapon's reach: up it goes
const STAY := 0.35         # seconds a pose is kept after the last blow
const TURN := 0.34         # seconds for one turn of the Whirlwind
const BLOOM := 0.75
# Hands from their shoulder in arm's lengths (ahead, up, outward), after the trunk has turned; the weapon (ahead, up, right)
# (2027-01-01: the claymore is swung with one hand and the whole trunk. With both on the handle his shoulder plates folded
# into his chest: a man this wide can't bring them together. The sword arm never goes far across him.)
const READY := [Vector3(0.30, 0.16, 0.72), Vector3(-0.35, 0.85, 0.40)]
const THROUGH := [Vector3(0.90, -0.05, 0.16), Vector3(0.90, 0.05, 0.35)]
const PAST := [Vector3(0.80, -0.26, -0.10), Vector3(0.85, -0.20, -0.50)]
const UP_LEFT := [Vector3(0.74, 0.10, -0.08), Vector3(0.05, 0.85, -0.50)]
const THROUGH_2 := [Vector3(0.90, 0.02, 0.18), Vector3(0.90, 0.25, -0.10)]
const PAST_2 := [Vector3(0.52, -0.28, 0.70), Vector3(0.70, -0.20, 0.68)]
const OVER := [Vector3(0.80, 0.0, 0.0), Vector3(0.55, 0.80, -0.20)]   # between two cuts the blade goes up and over, never along the arm
const OVER_2 := [Vector3(0.52, 0.04, 0.62), Vector3(0.35, 0.90, 0.45)]
# The free arm, a weight on the other side: back when the trunk turns to his left, forward when it turns away
const FREE_BACK := Vector3(-0.12, -0.74, 0.46)
const FREE_AHEAD := Vector3(0.44, -0.62, 0.34)
const OUT_RIGHT := [Vector3(0.52, -0.24, 0.66), Vector3(0.25, -0.10, 0.96)]
const ROUND := [Vector3(0.62, -0.10, 0.60), Vector3(0.0, -0.05, 1.0)]   # Whirlwind
const LIFTED := [Vector3(0.10, 0.70, 0.42), Vector3(-0.45, 0.85, 0.10)]
const DOWN := [Vector3(0.40, -0.74, 0.40), Vector3(0.88, -0.48, -0.02)]
const LOW := [Vector3(0.58, -0.42, 0.35), Vector3(0.80, 0.50, 0.05)]
const SIT := 0.15          # metres he goes down with the hammer

# The scythe: the right hand from its shoulder (ahead, up, outward), the pole and the blade (the same), how far the
# hand is up the pole (metres; -1: so far that its foot stands on the ground)
const SCYTHE := {
	"idle": [Vector3(0.48, -0.36, 0.56), Vector3(0.02, 1.0, 0.05), Vector3(0.42, 0.0, 0.90), -1.0],
	"run": [Vector3(0.22, -0.74, 0.46), Vector3(0.88, 0.44, -0.04), Vector3(0.25, -0.70, 0.62), 0.0],
	"jump": [Vector3(0.20, -0.40, 0.74), Vector3(0.45, 0.80, 0.18), Vector3(0.25, -0.20, 0.95), 0.0],
	"cut": [Vector3(0.66, -0.30, 0.02), Vector3(0.34, 0.04, -0.94), Vector3(0.94, -0.10, 0.34), 0.0]}
const FOOT := 0.56         # metres from the hand down to the foot of the pole
const SECOND := 0.34       # ...and up to the other hand

var model: Node3D
var _heavy = null
var _on := 0.0             # how much of all this
var _rest := 0.0           # the fight is over: the claymore goes back to his right side before the arms come down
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
var _way := Vector3.ZERO   # the scythe: how much of running, of a jump, of a cut
var _tool_at = null
var _tool_held: Array = []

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
		_rest = move_toward(_rest, 0.0 if busy else 1.0, delta * (9.0 if busy else 5.0))
		if busy or _rest > 0.99 or model.weapon != "cleave" or _side < 0.0:
			_on = move_toward(_on, 1.0 if busy else 0.0, delta * (22.0 if mo._shot < 0.1 else 5.0))
	if model.weapon == "spin":
		_way.x = move_toward(_way.x, 1.0 if st in ["run", "step", "charge"] else 0.0, delta * 6.0)
		_way.y = move_toward(_way.y, 1.0 if st in ["jump", "leap", "hook", "float", "roll", "slide"] else 0.0, delta * 7.0)
		_way.z = move_toward(_way.z, 1.0 if st == "vault" or mo._whirl >= 0.0 or (busy and st != "run") else 0.0, delta * (22.0 if mo._whirl >= 0.0 else 5.0))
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
	if sk == null or model == null or model.motion == null:
		return
	if model._state == "dead":
		if model.weapon == "spin":
			_scythe(sk, model.motion, Vector3.ZERO, Vector3.ZERO, true)
			_fist(sk, "r", 1.0)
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
	if model.weapon in ["spin", "stars"]:   # (the jump and the casts open the hand, pole and wand or not)
		_fist(sk, "r", 1.0)
		if model.weapon == "spin":
			_fist(sk, "l", smoothstep(0.3, 1.0, _way.z))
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

## The right hand and what it holds
func _hold(sk: Skeleton3D, mo, up: Vector3, f: Vector3, pose: Array, w: float) -> void:
	var left := up.cross(f).normalized()
	mo._reach(sk, "r", up, f, -left, pose[0], w)
	var d: Vector3 = pose[1]
	var way := (f * d.x + up * d.y - left * d.z).normalized()
	mo._hand(sk, way, w)
	if _heavy != null:   # round the belly, not through it
		mo._wrist(sk, w)
		var body: Transform3D = sk.get_bone_global_pose(mo._b["spine_02"]) * sk.get_bone_global_rest(mo._b["spine_02"]).affine_inverse()
		_heavy._clear(sk, "r", body)
	mo._ease_wrist(sk, "r", w)

func _cleave(sk: Skeleton3D, mo, up: Vector3, fwd: Vector3) -> void:
	if _spin_w > 0.01 or _spin > 0.0:
		var w := smoothstep(0.0, 1.0, _spin_w)
		mo._tip(sk, mo._b["spine_01"], up, fwd, 0.12 * w)
		var left := up.cross(fwd).normalized()
		_hold(sk, mo, up, fwd, ROUND, w)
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
	var mid: Array = THROUGH if _side > 0.0 else THROUGH_2
	var to: Array = PAST if _side > 0.0 else PAST_2
	var next: Array = UP_LEFT if _side > 0.0 else READY
	var pose: Array
	if back > 0.0:
		var over: Array = OVER if _side > 0.0 else OVER_2
		pose = _mix(to, over, back * 2.0) if back < 0.5 else _mix(over, next, back * 2.0 - 1.0)
		if _rest > 0.0 and _side > 0.0:
			pose = _mix(pose, READY, smoothstep(0.0, 1.0, _rest))
	else:
		pose = _mix(from, mid, cut * 2.0) if cut < 0.5 else _mix(mid, to, cut * 2.0 - 1.0)
	var a := lerpf(-0.62, 0.72, cut)                           # the trunk goes with it (to his left: positive)
	a = lerpf(a, 0.55 * (1.0 - _rest), back) * _side
	_turn(sk, mo, up, a * w)
	mo._tip(sk, mo._b["spine_01"], up, fwd, 0.16 * sin(clampf(s / 0.30, 0.0, 1.0) * PI) * w)
	var f := fwd.rotated(up, a * w)
	mo._reach(sk, "l", up, f, up.cross(f).normalized(), FREE_AHEAD.lerp(FREE_BACK, clampf(a / 1.3 + 0.5, 0.0, 1.0)), w)
	_hold(sk, mo, up, f, pose, w)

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
	_sit(sk, mo, up, fwd, SIT * lerpf(hit * (1.0 - rise * 0.5), 0.0, lift) * w)
	_hold(sk, mo, up, fwd.rotated(up, a * w), pose, w)

## Down in the knees, the feet where they are
func _sit(sk: Skeleton3D, mo, up: Vector3, fwd: Vector3, by: float) -> void:
	if by < 0.004:
		return
	var feet := [sk.get_bone_global_pose(mo._b["foot_l"]), sk.get_bone_global_pose(mo._b["foot_r"])]
	var pv := sk.get_bone_global_pose(mo._b["pelvis"])
	pv.origin -= up * by / maxf(sk.global_basis.get_scale().x, 0.0001)
	sk.set_bone_global_pose(mo._b["pelvis"], pv)
	var left := up.cross(fwd).normalized()
	for i in 2:
		var s: String = ["l", "r"][i]
		mo._limb(sk, mo._b["thigh_" + s], mo._b["calf_" + s], mo._b["foot_" + s], feet[i].origin, fwd + left * (0.35 if i == 0 else -0.35), 1.0)
		mo._keep(sk, mo._b["foot_" + s], feet[i].basis)

func _scythe(sk: Skeleton3D, mo, _up: Vector3, _fwd: Vector3, down := false) -> void:
	# (in a flip "up" is her own)
	var inv := sk.global_basis.orthonormalized().inverse()
	var up: Vector3 = (inv * model.global_basis.y).normalized()
	var f: Vector3 = (inv * model.global_basis.z).normalized()
	var cut := smoothstep(0.0, 1.0, _way.z)
	if mo._whirl >= 0.0:   # (her whole body is already turned: hers is the way the hips face)
		f = f.rotated(up, -mo.whirled())
		mo._tip(sk, mo._b["spine_01"], up, f, 0.14 * cut)
	var out := f.cross(up).normalized()
	var unit := 1.0 / maxf(sk.global_basis.get_scale().x, 0.0001)
	var run := smoothstep(0.0, 1.0, _way.x)
	var jump := smoothstep(0.0, 1.0, _way.y)
	var v := [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
	for i in 3:
		v[i] = (SCYTHE["idle"][i] as Vector3).lerp(SCYTHE["run"][i], run).lerp(SCYTHE["jump"][i], jump).lerp(SCYTHE["cut"][i], cut)
	# at a run the arm still swings a little
	var sh := sk.get_bone_global_pose(mo._b["upperarm_r"]).origin
	var h := sk.get_bone_global_pose(mo._b["hand_r"]).origin - sh
	v[0].x += clampf(h.dot(f) / maxf(h.length(), 0.0001), -0.5, 0.5) * 0.30 * run * (1.0 - jump) * (1.0 - cut)
	if not down:
		mo._reach(sk, "r", up, f, out, v[0], 1.0)
	var big := maxf(model.global_basis.get_scale().y, 0.01)   # (the menus show heroes in other sizes)
	if down:   # falling: it goes down with the hand, its foot never under the ground, and lies flat beside her
		var left := clampf(((sk.global_transform * sk.get_bone_global_pose(mo._b["hand_r"]).origin).y - model.global_position.y) / big - 0.05, 0.0, 0.8) / 0.8
		v[1] = Vector3(-sqrt(1.0 - left * left), left, 0.25 * (1.0 - left))
		v[2] = Vector3(0.0, 0.03, 1.0)
	var pole: Vector3 = (f * v[1].x + up * v[1].y + out * v[1].z).normalized()
	var blade: Vector3 = f * v[2].x + up * v[2].y + out * v[2].z
	blade = (blade - pole * blade.dot(pole)).normalized()
	var hand := sk.get_bone_global_pose(mo._b["hand_r"])
	var sc := hand.basis.get_scale()
	var x: Vector3 = mo.tool_x
	var from := Basis(mo.grip_y, x, (mo.grip_y as Vector3).cross(x))
	hand.basis = (Basis(pole, blade, pole.cross(blade)) * from.inverse()).orthonormalized().scaled_local(sc)
	sk.set_bone_global_pose(mo._b["hand_r"], hand)
	mo._ease_wrist(sk, "r", 1.0)
	# the hand slides along the pole
	var high: float = ((sk.global_transform * hand.origin).y - model.global_position.y) / big
	var idle := clampf((high - 0.05) / maxf(pole.dot(up), 0.5) - FOOT, 0.0, 0.75)
	var slide := lerpf(lerpf(lerpf(idle, SCYTHE["run"][3], run), SCYTHE["jump"][3], jump), SCYTHE["cut"][3], cut)
	if down:
		slide = clampf((high - 0.05) / maxf(pole.dot(up), 0.05) - FOOT, 0.0, 0.3)
	_slide(mo, slide * big * unit / maxf(sc.x, 0.0001))
	# the other hand takes hold further up
	if cut > 0.01:
		hand = sk.get_bone_global_pose(mo._b["hand_r"])
		var grip: Vector3 = hand.origin + (pole * SECOND - blade * 0.03) * big * unit
		var sl := sk.get_bone_global_pose(mo._b["upperarm_l"]).origin
		var el := sk.get_bone_global_pose(mo._b["lowerarm_l"]).origin
		var half := sl.distance_to(el)
		var length := half + el.distance_to(sk.get_bone_global_pose(mo._b["hand_l"]).origin)
		var to := grip - sl
		mo._limb(sk, mo._b["upperarm_l"], mo._b["lowerarm_l"], mo._b["hand_l"], grip, mo._elbow(sk, "l", to / length, half / length, (-out - up * 0.6).normalized(), false), cut)

## Fingers round what the hand holds: closed as in the standing clip
var _grip := {"l": [], "r": []}
func _fist(sk: Skeleton3D, s: String, w: float) -> void:
	if w < 0.01:
		return
	if _grip[s].is_empty():
		_grip[s].append([-1, Quaternion()])
		var clip: Animation = model.player.get_animation("Idle") if model.player.has_animation("Idle") else null
		for t in clip.get_track_count() if clip != null else 0:
			var bone := String(clip.track_get_path(t).get_concatenated_subnames())
			if clip.track_get_type(t) == Animation.TYPE_ROTATION_3D and bone.ends_with("_" + s) and bone.get_slice("_", 0) in ["thumb", "index", "middle", "ring", "pinky"]:
				_grip[s].append([sk.find_bone(bone), clip.rotation_track_interpolate(t, 0.0)])
	for g in _grip[s]:
		if g[0] >= 0:
			sk.set_bone_pose_rotation(g[0], sk.get_bone_pose_rotation(g[0]).slerp(g[1], w))

func _slide(mo, by: float) -> void:
	if mo.tool == null or not is_instance_valid(mo.tool):
		return
	if _tool_at == null:
		_tool_at = mo.tool.transform
		_tool_held = model.held["r"].duplicate()
	var d: Vector3 = -(mo.grip_y as Vector3) * by
	mo.tool.transform = Transform3D((_tool_at as Transform3D).basis, (_tool_at as Transform3D).origin + d)
	for i in _tool_held.size():
		model.held["r"][i] = _tool_held[i] + d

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
			# (at the rim of her cap: they went up through it, 2027-01-01)
			var b: int = mo._b["Head"]
			var rim := sk.get_bone_global_pose(b) * (sk.get_bone_global_rest(b).affine_inverse() * Vector3(0.375 if s == "l" else -0.375, 1.665, 0.05))
			mo._limb(sk, mo._b["upperarm_" + s], mo._b["lowerarm_" + s], mo._b["hand_" + s], rim, (out - up * 0.4).normalized(), w)
		elif s == "l":
			mo._reach(sk, s, up, fwd, out, Vector3(0.05, 0.12 + 0.10 * sway, 0.92), w)
			mo._rest_hand(sk, s, 0.75 * w)
			mo._spare_wrist(sk, s, lerpf(PI, 0.18, w))
		else:   # (the wand arm too, when she isn't casting: in the clip the forearm hung from a lifted elbow)
			var k: float = w * (1.0 - smoothstep(0.0, 1.0, model.arm.weight)) if model.arm != null else w
			if k > 0.01:
				mo._reach(sk, s, up, fwd, out, Vector3(0.16, 0.16 - 0.10 * sway, 0.86), k)
				mo._hand(sk, (fwd * 0.35 + up * 0.75 + out * 0.55).normalized(), k)
				mo._wrist(sk, k)
				mo._ease_wrist(sk, "r", k)
