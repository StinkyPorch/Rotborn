class_name MeshyRig
extends Node3D
## Gives an unrigged model (the Meshy miner and giant) a simple skeleton in code and walks it
## procedurally. Joint spots are measured from the mesh (it comes in about 1.9 units tall,
## centred on the origin, facing +Z, arms slightly out). Each vertex follows its nearest bones,
## blended near the joints, so knees and elbows bend instead of the model sliding along stiff.
## Same calls as HeroModel: set_state("idle"/"run"/"dead") and attack(period).

const BONES := ["hips", "chest", "head", "arm_l", "fore_l", "arm_r", "fore_r", "thigh_l", "shin_l", "thigh_r", "shin_r"]
const ZONES := [0.0, 0.5, 1.0, 0.8, 1.0, 0.8, 1.0, 0.0, 0.0, 0.0, 0.0]   # 0 trousers, 0.5 shirt, 1 bare skin
const PARENT := [-1, 0, 1, 1, 3, 1, 5, 0, 7, 0, 9]
const FEET := [11, 12]       # bones of a model with "feet": ankles of its own, so its soles lie flat (2027-01-01: the miner went on tiptoe)

## Joint spots in mesh units, left side given (x > 0); the right side mirrors it.
## "r" = how thick each body part is, so wide parts don't pull in their neighbours.
const SPECS := {
	# (2026-12-24: a scan; 2027-01-01: sculpted in layers of clothes, tools/blender/miner_body.py)
	"miner": {"file": "res://models/enemies/miner.glb", "grown": Color(0.95, 0.95, 0.85), "tone": 1.2,
		"pelvis": Vector3(0, -0.18, 0), "chest": Vector3(0, 0.12, -0.02), "neck": Vector3(0, 0.42, 0.03), "top": Vector3(0, 0.82, 0.13),
		"shoulder": Vector3(0.315, 0.36, -0.01), "elbow": Vector3(0.465, 0.07, 0.005), "hand": Vector3(0.53, -0.22, 0.05), "tip": Vector3(0.535, -0.42, 0.08),
		"hip": Vector3(0.12, -0.22, 0.0), "knee": Vector3(0.165, -0.55, 0.025), "ankle": Vector3(0.183, -0.86, -0.01),
		"r_torso": 0.24, "r_head": 0.14, "r_arm": 0.105, "r_leg": 0.11, "lean": 0.27, "swings": -1.0, "arm_fwd": 0.55, "feet": true},
	# (2027-01-01: tools/blender/thief_body.py; its sack: thief.gd)
	"thief": {"file": "res://models/enemies/thief.glb", "grown": Color(1.0, 0.85, 0.7), "tone": 1.3,
		"pelvis": Vector3(0, -0.3, 0), "chest": Vector3(0, 0.02, 0.0), "neck": Vector3(0, 0.3, 0.1), "top": Vector3(0, 0.72, 0.2),
		"shoulder": Vector3(0.27, 0.24, 0.03), "elbow": Vector3(0.44, -0.08, 0.02), "hand": Vector3(0.5, -0.42, 0.1), "tip": Vector3(0.51, -0.66, 0.13),
		"hip": Vector3(0.15, -0.36, 0.0), "knee": Vector3(0.24, -0.6, 0.06), "ankle": Vector3(0.22, -0.86, -0.02),
		"r_torso": 0.25, "r_head": 0.19, "r_arm": 0.08, "r_leg": 0.1, "lean": 0.3, "arm_fwd": 0.3, "feet": true},
	"giant": {"file": "res://models/meshy/fungal_giant_v2.glb",
		"pelvis": Vector3(0, -0.4, 0), "chest": Vector3(0, 0.15, 0), "neck": Vector3(0, 0.55, 0), "top": Vector3(0, 0.95, 0),
		"shoulder": Vector3(0.45, 0.3, -0.03), "elbow": Vector3(0.56, -0.05, 0.04), "hand": Vector3(0.55, -0.35, 0.06), "tip": Vector3(0.51, -0.47, 0.07),
		"hip": Vector3(0.2, -0.42, -0.03), "knee": Vector3(0.28, -0.68, -0.04), "ankle": Vector3(0.33, -0.88, -0.01),
		"r_torso": 0.35, "r_head": 0.25, "r_arm": 0.12, "r_leg": 0.13, "lean": 0.1, "arm_fwd": 0.2},
	# (2026-12-24) the other bosses, sculpted in Blender (tools/blender/boss_bodies.py). "grown": colour and glow
	# in the vertices, seen in this light; UV2.x says which bone a stiff part hangs on.
	# (2026-12-26) three mini bosses (tools/blender/mini_bodies.py)
	"rot_brute": {"file": "res://models/enemies/rot_brute.glb", "grown": Color(1.0, 0.65, 0.5), "tone": 1.6,
		"pelvis": Vector3(0, -0.3, 0), "chest": Vector3(0, 0.1, 0), "neck": Vector3(0, 0.42, 0.16), "top": Vector3(0, 0.62, 0.32),
		"shoulder": Vector3(0.46, 0.35, -0.04), "elbow": Vector3(0.65, -0.04, 0.02), "hand": Vector3(0.68, -0.44, 0.08), "tip": Vector3(0.7, -0.62, 0.09),
		"hip": Vector3(0.2, -0.38, 0.0), "knee": Vector3(0.27, -0.62, 0.03), "ankle": Vector3(0.29, -0.88, 0.0),
		"r_torso": 0.38, "r_head": 0.16, "r_arm": 0.16, "r_leg": 0.16, "lean": 0.2, "arm_fwd": 0.15, "step": 0.85},
	"bramble_king": {"file": "res://models/enemies/bramble_king.glb", "grown": Color(0.85, 1.0, 0.75), "tone": 1.25,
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

## Ways to walk (2026-12-27). lean: how far it stoops, low: how deep it goes in the knees, sway and twist: of the
## body with each step, arm: [how far up in front, out to the side, elbow] left and right, swing: of the arms, stiff:
## of one leg (it drags), lift: of the feet, head: how far up it looks, loll: of the head to one side
const STYLES := {
	"plain": {"lean": 1.0, "low": 0.03, "sway": 0.06, "twist": 0.18, "arm": [[0.0, 0.0, 0.35], [0.0, 0.0, 0.35]], "swing": 0.55, "stiff": 0.0, "lift": 1.0, "head": 0.8, "loll": 0.0},
	"digger": {"lean": 1.35, "low": 0.07, "sway": 0.11, "twist": 0.22, "arm": [[0.3, 0.12, 0.3], [0.7, 0.2, 0.6]], "swing": 0.45, "stiff": 0.25, "lift": 0.9, "head": 0.85, "loll": 0.12},
	"shambler": {"lean": 1.15, "low": 0.07, "sway": 0.09, "twist": 0.12, "arm": [[1.25, 0.05, 0.25], [0.95, 0.1, 0.55]], "swing": 0.16, "stiff": 0.15, "lift": 0.75, "head": 0.6, "loll": 0.22},
	"dragger": {"lean": 1.4, "low": 0.08, "sway": 0.17, "twist": 0.26, "arm": [[0.15, 0.05, 0.12], [0.8, 0.24, 0.5]], "swing": 0.35, "stiff": 1.0, "lift": 0.8, "head": 0.7, "loll": 0.3},
	"prowler": {"lean": 2.2, "low": 0.15, "sway": 0.07, "twist": 0.2, "arm": [[0.75, 0.22, 0.55], [0.75, 0.22, 0.55]], "swing": 0.5, "stiff": 0.0, "lift": 1.15, "head": 1.0, "loll": 0.0},
	"runner": {"lean": 1.6, "low": 0.09, "sway": 0.05, "twist": 0.3, "arm": [[-0.55, 0.3, 0.25], [-0.55, 0.3, 0.25]], "swing": 0.3, "stiff": 0.0, "lift": 1.35, "head": 1.0, "loll": 0.0},
	"clawer": {"lean": 1.3, "low": 0.10, "sway": 0.08, "twist": 0.2, "arm": [[1.0, 0.35, 0.9], [1.3, 0.35, 0.8]], "swing": 0.2, "stiff": 0.0, "lift": 1.0, "head": 0.9, "loll": -0.18},
	"loose": {"lean": 0.8, "low": 0.06, "sway": 0.15, "twist": 0.42, "arm": [[0.1, 0.02, 0.1], [0.1, 0.02, 0.1]], "swing": 1.0, "stiff": 0.35, "lift": 1.1, "head": 0.1, "loll": 0.4},
	"rot_brute": {"lean": 1.4, "low": 0.04, "sway": 0.12, "twist": 0.3, "arm": [[0.15, 0.12, 0.3], [0.15, 0.12, 0.3]], "swing": 0.5, "stiff": 0.0, "lift": 0.9, "head": 0.9, "loll": 0.0},
	"bramble_king": {"lean": 0.7, "low": 0.02, "sway": 0.04, "twist": 0.13, "arm": [[0.35, 0.15, 0.7], [0.1, 0.1, 0.35]], "swing": 0.3, "stiff": 0.0, "lift": 0.8, "head": 0.9, "loll": 0.0},
	"thief": {"lean": 1.5, "low": 0.08, "sway": 0.08, "twist": 0.28, "arm": [[0.5, 0.25, 0.9], [0.5, 0.25, 0.9]], "swing": 0.8, "stiff": 0.0, "lift": 1.4, "head": 1.0, "loll": 0.0},
	"bilemother": {"lean": 0.4, "low": 0.02, "sway": 0.16, "twist": 0.24, "arm": [[0.35, 0.3, 0.6], [0.35, 0.3, 0.6]], "swing": 0.35, "stiff": 0.0, "lift": 1.2, "head": 0.5, "loll": 0.0},
}
const CROWD_STYLES := ["shambler", "shambler", "dragger", "prowler", "runner", "clawer", "loose", "digger"]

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
var _style: Dictionary = STYLES["plain"]
var _side := 1.0             # which side its bad leg, raised arm and so on is
var _blow := Vector2.ZERO    # where the last hit came from
var _falls := 0
var _going := 0.0            # 0 stands, 1 on its way
var _vel := Vector3.ZERO     # its way over the floor, as it stands
var _yaw := INF
var _life := 0.0
var _turning := 0.0          # how fast it turns
var _up := 0.0
var _slam := 0.0
var _dangle := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])   # how each arm hangs (left, right) and how fast it goes
var slope := Vector2.ZERO     # how the floor rises to its side and ahead (enemy.gd)
var _slope := Vector2.ZERO
var _foot := 1.0             # 1: the feet stay where they are set down, 0: a pose has the legs
var _from: Array[Quaternion] = []
var _hit_at := 0.22          # the swing lands this long after it starts (enemy.gd SWING_TIME)
var _swipe := 0.0            # 0 both arms, 1 left, -1 right, 2 its teeth
var _kick := Vector2.ZERO
var _kick_v := Vector2.ZERO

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
	if spec.has("feet"):
		for i in 2:
			skeleton.add_bone(["foot_l", "foot_r"][i])
			skeleton.set_bone_parent(FEET[i], 8 + i * 2)
			skeleton.set_bone_rest(FEET[i], Transform3D(Basis(), rests[FEET[i]] - rests[8 + i * 2]))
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
		gm.shader = load("res://shaders/foe_grown.gdshader")
		gm.set_shader_parameter("detail", load("res://textures/boss_detail.png"))
		gm.set_shader_parameter("hero", s["grown"])
		gm.set_shader_parameter("tone", s.get("tone", 1.0))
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
		if s.has("feet") and p.y < s["ankle"].y + 0.08:   # below the ankle the shin hands over to the foot
			var k := smoothstep(s["ankle"].y + 0.08, s["ankle"].y - 0.01, p.y)
			for q in 3:
				var b: int = bones[i * 4 + q]
				if (b == 8 or b == 10) and weights[i * 4 + q] > 0.0:
					bones[i * 4 + 3] = FEET[0 if b == 8 else 1]
					weights[i * 4 + 3] += weights[i * 4 + q] * k
					weights[i * 4 + q] *= 1.0 - k
	if OS.get_environment("PROBE_RIG") != "":
		var cnt := {}
		for i in verts.size():
			cnt[BONES[bones[i * 4]]] = cnt.get(BONES[bones[i * 4]], 0) + 1
		print("RIG ", s["file"], " verts=", verts.size(), " ms=", Time.get_ticks_msec() - _t0, " main_bone=", cnt)
	if mat is ShaderMaterial and mat.get_shader_parameter("zones") != null:   # which part of him a corner is, for critter.gdshader
		var part := PackedColorArray()
		part.resize(verts.size())
		for i in verts.size():
			var a := 0.0
			for q in 3:
				a += weights[i * 4 + q] * ZONES[bones[i * 4 + q]]   # (feet: 0, as the trousers)
			part[i] = Color(1, 1, 1, a)
		arrays[Mesh.ARRAY_COLOR] = part
	if s.has("grown"):   # where each corner lay at rest, for the grain of foe_grown.gdshader (the pins above are read by now)
		var spot: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
		var spot2 := PackedVector2Array()
		spot2.resize(verts.size())
		for i in verts.size():
			spot[i].y = verts[i].x
			spot2[i] = Vector2(verts[i].y - 10.0, verts[i].z)   # (below zero, or outlines take it for cloth that swings: hero_sway.gdshaderinc)
		arrays[Mesh.ARRAY_TEX_UV] = spot
		arrays[Mesh.ARRAY_TEX_UV2] = spot2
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
	if s.has("feet"):
		for i in 2:
			rests.append(s["ankle"] * (Vector3.ONE if i == 0 else m))
			skin.add_named_bind(["foot_l", "foot_r"][i], Transform3D(Basis(), rests[FEET[i]]).affine_inverse())
	return [out, skin, rests]

## Down it goes, away from the blow: on its back, its face or its side, or its knees give and it folds up
func _fall(h: float) -> void:
	var b := smoothstep(0.0, 0.2, _dead_t)
	var late := 0.2 if _falls >= 4 else 0.04      # (on its knees first)
	var k := clampf((_dead_t - late) / 0.42, 0.0, 1.0)
	k = k * k
	var rest := clampf((_dead_t - late - 0.42) / 0.24, 0.0, 1.0)
	var bump := sin(rest * PI) * 0.07   # it bounces once
	var a := (k - bump) * 1.48
	var knees := b * (1.0 - k) * (1.0 if _falls >= 4 else 0.45)
	match _falls:
		0, 4: _root.rotation = Vector3(a, 0, 0.2 * k * _side)
		1: _root.rotation = Vector3(-0.4 * a, 0.5 * k, 0.9 * a)
		2: _root.rotation = Vector3(-0.4 * a, -0.5 * k, -0.9 * a)
		5: _root.rotation = Vector3(0.75 * a, 1.9 * k * _side, 0.5 * a * _side)   # spun round by it
		_: _root.rotation = Vector3(-a, 0, -0.15 * k * _side)
	_root.position.y = 0.95 * h / 1.9 * (1.0 - 0.36 * knees - 0.77 * k + 0.1 * bump)
	var fwd := _falls in [0, 4, 5]
	var limp := b * (1.0 - 0.6 * k)
	var fold := 1.6 if _falls >= 4 else 0.9
	skeleton.set_bone_pose_position(0, skeleton.get_bone_pose_position(0).lerp(skeleton.get_bone_rest(0).origin, b))
	_rot(0, Vector3(0.1 * b * (1.0 - k) * (1.0 if fwd else -1.0), 0, 0))
	_rot(1, Vector3((0.4 if fwd else -0.35) * b * (1.0 - 0.8 * k), 0.25 * k * _side, 0))
	_rot(2, Vector3((0.55 if fwd else -0.55) * b * (1.0 - 0.7 * k) - 0.25 * bump, 0.5 * k * _side, _loll))
	_rot(3, Vector3((-1.0 if fwd else 0.7) * b * (1.0 - k) - 1.1 * k * maxf(_side, 0.0), 0, (0.8 + 0.9 * maxf(_side, 0.0)) * k))
	_rot(4, Vector3(-0.35 - 0.5 * k, 0, 0))
	_rot(5, Vector3((-0.8 if fwd else 0.6) * b * (1.0 - k) - 1.1 * k * maxf(-_side, 0.0), 0, (-0.8 - 0.9 * maxf(-_side, 0.0)) * k))
	_rot(6, Vector3(-0.35 - 0.3 * k, 0, 0))
	_rot(7, Vector3(-0.75 * fold * limp - 0.3 * k * maxf(_side, 0.0), 0, 0.15 * k))
	_rot(8, Vector3(1.5 * fold * limp + 0.5 * k * maxf(_side, 0.0), 0, 0))
	_rot(9, Vector3(-0.55 * fold * limp - 0.3 * k * maxf(-_side, 0.0), 0, -0.15 * k))
	_rot(10, Vector3(1.2 * fold * limp + 0.5 * k * maxf(-_side, 0.0), 0, 0))
	if spec.has("feet"):
		for f: int in FEET:
			skeleton.set_bone_pose_rotation(f, skeleton.get_bone_pose_rotation(f).slerp(Quaternion(Vector3.RIGHT, 0.35), b * 0.3))
	if _dead_t < 0.2 and not _from.is_empty():   # from however it stood
		for i in BONES.size():
			skeleton.set_bone_pose_rotation(i, _from[i].slerp(skeleton.get_bone_pose_rotation(i), b))

func _die_how() -> void:
	_from.clear()
	for i in BONES.size():
		_from.append(skeleton.get_bone_pose_rotation(i))
	if spec.get("r_torso", 0.0) > 0.3 or _blow.length_squared() < 0.0001:
		return
	if absf(_blow.x) > absf(_blow.y) * 1.2:
		_falls = [1 if _blow.x > 0.0 else 2, 1 if _blow.x > 0.0 else 2, 5].pick_random()
	else:
		_falls = [3, 3, 3, 4, 5].pick_random() if _blow.y < 0.0 else [0, 0, 4].pick_random()

func set_state(st: String) -> void:
	if st == _state:
		return
	_state = st
	if st == "dead":
		_dead_t = 0.0
		if not spec.is_empty() and not _style.is_empty():
			_die_how()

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
	_blow = Vector2.ZERO
	_going = 0.0
	_vel = Vector3.ZERO
	_yaw = INF
	_turning = 0.0
	_up = 0.0
	_slam = 0.0
	slope = Vector2.ZERO
	_slope = Vector2.ZERO
	_foot = 1.0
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
	_foot = lerpf(_foot, 0.0 if want.has(7) else 1.0, k)

func attack(period: float = 0.6, hit_at: float = 0.22) -> void:
	_hit_at = hit_at
	_swipe = [0.0, 1.0, -1.0, 1.0, -1.0, 2.0][randi() % 6] if spec.get("r_torso", 0.0) < 0.3 else [0.0, 1.0, -1.0][randi() % 3]
	if spec.has("swings") and randf() < 0.75:   # (the arm that holds something)
		_swipe = spec["swings"]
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
	var gone := gp - _last_pos
	_last_pos = gp
	gone.y = 0.0
	var h: float = _root.scale.y * 1.9
	if _dead_t >= 0.0:
		_dead_t += delta
		_fall(h)
		return
	var big := maxf(_root.global_basis.y.length(), 0.01)      # metres to one of its own
	var way := global_basis.inverse() * gone * (global_basis.y.length() / maxf(delta, 0.001) / big)
	if way.length() > 14.0:   # (put somewhere else)
		way = _vel
	_vel = _vel.lerp(way, 1.0 - exp(-delta * 14.0))
	_speed = _vel.length() * big
	var yaw := global_rotation.y
	if _yaw == INF:
		_yaw = yaw
	_turning = lerpf(_turning, clampf(wrapf(yaw - _yaw, -PI, PI) / maxf(delta, 0.001), -6.0, 6.0), 1.0 - exp(-delta * 7.0))
	_yaw = yaw
	var moving := _speed > 0.25 * big
	_going = lerpf(_going, 1.0 if moving else 0.0, 1.0 - exp(-delta * 9.0))
	var amt := _going
	if spec.get("r_torso", 0.0) > 0.25:
		_strike(delta)
	_kick_v += (-_kick * 190.0 - _kick_v * 15.0) * minf(delta, 0.04)
	_kick = (_kick + _kick_v * minf(delta, 0.04)).limit_length(0.6)
	# a stride as long as its legs allow: a walk when it is slow, a run with both feet off the floor when it's fast
	_slope = _slope.lerp(slope, 1.0 - exp(-delta * 10.0))
	var hip: Vector3 = spec["hip"]
	var ankle: Vector3 = spec["ankle"]
	var leg := hip.y - ankle.y
	var sp := _vel.length()
	var g := smoothstep(1.6, 4.2, sp / maxf(leg / 0.63, 0.5))
	var long := leg * lerpf(1.7, 3.1, g)
	var duty := lerpf(0.62, 0.42, g)
	_phase = fposmod(_phase + delta * (sp / long if moving else 0.0) * TAU, TAU * 64.0)
	_life += delta
	var u := _phase / TAU
	var ph := _phase - duty * PI          # (0: over its left leg)
	var s := sin(ph)
	var c := cos(ph)
	var st := _style
	var stiff: float = st["stiff"]
	var lean: float = spec["lean"] * float(st["lean"]) * _hunch * lerpf(0.55, 1.0, amt)
	# a swing: it draws back, comes down hard as the hit lands, hangs there, and drops
	var up := 0.0
	var slam := 0.0
	if _attack_t > 0.0:
		_attack_t -= delta
		var t := _attack_len - _attack_t + 0.02
		up = smoothstep(0.0, _hit_at * 0.7, t) * (1.0 - smoothstep(_hit_at * 0.78, _hit_at * 1.08, t))
		slam = smoothstep(_hit_at * 0.78, _hit_at * 1.08, t) * (1.0 - smoothstep(_hit_at * 1.1 + 0.12, _attack_len, t))
	var quick := 1.0 - exp(-delta * 45.0)
	_up = lerpf(_up, up, quick)
	_slam = lerpf(_slam, slam, quick)
	up = _up
	slam = _slam
	var bite := _swipe == 2.0
	var arm_side := 0.0 if bite else _swipe
	var breath := sin(_life * 1.7 + _limp * 9.0)
	var idle := 1.0 - amt
	# hips: over the foot that stands, down as the feet are far apart, forward with a blow
	var sway: float = st["sway"]
	var twist: float = st["twist"] * amt
	var bob := cos(2.0 * ph) * lerpf(0.022, -0.04, g) * amt * leg / 0.63
	var sink: float = (float(st["low"]) + 0.03 * g * amt + 0.03 * slam + 0.02 * up) * leg / 0.63
	var limping := stiff * maxf(0.0, -c * _side) * amt
	var man := 1.0 if spec.has("feet") else 0.0
	sink += man * (0.05 * slam + 0.03 * up) * leg / 0.63
	var hips := Vector3((c * 0.045 + 0.02 * sin(_life * 0.8) * idle) * (1.0 + sway * 3.0) * (amt + idle) * leg / 0.63 + _kick.x * -0.1,
			bob - sink - 0.05 * limping + 0.006 * breath * idle, -0.09 * up + (0.12 + 0.08 * man) * slam + 0.02 * g * amt + _kick.y * 0.14)
	var pel := Vector3(lean * (0.35 + 0.2 * man) - 0.08 * up + (0.14 + 0.12 * man) * slam, -s * twist * 0.8 + arm_side * (0.2 * up - 0.25 * slam), -c * sway * 0.55 * amt - _turning * 0.022 * amt + 0.03 * sin(_life * 0.8) * idle)
	_rot(0, pel)
	var qh := Quaternion.from_euler(pel + (_add[0] if not _add.is_empty() else Vector3.ZERO))
	var rest0: Vector3 = spec["pelvis"]
	skeleton.set_bone_pose_position(0, rest0 + hips)
	_rot(1, Vector3(lean * 0.9 + 0.025 * breath - (0.3 - 0.06 * man) * up + (0.62 if bite else 0.45) * slam + _kick.y + 0.05 * cos(2.0 * ph - 0.6) * amt * (0.4 + g),
			s * twist * 1.5 + (0.4 * up - 0.55 * slam) * arm_side + _turning * 0.05, c * sway * 0.9 * amt + _kick.x - _turning * 0.02 * amt - 0.12 * limping * _side))
	# the head keeps its eyes on you, a little late, and lolls to one side
	var look: float = st["head"]
	_rot(2, Vector3(-lean * 1.2 * look + 0.05 * sin(_life * 0.9) + 0.07 * cos(2.0 * ph - 1.4) * amt - 0.15 * up + (0.35 * up - 0.3 * slam if bite else -0.15 * slam) + _kick.y * 0.9,
			(-s * twist * 0.6 + 0.1 * _turning) * look + 0.12 * sin(_life * 0.55) * idle, _loll + 0.1 * sin(ph - 0.9) * amt * (1.0 + absf(_loll) * 2.0) + _kick.x * 0.9))
	# legs: a foot that is down stays where it is
	for i in 2:
		var sd := 1.0 - 2.0 * i
		var bad := stiff * maxf(0.0, sd * _side)
		var w := fposmod(u + 0.5 * i, 1.0)
		var along := 0.0
		var high := 0.0
		var reach := duty * long * 0.5
		if w < duty:
			var q := w / duty
			along = reach * (1.0 - 2.0 * q)
			high = 0.07 * smoothstep(0.72, 1.0, q)      # (up on its toes)
		else:
			var q := (w - duty) / (1.0 - duty)
			along = reach * (2.0 * q * q * (3.0 - 2.0 * q) - 1.0)
			high = (sin(q * PI) * lerpf(0.13, 0.26, g) * float(st["lift"]) + 0.07 * (1.0 - smoothstep(0.0, 0.3, q))) * (1.0 - 0.75 * bad)
		var dir := _vel / sp if sp > 0.05 else Vector3.BACK
		var goal := Vector3(ankle.x * sd, ankle.y, ankle.z + ((0.05 + 0.07 * man) * sd * _side) * idle) + (dir * along + Vector3(0, high * leg / 0.63, 0)) * amt
		var tip := 0.0   # the sole: toes up as the heel lands, heel up as it pushes off
		if man > 0.0:
			var ahead := sd == (-arm_side if arm_side != 0.0 else _side)   # he steps into a blow with the other leg
			goal += Vector3(0, 0.10 * 4.0 * slam * (1.0 - slam) if ahead else 0.0, (0.26 if ahead else -0.10) * slam - (0.05 * up if ahead else 0.0)) * (1.0 - 0.6 * amt)
			if w < duty:
				var q := w / duty
				tip = -0.38 * (1.0 - smoothstep(0.0, 0.16, q)) + 0.62 * smoothstep(0.66, 1.0, q)
			else:
				var q := (w - duty) / (1.0 - duty)
				tip = lerpf(0.62, -0.38, smoothstep(0.05, 0.85, q))
			tip = tip * amt * (1.0 - 0.5 * bad) * clampf(dir.z, -0.4, 1.0) + (0.0 if ahead else 0.45 * slam * (1.0 - 0.6 * amt))
			if not ahead:
				goal.y += 0.05 * slam * (1.0 - 0.6 * amt)
		goal.y += clampf(goal.x * _slope.x + goal.z * _slope.y, -0.3, 0.3)
		_put_foot(7 + i * 2, qh, rest0 + hips, goal, Vector3(sd, 1, 1))
		if man > 0.0:
			var shin := qh * skeleton.get_bone_pose_rotation(7 + i * 2) * skeleton.get_bone_pose_rotation(8 + i * 2)
			skeleton.set_bone_pose_rotation(FEET[i], shin.inverse() * Quaternion.from_euler(Vector3(tip, 0.18 * sd, 0)))
	# arms: hang from the shoulders by a spring, so they swing on when it stops and fly up when it is hit
	var in_z := 0.25   # left arm hangs out to +x: a negative z turn brings it in
	var arms: Array = st["arm"]
	for i in 2:
		var sd := 1.0 - 2.0 * i
		var pose: Array = arms[i if _side > 0.0 else 1 - i]
		var share := 1.0 if arm_side == 0.0 or arm_side == sd else 0.25
		var ua := up * share
		var da := slam * share
		if bite:   # both thrown back
			ua = -0.25 * up - 0.1 * slam
			da = 0.0
		var ready := lerpf(0.45, 1.0, amt)
		var want: float = -(float(pose[0]) * ready + float(spec["arm_fwd"]) * 0.25 * amt) * (_reach_l if i == 0 else _reach_r) \
				- sd * s * float(st["swing"]) * lerpf(0.7, 1.0, g) * amt + lean * 0.6 - ua * 2.5 - da * 0.7
		var tight := lerpf(130.0, 900.0, clampf((up + slam) * 1.5, 0.0, 1.0))
		var dt := minf(delta, 0.04)
		_dangle[i + 2] = (_dangle[i + 2] + (want - _dangle[i]) * tight * dt) / (1.0 + sqrt(tight) * 1.15 * dt + tight * dt * dt)
		_dangle[i] += _dangle[i + 2] * dt
		var lag := clampf(_dangle[i + 2] * 0.035, -0.5, 0.5)
		_rot(3 + i * 2, Vector3(_dangle[i], 0, sd * (-in_z + float(pose[1]) * ready + 0.5 * absf(_kick.x) - 0.3 * da * absf(arm_side)) + _kick.x * 0.5))
		_rot(4 + i * 2, Vector3(-0.2 - float(pose[2]) * ready + 0.12 * sin(_life * 1.3 + i * 2.0) * float(pose[2]) - 0.7 * maxf(ua, 0.0) + 0.3 * da + lag - 0.25 * g * amt, 0, 0))
	_root.position.y = 0.95 * h / 1.9 - _low * h - _slope.length() * 0.06 * h

## Bends a leg so that its ankle comes to `goal`; qh, at: how the hips are turned, and where they are
func _put_foot(b: int, qh: Quaternion, at: Vector3, goal: Vector3, m: Vector3) -> void:
	var u: Vector3 = (spec["knee"] - spec["hip"]) * m
	var v: Vector3 = (spec["ankle"] - spec["knee"]) * m
	var t: Vector3 = qh.inverse() * (goal - at) - (spec["hip"] - spec["pelvis"]) * m
	var a := u.y * v.y + u.z * v.z
	var k := u.z * v.y - u.y * v.z
	var far := sqrt(a * a + k * k)
	var c := clampf((t.length_squared() - u.length_squared() - v.length_squared()) * 0.5 - u.x * v.x, -far * 0.6, far * 0.996)
	var bend := atan2(k, a) + acos(c / far)
	var q2 := Quaternion(Vector3.RIGHT, bend)
	var q1 := Quaternion((u + q2 * v).normalized(), t.normalized())
	if _foot < 0.99:   # (a pose of its own)
		q1 = Quaternion.from_euler(_add[b]).slerp(q1, _foot)
		q2 = Quaternion.from_euler(_add[b + 1]).slerp(q2, _foot)
	skeleton.set_bone_pose_rotation(b, q1)
	skeleton.set_bone_pose_rotation(b + 1, q2)

## How this one carries itself: no two in a crowd walk the same
func _own_way() -> void:
	var big: bool = spec.get("r_torso", 0.0) > 0.3
	_style = STYLES[CROWD_STYLES.pick_random()] if spec.get("file", "").contains("miner") else {}
	for id: String in STYLES:
		if _style.is_empty() and String(spec.get("file", "")).contains(id):
			_style = STYLES[id]
	if _style.is_empty():
		_style = STYLES["plain"]
	_side = 1.0 if randf() < 0.5 else -1.0
	_limp = randf()
	_hunch = randf_range(0.8, 1.25) if not big else 1.0
	_loll = float(_style["loll"]) * _side * randf_range(0.4, 1.2) + (randf_range(-0.1, 0.1) if not big else 0.0)
	_reach_l = randf_range(0.75, 1.2) if not big else 1.0
	_reach_r = randf_range(0.75, 1.2) if not big else 1.0
	_phase = randf() * TAU
	_life = randf() * 20.0
	_falls = randi() % 5

## Rocked by a hit: x = to its side, y = backwards or forwards (radians, about)
func rock(k: Vector2) -> void:
	_blow = k
	_kick_v += k * 11.0

func _rot(i: int, e: Vector3) -> void:
	if not _add.is_empty():
		e += _add[i]
	skeleton.set_bone_pose_rotation(i, Quaternion.from_euler(e))
