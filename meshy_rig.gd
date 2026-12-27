class_name MeshyRig
extends Node3D
## Gives an unrigged model (the Meshy miner and giant) a simple skeleton in code and walks it
## procedurally. Joint spots are measured from the mesh (it comes in about 1.9 units tall,
## centred on the origin, facing +Z, arms slightly out). Each vertex follows its nearest bones,
## blended near the joints, so knees and elbows bend instead of the model sliding along stiff.
## Same calls as HeroModel: set_state("idle"/"run"/"dead") and attack(period).

const BONES := ["hips", "chest", "head", "arm_l", "fore_l", "arm_r", "fore_r", "thigh_l", "shin_l", "thigh_r", "shin_r"]
const PARENT := [-1, 0, 1, 1, 3, 1, 5, 0, 7, 0, 9]

## Joint spots in mesh units, left side given (x > 0); the right side mirrors it.
## "r" = how thick each body part is, so wide parts don't pull in their neighbours.
const SPECS := {
	"miner": {"file": "res://models/meshy/fungal_miner_v2.glb",
		"pelvis": Vector3(0, -0.22, 0), "chest": Vector3(0, 0.2, 0), "neck": Vector3(0, 0.6, 0), "top": Vector3(0, 0.95, 0),
		"shoulder": Vector3(0.29, 0.36, -0.03), "elbow": Vector3(0.45, 0.08, 0.02), "hand": Vector3(0.51, -0.15, 0.05), "tip": Vector3(0.53, -0.22, 0.05),
		"hip": Vector3(0.12, -0.25, 0.0), "knee": Vector3(0.23, -0.58, -0.04), "ankle": Vector3(0.27, -0.88, 0.0),
		"r_torso": 0.22, "r_head": 0.12, "r_arm": 0.07, "r_leg": 0.09, "lean": 0.18, "arm_fwd": 0.55},
	"giant": {"file": "res://models/meshy/fungal_giant_v2.glb",
		"pelvis": Vector3(0, -0.4, 0), "chest": Vector3(0, 0.15, 0), "neck": Vector3(0, 0.55, 0), "top": Vector3(0, 0.95, 0),
		"shoulder": Vector3(0.45, 0.3, -0.03), "elbow": Vector3(0.56, -0.05, 0.04), "hand": Vector3(0.55, -0.35, 0.06), "tip": Vector3(0.51, -0.47, 0.07),
		"hip": Vector3(0.2, -0.42, -0.03), "knee": Vector3(0.28, -0.68, -0.04), "ankle": Vector3(0.33, -0.88, -0.01),
		"r_torso": 0.35, "r_head": 0.25, "r_arm": 0.12, "r_leg": 0.13, "lean": 0.1, "arm_fwd": 0.2},
	# (2026-12-24) the other bosses, sculpted in Blender (tools/blender/boss_bodies.py). "grown": colour and glow
	# in the vertices, seen in this light; UV2.x says which bone a stiff part hangs on.
	# (2026-12-26) three mini bosses (tools/blender/mini_bodies.py)
	"rot_brute": {"file": "res://models/enemies/rot_brute.glb", "grown": Color(1.0, 0.65, 0.5),
		"pelvis": Vector3(0, -0.3, 0), "chest": Vector3(0, 0.1, 0), "neck": Vector3(0, 0.42, 0.16), "top": Vector3(0, 0.62, 0.32),
		"shoulder": Vector3(0.46, 0.35, -0.04), "elbow": Vector3(0.65, -0.04, 0.02), "hand": Vector3(0.68, -0.44, 0.08), "tip": Vector3(0.7, -0.62, 0.09),
		"hip": Vector3(0.2, -0.38, 0.0), "knee": Vector3(0.27, -0.62, 0.03), "ankle": Vector3(0.29, -0.88, 0.0),
		"r_torso": 0.38, "r_head": 0.16, "r_arm": 0.16, "r_leg": 0.16, "lean": 0.2, "arm_fwd": 0.15, "step": 0.85},
	"bramble_king": {"file": "res://models/enemies/bramble_king.glb", "grown": Color(0.65, 1.0, 0.6),
		"pelvis": Vector3(0, -0.3, 0), "chest": Vector3(0, 0.08, 0), "neck": Vector3(0, 0.46, 0.0), "top": Vector3(0, 0.85, 0.05),
		"shoulder": Vector3(0.23, 0.37, -0.02), "elbow": Vector3(0.42, 0.05, -0.02), "hand": Vector3(0.5, -0.32, 0.06), "tip": Vector3(0.52, -0.6, 0.08),
		"hip": Vector3(0.1, -0.33, 0.0), "knee": Vector3(0.18, -0.63, 0.03), "ankle": Vector3(0.2, -0.88, 0.0),
		"r_torso": 0.27, "r_head": 0.16, "r_arm": 0.1, "r_leg": 0.11, "lean": 0.16, "arm_fwd": 0.5, "step": 0.95},
	"bilemother": {"file": "res://models/enemies/bilemother.glb", "grown": Color(0.95, 1.0, 0.55),
		"pelvis": Vector3(0, -0.35, 0), "chest": Vector3(0, 0.12, 0), "neck": Vector3(0, 0.38, 0.05), "top": Vector3(0, 0.75, 0.15),
		"shoulder": Vector3(0.33, 0.27, -0.02), "elbow": Vector3(0.57, 0.1, 0.02), "hand": Vector3(0.68, -0.24, 0.22), "tip": Vector3(0.69, -0.42, 0.34),
		"hip": Vector3(0.3, -0.5, -0.04), "knee": Vector3(0.38, -0.7, 0.0), "ankle": Vector3(0.4, -0.88, 0.0),
		"r_torso": 0.48, "r_head": 0.24, "r_arm": 0.11, "r_leg": 0.15, "lean": 0.06, "arm_fwd": 0.3, "step": 0.6},
}

static var _cache: Dictionary = {}   # id -> [ArrayMesh, Skin, rests(Array of Vector3 global)]
static var _cannot := {}             # ids that couldn't be built (no GPU: headless)

var skeleton: Skeleton3D
var spec: Dictionary
var _state := "idle"
var _phase := 0.0
var _speed := 0.0
var _last_pos := Vector3.ZERO
var _attack_t := 0.0
var _attack_len := 0.6
var _dead_t := -1.0
var _root: Node3D
# its own way of moving (_own_way), a swing under way and the last hit it took (2026-12-24)
var _limp := 0.0
var _hunch := 1.0
var _loll := 0.0
var _reach_l := 1.0
var _reach_r := 1.0
var _falls := 0
var _hit_at := 0.22          # the swing lands this long after it starts (enemy.gd SWING_TIME)
var _swipe := 0.0            # 0 both arms, 1 left, -1 right
var _kick := Vector2.ZERO
var _kick_v := Vector2.ZERO
var _float := 0.0

## Builds a model's skinned mesh ahead of time (the giant takes a moment), so the first
## spawn doesn't stutter. Safe to call more than once.
static func prewarm(id: String) -> void:
	if _cache.has(id) or _cannot.has(id) or not SPECS.has(id) or not ResourceLoader.exists(SPECS[id]["file"]):
		return
	var built := _build(SPECS[id])
	if built.is_empty():
		_cannot[id] = true
	else:
		_cache[id] = built

## height = how tall in metres. Returns false if the model file is missing.
func setup(id: String, height: float) -> bool:
	spec = SPECS.get(id, {})
	if spec.is_empty() or _cannot.has(id) or not ResourceLoader.exists(spec["file"]):
		return false
	if not _cache.has(id):
		var built := _build(spec)
		if built.is_empty():
			_cannot[id] = true
			return false
		_cache[id] = built
	var c: Array = _cache[id]
	_root = Node3D.new()
	_root.scale = Vector3.ONE * (height / 1.9)
	_root.position.y = 0.95 * height / 1.9   # feet on the ground
	add_child(_root)
	skeleton = Skeleton3D.new()
	_root.add_child(skeleton)
	var rests: Array = c[2]
	for i in BONES.size():
		skeleton.add_bone(BONES[i])
		if PARENT[i] >= 0:
			skeleton.set_bone_parent(i, PARENT[i])
		var local: Vector3 = rests[i] - (rests[PARENT[i]] if PARENT[i] >= 0 else Vector3.ZERO)
		skeleton.set_bone_rest(i, Transform3D(Basis(), local))
	skeleton.reset_bone_poses()
	var mi := MeshInstance3D.new()
	mi.mesh = c[0]
	mi.skin = c[1]
	skeleton.add_child(mi)
	mi.skeleton = mi.get_path_to(skeleton)
	_own_way()
	return true

## Builds the skinned mesh once per model: weights from distance to each bone's segment.
static func _build(s: Dictionary) -> Array:
	var _t0 := Time.get_ticks_msec()
	var scene: PackedScene = load(s["file"])
	var inst := scene.instantiate()
	var mis := inst.find_children("*", "MeshInstance3D", true, false)
	if mis.is_empty():
		inst.free()
		return []
	var src: MeshInstance3D = mis[0]
	var xf := Transform3D()
	var n: Node = src
	while n != null and n != inst:
		if n is Node3D:
			xf = (n as Node3D).transform * xf
		n = n.get_parent()
	var mesh: Mesh = src.mesh
	var arrays := mesh.surface_get_arrays(0)
	var mat: Material = src.get_active_material(0)
	if s.has("grown"):
		var gm := ShaderMaterial.new()
		gm.shader = load("res://shaders/hero_grown.gdshader")
		gm.set_shader_parameter("hero", s["grown"])
		mat = gm
	inst.free()
	# a headless run (no GPU) can't read mesh data back: fall back to the next model option
	if arrays.size() < Mesh.ARRAY_MAX or arrays[Mesh.ARRAY_VERTEX] == null:
		return []
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var norms := PackedVector3Array()
	if arrays[Mesh.ARRAY_NORMAL] != null:
		norms = arrays[Mesh.ARRAY_NORMAL]
	for i in verts.size():
		verts[i] = xf * verts[i]
	if norms.size() == verts.size():
		for i in norms.size():
			norms[i] = (xf.basis * norms[i]).normalized()
		arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_VERTEX] = verts
	if arrays[Mesh.ARRAY_TANGENT] != null and (arrays[Mesh.ARRAY_TANGENT] as PackedFloat32Array).size() > 0:
		var tan: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT]
		for i in verts.size():
			var t := (xf.basis * Vector3(tan[i * 4], tan[i * 4 + 1], tan[i * 4 + 2])).normalized()
			tan[i * 4] = t.x; tan[i * 4 + 1] = t.y; tan[i * 4 + 2] = t.z
		arrays[Mesh.ARRAY_TANGENT] = tan
	# The normal map needs tangents; the import doesn't always keep them, so make them here
	var tan0 = arrays[Mesh.ARRAY_TANGENT]
	if not s.has("grown") and (tan0 == null or (tan0 as PackedFloat32Array).size() != verts.size() * 4) and arrays[Mesh.ARRAY_TEX_UV] != null:
		var st := SurfaceTool.new()
		st.create_from_arrays(arrays)
		if norms.size() != verts.size():
			st.generate_normals()
		st.generate_tangents()
		arrays = st.commit_to_arrays()
		verts = arrays[Mesh.ARRAY_VERTEX]
	var m := Vector3(-1, 1, 1)
	# bone heads (global, mesh units)
	var rests: Array = [s["pelvis"], s["chest"], s["neck"], s["shoulder"], s["elbow"], s["shoulder"] * m, s["elbow"] * m,
		s["hip"], s["knee"], s["hip"] * m, s["knee"] * m]
	# segment ends and thickness per bone
	var ends: Array = [s["chest"], s["neck"], s["top"], s["elbow"], s["tip"], s["elbow"] * m, s["tip"] * m,
		s["knee"], s["ankle"] + Vector3(0, -0.07, 0), s["knee"] * m, (s["ankle"] + Vector3(0, -0.07, 0)) * m]
	var radius: Array = [s["r_torso"], s["r_torso"], s["r_head"], s["r_arm"], s["r_arm"], s["r_arm"], s["r_arm"],
		s["r_leg"], s["r_leg"], s["r_leg"], s["r_leg"]]
	var side := [0, 0, 0, 1, 1, -1, -1, 1, 1, -1, -1]
	var crotch: float = s["hip"].y + 0.04
	var pins: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2] if s.has("grown") and arrays[Mesh.ARRAY_TEX_UV2] != null else PackedVector2Array()
	var bones := PackedInt32Array(); bones.resize(verts.size() * 4)
	var weights := PackedFloat32Array(); weights.resize(verts.size() * 4)
	for i in verts.size():
		if not pins.is_empty() and pins[i].x > 0.03:   # stiff: all on one bone
			bones[i * 4] = roundi(pins[i].x * 16.0) - 1
			weights[i * 4] = 1.0
			continue
		var p := verts[i]
		var d0 := 1e9; var d1 := 1e9; var d2 := 1e9
		var b0 := 0; var b1 := 0; var b2 := 0
		for b in BONES.size():
			# limbs only take vertices on their own side; legs only below the crotch line
			if side[b] != 0 and p.x * side[b] < -0.02:
				continue
			if b >= 7 and p.y > crotch:
				continue
			var a: Vector3 = rests[b]
			var e: Vector3 = ends[b]
			var ab := e - a
			var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 1e-6), 0.0, 1.0)
			var d := (p - (a + ab * t)).length() / float(radius[b])
			if d < d0:
				d2 = d1; b2 = b1; d1 = d0; b1 = b0; d0 = d; b0 = b
			elif d < d1:
				d2 = d1; b2 = b1; d1 = d; b1 = b
			elif d < d2:
				d2 = d; b2 = b
		var w0 := 1.0 / pow(maxf(d0, 0.05), 4.0)
		var w1 := 1.0 / pow(maxf(d1, 0.05), 4.0) if d1 < 1e8 else 0.0
		var w2 := 1.0 / pow(maxf(d2, 0.05), 4.0) if d2 < 1e8 else 0.0
		var tot := w0 + w1 + w2
		bones[i * 4] = b0; bones[i * 4 + 1] = b1; bones[i * 4 + 2] = b2; bones[i * 4 + 3] = 0
		weights[i * 4] = w0 / tot; weights[i * 4 + 1] = w1 / tot; weights[i * 4 + 2] = w2 / tot; weights[i * 4 + 3] = 0.0
	if OS.get_environment("PROBE_RIG") != "":
		var cnt := {}
		for i in verts.size():
			cnt[BONES[bones[i * 4]]] = cnt.get(BONES[bones[i * 4]], 0) + 1
		print("RIG ", s["file"], " verts=", verts.size(), " ms=", Time.get_ticks_msec() - _t0, " main_bone=", cnt)
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	# Simplified versions (LODs) so distant enemies in a big crowd cost a fraction of the
	# full 15k triangles (the giant: 42k); the engine picks one by on-screen size.
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, mat)
	im.generate_lods(25.0, 60.0, [])
	var out: ArrayMesh = im.get_mesh()
	if out == null or out.get_surface_count() == 0:   # LODs failed: the plain mesh
		out = ArrayMesh.new()
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		if mat != null:
			out.surface_set_material(0, mat)
	var skin := Skin.new()
	for b in BONES.size():
		skin.add_named_bind(BONES[b], Transform3D(Basis(), rests[b]).affine_inverse())
	return [out, skin, rests]

## Down it goes: the knees give first, then it drops backwards, on its face or on its side
func _fall(h: float) -> void:
	var b := smoothstep(0.0, 0.25, _dead_t)
	var k := clampf((_dead_t - 0.08) / 0.5, 0.0, 1.0)
	k = k * k
	var rest := clampf((_dead_t - 0.58) / 0.25, 0.0, 1.0)
	var bump := sin(rest * PI) * 0.06   # it bounces once
	var a := (k - bump) * 1.45
	match _falls:
		0: _root.rotation = Vector3(a, 0, 0.2 * k)
		1: _root.rotation = Vector3(-0.5 * a, 0, 0.85 * a)
		2: _root.rotation = Vector3(-0.5 * a, 0, -0.85 * a)
		_: _root.rotation = Vector3(-a, 0, 0)
	_root.position.y = 0.95 * h / 1.9 * (1.0 - 0.14 * b * (1.0 - k) - 0.75 * k)
	var limp := b * (1.0 - 0.5 * k)
	_rot(7, Vector3(-0.7 * limp, 0, 0.12 * k))
	_rot(8, Vector3(1.3 * limp, 0, 0))
	_rot(9, Vector3(-0.45 * limp, 0, -0.12 * k))
	_rot(10, Vector3(1.0 * limp, 0, 0))
	_rot(1, Vector3((0.35 if _falls == 0 else -0.3) * b * (1.0 - k), 0, 0))
	_rot(2, Vector3((0.5 if _falls == 0 else -0.5) * b * (1.0 - 0.6 * k), 0, _loll))
	_rot(3, Vector3(-1.1 * b * (1.0 - 0.9 * k), 0, 0.7 * k))
	_rot(5, Vector3(-0.9 * b * (1.0 - 0.9 * k), 0, -0.7 * k))

func set_state(st: String) -> void:
	if st == _state:
		return
	_state = st
	if st == "dead":
		_dead_t = 0.0

## Worn by another enemy from now on (enemy_skins.gd give_back; its nodes are already back in place)
func reuse() -> void:
	_state = "idle"
	_phase = 0.0
	_speed = 0.0
	_last_pos = Vector3.ZERO
	_attack_t = 0.0
	_attack_len = 0.6
	_dead_t = -1.0
	_pose = ""
	_add.clear()
	_low = 0.0
	_acc = 0.0
	_kick = Vector2.ZERO
	_kick_v = Vector2.ZERO
	_own_way()

# ---- Poses for the bosses' big moves (enemy.gd art_pose): [bone, turn] on top of how it stands ----
const POSES := {
	"cast": [[0, Vector3(-0.06, 0, 0)], [1, Vector3(-0.22, 0, 0)], [2, Vector3(-0.3, 0, 0)], [3, Vector3(-2.3, 0, 0.55)], [5, Vector3(-2.3, 0, -0.55)], [4, Vector3(0.1, 0, 0)], [6, Vector3(0.1, 0, 0)]],
	"point": [[1, Vector3(0.12, 0.3, 0)], [5, Vector3(-1.45, 0, -0.1)], [6, Vector3(0.3, 0, 0)], [3, Vector3(0.45, 0, 0.3)], [2, Vector3(0.05, -0.25, 0)]],
	"beam": [[0, Vector3(0.05, 0, 0)], [1, Vector3(-0.12, 0, 0)], [2, Vector3(0.12, 0, 0)], [3, Vector3(-0.75, 0, 0.75)], [5, Vector3(-0.75, 0, -0.75)], [4, Vector3(-0.35, 0, 0)], [6, Vector3(-0.35, 0, 0)], [7, Vector3(-0.25, 0, 0.12)], [8, Vector3(0.3, 0, 0)], [9, Vector3(0.15, 0, -0.12)], [10, Vector3(0.2, 0, 0)]],
	"brace": [[0, Vector3(0.12, 0, 0)], [1, Vector3(0.45, 0, 0)], [2, Vector3(-0.4, 0, 0)], [3, Vector3(0.7, 0, 0.35)], [5, Vector3(0.7, 0, -0.35)], [7, Vector3(-0.5, 0, 0)], [8, Vector3(0.7, 0, 0)]],
	"spent": [[1, Vector3(0.42, 0, 0)], [2, Vector3(0.35, 0, 0)], [3, Vector3(-0.35, 0, 0)], [5, Vector3(-0.35, 0, 0)], [7, Vector3(-0.28, 0, 0)], [8, Vector3(0.5, 0, 0)], [9, Vector3(-0.2, 0, 0)], [10, Vector3(0.4, 0, 0)]],
	"kneel": [[0, Vector3(0.12, 0, 0)], [1, Vector3(0.55, 0, 0.08)], [2, Vector3(0.55, 0, 0.1)], [3, Vector3(-0.75, 0, 0)], [5, Vector3(-0.4, 0, 0)], [7, Vector3(-1.25, 0, 0)], [8, Vector3(1.35, 0, 0)], [9, Vector3(-0.1, 0, 0)], [10, Vector3(1.55, 0, 0)]],
	"crouch": [[0, Vector3(0.2, 0, 0)], [1, Vector3(0.35, 0, 0)], [2, Vector3(-0.45, 0, 0)], [3, Vector3(0.9, 0, 0.3)], [5, Vector3(0.9, 0, -0.3)], [7, Vector3(-0.95, 0, 0)], [8, Vector3(1.5, 0, 0)], [9, Vector3(-0.95, 0, 0)], [10, Vector3(1.5, 0, 0)]],
	"air": [[1, Vector3(-0.3, 0, 0)], [2, Vector3(0.3, 0, 0)], [3, Vector3(-2.7, 0, 0.2)], [5, Vector3(-2.7, 0, -0.2)], [7, Vector3(-0.7, 0, 0)], [8, Vector3(1.0, 0, 0)], [9, Vector3(-0.2, 0, 0)], [10, Vector3(0.9, 0, 0)]],
}
const LOW := {"spent": 0.02, "kneel": 0.15, "crouch": 0.12, "brace": 0.03, "beam": 0.01}   # how far it sinks (of its height)
var _pose := ""
var _pose_t := 0.0
var _pose_len := 1.0
var _add: Array = []        # each bone's turn from the pose, eased from one to the next
var _low := 0.0

func pose(id: String, secs: float) -> void:
	if id.begins_with("swing"):
		_attack_len = secs + 0.45
		_attack_t = _attack_len
		_hit_at = secs
		_swipe = {"swing_l": 1.0, "swing_r": -1.0}.get(id, 0.0)
		_pose = ""
		return
	_pose = id
	_pose_t = 0.0
	_pose_len = secs

func _strike(delta: float) -> void:
	if _add.is_empty():
		_add.resize(BONES.size())
		_add.fill(Vector3.ZERO)
	var id := _pose
	if id != "":
		_pose_t += delta
		if _pose_t >= _pose_len:
			_pose = ""
			id = ""
		elif id == "leap":   # down, up, and down with both arms
			id = "crouch" if _pose_t < 0.5 else ("air" if _pose_t < _pose_len - 0.2 else "crouch")
	var want := {}
	if id != "":
		for q: Array in POSES[id]:
			want[q[0]] = q[1]
	var k := 1.0 - exp(-delta * (16.0 if _pose == "leap" else 9.0))
	for i in _add.size():
		_add[i] = (_add[i] as Vector3).lerp(want.get(i, Vector3.ZERO), k)
	_low = lerpf(_low, LOW.get(id, 0.0), k)

func attack(period: float = 0.6, hit_at: float = 0.22) -> void:
	_hit_at = hit_at
	_swipe = [0.0, 1.0, -1.0][randi() % 3]
	_attack_len = clampf(period, 0.3, 1.2)
	_attack_t = _attack_len

## Far-away and off-screen rigs pose themselves less often: every pose change makes the GPU
## re-skin the whole 15k-triangle body, and in a crowd of 80 most are distant or behind you.
var _acc := 0.0
var _gap := randf() * 0.03   # seconds until the next pose
const Crowd := preload("res://crowd.gd")
func _process(delta: float) -> void:
	_acc += delta
	if _acc < _gap or skeleton == null or not is_inside_tree():
		return
	var cam := get_viewport().get_camera_3d()
	if cam != null and _dead_t < 0.0:
		var p := global_position
		_gap = Crowd.gap(cam, cam.global_position, p)
	else:
		_gap = 0.0
	delta = _acc
	_acc = 0.0
	var gp := global_position
	var v := Vector2(gp.x - _last_pos.x, gp.z - _last_pos.z).length() / maxf(delta, 0.001)
	_last_pos = gp
	_speed = lerpf(_speed, minf(v, 12.0), minf(1.0, delta * 6.0))
	var h: float = _root.scale.y * 1.9
	if _dead_t >= 0.0:
		_dead_t += delta
		_fall(h)
		return
	var moving := _state == "run" and _speed > 0.3
	# one stride ~1.1 body heights; legs cycle with ground speed so feet don't skate as much
	_phase += delta * (TAU * _speed / maxf(h * 1.1 * float(spec.get("step", 1.0)), 0.5) if moving else 1.6)
	var ph := _phase + _limp * 0.45 * sin(_phase)   # a limp: one step quicker than the other
	if spec.get("r_torso", 0.0) > 0.25:
		_strike(delta)
	var s := sin(ph)
	var c := cos(ph)
	var amt := clampf(_speed / 3.0, 0.0, 1.0) if moving else 0.0
	_kick_v += (-_kick * 210.0 - _kick_v * 16.0) * minf(delta, 0.04)
	_kick = (_kick + _kick_v * minf(delta, 0.04)).limit_length(0.6)
	var lean: float = spec["lean"] * amt * _hunch
	var arm_fwd: float = spec["arm_fwd"]
	# a swing: the arms go up and back, come down hard as the hit lands, hang there, and drop
	var up := 0.0
	var slam := 0.0
	if _attack_t > 0.0:
		_attack_t -= delta
		var t := _attack_len - _attack_t
		up = smoothstep(0.0, _hit_at * 0.75, t) * (1.0 - smoothstep(_hit_at * 0.8, _hit_at * 1.12, t))
		slam = smoothstep(_hit_at * 0.8, _hit_at * 1.12, t) * (1.0 - smoothstep(_hit_at * 1.12 + 0.1, _attack_len, t))
	_rot(0, Vector3(lean * 0.4 + 0.1 * slam, s * 0.14 * amt, c * 0.07 * amt + _limp * 0.05 * s * amt))
	_rot(1, Vector3(lean + 0.03 * sin(_phase * 2.0) - 0.28 * up + 0.5 * slam + _kick.y, -sin(ph - 0.4) * 0.2 * amt + (0.35 * up - 0.45 * slam) * _swipe, -c * 0.05 * amt + _kick.x))
	# the head follows late and lolls to one side
	_rot(2, Vector3(-lean * 0.5 + 0.06 * sin(_phase * 0.7) + 0.09 * amt * sin(2.0 * ph - 1.2) - 0.25 * slam + _kick.y * 0.8, 0.1 * sin(ph - 1.0) * amt, _loll + 0.08 * cos(ph - 0.8) * amt + _kick.x * 0.8))
	# legs: thigh swings, shin folds on the back swing (negative x angle = forward)
	var weak := 1.0 - 0.45 * _limp
	_rot(7, Vector3(-s * 0.62 * amt, 0, 0))
	_rot(8, Vector3(maxf(0.0, c) * 0.95 * amt + 0.12 * slam, 0, 0))
	_rot(9, Vector3(s * 0.62 * amt * weak, 0, 0))
	_rot(10, Vector3(maxf(0.0, -c) * 0.95 * amt * weak + 0.12 * slam, 0, 0))
	# arms: reach forward a bit (shambling), each in its own way, and swing against the legs
	var in_z := 0.25   # left arm hangs out to +x: a negative z turn brings it in
	var ul := up * (1.0 if _swipe >= 0.0 else 0.25)
	var ur := up * (1.0 if _swipe <= 0.0 else 0.25)
	var dl := slam * (1.0 if _swipe >= 0.0 else 0.25)
	var dr := slam * (1.0 if _swipe <= 0.0 else 0.25)
	_rot(3, Vector3(-arm_fwd * _reach_l * amt + sin(ph - 0.3) * 0.45 * amt - ul * 2.5 - dl * 0.75, 0, -in_z - 0.3 * dl * absf(_swipe) + _kick.x * 0.5))
	_rot(4, Vector3(-0.35 - 0.3 * amt - 0.7 * ul + 0.3 * dl, 0, 0))
	_rot(5, Vector3(-arm_fwd * _reach_r * amt - sin(ph - 0.3) * 0.45 * amt - ur * 2.5 - dr * 0.75, 0, in_z + 0.3 * dr * absf(_swipe) + _kick.x * 0.5))
	_rot(6, Vector3(-0.35 - 0.3 * amt - 0.7 * ur + 0.3 * dr, 0, 0))
	if spec.has("glide"):   # it floats: the robe trails behind and sways, the arms reach
		var w := _phase if not moving else Time.get_ticks_msec() * 0.0021
		_float = lerpf(_float, amt, minf(1.0, delta * 3.0))
		_rot(0, Vector3(lean * 0.5 + 0.1 * slam, sin(w * 0.7) * 0.06, sin(w) * 0.035))
		for k in 2:
			_rot(7 + k * 2, Vector3(0.22 * _float + 0.07 * sin(w + k * 1.3), 0, 0.05 * sin(w * 0.8 + k)))
			_rot(8 + k * 2, Vector3(0.42 * _float + 0.13 * sin(w - 0.9 + k * 1.3), 0, 0.06 * sin(w * 0.8 - 0.7 + k)))
		_rot(3, Vector3(-0.25 - arm_fwd * _float + 0.07 * sin(w * 0.9) - ul * 2.3 - dl * 0.75, 0, -in_z * 0.4))
		_rot(5, Vector3(-0.35 - arm_fwd * _float + 0.07 * sin(w * 0.9 + 1.7) - ur * 2.3 - dr * 0.75, 0, in_z * 0.4))
		_root.position.y = 0.95 * h / 1.9 + (float(spec["glide"]) + 0.018 * sin(w * 1.3) - _low) * h
		return
	_root.position.y = 0.95 * h / 1.9 + (absf(s) * 0.025 - maxf(0.0, -s) * 0.02 * _limp) * h * amt - _low * h

## How this one carries itself: no two in a crowd walk the same
func _own_way() -> void:
	var big: bool = spec.get("r_torso", 0.0) > 0.3
	_limp = 0.0 if big else maxf(0.0, randf_range(-0.6, 1.0))
	_hunch = randf_range(0.8, 1.7) if not big else 1.0
	_loll = randf_range(-0.28, 0.28) if not big else 0.0
	_reach_l = randf_range(0.2, 2.2) if not big else 1.0
	_reach_r = randf_range(0.2, 2.2) if not big else 1.0
	_phase = randf() * TAU
	_falls = randi() % 4

## Rocked by a hit: x = to its side, y = backwards or forwards (radians, about)
func rock(k: Vector2) -> void:
	_kick_v += k * 11.0

func _rot(i: int, e: Vector3) -> void:
	if not _add.is_empty():
		e += _add[i]
	skeleton.set_bone_pose_rotation(i, Quaternion.from_euler(e))
