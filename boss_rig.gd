extends MeshyRig
## The skeleton and the way of moving of the big rigged bosses (tools/blender/boss_flesh.py), 2026-12-26.
## boss_motion_matriarch.gd and boss_motion_king.gd say what each of their moves looks like; this does the rest:
##   legs    every foot is planted on the ground and stays there until it steps; knees and elbows are worked out (IK)
##   moves   a clip is a few key poses. A key's time: 0..1 is the wind-up (1 = the blow lands), past 1 is seconds after it.
##           What a clip doesn't mention goes on as before. From one to the next it always blends
##   life    breath, weight, a look at the nearest hero, hits that rock it, threads and cloth on springs, the glow (heat)
## Called just like MeshyRig (enemy.gd): set_state, pose, attack, rock. Every screen moves its own.
## Dust, sound and light of a move are made here too, on every screen (never sent over the network).

const SHADER := preload("res://shaders/boss_skin.gdshader")
const DETAIL := "res://textures/boss_detail.png"
const CRUST := "res://textures/boss_crust.png"
## What a pose can say besides the turn of a bone (degrees: bow, turn, tilt), in metres from between its feet:
##   at hips moved by; hl hr wrists; rl rr turn of the hands; fl fr ankles; pl pr where the elbows point;
##   wd we the weapon's way and its edge; go x: both hands on it, y: heat, z: trembling; pf x: what swells on it
const EXTRA := ["at", "hl", "hr", "rl", "rr", "fl", "fr", "pl", "pr", "wd", "we", "go", "pf"]
enum { AT, HL, HR, RL, RR, FL, FR, PL, PR, WD, WE, GO, PF }

static var _files := {}       # file -> [mesh, skin, bones [name, parent, rest]]
static var _clips := {}       # file -> {id: [keys, mask]}
static var _mats := {}

var mesh: MeshInstance3D
var foe = null                # the enemy it is (null: on a card)
var tall := 6.0
var N := 0
var at := {}                  # bone name -> number
var par: PackedInt32Array
var home := PackedVector3Array()     # bones at rest, from between its feet
var out := PackedVector3Array()      # this frame's pose
var base := PackedVector3Array()     # ...without a clip
var _snap := PackedVector3Array()
var _mix := 1.0
var _mix_len := 0.1
var clip := ""
var ct := 0.0                 # seconds into the clip
var cT := 1.0                 # when its blow lands
var _keys: Array = []
var _mask := PackedByteArray()
var _cues: Array = []
var _cue := 0
var clock := randf() * 10.0
var vel := Vector3.ZERO       # over the ground, smoothed
var speed := 0.0
var fast := 0.0               # 0 stands .. 1 walks
var turn := 0.0               # how fast it turns
var _was := Vector3.INF
var _was_yaw := 0.0
var stride := 0.0             # the walk's clock, 0..1 a full round
var feet: Array = []          # [bone of the hip, of the knee, of the ankle, channel, offset in the walk, home, planted (world), from, u (-1: stands), secs]
var look := Vector2.ZERO      # yaw, pitch
var _look_to := Vector2.ZERO
var _look_t := 0.0
var _heat := 0.0
var _heat_set := -1.0
var _rock := Vector2.ZERO
var _rock_v := Vector2.ZERO
var _gone_set := 0.0
var _springs: SpringBoneSimulator3D
var _xf := Transform3D.IDENTITY
var _t_dead := -1.0
var _G: Array = []            # the torso's bones this frame, from between its feet
var _torso: PackedInt32Array

# ---- what each boss fills in ----
func file() -> String: return ""
func clips() -> Dictionary: return {}
func chains() -> Array: return []                     # [first bone, last bone, stiffness, drag, gravity]
func limbs() -> Array: return []                      # [hip, knee, ankle, channel, offset]
func colours() -> Array: return [Color.WHITE, Color.WHITE]
func gait(_v: float) -> Array: return [2.6, 0.62, 0.35]   # metres in a round, share of it a foot stands, how high it steps
func breathe(_d: float) -> void: pass                 # fills `base`: how it stands and walks
func alive(_d: float) -> void: pass                   # on top of everything, `out`
func cue(_id: String) -> void: pass                   # a clip's sounds and dust
func stepped(_i: int, _where: Vector3) -> void: pass
func death_secs() -> float: return 3.0

static func warm(path: String) -> void:
	if _files.has(path) or not ResourceLoader.exists(path):
		return
	var g: Node = (load(path) as PackedScene).instantiate()
	var sk: Skeleton3D = g.find_children("*", "Skeleton3D", true, false)[0]
	var mi: MeshInstance3D = g.find_children("*", "MeshInstance3D", true, false)[0]
	var bones := []
	for i in sk.get_bone_count():
		bones.append([sk.get_bone_name(i), sk.get_bone_parent(i), sk.get_bone_rest(i).origin])
	var skin := Skin.new()   # (by number, and every bone upright)
	var src: Skin = mi.skin
	for i in src.get_bind_count():
		var b := sk.find_bone(src.get_bind_name(i)) if src.get_bind_name(i) != "" else src.get_bind_bone(i)
		skin.add_bind(b, src.get_bind_pose(i))
	_files[path] = [mi.mesh, skin, bones]
	g.free()

func setup(_id: String, height: float) -> bool:
	warm(file())
	if not _files.has(file()):
		return false
	tall = height
	spec = {}
	skeleton = Skeleton3D.new()
	add_child(skeleton)
	var bones: Array = _files[file()][2]
	N = bones.size()
	for i in N:
		skeleton.add_bone(bones[i][0])
		if bones[i][1] >= 0:
			skeleton.set_bone_parent(i, bones[i][1])
		skeleton.set_bone_rest(i, Transform3D(Basis(), bones[i][2]))
		at[bones[i][0]] = i
		par.append(bones[i][1])
		home.append(bones[i][2] + (home[bones[i][1]] if bones[i][1] >= 0 else Vector3.ZERO))
	skeleton.reset_bone_poses()
	mesh = MeshInstance3D.new()
	mesh.mesh = _files[file()][0]
	mesh.skin = _files[file()][1]
	mesh.material_override = _mat()
	mesh.extra_cull_margin = 3.0
	skeleton.add_child(mesh)
	mesh.skeleton = NodePath("..")
	out.resize(N + EXTRA.size()); base.resize(N + EXTRA.size()); _snap.resize(N + EXTRA.size())
	_mask.resize(N + EXTRA.size())
	if not _clips.has(file()):
		_clips[file()] = _compile(clips())
	for l: Array in limbs():
		feet.append([at[l[0]], at[l[1]], at[l[2]], N + int(l[3]), l[4], home[at[l[2]]], Vector3.INF, Vector3.ZERO, -1.0, 0.3])
	_G.resize(N)
	for n in ["hips", "spine", "chest"]:
		_torso.append(at[n])
	_hang()
	return true

func _mat() -> ShaderMaterial:
	if not _mats.has(file()):
		var m := ShaderMaterial.new()
		m.shader = SHADER
		m.set_shader_parameter("detail", load(DETAIL))
		m.set_shader_parameter("crust", load(CRUST))
		m.set_shader_parameter("rim", colours()[0])
		m.set_shader_parameter("fire", colours()[1])
		_mats[file()] = m
	return _mats[file()]

func _hang() -> void:
	var list := chains()
	if list.is_empty():
		return
	_springs = SpringBoneSimulator3D.new()
	skeleton.add_child(_springs)
	_springs.setting_count = list.size()
	for i in list.size():
		var c: Array = list[i]
		_springs.set_root_bone_name(i, c[0])
		_springs.set_end_bone_name(i, c[1])
		_springs.set_extend_end_bone(i, true)
		_springs.set_end_bone_direction(i, SkeletonModifier3D.BONE_DIRECTION_FROM_PARENT)
		_springs.set_end_bone_length(i, 0.4)
		_springs.set_stiffness(i, c[2])
		_springs.set_drag(i, c[3])
		_springs.set_gravity(i, c[4])
		_springs.set_gravity_direction(i, Vector3.DOWN)

## Poses written with bone names become rows of numbers. A key holds what the one before it said, unless it says otherwise
func _compile(list: Dictionary) -> Dictionary:
	var done := {}
	for id: String in list:
		var c: Dictionary = list[id]
		var mask := PackedByteArray()
		mask.resize(N + EXTRA.size())
		var keys := []
		var row := PackedVector3Array()
		row.resize(N + EXTRA.size())
		var first := {}
		for k: Array in c["keys"]:   # the first a thing is spoken of holds for the keys before it
			for n: String in k[2]:
				if not first.has(n):
					first[n] = k[2][n]
		for n: String in first:
			var i := _slot(n)
			mask[i] = 1
			row[i] = _unit(i, first[n])
		for k: Array in c["keys"]:
			for n: String in k[2]:
				var i := _slot(n)
				row[i] = _unit(i, k[2][n])
			keys.append([float(k[0]), String(k[1]), row.duplicate()])
		done[id] = [keys, mask, c.get("cues", []), float(c.get("blend", 0.1)), float(c.get("out", 0.35))]
	return done

func _slot(n: String) -> int:
	return at[n] if at.has(n) else N + EXTRA.find(n)

func _unit(i: int, v: Vector3) -> Vector3:
	return v * (PI / 180.0) if i < N or i == N + RL or i == N + RR else v

# ---- told by enemy.gd ----
func set_state(st: String) -> void:
	if st == _state:
		return
	_state = st
	if st == "dead":
		_t_dead = 0.0
		_dead_t = 0.0
		play("dead", 1.0)

func attack(period: float = 0.6, hit_at: float = 0.22) -> void:
	play(["swing_l", "swing_r"][randi() % 2], maxf(hit_at, 0.3))

func pose(id: String, secs: float) -> void:
	if _t_dead < 0.0:
		play(id, secs)

## A hit just now: it lights up for a blink and stays itself (enemy.gd _flash)
func flash(on: bool) -> void:
	mesh.set_instance_shader_parameter("hurt", 1.0 if on else 0.0)

func rock(k: Vector2) -> void:
	_rock_v += k * 9.0

func play(id: String, secs: float) -> void:
	var all: Dictionary = _clips[file()]
	if not all.has(id):
		id = "cast"
	var c: Array = all[id]
	_let_go()
	_snap = out.duplicate()
	_mix = 0.0
	_mix_len = minf(c[3], secs * 0.6)
	clip = id
	ct = 0.0
	cT = maxf(secs, 0.05)
	_keys = c[0]
	_mask = c[1]
	_cues = c[2]
	_cue = 0

## Hands and feet go home from where the move left them, a step each
func _let_go() -> void:
	if clip == "":
		return
	for f: Array in feet:
		if _mask[f[3]]:
			f[6] = _xf * out[f[3]]
			f[8] = -1.0

func _over() -> void:
	var c: Array = _clips[file()][clip]
	_let_go()
	_snap = out.duplicate()
	_mix = 0.0
	_mix_len = c[4]
	clip = ""
	_mask.fill(0)

func _when(k: float) -> float:
	return k * cT if k <= 1.0 else cT + k - 1.0

func _process(delta: float) -> void:
	if skeleton == null or not is_inside_tree():
		return
	_acc += delta
	if _acc < _gap:
		return
	delta = minf(_acc, 0.1)
	_acc = 0.0
	_gap = 0.0
	if _t_dead < 0.0:
		var cam := get_viewport().get_camera_3d()
		if cam != null and cam.global_position.distance_squared_to(global_position) > 900.0:
			_gap = Crowd.gap(cam, cam.global_position, global_position)
	clock += delta
	_xf = skeleton.get_global_transform_interpolated()
	_follow(delta)
	_watch(delta)
	breathe(delta)
	# the move under way
	var n := N + EXTRA.size()
	var want := base
	if clip != "":
		ct += delta
		while _cue < _cues.size() and ct >= _when(_cues[_cue][0]):
			_cue += 1
			cue(_cues[_cue - 1][1])
		var last: Array = _keys[-1]
		if ct >= _when(last[0]) and _t_dead < 0.0:
			_over()
		else:
			var i := 0
			while i < _keys.size() and ct >= _when(_keys[i][0]):
				i += 1
			want = base.duplicate()
			if i == 0 or i == _keys.size():
				var r: PackedVector3Array = _keys[mini(i, _keys.size() - 1)][2]
				for j in n:
					if _mask[j]:
						want[j] = r[j]
			else:
				var a := _when(_keys[i - 1][0])
				var u := _ease(_keys[i][1], clampf((ct - a) / maxf(_when(_keys[i][0]) - a, 0.001), 0.0, 1.0))
				var p: PackedVector3Array = _keys[i - 1][2]
				var q: PackedVector3Array = _keys[i][2]
				for j in n:
					if _mask[j]:
						want[j] = _between(j, p[j], q[j], u)
	if _mix < 1.0:
		_mix = minf(1.0, _mix + delta / maxf(_mix_len, 0.01))
		var u := smoothstep(0.0, 1.0, _mix)
		for j in n:
			out[j] = _between(j, _snap[j], want[j], u)
	else:
		for j in n:
			out[j] = want[j]
	alive(delta)
	_shake(delta)
	_put()
	_glow(delta)
	if _t_dead >= 0.0:
		_t_dead += delta
		dying(_t_dead)

## 0 fresh .. 1 near its end: cracks gape (the shader)
var _wrath := 0.0
func wrath(to: float) -> void:
	if absf(to - _wrath) > 0.004:
		_wrath = to
		mesh.set_instance_shader_parameter("wrath", to)

func dying(t: float) -> void:
	var g := clampf((t - death_secs() + 1.1) / 1.1, 0.0, 1.0)
	if g != _gone_set:
		_gone_set = g
		mesh.set_instance_shader_parameter("gone", g)

## Hands swing round the shoulder, not straight through the body
func _between(j: int, a: Vector3, b: Vector3, u: float) -> Vector3:
	var k := j - N
	if k == HL or k == HR:
		var c := joint(k)
		var p := a - c
		var q := b - c
		var lp := p.length()
		var lq := q.length()
		if lp > 0.2 and lq > 0.2 and p.dot(q) > -0.9 * lp * lq:
			return c + (p / lp).slerp(q / lq, u) * lerpf(lp, lq, u)
	elif k == WD or k == WE:
		if a.length_squared() > 0.01 and b.length_squared() > 0.01 and a.normalized().dot(b.normalized()) > -0.98:
			return a.normalized().slerp(b.normalized(), u)
	return a.lerp(b, u)

func joint(k: int) -> Vector3:
	return home[at["arm_l" if k == HL else "arm_r"]]

static func _ease(how: String, u: float) -> float:
	match how:
		"in": return u * u
		"in3": return u * u * u
		"out": return 1.0 - (1.0 - u) * (1.0 - u)
		"out3": return 1.0 - (1.0 - u) * (1.0 - u) * (1.0 - u)
		"over":   # past it, and back
			var v := u - 1.0
			return 1.0 + 2.7 * v * v * v + 1.7 * v * v
		"line": return u
	return u * u * (3.0 - 2.0 * u)

# ---- where it goes, and its feet ----
func _follow(delta: float) -> void:
	var p := _xf.origin
	var yaw := _xf.basis.get_euler().y
	if _was == Vector3.INF or p.distance_to(_was) > 4.0:   # just came, or blinked: everything lands at once
		_was = p
		_was_yaw = yaw
		vel = Vector3.ZERO
		for f in feet:
			f[6] = _xf * (f[5] as Vector3)
			f[8] = -1.0
	var v := (p - _was) / maxf(delta, 0.001)
	v.y = 0.0
	vel = vel.lerp(v, 1.0 - exp(-delta * 9.0))
	speed = vel.length()
	turn = lerpf(turn, angle_difference(_was_yaw, yaw) / maxf(delta, 0.001), 1.0 - exp(-delta * 7.0))
	_was = p
	_was_yaw = yaw
	var moving := speed > 0.45
	fast = move_toward(fast, 1.0 if moving else 0.0, delta * 3.5)
	var g := gait(speed)
	var round_secs: float = g[0] / maxf(speed, 0.9)
	stride = fposmod(stride + (delta / round_secs if moving else 0.0), 1.0)
	var swing: float = 1.0 - g[1]
	var busy := 0
	for f in feet:
		busy += int(f[8] >= 0.0)
	var k: float = _xf.basis.get_scale().y
	for i in feet.size():
		var f: Array = feet[i]
		if clip != "" and _mask[f[3]]:   # (the move has this one)
			continue
		var house: Vector3 = _xf * (f[5] as Vector3)
		var ph := fposmod(stride + float(f[4]), 1.0)
		if f[8] < 0.0:   # it stands
			var off: float = Vector2(f[6].x - house.x, f[6].z - house.z).length()
			if moving and ph < swing and (ph < swing * 0.5 or off > 1.0) or not moving and busy == 0 and off > 0.3 * k:
				f[7] = f[6]
				f[8] = 0.0
				f[9] = swing * round_secs if moving else 0.34
				busy += 1
		else:
			f[8] += delta / maxf(f[9], 0.05)
			var u := clampf(f[8], 0.0, 1.0)
			var to: Vector3 = house + (vel * (g[1] * round_secs * 0.5 + (1.0 - u) * f[9]) if moving else Vector3.ZERO)
			var q := (f[7] as Vector3).lerp(to, smoothstep(0.0, 1.0, u))
			q.y = lerpf(f[7].y, house.y, u) + sin(PI * pow(u, 0.8)) * float(g[2]) * k
			f[6] = q
			if u >= 1.0:
				f[8] = -1.0
				if is_visible_in_tree():
					stepped(i, q)
		f[6].y = maxf(f[6].y, house.y) if f[8] >= 0.0 else house.y
		var far: float = (f[6] as Vector3).distance_to(house)
		if far > 2.6 * k:   # (left behind by a dash)
			f[6] = house.lerp(f[6], 2.6 * k / far)

## How deep a foot is in its step: 0 on the ground, 1 at the top of it
func lifted(i: int) -> float:
	return sin(PI * clampf(feet[i][8], 0.0, 1.0)) if feet[i][8] >= 0.0 else 0.0

func _watch(delta: float) -> void:
	_look_t -= delta
	if _look_t <= 0.0:
		_look_t = 0.1
		_look_to = Vector2.ZERO
		var best := 1e9
		if foe != null and is_instance_valid(foe) and _t_dead < 0.0 and foe.is_inside_tree():
			var eye := _xf * home[at["head"]]
			for p in Player.living(get_tree()):
				var o: Vector3 = p.global_position + Vector3(0, 1.0, 0) - eye
				if o.length() < best and o.length() < 45.0:
					best = o.length()
					var l := _xf.basis.inverse() * o
					_look_to = Vector2(clampf(atan2(l.x, l.z), -1.0, 1.0), clampf(-atan2(l.y, Vector2(l.x, l.z).length()), -0.5, 0.6))
	look = look.lerp(_look_to, 1.0 - exp(-delta * 5.0))

func _shake(delta: float) -> void:
	var d := minf(delta, 0.04)
	_rock_v += (-_rock * 170.0 - _rock_v * 13.0) * d
	_rock = (_rock + _rock_v * d).limit_length(0.3)
	var c: int = at["chest"]
	out[c] += Vector3(_rock.y, 0, _rock.x)
	out[at["head"]] += Vector3(_rock.y * 0.9, 0, _rock.x * 0.9)
	out[at["spine"]] += Vector3(_rock.y * 0.4, 0, _rock.x * 0.4)
	var tr: float = out[N + GO].z
	if tr > 0.0:
		out[c] += Vector3(sin(clock * 41.0), sin(clock * 33.0), sin(clock * 47.0)) * 0.02 * tr
		out[at["head"]] += Vector3(sin(clock * 37.0), sin(clock * 45.0), 0) * 0.02 * tr

func _glow(delta: float) -> void:
	_heat = lerpf(_heat, out[N + GO].y, 1.0 - exp(-delta * 12.0))
	var h := snappedf(_heat, 0.02)
	if h != _heat_set:
		_heat_set = h
		mesh.set_instance_shader_parameter("heat", h)

# ---- the bones ----
func _put() -> void:
	for i in _torso:
		var o := home[i] - (home[par[i]] if par[i] >= 0 else Vector3.ZERO)
		if par[i] < 0:
			o += out[N + AT]
		var t := Transform3D(Basis.from_euler(out[i]), o)
		_G[i] = t if par[i] < 0 else (_G[par[i]] as Transform3D) * t
	skeleton.set_bone_pose_position(0, home[0] + out[N + AT])
	for i in N:
		skeleton.set_bone_pose_rotation(i, Quaternion.from_euler(out[i]))
	for l in limbs_now():
		_reach(l[0], l[1], l[2], l[3], l[4], l[5])

## [hip, knee, ankle, where the ankle goes, where the knee points, how the foot is turned] in the space between its feet
func limbs_now() -> Array:
	return []

func has_pose(id: String) -> bool:
	return (_clips[file()] as Dictionary).has(id)

## Where its feet (and hands, if it walks on them) are, before a move has a say
func _stand() -> void:
	base.fill(Vector3.ZERO)
	var back := _xf.affine_inverse()
	for f: Array in feet:
		base[f[3]] = back * (f[6] as Vector3)

func _reach(a: int, b: int, c: int, to: Vector3, pole: Vector3, foot: Basis) -> void:
	var g: Transform3D = _G[par[a]]
	var h := g * (home[a] - home[par[a]])
	var r1 := home[b] - home[a]
	var r2 := home[c] - home[b]
	var l1 := r1.length()
	var l2 := r2.length()
	var d := to - h
	var far := clampf(d.length(), absf(l1 - l2) + 0.05, (l1 + l2) * 0.996)
	d = d.normalized() if d.length() > 0.01 else Vector3.DOWN
	var side := (pole - d * pole.dot(d))
	side = side.normalized() if side.length() > 0.01 else Vector3.FORWARD
	var x := (far * far + l1 * l1 - l2 * l2) / (2.0 * far)
	var knee := h + d * x + side * sqrt(maxf(l1 * l1 - x * x, 0.0))
	var end := h + d * far
	var turn1 := _aim(r1, r1 + r2, knee - h, end - h)
	var turn2 := _aim(r2, r1 + r2, end - knee, end - h)
	skeleton.set_bone_pose_rotation(a, (g.basis.orthonormalized().inverse() * turn1).get_rotation_quaternion())
	skeleton.set_bone_pose_rotation(b, (turn1.inverse() * turn2).get_rotation_quaternion())
	skeleton.set_bone_pose_rotation(c, (turn2.inverse() * foot).get_rotation_quaternion())

## The turn that takes a bone from how it lies at rest to how it lies now, its joint folding the same way
static func _aim(r: Vector3, r_all: Vector3, n: Vector3, n_all: Vector3) -> Basis:
	return _frame(n, n_all) * _frame(r, r_all).transposed()

static func _frame(d: Vector3, all: Vector3) -> Basis:
	var y := d.normalized()
	var x := d.cross(all)
	x = x.normalized() if x.length() > 0.0001 else y.cross(Vector3.FORWARD).normalized()
	return Basis(x, y, x.cross(y))

# ---- dust, sound, shaking: on every screen for itself ----
func world() -> Node:
	return foe.get_parent() if foe != null and is_instance_valid(foe) else (get_parent().get_parent().get_parent() if _t_dead >= 0.0 and is_inside_tree() else null)

func here(p: Vector3) -> Vector3:
	return _xf * p

func dust(p: Vector3, n: int, sp: float, size: float, col := Color(0, 0, 0, 0)) -> void:
	var w := world()
	if w == null or not w.is_inside_tree() or get_tree().paused:   # (the entrance: nothing would fly)
		return
	var q: bool = Net.quiet
	Net.quiet = true
	Fx.burst(w, p, DungeonTheme.c("floor_a").lightened(0.15) if col.a == 0.0 else col, n, sp, size)
	Net.quiet = q

func quake(amount: float, r: float) -> void:
	if world() == null:
		return
	for p in Player.living(get_tree()):
		if p.is_local:
			var d: float = p.global_position.distance_to(_xf.origin)
			if d < r:
				p.add_trauma(amount * (1.0 - d / r))

func say(sound: String, db: float, pitch: float) -> void:
	if world() != null and is_visible_in_tree():
		var q: bool = Net.quiet
		Net.quiet = true
		Sfx.play(sound, db, pitch, _xf.origin)
		Net.quiet = q

## The same move with the other arm
static func _mirror(c: Dictionary) -> Dictionary:
	var other := {"hl": "hr", "hr": "hl", "rl": "rr", "rr": "rl", "fl": "fr", "fr": "fl", "pl": "pr", "pr": "pl"}
	var keys := []
	for k: Array in c["keys"]:
		var p := {}
		for n: String in k[2]:
			var v: Vector3 = k[2][n]
			var spot := n in ["at", "hl", "hr", "fl", "fr", "pl", "pr", "wd", "we"]
			if n in ["go", "pf"]:
				p[n] = v
			else:
				p[other.get(n, n)] = v * (Vector3(-1, 1, 1) if spot else Vector3(1, -1, -1))
		keys.append([k[0], k[1], p])
	var m := c.duplicate()
	m["keys"] = keys
	m["cues"] = c.get("cues", []).map(func(q): return [q[0], {"fist_l": "fist_r", "fist_r": "fist_l"}.get(q[1], q[1])])
	return m
