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
var _shot := 9.0               # seconds since the last shot...
var _shot_len := 0.6           # ...and until the next
var _bow := 0.0                # how far the crossbow or the knife is up
var _vy := 0.0                 # how fast it rises or falls
var _air := 0.0                # how much of the pose in the air
var _landed := false           # the leap is over, though its pose isn't yet
var _slam := 9.0               # seconds since a strongman's leap landed
var grip_y := Vector3.UP       # what the right hand holds points this way, in the hand's space
var bow_grip := Vector3.UP     # the crossbow's upright and the way it shoots, in the hand's space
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
	for n in ["root", "pelvis", "spine_01", "spine_02", "spine_03", "neck_01", "Head", "thigh_l", "calf_l", "foot_l", "thigh_r", "calf_r", "foot_r",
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
	if model._state == "jump" and _air > 0.5 and v.y - _vy > 5.0 and v.y > 4.0 and _again <= 0.0:
		_again = 0.38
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
	_again = maxf(_again - delta, 0.0)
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
	_fore = move_toward(_fore, 1.0 if model._state in ["run", "idle", "jump"] else 0.0, delta * (6.0 if _off <= 0.0 else 20.0))
	_off = move_toward(_off, 1.0 if model._state in ["roll", "hook"] else 0.0, delta * 9.0)
	if model._state != "dead":
		_down = 0.0
	_aim_age += delta
	if _bow <= 0.0 and _aim_age > 0.5:
		target = Vector3.INF

func _process_modification() -> void:
	_pose()
	if bow != null and model != null and model.life == null and get_skeleton() != null:   # (else Settle in hero_life.gd does, last of all)
		hold_on(get_skeleton())

func _pose() -> void:
	var sk := get_skeleton()
	if sk == null or model == null or model._state == "dead":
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
	if bow != null:
		_hold(sk, up, fwd, unit)
	if model.weapon == "slam" and model._state in ["run", "charge", "step"]:   # the hammer ahead on its own side: it swung into his shield
		var out := fwd.cross(up).normalized()
		_hand(sk, (fwd * 0.72 + up * 0.30 + out * 0.72).normalized(), 0.9)
		_ease_wrist(sk, "r", 0.6)
		_spare_wrist(sk, "r", 0.7)
	if knife != null and _bow < 0.999 and model._state in ["run", "step", "jump", "leap"]:   # the blade ahead and away from her: it lay across her belly
		var right := fwd.cross(up).normalized()
		var way := fwd * 0.72 + up * 0.30 + right * 0.62 if model._state in ["run", "step"] else fwd * 0.45 + up * 0.62 + right * 0.64
		_hand(sk, way.normalized(), 0.85 * (1.0 - smoothstep(0.0, 1.0, _bow)))
		_ease_wrist(sk, "r", 0.6)
		_spare_wrist(sk, "r", 0.7)
	if knife != null and _air > 0.01 and knife.visible:   # (the jump's hand is open)
		_fist(sk, "r", smoothstep(0.0, 1.0, _air))
	if knife != null:   # (thrown; the next one is in her hand as it goes back)
		knife.visible = _bow <= 0.0 or _shot_len < 0.3 or _shot > _shot_len * 0.45
	if _bow > 0.001 and model.weapon == "knives":
		_throw(sk, up, fwd, smoothstep(0.0, 1.0, _bow))

# In the air. Where feet and hands go, from the hip and the shoulder, in lengths of the leg and the arm:
# (ahead, up, outward), for going up, the top, and coming down
const LEGS := {
	"jump": [[Vector3(0.40, -0.56, 0.05), Vector3(0.26, -0.56, 0.08), Vector3(0.20, -0.90, 0.10)], [Vector3(-0.36, -0.86, 0.04), Vector3(-0.22, -0.66, 0.06), Vector3(-0.14, -0.92, 0.10)]],
	"leap": [[Vector3(0.46, -0.44, 0.06), Vector3(0.36, -0.42, 0.10), Vector3(0.30, -0.88, 0.14)], [Vector3(-0.52, -0.78, 0.04), Vector3(0.02, -0.52, 0.10), Vector3(-0.10, -0.90, 0.14)]],
	"hook": [[Vector3(-0.45, -0.72, 0.05), Vector3(-0.45, -0.72, 0.05), Vector3(-0.30, -0.8, 0.05)], [Vector3(-0.20, -0.62, 0.05), Vector3(-0.20, -0.62, 0.05), Vector3(0.0, -0.8, 0.05)]]}
const ARMS := {
	"jump": [Vector3(0.10, 0.10, 0.80), Vector3(0.05, 0.05, 0.86), Vector3(0.05, 0.42, 0.78)],
	"leap": [Vector3(0.42, -0.14, 0.58), Vector3(0.16, 0.12, 0.84), Vector3(0.14, 0.46, 0.74)],
	"hook": [Vector3(0.70, 0.60, -0.05), Vector3(0.70, 0.60, -0.05), Vector3(0.70, 0.60, -0.05)],
	"over": [Vector3(-0.05, 0.82, 0.30), Vector3(0.0, 0.92, 0.15), Vector3(0.22, 0.88, 0.05)]}   # the strongmen swing their weapon overhead
const BENDS := {"jump": [-0.06, 0.16, 0.10], "leap": [0.26, 0.20, 0.12], "hook": [0.1, 0.1, 0.1], "over": [-0.26, -0.18, 0.12]}   # forward
# How each of them jumps (2027-01-01: one pose for all, with the elbows up and the forearms hanging back from them): the hands,
# the left and the right one, the feet, how far the trunk bends, and how much the arms row in a long fall
const JUMPS := {
	"huntress": {"arms": [[Vector3(0.62, 0.02, 0.24), Vector3(0.46, -0.26, 0.50), Vector3(0.30, 0.20, 0.72)], [Vector3(0.10, -0.66, 0.44), Vector3(0.28, -0.42, 0.58), Vector3(0.18, 0.02, 0.80)]],   # a cat: one hand ahead, then low and ready
		"legs": [[Vector3(0.44, -0.50, 0.05), Vector3(0.34, -0.50, 0.08), Vector3(0.24, -0.88, 0.08)], [Vector3(-0.46, -0.80, 0.04), Vector3(-0.30, -0.60, 0.08), Vector3(-0.16, -0.90, 0.10)]], "bend": [0.02, 0.22, 0.12], "row": 0.10},
	"delver": {"legs": [[Vector3(0.36, -0.60, 0.08), Vector3(0.36, -0.50, 0.10), Vector3(0.26, -0.86, 0.12)], [Vector3(-0.28, -0.86, 0.06), Vector3(0.06, -0.60, 0.10), Vector3(0.04, -0.92, 0.12)]], "bend": [0.0, 0.12, 0.08]},   # (his hands are on the crossbow)
	"sellsword": {"arms": [[Vector3(0.56, -0.16, 0.34), Vector3(0.34, -0.20, 0.66), Vector3(0.28, 0.16, 0.76)], [Vector3(0.06, -0.58, 0.60), Vector3(0.20, -0.36, 0.72), Vector3(0.24, -0.10, 0.76)]],   # a heavy man's hop, the fist ahead for balance
		"legs": [[Vector3(0.40, -0.60, 0.10), Vector3(0.30, -0.60, 0.14), Vector3(0.20, -0.88, 0.16)], [Vector3(-0.30, -0.86, 0.10), Vector3(-0.12, -0.70, 0.14), Vector3(-0.02, -0.92, 0.16)]], "bend": [0.04, 0.14, 0.10], "row": 0.05, "tool": [Vector3(0.10, 0.50, 0.85), Vector3(0.30, 0.66, 0.70), Vector3(0.20, 0.80, 0.56)]},
	"bulwark": {"arms": [[Vector3.ZERO, Vector3.ZERO, Vector3.ZERO], [Vector3(0.20, -0.56, 0.56), Vector3(0.34, -0.36, 0.64), Vector3(0.36, -0.14, 0.68)]],   # both knees up like a boulder
		"legs": [[Vector3(0.22, -0.72, 0.16), Vector3(0.30, -0.60, 0.20), Vector3(0.14, -0.90, 0.20)], [Vector3(-0.10, -0.84, 0.16), Vector3(0.20, -0.62, 0.20), Vector3(0.02, -0.92, 0.20)]], "bend": [0.02, 0.12, 0.08], "row": 0.0, "tool": [Vector3(0.10, 0.92, 0.42), Vector3(0.24, 0.84, 0.50), Vector3(0.34, 0.80, 0.52)]},
	"witch": {"arms": [[Vector3(0.18, -0.46, 0.72), Vector3(0.22, -0.02, 0.86), Vector3(0.16, 0.40, 0.76)], [Vector3(0.18, -0.46, 0.72), Vector3(0.22, -0.02, 0.86), Vector3(0.16, 0.40, 0.76)]],   # wings: pressed down, out, and up
		"legs": [[Vector3(-0.10, -0.92, 0.03), Vector3(-0.16, -0.78, 0.04), Vector3(0.12, -0.92, 0.06)], [Vector3(-0.30, -0.80, 0.03), Vector3(-0.34, -0.66, 0.04), Vector3(-0.14, -0.90, 0.06)]], "bend": [-0.06, 0.04, 0.02], "row": 0.12},
	"emily": {"arms": [[Vector3(0.24, 0.66, 0.46), Vector3(0.20, 0.42, 0.74), Vector3(0.24, 0.30, 0.78)], [Vector3(0.30, -0.44, 0.66), Vector3(0.24, 0.02, 0.84), Vector3(0.26, 0.20, 0.80)]],   # a child's leap: an arm thrown up, the heels kicked up behind
		"legs": [[Vector3(0.30, -0.66, 0.08), Vector3(-0.30, -0.58, 0.12), Vector3(0.14, -0.90, 0.12)], [Vector3(-0.44, -0.66, 0.06), Vector3(-0.44, -0.50, 0.12), Vector3(-0.08, -0.90, 0.12)]], "bend": [-0.10, -0.04, 0.06], "row": 0.14, "tuck": Vector3(-0.36, -0.44, 0.12), "tool": [Vector3(0.35, 0.45, 0.80), Vector3(0.30, 0.75, 0.55), Vector3(0.20, 0.85, 0.45)]},
	"reaper": {"arms": [[Vector3(0.30, -0.50, 0.50), Vector3(0.48, -0.16, 0.58), Vector3(0.40, 0.16, 0.68)], [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]],   # a wraith: one knee up, the other leg hanging, the free hand reaching ahead
		"legs": [[Vector3(0.34, -0.56, 0.05), Vector3(0.28, -0.54, 0.06), Vector3(0.18, -0.86, 0.08)], [Vector3(-0.22, -0.94, 0.03), Vector3(-0.16, -0.92, 0.04), Vector3(-0.12, -0.94, 0.06)]], "bend": [0.0, 0.10, 0.06], "row": 0.04}}
const SLAM_TIME := 0.5
var _again := 0.0           # a second jump, off the air

func _fly(sk: Skeleton3D, up: Vector3, fwd: Vector3, w: float) -> void:
	var left := up.cross(fwd).normalized()
	var way: String = model._state if LEGS.has(model._state) else "jump"
	var over: bool = way == "leap" and model.weapon in ["cleave", "slam"]
	var rise := smoothstep(1.0, 7.0, _vy)
	var fall := smoothstep(1.0, 9.0, -_vy)
	var top := 1.0 - rise - fall
	var own: Dictionary = JUMPS.get(model.look_id, {}) if way == "jump" else {}
	var bend: Array = BENDS["over"] if over else own.get("bend", BENDS[way])
	_tip(sk, _b["spine_01"], up, fwd, (bend[0] * rise + bend[1] * top + bend[2] * fall) * w)
	var tuck := sin(clampf(_again / 0.38, 0.0, 1.0) * PI) * 0.85 if way == "jump" else 0.0   # (the second jump: the knees come up once more)
	for s in ["l", "r"]:
		var out := left if s == "l" else -left
		var hip := sk.get_bone_global_pose(_b["thigh_" + s]).origin
		var knee := sk.get_bone_global_pose(_b["calf_" + s]).origin
		var length := hip.distance_to(knee) + knee.distance_to(sk.get_bone_global_pose(_b["foot_" + s]).origin)
		var p: Array = own.get("legs", LEGS[way])[0 if s == "l" else 1]
		var to: Vector3 = p[0] * rise + p[1] * top + p[2] * fall
		to = to.lerp(own.get("tuck", Vector3(0.34 if s == "l" else 0.22, -0.46, 0.10)), tuck)
		_limb(sk, _b["thigh_" + s], _b["calf_" + s], _b["foot_" + s], hip + (fwd * to.x + up * to.y + out * to.z) * length, fwd + out * 0.15, w)
	var free := w * (smoothstep(0.55, 0.85, _shot / _shot_len) if _shot < _shot_len else 1.0)   # (a hero who shoots needs them)
	for s in ["l", "r"]:
		if (s == "l" and model.weapon == "slam") or (bow != null and (s == "r" or way != "hook")):   # (the shield, hands on the crossbow)
			continue
		if s == "r" and model.arm != null:
			if not own.has("arms"):
				continue
			free *= 1.0 - smoothstep(0.0, 1.0, model.arm.weight)   # (arm_aim.gd has it while she casts)
		var h: Array = ARMS["over" if over and s == "r" else way]
		if own.has("arms"):
			h = own["arms"][0 if s == "l" else 1]
		var to: Vector3 = h[0] * rise + h[1] * top + h[2] * fall
		if own.has("row"):   # a long way down
			var o := Time.get_ticks_msec() * 0.011 + (0.0 if s == "l" else 2.4)
			to += Vector3(cos(o), sin(o), 0.0) * own["row"] * smoothstep(9.0, 16.0, -_vy)
		_reach(sk, s, up, fwd, left if s == "l" else -left, to, w if over else free)
		if s == "l" or knife == null:
			_rest_hand(sk, s, 0.75 * free)
			_spare_wrist(sk, s, lerpf(PI, 0.18, free))
	if own.has("tool"):   # (it lay across his face)
		var d: Vector3 = own["tool"][0] * rise + own["tool"][1] * top + own["tool"][2] * fall
		_hand(sk, (fwd * d.x + up * d.y - left * d.z).normalized(), free)
		_wrist(sk, free)
		_ease_wrist(sk, "r", free)
	if over:
		_hand(sk, (up * (0.55 + 0.4 * fall) - fwd * (0.85 - 0.6 * fall)).normalized(), w)
		_wrist(sk, w)
		_ease_wrist(sk, "r", w)

## Down comes the weapon, the whole man behind it
func _strike(sk: Skeleton3D, up: Vector3, fwd: Vector3) -> void:
	var left := up.cross(fwd).normalized()
	var w := 1.0 - smoothstep(0.26, SLAM_TIME, _slam)
	var k := smoothstep(0.0, 0.09, _slam)
	_tip(sk, _b["spine_01"], up, fwd, lerpf(0.05, 0.62, k) * w)
	_reach(sk, "r", up, fwd, -left, Vector3(0.22, 0.88, 0.05).lerp(Vector3(0.50, -0.72, 0.35), k), w)
	_hand(sk, (up * lerpf(0.95, -0.22, k) + fwd * lerpf(-0.25, 0.95, k)).normalized(), w)
	_wrist(sk, w)
	_ease_wrist(sk, "r", w)

## A hand goes to a spot given from its shoulder
func _reach(sk: Skeleton3D, s: String, up: Vector3, fwd: Vector3, out: Vector3, to: Vector3, w: float, pole := Vector3.ZERO) -> void:
	if w < 0.01:
		return
	var a := sk.get_bone_global_pose(_b["upperarm_" + s]).origin
	var e := sk.get_bone_global_pose(_b["lowerarm_" + s]).origin
	var high := a.distance_to(e)
	var length := high + e.distance_to(sk.get_bone_global_pose(_b["hand_" + s]).origin)
	var go := fwd * to.x + up * to.y + out * to.z
	if go.length_squared() < 0.0025:   # (between two poses: nowhere to go)
		return
	_limb(sk, _b["upperarm_" + s], _b["lowerarm_" + s], _b["hand_" + s], a + go * length, _elbow(sk, s, go, high / length, out - up * 0.5 - fwd * 0.3 if pole == Vector3.ZERO else pole, pole == Vector3.ZERO), w)

## Which way an elbow points when the hand goes to `go` (in lengths of the arm, of which `la` is the upper arm's). An arm swung there from hanging at the side folds forwards, and
## the shoulder can roll it from that by so much and no more: inwards (the elbow lifts) and outwards (the hand goes up beside
## the ear). Without it the elbow stood up and out and the forearm hung back from it (2027-01-01). In the air an elbow
## nobody has asked for anything lies where it is easiest.
const ROLL_IN := 1.0
const ROLL_OUT := 1.45
func _elbow(sk: Skeleton3D, s: String, go: Vector3, la: float, pole: Vector3, loose: bool) -> Vector3:
	var b: int = _b["spine_03"]
	var trunk := sk.get_bone_global_pose(b).basis.orthonormalized() * sk.get_bone_global_rest(b).basis.orthonormalized().inverse()
	var line := (trunk.inverse() * go).normalized()   # (in the trunk's own space: X left, Y up, Z ahead)
	var side := 1.0 if s == "l" else -1.0
	var fold := _folds(line)
	var want := -(trunk.inverse() * pole)
	want -= line * want.dot(line)
	var roll := fold.signed_angle_to(want, line) * -side if want.length() > 0.01 else 0.0   # (outwards: positive)
	if loose:
		var easy := lerpf(-0.45, 0.75, smoothstep(0.2, 0.9, line.x * side))
		roll = lerp_angle(roll, easy, smoothstep(0.0, 1.0, _air))
	var d := clampf(go.length(), absf(1.0 - 2.0 * la) + 0.01, 0.999)
	var ca := clampf((la * la + d * d - (1.0 - la) * (1.0 - la)) / (2.0 * la * d), -1.0, 1.0)
	var sa := sqrt(1.0 - ca * ca)
	for i in 4:   # (what counts is how the upper arm itself is rolled)
		var bend := -fold.rotated(line, -side * roll)
		var u := line * ca + bend * sa
		if u.y > 0.8 or sa < 0.1:
			break
		var f := line * d - u * la
		var is_at := _folds(u).signed_angle_to(f - u * f.dot(u), u) * -side
		var over := is_at - clampf(is_at, -ROLL_IN, ROLL_OUT)
		if absf(over) < 0.01:
			break
		roll -= over
	return trunk * -fold.rotated(line, -side * roll)

## Where the forearm folds to on an arm swung from hanging down to `line`
func _folds(line: Vector3) -> Vector3:
	return Basis(Quaternion(Vector3.DOWN, line)) * Vector3.BACK if line.y < 0.999 else Vector3.FORWARD

## The hand in line with the forearm: in the clip it hangs off the wrist
func _rest_hand(sk: Skeleton3D, s: String, w: float) -> void:
	var h: int = _b["hand_" + s]
	sk.set_bone_pose_rotation(h, sk.get_bone_pose_rotation(h).normalized().slerp(sk.get_bone_rest(h).basis.get_rotation_quaternion(), w))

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
	var ready := Vector3(0.06, 0.42, 0.52)
	var calm := smoothstep(0.25, 0.55, _shot_len)   # (throwing very fast, her hand stays out on its own side: the next knife went through her chest)
	var low := Vector3(0.30, -0.15, 0.72).lerp(Vector3(0.10, -0.50, 0.50), calm)   # (back round the outside, not through her own shoulder)
	var to := ready.lerp(Vector3(0.92, 0.05, 0.22).lerp(Vector3(0.98, 0.03, -0.08), calm), out).lerp(Vector3(0.62, -0.20, 0.50).lerp(Vector3(0.72, -0.46, -0.20), calm), by)
	to = to.lerp(low, back * 2.0) if back < 0.5 else low.lerp(ready, back * 2.0 - 1.0)
	_reach(sk, "r", u, a, -side, to, w, (-side - u * 0.8 + a * 0.10 * back).normalized())
	if calm < 1.0:   # the knife points ahead and outwards meanwhile
		_hand(sk, (a * 0.85 - side * 0.52).normalized(), w * (1.0 - calm))
		_spare_wrist(sk, "r", 0.8)
	if back > 0.0:   # the next knife: out to the side on its way up, then up and back over her shoulder, clear of her hood
		_hand(sk, (a * 0.75 - side * 0.65).normalized().slerp((u * 0.75 - a * 0.10 - side * 0.66).normalized(), smoothstep(0.3, 1.0, back)), w * smoothstep(0.0, 0.25, back))
		_spare_wrist(sk, "r", 0.8)
	_ease_wrist(sk, "r", w)   # (the bracer turns with the glove)
	var point := Vector3(0.84, -0.04, -0.02)
	to = point.lerp(Vector3(0.20, -0.52, 0.30), out).lerp(point, back)
	_reach(sk, "l", u, a, side, to, w, (side * 0.7 - u - a * 0.5 * (1.0 - back)).normalized())

## Running bends him forward; to shoot he stands up out of it, or the bow points at the ground
func _straighten(sk: Skeleton3D, up: Vector3, fwd: Vector3, w: float) -> void:
	var line := (sk.get_bone_global_pose(_b["Head"]).origin - sk.get_bone_global_pose(_b["pelvis"]).origin).normalized()
	var a := atan2(line.dot(fwd), line.dot(up))
	if a > 0.06:
		_tip(sk, _b["spine_01"], up, fwd, -(a - 0.06) * w)

## Delver's crossbow (2026-12-31: it was a longbow, which never looked right). Both hands are on it: at the shoulder
## while there is something to shoot at, else low across his body, muzzle ahead. The right arm is set here; the left
## hand, the string and the bolt follow at the very end (hold_on), from where the right hand came out.
## In a roll and on the hook it is flat along his right side, in that hand alone.
func _hold(sk: Skeleton3D, up: Vector3, fwd: Vector3, unit: float) -> void:
	var a := smoothstep(0.0, 1.0, _bow)
	var kick := exp(-_shot * 13.0) * smoothstep(0.0, 0.02, _shot) * clampf(_shot_len / 0.5, 0.35, 1.0)
	var way := fwd
	for s in ["spine_01", "spine_02", "spine_03"]:   # the left shoulder comes forward
		_yaw(sk, _b[s], up, -lerpf(0.06, 0.11, a) * (1.0 - _off))
	if a > 0.001:
		_yaw(sk, _b["neck_01"], up, 0.14 * a)
		_yaw(sk, _b["Head"], up, 0.16 * a)
		_straighten(sk, up, fwd, 0.85 * a)
		_tip(sk, _b["spine_03"], up, fwd, -0.06 * kick * a)
		way = _aim(sk, up, fwd, a)
	var side := up.cross(fwd).normalized()   # his left
	var by := up.cross(way).normalized()
	var top := way.cross(by).normalized()
	var chest := sk.get_bone_global_pose(_b["spine_03"])
	var low := chest.origin + (fwd * 0.28 - side * 0.07 - up * 0.12) * unit
	var low_way := (fwd * 0.84 + side * 0.44 - up * 0.26).normalized()
	if model.life != null:   # standing about: it sinks, rides on his breath, and sags a little more in one hand
		var calm := smoothstep(0.0, 1.0, model.life.calm)
		var one := smoothstep(0.0, 1.0, model.life.shade)
		var breath: float = model.life.breath()
		low += (up * (0.007 * breath - 0.035 - 0.03 * one) - side * 0.03 * one) * unit * calm
		low_way = (low_way - up * (0.12 - 0.02 * breath + 0.16 * one) * calm - side * 0.14 * one * calm).normalized()
	if _off > 0.001:
		var tuck := smoothstep(0.0, 1.0, _off)
		var tall := (chest.origin - sk.get_bone_global_pose(_b["pelvis"]).origin).normalized()
		low = low.lerp(chest.origin - (side * 0.43 + tall * 0.30) * unit, tuck)
		low_way = low_way.slerp((fwd * 0.30 - tall - side * 0.30).normalized(), tuck)
		_spare_wrist(sk, "l", 0.9)
		up = up.slerp(side, tuck)
	var at := low.lerp(sk.get_bone_global_pose(_b["upperarm_r"]).origin + (way * (0.41 - 0.045 * kick) - by * 0.03 + top * 0.02) * unit, a)
	var ahead := low_way.slerp(way.rotated(by, -0.10 * kick), a)
	var butt := at - ahead * 0.21 * unit   # (not into his coat, however he turns)
	var from := butt - Geometry3D.get_closest_point_to_segment(butt, chest.origin, sk.get_bone_global_pose(_b["neck_01"]).origin)
	at += from.normalized() * maxf(0.0, 0.24 * unit - from.length()) * (1.0 - _off)
	var high := up.slerp(top, a)
	high = (high - ahead * high.dot(ahead)).normalized()
	var hand := sk.get_bone_global_pose(_b["hand_r"])
	var sc := hand.basis.get_scale()
	var turn := Basis(high, ahead, high.cross(ahead)) * Basis(bow_grip, bow_front, bow_grip.cross(bow_front)).inverse()
	_limb(sk, _b["upperarm_r"], _b["lowerarm_r"], _b["hand_r"], at - turn.scaled_local(sc) * bow_at, (-up - side * 0.75).normalized(), 1.0)
	_keep(sk, _b["hand_r"], turn.scaled_local(sc))
	if _off > 0.001:
		_spare_wrist(sk, "r", 0.95)
	_ease_wrist(sk, "r", 1.0)
	_fist(sk, "r", 1.0)

# In the crossbow's own space, in metres, its muzzle towards -X (crossbow() in tools/blender/hero_weapons.py)
const TIPS := Vector3(-0.238, 0.072, 0.400)     # where the string is tied
const COCKED := -0.075                          # the string, drawn
const FORE := Vector3(-0.265, 0.046, 0.0)       # the left hand, under the stock...
const BACK := 0.145                             # ...and how far it slides to draw it
const QUICK := 0.6                              # seconds a reload takes at most
var bow: Node3D                 # set by hero_model.gd
var tool: Node3D                # the scythe (hero_blows.gd turns it in her hand)...
var tool_x := Vector3.RIGHT     # ...and which way its blade goes, in the hand's space
var _string: Array = []
var _bolt: Node3D
var _claw: Node3D               # slides along the stock with the left hand and takes the string back
var _fore := 0.0                # how much the left hand holds the stock
var _off := 0.0                 # how much the crossbow is out of the way (roll, hook)
var _bow_was := Transform3D.IDENTITY

## The very last thing (Settle in hero_life.gd). A shot: the string snaps forward; then the left hand slides back under the
## stock and takes it along, and forward again with the next bolt in the groove. Quick shooters hardly move that hand
func hold_on(sk: Skeleton3D) -> void:
	if _string.is_empty():
		_string_it()
	bow.transform = _bow_was
	if model._state == "dead":
		_lay_down(sk)
	var t := clampf(_shot / minf(_shot_len, QUICK), 0.0, 1.0)
	var draw := smoothstep(0.12, 0.45, t)
	var slide := draw * (1.0 - smoothstep(0.50, 0.80, t))
	var nock := lerpf(TIPS.x, COCKED, draw)
	if _shot < 0.12 and draw <= 0.0:   # it hums
		nock -= sin(_shot * 150.0) * 0.02 * (1.0 - _shot / 0.12)
	for i in 2:
		var end := Vector3(TIPS.x, TIPS.y, TIPS.z * (1 - 2 * i))
		var from := Vector3(nock, lerpf(TIPS.y, 0.088, 0.8), 0.0)
		_string[i].transform = Transform3D(Basis(Quaternion(Vector3.UP, (end - from).normalized())).scaled_local(Vector3(1, end.distance_to(from), 1)), (end + from) * 0.5)
	_claw.position.x = lerpf(TIPS.x, COCKED, slide) - 0.012
	_bolt.visible = t > 0.5
	_bolt.position.x = COCKED - 0.05 * (1.0 - smoothstep(0.5, 0.8, t))
	_bolt.scale = Vector3.ONE * smoothstep(0.5, 0.62, t) if _bolt.visible else Vector3.ONE
	var w := smoothstep(0.0, 1.0, _fore)
	if w < 0.01:
		return
	var xf := sk.get_bone_global_pose(_b["hand_r"]) * bow.transform
	var inv := sk.global_basis.orthonormalized().inverse()
	_cradle(sk, xf * (FORE + Vector3(maxf(BACK * slide * smoothstep(0.15, 0.45, _shot_len), 0.05 * (1.0 - _bow)), 0, 0)), -xf.basis.x.normalized(), (inv * Vector3.UP).normalized(), (inv * _facing()).normalized(), w)
	if model.life != null and model.life.shade > 0.002:
		_shade(sk, (inv * Vector3.UP).normalized(), (inv * _facing()).normalized(), model.life.shade * w)

# The hand over his eyes, from the head bone, in metres (left, up, ahead), turning with the head: the middle knuckle...
const BROW := Vector3(0.050, 0.168, 0.205)
const BROW_TIPS := Vector3(-0.90, 0.10, 0.10)    # ...where the fingers point...
const BROW_EDGE := Vector3(0.0, 0.20, -0.98)     # ...and the thumb's side, at his forehead: the far edge hangs lower
## His left hand from the stock (k 0) to his brow (1), by way of the open air in front of his shoulder, and opens on the way
## (2027-01-01: a fist went up against his goggles and the elbow swung about)
func _shade(sk: Skeleton3D, up: Vector3, fwd: Vector3, k: float) -> void:
	var left := up.cross(fwd).normalized()
	var unit := 1.0 / maxf(sk.global_basis.get_scale().x, 0.0001)
	var h := sk.get_bone_global_pose(_b["Head"])
	var face := h.basis.orthonormalized() * sk.get_bone_global_rest(_b["Head"]).basis.orthonormalized().inverse()
	var mid := sk.get_bone_rest(sk.find_bone("middle_01_l")).origin
	var y := (sk.get_bone_rest(sk.find_bone("index_01_l")).origin - sk.get_bone_rest(sk.find_bone("pinky_01_l")).origin).normalized()
	var x := (mid - y * mid.dot(y)).normalized()
	var own := Basis(x, y, x.cross(y)).transposed()
	var was := sk.get_bone_global_pose(_b["hand_l"])
	var size := was.basis.get_scale()
	var turn := smoothstep(0.05, 0.9, k)
	_tip(sk, sk.get_bone_parent(_b["upperarm_l"]), up, left, -0.16 * k)   # the shoulder comes up with it
	var knuckle := h.origin + face * BROW * unit
	var edge := face * BROW_EDGE
	var tips := (face * BROW_TIPS).normalized()
	var pole := (left * 0.7 - up).lerp(left - up * 0.30 - fwd * 0.20, k).normalized()
	for i in 3:
		var e := (edge - tips * edge.dot(tips)).normalized()
		var flat := Basis(tips, e, tips.cross(e)) * own
		var to := Basis(was.basis.get_rotation_quaternion().slerp(flat.get_rotation_quaternion(), turn))
		var end := knuckle - flat.scaled_local(size) * mid
		var by := (was.origin + end) * 0.5 + (fwd * 0.10 + left * 0.14) * unit
		_limb(sk, _b["upperarm_l"], _b["lowerarm_l"], _b["hand_l"], was.origin.lerp(by, k).lerp(by.lerp(end, k), k), pole, 1.0)
		_keep(sk, _b["hand_l"], to.scaled_local(size))
		var f := (sk.get_bone_global_pose(_b["hand_l"]).origin - sk.get_bone_global_pose(_b["lowerarm_l"]).origin).normalized()
		var over := (face * BROW_TIPS).normalized().angle_to(f) - 0.30   # (the wrist stays nearly straight)
		tips = (face * BROW_TIPS).normalized().slerp(f, clampf(over / maxf(over + 0.30, 0.01), 0.0, 1.0))
	_ease_wrist(sk, "l", 1.0)
	_flat_hand(sk, x, y, smoothstep(0.15, 0.75, k))

## The left hand's fingers straight and together, the thumb laid along them. x: to the knuckles, y: to the thumb's side
func _flat_hand(sk: Skeleton3D, x: Vector3, y: Vector3, w: float) -> void:
	for f in _fingers["l"]:
		var rest := sk.get_bone_rest(f[0]).basis.get_rotation_quaternion()
		var n := sk.get_bone_name(f[0])
		var to := rest.slerp(f[1], 0.05)
		if n == "thumb_01_l":
			var along := (rest * sk.get_bone_rest(sk.find_bone("thumb_02_l")).origin).normalized()
			to = Quaternion(along, (x + y * 0.28).normalized()) * rest
		elif n.begins_with("thumb"):
			to = rest
		sk.set_bone_pose_rotation(f[0], sk.get_bone_pose_rotation(f[0]).normalized().slerp(to, w))

## The left hand under the stock: that lies across the palm, the fingers come up round it
func _cradle(sk: Skeleton3D, at: Vector3, along: Vector3, up: Vector3, fwd: Vector3, w: float) -> void:
	var mid := sk.get_bone_rest(sk.find_bone("middle_01_l")).origin
	var y := (sk.get_bone_rest(sk.find_bone("index_01_l")).origin - sk.get_bone_rest(sk.find_bone("pinky_01_l")).origin).normalized()
	var x := (mid - y * mid.dot(y)).normalized()
	var own := Basis(x, y, x.cross(y)).transposed()
	var was := sk.get_bone_global_pose(_b["hand_l"])
	var size := was.basis.get_scale()
	var to := was.basis.orthonormalized()
	for i in 3:
		var f := (at - sk.get_bone_global_pose(_b["lowerarm_l"]).origin).normalized()
		var k := (f - along * f.dot(along)).normalized()
		to = Basis(k, along, k.cross(along)) * own
		var over := (to * x).angle_to(f) - deg_to_rad(BEND)
		if over > 0.0:
			to = Basis((to * x).cross(f).normalized(), over) * to
		_limb(sk, _b["upperarm_l"], _b["lowerarm_l"], _b["hand_l"], at - to.scaled_local(size) * (mid * 0.55), (up.cross(fwd) * 0.7 - up).normalized(), w if i == 0 else w * w)
	var q := was.basis.get_rotation_quaternion().slerp(to.get_rotation_quaternion(), w)
	_keep(sk, _b["hand_l"], Basis(q).scaled_local(size))
	_ease_wrist(sk, "l", w)
	_fist(sk, "l", w)

## Dead: it lies flat on the floor by his hand
func _lay_down(sk: Skeleton3D) -> void:
	_down = minf(_down + get_process_delta_time() * 2.0, 1.0)
	var hand := sk.global_transform * sk.get_bone_global_pose(_b["hand_r"])
	var now := hand * _bow_was
	var size := now.basis.get_scale()
	var flat := now.basis.orthonormalized()
	var x := Vector3(flat.x.x, 0, flat.x.z)
	x = x.normalized() if x.length() > 0.1 else model.global_basis.x.normalized()
	var at := now.origin
	at.y = lerpf(at.y, model.global_position.y + 0.07 * size.y, _down)
	var lies := Basis(flat.get_rotation_quaternion().slerp(Basis(x, Vector3.UP, x.cross(Vector3.UP)).get_rotation_quaternion(), _down))
	bow.transform = hand.affine_inverse() * Transform3D(lies.scaled_local(size), at)
var _down := 0.0

## The parts that move: the string, the claw and the bolt (its nock at 0)
func _string_it() -> void:
	_bow_was = bow.transform
	for i in 2:
		_string.append(_rod(bow, 0.0035, 0.0035, 1.0, Color(0.86, 0.82, 0.7)))
	_claw = Node3D.new()
	_claw.position.y = 0.084
	bow.add_child(_claw)
	for s in [1, -1]:
		_rod(_claw, 0.005, 0.006, 0.045, Color(0.75, 0.52, 0.22)).position = Vector3(0, -0.012, 0.024 * s)
	_bolt = Node3D.new()
	_bolt.position.y = 0.091
	bow.add_child(_bolt)
	for p in [[0.0065, 0.0065, 0.27, 0.14, Color(0.42, 0.28, 0.16)], [0.0, 0.015, 0.055, 0.30, Color(0.55, 0.57, 0.62)], [0.017, 0.010, 0.07, 0.045, Color(0.95, 0.42, 0.14)]]:
		var r := _rod(_bolt, p[0], p[1], p[2], p[4])
		r.basis = Basis(Vector3.BACK, PI / 2)
		r.position.x = -p[3]

func _rod(to: Node3D, high: float, low: float, tall: float, col: Color) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.top_radius = high
	c.bottom_radius = low
	c.height = tall
	c.radial_segments = 6
	c.rings = 0
	var mi := MeshInstance3D.new()
	mi.mesh = c
	mi.material_override = Gfx.material(col, false, 0.1, 0.8)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.layers |= CharLight.LAYER
	to.add_child(mi)
	return mi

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

## The strongman's own modifier (hero_heavy.gd), or null
var _heavy_one = null
func _cuts():
	if _heavy_one == null:
		for c in get_parent().get_children():
			if c.has_method("tidy"):
				_heavy_one = c
	return _heavy_one

## No wrist bends further than `most` (radians): what it holds points as nearly the wanted way as it can (2027-01-01)
var _palm := {}
func _spare_wrist(sk: Skeleton3D, s: String, most: float) -> void:
	if not _palm.has(s):
		_palm[s] = sk.get_bone_rest(sk.find_bone("middle_01_" + s)).origin.normalized()
	var h := sk.get_bone_global_pose(_b["hand_" + s])
	var line := (h.origin - sk.get_bone_global_pose(_b["lowerarm_" + s]).origin).normalized()
	var palm := (h.basis * (_palm[s] as Vector3)).normalized()
	var a := palm.angle_to(line)
	if a <= most:
		return
	var hinge := palm.cross(line)
	if hinge.length() < 0.02:   # (bent right back on itself)
		hinge = h.basis.y.cross(line)
	h.basis = Basis(hinge.normalized(), a - most) * h.basis
	sk.set_bone_global_pose(_b["hand_" + s], h)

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

const BEND := 50.0         # degrees a strongman's wrist gives
## The fist as it really sits on a handle: rolled about it till the knuckles follow the forearm, and bent no further
## than a wrist goes; the weapon gives way (2027-01-01: the hammer and the claymore lay along the forearm, the hand
## at a right angle to it)
func _wrist(sk: Skeleton3D, w: float) -> void:
	if w < 0.01:
		return
	var h := sk.get_bone_global_pose(_b["hand_r"])
	var f := (h.origin - sk.get_bone_global_pose(_b["lowerarm_r"]).origin).normalized()
	var g := (h.basis * grip_y).normalized()
	var m := (h.basis * sk.get_bone_rest(sk.find_bone("middle_01_r")).origin).normalized()
	var flat := f - g * f.dot(g)
	var roll := (m - g * m.dot(g)).signed_angle_to(flat, g) * smoothstep(0.10, 0.45, flat.length()) * w
	h.basis = Basis(g, roll) * h.basis
	m = Basis(g, roll) * m
	var over := m.angle_to(f) - deg_to_rad(BEND)
	if over > 0.0:
		h.basis = Basis(m.cross(f).normalized(), over * minf(w * 3.0, 1.0)) * h.basis
	sk.set_bone_global_pose(_b["hand_r"], h)

## Fingers closed round a handle, whatever the clip does with them (the jump's and the slide's hands are open). The right
## hand's joints, as in the sword clips; the left ones are their mirror
const FIST := {"index": [Quaternion(0.4452, -0.5494, 0.4452, 0.5494), Quaternion(0.6233, 0, 0, 0.782), Quaternion(0.6233, 0, 0, 0.782)],
	"middle": [Quaternion(0.4321, -0.5387, 0.458, 0.5597), Quaternion(0.6233, 0, 0, 0.782), Quaternion(0.6233, 0, 0, 0.782)],
	"ring": [Quaternion(0.4353, -0.5414, 0.4549, 0.5572), Quaternion(0.6233, 0, 0, 0.782), Quaternion(0.6233, 0, 0, 0.782)],
	"pinky": [Quaternion(0.5041, -0.5115, 0.4352, 0.543), Quaternion(0.6232, 0.0201, -0.0149, 0.7817), Quaternion(0.6233, 0, 0, 0.782)],
	"thumb": [Quaternion(-0.2908, 0.9496, 0.1146, -0.0212), Quaternion(0.2194, -0.0238, 0.0053, 0.9753), Quaternion(0.6874, 0, 0, 0.7263)]}
var _fingers := {}   # "r", "l" -> [[bone, turn], ...]
func _fist(sk: Skeleton3D, s: String, w: float) -> void:
	if not _fingers.has(s):
		var all := []
		for n: String in FIST:
			for j in 3:
				var bone := sk.find_bone("%s_0%d_%s" % [n, j + 1, s])
				var q: Quaternion = (FIST[n][j] as Quaternion).normalized()
				if bone >= 0:
					all.append([bone, q if s == "r" else Quaternion(q.x, -q.y, -q.z, q.w)])
		_fingers[s] = all
	for f in _fingers[s]:
		sk.set_bone_pose_rotation(f[0], f[1] if w > 0.99 else sk.get_bone_pose_rotation(f[0]).normalized().slerp(f[1], w))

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
