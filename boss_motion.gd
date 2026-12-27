extends MeshyRig
## How the Crystal Warden and the Lantern Keeper move (2026-12-26): boss_motion_warden.gd, boss_motion_keeper.gd.
## Their models (tools/blender/boss_warden.py, boss_keeper.py) bring real bones and three pictures each.
## Every frame is put together from layers, so nothing snaps:
##   how it stands and walks (_stand, each boss its own)  +  the move under way (CLIPS)  +  hits  +  what hangs and swings
## A move is a list of key poses. Bones further out follow a moment later (LAG), which is the follow-through.
## Only pose names and seconds go over the network (enemy.gd art_pose): every screen moves its own copy and makes
## the sparks, dust and shaking that belong to it (cues).
##
## Angles are in degrees round the world's axes as the boss faces +Z: x+ leans forward (and lifts an arm back,
## x- lifts it to the front), y+ turns to its left, z+ takes the left arm out. "@bone" moves it (metres),
## "#bone" makes it bigger (0 = as it is, -1 = gone).

const CrystalFx := preload("res://crystal_fx.gd")
const LAG := {"spine": 0.015, "chest": 0.03, "clav": 0.035, "neck": 0.05, "head": 0.07, "arm": 0.04, "fore": 0.065, "hand": 0.09, "fing": 0.11, "claw": 0.13, "thumb": 0.11, "halo": 0.05, "tip": 0.12, "hat": 0.09, "jaw": 0.03}

static var _mats := {}
static var _sets := {}               # script -> {clip: [channels, values per key, keys]}

var own_weight := true               # (enemy.gd: no swelling and squashing of the whole body)
var death_secs := 3.0
var N := 0
var ix := {}                         # bone name -> number
var par: PackedInt32Array
var off: PackedVector3Array          # from its parent, standing still (model axes)
var rest: PackedVector3Array         # where it is, standing still
var _pre: Array[Quaternion] = []
var _post: Array[Quaternion] = []
var _loc: PackedVector3Array
var lag: PackedFloat32Array
var r: PackedVector3Array            # this frame's turns and moves
var m: PackedVector3Array
var g: PackedVector3Array            # ...and sizes (x: how much bigger)
var W: Array[Quaternion] = []        # how each bone is turned in the model (from standing still)
var P: PackedVector3Array            # where each bone is in the model
var _lay: PackedVector3Array         # the move's share, 3 x N channels: turns, moves, sizes
var _snap: PackedVector3Array
var _snap_t := 1.0
var _blend := 0.15
var _live: PackedInt32Array
var _own: PackedInt32Array           # which channel is where in the clip (-1: not in it)
var _clip := ""
var _set: Array = []
var _times: PackedFloat32Array
var _clip_t := 0.0
var _clip_end := 0.0
var _cues: Array = []                # [when, what]
var mesh_i: MeshInstance3D
var t := 0.0
var vel := Vector3.ZERO              # how it moves (model axes, m/s)
var _vel_was := Vector3.ZERO
var acc := Vector3.ZERO
var turn := 0.0                      # how fast it turns (rad/s)
var _yaw_was := 0.0
var _at := Vector3.INF
var look := Vector2.ZERO             # to its hero: yaw, pitch
var _look_at_t := 0.0
var _hero: Node3D
var _look_yaw := INF                 # a beam it follows (world yaw)
var _look_yaw_t := 0.0
var _aiming := 0.0
var _busy := 0.0                     # 1 while a move is under way: how he stands gives way to it
var _limbs: PackedInt32Array
var _due: Array = []
var heat := 1.0                      # how bright it glows
var heat_to := 1.0
var _heat_cue := 0.0
var _hit := 0.0
var _hurt := 0.0
var _gone := 0.0
var _veil := 0.0
var _veil_to := 0.0
var _pushed := Vector3.ZERO          # rocked by a hit: turn (x, z) and its speed
var _pushed_v := Vector3.ZERO
var _swings := 0
var alive := true

# ---- what each boss brings ----
func _file() -> String: return ""
func _name() -> String: return ""
func _clips() -> Dictionary: return {}
func _made() -> void: pass
func _stand(_delta: float) -> void: pass
func _place(_i: int) -> bool: return false     # true: it has put this bone itself (W, P)
func _cue(_what: String) -> void: pass
func _settle(_delta: float) -> void: pass
func _shape() -> void: pass                    # last word on r, m, g before the bones are placed
func _swing_name(which: float) -> String: return "swing_r" if which < 0.0 else "swing_l"

static func ready_files(n: String) -> Array:
	return ["res://models/enemies/%s.glb" % n, "res://textures/bosses/%s_color.webp" % n, "res://textures/bosses/%s_normal.webp" % n, "res://textures/bosses/%s_mask.webp" % n]

func setup(_id: String, _height: float) -> bool:
	spec = {"r_torso": 0.0}
	if not ResourceLoader.exists(_file()):
		return false
	_root = (load(_file()) as PackedScene).instantiate()
	add_child(_root)
	skeleton = _root.find_children("*", "Skeleton3D", true, false)[0]
	mesh_i = _root.find_children("*", "MeshInstance3D", true, false)[0]
	mesh_i.material_override = _mat(_name())
	mesh_i.custom_aabb = AABB(Vector3(-4.5, -1.0, -4.5), Vector3(9, 9.5, 9))
	N = skeleton.get_bone_count()
	par.resize(N); lag.resize(N)
	off.resize(N); rest.resize(N); _loc.resize(N); r.resize(N); m.resize(N); g.resize(N); P.resize(N)
	W.resize(N); _pre.resize(N); _post.resize(N)
	_lay.resize(N * 3)
	_snap.resize(N * 3)
	_own.resize(N * 3)
	_own.fill(-1)
	var up := _root.global_transform.affine_inverse() * skeleton.global_transform if is_inside_tree() else _to_root(skeleton)
	for i in N:
		var bn := skeleton.get_bone_name(i)
		ix[bn] = i
		par[i] = skeleton.get_bone_parent(i)
		var gr := up * skeleton.get_bone_global_rest(i)
		rest[i] = gr.origin
		off[i] = gr.origin - (rest[par[i]] if par[i] >= 0 else Vector3.ZERO)
		var above := (up * skeleton.get_bone_global_rest(par[i])).basis.get_rotation_quaternion() if par[i] >= 0 else up.basis.get_rotation_quaternion()
		_pre[i] = above.inverse()
		_post[i] = gr.basis.get_rotation_quaternion()
		_loc[i] = skeleton.get_bone_rest(i).origin
		lag[i] = LAG.get(bn.get_slice("_", 0), 0.0)
		P[i] = gr.origin
		W[i] = Quaternion.IDENTITY
	if not _sets.has(_name()):
		_sets[_name()] = _compile(_clips())
	for q in ["arm_l", "arm_r", "fore_l", "fore_r", "hand_l", "hand_r"]:
		_limbs.append(ix[q])
	_made()
	reuse()
	return true

func _to_root(n: Node3D) -> Transform3D:
	var xf := Transform3D()
	var c: Node = n
	while c != null and c != _root:
		xf = (c as Node3D).transform * xf
		c = c.get_parent()
	return xf

static func _mat(n: String) -> ShaderMaterial:
	if not _mats.has(n):
		var sm := ShaderMaterial.new()
		sm.shader = load("res://shaders/boss_body.gdshader")
		for k in ["color", "normal", "mask"]:
			sm.set_shader_parameter("tex_" + k, load("res://textures/bosses/%s_%s.webp" % [n, k]))
		_mats[n] = sm
	return _mats[n]

## Every clip once, for all bosses of a kind: which bones it moves and to where at each key
func _compile(clips: Dictionary) -> Dictionary:
	var out := {}
	for id: String in clips:
		var keys: Array = clips[id]["keys"]
		var chan := {}
		for k: Array in keys:
			for b: String in k[2]:
				chan[_channel(b)] = true
		var list := PackedInt32Array(chan.keys())
		var vals: Array = []
		for k: Array in keys:
			var v := PackedVector3Array()
			v.resize(list.size())
			for b: String in k[2]:
				var a = k[2][b]
				var q := Vector3(a, 0, 0) if not a is Array else Vector3(a[0], a[1], a[2])
				v[list.find(_channel(b))] = q if b[0] in "@#" else q * (PI / 180.0)
			vals.append(v)
		out[id] = [list, vals, keys, clips[id].get("cues", []), clips[id].get("blend", 0.14)]
	return out

func _channel(b: String) -> int:
	if b[0] == "@":
		return ix[b.substr(1)] + N
	if b[0] == "#":
		return ix[b.substr(1)] + N * 2
	return ix[b]

# ---------------- Told from outside (the same calls as MeshyRig) ----------------
func reuse() -> void:
	_state = "idle"
	_dead_t = -1.0
	alive = true
	_lay.fill(Vector3.ZERO)
	_snap.fill(Vector3.ZERO)
	_live.clear()
	_clip = ""
	_set = []
	_at = Vector3.INF
	_gone = 0.0
	_show()

func set_state(st: String) -> void:
	if st == "dead" and _state != "dead":
		_dead_t = 0.0
		alive = false
		play("die", 1.0)
	_state = st

func attack(period: float = 0.6, hit_at: float = 0.22) -> void:
	_swings += 1
	play(_swing_name([-1.0, 1.0, 0.0][_swings % 3]), maxf(hit_at, 0.2) if hit_at < period else period * 0.6)

func pose(id: String, secs: float) -> void:
	if not alive:
		return
	play(id if _sets[_name()].has(id) else _instead(id), secs)

func _instead(_id: String) -> String:
	return ""

func play(id: String, secs: float) -> void:
	var set_: Array = _sets[_name()].get(id, [])
	if set_.is_empty():
		return
	_snap = _lay.duplicate()
	for c in _live:   # (after a full turn: no turning back)
		if c < N:
			_snap[c].y = wrapf(_snap[c].y, -PI, PI)
	var live := {}
	for c in _live:
		live[c] = true
	_own.fill(-1)
	_set = set_
	for i in _set[0].size():
		live[_set[0][i]] = true
		_own[_set[0][i]] = i
	_live = PackedInt32Array(live.keys())
	_clip = id
	_clip_t = 0.0
	_snap_t = 0.0
	_blend = minf(_set[4], secs * 0.6)
	_times.clear()
	for k: Array in _set[2]:
		_times.append(_when(k[0], k[1], secs))
	_clip_end = _times[-1] + 0.2
	_cues.clear()
	for q: Array in _set[3]:
		_cues.append([_when(q[0], q[1], secs), q[2]])

## "a" seconds from the start, "w" share of the wind-up, "e" seconds after the blow
static func _when(kind: String, x: float, secs: float) -> float:
	return x if kind == "a" else (x * secs if kind == "w" else secs + x)

func rock(k: Vector2) -> void:
	_pushed_v += Vector3(k.y, 0, k.x) * 5.0

## A hit: a flash of its own light, not a sheet of colour over it
func flash(_on := true) -> void:
	_hit = 1.0

func veil(on: bool) -> void:
	_veil_to = 1.0 if on else 0.0

## Its entrance (boss_intro.gd)
func enter(secs: float) -> void:
	play("enter", secs)
	_snap_t = 1.0
	_snap.fill(Vector3.ZERO)

## The entrance is over, maybe skipped: up at once
func entered() -> void:
	if _clip == "enter" and _clip_t < 2.0:
		_snap = _lay.duplicate()
		_snap_t = 0.0
		_blend = 0.3
		_clip_t = 2.0

## A beam it holds points this way (boss_beam.gd): body and arm go with it
func beam_from(_middle: bool) -> Vector3:   # where its light leaves (world)
	return global_position + Vector3(0, 3, 0)

func follow(yaw: float) -> void:
	_look_yaw = yaw
	_look_yaw_t = 0.15

func in_world() -> bool:   # (not on the round intro's card, nor in a menu)
	return is_inside_tree() and get_viewport() == get_tree().root

# ---------------- Every frame ----------------
func _process(delta: float) -> void:
	if skeleton == null or not is_inside_tree() or not is_visible_in_tree():
		return
	delta = minf(delta, 0.1)
	_acc += delta
	var cam := get_viewport().get_camera_3d()
	if alive and cam != null and _acc < 0.05 and in_world() and not cam.is_position_in_frustum(global_position + Vector3(0, 3, 0)) and cam.global_position.distance_to(global_position) > 12.0:
		return   # (behind you: 20 times a second will do)
	delta = _acc
	_acc = 0.0
	t += delta
	_sense(delta)
	r.fill(Vector3.ZERO)
	m.fill(Vector3.ZERO)
	g.fill(Vector3.ZERO)
	if _dead_t >= 0.0:
		_dead_t += delta
	_busy = move_toward(_busy, 1.0 if _clip != "" and _clip_t < _clip_end - 0.45 else 0.0, delta * 5.0)
	_stand(delta)
	if _busy > 0.0:
		for i in _limbs:
			if _own[i] >= 0:
				r[i] *= 1.0 - 0.85 * _busy
	_aiming = move_toward(_aiming, 1.0 if _look_yaw_t > 0.0 else 0.0, delta * 5.0)
	r[ix["hips"]].y += look.x * 0.45 * _aiming   # (all of him turns with his beam)
	_tick_clip(delta)
	_pushed_v += (-_pushed * 150.0 - _pushed_v * 13.0) * minf(delta, 0.04)
	_pushed = (_pushed + _pushed_v * minf(delta, 0.04)).limit_length(0.35)
	r[ix["chest"]] += _pushed
	r[ix["head"]] += _pushed * 0.8
	_write()
	while not _due.is_empty():   # (now that everything is where it belongs)
		_cue(_due.pop_front())
	_settle(delta)
	_glow(delta)

func _sense(delta: float) -> void:
	var xf := get_global_transform_interpolated() if in_world() else global_transform
	var yaw := xf.basis.get_euler().y
	if _at == Vector3.INF or _at.distance_to(xf.origin) > 3.0:   # (new here, or stepped through the dark)
		_at = xf.origin
		_yaw_was = yaw
		_landed_here()
	var v := xf.basis.orthonormalized().inverse() * ((xf.origin - _at) / delta)
	_at = xf.origin
	vel = vel.lerp(v.limit_length(20.0), 1.0 - exp(-delta * 12.0))
	acc = acc.lerp((vel - _vel_was) / delta, 1.0 - exp(-delta * 10.0)).limit_length(40.0)
	_vel_was = vel
	turn = lerpf(turn, clampf(angle_difference(_yaw_was, yaw) / delta, -6.0, 6.0), 1.0 - exp(-delta * 10.0))
	_yaw_was = yaw
	_look_at_t -= delta
	_look_yaw_t -= delta
	if _look_at_t <= 0.0:
		_look_at_t = 0.4
		_hero = Player.nearest_living(get_tree(), global_position) if in_world() else null
	var want := Vector2(0.18 * sin(t * 0.5), 0.0)
	if _look_yaw_t > 0.0:
		want = Vector2(clampf(angle_difference(yaw, _look_yaw), -1.5, 1.5), 0.0)
	elif is_instance_valid(_hero) and alive:
		var o := _hero.global_position + Vector3(0, 1.2, 0) - xf.origin
		want = Vector2(clampf(angle_difference(yaw, atan2(o.x, o.z)), -1.1, 1.1), clampf(atan2(4.0 - o.y, Vector2(o.x, o.z).length() + 0.5), -0.3, 0.7))
	look = look.lerp(want, 1.0 - exp(-delta * (16.0 if _look_yaw_t > 0.0 else 4.5)))

func _landed_here() -> void:
	pass

func _tick_clip(delta: float) -> void:
	if _live.is_empty():
		return
	_clip_t += delta
	_snap_t += delta
	while not _cues.is_empty() and _clip_t >= float(_cues[0][0]):
		_due.append(_cues.pop_front()[1])
	var over := _clip == "" or _clip_t >= _clip_end
	var k := 1.0 if _blend <= 0.0 else smoothstep(0.0, 1.0, _snap_t / _blend)
	for c in _live:
		var v := Vector3.ZERO
		var j := _own[c]
		if j >= 0 and not over:
			v = _value(j, _clip_t + 0.05 - (lag[c % N] if c < N else 0.0))
		elif j >= 0:
			v = _set[1][-1][j]
		if k < 1.0:
			v = _snap[c].lerp(v, k)
		_lay[c] = v
		if c < N:
			r[c] += v
		elif c < N * 2:
			m[c - N] += v
		else:
			g[c - N * 2] += v
	if over and k >= 1.0 and alive:
		if _clip != "":
			_clip = ""

func _value(j: int, at: float) -> Vector3:
	var vals: Array = _set[1]
	var n := _times.size()
	if at <= _times[0]:
		return vals[0][j]
	for i in range(1, n):
		if at < _times[i]:
			var u := (at - _times[i - 1]) / maxf(_times[i] - _times[i - 1], 0.001)
			match _set[2][i][3] if _set[2][i].size() > 3 else "io":
				"in": u = u * u * u
				"out": u = 1.0 - pow(1.0 - u, 3.0)
				"back": u = 1.0 + 2.2 * pow(u - 1.0, 3.0) + 1.2 * pow(u - 1.0, 2.0)
				"line": pass
				_: u = u * u * (3.0 - 2.0 * u)
			return (vals[i - 1][j] as Vector3).lerp(vals[i][j], u)
	return vals[n - 1][j]

## Turns and moves -> where every bone is, and into the skeleton
func _write() -> void:
	_shape()
	for i in N:
		var p := par[i]
		if p < 0:
			W[i] = Quaternion.from_euler(r[i])
			P[i] = off[i] + m[i]
		elif _place(i):   # (it says where: so the bone moves there)
			var by := W[p].inverse() * (P[i] - P[p]) - off[i]
			m[i] = by if by.length_squared() > 0.0001 else Vector3.ZERO
		else:
			var q := r[i]
			W[i] = W[p] if q == Vector3.ZERO else W[p] * Quaternion.from_euler(q)
			P[i] = P[p] + W[p] * ((off[i] + m[i]) * (1.0 + g[p].x) if g[p].x != 0.0 else off[i] + m[i])
		var above := W[p] if p >= 0 else Quaternion.IDENTITY
		var turn_ := above.inverse() * W[i]
		skeleton.set_bone_pose_rotation(i, _pre[i] * turn_ * _post[i])
		if m[i] != Vector3.ZERO or _moved.get(i, false):
			_moved[i] = m[i] != Vector3.ZERO
			skeleton.set_bone_pose_position(i, _loc[i] + _pre[i] * m[i])
		if g[i].x != 0.0 or _sized.get(i, false):
			_sized[i] = g[i].x != 0.0
			skeleton.set_bone_pose_scale(i, Vector3.ONE * maxf(0.001, 1.0 + g[i].x))
var _moved := {}
var _sized := {}

func _glow(delta: float) -> void:
	_heat_cue = move_toward(_heat_cue, 0.0, delta * 2.5)
	heat = lerpf(heat, heat_to, 1.0 - exp(-delta * 7.0))
	_hit = move_toward(_hit, 0.0, delta * 7.0)
	_veil = move_toward(_veil, _veil_to, delta * 2.2)
	_show()

var _shown := PackedFloat32Array([-1, -1, -1, -1])
func _show() -> void:
	if mesh_i == null:
		return
	var now := [heat + _heat_cue, _hit, _veil, _gone]
	for i in 4:   # (only what changed)
		if absf(_shown[i] - float(now[i])) > 0.008 or (float(now[i]) == 0.0 and _shown[i] != 0.0):
			_shown[i] = now[i]
			mesh_i.set_instance_shader_parameter(["heat", "hit", "veil", "gone"][i], now[i])

# ---------------- Helpers ----------------
## A bone in the world (this frame's pose)
func spot(bone: String, extra := Vector3.ZERO) -> Vector3:
	var i: int = ix[bone]
	return get_global_transform_interpolated() * (P[i] + W[i] * extra) if in_world() else global_transform * (P[i] + W[i] * extra)

## The upper bone a, the lower b and the foot c so that c stands at `to` (model space), bent towards `pole`
func _leg(a: int, b: int, c: int, to: Vector3, pole: Vector3, foot: Quaternion) -> void:
	var p := par[a]
	var h := P[p] + W[p] * (off[a] + m[a])
	var l1 := off[b].length()
	var l2 := off[c].length()
	var d := to - h
	var far := clampf(d.length(), absf(l1 - l2) + 0.02, (l1 + l2) * 0.998)
	d = d.normalized()
	var x := (l1 * l1 - l2 * l2 + far * far) / (2.0 * far)
	var y := sqrt(maxf(0.0, l1 * l1 - x * x))
	var side := (pole - d * pole.dot(d)).normalized()
	var knee := h + d * x + side * y
	var end := h + d * far
	P[a] = h
	W[a] = Quaternion(off[b].normalized(), (knee - h).normalized())
	P[b] = knee
	W[b] = Quaternion(W[a] * off[c].normalized(), (end - knee).normalized()) * W[a]
	P[c] = end
	W[c] = foot

## Shakes this screen, less the further away it is
func shake(k: float, reach: float = 22.0) -> void:
	if not in_world():
		return
	var main = get_tree().current_scene
	var p = main.get("player") if main != null else null
	if p != null and is_instance_valid(p):
		p.trauma = minf(1.0, p.trauma + k * clampf(1.0 - global_position.distance_to(p.global_position) / reach, 0.0, 1.0))

func world() -> Node:
	return get_tree().current_scene

func flare(k: float) -> void:
	_heat_cue = maxf(_heat_cue, k * 0.5)
