extends SkeletonModifier3D
## (Loaded by path: const LIFE := preload("res://hero_life.gd"))
## How each of the seven carries themself (2026-12-27), laid over the clips they share:
##  - standing: their own stance, breath and shift of weight with the feet planted, eyes that wander, and
##    now and then a habit of their own (the Sellsword shoulders his claymore, the Huntress tosses a knife...);
##  - running: their own lean, roll of the hips, bounce, and arms (the Huntress runs low with hers behind her);
##  - swinging: the trunk goes with the blow and comes back past the middle;
##  - cloth and hair trail behind (shaders/hero_sway.gdshaderinc).
## Settle, the last one of all, takes out every jump: whatever snaps from one pose to another glides instead,
## and it keeps hands and weapons out of the body and the ground.
## Same for you and for other players' heroes: it only looks at the model.

# stand: [breaths a second, weight shift (m), feet apart (m), crouch (m), hips turned, lean, head down, sideways per second]
# run:   [lean, hips roll, trunk against the hips, bounce (m), arms out, arms trailing 0..1]
const STYLE := {
	"delver": {"stand": [0.24, 0.034, 0.050, 0.034, 0.22, 0.06, -0.05, 0.10], "run": [0.10, 0.05, 0.10, 0.00, 0.10, 0.0]},
	"huntress": {"stand": [0.36, 0.030, 0.045, 0.075, 0.50, 0.13, -0.08, 0.22], "run": [0.07, 0.06, 0.08, -0.02, 0.16, 0.0]},
	"sellsword": {"stand": [0.21, 0.030, 0.030, 0.010, -0.10, 0.02, 0.05, 0.10], "run": [0.03, 0.02, 0.10, 0.00, 0.0, 0.0]},
	"witch": {"stand": [0.24, 0.036, 0.000, 0.010, -0.28, -0.05, 0.06, 0.15], "run": [-0.02, 0.11, 0.07, -0.02, 0.22, 0.0]},
	"bulwark": {"stand": [0.18, 0.012, 0.040, 0.020, 0.10, 0.03, 0.04, 0.08], "run": [0.06, 0.02, 0.06, 0.00, 0.0, 0.0]},
	"emily": {"stand": [0.42, 0.030, -0.010, 0.010, 0.16, -0.03, -0.05, 0.34], "run": [0.02, 0.05, 0.12, 0.07, 0.30, 0.0]},
	"reaper": {"stand": [0.16, 0.024, 0.000, 0.015, 0.30, 0.16, -0.12, 0.09], "run": [0.17, 0.02, 0.03, -0.05, 0.12, 0.0]}}
## A habit: how long, then keys [when, right hand, left hand, head turned, head down, head tilted, where the weapon points].
## Hands from their shoulder in arm's lengths (ahead, up, outward), null = as it is. The weapon: (ahead, up, outward).
const HABITS := {
	"delver": [5.4, [[0.0, null, null, 0.0, 0.0, 0.0, null], [0.13, null, null, 0.10, -0.10, 0.0, null], [0.30, null, null, 0.46, -0.13, 0.04, null], [0.46, null, null, 0.50, -0.11, 0.05, null], [0.68, null, null, -0.14, -0.14, -0.03, null], [0.82, null, null, -0.18, -0.12, -0.03, null], [1.0, null, null, 0.0, 0.0, 0.0, null]]],   # a hand over his eyes: hero_motion.gd _shade
	"huntress": [2.6, [[0.0, null, null, 0.0, 0.0, 0.0, null], [0.2, Vector3(0.52, -0.30, 0.02), null, -0.15, 0.20, 0.0, null], [0.36, Vector3(0.53, -0.20, 0.04), null, -0.12, -0.02, 0.0, null], [0.48, Vector3(0.52, -0.22, 0.04), null, -0.12, -0.12, 0.0, null], [0.62, Vector3(0.52, -0.30, 0.04), null, -0.15, 0.20, 0.0, null], [0.8, Vector3(0.52, -0.26, 0.04), null, -0.15, 0.16, 0.0, null]], 2.0],
	"sellsword": [4.4, [[0.0, null, null, 0.0, 0.0, 0.0, null], [0.2, Vector3(0.40, -0.05, 0.25), null, 0.1, 0.0, 0.0, Vector3(0.1, 1.0, 0.35)], [0.34, Vector3(0.34, -0.12, 0.28), null, 0.3, -0.05, -0.08, Vector3(-0.72, 0.62, 0.42)], [0.72, Vector3(0.34, -0.12, 0.28), null, -0.35, -0.05, -0.08, Vector3(-0.72, 0.62, 0.42)], [0.86, Vector3(0.42, -0.2, 0.25), null, 0.0, 0.0, 0.0, Vector3(0.3, 0.9, 0.3)]]],
	"witch": [4.0, [[0.0, null, null, 0.0, 0.0, 0.0, null], [0.22, Vector3(0.52, -0.22, -0.18), Vector3(0.52, -0.22, -0.18), 0.0, 0.26, 0.08, null], [0.55, Vector3(0.54, -0.14, -0.12), Vector3(0.54, -0.14, -0.12), 0.0, 0.18, -0.08, null], [0.78, Vector3(0.40, 0.28, 0.50), Vector3(0.40, 0.28, 0.50), 0.0, -0.25, 0.0, null]]],
	"bulwark": [3.8, [[0.0, null, null, 0.0, 0.0, 0.0, null], [0.16, Vector3(0.55, 0.05, 0.42), null, 0.0, 0.0, 0.0, Vector3(0.1, 1.0, 0.3)], [0.30, Vector3(0.60, -0.42, 0.42), null, 0.0, 0.1, 0.0, Vector3(0.25, 1.0, 0.25)], [0.5, Vector3(0.58, -0.30, 0.42), null, 0.4, -0.05, 0.0, Vector3(0.15, 1.0, 0.3)], [0.8, Vector3(0.58, -0.36, 0.42), null, -0.35, 0.0, 0.0, Vector3(0.2, 1.0, 0.25)]]],
	"emily": [3.0, [[0.0, null, null, 0.0, 0.0, 0.0, null], [0.18, null, Vector3(0.30, 0.34, 0.86), 0.2, -0.1, 0.14, null], [0.32, null, Vector3(0.34, 0.60, 0.66), 0.2, -0.1, 0.10, null], [0.46, null, Vector3(0.30, 0.34, 0.86), 0.2, -0.1, 0.14, null], [0.60, null, Vector3(0.34, 0.60, 0.66), 0.2, -0.1, 0.10, null], [0.74, null, Vector3(0.30, 0.34, 0.86), 0.1, -0.05, 0.12, null]]],
	"reaper": [4.0, [[0.0, null, null, 0.0, 0.0, 0.0, null], [0.2, null, null, 0.0, 0.25, 0.30, null], [0.42, null, null, 0.0, 0.2, 0.34, null], [0.56, null, null, 0.0, 0.1, -0.34, null], [0.8, null, null, 0.0, -0.08, -0.05, null]]]}
const SWING := {"cleave": [0.0, 0.0], "slam": [0.0, 0.0], "knives": [6.0, 1.0], "orbs": [3.5, 0.8], "stars": [2.0, 0.0], "spin": [0.0, 0.0], "bow": [0.0, 0.0]}   # turn, bow: how hard a blow takes the trunk along

const BLOWS := preload("res://hero_blows.gd")
var blows: SkeletonModifier3D   # swings and casts
var model: Node3D
var _b := {}
var _st: Array
var _rn: Array
var _t := 0.0
var _idle := 1.0
var _run := 0.0
var _roll := 0.0
var _turn := 0.0
var _turn_v := 0.0
var _nod := 0.0
var _nod_v := 0.0
var _side := 1.0
var _look := 0.0
var _look_to := 0.0
var _look_t := 1.0
var _habit := -1.0             # how far into the habit (seconds), <0: not
var _wait := 4.0
var _hw := 0.0
var shade := 0.0              # Delver: how far his left hand is from the crossbow (0) to his brow (1)
var _shade_v := 0.0
var calm := 0.0               # Delver: nothing to shoot at for a while, the crossbow sinks
var _wind := Vector3.ZERO
var _wind_v := Vector3.ZERO
var _was := Vector3.INF

static func give(hm: Node3D) -> void:
	if hm.motion == null or not STYLE.has(hm.look_id):
		return
	var me = load("res://hero_life.gd").new()
	me.model = hm
	me._st = STYLE[hm.look_id]["stand"]
	me._rn = STYLE[hm.look_id]["run"]
	me._t = randf() * 20.0
	me._wait = randf_range(2.5, 6.0)
	for n in ["pelvis", "spine_01", "spine_02", "spine_03", "neck_01", "Head", "clavicle_l", "clavicle_r", "foot_l", "foot_r", "thigh_l", "thigh_r", "calf_l", "calf_r"]:
		me._b[n] = hm.skeleton.find_bone(n)
		if me._b[n] < 0:
			me.free()
			return
	hm.life = me
	hm.skeleton.add_child(me)
	hm.skeleton.move_child(me, 0)   # before hero_heavy.gd: a strongman's bulk has the last word
	if hm.weapon in ["cleave", "slam", "spin", "orbs", "stars"]:
		me.blows = BLOWS.new()
		me.blows.model = hm
		hm.skeleton.add_child(me.blows)
	var s := Settle.new()
	if s.setup(hm):
		hm.skeleton.add_child(s)
	else:
		s.free()

## A blow, a throw, a cast
func swing() -> void:
	var k: Array = SWING.get(model.weapon, [0.0, 0.0])
	_side = -_side if model.weapon == "cleave" else 1.0
	_turn_v += k[0] * _side
	_nod_v += k[1]
	_habit = -1.0
	_wait = maxf(_wait, 4.0)

func _process(delta: float) -> void:
	delta = clampf(delta, 0.0001, 0.05)
	_t += delta
	var busy: bool = model.motion._shot < 1.2
	var st: String = model._state
	_idle = move_toward(_idle, 1.0 if st == "idle" else 0.0, delta * 4.0)
	_run = move_toward(_run, 1.0 if st == "run" else 0.0, delta * 5.0)
	_turn_v += (-_turn * 150.0 - _turn_v * 13.0) * delta
	_turn = clampf(_turn + _turn_v * delta, -0.6, 0.6)
	_nod_v += (-_nod * 170.0 - _nod_v * 14.0) * delta
	_nod = clampf(_nod + _nod_v * delta, -0.3, 0.4)
	# the eyes wander
	_look_t -= delta
	if _look_t <= 0.0:
		_look_t = randf_range(1.2, 3.4)
		_look_to = randf_range(-0.42, 0.42) if randf() < 0.65 else 0.0
	_look = lerpf(_look, _look_to if st == "idle" and not busy else 0.0, 1.0 - exp(-4.5 * delta))
	# the habit
	if st != "idle" or busy:
		_habit = -1.0
		_wait = maxf(_wait, 2.0)
	elif _habit < 0.0:
		_wait -= delta
		if _wait <= 0.0:
			_habit = 0.0
			_wait = randf_range(6.0, 11.0)
	else:
		_habit += delta
		if _habit > float(HABITS[model.look_id][0]):
			_habit = -1.0
	var h: Array = HABITS[model.look_id]
	_hw = move_toward(_hw, 1.0 if _habit >= 0.0 and _habit < float(h[0]) - 0.45 else 0.0, delta * 2.4)
	if model.motion.bow != null:
		var up_there := _habit >= 0.0 and _habit < float(h[0]) - 0.75
		var hurry := st != "idle" or busy
		if hurry:
			_hw = move_toward(_hw, 0.0, delta * 3.0)
		var pull := 19.0 if hurry else 6.2   # (a spring that never swings past: no start or stop shows, whatever he is called away to)
		var x := shade - (1.0 if up_there else 0.0)
		var y := _shade_v + x * pull
		shade = clampf(shade - x + (x + y * delta) * exp(-pull * delta), 0.0, 1.0)
		_shade_v = (_shade_v - y * pull * delta) * exp(-pull * delta)
		calm = move_toward(calm, 1.0 if st == "idle" and model.motion._shot > 1.6 else 0.0, delta * (0.9 if not hurry else 5.0))
		if _habit >= 0.0:
			_look_to = 0.0
	# what the air does to cloth
	var at := model.global_position
	var v := (at - _was) / delta if _was != Vector3.INF else Vector3.ZERO
	_was = at
	if v.length() > 40.0:
		v = Vector3.ZERO
	var want := (-v * 0.10).limit_length(1.4)
	_wind_v += ((want - _wind) * 70.0 - _wind_v * 9.0) * delta
	_wind = (_wind + _wind_v * delta).limit_length(1.8)
	for mi: MeshInstance3D in model._outfit_meshes:
		mi.set_instance_shader_parameter("wind", _wind)

## -1 out, 1 in
func breath() -> float:
	return sin(_t * TAU * _st[0])

func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null or model == null or model._state == "dead":
		return
	var mo = model.motion
	var inv := sk.global_basis.orthonormalized().inverse()
	var up := (inv * Vector3.UP).normalized()
	var fwd: Vector3 = (inv * mo._facing()).normalized()
	var left := up.cross(fwd).normalized()
	var unit := 1.0 / maxf(sk.global_basis.get_scale().x, 0.0001)
	var wi := smoothstep(0.0, 1.0, _idle)
	var wr := smoothstep(0.0, 1.0, _run)
	var breath: float = breath()
	if wi > 0.01:
		var fl := sk.get_bone_global_pose(_b["foot_l"])
		var fr := sk.get_bone_global_pose(_b["foot_r"])
		var s := sin(_t * TAU * _st[7])
		s = s * (1.5 - 0.5 * s * s)   # (stays on one leg, then the other)
		var pv := sk.get_bone_global_pose(_b["pelvis"])
		pv.origin += (left * s * _st[1] - up * (_st[3] + 0.006 * (1.0 - breath) + absf(s) * 0.004)) * unit * wi
		pv.basis = Basis(up, _st[4] * wi) * Basis(fwd, -s * _st[1] * 1.6 * wi) * pv.basis
		sk.set_bone_global_pose(_b["pelvis"], pv)
		for n in [["spine_01", 0.4], ["spine_02", 0.35], ["spine_03", 0.25]]:
			mo._yaw(sk, _b[n[0]], up, -_st[4] * n[1] * wi)
		mo._tip(sk, _b["spine_01"], up, left, s * _st[1] * 1.2 * wi)
		mo._tip(sk, _b["spine_01"], up, fwd, (_st[5] + 0.008 * breath) * wi)
		mo._tip(sk, _b["spine_03"], up, fwd, -0.022 * breath * wi)
		mo._tip(sk, _b["Head"], up, fwd, (_st[6] - _st[5] * 0.8 + 0.012 * breath) * wi)
		var spread: Vector3 = left * _st[2] * unit * wi
		var turned := fwd.rotated(up, _st[4] * 0.6)
		mo._limb(sk, _b["thigh_l"], _b["calf_l"], _b["foot_l"], fl.origin + spread + turned * _st[4] * -0.10 * unit * wi, fwd + left * 0.25, 1.0)
		mo._limb(sk, _b["thigh_r"], _b["calf_r"], _b["foot_r"], fr.origin - spread + turned * _st[4] * 0.10 * unit * wi, fwd - left * 0.25, 1.0)
		mo._keep(sk, _b["foot_l"], Basis(up, 0.10 * wi) * fl.basis)
		mo._keep(sk, _b["foot_r"], Basis(up, -0.10 * wi) * fr.basis)
	if absf(_look) > 0.004:
		mo._yaw(sk, _b["neck_01"], up, _look * 0.4)
		mo._yaw(sk, _b["Head"], up, _look * 0.6)
	if wr > 0.01:
		var a := sk.get_bone_global_pose(_b["foot_l"]).origin
		var b := sk.get_bone_global_pose(_b["foot_r"]).origin
		var lift := (a - b).dot(up) / unit
		var step := (a - b).dot(fwd) / unit
		_roll = lerpf(_roll, clampf(lift * 2.2, -1.0, 1.0), 0.35)
		var pv := sk.get_bone_global_pose(_b["pelvis"])
		pv.basis = Basis(fwd, _roll * _rn[1] * wr) * pv.basis
		var rise: float = _rn[3] * (smoothstep(0.05, 0.5, absf(step)) - 0.35) if _rn[3] > 0.0 else _rn[3]
		if absf(rise) > 0.001 or _rn[1] > 0.0:
			pv.origin += (up * rise + left * _roll * _rn[1] * 0.18) * unit * wr
			sk.set_bone_global_pose(_b["pelvis"], pv)
		if _rn[3] < 0.0:   # (low: the feet stay where they were)
			mo._limb(sk, _b["thigh_l"], _b["calf_l"], _b["foot_l"], a, fwd, wr)
			mo._limb(sk, _b["thigh_r"], _b["calf_r"], _b["foot_r"], b, fwd, wr)
		mo._tip(sk, _b["spine_01"], up, fwd, _rn[0] * wr)
		mo._tip(sk, _b["Head"], up, fwd, -_rn[0] * 0.85 * wr)
		mo._yaw(sk, _b["spine_02"], up, clampf(step, -0.8, 0.8) * _rn[2] * wr)
		mo._yaw(sk, _b["Head"], up, -clampf(step, -0.8, 0.8) * _rn[2] * wr)
		var free: float = wr * smoothstep(0.5, 1.1, mo._shot)
		if _rn[4] > 0.0:
			for s in ["l", "r"]:
				var k := 1.0 if s == "l" else -1.0
				var ua := sk.get_bone_global_pose(mo._b["upperarm_" + s])
				ua.basis = Basis(fwd, k * _rn[4] * free) * ua.basis
				sk.set_bone_global_pose(mo._b["upperarm_" + s], ua)
		if _rn[5] > 0.0 and free > 0.01:
			for s in ["l", "r"]:
				if s == "r" and model.weapon == "spin":
					continue
				mo._reach(sk, s, up, fwd, left if s == "l" else -left, Vector3(-0.62 + 0.06 * _roll, -0.58, 0.30), free * _rn[5])
	if absf(_turn) > 0.003 or absf(_nod) > 0.003:
		for n in [["spine_01", 0.35], ["spine_02", 0.35], ["spine_03", 0.30]]:
			mo._yaw(sk, _b[n[0]], up, _turn * n[1])
		mo._yaw(sk, _b["Head"], up, -_turn * 0.8)
		mo._tip(sk, _b["spine_01"], up, fwd, _nod)
		mo._tip(sk, _b["Head"], up, fwd, -_nod * 0.6)
	if _hw > 0.01:
		_do_habit(sk, mo, up, fwd, left, smoothstep(0.0, 1.0, _hw))

var _pose: Array = [null, null, 0.0, 0.0, 0.0, null]
func _do_habit(sk: Skeleton3D, mo, up: Vector3, fwd: Vector3, left: Vector3, w: float) -> void:
	var h: Array = HABITS[model.look_id]
	if _habit >= 0.0:   # (going back: the last pose fades)
		var keys: Array = h[1]
		var f: float = _habit / h[0]
		var i := 0
		while i + 1 < keys.size() and f > keys[i + 1][0]:
			i += 1
		var a: Array = keys[i]
		var b: Array = keys[mini(i + 1, keys.size() - 1)]
		var k := smoothstep(0.0, 1.0, (f - a[0]) / maxf(b[0] - a[0], 0.001)) if a != b else 1.0
		for n in 6:
			if a[n + 1] == null or b[n + 1] == null:
				_pose[n] = b[n + 1] if a[n + 1] == null else a[n + 1]
			else:
				_pose[n] = lerp(a[n + 1], b[n + 1], k)
	if mo.bow != null:   # (he looks out with his shoulders too: the arm goes round with the head)
		for n in ["spine_02", "spine_03"]:
			mo._yaw(sk, _b[n], up, _pose[2] * 0.25 * w)
		mo._yaw(sk, _b["neck_01"], up, _pose[2] * 0.2 * w)
	mo._yaw(sk, _b["Head"], up, _pose[2] * (0.3 if mo.bow != null else 1.0) * w)
	mo._tip(sk, _b["Head"], up, fwd, _pose[3] * w)
	mo._tip(sk, _b["Head"], up, left, _pose[4] * w)
	if _pose[0] != null:
		mo._reach(sk, "r", up, fwd, -left, _pose[0], w)
	if _pose[1] != null:
		mo._reach(sk, "l", up, fwd, left, _pose[1], w)
	if _pose[5] != null:
		var d: Vector3 = _pose[5]
		mo._hand(sk, (fwd * d.x + up * d.y - left * d.z).normalized(), w)
		mo._wrist(sk, w)
		mo._ease_wrist(sk, "r", w)
	elif h.size() > 2:   # up out of her hand, round, and caught (2026-12-31: her whole hand went round, three times)
		mo._hand(sk, (up + fwd * 0.35).normalized(), w)
		_toss(sk, mo.knife, up, left, (_habit / h[0] - 0.36) / 0.24 if _habit >= 0.0 else 0.0, float(h[2]))

const TOSS_UP := 0.42   # metres
var _knife_at = null
func _toss(sk: Skeleton3D, knife: Node3D, up: Vector3, left: Vector3, u: float, turns: float) -> void:
	if knife == null or not is_instance_valid(knife):
		return
	if _knife_at == null:
		_knife_at = knife.transform
	knife.transform = _knife_at
	if u <= 0.0 or u >= 1.0:
		return
	var hand := sk.get_bone_global_pose(sk.find_bone("hand_r"))
	var it: Transform3D = hand * (_knife_at as Transform3D)
	var c := hand * ((_knife_at as Transform3D).origin)
	var arm: float = sk.get_bone_global_pose(sk.find_bone("hand_r")).origin.distance_to(sk.get_bone_global_pose(sk.find_bone("lowerarm_r")).origin)
	var turn := Basis(left.normalized(), TAU * turns * u)
	it = Transform3D(turn, c - turn * c + up * (4.0 * TOSS_UP * u * (1.0 - u) * arm / 0.25)) * it
	knife.transform = hand.affine_inverse() * it

## Runs after everything else
class Settle extends SkeletonModifier3D:
	const BONES := ["spine_01", "spine_02", "spine_03", "neck_01", "Head", "clavicle_l", "upperarm_l", "lowerarm_l", "hand_l",
		"clavicle_r", "upperarm_r", "lowerarm_r", "hand_r", "thigh_l", "calf_l", "foot_l", "thigh_r", "calf_r", "foot_r"]
	const FREE := 0.16        # radians a bone may turn in a 60th of a second before it counts as a jump
	const EASE := 17.0        # how fast a jump is made up for (per second)
	const TRUNK := [0.150, 0.125]   # half the width and depth of a body that hands and weapons go round (metres)
	var model: Node3D
	var _i := PackedInt32Array()
	var _in: Array[Quaternion] = []
	var _out: Array[Quaternion] = []
	var _off := PackedVector3Array()     # what is still to be made up for: a turn (axis times angle)...
	var _off_v := PackedVector3Array()   # ...and how fast it goes: it starts at the speed the bone had
	var _fast := PackedFloat32Array()
	var _moved := PackedVector3Array()
	var _hips := -1
	var _hip_in := Vector3.ZERO
	var _hip_off := Vector3.ZERO
	var _hip_v := Vector3.ZERO
	var _first := true
	var _gap := 0

	func setup(hm: Node3D) -> bool:
		model = hm
		for n: String in BONES:
			var i: int = hm.skeleton.find_bone(n)
			if i < 0:
				return false
			_i.append(i)
			_in.append(Quaternion())
			_out.append(Quaternion())
			_off.append(Vector3.ZERO)
			_off_v.append(Vector3.ZERO)
			_fast.append(0.0)
			_moved.append(Vector3.ZERO)
		_hips = hm.skeleton.find_bone("pelvis")
		return true

	static func _vec(q: Quaternion) -> Vector3:
		if q.w < 0.0:
			q = -q
		var s := Vector3(q.x, q.y, q.z)
		var l := s.length()
		return s * 2.0 if l < 0.0001 else s / l * 2.0 * atan2(l, q.w)

	static func _quat(v: Vector3) -> Quaternion:
		var a := v.length()
		return Quaternion(v / a, a) if a > 0.0001 else Quaternion()

	func _process_modification() -> void:
		var sk := get_skeleton()
		if sk == null or model == null:
			return
		if model.look_id != "sellsword" and model.look_id != "bulwark" and model._state != "dead":   # (those have hero_heavy.gd)
			_clear(sk)
		var dt := clampf(get_process_delta_time(), 0.0005, 0.05)
		var now := Engine.get_process_frames()
		if now - _gap > 3:   # (hidden for a while)
			_first = true
		_gap = now
		var keep := exp(-EASE * dt)
		var free := FREE * dt * 60.0
		var mo = model.motion
		var whip: bool = mo != null and (mo.throwing() or (mo._shot < 0.16 and model.weapon in ["cleave", "slam"]))   # (a throw or a blow snaps: it isn't a jump to smooth over)
		for k in _i.size():
			var cur := sk.get_bone_pose_rotation(_i[k]).normalized()
			if _first:
				_off[k] = Vector3.ZERO
				_off_v[k] = Vector3.ZERO
				_fast[k] = 0.0
			else:
				var d := _in[k].angle_to(cur)
				if d > (3.0 if whip and k < 13 else free) + _fast[k] * dt * 1.6:   # a jump: carry on from where it was, as fast as it went
					_off[k] = _vec((_out[k] * cur.inverse()).normalized())
					_off_v[k] = _moved[k].limit_length(14.0)
					d = 0.0
				_fast[k] = d / dt
				if _off[k] != Vector3.ZERO:   # a spring without a swing, worked out exactly
					var x := _off_v[k] + _off[k] * EASE
					_off[k] = (_off[k] + x * dt) * keep
					_off_v[k] = x * keep - _off[k] * EASE
					if _off[k].length_squared() < 0.00001 and _off_v[k].length_squared() < 0.001:
						_off[k] = Vector3.ZERO
			_in[k] = cur
			if _off[k] != Vector3.ZERO:
				cur = (_quat(_off[k]) * cur).normalized()
				sk.set_bone_pose_rotation(_i[k], cur)
			_moved[k] = Vector3.ZERO if _first else _vec((cur * _out[k].inverse()).normalized()) / dt
			_out[k] = cur
		var at := sk.get_bone_pose_position(_hips)
		var unit := 1.0 / maxf(sk.global_basis.get_scale().x, 0.0001)
		if _first:
			_hip_off = Vector3.ZERO
		else:
			var step := at - _hip_in
			if (step - _hip_v * dt).length() > 0.035 * unit * dt * 60.0:
				_hip_off = (_hip_in + _hip_off) - at
				step = Vector3.ZERO
			_hip_v = step / dt
			_hip_off *= keep
		_hip_in = at
		if _hip_off.length() > 0.0005 * unit:
			sk.set_bone_pose_position(_hips, at + _hip_off)
		var heavy = mo._cuts() if mo != null and model.weapon == "cleave" else null
		if heavy != null:
			heavy.tidy(sk, mo, "r")
		if heavy != null:
			heavy.tidy(sk, mo, "l")
		if mo != null and mo.host != null:
			_step(sk, mo, unit, dt)
		if mo != null and mo.bow != null:
			mo.hold_on(sk)
		if mo != null:
			_sole(sk, mo)
		_first = false

	## No foot goes through the floor: leaning into a run pushed the front one 10 cm under (2027-01-01)
	var _balls := PackedInt32Array()
	func _sole(sk: Skeleton3D, mo) -> void:
		if not model._state in ["run", "idle", "step", "charge"]:
			return
		if _balls.is_empty():
			_balls = [sk.find_bone("ball_l"), sk.find_bone("ball_r")]
		var big: float = maxf(model.global_basis.get_scale().y, 0.01)
		var inv := sk.global_basis.orthonormalized().inverse()
		var up := (inv * Vector3.UP).normalized()
		var fwd: Vector3 = (inv * model.global_basis.z).normalized()
		for i in 2:
			if _balls[i] < 0:
				continue
			var s: String = ["l", "r"][i]
			var foot: int = mo._b["foot_" + s]
			var at := sk.get_bone_global_pose(foot)
			var low := minf((sk.global_transform * sk.get_bone_global_pose(_balls[i]).origin).y, (sk.global_transform * at.origin).y - 0.06 * big)
			var under: float = model.global_position.y + 0.015 * big - low
			if under > 0.002:
				mo._limb(sk, mo._b["thigh_" + s], mo._b["calf_" + s], foot, at.origin + up * minf(under, 0.3 * big) / maxf(sk.global_basis.get_scale().x, 0.0001), fwd, 1.0)
				mo._keep(sk, foot, at.basis)

	## A foot that has to go somewhere is lifted on its way (stopping, turning on the spot): it slid there
	const LIFT := 0.12      # metres
	var _feet := [Vector3.INF, Vector3.INF]
	var _lift := [0.0, 0.0]
	func _step(sk: Skeleton3D, mo, unit: float, dt: float) -> void:
		var stand: bool = model._state == "idle" and mo._v.length() < 3.0
		var to_w := sk.global_transform
		var go := [0.0, 0.0]
		for i in 2:
			var at: Vector3 = to_w * sk.get_bone_global_pose(mo._b[["foot_l", "foot_r"][i]]).origin
			if stand and _feet[i] != Vector3.INF:
				var d: Vector3 = at - _feet[i]
				go[i] = Vector2(d.x, d.z).length() / dt
			_feet[i] = at
		for i in 2:
			var want := clampf((go[i] - 0.25) * 0.09, 0.0, LIFT)
			if go[i] < go[1 - i]:   # (one at a time)
				want *= 0.25
			_lift[i] = lerpf(_lift[i], want, 1.0 - exp(-22.0 * dt))
			if _lift[i] > 0.004:
				var s: String = ["l", "r"][i]
				var inv := sk.global_basis.orthonormalized().inverse()
				var foot := sk.get_bone_global_pose(mo._b["foot_" + s])
				mo._limb(sk, mo._b["thigh_" + s], mo._b["calf_" + s], mo._b["foot_" + s], foot.origin + inv * Vector3.UP * _lift[i] * unit, inv * mo._facing(), 1.0)
				mo._keep(sk, mo._b["foot_" + s], foot.basis)

	## Hands, forearms and what they hold go round the body, and nothing they hold goes into the ground
	func _clear(sk: Skeleton3D) -> void:
		var mo = model.motion
		var inv := sk.global_basis.orthonormalized().inverse()
		var up := (inv * Vector3.UP).normalized()
		var fwd: Vector3 = (inv * mo._facing()).normalized()
		var left := up.cross(fwd).normalized()
		var unit := 1.0 / maxf(sk.global_basis.get_scale().x, 0.0001)
		var low := sk.get_bone_global_pose(_hips).origin
		var high := sk.get_bone_global_pose(mo._b["spine_03"]).origin
		for s: String in ["l", "r"]:
			var ua: int = mo._b["upperarm_" + s]
			var la: int = mo._b["lowerarm_" + s]
			var ha: int = mo._b["hand_" + s]
			for go in 2:
				var hp := sk.get_bone_global_pose(ha).origin
				var el := sk.get_bone_global_pose(la).origin
				if not _push(sk, ua, [el.lerp(hp, 0.5), hp], 0.045, low, high, fwd, left, unit):
					break
			if model.held[s].is_empty() or model.weapon == "bow":
				continue
			for go in 2:
				var hx := sk.get_bone_global_pose(ha)
				var pts := []
				for q in model.held[s]:
					pts.append(hx * (q as Vector3))
				if not _push(sk, ha, pts, 0.03, low, high, fwd, left, unit):
					break
			var hx := sk.get_bone_global_pose(ha)
			var floor_y := model.global_position.y + 0.04
			var deep := 0.0
			var tip := Vector3.ZERO
			for q in model.held[s]:
				var p: Vector3 = hx * (q as Vector3)
				var y := (sk.global_transform * p).y
				if floor_y - y > deep:
					deep = floor_y - y
					tip = p
			if deep > 0.005 and model._state in ["idle", "run", "charge", "step"]:
				var from := tip - hx.origin
				var to := from + up * deep * unit
				if from.length() > 0.05 * unit:
					hx.basis = Basis(Quaternion(from.normalized(), to.normalized())) * hx.basis
					sk.set_bone_global_pose(ha, hx)

	func _push(sk: Skeleton3D, bone: int, pts: Array, r: float, low: Vector3, high: Vector3, fwd: Vector3, left: Vector3, unit: float) -> bool:
		var a := sk.get_bone_global_pose(bone)
		var line := high - low
		var worst := 0.004
		var from := Vector3.ZERO
		var to := Vector3.ZERO
		for p: Vector3 in pts:
			var t := (p - low).dot(line) / line.length_squared()
			if t < -0.15 or t > 1.25:
				continue
			var d := p - (low + line * t)
			var q := Vector2(d.dot(left) / unit / (TRUNK[0] + r), d.dot(fwd) / unit / (TRUNK[1] + r))
			var l := q.length()
			if l >= 1.0 or (p - a.origin).length() < 0.10 * unit:
				continue
			var n := q / l if l > 0.05 else Vector2(0, 1)
			var o := (left * n.x * (TRUNK[0] + r) + fwd * n.y * (TRUNK[1] + r)) * (1.0 - l) * unit
			if o.length() / unit > worst:
				worst = o.length() / unit
				from = p - a.origin
				to = from + o
		if from == Vector3.ZERO:
			return false
		a.basis = Basis(Quaternion(from.normalized(), to.normalized())) * a.basis
		sk.set_bone_global_pose(bone, a)
		return true
