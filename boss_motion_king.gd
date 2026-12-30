extends "res://boss_rig.gd"
## How the Rot King moves (2026-12-26): upright, slow and sure, the cleaver beside him like a banner, until he strikes.
## Every blow winds up in a way of its own, so you can tell them apart from across the cave. The rest is boss_rig.gd.
## His body: tools/blender/boss_king.py. His hands and the cleaver are told from his chest: they turn with it

const ROT := Color(1.0, 0.36, 0.14)
var _fidget := 5.0
var _trail: MeshInstance3D
var _path: Array = []        # where the blade was: [root, tip, seconds ago]
var _trail_on := 0.0
static var _trail_mat: ShaderMaterial

func file() -> String: return "res://models/enemies/rot_king_2.glb"
func colours() -> Array: return [Color(1.0, 0.8, 0.62), Color(1.0, 0.85, 0.45)]
func death_secs() -> float: return 4.4

func limbs() -> Array:
	return [["thigh_l", "shin_l", "foot_l", FL, 0.0], ["thigh_r", "shin_r", "foot_r", FR, 0.5]]

func chains() -> Array:
	var c := []
	for n in ["a", "b", "c", "d", "e"]:
		c.append(["cloak_%s1" % n, "cloak_%s4" % n, 0.8, 0.45, 1.2])
	c.append(["front1", "front3", 0.8, 0.4, 1.4])
	c.append(["side_l1", "side_l2", 0.9, 0.4, 1.2])
	c.append(["side_r1", "side_r2", 0.9, 0.4, 1.2])
	for i in [1, 3, 5]:
		c.append(["beard%d" % i, "beard%d" % (i + 1), 1.0, 0.35, 1.4])
	return c

func gait(v: float) -> Array:
	return [clampf(2.3 + v * 0.38, 2.4, 5.5), clampf(0.68 - v * 0.02, 0.5, 0.68), 0.38 + minf(v, 8.0) * 0.02]

const HAND_L := Vector3(1.8, 2.1, 0.45)
const HAND_R := Vector3(-1.85, 2.75, 0.8)
const UP := Vector3(-0.35, 1.0, -0.45)   # (over his shoulder)
const EDGE := Vector3(0.0, -0.1, 1.0)

func breathe(delta: float) -> void:
	_stand()
	var B := sin(clock * 1.35)
	var B2 := sin(clock * 1.35 - 0.8)
	var w := fast * clampf(speed / 3.5, 0.4, 1.35)
	var a := stride * TAU
	var s := sin(a)
	var c := cos(a)
	var dip := sin(a * 2.0 + 0.5)
	base[N + AT] = Vector3(-c * 0.11 * w + sin(clock * 0.5) * 0.06 * (1.0 - fast), -0.12 + B * 0.025 + dip * 0.075 * w, 0.03 * w)
	base[at["hips"]] = Vector3(0.05 * w, 0.13 * s * w, -0.05 * c * w)
	base[at["spine"]] = Vector3(0.04 + 0.05 * w + B * 0.012, -0.08 * s * w, 0.035 * c * w)
	base[at["chest"]] = Vector3(0.05 + B2 * 0.022 + 0.05 * w - 0.03 * dip * w, -0.15 * sin(a - 0.35) * w + look.x * 0.12 - turn * 0.05, 0.03 * cos(a - 0.4) * w + turn * 0.03)
	base[at["neck"]] = Vector3(-0.03 + look.y * 0.35, look.x * 0.35 + turn * 0.07, 0)
	base[at["head"]] = Vector3(-0.05 + look.y * 0.45 + 0.035 * sin(a * 2.0 - 1.2) * w - B * 0.015, look.x * 0.42 + 0.08 * sin(a - 0.6) * w, -look.x * 0.08 + 0.03 * sin(clock * 0.63))
	base[at["jaw"]] = Vector3(0.05 + 0.035 * B2, 0, 0)
	base[N + HL] = _arm(HAND_L, 1.0) + Vector3(0.0, 0.03 * B - 0.05 * absf(s) * w, -0.55 * s * w)
	base[N + RL] = Vector3(0.1 + 0.25 * s * w, 0.0, -0.08)
	base[N + HR] = _arm(HAND_R, -1.0) + Vector3(0.0, 0.03 * B2 + 0.06 * dip * w, 0.16 * s * w)
	base[N + WD] = UP + Vector3(0.03 * sin(clock * 0.8), 0, 0.09 * s * w)
	base[N + WE] = EDGE
	base[N + PL] = Vector3(0.7, 0, -1)
	base[N + PR] = Vector3(-0.8, -0.3, -1)
	base[N + PF].x = 0.5
	if clip == "" and fast < 0.1 and _t_dead < 0.0:   # stands: now and then he sets the cleaver down hard, or looks you over
		_fidget -= delta
		if _fidget < 0.0:
			_fidget = randf_range(3.5, 7.0)
			play(["sneer", "knock"][randi() % 2], 0.9)

## His wounds show: at two thirds and at one third of his health the cracks gape and armour bursts off him
var _wound := 0
var _gape := 0.0
func _wounds(delta: float) -> void:
	if foe == null or not is_instance_valid(foe) or foe.max_hp <= 0.0:
		return
	var left: float = foe.hp / foe.max_hp
	var now := 2 if left < 0.34 else (1 if left < 0.67 else 0)
	if now > _wound:
		dust(here(Vector3(0, 4.6, 0.6)), 40, 10.0, 0.22, Color(0.35, 0.42, 0.6))
		dust(here(Vector3(0, 4.6, 0.6)), 40, 12.0, 0.16, ROT)
		quake(0.5, 30.0)
		say("voice_king", -5.0, 1.0)
	_wound = now
	_gape = move_toward(_gape, [0.0, 0.55, 1.0][now], delta * 0.9)
	wrath(_gape)

func alive(delta: float) -> void:
	_wounds(delta)
	if clip == "spent" or clip == "kneel":
		var p := sin(clock * 6.0)
		out[at["chest"]] += Vector3(p * 0.04, 0, 0)
		out[at["head"]] += Vector3(-p * 0.04, 0, 0)
		out[N + AT].y += p * 0.025
	if _t_dead >= 0.0 and _t_dead > 1.9:   # the crown rolls off him
		var u := clampf((_t_dead - 1.9) / 0.8, 0.0, 1.0)
		var o := home[at["crown"]] - home[at["head"]]
		skeleton.set_bone_pose_position(at["crown"], o + Vector3(0.9 * u, 0.35 * sin(u * PI) - 0.5 * u * u, 1.5 * u))
		out[at["crown"]] = Vector3(2.6 * u, 0.9 * u, -0.5 * u)
	if _trail_on > 0.0:
		_trail_on -= delta
	_streak(delta)

func limbs_now() -> Array:
	var g: Transform3D = _G[at["chest"]]
	var o: Vector3 = home[at["chest"]]
	var r := []
	r.append([at["thigh_l"], at["shin_l"], at["foot_l"], out[N + FL], Vector3(0.22, 0, 1), Basis.from_euler(Vector3(0.6 * lifted(0), 0.12, 0))])
	r.append([at["thigh_r"], at["shin_r"], at["foot_r"], out[N + FR], Vector3(-0.22, 0, 1), Basis.from_euler(Vector3(0.6 * lifted(1), -0.12, 0))])
	var z := (g.basis * out[N + WD]).normalized()
	var y := -(g.basis * out[N + WE])
	y = y - z * y.dot(z)
	y = y.normalized() if y.length() > 0.01 else z.cross(Vector3.RIGHT).normalized()
	var fist := Basis(y.cross(z), y, z)
	var wrist := g * (out[N + HR] - o)
	r.append([at["arm_r"], at["fore_r"], at["hand_r"], wrist, g.basis * out[N + PR], fist])
	var left := g * (out[N + HL] - o)
	var hand := g.basis * Basis.from_euler(out[N + RL])
	var both: float = out[N + GO].x
	if both > 0.0:   # the other hand on the haft, before the first
		var hold := wrist + fist * Vector3(0.02, -0.31, -0.55)
		var turned := Basis(fist.x, fist.y, fist.z)
		left = left.lerp(hold - turned * Vector3(0.0, -0.5, 0.1), both)
		hand = Basis(hand.get_rotation_quaternion().slerp(turned.get_rotation_quaternion(), both))
	r.append([at["arm_l"], at["fore_l"], at["hand_l"], left, g.basis * out[N + PL], hand])
	return r

func stepped(_i: int, where: Vector3) -> void:
	var hard := clampf(speed / 7.0, 0.4, 1.0)
	dust(where + Vector3(0, 0.1, 0.2), 6 + int(6 * hard), 2.0 + 2.5 * hard, 0.14)
	quake(0.07 + 0.08 * hard, 17.0)
	say("hit", -15.0 + 6.0 * hard, 0.36)

func blade(z: float) -> Vector3:
	return _xf * (skeleton.get_bone_global_pose(at["weapon"]) * Vector3(0, -0.35, z))

func cue(id: String) -> void:
	match id:
		"cut":
			_trail_on = 0.26
			say("howl", -11.0, 0.62)
		"claw":
			say("howl", -13.0, 0.85)
		"bite", "chop":
			var p := blade(4.4)
			p.y = _xf.origin.y + 0.15
			dust(p, 14 if id == "bite" else 26, 7.0, 0.2)
			dust(p, 10, 6.0, 0.12, ROT)
			quake(0.25 if id == "bite" else 0.55, 18.0)
			if id == "chop":
				say("mega", -7.0, 0.62)
		"scratch":
			dust(here(Vector3(0.2, 0.4, 2.2)), 12, 6.0, 0.17)
			quake(0.2, 14.0)
		"stamp":
			dust(here(Vector3(0.7, 0.15, 0.9)), 30, 8.0, 0.22)
			quake(0.5, 20.0)
			say("mega", -7.0, 0.7)
		"knock":
			dust(here(Vector3(-1.9, 0.15, 0.9)), 8, 3.0, 0.14)
			quake(0.1, 16.0)
			say("hit", -9.0, 0.4)
		"sparks":
			dust(here(Vector3(0, 4.5, 1.2)), 16, 5.0, 0.11, ROT)
		"blaze":
			dust(here(Vector3(0, 4.5, 1.2)), 34, 9.0, 0.16, ROT)
			quake(0.35, 26.0)
		"laugh":
			say("voice_king", -3.0, 0.88)
		"fall":
			dust(here(Vector3(0, 0.3, 0.6)), 34, 8.0, 0.24)
			quake(0.6, 26.0)
			say("mega", -4.0, 0.45)
		"thud":
			dust(here(Vector3(0, 0.2, 0.2)), 16, 5.0, 0.2)
			quake(0.35, 20.0)
			say("mega", -9.0, 0.55)

# ---- the light the cleaver leaves in the air ----
func _streak(delta: float) -> void:
	if _trail_on <= 0.0 and _path.is_empty():
		return
	if _trail == null:
		_trail = MeshInstance3D.new()
		_trail.mesh = ImmediateMesh.new()
		_trail.top_level = true
		_trail.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		_trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_trail.material_override = trail_mat()
		add_child(_trail)
		_trail.global_transform = Transform3D.IDENTITY
	for q in _path:
		q[2] += delta
	while not _path.is_empty() and _path[0][2] > 0.2:
		_path.pop_front()
	if _trail_on > 0.0:
		_path.append([blade(1.4), blade(5.5), 0.0])
	var m: ImmediateMesh = _trail.mesh
	m.clear_surfaces()
	if _path.size() < 2:
		return
	m.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for q in _path:
		var k := clampf(1.0 - q[2] / 0.2, 0.0, 1.0)
		m.surface_set_uv(Vector2(k, 0.0))
		m.surface_add_vertex(q[0])
		m.surface_set_uv(Vector2(k, 1.0))
		m.surface_add_vertex(q[1])
	m.surface_end()

static func trail_mat() -> ShaderMaterial:
	if _trail_mat == null:
		_trail_mat = ShaderMaterial.new()
		_trail_mat.shader = load("res://shaders/boss_trail.gdshader")
	return _trail_mat

func clips() -> Dictionary:
	var c := {
		# --- the cleaver from his right, low across the front
		"swing_r": {"blend": 0.08, "cues": [[0.82, "cut"], [1.0, "bite"]], "keys": [
			[0.6, "out", {"at": Vector3(-0.28, -0.28, -0.3), "hips": Vector3(-3, -14, 0), "spine": Vector3(-2, -10, 0), "chest": Vector3(-6, -20, 8), "neck": Vector3(0, 18, 0), "head": Vector3(2, 20, 0), "jaw": Vector3(6, 0, 0),
				"hr": Vector3(-2.4, 4.2, 0.1), "wd": Vector3(-0.72, 0.72, -0.2), "we": Vector3(-0.4, 0.1, 0.9), "pr": Vector3(-0.6, -1, -0.5), "hl": Vector3(1.2, 3.0, 1.3), "rl": Vector3(-50, 0, 0), "go": Vector3(0, 0.6, 0)}],
			[0.84, "io", {"at": Vector3(-0.32, -0.32, -0.38), "chest": Vector3(-7, -27, 9), "hr": Vector3(-2.4, 4.25, -0.2), "wd": Vector3(-0.75, 0.62, -0.4), "go": Vector3(0, 1, 0.3)}],
			[1.0, "in", {"at": Vector3(0.12, -0.45, 0.5), "hips": Vector3(6, 14, 0), "spine": Vector3(8, 12, 0), "chest": Vector3(14, 14, -5), "neck": Vector3(-6, -10, 0), "head": Vector3(-8, -12, 0), "jaw": Vector3(24, 0, 0),
				"hr": Vector3(-0.75, 2.75, 1.75), "wd": Vector3(-0.1, -0.42, 1.0), "we": Vector3(1, -0.15, 0.1), "hl": Vector3(2.2, 2.6, -0.5), "rl": Vector3(20, 0, 0)}],
			[1.13, "out", {"at": Vector3(0.24, -0.45, 0.55), "hips": Vector3(5, 26, 0), "chest": Vector3(12, 32, -8), "hr": Vector3(0.45, 3.0, 1.7), "wd": Vector3(0.95, -0.12, 0.45), "we": Vector3(0.4, -0.1, -1.0), "go": Vector3(0, 0.3, 0)}],
			[1.5, "io", {"at": Vector3(0, -0.14, 0.1), "hips": Vector3(0, 0, 0), "spine": Vector3(3, 0, 0), "chest": Vector3(3, 4, 0), "neck": Vector3.ZERO, "head": Vector3.ZERO, "jaw": Vector3(4, 0, 0), "hr": Vector3(-1.5, 3.0, 1.1), "wd": Vector3(0.1, 0.9, 0.5), "we": Vector3(0.4, -0.3, 0.8), "pr": Vector3(-0.8, -0.3, -1), "hl": HAND_L, "rl": Vector3.ZERO}]]},
		# --- his bare claw, from high on the left, raking down
		"swing_l": {"blend": 0.08, "cues": [[0.86, "claw"], [1.0, "scratch"]], "keys": [
			[0.6, "out", {"at": Vector3(0.25, -0.12, -0.3), "hips": Vector3(-4, 18, 0), "spine": Vector3(-4, 14, 0), "chest": Vector3(-8, 26, -8), "neck": Vector3(2, -22, 0), "head": Vector3(2, -24, 0), "jaw": Vector3(12, 0, 0),
				"hl": Vector3(2.35, 5.35, -0.3), "rl": Vector3(-150, 0, 20), "pl": Vector3(0.8, -0.8, -0.6), "hr": Vector3(-2.1, 2.9, 0.4), "wd": Vector3(-0.5, 0.85, 0.2), "go": Vector3(0, 0.5, 0)}],
			[0.84, "io", {"chest": Vector3(-11, 32, -10), "hl": Vector3(2.2, 5.6, -0.6), "go": Vector3(0, 0.9, 0.3)}],
			[1.0, "in", {"at": Vector3(-0.1, -0.55, 0.6), "hips": Vector3(8, -14, 0), "spine": Vector3(12, -12, 0), "chest": Vector3(22, -18, 8), "neck": Vector3(-14, 8, 0), "head": Vector3(-10, 12, 0), "jaw": Vector3(30, 0, 0), "hl": Vector3(0.55, 2.55, 2.0), "rl": Vector3(-50, -20, 0)}],
			[1.12, "out", {"at": Vector3(-0.2, -0.6, 0.62), "chest": Vector3(24, -30, 10), "hl": Vector3(-0.35, 2.2, 1.6), "rl": Vector3(-20, -40, 0), "go": Vector3(0, 0.2, 0)}],
			[1.45, "io", {"at": Vector3(0, -0.14, 0.1), "hips": Vector3.ZERO, "spine": Vector3(3, 0, 0), "chest": Vector3(3, 0, 0), "neck": Vector3.ZERO, "head": Vector3.ZERO, "jaw": Vector3(4, 0, 0), "hl": HAND_L, "rl": Vector3.ZERO, "pl": Vector3(0.7, 0, -1), "hr": HAND_R, "wd": UP}]]},
		# --- both hands: over his head, and down through the floor
		"swing_both": {"blend": 0.1, "cues": [[0.84, "cut"], [1.0, "chop"]], "keys": [
			[0.6, "out", {"at": Vector3(0, 0.12, -0.4), "hips": Vector3(-8, 0, 0), "spine": Vector3(-8, 0, 0), "chest": Vector3(-14, 0, 0), "neck": Vector3(10, 0, 0), "head": Vector3(10, 0, 0), "jaw": Vector3(14, 0, 0),
				"hr": Vector3(-0.45, 5.75, 0.75), "wd": Vector3(0.0, 0.85, -0.6), "we": Vector3(0, 0.6, 0.85), "pr": Vector3(-1, 0, 0.3), "pl": Vector3(1, 0, 0.3), "go": Vector3(1, 0.6, 0)}],
			[0.84, "io", {"at": Vector3(0, 0.16, -0.5), "chest": Vector3(-17, 0, 0), "wd": Vector3(0.0, 0.6, -0.85), "we": Vector3(0, 0.9, 0.5), "go": Vector3(1, 1, 0.5)}],
			[0.92, "in", {"at": Vector3(0, 0.0, 0.1), "chest": Vector3(4, 0, 0), "hr": Vector3(-0.4, 5.2, 1.5), "wd": Vector3(0.0, 0.95, 0.4), "we": Vector3(0, -0.3, 0.95)}],
			[1.0, "line", {"at": Vector3(0, -0.7, 0.6), "hips": Vector3(12, 0, 0), "spine": Vector3(16, 0, 0), "chest": Vector3(22, 0, 0), "neck": Vector3(-20, 0, 0), "head": Vector3(-16, 0, 0), "jaw": Vector3(32, 0, 0), "hr": Vector3(-0.3, 3.8, 1.5), "wd": Vector3(0.0, 0.5, 0.86), "we": Vector3(0, -0.86, 0.5)}],
			[1.14, "out", {"at": Vector3(0, -0.8, 0.62), "chest": Vector3(25, 0, 0), "go": Vector3(1, 0.4, 0)}],
			[1.3, "io", {}],
			[1.65, "io", {"at": Vector3(0, -0.14, 0.05), "hips": Vector3.ZERO, "spine": Vector3(3, 0, 0), "chest": Vector3(3, 0, 0), "neck": Vector3.ZERO, "head": Vector3.ZERO, "jaw": Vector3(4, 0, 0), "hr": Vector3(-1.3, 3.0, 1.2), "wd": Vector3(0, 0.8, 0.6), "we": Vector3(0, -0.6, 0.8), "pr": Vector3(-0.8, -0.3, -1), "pl": Vector3(0.7, 0, -1), "go": Vector3(0, 0, 0)}]]},
		# --- the lunge: cleaver drawn back at the hip, left hand out to measure, then all of him behind the point
		"point": {"blend": 0.08, "cues": [[0.9, "cut"], [1.0, "bite"]], "keys": [
			[0.55, "out", {"at": Vector3(-0.1, -0.55, -0.55), "hips": Vector3(4, -28, 0), "spine": Vector3(4, -12, 0), "chest": Vector3(6, -22, 0), "neck": Vector3(-4, 28, 0), "head": Vector3(-4, 30, 0), "jaw": Vector3(4, 0, 0),
				"hr": Vector3(-2.0, 3.1, -1.0), "wd": Vector3(0.62, 0.02, 1.0), "we": Vector3(0, -1, 0), "pr": Vector3(-1, 0.4, -0.6), "hl": Vector3(0.6, 3.9, 2.1), "rl": Vector3(-80, 0, 0), "go": Vector3(0, 0.7, 0)}],
			[0.86, "io", {"at": Vector3(-0.12, -0.62, -0.68), "hr": Vector3(-2.0, 3.15, -1.2), "go": Vector3(0, 1, 0.5)}],
			[1.0, "in", {"at": Vector3(0.1, -0.75, 0.85), "hips": Vector3(10, 22, 0), "spine": Vector3(10, 10, 0), "chest": Vector3(12, 24, 0), "neck": Vector3(-12, -20, 0), "head": Vector3(-10, -26, 0), "jaw": Vector3(26, 0, 0), "hr": Vector3(-0.75, 3.55, 2.15), "wd": Vector3(-0.55, -0.12, 1.0), "hl": Vector3(2.2, 3.0, -0.7), "rl": Vector3(20, 0, 0)}],
			[1.16, "out", {"at": Vector3(0.1, -0.8, 0.92), "go": Vector3(0, 0.3, 0)}],
			[1.5, "io", {"at": Vector3(0, -0.14, 0.1), "hips": Vector3.ZERO, "spine": Vector3(3, 0, 0), "chest": Vector3(3, 0, 0), "neck": Vector3.ZERO, "head": Vector3.ZERO, "jaw": Vector3(4, 0, 0), "hr": Vector3(-1.6, 3.0, 0.9), "wd": Vector3(-0.1, 0.7, 0.75), "we": Vector3(0, -0.7, 0.7), "pr": Vector3(-0.8, -0.3, -1), "hl": HAND_L, "rl": Vector3.ZERO}]]},
		# --- spears of rot out of his open hand
		"k_spears": {"blend": 0.1, "cues": [[0.5, "sparks"], [1.0, "claw"]], "keys": [
			[0.7, "out", {"at": Vector3(0.1, -0.12, -0.25), "spine": Vector3(-2, 14, 0), "chest": Vector3(-8, 24, -6), "neck": Vector3(0, -20, 0), "head": Vector3(0, -20, 0), "hl": Vector3(2.2, 5.0, -0.8), "rl": Vector3(-140, 0, 0), "pl": Vector3(0.8, -0.8, -0.4), "go": Vector3(0, 0.8, 0.3)}],
			[1.0, "in", {"at": Vector3(0, -0.25, 0.3), "spine": Vector3(5, -8, 0), "chest": Vector3(10, -18, 4), "neck": Vector3(-4, 10, 0), "head": Vector3(-4, 10, 0), "jaw": Vector3(20, 0, 0), "hl": Vector3(1.0, 4.3, 2.3), "rl": Vector3(-85, 0, 0), "go": Vector3(0, 1, 0)}],
			[1.6, "io", {"chest": Vector3(12, -20, 4), "go": Vector3(0, 0.8, 0.6)}],
			[1.95, "io", {"at": Vector3(0, -0.12, 0), "spine": Vector3(2, 0, 0), "chest": Vector3(3, 0, 0), "neck": Vector3.ZERO, "head": Vector3.ZERO, "jaw": Vector3(4, 0, 0), "hl": HAND_L, "rl": Vector3.ZERO, "pl": Vector3(0.7, 0, -1), "go": Vector3.ZERO}]]},
		# --- stamps: one knee high, then the floor jumps
		"k_stamp": {"blend": 0.12, "cues": [[1.0, "stamp"]], "keys": [
			[0.65, "out", {"at": Vector3(-0.35, 0.02, -0.12), "hips": Vector3(-6, 0, -5), "spine": Vector3(4, 0, 4), "chest": Vector3(8, 0, 4), "head": Vector3(8, 0, 0), "fl": Vector3(0.75, 1.75, 0.85), "hl": Vector3(2.2, 3.1, 0.2), "go": Vector3(0, 0.7, 0)}],
			[0.86, "io", {"fl": Vector3(0.78, 1.95, 0.8), "go": Vector3(0, 1, 0.4)}],
			[1.0, "in3", {"at": Vector3(0.12, -0.5, 0.2), "hips": Vector3(6, 0, 3), "spine": Vector3(8, 0, 0), "chest": Vector3(12, 0, 0), "head": Vector3(-6, 0, 0), "jaw": Vector3(24, 0, 0), "fl": Vector3(0.75, 0.3, 0.75)}],
			[1.12, "out", {"at": Vector3(0.12, -0.58, 0.22), "go": Vector3(0, 0.2, 0)}],
			[1.45, "io", {"at": Vector3(0, -0.14, 0), "hips": Vector3.ZERO, "spine": Vector3(3, 0, 0), "chest": Vector3(3, 0, 0), "head": Vector3.ZERO, "jaw": Vector3(4, 0, 0), "hl": HAND_L}]]},
		# --- a crown of rot: cleaver stood before him point down, both hands on it, head bowed; then he leans on it
		"k_crown": {"blend": 0.14, "cues": [[0.5, "sparks"], [1.0, "chop"]], "keys": [
			[0.6, "out", {"at": Vector3(0, 0.05, -0.1), "spine": Vector3(-4, 0, 0), "chest": Vector3(-8, 0, 0), "neck": Vector3(4, 0, 0), "head": Vector3(12, 0, 0), "hr": Vector3(-0.32, 4.7, 1.25), "wd": Vector3(0, -1.0, 0.06), "we": Vector3(0, 0, 1), "pr": Vector3(-1, 0.2, 0), "pl": Vector3(1, 0.2, 0), "go": Vector3(1, 0.7, 0.2)}],
			[0.88, "io", {"hr": Vector3(-0.32, 4.95, 1.2), "go": Vector3(1, 1, 0.6)}],
			[1.0, "in3", {"at": Vector3(0, -0.55, 0.15), "spine": Vector3(8, 0, 0), "chest": Vector3(12, 0, 0), "neck": Vector3(-6, 0, 0), "head": Vector3(-14, 0, 0), "jaw": Vector3(30, 0, 0), "hr": Vector3(-0.32, 3.5, 1.5), "wd": Vector3(0, -0.94, 0.34)}],
			[1.5, "io", {"go": Vector3(1, 0.8, 0.5)}],
			[1.95, "io", {"at": Vector3(0, -0.14, 0), "spine": Vector3(2, 0, 0), "chest": Vector3(3, 0, 0), "neck": Vector3.ZERO, "head": Vector3.ZERO, "jaw": Vector3(4, 0, 0), "hr": Vector3(-1.4, 3.3, 1.1), "wd": Vector3(-0.7, 0.2, 0.5), "we": EDGE, "pr": Vector3(-0.8, -0.3, -1), "pl": Vector3(0.7, 0, -1), "go": Vector3.ZERO}]]},
		# --- calls the rot out of the floor: his open hand drags it up
		"k_lines": {"blend": 0.12, "cues": [[0.35, "sparks"], [1.0, "sparks"]], "keys": [
			[0.5, "out", {"at": Vector3(0.1, -0.7, 0.1), "spine": Vector3(12, 8, 0), "chest": Vector3(18, 10, 0), "neck": Vector3(-10, 0, 0), "head": Vector3(-10, 0, 0), "hl": Vector3(1.4, 2.4, 1.9), "rl": Vector3(-100, 0, 0), "go": Vector3(0, 0.5, 0.5)}],
			[1.0, "io", {"at": Vector3(0, 0.05, -0.15), "spine": Vector3(-6, 0, 0), "chest": Vector3(-10, -6, 0), "neck": Vector3(-4, 0, 0), "head": Vector3(-8, 0, 0), "jaw": Vector3(26, 0, 0), "hl": Vector3(1.7, 5.7, 1.3), "rl": Vector3(-160, 0, 0), "pl": Vector3(1, -0.5, 0), "go": Vector3(0, 1, 0.8)}],
			[1.5, "io", {"hl": Vector3(1.7, 5.8, 1.2)}],
			[1.9, "io", {"at": Vector3(0, -0.12, 0), "spine": Vector3(2, 0, 0), "chest": Vector3(3, 0, 0), "neck": Vector3.ZERO, "head": Vector3.ZERO, "jaw": Vector3(4, 0, 0), "hl": HAND_L, "rl": Vector3.ZERO, "pl": Vector3(0.7, 0, -1), "go": Vector3.ZERO}]]},
		# --- his heart lies open: the beams come out of it
		"beam": {"blend": 0.2, "out": 0.5, "cues": [[0.1, "sparks"], [0.2, "sparks"], [0.33, "blaze"]], "keys": [
			[0.18, "out", {"at": Vector3(0, -0.35, -0.25), "hips": Vector3(4, 0, 0), "spine": Vector3(10, 0, 0), "chest": Vector3(22, 0, 0), "neck": Vector3(6, 0, 0), "head": Vector3(10, 0, 0), "jaw": Vector3(4, 0, 0), "hl": Vector3(0.6, 3.4, 1.3), "rl": Vector3(-60, -60, 0), "hr": Vector3(-1.3, 3.3, 1.3), "wd": Vector3(0.9, 0.5, 0.5), "we": Vector3(0, -0.6, 0.8), "go": Vector3(0, 0.8, 0.8)}],
			[0.33, "in", {"at": Vector3(0, -0.2, 0.25), "hips": Vector3(-6, 0, 0), "spine": Vector3(-12, 0, 0), "chest": Vector3(-16, 0, 0), "neck": Vector3(10, 0, 0), "head": Vector3(4, 0, 0), "jaw": Vector3(36, 0, 0), "hl": Vector3(3.0, 4.2, -0.3), "rl": Vector3(-80, 0, 60), "pl": Vector3(0.2, -1, -0.4), "hr": Vector3(-3.0, 4.1, -0.3), "wd": Vector3(-0.8, 0.75, -0.1), "we": Vector3(0, 0, 1), "pr": Vector3(-0.2, -1, -0.4), "go": Vector3(0, 1, 1.6)}],
			[1.0, "io", {"at": Vector3(0, -0.28, 0.3), "chest": Vector3(-18, 0, 0), "head": Vector3(-2, 0, 0)}],
			[1.02, "line", {}]]},
		# --- the decree: the cleaver to the roof, and it stays there while the floor burns
		"k_decree": {"blend": 0.16, "cues": [[0.15, "laugh"], [0.2, "blaze"], [0.55, "sparks"], [0.8, "sparks"]], "keys": [
			[0.08, "out", {"at": Vector3(0, -0.5, 0), "spine": Vector3(8, 0, 0), "chest": Vector3(14, 0, 0), "head": Vector3(8, 0, 0), "hr": Vector3(-1.6, 2.6, 0.9), "wd": Vector3(-0.2, 0.7, 0.7), "we": EDGE, "go": Vector3(0, 0.5, 0)}],
			[0.2, "out3", {"at": Vector3(0, 0.12, -0.1), "hips": Vector3(-4, 0, 0), "spine": Vector3(-8, 0, 0), "chest": Vector3(-12, 0, 0), "neck": Vector3(-8, 0, 0), "head": Vector3(-14, 0, 0), "jaw": Vector3(34, 0, 0), "hr": Vector3(-1.2, 6.45, 0.35), "wd": Vector3(0.05, 1.0, 0.05), "pr": Vector3(-1, 0, 0.2), "hl": Vector3(2.7, 3.6, 0.7), "rl": Vector3(-90, 0, 70), "pl": Vector3(0.3, -1, -0.3), "go": Vector3(0, 1, 0.8)}],
			[0.95, "io", {"hr": Vector3(-1.2, 6.5, 0.3), "go": Vector3(0, 1, 1.2)}],
			[1.0, "line", {}], [1.1, "line", {}]]},
		# --- splits the floor down both sides: arms flung wide, then fists and pommel down together
		"k_sides": {"blend": 0.12, "cues": [[0.86, "claw"], [1.0, "chop"], [1.0, "stamp"]], "keys": [
			[0.6, "out", {"at": Vector3(0, 0.15, -0.35), "hips": Vector3(-6, 0, 0), "spine": Vector3(-8, 0, 0), "chest": Vector3(-14, 0, 0), "neck": Vector3(6, 0, 0), "head": Vector3(4, 0, 0), "jaw": Vector3(16, 0, 0), "hl": Vector3(2.8, 5.5, 0.0), "rl": Vector3(-150, 0, 0), "pl": Vector3(0.6, -1, -0.3), "hr": Vector3(-2.8, 5.4, 0.0), "wd": Vector3(-0.35, 0.9, -0.2), "we": Vector3(0, 0.2, 1), "pr": Vector3(-0.6, -1, -0.3), "go": Vector3(0, 0.6, 0)}],
			[0.86, "io", {"at": Vector3(0, 0.2, -0.45), "chest": Vector3(-17, 0, 0), "hl": Vector3(2.7, 5.7, -0.3), "hr": Vector3(-2.7, 5.6, -0.3), "go": Vector3(0, 1, 0.6)}],
			[1.0, "in", {"at": Vector3(0, -0.85, 0.35), "hips": Vector3(10, 0, 0), "spine": Vector3(16, 0, 0), "chest": Vector3(24, 0, 0), "neck": Vector3(-20, 0, 0), "head": Vector3(-16, 0, 0), "jaw": Vector3(30, 0, 0), "hl": Vector3(1.9, 2.75, 1.7), "rl": Vector3(-30, 0, 0), "hr": Vector3(-1.9, 3.8, 1.4), "wd": Vector3(-0.15, 0.5, 0.86), "we": Vector3(0, -0.86, 0.5)}],
			[1.18, "out", {"at": Vector3(0, -0.95, 0.38), "go": Vector3(0, 0.3, 0)}],
			[1.6, "io", {"at": Vector3(0, -0.14, 0), "hips": Vector3.ZERO, "spine": Vector3(3, 0, 0), "chest": Vector3(3, 0, 0), "neck": Vector3.ZERO, "head": Vector3.ZERO, "jaw": Vector3(4, 0, 0), "hl": HAND_L, "rl": Vector3.ZERO, "pl": Vector3(0.7, 0, -1), "hr": Vector3(-1.7, 3.0, 1.0), "wd": Vector3(-0.1, 0.8, 0.6), "we": Vector3(0, -0.6, 0.8), "pr": Vector3(-0.8, -0.3, -1)}]]},
		# --- beats time on the floor with the cleaver's foot; each beat sends a ring out
		"k_beat": {"blend": 0.07, "out": 0.25, "cues": [[1.0, "stamp"]], "keys": [
			[0.7, "out", {"at": Vector3(0, 0.05, -0.05), "spine": Vector3(-4, 0, 0), "chest": Vector3(-6, 0, 0), "head": Vector3(4, 0, 0), "hr": Vector3(-0.45, 4.7, 1.3), "wd": Vector3(0, -1, 0.05), "we": Vector3(0, 0, 1), "pr": Vector3(-1, 0.2, 0), "pl": Vector3(1, 0.2, 0), "go": Vector3(1, 0.9, 0.2)}],
			[1.0, "in3", {"at": Vector3(0, -0.6, 0.12), "spine": Vector3(8, 0, 0), "chest": Vector3(13, 0, 0), "head": Vector3(-8, 0, 0), "jaw": Vector3(22, 0, 0), "hr": Vector3(-0.45, 3.45, 1.55), "wd": Vector3(0, -0.94, 0.34)}],
			[1.12, "out", {"at": Vector3(0, -0.66, 0.12), "go": Vector3(1, 0.5, 0)}],
			[1.6, "io", {"at": Vector3(0, -0.2, 0.05), "spine": Vector3(2, 0, 0), "chest": Vector3(4, 0, 0), "head": Vector3.ZERO, "jaw": Vector3(6, 0, 0), "hr": Vector3(-0.5, 4.2, 1.3)}]]},
		"spent": {"blend": 0.25, "out": 0.45, "cues": [[0.2, "knock"]], "keys": [
			[0.22, "out", {"at": Vector3(0, -0.55, 0.12), "hips": Vector3(6, 0, 0), "spine": Vector3(12, 0, 0), "chest": Vector3(18, -6, 0), "neck": Vector3(8, 0, 0), "head": Vector3(14, 0, 5), "jaw": Vector3(22, 0, 0), "hr": Vector3(-1.35, 3.5, 1.5), "wd": Vector3(0, -0.81, 0.59), "we": Vector3(0, 0, 1), "hl": Vector3(1.3, 2.3, 1.1), "rl": Vector3(-20, 0, 0)}],
			[1.0, "io", {"at": Vector3(0, -0.45, 0.1), "head": Vector3(8, 0, 2)}]]},
		"kneel": {"blend": 0.12, "out": 0.5, "cues": [[0.04, "blaze"], [0.16, "fall"]], "keys": [
			[0.05, "out", {"at": Vector3(0.1, 0.05, -0.55), "hips": Vector3(-10, 0, 0), "spine": Vector3(-14, 0, 0), "chest": Vector3(-20, 8, 0), "neck": Vector3(-12, 0, 0), "head": Vector3(-20, 0, 8), "jaw": Vector3(40, 0, 0), "hl": Vector3(2.5, 4.3, -0.2), "rl": Vector3(-60, 0, 40), "hr": Vector3(-2.5, 3.9, -0.1), "wd": Vector3(-0.8, 0.5, 0.1), "we": EDGE, "fl": Vector3(0.7, 0.3, 0.3), "fr": Vector3(-0.62, 0.3, -0.5), "go": Vector3(0, 0.9, 0.8)}],
			[0.16, "in", {"at": Vector3(0, -1.18, 0.05), "hips": Vector3(6, 0, 0), "spine": Vector3(14, 0, 0), "chest": Vector3(24, 0, 4), "neck": Vector3(10, 0, 0), "head": Vector3(18, 0, 6), "jaw": Vector3(18, 0, 0), "hr": Vector3(-1.25, 4.4, 1.5), "wd": Vector3(0, -0.72, 0.69), "we": Vector3(0, 0.2, 1), "hl": Vector3(1.5, 2.7, 1.5), "rl": Vector3(-10, 0, 0), "fl": Vector3(0.78, 0.3, 0.72), "fr": Vector3(-0.62, 0.34, -1.15), "go": Vector3(0, 0.1, 0)}],
			[0.22, "out", {"at": Vector3(0, -1.1, 0.05)}],
			[0.82, "io", {"at": Vector3(0, -1.18, 0.05), "head": Vector3(22, 0, 2)}],
			[1.0, "io", {"at": Vector3(0, -0.45, 0.0), "hips": Vector3.ZERO, "spine": Vector3(4, 0, 0), "chest": Vector3(6, 0, 0), "neck": Vector3.ZERO, "head": Vector3.ZERO, "hr": Vector3(-1.6, 3.4, 1.1), "wd": Vector3(-0.5, 0.6, 0.6), "hl": HAND_L, "fl": Vector3(0.66, 0.3, 0.2), "fr": Vector3(-0.64, 0.3, -0.3)}]]},
		"sneer": {"blend": 0.4, "out": 0.6, "keys": [
			[0.5, "io", {"neck": Vector3(-4, 10, 0), "head": Vector3(-10, 12, 9), "jaw": Vector3(14, 0, 0), "chest": Vector3(-3, 6, 0)}], [1.0, "io", {"neck": Vector3(2, -8, 0), "head": Vector3(4, -12, -7), "jaw": Vector3(4, 0, 0), "chest": Vector3(3, -4, 0)}], [1.6, "io", {"head": Vector3(-2, -6, -3)}]]},
		"knock": {"blend": 0.25, "out": 0.5, "cues": [[1.0, "knock"]], "keys": [
			[0.75, "io", {"hr": Vector3(-1.9, 3.35, 0.8), "chest": Vector3(-1, -3, 2)}], [1.0, "in3", {"hr": Vector3(-1.9, 2.55, 0.8), "chest": Vector3(5, 0, 0), "head": Vector3(-4, 0, 0)}], [1.4, "io", {"hr": HAND_R, "chest": Vector3(3, 0, 0), "head": Vector3.ZERO}]]},
		# --- his entrance: he raises his head, lifts the cleaver, and brings its foot down
		"hello": {"blend": 0.3, "cues": [[0.55, "chop"], [0.6, "laugh"], [0.6, "blaze"]], "keys": [
			[0.0, "io", {"at": Vector3(0, -0.4, 0), "spine": Vector3(8, 0, 0), "chest": Vector3(14, 0, 0), "neck": Vector3(10, 0, 0), "head": Vector3(20, 0, 0), "jaw": Vector3(0, 0, 0), "hr": Vector3(-1.6, 2.7, 1.0), "wd": Vector3(0, 1, 0.1), "we": EDGE, "go": Vector3(0, 0, 0)}],
			[0.35, "io", {"at": Vector3(0, 0.08, -0.1), "spine": Vector3(-4, 0, 0), "chest": Vector3(-6, 0, 0), "neck": Vector3(-2, 0, 0), "head": Vector3(4, 0, 0), "hr": Vector3(-1.2, 4.6, 1.0), "go": Vector3(0, 0.6, 0)}],
			[0.5, "io", {"hr": Vector3(-1.2, 4.75, 1.0)}],
			[0.55, "in3", {"at": Vector3(0, -0.35, 0.1), "spine": Vector3(5, 0, 0), "chest": Vector3(9, 0, 0), "hr": Vector3(-1.3, 3.1, 1.2)}],
			[0.7, "out", {"at": Vector3(0, -0.05, 0), "spine": Vector3(-6, 0, 0), "chest": Vector3(-10, 0, 0), "neck": Vector3(-6, 0, 0), "head": Vector3(-14, 0, 0), "jaw": Vector3(36, 0, 0), "go": Vector3(0, 1, 1.0)}],
			[1.0, "io", {"head": Vector3(-10, 0, 5), "jaw": Vector3(28, 0, 0)}],
			[1.4, "io", {"at": Vector3(0, -0.12, 0), "spine": Vector3(2, 0, 0), "chest": Vector3(3, 0, 0), "neck": Vector3.ZERO, "head": Vector3.ZERO, "jaw": Vector3(4, 0, 0), "hr": HAND_R, "wd": UP, "go": Vector3.ZERO}]]},
		# --- the end: the furnace bursts, he sinks to his knees, the crown rolls away, he falls on his face and burns out
		"dead": {"blend": 0.12, "cues": [[0.0, "blaze"], [0.35, "blaze"], [1.05, "thud"], [1.3, "laugh"], [1.9, "sparks"], [2.55, "fall"], [3.3, "sparks"], [3.7, "blaze"]], "keys": [
			[0.12, "out", {"at": Vector3(0, 0.05, -0.5), "hips": Vector3(-8, 0, 0), "spine": Vector3(-16, 0, 0), "chest": Vector3(-24, 10, 0), "neck": Vector3(-14, 0, 0), "head": Vector3(-22, 0, 8), "jaw": Vector3(46, 0, 0), "hl": Vector3(2.8, 4.6, -0.3), "rl": Vector3(-80, 0, 50), "pl": Vector3(0.4, -1, -0.3), "hr": Vector3(-2.7, 4.2, -0.2), "wd": Vector3(-0.8, 0.5, 0.2), "we": EDGE, "pr": Vector3(-0.4, -1, -0.3), "fl": Vector3(0.7, 0.3, 0.2), "fr": Vector3(-0.66, 0.3, -0.4), "go": Vector3(0, 1, 2.4)}],
			[0.6, "io", {"chest": Vector3(-20, -8, 5), "head": Vector3(-16, 0, -8)}],
			[1.05, "in", {"at": Vector3(0, -1.55, -0.2), "hips": Vector3(2, 0, 0), "spine": Vector3(8, 0, 0), "chest": Vector3(10, 0, 0), "neck": Vector3(4, 0, 0), "head": Vector3(6, 0, 4), "jaw": Vector3(24, 0, 0), "hl": Vector3(1.6, 2.7, 0.9), "rl": Vector3.ZERO, "hr": Vector3(-1.7, 3.0, 1.0), "wd": Vector3(-0.3, -0.2, 1.0), "we": Vector3(1, 0, 0), "fl": Vector3(0.66, 0.35, -1.25), "fr": Vector3(-0.66, 0.35, -1.3), "go": Vector3(0, 0.4, 0.4)}],
			[1.2, "out", {"at": Vector3(0, -1.48, -0.2)}],
			[1.55, "io", {"at": Vector3(0, -1.55, -0.2), "chest": Vector3(0, 0, 0), "neck": Vector3(-10, 0, 0), "head": Vector3(-18, 0, 0), "jaw": Vector3(36, 0, 0), "hl": Vector3(1.1, 3.8, 1.8), "rl": Vector3(-80, 0, 0), "go": Vector3(0, 0.8, 1.0)}],
			[2.05, "io", {"chest": Vector3(6, 0, 3), "neck": Vector3(6, 0, 0), "head": Vector3(12, 0, 8), "jaw": Vector3(10, 0, 0), "hl": Vector3(1.5, 2.6, 1.0), "rl": Vector3.ZERO, "go": Vector3(0, 0.3, 0)}],
			[2.55, "in3", {"at": Vector3(0, -2.0, 0.35), "hips": Vector3(58, 0, 0), "spine": Vector3(16, 0, 4), "chest": Vector3(12, 0, 6), "neck": Vector3(-20, 0, 6), "head": Vector3(-14, 0, 14), "hl": Vector3(2.1, 5.3, 1.0), "rl": Vector3(-150, 0, 0), "hr": Vector3(-2.5, 4.6, 0.8), "wd": Vector3(-0.5, 0.9, 0.0), "we": Vector3(1, 0, 0), "go": Vector3(0, 0, 0)}],
			[2.68, "out", {"at": Vector3(0, -1.88, 0.35), "head": Vector3(-20, 0, 14)}],
			[2.85, "in", {"at": Vector3(0, -2.02, 0.35), "head": Vector3(-10, 0, 16)}],
			[4.4, "io", {"at": Vector3(0, -2.1, 0.35), "go": Vector3(0, 1, 0)}]]},
	}
	c["cast"] = c["k_lines"]
	var b: Dictionary = c["beam"].duplicate(true)   # (goes there and back: the same start, held longer)
	b["cues"] = [[0.07, "sparks"], [0.14, "sparks"], [0.24, "blaze"]]
	b["keys"][0][0] = 0.13
	b["keys"][1][0] = 0.24
	c["beam_long"] = b
	c["brace"] = c["spent"]
	c["crouch"] = c["spent"]
	for id: String in c:   # (written for shorter arms and legs than he has now)
		c[id] = c[id].duplicate(true)
		for k: Array in c[id]["keys"]:
			for n: String in k[2]:
				var v: Vector3 = k[2][n]
				match n:
					"hl":
						k[2][n] = _arm(v, 1.0)
					"hr":
						k[2][n] = _arm(v, -1.0)
					"at":
						k[2][n] = v * 1.22
					"fl", "fr":
						k[2][n] = Vector3(v.x * 1.75, 0.42 + (v.y - 0.3) * 1.2, v.z * 1.25)
	return c

## Where a hand meant for the old body goes on this one
static func _arm(v: Vector3, s: float) -> Vector3:
	return Vector3(s * 1.85, 5.4, 0) + (v - Vector3(s * 1.12, 4.35, 0)) * (1.42 if s > 0.0 else 1.32)
