extends Node3D
## (Loaded by path: const ARMS := preload("res://view_arms.gd"))
## Your own arms and weapon in first person (2026-12-29, first_person.gd). They are the hero's own: the same model,
## sleeves and weapon as everyone else sees, cut down to the arms and put in front of the camera. Hands and weapon
## are placed where they read well on the screen (POSES, in metres from the eye: x right, y up, -z ahead) and the
## arms reach for them. Only your camera sees them, and they are squeezed towards it in depth, so they never cut
## into a wall you stand against; their own field of view keeps their shape whatever yours is set to.

const LAYER := 1 << 19         # nothing else uses it: your headlamp and the flash of a shot leave it out
const FOV := 56.0
const ORB := 0.13             # the witch's small one, between her hands
const SQUEEZE := 0.36          # how much nearer they are drawn, in depth only
const GOLDEN := 26.0           # how quickly the hands follow (per second)

## Where the hands are. A hand: [where, which way what it holds points, which way the knuckles point].
## rest: right, left. hold: the left hand is on the same handle, this far along it (metres), instead.
## hits: what an attack looks like, one after the other: keys of [when (0 the blow lands .. 1 the next one), right, left or null]
## show: a flourish for Q, [seconds, keys]
const POSES := {
	"bow": {"rest": [[Vector3(0.19, -0.17, -0.50), Vector3(0.10, 0.97, -0.18), Vector3(-0.15, 0.0, -1.0)], [Vector3(-0.16, -0.25, -0.40), Vector3(0.45, 0.75, -0.30), Vector3(0.5, 0.1, -0.9)]],
		"hits": [[[0.0, [Vector3(0.09, -0.075, -0.56), Vector3(0.26, 0.96, 0.02), Vector3(-0.03, 0.03, -1.0)], [Vector3(0.06, -0.17, -0.29), Vector3(-0.2, 1.0, 0.0), Vector3(0.25, 0.05, -1.0)]],
			[0.08, [Vector3(0.10, -0.09, -0.53), Vector3(0.24, 0.95, -0.12), Vector3(-0.03, 0.03, -1.0)], [Vector3(0.02, -0.20, -0.22), Vector3(-0.2, 1.0, 0.1), Vector3(0.15, 0.2, -1.0)]],
			[0.30, [Vector3(0.10, -0.09, -0.54), Vector3(0.24, 0.95, -0.04), Vector3(-0.03, 0.03, -1.0)], [Vector3(-0.09, -0.28, -0.27), Vector3(0.3, 0.9, 0.0), Vector3(0.6, 0.1, -0.8)]],
			[0.48, [Vector3(0.09, -0.08, -0.55), Vector3(0.26, 0.96, 0.0), Vector3(-0.03, 0.03, -1.0)], [Vector3(0.085, -0.10, -0.42), Vector3(-0.2, 1.0, 0.0), Vector3(0.35, 0.05, -1.0)]],
			[0.92, [Vector3(0.09, -0.075, -0.56), Vector3(0.26, 0.96, 0.02), Vector3(-0.03, 0.03, -1.0)], [Vector3(0.06, -0.17, -0.29), Vector3(-0.2, 1.0, 0.0), Vector3(0.25, 0.05, -1.0)]]]],
		"show": [0.6, [[0.0, [Vector3(0.12, 0.0, -0.50), Vector3(-0.9, 0.4, -0.1), Vector3(0.0, 0.2, -1.0)], [Vector3(-0.24, -0.02, -0.42), Vector3(-0.3, 0.8, 0.0), Vector3(-0.5, 0.5, -0.8)]], [1.0, [Vector3(0.18, -0.10, -0.50), Vector3(-0.5, 0.85, -0.1), Vector3(0.0, 0.0, -1.0)], [Vector3(-0.28, -0.12, -0.40), Vector3(-0.3, 0.8, 0.0), Vector3(-0.3, 0.3, -0.8)]]]]},
	"knives": {"rest": [[Vector3(0.21, -0.18, -0.46), Vector3(-0.22, 0.80, -0.55), Vector3(-0.30, 0.10, -0.95)], [Vector3(-0.23, -0.24, -0.42), Vector3(0.45, 0.85, 0.0), Vector3(0.35, 0.15, -0.95)]],
		"hits": [[[0.0, [Vector3(0.24, -0.02, -0.38), Vector3(0.05, 0.95, 0.30), Vector3(-0.1, 0.5, -0.85)], null],   # (beside her ear; out at the target, palm down and open; past it; down for the next one)
			[0.12, [Vector3(0.10, -0.11, -0.58), Vector3(-0.92, 0.25, -0.20), Vector3(-0.15, 0.05, -1.0)], [Vector3(-0.26, -0.27, -0.36), Vector3(0.45, 0.85, 0.1), Vector3(0.35, 0.15, -0.95)]],
			[0.28, [Vector3(0.05, -0.18, -0.53), Vector3(-0.90, 0.0, 0.10), Vector3(-0.35, -0.25, -0.90)], null],
			[0.48, [Vector3(0.25, -0.40, -0.36), Vector3(-0.30, 0.90, -0.10), Vector3(-0.25, 0.05, -0.95)], null],
			[0.75, [Vector3(0.22, -0.15, -0.44), Vector3(-0.15, 0.90, -0.30), Vector3(-0.25, 0.2, -0.95)], null],
			[1.0, [Vector3(0.24, -0.03, -0.38), Vector3(0.05, 0.95, 0.28), Vector3(-0.1, 0.5, -0.85)], null]]],
		"show": [0.75, [[0.0, [Vector3(0.15, -0.20, -0.48), Vector3(-0.10, 0.95, -0.25), Vector3(-0.28, 0.2, -0.95)], null], [0.3, [Vector3(0.14, -0.14, -0.48), Vector3(-0.10, 0.95, -0.25), Vector3(-0.28, 0.2, -0.95)], null], [0.8, [Vector3(0.14, -0.19, -0.48), Vector3(-0.10, 0.95, -0.25), Vector3(-0.28, 0.2, -0.95)], null], [1.0, [Vector3(0.17, -0.17, -0.47), Vector3(-0.15, 0.88, -0.40), Vector3(-0.28, 0.2, -0.95)], null]]]},
	"cleave": {"hold": -0.15, "rest": [[Vector3(0.17, -0.20, -0.46), Vector3(-0.38, 0.86, -0.42), Vector3(-0.3, -0.2, -1.0)], null],
		"hits": [[[0.0, [Vector3(0.27, -0.04, -0.42), Vector3(0.55, 0.80, -0.15), Vector3(-0.8, 0.4, -0.6)], null],
			[0.10, [Vector3(0.08, -0.15, -0.58), Vector3(0.05, 0.42, -0.92), Vector3(-1.0, 0.1, -0.1)], null],
			[0.22, [Vector3(-0.16, -0.17, -0.48), Vector3(-0.90, 0.05, -0.55), Vector3(-0.6, -0.5, 0.7)], null],
			[0.45, [Vector3(-0.19, -0.20, -0.45), Vector3(-0.90, 0.18, -0.35), Vector3(-0.4, -0.6, 0.6)], null],
			[1.0, [Vector3(-0.07, -0.13, -0.48), Vector3(-0.45, 0.76, -0.45), Vector3(-0.85, 0.1, -0.55)], null]],
			[[0.0, [Vector3(-0.07, -0.13, -0.48), Vector3(-0.45, 0.76, -0.45), Vector3(-0.85, 0.1, -0.55)], null],
			[0.10, [Vector3(0.04, -0.09, -0.56), Vector3(-0.10, 0.30, -0.95), Vector3(-0.9, 0.5, 0.2)], null],
			[0.22, [Vector3(0.25, -0.17, -0.47), Vector3(0.85, 0.05, -0.55), Vector3(-0.5, 0.6, -0.7)], null],
			[0.45, [Vector3(0.27, -0.18, -0.45), Vector3(0.82, 0.25, -0.40), Vector3(-0.6, 0.6, -0.6)], null],
			[1.0, [Vector3(0.27, -0.05, -0.42), Vector3(0.55, 0.80, -0.15), Vector3(-0.8, 0.4, -0.6)], null]]]},
	"slam": {"rest": [[Vector3(0.23, -0.20, -0.46), Vector3(-0.22, 0.92, -0.34), Vector3(-0.2, -0.3, -1.0)], [Vector3(-0.36, -0.36, -0.50), Vector3(0.30, 1.0, -0.12), Vector3(1.0, -0.25, -0.35)]],
		"hits": [[[0.0, [Vector3(0.24, 0.02, -0.40), Vector3(0.05, 0.95, 0.25), Vector3(-0.1, 0.1, -1.0)], null],
			[0.09, [Vector3(0.15, -0.15, -0.55), Vector3(-0.12, 0.10, -1.0), Vector3(0.0, -1.0, -0.1)], [Vector3(-0.39, -0.39, -0.46), Vector3(0.30, 1.0, -0.12), Vector3(1.0, -0.25, -0.35)]],
			[0.18, [Vector3(0.13, -0.24, -0.55), Vector3(-0.14, -0.30, -1.0), Vector3(0.0, -1.0, 0.2)], null],
			[0.36, [Vector3(0.14, -0.23, -0.54), Vector3(-0.14, -0.18, -1.0), Vector3(0.0, -1.0, 0.1)], null],
			[0.70, [Vector3(0.23, -0.16, -0.45), Vector3(-0.15, 0.92, -0.30), Vector3(-0.2, -0.3, -1.0)], null],
			[1.0, [Vector3(0.24, 0.0, -0.40), Vector3(0.05, 0.95, 0.20), Vector3(-0.1, 0.1, -1.0)], null]]],
		"wall": [Vector3(-0.16, -0.27, -0.55), Vector3(0.05, 1.0, -0.05), Vector3(1.0, 0.0, -0.05)]},
	"spin": {"hold": -0.34, "rest": [[Vector3(0.25, -0.17, -0.48), Vector3(-0.08, 0.84, -0.54), Vector3(-0.75, 0.0, -0.75)], null],
		"hits": [[[0.0, [Vector3(0.28, -0.05, -0.44), Vector3(0.62, 0.62, -0.40), Vector3(-0.7, 0.3, -0.6)], null],
			[0.12, [Vector3(0.06, -0.10, -0.56), Vector3(0.02, 0.25, -0.98), Vector3(-1.0, 0.1, 0.0)], null],
			[0.26, [Vector3(-0.12, -0.14, -0.48), Vector3(-0.88, 0.12, -0.50), Vector3(-0.5, -0.3, 0.8)], null],
			[0.42, [Vector3(-0.13, -0.15, -0.46), Vector3(-0.92, 0.22, -0.30), Vector3(-0.4, -0.3, 0.8)], null],
			[0.75, [Vector3(0.14, -0.12, -0.47), Vector3(-0.20, 0.93, -0.28), Vector3(-0.75, 0.0, -0.75)], null],
			[1.0, [Vector3(0.28, -0.05, -0.44), Vector3(0.60, 0.66, -0.38), Vector3(-0.7, 0.3, -0.6)], null]]],
		"show": [0.7, [[0.0, [Vector3(0.10, 0.02, -0.46), Vector3(-0.10, 1.0, -0.15), Vector3(-1.0, 0.0, -0.3)], null], [1.0, [Vector3(0.12, -0.02, -0.46), Vector3(-0.15, 1.0, -0.2), Vector3(-0.9, 0.0, -0.4)], null]]]},
	"stars": {"rest": [[Vector3(0.23, -0.18, -0.46), Vector3(-0.06, 0.80, -0.60), Vector3(-0.3, -0.7, -0.6)], [Vector3(-0.22, -0.19, -0.48), Vector3(-0.55, 0.70, -0.1), Vector3(0.25, 0.25, -1.0)]],
		"hits": [[[0.0, [Vector3(0.19, -0.07, -0.46), Vector3(0.05, 0.98, -0.10), Vector3(-0.1, 0.1, -1.0)], null],
			[0.12, [Vector3(0.12, -0.12, -0.58), Vector3(-0.12, 0.22, -1.0), Vector3(-0.1, -1.0, -0.2)], null],
			[0.30, [Vector3(0.14, -0.15, -0.55), Vector3(-0.18, 0.30, -0.95), Vector3(-0.1, -1.0, -0.3)], null],
			[0.70, [Vector3(0.21, -0.16, -0.48), Vector3(-0.06, 0.80, -0.60), Vector3(-0.3, -0.7, -0.6)], null],
			[1.0, [Vector3(0.19, -0.08, -0.46), Vector3(0.0, 0.97, -0.18), Vector3(-0.1, 0.1, -1.0)], null]]],
		"show": [0.9, [[0.0, [Vector3(0.15, 0.03, -0.48), Vector3(-0.1, 1.0, -0.15), Vector3(-0.1, 0.1, -1.0)], [Vector3(-0.20, -0.06, -0.46), Vector3(-0.8, 0.3, 0.1), Vector3(0.2, 0.7, -0.8)]], [1.0, [Vector3(0.15, 0.0, -0.48), Vector3(-0.1, 1.0, -0.2), Vector3(-0.1, 0.1, -1.0)], [Vector3(-0.20, -0.10, -0.46), Vector3(-0.8, 0.3, 0.1), Vector3(0.2, 0.7, -0.8)]]]]},
	"orbs": {"rest": [[Vector3(0.20, -0.19, -0.46), Vector3(0.75, 0.62, 0.0), Vector3(-0.35, 0.25, -1.0)], [Vector3(-0.20, -0.19, -0.46), Vector3(-0.75, 0.62, 0.0), Vector3(0.35, 0.25, -1.0)]],
		"hits": [[[0.0, [Vector3(0.18, -0.13, -0.50), Vector3(0.75, 0.62, 0.0), Vector3(-0.35, 0.45, -0.9)], null],
			[0.25, [Vector3(0.12, -0.10, -0.60), Vector3(0.25, 0.95, 0.0), Vector3(-0.3, 0.5, -0.9)], null],
			[1.0, [Vector3(0.20, -0.19, -0.46), Vector3(0.75, 0.62, 0.0), Vector3(-0.35, 0.25, -1.0)], null]],
			[[0.0, null, [Vector3(-0.18, -0.13, -0.50), Vector3(-0.75, 0.62, 0.0), Vector3(0.35, 0.45, -0.9)]],
			[0.25, null, [Vector3(-0.12, -0.10, -0.60), Vector3(-0.25, 0.95, 0.0), Vector3(0.3, 0.5, -0.9)]],
			[1.0, null, [Vector3(-0.20, -0.19, -0.46), Vector3(-0.75, 0.62, 0.0), Vector3(0.35, 0.25, -1.0)]]]],
		"show": [0.8, [[0.0, [Vector3(0.24, -0.02, -0.50), Vector3(0.9, 0.2, 0.2), Vector3(0.2, 0.8, -0.7)], [Vector3(-0.24, -0.02, -0.50), Vector3(-0.9, 0.2, 0.2), Vector3(-0.2, 0.8, -0.7)]], [1.0, [Vector3(0.26, -0.06, -0.48), Vector3(0.9, 0.3, 0.2), Vector3(0.2, 0.6, -0.7)], [Vector3(-0.26, -0.06, -0.48), Vector3(-0.9, 0.3, 0.2), Vector3(-0.2, 0.6, -0.7)]]]]},
}
## How far the fingers are closed, right and left: 0 open, 1 a fist
const FINGERS := {"bow": [1.0, 0.7], "knives": [1.0, 0.75], "cleave": [1.0, 1.0], "slam": [1.0, 1.0], "spin": [1.0, 1.0], "stars": [1.0, 0.3], "orbs": [0.25, 0.25]}
const LEAN := {"knives": 0.42}   # how far forward the blade leans in the fist, or a level blade breaks the wrist (radians)
const TOSS := [0.22, 0.82, 0.20]   # the knife leaves her hand, is caught again (of the flourish), and goes this high (metres)
const SLIM := {"emily": 0.62, "sellsword": 0.8, "delver": 0.78}  # wide sleeves and cuffs hide the hands
## How far above the wrist a sleeve ends (metres, hidden inside the glove's cuff): torn edges and all
const HEM := {"huntress": 0.034, "reaper": 0.034, "witch": 0.034, "bulwark": 0.024, "sellsword": 0.022}
const SHIELD := 0.72           # its size from behind, or it is half the screen
const SHOULDERS := Vector3(0.0, -0.38, 0.12)   # from the eye (metres)

static var _cut := {}          # hero -> the mesh, arms only
static var _mats := {}         # material -> the same one, drawn for the arms

var hm: HeroModel
var weapon := ""
var _sk: Skeleton3D
var _to_sk := Transform3D()    # from the eye's space to the skeleton's
var _side := {}                # "r"/"l": {ua, la, ha, grip: Basis, at: Vector3}
var _now := {}                 # "r"/"l": [where, turn] as drawn, following what is wanted
var _arrow: Node3D
var _string: Array = []
var _orb: Node3D
var _held: Node3D              # what the right hand holds
var _held_at := Transform3D()  # ...and how
var _open := 0.0               # her fingers let go (0 closed)
var _open_was := 0.0

# what goes on
var _since := 99.0             # seconds since the last attack...
var _len := 0.6                # ...and until the next
var _n := 0
var _fight := 0.0
var _show_t := 99.0
var _show_w := 0.0
var _wall := 0.0
var _t := randf() * 9.0
var _bob := 0.0
var _bob_w := 0.0
var _sway := Vector2.ZERO
var _push := Vector3.ZERO      # a spring: landings, jumps, hits, blows
var _push_v := Vector3.ZERO
var _tilt := 0.0
var _dash := 0.0
var _up := 0.0                 # 0 below the screen .. 1 in place

# ---------------- Building ----------------
func build(look: String, with: String) -> bool:
	weapon = with if POSES.has(with) else "knives"
	hm = HeroModel.new()
	add_child(hm)
	if not hm.setup(look, with) or hm.look_id == "kaykit_rogue":
		return false
	_sk = hm.skeleton
	if with == "bow" and hm.motion != null and hm.motion.has_method("_make_arrow"):
		hm.motion._make_arrow(_sk)
		_arrow = hm.motion._arrow
	hm.tree.active = false
	var gone: Array = [hm.tree, hm.player]
	hm.tree = null
	for c in _sk.get_children():
		if c is SkeletonModifier3D or (c is BoneAttachment3D and not (c.bone_name.begins_with("hand_") or c.bone_name.begins_with("lowerarm_"))) or c in hm._hair_meshes:
			gone.append(c)
		elif c is MeshInstance3D and c.skin != null:
			if c in hm._outfit_meshes or hm._outfit_meshes.is_empty():
				if _gloves(look):
					c.mesh = _arms_of(c, look, SLEEVES)
					continue
				c.mesh = _arms_of(c, look)
			else:
				gone.append(c)
	for g in gone:
		g.get_parent().remove_child(g)
		g.free()
	hm.motion = null
	hm.life = null
	hm.arm = null
	for i in _sk.get_bone_count():
		_sk.set_bone_pose_rotation(i, _sk.get_bone_rest(i).basis.get_rotation_quaternion())
		_sk.set_bone_pose_position(i, _sk.get_bone_rest(i).origin)
	_place()
	if _side.is_empty():
		return false
	for i in 2:
		_bend(["r", "l"][i], FINGERS[weapon][i])
	if weapon == "bow":
		_string_it()
	if weapon == "orbs":
		_orb = ItemKit.make("orb", Heroes.data(look).get("color", Color.WHITE), 1.0)
		if _orb != null:
			add_child(_orb)
	for g: GeometryInstance3D in find_children("*", "GeometryInstance3D", true, false):
		g.layers = LAYER | CharLight.LAYER
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.extra_cull_margin = 4.0
		_near(g)
	return true

## Hands made to be seen this near (tools/blender/hero_gloves.py), on the hero's own finger bones, with a cuff over the sleeve's end
func _gloves(look: String) -> bool:
	var file := "res://models/heroes/gloves/%s.glb" % look
	var ps := load(file) as PackedScene if ResourceLoader.exists(file) else null
	if ps == null:
		return false
	if not _mats.has(file):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/hero_glove.gdshader")
		m.set_shader_parameter("hero", Heroes.data(look).get("color", Color.WHITE))
		_mats[file] = m
	var e := ps.instantiate()
	for h: MeshInstance3D in e.find_children("*", "MeshInstance3D", true, false):
		var skin := Skin.new()
		for b in h.skin.get_bind_count():   # (by name, standing where this skeleton has its bones)
			var n := String(h.skin.get_bind_name(b))
			if n == "":
				n = (h.get_node(h.skeleton) as Skeleton3D).get_bone_name(h.skin.get_bind_bone(b))
			skin.add_named_bind(n, _sk.get_bone_global_rest(_sk.find_bone(n)).affine_inverse())
		var g := MeshInstance3D.new()
		g.mesh = h.mesh
		g.skin = skin
		g.material_override = _mats[file]
		_sk.add_child(g)
		g.skeleton = NodePath("..")
	e.free()
	return true

## The arms' share of the hero's mesh: every triangle that hangs on an arm, from a little below the shoulder
const HANDS := ["hand", "index", "middle", "ring", "pinky", "thumb"]
const SLEEVES := ["lowerarm", "upperarm"]
func _arms_of(mi: MeshInstance3D, look: String, parts: Array = SLEEVES + HANDS) -> Mesh:
	var key := look + str(mi.mesh.get_rid().get_id())
	if _cut.has(key):
		return _cut[key]
	var ours := {}
	var upper := {}   # upper arm -> its length and direction, in the bone's own space
	for b in mi.skin.get_bind_count():
		var n := String(mi.skin.get_bind_name(b))
		if n == "":
			n = _sk.get_bone_name(mi.skin.get_bind_bone(b))
		for w in parts:
			if n.begins_with(w):
				ours[b] = true
		if n.begins_with("upperarm"):
			var way := _sk.get_bone_rest(_sk.find_bone(n.replace("upper", "lower"))).origin
			upper[b] = way / way.length_squared()
	var hem := absf(_sk.get_bone_global_rest(_sk.find_bone("hand_r")).origin.x) - float(HEM[look]) if HEM.has(look) and parts == SLEEVES else INF
	var out := ArrayMesh.new()
	for s in mi.mesh.get_surface_count():
		var a: Array = mi.mesh.surface_get_arrays(s)
		var bones = a[Mesh.ARRAY_BONES]
		var weights = a[Mesh.ARRAY_WEIGHTS]
		var many: int = a[Mesh.ARRAY_VERTEX].size()
		var per: int = bones.size() / many
		var ok := PackedByteArray()
		ok.resize(many)
		for v in many:
			var sum := 0.0
			for k in per:
				if weights[v * per + k] > 0.0 and ours.has(int(bones[v * per + k])):
					sum += weights[v * per + k]
			var at: Vector3 = a[Mesh.ARRAY_VERTEX][v]
			for b in upper:   # (shoulder plates and the hollow end of a sleeve stay out of the picture)
				if sum > 0.55 and (mi.skin.get_bind_pose(b) * at).dot(upper[b]) < 0.45 and _hangs(bones, weights, v * per, per, b):
					sum = 0.0
			ok[v] = 1 if sum > 0.55 and absf(at.x) < hem else 0
		var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var keep := PackedInt32Array()
		for t in range(0, idx.size(), 3):
			if ok[idx[t]] + ok[idx[t + 1]] + ok[idx[t + 2]] == 3:
				keep.append(idx[t])
				keep.append(idx[t + 1])
				keep.append(idx[t + 2])
		if keep.is_empty():
			continue
		# (only the points still in use: every one of them is moved by the bones each frame)
		var to := {}
		var from := PackedInt32Array()
		for i in keep.size():
			if not to.has(keep[i]):
				to[keep[i]] = from.size()
				from.append(keep[i])
			keep[i] = to[keep[i]]
		for c in Mesh.ARRAY_INDEX:
			if a[c] != null:
				a[c] = _picked(a[c], from, a[c].size() / many)
		a[Mesh.ARRAY_INDEX] = keep
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if per == 8 else 0)
		out.surface_set_material(out.get_surface_count() - 1, mi.mesh.surface_get_material(s))
	_cut[key] = out
	return out

static func _hangs(bones, weights, from: int, per: int, b: int, most := 0.3) -> bool:
	for k in per:
		if int(bones[from + k]) == b and weights[from + k] > most:
			return true
	return false

static func _picked(list, from: PackedInt32Array, per: int):
	var out = list.slice(0, 0)
	out.resize(from.size() * per)
	for i in from.size():
		for k in per:
			out[i * per + k] = list[from[i] * per + k]
	return out

## Stands the model so its shoulders are below the eye, looking ahead, and works out how each hand holds things
func _place() -> void:
	hm.rotation = Vector3(0, PI, 0)
	hm.position = Vector3.ZERO
	var local := hm.transform * hm._root.transform * hm._to_root(_sk)
	var a := _sk.find_bone("upperarm_r")
	var b := _sk.find_bone("upperarm_l")
	if a < 0 or b < 0:
		return
	var mid := local * ((_sk.get_bone_global_pose(a).origin + _sk.get_bone_global_pose(b).origin) * 0.5)
	hm.position = SHOULDERS - mid
	local = hm.transform * hm._root.transform * hm._to_root(_sk)
	_to_sk = local.affine_inverse()
	for s in ["r", "l"]:
		var h := _sk.find_bone("hand_" + s)
		var inv := _sk.get_bone_global_rest(h).affine_inverse()
		var i_l := inv * _sk.get_bone_global_rest(_sk.find_bone("index_01_" + s)).origin
		var p_l := inv * _sk.get_bone_global_rest(_sk.find_bone("pinky_01_" + s)).origin
		var m_l := inv * _sk.get_bone_global_rest(_sk.find_bone("middle_01_" + s)).origin
		var y := (i_l - p_l).normalized()
		var x := (m_l - y * m_l.dot(y)).normalized()
		var grip := Basis(x, y, x.cross(y))
		for w in HeroModel.WEAPONS.get(hm.weapon, []):
			if w["hand"] == s and w.has("tilt"):   # (laid along the fingers: it is the wand that points)
				grip = grip.rotated(grip.z, -float(w["tilt"]))
		_side[s] = {"ua": _sk.find_bone("upperarm_" + s), "la": _sk.find_bone("lowerarm_" + s), "ha": h, "grip": grip, "at": m_l * 0.55, "mid": m_l, "side": y, "size": _sk.get_bone_global_pose(h).basis.get_scale()}
		if SLIM.has(hm.look_id):
			var thin: float = SLIM[hm.look_id]
			_sk.set_bone_pose_scale(_side[s]["la"], Vector3(thin, 1.0, thin))
	for c in _sk.get_children():
		if c is BoneAttachment3D and c.bone_name == "hand_r" and c.get_child_count() > 0:
			_held = c.get_child(0)
			if LEAN.has(weapon):
				var d: Dictionary = _side["r"]
				var by := Basis((d["grip"] as Basis).z, -float(LEAN[weapon]))
				_held.transform = Transform3D(by, (d["at"] as Vector3) - by * (d["at"] as Vector3)) * _held.transform
				d["grip"] = by * (d["grip"] as Basis)
			_held_at = _held.transform
		elif c is BoneAttachment3D and c.bone_name == "hand_l" and weapon == "slam" and c.get_child_count() > 0:
			c.get_child(0).scale *= SHIELD

## Between an open hand and a fist, both from the clips (the open one is only there for the left: mirrored for the right)
func _bend(s: String, closed: float) -> void:
	var lib: AnimationLibrary = HeroModel._ual_lib()
	var fist := lib.get_animation("Idle")
	var open := lib.get_animation("Sword_Idle")
	for t in fist.get_track_count():
		var path := fist.track_get_path(t)
		var bone := String(path.get_concatenated_subnames())
		if fist.track_get_type(t) != Animation.TYPE_ROTATION_3D or not bone.ends_with("_l") or not bone.get_slice("_", 0) in ["index", "middle", "ring", "pinky", "thumb"]:
			continue
		var q := fist.rotation_track_interpolate(t, 0.0)
		var o := open.find_track(path, Animation.TYPE_ROTATION_3D)
		if o >= 0:
			q = open.rotation_track_interpolate(o, 0.0).slerp(q, closed)
		if s == "r":
			q = Quaternion(q.x, -q.y, -q.z, q.w)
		_sk.set_bone_pose_rotation(_sk.find_bone(bone.trim_suffix("_l") + "_" + s), q)

## Their materials: the same, but squeezed towards the eye and with a field of view of their own
func _near(g: GeometryInstance3D) -> void:
	g.material_overlay = null
	if g.material_override != null:
		g.material_override = near_mat(g.material_override)
	elif g is MeshInstance3D and g.mesh != null:
		for i in g.mesh.get_surface_count():
			g.set_surface_override_material(i, near_mat(g.get_active_material(i)))

const NEAR_CODE := "\n\tfloat view_k = 1.0 / tan(radians(%.1f) * 0.5);\n\tPROJECTION_MATRIX[0][0] *= view_k / abs(PROJECTION_MATRIX[1][1]);\n\tPROJECTION_MATRIX[1][1] = sign(PROJECTION_MATRIX[1][1]) * view_k;\n\tZ_CLIP_SCALE = %.2f;\n"
static func near_mat(m: Material) -> Material:
	if m == null:
		return null
	if _mats.has(m):
		return _mats[m]
	var n: Material = m.duplicate()
	if n is BaseMaterial3D:
		n.use_z_clip_scale = true
		n.z_clip_scale = SQUEEZE
		n.use_fov_override = true
		n.fov_override = FOV
	elif n is ShaderMaterial and n.shader != null:
		if not _mats.has(m.shader):
			var sh := Shader.new()
			var code: String = m.shader.code
			var more := NEAR_CODE % [FOV, SQUEEZE]
			if "void vertex() {" in code:
				code = code.replace("void vertex() {", "void vertex() {" + more)
			else:
				code += "\nvoid vertex() {" + more + "}\n"
			sh.code = code
			_mats[m.shader] = sh
		n.shader = _mats[m.shader]
	_mats[m] = n
	return n

# ---------------- Every frame ----------------
## A blow, a shot, a throw; the next comes in `period` seconds
func hit(period: float) -> void:
	_since = 0.0
	_len = maxf(period, 0.2)
	_n += 1
	if weapon in ["slam", "cleave", "spin"]:
		_push_v += Vector3(0, -0.25, -0.25)
	else:
		_push_v += Vector3(0, 0.05, 0.35)

func flourish() -> void:
	if POSES[weapon].has("show"):
		_show_t = 0.0

func knock(by: Vector3) -> void:
	_push_v += by

func _keys(keys: Array, k: float, hand: int) -> Array:
	var a = null
	var b = null
	for key: Array in keys:
		if key[hand] == null:
			continue
		if key[0] <= k or a == null:
			a = key
			b = key
		else:
			b = key
			break
	if a == null:
		return []
	var f := smoothstep(0.0, 1.0, (k - a[0]) / (b[0] - a[0])) if b[0] > a[0] else 0.0
	return _mix(a[hand], b[hand], f)

static func _mix(a: Array, b: Array, f: float) -> Array:
	return [a[0].lerp(b[0], f), (a[1].normalized()).slerp(b[1].normalized(), f), (a[2].normalized()).slerp(b[2].normalized(), f)]

## p: the Player. turn: how far the view turned this frame (radians)
func step(p: Node3D, delta: float, turn: Vector2, shown: bool) -> void:
	delta = clampf(delta, 0.0001, 0.05)
	_t += delta
	_since += delta
	_show_t += delta
	var P: Dictionary = POSES[weapon]
	var ground: bool = p.is_on_floor()
	var speed := Vector2(p.velocity.x, p.velocity.z).length()
	var busy: bool = p.moves.busy() or p.sliding
	_up = move_toward(_up, 1.0 if shown else 0.0, delta * 4.5)
	# while blows keep coming, the hands go from one to the next; a moment after the last they rest
	var k := _since / _len
	_fight = move_toward(_fight, 1.0 if k < 1.35 or _since < 0.45 else 0.0, delta * (16.0 if k < 0.5 else 4.0))
	var show_len: float = P["show"][0] if P.has("show") else 0.0
	_show_w = move_toward(_show_w, 1.0 if _show_t < show_len else 0.0, delta * 7.0)
	var leap: bool = p.moves.act == "leap" and weapon in ["cleave", "slam"]
	_dash = move_toward(_dash, 1.0 if busy and not leap else 0.0, delta * 7.0)
	_wall = move_toward(_wall, 1.0 if weapon == "slam" and (p.ability_time > 0.0 or p.moves.act == "charge" or p.moves.pose() == "charge") else 0.0, delta * 6.0)
	# steps
	_bob_w = move_toward(_bob_w, clampf(speed / 8.0, 0.0, 1.2) if ground and not busy else 0.0, delta * 5.0)
	_bob += delta * (5.0 + speed * 0.62)
	_sway = _sway.lerp((_sway + turn * Vector2(0.55, 0.45)).limit_length(0.13), 1.0) * exp(-9.0 * delta)
	_push_v += (-_push * 190.0 - _push_v * 17.0) * delta
	_push = (_push + _push_v * delta).limit_length(0.14)
	var right: Vector3 = p.cam.global_basis.x if p.cam != null else Vector3.RIGHT
	_tilt = lerpf(_tilt, clampf(p.velocity.dot(right) / 10.0, -1.2, 1.2), 1.0 - exp(-7.0 * delta))

	var breath := sin(_t * 1.7)
	var off := Vector3(cos(_bob) * 0.013, -absf(sin(_bob)) * 0.017, 0.0) * _bob_w
	off += Vector3(sin(_t * 0.85) * 0.003, breath * 0.005, 0.0) * (1.0 - _bob_w * 0.7)
	off += Vector3(_sway.x * 0.35, -_sway.y * 0.35, 0.0) + _push
	off.y += clampf(-p.velocity.y * 0.0035, -0.03, 0.045) if not ground else 0.0
	off += Vector3(0.0, -0.035, 0.07) * _dash
	off.y -= (1.0 - smoothstep(0.0, 1.0, _up)) * 0.42
	position = off
	rotation = Vector3(_sway.y * 0.5 + _push.y * 0.6 + breath * 0.004, _sway.x * 0.6, -_tilt * 0.045 + _sway.x * 0.35 + cos(_bob) * 0.012 * _bob_w - 0.10 * _dash)

	var want := {}
	var hits: Array = P["hits"][_n % P["hits"].size()]
	var kk := minf(k, 1.0)
	if weapon in ["slam", "cleave", "spin"]:   # (however slow the weapon, the blow itself is quick: it landed a fifth of a second after the hit)
		var quick := minf(_len, 0.5)
		kk = _since / quick if _since < quick * 0.36 else minf(1.0, remap(_since, quick * 0.36, _len, 0.36, 1.0))
	for i in 2:
		var s: String = ["r", "l"][i]
		if i == 1 and P.has("hold"):
			continue
		var w: Array = P["rest"][i]
		if weapon == "orbs":   # (she leads them round)
			var o := _t * 2.1 + (PI if i == 1 else 0.0)
			w = [w[0] + Vector3(cos(o) * 0.028, sin(o) * 0.028, sin(o * 0.5) * 0.02), w[1], w[2]]
		if _fight > 0.0:
			var h := _keys(hits, kk, i + 1)
			if not h.is_empty():
				w = _mix(w, h, smoothstep(0.0, 1.0, _fight))
		if leap and i == 0:
			w = _mix(w, _keys(hits, 0.0, 1), 0.9)
		if _show_w > 0.0:
			var h := _keys(P["show"][1], minf(_show_t / show_len, 1.0), i + 1)
			if not h.is_empty():
				w = _mix(w, h, smoothstep(0.0, 1.0, _show_w))
		if i == 1 and _wall > 0.0:
			w = _mix(w, P["wall"], smoothstep(0.0, 1.0, _wall))
		want[s] = w
	var ease_ := 1.0 - exp(-GOLDEN * (1.7 if _since < 0.12 else 1.0) * delta)
	for s in want:
		var w: Array = want[s]
		var q := frame(w[1], w[2]).get_rotation_quaternion()
		if not _now.has(s):
			_now[s] = [w[0], q]
		_now[s] = [(_now[s][0] as Vector3).lerp(w[0], ease_), (_now[s][1] as Quaternion).slerp(q, ease_)]
	if P.has("hold"):
		var r: Array = _now["r"]
		var b := Basis(r[1])
		_now["l"] = [r[0] + b.y * float(P["hold"]), (b * Basis(Vector3.UP, 1.3)).get_rotation_quaternion()]
	for s in ["r", "l"]:
		_arm(s, _now[s][0], Basis(_now[s][1]))
	if _held != null and weapon == "knives":   # it has left the hand; the next one is drawn
		_held.visible = not (_fight > 0.5 and k > 0.07 and k < 0.46)
		_open = move_toward(_open, 0.75 if not _held.visible and k < 0.36 else (0.55 if _show_t > show_len * TOSS[0] and _show_t < show_len * (TOSS[1] - 0.1) and _fight < 0.3 else 0.0), delta * 9.0)
		if absf(_open - _open_was) > 0.03 or (_open == 0.0 and _open_was != 0.0):
			_open_was = _open
			_bend("r", FINGERS[weapon][0] - _open)
		_toss(_show_t / maxf(show_len, 0.01))
	if weapon == "bow":
		_draw_string(k)
	if _orb != null:
		var mid: Vector3 = (_now["r"][0] + _now["l"][0]) * 0.5
		_orb.position = _orb.position.lerp(mid + Vector3(sin(_t * 1.3) * 0.02, 0.045 + 0.012 * sin(_t * 2.3), -0.05), 1.0 - exp(-12.0 * delta))
		_orb.rotation.y += delta * 1.5
		_orb.scale = Vector3.ONE * ORB * (1.0 + 0.35 * _fight * maxf(0.0, 1.0 - k * 2.0) + 0.5 * _show_w)

## Up out of her hand, once round, and caught
func _toss(f: float) -> void:
	_held.transform = _held_at
	var u := (f - TOSS[0]) / (TOSS[1] - TOSS[0])
	if u <= 0.0 or u >= 1.0 or _fight > 0.3:
		return
	var hand := _sk.get_bone_global_pose(_side["r"]["ha"])
	var it := _to_sk.affine_inverse() * hand * _held_at
	var c: Vector3 = _now["r"][0] + Basis(_now["r"][1]).y * 0.10   # (about its middle, so the blade never comes down through the hand)
	var turn := Basis(Vector3.BACK, TAU * u)
	it = Transform3D(turn, c - turn * c + Vector3(0, 4.0 * TOSS[2] * u * (1.0 - u), 0)) * it
	_held.transform = hand.affine_inverse() * _to_sk * it

## The way a hand turns so that what it holds points along `to` and the knuckles along `knuckles`
static func frame(to: Vector3, knuckles: Vector3) -> Basis:
	var y := to.normalized()
	var x := knuckles - y * knuckles.dot(y)
	x = x.normalized() if x.length() > 0.01 else y.cross(Vector3.RIGHT).normalized()
	return Basis(x, y, x.cross(y))

func _arm(s: String, at: Vector3, turn: Basis) -> void:
	var d: Dictionary = _side[s]
	var out := 1.0 if s == "r" else -1.0
	var rot := _to_sk.basis.orthonormalized()
	var size: Vector3 = d["size"]
	var goal: Basis = (rot * turn * (d["grip"] as Basis).inverse()).orthonormalized()
	var wrist: Vector3 = _to_sk * at - goal.scaled_local(size) * (d["at"] as Vector3)
	_limb(d["ua"], d["la"], d["ha"], wrist, (rot * Vector3(0.75 * out, -1.0, 0.25)).normalized())
	# half of the hand's turn about the forearm belongs to the forearm, or the wrist is wrung like a cloth
	var la := _sk.get_bone_global_pose(d["la"])
	var h2 := _sk.get_bone_global_pose(d["ha"])
	var along := (h2.origin - la.origin).normalized()
	var free := la.basis.orthonormalized() * _sk.get_bone_rest(d["ha"]).basis.orthonormalized()
	var q := (goal * free.inverse()).get_rotation_quaternion()
	var a := wrapf(2.0 * atan2(Vector3(q.x, q.y, q.z).dot(along), q.w), -PI, PI)
	la.basis = Basis(along, a * 0.6) * la.basis
	_sk.set_bone_global_pose(d["la"], la)
	h2 = _sk.get_bone_global_pose(d["ha"])
	h2.basis = goal.scaled_local(size)
	_sk.set_bone_global_pose(d["ha"], h2)

func _limb(a: int, b: int, c: int, to: Vector3, pole: Vector3) -> void:
	var pa := _sk.get_bone_global_pose(a).origin
	var pb := _sk.get_bone_global_pose(b).origin
	var pc := _sk.get_bone_global_pose(c).origin
	var la := pa.distance_to(pb)
	var lb := pb.distance_to(pc)
	var line := to - pa
	var far := line.length()
	line = line.normalized()
	if far > (la + lb) * 0.985:   # out of reach: the whole arm comes along, the hand stays where it was put
		var p := _sk.get_bone_global_pose(a)
		p.origin = to - line * (la + lb) * 0.985
		_sk.set_bone_global_pose(a, p)
		pb += p.origin - pa
		pc += p.origin - pa
		pa = p.origin
		far = (la + lb) * 0.985
	var d := maxf(far, absf(la - lb) * 1.01)
	var bend := (pole - line * pole.dot(line)).normalized()
	var ca := clampf((la * la + d * d - lb * lb) / (2.0 * la * d), -1.0, 1.0)
	var joint := pa + line * ca * la + bend * sqrt(1.0 - ca * ca) * la
	_point(a, pb - pa, joint - pa)
	var pb2 := _sk.get_bone_global_pose(b).origin
	_point(b, _sk.get_bone_global_pose(c).origin - pb2, pa + line * d - pb2)

func _point(bone: int, from: Vector3, to: Vector3) -> void:
	from = from.normalized()
	to = to.normalized()
	if from.dot(to) > 0.999999:
		return
	var p := _sk.get_bone_global_pose(bone)
	var q := Basis(Quaternion(from, to)) if from.dot(to) > -0.9999 else Basis(from.cross(Vector3(0.3, 1, 0.2)).normalized(), PI)
	_sk.set_bone_global_pose(bone, Transform3D(q * p.basis, p.origin))

# ---------------- The bow's string and arrow ----------------
func _string_it() -> void:
	for i in 2:
		var c := CylinderMesh.new()
		c.top_radius = 0.0008
		c.bottom_radius = 0.0008
		c.height = 1.0
		c.radial_segments = 5
		c.rings = 1
		var mi := MeshInstance3D.new()
		mi.mesh = c
		mi.material_override = Gfx.material(Color(0.86, 0.82, 0.7), false, 0.1, 0.8)
		add_child(mi)
		_string.append(mi)
	if _arrow != null:
		_arrow.get_parent().remove_child(_arrow)
		add_child(_arrow)
	if _held != null:
		for mi: MeshInstance3D in _held.find_children("*", "MeshInstance3D", true, false):
			mi.mesh = _unstrung(mi.mesh)

## Where the string is tied and where it hangs, in the bow's own space (tools/blender/hero_weapons.py)
const STRING_X := 1.0028
const STRING_Y := 2.53
func _draw_string(k: float) -> void:
	if _held == null:
		return
	var bow := _to_sk.affine_inverse() * _sk.get_bone_global_pose(_side["r"]["ha"]) * _held.transform
	var top := bow * Vector3(STRING_X, STRING_Y, 0)
	var low := bow * Vector3(STRING_X, -STRING_Y, 0)
	var mid := (top + low) * 0.5
	var ahead := -bow.basis.x.normalized()
	var drawn: bool = _fight > 0.6 and k > 0.46 and k < 1.35
	if drawn:   # the string goes where the fingers are
		mid = _now["l"][0]
	elif k * _len < 0.25 and _fight > 0.3:   # it hums
		mid += ahead * sin(_since * 160.0) * 0.012 * (1.0 - k * _len / 0.25)
	for i in 2:
		var end: Vector3 = [top, low][i]
		var way := end - mid
		_string[i].transform = Transform3D(Basis(Quaternion(Vector3.UP, way.normalized())).scaled_local(Vector3(1, way.length(), 1)), (end + mid) * 0.5)
	if _arrow != null:
		_arrow.visible = drawn
		if drawn:
			var rest: Vector3 = _now["r"][0] + bow.basis.y.normalized() * 0.035
			_arrow.transform = Transform3D(Basis(Quaternion(Vector3.UP, (rest - mid).normalized())).scaled_local(Vector3(0.5, 1.0, 0.5)), mid)   # (this near its feathers were a plank)

## The bow without its own stiff string
static func _unstrung(mesh: Mesh) -> Mesh:
	if _cut.has(mesh):
		return _cut[mesh]
	var out := ArrayMesh.new()
	for s in mesh.get_surface_count():
		var a: Array = mesh.surface_get_arrays(s)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var keep := PackedInt32Array()
		for t in range(0, idx.size(), 3):
			var on := 0
			for q in 3:
				var at := v[idx[t + q]]
				on += 1 if absf(at.x - STRING_X) < 0.03 and absf(at.z) < 0.03 and absf(at.y) < STRING_Y + 0.03 else 0
			if on < 3:
				keep.append_array([idx[t], idx[t + 1], idx[t + 2]])
		a[Mesh.ARRAY_INDEX] = keep
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	_cut[mesh] = out
	return out
