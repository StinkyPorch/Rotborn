extends SkeletonModifier3D
## (Loaded by path: const MOTION := preload("res://hero_motion.gd"))
## What the clips can't know, added on top of them every frame (2026-12-24):
##  - the legs go where the hero really goes (sideways or backwards while shooting), at the speed they
##    really go, with the shoulders still on the target;
##  - the body leans into starts, stops and turns, the knees give on a landing, a hit rocks them;
##  - in the air the legs push off, tuck and reach for the ground, whatever the height (2026-12-26: one
##    pose hung there); in a leap the two strongmen swing their weapon overhead and bring it down;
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
var _since_hit := 1.0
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
var _vy := 0.0                 # how fast it rises or falls
var _air := 0.0                # how much of the pose in the air
var _landed := false           # the leap is over, though its pose isn't yet
var _slam := 9.0               # seconds since a strongman's leap landed
var grip_y := Vector3.UP       # what the right hand holds points this way, in the hand's space
var bow_grip := Vector3.UP     # the bow's long axis and the way it shoots, in the hand's space
var bow_front := Vector3.FORWARD
var bow_at := Vector3.ZERO
var knife: Node3D              # Huntress's dagger: gone from her hand for a blink after a throw
var target := Vector3.INF      # what is shot at (world), INF: straight ahead
var _look := Vector2.ZERO      # how far up and to the left of straight ahead that is (radians)
var _aimed := 0
var _whip := false
var _aim_frame := -1
var _aim_age := 9.0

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
	_whip = model.weapon == "knives" and _bow > 0.9 and _shot > _shot_len * 0.85
	_shot = 0.0
	_shot_len = clampf(period, 0.12, 1.2)

## Where the next shot goes (world): the arms and the shoulders follow it, up and down too
func aim_at(at: Vector3) -> void:
	var now := Engine.get_process_frames()
	_aimed = _aimed + 1 if now == _aim_frame else 1
	_aim_frame = now
	_aim_age = 0.0
	if _aimed == 1:
		target = at
	elif model.weapon == "knives" and _aimed <= 3:   # (a joined screen is told of three knives, spread out: the middle)
		target = target.lerp(at, 1.0 / _aimed)

## They keep an eye on who the next one is for (player.gd)
func follow(at: Vector3) -> void:
	if target != Vector3.INF and Engine.get_process_frames() != _aim_frame:
		target = at
		_aim_age = 0.0

## Her arm is on its way from one throw into the next
func throwing() -> bool:
	return _whip and _shot < _shot_len

func whirl(period: float) -> void:
	_whirl_len = clampf(period * 0.7, 0.22, 0.45)
	_whirl = 0.0

## How far round (radians): fast out of the blow, for that is when it cuts
func whirled() -> float:
	return (1.0 - pow(1.0 - _whirl, 2.4)) * TAU if _whirl >= 0.0 else 0.0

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
	_vy = lerpf(_vy, v.y, 1.0 - exp(-16.0 * delta))
	if model._state == "leap" or model._state == "hook":
		if not _landed:
			_fall = minf(_fall, v.y)
			if _fall < -3.0 and v.y > -0.5:
				_landed = true
				if model._state == "leap" and model.weapon in ["cleave", "slam"]:
					_slam = 0.0
				_dip_v += 3.6
				_fall = 0.0
	elif model._state == "jump":
		_landed = false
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
		var k := clampf((_hp - hp) / 22.0, 0.35, 1.0)
		_since_hit = minf(_since_hit, 0.6)
		rock(back + back.cross(Vector3.UP) * randf_range(-0.8, 0.8), k * (1.35 if _since_hit > 0.25 else 0.5))   # (bitten from all sides: it doesn't flap about)
		_dip_v += k * 0.9 if _since_hit > 0.25 else 0.0
		_since_hit = 0.0
	_since_hit += delta
	_hp = hp
	if model._state != "leap" and model._state != "hook":
		_landed = false

func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	_dip_v += (-_dip * 170.0 - _dip_v * 19.0) * delta
	_dip = clampf(_dip + _dip_v * delta, -0.03, DIP_MAX)
	_rock_v += (-_rock * 190.0 - _rock_v * 17.0) * delta
	_rock = (_rock + _rock_v * delta).limit_length(0.42)
	_shot += delta
	_slam += delta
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
	_air = move_toward(_air, 1.0 if model._state in ["jump", "leap", "hook"] and not _landed else 0.0, delta * 8.0)
	_bow = move_toward(_bow, 1.0 if model.weapon in ["bow", "knives"] and _shot < maxf(0.9, _shot_len + 0.25) and model._state in ["run", "idle", "jump"] else 0.0, delta * (9.0 if _shot < 0.5 else 4.0))
	_aim_age += delta
	if _bow <= 0.0 and _aim_age > 0.5:
		target = Vector3.INF

func _process_modification() -> void:
	_nock = Vector3.INF
	_pose()
	if bow != null and get_skeleton() != null:
		_draw_string(get_skeleton(), 1.0 / maxf(get_skeleton().global_basis.get_scale().x, 0.0001))

func _pose() -> void:
	var sk := get_skeleton()
	if sk == null or model == null or model._state == "dead":
		if _arrow != null:
			_arrow.visible = false
		if knife != null:
			knife.visible = true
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
		var q := Basis(up, -whirled())
		var mid := sk.get_bone_global_pose(_b["pelvis"]).origin
		mid -= up * mid.dot(up)
		sk.set_bone_global_pose(_b["root"], Transform3D(q * root.basis, mid + q * (root.origin - mid)))
	if _air > 0.01:
		_fly(sk, up, fwd, smoothstep(0.0, 1.0, _air))
	if _slam < SLAM_TIME:
		_strike(sk, up, fwd)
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
		_tip(sk, _b["spine_01"], up, d, _rock.length() * 0.9)
		_tip(sk, _b["spine_03"], up, d, _rock.length() * 0.8)
		_tip(sk, _b["Head"], up, d, _rock.length() * -0.4)
	if bow != null and _bow < 0.999 and model._state in ["run", "idle", "jump", "hook", "leap", "roll"]:
		_carry(sk, up, fwd, 1.0 - smoothstep(0.0, 1.0, _bow))
	if knife != null:   # (thrown; the next one is in her hand as it goes back)
		knife.visible = _bow <= 0.0 or _shot_len < 0.3 or _shot > _shot_len * 0.45
	if _bow > 0.001 and model.weapon == "knives":
		_throw(sk, up, fwd, smoothstep(0.0, 1.0, _bow))
	elif _bow > 0.001:
		_draw_bow(sk, up, fwd, unit, smoothstep(0.0, 1.0, _bow))
	elif _arrow != null:
		_arrow.visible = false

# In the air. Where feet and hands go, from the hip and the shoulder, in lengths of the leg and the arm:
# (ahead, up, outward), for going up, the top, and coming down
const LEGS := {
	"jump": [[Vector3(0.40, -0.56, 0.05), Vector3(0.26, -0.56, 0.08), Vector3(0.20, -0.90, 0.10)], [Vector3(-0.36, -0.86, 0.04), Vector3(-0.22, -0.66, 0.06), Vector3(-0.14, -0.92, 0.10)]],
	"leap": [[Vector3(0.46, -0.44, 0.06), Vector3(0.36, -0.42, 0.10), Vector3(0.30, -0.88, 0.14)], [Vector3(-0.52, -0.78, 0.04), Vector3(0.02, -0.52, 0.10), Vector3(-0.10, -0.90, 0.14)]],
	"hook": [[Vector3(-0.45, -0.72, 0.05), Vector3(-0.45, -0.72, 0.05), Vector3(-0.30, -0.8, 0.05)], [Vector3(-0.20, -0.62, 0.05), Vector3(-0.20, -0.62, 0.05), Vector3(0.0, -0.8, 0.05)]]}
const ARMS := {
	"jump": [Vector3(0.10, 0.10, 0.80), Vector3(0.05, 0.05, 0.86), Vector3(0.05, 0.42, 0.78)],
	"leap": [Vector3(-0.62, -0.42, 0.40), Vector3(-0.40, 0.10, 0.75), Vector3(0.10, 0.50, 0.72)],
	"hook": [Vector3(0.70, 0.60, -0.05), Vector3(0.70, 0.60, -0.05), Vector3(0.70, 0.60, -0.05)],
	"over": [Vector3(-0.05, 0.82, 0.30), Vector3(0.0, 0.92, 0.15), Vector3(0.22, 0.88, 0.05)]}   # the strongmen's weapon
const BENDS := {"jump": [-0.06, 0.16, 0.10], "leap": [0.26, 0.20, 0.12], "hook": [0.1, 0.1, 0.1], "over": [-0.26, -0.18, 0.12]}   # forward
# How each of them flies: added to where the left and the right hand go in a jump
const JUMPS := {"delver": [Vector3(0.30, -0.30, -0.30), Vector3(0.0, 0.0, 0.0)], "huntress": [Vector3(-0.55, -0.25, -0.35), Vector3(-0.55, -0.25, -0.35)],
	"witch": [Vector3(0.10, 0.28, -0.10), Vector3(0.10, 0.28, -0.10)], "sellsword": [Vector3(0.20, -0.35, -0.12), Vector3(-0.25, -0.35, -0.15)],
	"emily": [Vector3(-0.10, 0.45, -0.15), Vector3(0.0, 0.0, 0.0)], "reaper": [Vector3(-0.35, -0.20, -0.10), Vector3(0.30, -0.35, -0.30)]}
const SLAM_TIME := 0.5

func _fly(sk: Skeleton3D, up: Vector3, fwd: Vector3, w: float) -> void:
	var left := up.cross(fwd).normalized()
	var way: String = model._state if LEGS.has(model._state) else "jump"
	var over: bool = way == "leap" and model.weapon in ["cleave", "slam"]
	var rise := smoothstep(1.0, 7.0, _vy)
	var fall := smoothstep(1.0, 9.0, -_vy)
	var top := 1.0 - rise - fall
	var bend: Array = BENDS["over" if over else way]
	_tip(sk, _b["spine_01"], up, fwd, (bend[0] * rise + bend[1] * top + bend[2] * fall) * w)
	for s in ["l", "r"]:
		var out := left if s == "l" else -left
		var hip := sk.get_bone_global_pose(_b["thigh_" + s]).origin
		var knee := sk.get_bone_global_pose(_b["calf_" + s]).origin
		var length := hip.distance_to(knee) + knee.distance_to(sk.get_bone_global_pose(_b["foot_" + s]).origin)
		var p: Array = LEGS[way][0 if s == "l" else 1]
		var to: Vector3 = p[0] * rise + p[1] * top + p[2] * fall
		_limb(sk, _b["thigh_" + s], _b["calf_" + s], _b["foot_" + s], hip + (fwd * to.x + up * to.y + out * to.z) * length, fwd + out * 0.15, w)
	var free := w * (smoothstep(0.55, 0.85, _shot / _shot_len) if _shot < _shot_len else 1.0)   # (a hero who shoots needs them)
	for s in ["l", "r"]:
		if (s == "r" and (model.arm != null or way == "hook")) or (s == "l" and model.weapon == "slam"):   # (Emily's wand arm, the arm with the bow, the shield)
			continue
		var h: Array = ARMS["over" if over else way]
		var mine: Vector3 = JUMPS.get(model.look_id, [Vector3.ZERO, Vector3.ZERO])[0 if s == "l" else 1] if way == "jump" else Vector3.ZERO
		_reach(sk, s, up, fwd, left if s == "l" else -left, h[0] * rise + h[1] * top + h[2] * fall + mine, w if over else free)
	if over:
		_hand(sk, (up * (0.55 + 0.4 * fall) - fwd * (0.85 - 0.6 * fall)).normalized(), w)
		_ease_wrist(sk, "r", w)

## Down comes the weapon, the whole man behind it
func _strike(sk: Skeleton3D, up: Vector3, fwd: Vector3) -> void:
	var left := up.cross(fwd).normalized()
	var w := 1.0 - smoothstep(0.26, SLAM_TIME, _slam)
	var k := smoothstep(0.0, 0.09, _slam)
	_tip(sk, _b["spine_01"], up, fwd, lerpf(0.05, 0.62, k) * w)
	_reach(sk, "r", up, fwd, -left, Vector3(0.22, 0.88, 0.05).lerp(Vector3(0.66, -0.55, 0.0), k), w)
	if model.weapon != "slam":
		_reach(sk, "l", up, fwd, left, Vector3(0.22, 0.88, 0.05).lerp(Vector3(0.66, -0.50, -0.1), k), w)
	_hand(sk, (up * lerpf(0.95, -0.22, k) + fwd * lerpf(-0.25, 0.95, k)).normalized(), w)
	_ease_wrist(sk, "r", w)

## A hand goes to a spot given from its shoulder
func _reach(sk: Skeleton3D, s: String, up: Vector3, fwd: Vector3, out: Vector3, to: Vector3, w: float, pole := Vector3.ZERO) -> void:
	if w < 0.01:
		return
	var a := sk.get_bone_global_pose(_b["upperarm_" + s]).origin
	var e := sk.get_bone_global_pose(_b["lowerarm_" + s]).origin
	var length := a.distance_to(e) + e.distance_to(sk.get_bone_global_pose(_b["hand_" + s]).origin)
	_limb(sk, _b["upperarm_" + s], _b["lowerarm_" + s], _b["hand_" + s], a + (fwd * to.x + up * to.y + out * to.z) * length, out - up * 0.5 - fwd * 0.3 if pole == Vector3.ZERO else pole, w)

## What the right hand holds points along `dir`
func _hand(sk: Skeleton3D, dir: Vector3, w: float) -> void:
	var p := sk.get_bone_global_pose(_b["hand_r"])
	var now := (p.basis * grip_y).normalized()
	if now.dot(dir) < -0.999 or now.dot(dir) > 0.9999:
		return
	p.basis = Basis(Quaternion().slerp(Quaternion(now, dir), w)) * p.basis
	sk.set_bone_global_pose(_b["hand_r"], p)

## The way to the target from the chest, no further round than the body can turn. The chest bends with it.
func _aim(sk: Skeleton3D, up: Vector3, fwd: Vector3, w: float) -> Vector3:
	var want := Vector2.ZERO
	if target != Vector3.INF:
		var to := sk.global_transform.affine_inverse() * target - sk.get_bone_global_pose(_b["upperarm_r"]).origin
		var flat := to - up * to.dot(up)
		want.x = clampf(atan2(to.dot(up), flat.length()), -0.75, 0.95)
		if flat.length() > 0.3 * absf(to.dot(up)):
			want.y = fwd.signed_angle_to(flat, up)
			if absf(want.y) > 1.4:   # (he has run past it)
				want = Vector2.ZERO
			want.y = clampf(want.y, -0.6, 0.6)
		if _aim_age > 0.4:   # nobody there any more
			want = Vector2.ZERO
	_look = _look.lerp(want, 1.0 - exp(-22.0 * get_process_delta_time()))
	for s in ["spine_02", "spine_03"]:
		_tip(sk, _b[s], up, fwd, -_look.x * 0.22 * w)
	_tip(sk, _b["Head"], up, fwd, -_look.x * 0.2 * w)
	return fwd.rotated(up, _look.y).rotated(fwd.rotated(up, _look.y).cross(up).normalized(), _look.x)

## A knife goes: the arm snaps out at the target as it leaves, follows through across the body, and is back
## beside the ear with the next one, the other hand pointing the way (2026-12-29: the clip lifted the arm over
## her head after the knives had gone, so it never pointed at anything)
func _throw(sk: Skeleton3D, up: Vector3, fwd: Vector3, w: float) -> void:
	var t := _shot / _shot_len
	var out := smoothstep(0.0, 0.05, _shot)                   # at the target...
	var by := smoothstep(0.30, 0.52, t)                        # ...past it...
	var back := smoothstep(0.50, 0.90, t)                      # ...and ready again
	var turn := lerpf(lerpf(lerpf(-0.42, 0.40, out), 0.5, by), -0.42, back) * w   # the shoulders give it the swing
	for s in ["spine_01", "spine_02", "spine_03"]:
		_yaw(sk, _b[s], up, turn / 3.0)
	_yaw(sk, _b["Head"], up, -turn * 0.85)
	var a := _aim(sk, up, fwd, w)
	var side := up.cross(a).normalized()   # her left
	var u := a.cross(side).normalized()
	var ready := Vector3(-0.10, 0.42, 0.46)
	var low := Vector3(0.10, -0.50, 0.50)   # (back round the outside, not through her own shoulder)
	var to := ready.lerp(Vector3(0.98, 0.03, -0.08), out).lerp(Vector3(0.72, -0.46, -0.20), by)
	to = to.lerp(low, back * 2.0) if back < 0.5 else low.lerp(ready, back * 2.0 - 1.0)
	_reach(sk, "r", u, a, -side, to, w, (-side - u * 0.55 + a * 0.35 * back).normalized())
	var point := Vector3(0.84, -0.04, -0.02)
	to = point.lerp(Vector3(0.20, -0.52, 0.30), out).lerp(point, back)
	_reach(sk, "l", u, a, side, to, w, (side * 0.7 - u - a * 0.5 * (1.0 - back)).normalized())

## The bow between fights: low at his side along the way he goes, its string up, whatever the arm does (it swung
## round with the wrist, through his face in a jump)
func _carry(sk: Skeleton3D, up: Vector3, fwd: Vector3, w: float) -> void:
	var side := up.cross(fwd).normalized()   # his left
	var fly: bool = model._state in ["jump", "hook", "leap"]
	var a := w * (0.75 if model._state == "run" else 0.5)
	if model._state == "roll":
		a = 0.0
	elif fly:
		_reach(sk, "r", up, fwd, -side, Vector3(-0.05, -0.62, 0.62), w * smoothstep(0.0, 1.0, _air))
	elif a > 0.0:   # the arm swings a little, not to his chin
		var sh := sk.get_bone_global_pose(_b["upperarm_r"]).origin
		var h := sk.get_bone_global_pose(_b["hand_r"]).origin - sh
		var len := h.length()
		var ahead := clampf(h.dot(fwd) / maxf(len, 0.0001), -0.35, 0.35)
		_reach(sk, "r", up, fwd, -side, Vector3(ahead * 0.6 + 0.08, -0.84, 0.26), a)
	var along := (fwd * 0.92 + up * (0.16 if not fly else -0.05) - side * (0.12 if not fly else 0.42)).normalized()
	var front := (-up - side * 0.35)
	front = (front - along * front.dot(along)).normalized()
	var from := Basis(bow_grip, bow_front, bow_grip.cross(bow_front))
	var to := Basis(along, front, along.cross(front))
	var hand := sk.get_bone_global_pose(_b["hand_r"])
	var sc := hand.basis.get_scale()
	hand.basis = Basis(hand.basis.get_rotation_quaternion().slerp((to * from.inverse()).orthonormalized().get_rotation_quaternion(), w * (0.0 if model._state == "roll" else 0.9))).scaled_local(sc)
	sk.set_bone_global_pose(_b["hand_r"], hand)
	_ease_wrist(sk, "r", w)

## Running bends him forward; to shoot he stands up out of it, or the bow points at the ground
func _straighten(sk: Skeleton3D, up: Vector3, fwd: Vector3, w: float) -> void:
	var line := (sk.get_bone_global_pose(_b["Head"]).origin - sk.get_bone_global_pose(_b["pelvis"]).origin).normalized()
	var a := atan2(line.dot(fwd), line.dot(up))
	if a > 0.06:
		_tip(sk, _b["spine_01"], up, fwd, -(a - 0.06) * w)

## A shot, from arrow to arrow (2026-12-30: the string was a stiff line, the arrow slid back out of thin air, and only
## one hand moved). The string slaps home, the bow tips forward and the hand flies back past the ear; over the shoulder
## for the next arrow; it swings round onto the string; the shoulders open as he draws to the jaw, and holds.
## Fast bows (under FAST seconds a shot) skip the quiver.
const FAST := 0.36
func _draw_bow(sk: Skeleton3D, up: Vector3, fwd: Vector3, unit: float, w: float) -> void:
	var t := clampf(_shot / _shot_len, 0.0, 1.0)
	var calm := smoothstep(FAST, 0.6, _shot_len)   # how much time there is for the big moves
	var slow := _shot_len >= FAST
	var pull := smoothstep(0.60, 0.92, t) if slow else smoothstep(0.42, 0.9, t)
	var kick := smoothstep(0.0, 0.03, _shot) * exp(-maxf(0.0, _shot - 0.03) * 11.0)
	if t >= 1.0 and _shot > _shot_len + 0.12:   # nothing more to shoot at: he lets it down
		pull = 1.0 - smoothstep(0.0, 0.2, _shot - _shot_len - 0.12)
	var dip := smoothstep(0.10, 0.34, t) * (1.0 - smoothstep(0.50, 0.72, t)) * calm   # the bow sinks while he fetches one
	var side := up.cross(fwd).normalized()   # his left
	var turn := 0.34 + 0.12 * pull - 0.05 * dip
	for s in ["spine_02", "spine_03"]:       # the bow's shoulder comes forward, the other goes back with the string
		_yaw(sk, _b[s], up, turn * w)
	_tip(sk, _b["spine_03"], up, fwd, (0.05 * kick - 0.07 * pull) * w)
	_yaw(sk, _b["Head"], up, -(turn * 2.0 - 0.14) * w)
	_straighten(sk, up, fwd, 0.7 * w)
	fwd = _aim(sk, up, fwd, w)
	side = up.cross(fwd).normalized()
	up = fwd.cross(side).normalized()
	var sh := sk.get_bone_global_pose(_b["upperarm_r"]).origin
	var grip := sh + (fwd * (0.51 + 0.02 * kick - 0.05 * dip) + side * 0.17 + up * (-0.035 - 0.03 * kick - 0.13 * dip)) * unit
	_limb(sk, _b["upperarm_r"], _b["lowerarm_r"], _b["hand_r"], grip, -up - side * 0.4, w)
	# the hand: bow upright, facing the target; it tips forward after the shot and lies over while he fetches an arrow
	var ahead := fwd.rotated(side, 0.20 * kick + 0.22 * dip)
	var tilt := up.rotated(side, 0.20 * kick + 0.22 * dip).rotated(ahead, 0.14 + 0.30 * dip)
	var from := Basis(bow_grip, bow_front, bow_grip.cross(bow_front))
	var to := Basis(tilt, ahead, tilt.cross(ahead))
	var hand := sk.get_bone_global_pose(_b["hand_r"])
	var sc := hand.basis.get_scale()
	var goal := (to * from.inverse()).orthonormalized().get_rotation_quaternion()
	var q := hand.basis.get_rotation_quaternion().slerp(goal, w)
	hand.basis = Basis(q).scaled_local(sc)
	sk.set_bone_global_pose(_b["hand_r"], hand)
	_ease_wrist(sk, "r", w)
	# the other hand: where the fingers are
	var mid := hand * bow_at
	var rest := mid - ahead * BRACE * unit
	var full := mid - ahead * (BRACE + DRAW) * unit
	var sl := sk.get_bone_global_pose(_b["upperarm_l"]).origin
	var past := full + (-fwd * 0.13 + side * 0.10 + up * 0.04) * unit
	var quiver := sl + (-fwd * 0.10 + up * 0.24 + side * 0.03) * unit
	var fingers := rest.lerp(full, pull)
	var swing := 0.0          # the arrow's turn: 0 lies on the string, 1 still in the quiver
	var elbow := side * 0.9 + up * 0.30 - fwd * 0.5
	var have := t > 0.40
	if t < 1.0 and pull <= 0.0:
		if slow:
			var fly := smoothstep(0.0, 0.08, _shot)
			var reach := smoothstep(0.16, 0.38, t)
			var nock := smoothstep(0.42, 0.60, t)
			var over := quiver.lerp(rest, nock) + (up * 0.10 + side * 0.10) * sin(nock * PI) * unit   # round the shoulder, not through it
			fingers = full.lerp(past, fly).lerp(over, reach)
			elbow = elbow.lerp(up * 0.9 + side * 0.8 - fwd * 0.1, reach * (1.0 - nock))
			swing = 1.0 - nock
		else:
			fingers = full.lerp(past, smoothstep(0.0, 0.12, t)).lerp(rest, smoothstep(0.12, 0.40, t))
	# (the wrist sits a little behind the fingers)
	_limb(sk, _b["upperarm_l"], _b["lowerarm_l"], _b["hand_l"], fingers - ahead * 0.075 * unit * (1.0 - swing) + side * 0.025 * unit, elbow.normalized(), w)
	_nock = fingers if pull > 0.0 else Vector3.INF
	_nock_w = w
	if _arrow == null:
		_make_arrow(sk)
	_arrow.visible = have and w > 0.6 and _shot < _shot_len + 0.3
	if _arrow.visible:
		var point := (mid + tilt * 0.02 * unit - side * 0.015 * unit - fingers).normalized() if swing <= 0.0 else ahead.rotated(side, -4.0 * swing)
		var x := side - point * side.dot(point)
		x = x.normalized()
		_arrow.transform = Transform3D(Basis(x, point, x.cross(point)).scaled(Vector3.ONE * unit), fingers)

# ---- The string (the bow's own one is stiff: view_arms.gd cuts it off in first person, and so do we) ----
const STRING_X := 1.0028    # where it is tied, in the bow's own space (as in view_arms.gd)
const STRING_Y := 2.53
const BRACE := 0.17     # metres from the grip to the string at rest...
const DRAW := 0.33      # ...and how much farther he draws it
var bow: Node3D                 # set by hero_model.gd
var _bow_was := Transform3D.IDENTITY
var _string: Array = []
var _nock := Vector3.INF        # where the fingers hold it (skeleton space), INF: let go
var _nock_w := 0.0

func _string_it() -> void:
	_bow_was = bow.transform
	for mi: MeshInstance3D in bow.find_children("*", "MeshInstance3D", true, false):
		mi.mesh = load("res://view_arms.gd")._unstrung(mi.mesh)   # (load: it preloads the hero's model itself)
	for i in 2:
		var c := CylinderMesh.new()
		c.top_radius = 0.004
		c.bottom_radius = 0.004
		c.height = 1.0
		c.radial_segments = 4
		c.rings = 0
		var mi := MeshInstance3D.new()
		mi.mesh = c
		mi.material_override = Gfx.material(Color(0.86, 0.82, 0.7), false, 0.1, 0.8)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.layers |= CharLight.LAYER
		bow.get_parent().add_child(mi)
		_string.append(mi)

## Each frame: from the tips to the fingers, or straight and humming. Drawn, the bow bends: deeper and shorter
func _draw_string(sk: Skeleton3D, unit: float) -> void:
	if bow == null or not is_instance_valid(bow):
		return
	if _string.is_empty():
		_string_it()
	var at := Vector3.INF
	var bend := 0.0
	if _nock != Vector3.INF and _nock_w > 0.5:
		at = sk.get_bone_global_pose(_b["hand_r"]).affine_inverse() * _nock
		bend = clampf((at.distance_to(bow_at) / unit - BRACE) / DRAW, 0.0, 1.0)
	bow.transform = Transform3D(_bow_was.basis * Basis.from_scale(Vector3(1.0 + 0.22 * bend, 1.0 - 0.07 * bend, 1.0)), _bow_was.origin)
	var top := bow.transform * Vector3(STRING_X, STRING_Y, 0)
	var low := bow.transform * Vector3(STRING_X, -STRING_Y, 0)
	if at == Vector3.INF:
		at = (top + low) * 0.5
		if _shot < 0.22:
			at += bow_front * sin(_shot * 150.0) * 0.03 * unit * (1.0 - _shot / 0.22)
	for i in 2:
		var end: Vector3 = [top, low][i]
		var way := end - at
		_string[i].transform = Transform3D(Basis(Quaternion(Vector3.UP, way.normalized())).scaled_local(Vector3(unit, way.length(), unit)), (end + at) * 0.5)

## A plain arrow, its nock at the origin, pointing up +Y
func _make_arrow(sk: Skeleton3D) -> void:
	_arrow = Node3D.new()
	sk.add_child(_arrow)
	for p in [[0.007, 0.007, 0.62, 0.31, Color(0.42, 0.28, 0.16), false], [0.0, 0.02, 0.07, 0.65, Color(1.0, 0.84, 0.6), true], [0.022, 0.012, 0.1, 0.06, Color(0.95, 0.42, 0.14), false]]:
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

## The forearm takes its share of a hand's turn, as a real one does: all of it at the wrist wrings the glove
func _ease_wrist(sk: Skeleton3D, s: String, w: float) -> void:
	var low: int = _b["lowerarm_" + s]
	var h: int = _b["hand_" + s]
	var hand := sk.get_bone_global_pose(h)
	var p := sk.get_bone_global_pose(low)
	var rel := (p.basis.orthonormalized().inverse() * hand.basis.orthonormalized()).get_rotation_quaternion() * sk.get_bone_rest(h).basis.get_rotation_quaternion().inverse()
	var along := sk.get_bone_rest(h).origin.normalized()
	var a := wrapf(2.0 * atan2(Vector3(rel.x, rel.y, rel.z).dot(along), rel.w), -PI, PI)
	p.basis = Basis((hand.origin - p.origin).normalized(), a * 0.6 * w) * p.basis
	sk.set_bone_global_pose(low, p)
	sk.set_bone_global_pose(h, hand)

## Two-bone reach: the end of the limb goes to `to`, the joint bends towards `pole`. The upper bone rolls so that
## the joint folds the way elbows and knees do (about its own X, as in the clips): without it a raised arm kept
## the roll it had hanging down, and bent backwards (2026-12-29)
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
	var limb := (joint - pa).normalized()
	var p := sk.get_bone_global_pose(a)
	var hinge := p.basis.x - limb * p.basis.x.dot(limb)
	var fold := bend.cross(line)
	if hinge.length() > 0.0001 * p.basis.x.length() and fold.length() > 0.0001:
		p.basis = Basis(limb, hinge.signed_angle_to(fold - limb * fold.dot(limb), limb) * w) * p.basis
		sk.set_bone_global_pose(a, p)
	var pb2 := sk.get_bone_global_pose(b).origin
	_point(sk, b, sk.get_bone_global_pose(c).origin - pb2, pa + line * d - pb2)

func _point(sk: Skeleton3D, bone: int, from: Vector3, to: Vector3) -> void:
	from = from.normalized()
	to = to.normalized()
	if from.dot(to) < -0.999 or from.dot(to) > 0.99999:
		return
	var p := sk.get_bone_global_pose(bone)
	sk.set_bone_global_pose(bone, Transform3D(Basis(Quaternion(from, to)) * p.basis, p.origin))
