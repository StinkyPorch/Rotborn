extends "res://boss_rig.gd"
## How the Spore Matriarch moves (2026-12-27): upright out of her brood sac, stalking on two long arms, veil and skirts
## swaying, her young turning in her. At 2/3 and 1/3 of her health sacs burst and her veils tear. The rest is boss_rig.gd.
## Her body: tools/blender/boss_matriarch.py

const TEAL := Color(0.35, 1.0, 0.75)
var _fidget := 4.0
var _wound := 0
var _gape := 0.0

func file() -> String: return "res://models/enemies/matriarch.glb"
func colours() -> Array: return [Color(0.8, 0.62, 1.0), Color(0.75, 1.0, 0.92)]
func death_secs() -> float: return 4.2

func limbs() -> Array:   # hind left, fore left, hind right, fore right: how a heavy beast walks
	return [["thigh_l", "shin_l", "foot_l", FL, 0.0], ["arm_l", "fore_l", "hand_l", HL, 0.75],
		["thigh_r", "shin_r", "foot_r", FR, 0.5], ["arm_r", "fore_r", "hand_r", HR, 0.25]]

func chains() -> Array:
	var c := [["tail1", "tail3", 2.4, 0.3, 0.5], ["front1", "front3", 0.8, 0.35, 1.5], ["side_l1", "side_l2", 0.9, 0.35, 1.3], ["side_r1", "side_r2", 0.9, 0.35, 1.3]]
	for n in ["a", "b", "c", "d", "e", "f", "g"]:
		c.append(["veil_%s1" % n, "veil_%s3" % n, 0.75, 0.3, 1.5])
	for n in ["a", "b", "c", "d", "e", "f"]:
		c.append(["sac_" + n, "sac_" + n, 2.6, 0.16, 0.0])
	return c

func gait(v: float) -> Array:
	if v > 8.0:   # a gallop
		return [6.5, 0.36, 0.7]
	return [clampf(1.9 + v * 0.42, 2.0, 4.6), clampf(0.7 - v * 0.02, 0.56, 0.7), 0.42]

const POLE := Vector3(1.0, 0.45, -0.75)

const VIOLET := Color(0.72, 0.4, 1.0)
var _sacs := PackedInt32Array()

func setup(id: String, height: float) -> bool:
	if not super(id, height):
		return false
	for n in "abcdef":
		_sacs.append(at["sac_" + n])
	return true

func _mat() -> ShaderMaterial:
	var m := super()
	m.set_shader_parameter("lava_a", Vector3(0.2, 0.08, 0.7))
	m.set_shader_parameter("lava_b", Vector3(0.03, 0.55, 0.37))
	return m

func breathe(delta: float) -> void:
	_stand()
	var B := sin(clock * 1.5)
	var B2 := sin(clock * 1.5 - 0.7)
	var w := fast * clampf(speed / 3.4, 0.4, 1.3)
	var run := clampf((speed - 7.0) / 6.0, 0.0, 1.0)
	var a := stride * TAU
	var s := sin(a)
	var s2 := sin(a * 2.0 + 0.6)
	# the weight goes over the legs that stand; the chest falls into each fore step
	base[N + AT] = Vector3(-cos(a) * 0.13 * w * (1.0 - run) + sin(clock * 0.55) * 0.07 * (1.0 - fast), -0.05 + B * 0.035 * (1.0 - fast) + s2 * 0.07 * w + run * 0.28 * sin(a + 0.4), run * 0.25)
	base[at["hips"]] = Vector3(0.05 * w + run * 0.24 * cos(a) + 0.03 * s2 * w, 0.09 * s * w * (1.0 - run), -0.07 * cos(a) * w * (1.0 - run))
	base[at["spine"]] = Vector3(-0.02 + B * 0.018 + run * (0.42 - 0.2 * cos(a - 0.5)), -0.1 * s * w * (1.0 - run), 0.05 * cos(a) * w)
	base[at["chest"]] = Vector3(0.03 + B2 * 0.025 - 0.04 * s2 * w + run * 0.38, -0.11 * sin(a - 0.3) * w * (1.0 - run) - turn * 0.06, 0.06 * cos(a - 0.4) * w + turn * 0.035)
	var ly := look.x * 0.42
	base[at["neck"]] = Vector3(look.y * 0.4 + 0.04 * sin(a * 2.0 - 0.9) * w + B2 * 0.02, ly + turn * 0.08, 0)
	base[at["head"]] = Vector3(look.y * 0.4 + 0.05 * sin(a * 2.0 - 1.6) * w - 0.03 * B + run * 0.22, ly, -look.x * 0.14 + 0.05 * sin(a - 1.0) * w + 0.03 * sin(clock * 0.8))
	base[at["jaw"]] = Vector3(0.1 + 0.05 * B2 + 0.12 * w + run * 0.3, 0, 0)
	base[at["tail1"]] = Vector3(0.03 * B, -0.12 * sin(a - 0.8) * w + 0.08 * sin(clock * 0.7), 0)
	base[at["tail2"]] = Vector3(0.03 * B2, -0.14 * sin(a - 1.6) * w + 0.1 * sin(clock * 0.7 - 0.9), 0)
	for i in feet.size():   # a lifted hand or foot hangs from the wrist
		var up := lifted(i)
		if up > 0.0:
			base[N + [RL, RL, RR, RR][i]].x += (0.6 * up if i % 2 == 1 else 0.0)
	base[N + PL] = POLE
	base[N + PR] = POLE * Vector3(-1, 1, 1)
	base[N + GO].y = 0.0
	base[N + PF].x = 0.5 + 0.5 * B
	if clip == "" and fast < 0.1 and _t_dead < 0.0:   # stands about: now and then she tosses her head, or snuffles
		_fidget -= delta
		if _fidget < 0.0:
			_fidget = randf_range(3.0, 6.0)
			play("snuffle", 1.0)

## Worn down to two thirds, to one third: sacs burst, veils tear, light gapes in her cracks (every screen from her health)
func _wounds(delta: float) -> void:
	if _t_dead >= 0.0:   # (the rest of them burst as she dies)
		_gape = move_toward(_gape, 1.0, delta * 0.8)
		wrath(_gape)
		return
	if foe == null or not is_instance_valid(foe) or foe.max_hp <= 0.0:
		return
	var left: float = foe.hp / foe.max_hp
	var now := 2 if left < 0.34 else (1 if left < 0.67 else 0)
	if now > _wound:
		for p in [Vector3(0.9, 4.2, -0.6), Vector3(0.2, 2.9, 0.6), Vector3(-0.5, 3.1, -2.2)]:
			dust(here(p), 24, 9.0, 0.17, TEAL)
			dust(here(p), 14, 6.0, 0.24, VIOLET)
		quake(0.45, 28.0)
		say("voice_boss", -5.0, 1.0)
	_wound = now
	_gape = move_toward(_gape, [0.0, 0.5, 1.0][now], delta * 1.1)
	wrath(_gape)

func alive(delta: float) -> void:
	_wounds(delta)
	var sw: float = out[N + PF].x
	for i in 6:   # her young breathe, each in its own time
		var k := 1.0 + 0.035 * sin(clock * 2.1 + i * 1.9) + 0.16 * maxf(sw - 1.0, 0.0) + 0.02 * sw
		skeleton.set_bone_pose_scale(_sacs[i], Vector3(k, k, k))
	var g := 1.0 + 0.018 * sin(clock * 1.5) + 0.05 * maxf(sw - 1.0, 0.0)
	skeleton.set_bone_pose_scale(at["tail1"], Vector3(g, g, g))
	out[at["tail1"]].x -= clampf(out[at["hips"]].x, -0.6, 1.2) * 0.85   # (the great sac stays down when she bows or rears)
	if clip == "m_dizzy":
		var u := smoothstep(0.4, 0.8, ct)
		out[at["head"]] += Vector3(sin(clock * 5.0) * 0.22, 0, cos(clock * 5.0) * 0.28) * u
		out[at["chest"]] += Vector3(sin(clock * 5.0 - 0.7) * 0.07, 0, cos(clock * 5.0 - 0.7) * 0.09) * u
	elif clip == "spent" or clip == "kneel":   # she fights for breath
		var p := sin(clock * 7.5)
		out[at["chest"]] += Vector3(p * 0.045, 0, 0)
		out[at["head"]] += Vector3(-p * 0.05, 0, 0)
		out[at["jaw"]] += Vector3(p * 0.08, 0, 0)
		out[N + AT].y += p * 0.03

func limbs_now() -> Array:
	var r := []
	r.append([at["thigh_l"], at["shin_l"], at["foot_l"], out[N + FL], Vector3(0.35, 0, 1), Basis.from_euler(Vector3(0.5 * lifted(0), 0, 0))])
	r.append([at["thigh_r"], at["shin_r"], at["foot_r"], out[N + FR], Vector3(-0.35, 0, 1), Basis.from_euler(Vector3(0.5 * lifted(2), 0, 0))])
	r.append([at["arm_l"], at["fore_l"], at["hand_l"], out[N + HL], out[N + PL], Basis.from_euler(out[N + RL])])
	r.append([at["arm_r"], at["fore_r"], at["hand_r"], out[N + HR], out[N + PR], Basis.from_euler(out[N + RR])])
	return r

func stepped(i: int, where: Vector3) -> void:
	var hard := clampf(speed / 7.0, 0.35, 1.0)
	dust(where + Vector3(0, 0.1, 0), 5 + int(6 * hard), 2.0 + 2.5 * hard, 0.13)
	if i % 2 == 1:   # (her fists carry her)
		quake(0.05 + 0.07 * hard, 16.0)
		say("hit", -17.0 + 7.0 * hard, 0.42)

func cue(id: String) -> void:
	match id:
		"whoosh":
			say("howl", -13.0, 0.55)
		"fists":
			for k in [HL, HR]:
				dust(here(out[N + k]) + Vector3(0, 0.1, 0), 16, 7.0, 0.2)
			quake(0.45, 18.0)
		"fist_l", "fist_r":
			dust(here(out[N + (HL if id == "fist_l" else HR)]) + Vector3(0, 0.1, 0), 18, 7.0, 0.2)
			quake(0.3, 14.0)
		"paw":
			dust(here(out[N + HR]), 10, 4.0, 0.16)
			say("hit", -9.0, 0.5)
		"drool":
			dust(here(Vector3(0, 4.4, 1.9)), 8, 2.0, 0.09, TEAL)
		"spit":
			dust(here(Vector3(0, 4.5, 2.1)), 14, 7.0, 0.13, TEAL)
		"puff":
			for p in [Vector3(0.0, 4.7, -1.1), Vector3(1.0, 4.4, -0.8), Vector3(-1.0, 4.4, -0.8), Vector3(0, 3.0, -2.4)]:
				dust(here(p), 10, 7.0, 0.15, TEAL)
		"shed":
			dust(here(Vector3(0, 4.6, 0.2)), 26, 5.0, 0.13, TEAL)
		"fall":
			dust(here(Vector3(0, 0.3, 0.8)), 34, 8.0, 0.24)
			quake(0.55, 24.0)
			say("mega", -4.0, 0.5)
		"thud":
			dust(here(Vector3(0, 0.2, 0.4)), 14, 4.0, 0.18)
			quake(0.2, 18.0)
			say("mega", -11.0, 0.6)
		"wail":
			say("voice_boss", -2.0, 0.85)

const DOWN_L := Vector3(1.35, 0.42, 1.75)
const DOWN_R := Vector3(-1.35, 0.42, 1.75)

func clips() -> Dictionary:
	var c := {
		# --- blows. One arm: she winds it far out behind her, then drives it round and into the floor
		"swing_l": {"cues": [[0.86, "whoosh"], [1.0, "fist_l"]], "keys": [
			[0.45, "out", {"at": Vector3(-0.35, 0.1, -0.35), "hips": Vector3(-16, 10, -5), "spine": Vector3(-8, 14, 0), "chest": Vector3(-8, 20, -8), "neck": Vector3(8, -20, 0), "head": Vector3(0, -22, 10), "jaw": Vector3(8, 0, 0),
				"hl": Vector3(2.7, 4.3, -0.5), "rl": Vector3(-60, 30, 30), "pl": Vector3(1, -0.4, -0.6), "go": Vector3(0, 0.5, 0)}],
			[0.84, "io", {"at": Vector3(-0.4, 0.16, -0.45), "chest": Vector3(-12, 27, -10), "hl": Vector3(2.5, 4.7, -0.9), "go": Vector3(0, 1, 0.6)}],
			[1.0, "in", {"at": Vector3(0.25, -0.3, 0.6), "hips": Vector3(10, -8, 4), "spine": Vector3(10, -12, 0), "chest": Vector3(16, -24, 10), "neck": Vector3(-14, 8, 0), "head": Vector3(-12, 14, -8), "jaw": Vector3(34, 0, 0),
				"hl": Vector3(0.35, 0.4, 2.75), "rl": Vector3(25, -40, 0), "go": Vector3(0, 0.7, 0)}],
			[1.1, "out", {"at": Vector3(0.28, -0.36, 0.66), "chest": Vector3(20, -28, 10), "hl": Vector3(0.0, 0.36, 2.7), "go": Vector3(0, 0.3, 0)}],
			[1.45, "io", {"at": Vector3(0.1, -0.1, 0.2), "hips": Vector3(0, 0, 0), "spine": Vector3(4, -4, 0), "chest": Vector3(6, -6, 2), "neck": Vector3(0, 0, 0), "head": Vector3(-4, 2, 0), "jaw": Vector3(14, 0, 0), "hl": Vector3(1.2, 0.7, 1.6), "rl": Vector3.ZERO, "pl": POLE}]]},
		# --- both: up on her hind legs, fists over her head, and down with all of her
		"swing_both": {"blend": 0.14, "cues": [[0.3, "drool"], [0.88, "whoosh"], [1.0, "fists"]], "keys": [
			[0.18, "io", {"at": Vector3(0, -0.3, 0.05), "hips": Vector3(6, 0, 0), "spine": Vector3(8, 0, 0), "chest": Vector3(8, 0, 0), "neck": Vector3(4, 0, 0), "head": Vector3(6, 0, 0), "jaw": Vector3(4, 0, 0), "hl": Vector3(1.75, 0.55, 0.9), "hr": Vector3(-1.75, 0.55, 0.9), "go": Vector3(0, 0.2, 0)}],
			[0.62, "out", {"at": Vector3(0, 0.42, -0.25), "hips": Vector3(-44, 0, 0), "spine": Vector3(-12, 0, 0), "chest": Vector3(-14, 0, 0), "neck": Vector3(26, 0, 0), "head": Vector3(12, 0, 0), "jaw": Vector3(26, 0, 0),
				"hl": Vector3(1.5, 5.9, -0.7), "hr": Vector3(-1.5, 5.9, -0.7), "rl": Vector3(-70, 0, 0), "rr": Vector3(-70, 0, 0), "pl": Vector3(1, 0, -0.3), "pr": Vector3(-1, 0, -0.3), "go": Vector3(0, 0.7, 0.4)}],
			[0.86, "io", {"at": Vector3(0, 0.5, -0.35), "hips": Vector3(-49, 0, 0), "chest": Vector3(-18, 0, 0), "hl": Vector3(1.2, 6.1, -1.2), "hr": Vector3(-1.2, 6.1, -1.2), "go": Vector3(0, 1, 0.8)}],
			[1.0, "in", {"at": Vector3(0, -0.45, 0.55), "hips": Vector3(12, 0, 0), "spine": Vector3(12, 0, 0), "chest": Vector3(16, 0, 0), "neck": Vector3(-20, 0, 0), "head": Vector3(-14, 0, 0), "jaw": Vector3(40, 0, 0),
				"hl": Vector3(0.85, 0.4, 2.35), "hr": Vector3(-0.85, 0.4, 2.35), "rl": Vector3(10, 0, 0), "rr": Vector3(10, 0, 0), "go": Vector3(0, 0.8, 0)}],
			[1.12, "out", {"at": Vector3(0, -0.6, 0.62), "chest": Vector3(20, 0, 0), "head": Vector3(-6, 0, 0), "go": Vector3(0, 0.3, 0)}],
			[1.5, "io", {"at": Vector3(0, -0.15, 0.2), "hips": Vector3(2, 0, 0), "spine": Vector3(4, 0, 0), "chest": Vector3(4, 0, 0), "neck": Vector3.ZERO, "head": Vector3(-4, 0, 0), "jaw": Vector3(14, 0, 0), "hl": DOWN_L, "hr": DOWN_R, "rl": Vector3.ZERO, "rr": Vector3.ZERO, "pl": POLE, "pr": POLE * Vector3(-1, 1, 1)}]]},
		# --- the leap: haunches down, hands dug in; stretched out in the air; folded together as she lands
		"crouch": {"blend": 0.08, "out": 0.1, "cues": [[0.7, "drool"]], "keys": [
			[0.75, "out", {"at": Vector3(0, -0.72, -0.35), "hips": Vector3(-8, 0, 0), "spine": Vector3(12, 0, 0), "chest": Vector3(14, 0, 0), "neck": Vector3(-20, 0, 0), "head": Vector3(-16, 0, 0), "jaw": Vector3(6, 0, 0), "go": Vector3(0, 0.6, 0.3)}],
			[1.0, "io", {"at": Vector3(0, -0.85, -0.42), "chest": Vector3(17, 0, 0), "go": Vector3(0, 0.9, 0.7)}],
			[1.1, "line", {}]]},
		"air": {"blend": 0.1, "cues": [[0.0, "thud"]], "keys": [
			[0.16, "out", {"at": Vector3(0, 0.45, 0.35), "hips": Vector3(-34, 0, 0), "spine": Vector3(-10, 0, 0), "chest": Vector3(-14, 0, 0), "neck": Vector3(18, 0, 0), "head": Vector3(6, 0, 0), "jaw": Vector3(36, 0, 0),
				"hl": Vector3(1.9, 4.4, 1.6), "hr": Vector3(-1.9, 4.4, 1.6), "rl": Vector3(-60, 0, 0), "rr": Vector3(-60, 0, 0), "fl": Vector3(0.9, 0.05, -1.9), "fr": Vector3(-0.9, 0.05, -1.9), "pl": Vector3(1, 0, -0.4), "pr": Vector3(-1, 0, -0.4), "go": Vector3(0, 0.6, 0)}],
			[0.55, "io", {"at": Vector3(0, 0.5, 0.2), "hips": Vector3(-20, 0, 0), "hl": Vector3(1.9, 5.3, 0.6), "hr": Vector3(-1.9, 5.3, 0.6), "fl": Vector3(1.05, 0.7, -0.9), "fr": Vector3(-1.05, 0.7, -0.9)}],
			[0.84, "io", {"at": Vector3(0, 0.35, 0.1), "hips": Vector3(6, 0, 0), "spine": Vector3(4, 0, 0), "chest": Vector3(4, 0, 0), "neck": Vector3(-14, 0, 0), "head": Vector3(-10, 0, 0), "hl": Vector3(1.7, 4.6, 1.6), "hr": Vector3(-1.7, 4.6, 1.6), "fl": Vector3(1.1, 0.5, -0.4), "fr": Vector3(-1.1, 0.5, -0.4), "go": Vector3(0, 1, 0)}],
			[1.0, "in", {"at": Vector3(0, -0.4, 0.1), "hips": Vector3(4, 0, 0), "chest": Vector3(12, 0, 0), "hl": Vector3(1.5, 0.5, 1.9), "hr": Vector3(-1.5, 0.5, 1.9), "rl": Vector3.ZERO, "rr": Vector3.ZERO, "fl": Vector3(1.15, 0.27, -0.7), "fr": Vector3(-1.15, 0.27, -0.7)}],
			[1.3, "line", {}]]},
		"m_land": {"blend": 0.03, "out": 0.25, "cues": [[0.0, "fists"]], "keys": [
			[0.35, "out", {"at": Vector3(0, -0.95, 0.15), "hips": Vector3(4, 0, 0), "spine": Vector3(10, 0, 0), "chest": Vector3(16, 0, 0), "neck": Vector3(10, 0, 0), "head": Vector3(12, 0, 0), "jaw": Vector3(4, 0, 0), "go": Vector3(0, 0.6, 0)}],
			[1.0, "io", {"at": Vector3(0, -0.35, 0.05), "chest": Vector3(4, 0, 0), "neck": Vector3(-10, 0, 0), "head": Vector3(-8, 0, 0), "go": Vector3.ZERO}]]},
		# --- the charge: she paws the ground, cap down like a ram; the running itself is her walk, faster
		"brace": {"blend": 0.12, "out": 0.12, "cues": [[0.3, "paw"], [0.62, "paw"], [0.9, "drool"]], "keys": [
			[0.16, "out", {"at": Vector3(0, -0.2, -0.55), "hips": Vector3(-6, 0, 0), "spine": Vector3(8, 0, 0), "chest": Vector3(14, 6, 0), "neck": Vector3(16, 0, 0), "head": Vector3(22, 0, 0), "jaw": Vector3(4, 0, 0), "hr": Vector3(-1.55, 1.15, 2.2), "rr": Vector3(-20, 0, 0), "go": Vector3(0, 0.3, 0)}],
			[0.36, "in", {"hr": Vector3(-1.6, 0.42, 0.7), "rr": Vector3(30, 0, 0), "chest": Vector3(18, -6, 0)}],
			[0.5, "out", {"hr": Vector3(-1.55, 1.1, 2.2), "rr": Vector3(-20, 0, 0), "chest": Vector3(15, 6, 0), "go": Vector3(0, 0.6, 0.2)}],
			[0.68, "in", {"hr": Vector3(-1.6, 0.42, 0.7), "rr": Vector3(30, 0, 0), "chest": Vector3(18, -6, 0)}],
			[0.95, "io", {"at": Vector3(0, -0.5, -0.8), "chest": Vector3(18, 0, 0), "hr": Vector3(-1.6, 0.5, 1.1), "rr": Vector3.ZERO, "go": Vector3(0, 1, 0.8)}],
			[1.0, "in", {"at": Vector3(0, -0.45, -0.7)}]]},
		"m_ram": {"blend": 0.08, "out": 0.3, "cues": [[0.0, "thud"]], "keys": [
			[0.12, "out", {"neck": Vector3(20, 0, 0), "head": Vector3(26, 0, 0), "jaw": Vector3(20, 0, 0), "go": Vector3(0, 1, 0.3)}], [1.0, "line", {}], [1.05, "line", {}]]},
		# --- spits: draws her head far back, holds it, and whips it forward
		"m_fan": {"blend": 0.12, "cues": [[0.55, "drool"], [1.0, "spit"]], "keys": [
			[0.7, "out", {"at": Vector3(0, 0.1, -0.4), "hips": Vector3(-10, 0, 0), "spine": Vector3(-6, 0, 0), "chest": Vector3(-10, 0, 0), "neck": Vector3(-26, 0, 0), "head": Vector3(-6, 0, 0), "jaw": Vector3(0, 0, 0), "go": Vector3(0, 0.8, 0.5), "pf": Vector3(1.6, 0, 0)}],
			[0.92, "io", {"at": Vector3(0, 0.14, -0.5), "neck": Vector3(-30, 0, 0), "go": Vector3(0, 1, 1)}],
			[1.0, "in", {"at": Vector3(0, -0.1, 0.5), "hips": Vector3(4, 0, 0), "spine": Vector3(4, 0, 0), "chest": Vector3(8, 0, 0), "neck": Vector3(14, 0, 0), "head": Vector3(-20, 0, 0), "jaw": Vector3(46, 0, 0), "pf": Vector3(0.2, 0, 0)}],
			[1.12, "out", {"at": Vector3(0, -0.12, 0.4), "neck": Vector3(18, 0, 0), "jaw": Vector3(50, 0, 0), "go": Vector3(0, 0.4, 0)}],
			[1.4, "io", {"at": Vector3.ZERO, "hips": Vector3.ZERO, "spine": Vector3.ZERO, "chest": Vector3.ZERO, "neck": Vector3.ZERO, "head": Vector3.ZERO, "jaw": Vector3(8, 0, 0), "go": Vector3.ZERO}]]},
		# --- mortars from the sacs on her back: she bows low, they swell, and burst upwards
		"m_rain": {"blend": 0.1, "cues": [[1.0, "puff"]], "keys": [
			[0.8, "out", {"at": Vector3(0, -0.35, -0.1), "hips": Vector3(4, 0, 0), "spine": Vector3(14, 0, 0), "chest": Vector3(20, 0, 0), "neck": Vector3(4, 0, 0), "head": Vector3(8, 0, 0), "jaw": Vector3(2, 0, 0), "go": Vector3(0, 0.9, 0.8), "pf": Vector3(2.6, 0, 0)}],
			[1.0, "in", {"at": Vector3(0, -0.6, 0.1), "spine": Vector3(20, 0, 0), "chest": Vector3(26, 0, 0), "pf": Vector3(0, 0, 0), "go": Vector3(0, 1, 0)}],
			[1.14, "out", {"at": Vector3(0, 0.05, 0), "spine": Vector3(2, 0, 0), "chest": Vector3(4, 0, 0), "head": Vector3(-8, 0, 0), "jaw": Vector3(26, 0, 0), "pf": Vector3(1.4, 0, 0), "go": Vector3(0, 0.3, 0)}],
			[1.5, "io", {"at": Vector3.ZERO, "hips": Vector3.ZERO, "spine": Vector3.ZERO, "chest": Vector3.ZERO, "neck": Vector3.ZERO, "head": Vector3.ZERO, "jaw": Vector3(6, 0, 0), "pf": Vector3(0.5, 0, 0)}]]},
		# --- calls her young: sits back on her haunches and shakes them off
		"m_brood": {"blend": 0.14, "cues": [[0.3, "shed"], [1.0, "shed"]], "keys": [
			[0.5, "out", {"at": Vector3(0, -0.5, -0.3), "hips": Vector3(-26, 0, 0), "spine": Vector3(-4, 14, 8), "chest": Vector3(2, 14, 10), "neck": Vector3(10, 0, 0), "head": Vector3(-6, 0, 14), "jaw": Vector3(24, 0, 0), "go": Vector3(0, 0.6, 1.0), "pf": Vector3(1.8, 0, 0)}],
			[0.75, "io", {"spine": Vector3(-4, -14, -8), "chest": Vector3(2, -14, -10), "head": Vector3(-6, 0, -14)}],
			[1.0, "io", {"at": Vector3(0, -0.65, -0.3), "spine": Vector3(0, 12, 8), "chest": Vector3(4, 12, 10), "head": Vector3(-10, 0, 12), "jaw": Vector3(40, 0, 0), "go": Vector3(0, 1, 1.4)}],
			[1.2, "io", {"spine": Vector3(0, -8, -5), "chest": Vector3(4, -8, -6), "head": Vector3(-6, 0, -8), "go": Vector3(0, 0.4, 0.4)}],
			[1.5, "io", {"at": Vector3.ZERO, "hips": Vector3.ZERO, "spine": Vector3.ZERO, "chest": Vector3.ZERO, "neck": Vector3.ZERO, "head": Vector3.ZERO, "jaw": Vector3(6, 0, 0), "go": Vector3.ZERO, "pf": Vector3(0.5, 0, 0)}]]},
		# --- bloom close by: rolls herself up small, then throws everything open
		"m_near": {"blend": 0.16, "cues": [[0.5, "drool"], [1.0, "shed"], [1.0, "fists"]], "keys": [
			[0.55, "out", {"at": Vector3(0, -0.85, 0.05), "hips": Vector3(2, 0, 0), "spine": Vector3(18, 0, 0), "chest": Vector3(24, 0, 0), "neck": Vector3(18, 0, 0), "head": Vector3(22, 0, 0), "jaw": Vector3(0, 0, 0), "hl": Vector3(0.6, 0.6, 1.75), "hr": Vector3(-0.6, 0.6, 1.75), "rl": Vector3(0, -60, 0), "rr": Vector3(0, 60, 0), "go": Vector3(0, 0.6, 0.5), "pf": Vector3(1.6, 0, 0)}],
			[0.9, "io", {"at": Vector3(0, -1.0, 0.05), "chest": Vector3(27, 0, 0), "go": Vector3(0, 1, 1.4), "pf": Vector3(2.6, 0, 0)}],
			[1.0, "in", {"at": Vector3(0, -0.15, 0), "hips": Vector3(-14, 0, 0), "spine": Vector3(-8, 0, 0), "chest": Vector3(-12, 0, 0), "neck": Vector3(-10, 0, 0), "head": Vector3(-16, 0, 0), "jaw": Vector3(44, 0, 0), "hl": Vector3(2.75, 0.8, 1.1), "hr": Vector3(-2.75, 0.8, 1.1), "rl": Vector3(0, 40, 0), "rr": Vector3(0, -40, 0), "pf": Vector3(0, 0, 0)}],
			[1.12, "out", {"at": Vector3(0, -0.4, 0), "hl": Vector3(2.7, 0.45, 1.1), "hr": Vector3(-2.7, 0.45, 1.1), "go": Vector3(0, 0.4, 0)}],
			[1.4, "io", {"at": Vector3.ZERO, "hips": Vector3.ZERO, "spine": Vector3.ZERO, "chest": Vector3.ZERO, "neck": Vector3.ZERO, "head": Vector3.ZERO, "jaw": Vector3(8, 0, 0), "hl": Vector3(1.9, 0.52, 1.0), "hr": Vector3(-1.9, 0.52, 1.0), "rl": Vector3.ZERO, "rr": Vector3.ZERO, "go": Vector3.ZERO, "pf": Vector3(0.5, 0, 0)}]]},
		# --- bloom far out: up on her hind legs, arms spread, cap thrown back
		"m_far": {"blend": 0.16, "cues": [[0.75, "shed"]], "keys": [
			[0.5, "out", {"at": Vector3(0, 0.4, -0.2), "hips": Vector3(-40, 0, 0), "spine": Vector3(-10, 0, 0), "chest": Vector3(-10, 0, 0), "neck": Vector3(6, 0, 0), "head": Vector3(-10, 0, 0), "jaw": Vector3(30, 0, 0), "hl": Vector3(3.2, 4.4, 0.0), "hr": Vector3(-3.2, 4.4, 0.0), "rl": Vector3(-30, 0, 70), "rr": Vector3(-30, 0, -70), "pl": Vector3(0.3, -1, -0.3), "pr": Vector3(-0.3, -1, -0.3), "go": Vector3(0, 0.7, 0.4), "pf": Vector3(1.8, 0, 0)}],
			[0.9, "io", {"at": Vector3(0, 0.48, -0.28), "hips": Vector3(-43, 0, 0), "head": Vector3(-18, 0, 0), "jaw": Vector3(44, 0, 0), "hl": Vector3(3.0, 5.2, -0.4), "hr": Vector3(-3.0, 5.2, -0.4), "go": Vector3(0, 1, 1.0)}],
			[1.0, "in", {"hl": Vector3(2.9, 5.4, -0.5), "hr": Vector3(-2.9, 5.4, -0.5)}],
			[1.35, "in", {"at": Vector3(0, -0.2, 0.3), "hips": Vector3(4, 0, 0), "spine": Vector3(4, 0, 0), "chest": Vector3(6, 0, 0), "neck": Vector3(-6, 0, 0), "head": Vector3(-4, 0, 0), "jaw": Vector3(14, 0, 0), "hl": Vector3(1.7, 0.5, 1.4), "hr": Vector3(-1.7, 0.5, 1.4), "rl": Vector3.ZERO, "rr": Vector3.ZERO, "pl": POLE, "pr": POLE * Vector3(-1, 1, 1), "go": Vector3(0, 0.2, 0), "pf": Vector3(0.5, 0, 0)}]]},
		# --- she has had enough: rears, beats the floor twice, screams
		"m_roar": {"blend": 0.15, "cues": [[0.22, "fists"], [0.4, "fists"], [0.62, "wail"], [0.62, "shed"]], "keys": [
			[0.12, "out", {"at": Vector3(0, 0.3, -0.2), "hips": Vector3(-30, 0, 0), "spine": Vector3(-6, 0, 0), "chest": Vector3(-6, 0, 0), "neck": Vector3(16, 0, 0), "head": Vector3(10, 0, 0), "jaw": Vector3(10, 0, 0), "hl": Vector3(1.7, 4.2, 0.9), "hr": Vector3(-1.7, 4.2, 0.9), "go": Vector3(0, 0.6, 0)}],
			[0.22, "in", {"at": Vector3(0, -0.3, 0.25), "hips": Vector3(6, 0, 0), "chest": Vector3(12, 0, 0), "hl": Vector3(1.4, 0.42, 1.9), "hr": Vector3(-1.4, 0.42, 1.9)}],
			[0.31, "out", {"at": Vector3(0, 0.2, -0.1), "hips": Vector3(-24, 0, 0), "chest": Vector3(-4, 0, 0), "hl": Vector3(1.7, 3.8, 1.1), "hr": Vector3(-1.7, 3.8, 1.1)}],
			[0.4, "in", {"at": Vector3(0, -0.4, 0.3), "hips": Vector3(8, 0, 0), "chest": Vector3(14, 0, 0), "neck": Vector3(10, 0, 0), "head": Vector3(14, 0, 0), "hl": Vector3(1.4, 0.42, 1.9), "hr": Vector3(-1.4, 0.42, 1.9)}],
			[0.62, "out", {"at": Vector3(0, -0.1, 0.35), "hips": Vector3(-6, 0, 0), "spine": Vector3(-6, 0, 0), "chest": Vector3(-8, 0, 0), "neck": Vector3(-16, 0, 0), "head": Vector3(-14, 0, 0), "jaw": Vector3(52, 0, 0), "go": Vector3(0, 1, 2.2), "pf": Vector3(2.4, 0, 0)}],
			[1.0, "io", {"at": Vector3(0, -0.15, 0.4), "head": Vector3(-18, 0, 0)}],
			[1.3, "io", {"at": Vector3.ZERO, "hips": Vector3.ZERO, "spine": Vector3.ZERO, "chest": Vector3.ZERO, "neck": Vector3.ZERO, "head": Vector3.ZERO, "jaw": Vector3(8, 0, 0), "go": Vector3.ZERO, "pf": Vector3(0.5, 0, 0)}]]},
		# --- worn out, broken, dizzy
		"spent": {"blend": 0.3, "out": 0.4, "keys": [
			[0.3, "out", {"at": Vector3(0, -0.5, 0.15), "hips": Vector3(6, 0, 0), "spine": Vector3(6, 0, 0), "chest": Vector3(10, 0, 4), "neck": Vector3(16, 0, 0), "head": Vector3(18, 0, 6), "jaw": Vector3(24, 0, 0)}], [1.0, "io", {"at": Vector3(0, -0.4, 0.1)}]]},
		"kneel": {"blend": 0.12, "out": 0.5, "cues": [[0.14, "fall"]], "keys": [
			[0.05, "out", {"at": Vector3(0, 0.25, -0.5), "hips": Vector3(-24, 0, 6), "spine": Vector3(-8, 0, 4), "chest": Vector3(-12, 0, 6), "neck": Vector3(-10, 0, 0), "head": Vector3(-20, 0, 10), "jaw": Vector3(44, 0, 0), "hl": Vector3(2.4, 2.6, 1.0), "hr": Vector3(-2.3, 2.2, 1.0), "go": Vector3(0, 0.8, 0.6)}],
			[0.14, "in", {"at": Vector3(0, -0.75, 0.3), "hips": Vector3(26, 0, 4), "spine": Vector3(8, 0, 4), "chest": Vector3(2, 0, 6), "neck": Vector3(-14, 0, 0), "head": Vector3(6, 0, 8), "jaw": Vector3(20, 0, 0), "hl": Vector3(2.6, 0.35, 1.9), "hr": Vector3(-2.4, 0.35, 1.5), "rl": Vector3(0, 40, 0), "rr": Vector3(0, -40, 0), "go": Vector3.ZERO}],
			[0.19, "out", {"at": Vector3(0, -0.65, 0.3), "head": Vector3(-2, 0, 8)}],
			[0.8, "io", {"at": Vector3(0, -0.78, 0.3), "head": Vector3(10, 0, 4)}],
			[1.0, "io", {"at": Vector3(0, -0.4, 0.1), "hips": Vector3(6, 0, 0), "spine": Vector3(6, 0, 0), "chest": Vector3(4, 0, 0), "neck": Vector3.ZERO, "head": Vector3.ZERO, "hl": Vector3(2.0, 0.5, 1.3), "hr": Vector3(-2.0, 0.5, 1.3), "rl": Vector3.ZERO, "rr": Vector3.ZERO}]]},
		"m_dizzy": {"blend": 0.06, "out": 0.5, "cues": [[0.05, "fall"], [0.05, "shed"]], "keys": [
			[0.06, "out", {"at": Vector3(0, 0.1, -1.0), "hips": Vector3(-34, 0, 0), "spine": Vector3(-6, 0, 0), "chest": Vector3(-6, 0, 0), "neck": Vector3(-20, 0, 0), "head": Vector3(-20, 0, 0), "jaw": Vector3(40, 0, 0), "hl": Vector3(2.4, 2.8, 0.6), "hr": Vector3(-2.4, 2.8, 0.6)}],
			[0.2, "in", {"at": Vector3(0, -0.8, -0.6), "hips": Vector3(-18, 0, 0), "spine": Vector3(6, 0, 0), "chest": Vector3(12, 0, 0), "neck": Vector3(8, 0, 0), "head": Vector3(4, 0, 0), "jaw": Vector3(26, 0, 0), "hl": Vector3(2.2, 0.5, 1.2), "hr": Vector3(-2.2, 0.5, 1.2)}],
			[0.85, "io", {"at": Vector3(0, -0.7, -0.5)}],
			[1.0, "io", {"at": Vector3(0, -0.2, 0), "hips": Vector3(-4, 0, 0)}]]},
		"snuffle": {"blend": 0.5, "out": 0.5, "keys": [
			[0.4, "io", {"neck": Vector3(10, 16, 0), "head": Vector3(12, 14, 6), "jaw": Vector3(14, 0, 0)}], [0.7, "io", {"neck": Vector3(6, 20, 0), "head": Vector3(2, 18, -4), "jaw": Vector3(2, 0, 0)}],
			[1.0, "io", {"neck": Vector3(12, -12, 0), "head": Vector3(10, -14, -5), "jaw": Vector3(18, 0, 0)}], [1.5, "io", {"neck": Vector3(2, -4, 0), "head": Vector3(-4, -4, 0), "jaw": Vector3(4, 0, 0)}]]},
		# --- the end: a last scream on her hind legs, she sways, falls on her face, and rots away in a cloud of spores
		"dead": {"blend": 0.2, "cues": [[0.0, "wail"], [0.35, "shed"], [0.7, "puff"], [1.15, "shed"], [1.95, "fall"], [2.1, "puff"], [2.9, "shed"], [3.4, "puff"]], "keys": [
			[0.45, "out", {"at": Vector3(0, 0.35, -0.2), "hips": Vector3(-16, 0, 0), "spine": Vector3(-10, 0, 0), "chest": Vector3(-16, 0, 0), "neck": Vector3(-14, 0, 0), "head": Vector3(-26, 0, 0), "jaw": Vector3(52, 0, 0), "hl": Vector3(3.2, 5.6, -0.2), "hr": Vector3(-2.9, 6.2, 0.2), "rl": Vector3(-40, 0, 50), "rr": Vector3(-40, 0, -50), "pl": Vector3(1, -0.8, -0.2), "pr": Vector3(-1, -0.8, -0.2), "fl": Vector3(0.95, 0.27, -1.05), "fr": Vector3(-0.95, 0.27, -1.05), "go": Vector3(0, 1, 2.5), "pf": Vector3(2.6, 0, 0)}],
			[0.95, "io", {"at": Vector3(0.12, 0.3, -0.25), "chest": Vector3(-14, 8, 7), "head": Vector3(-20, 8, 14)}],
			[1.5, "io", {"at": Vector3(-0.1, -0.35, 0.0), "hips": Vector3(8, 0, -3), "spine": Vector3(16, 0, 0), "chest": Vector3(18, -4, -6), "neck": Vector3(10, 0, 0), "head": Vector3(22, -8, -10), "jaw": Vector3(16, 0, 0), "hl": Vector3(0.6, 3.0, 1.1), "hr": Vector3(-0.5, 2.7, 1.2), "rl": Vector3(-20, -60, 0), "rr": Vector3(-20, 60, 0), "pl": Vector3(1, -0.3, -0.3), "pr": Vector3(-1, -0.3, -0.3), "go": Vector3(0, 0.5, 0.8), "pf": Vector3(1.2, 0, 0)}],
			[1.95, "in3", {"at": Vector3(0, -1.0, 0.5), "hips": Vector3(50, 0, 3), "spine": Vector3(16, 0, 3), "chest": Vector3(10, 0, 6), "neck": Vector3(-22, 0, 4), "head": Vector3(-26, 0, 14), "jaw": Vector3(24, 0, 0), "hl": Vector3(2.6, 0.5, 3.0), "hr": Vector3(-2.2, 0.5, 3.6), "rl": Vector3(0, 30, 0), "rr": Vector3(0, -10, 0), "pl": Vector3(1, 0.6, -0.5), "pr": Vector3(-1, 0.6, -0.5), "fl": Vector3(1.25, 0.27, -1.4), "fr": Vector3(-1.15, 0.27, -1.2), "go": Vector3(0, 0.2, 0), "pf": Vector3(0, 0, 0)}],
			[2.07, "out", {"at": Vector3(0, -0.85, 0.52), "head": Vector3(-34, 0, 14)}],
			[2.25, "in", {"at": Vector3(0, -1.02, 0.54), "head": Vector3(-20, 0, 18)}],
			[3.0, "io", {"at": Vector3(0, -1.08, 0.54), "go": Vector3(0, 0.6, 0.3), "pf": Vector3(1.2, 0, 0)}],
			[4.2, "io", {"at": Vector3(0, -1.3, 0.54), "go": Vector3(0, 1, 0), "pf": Vector3(2.4, 0, 0)}]]},
	}
	# the other arm is the same, seen in a mirror
	c["swing_r"] = _mirror(c["swing_l"])
	c["m_slam"] = c["swing_both"]
	c["m_charge"] = c["brace"]
	c["cast"] = c["m_far"]
	c["point"] = c["m_fan"]
	c["hello"] = {"blend": 0.02, "cues": [[0.55, "shed"], [0.86, "wail"], [0.86, "shed"]], "keys": [   # bowed under her veil; she rises, unfolds, and looks at you
		[0.0, "io", {"at": Vector3(0, -0.8, -0.2), "hips": Vector3(8, 0, 0), "spine": Vector3(8, 0, 0), "chest": Vector3(10, 0, 0), "neck": Vector3(18, 0, 0), "head": Vector3(26, 0, 0), "jaw": Vector3(0, 0, 0), "hl": Vector3(0.75, 0.62, 1.7), "hr": Vector3(-0.75, 0.62, 1.7), "rl": Vector3(0, -40, 0), "rr": Vector3(0, 40, 0), "pl": POLE, "pr": POLE * Vector3(-1, 1, 1), "go": Vector3(0, 0, 0), "pf": Vector3(0.4, 0, 0)}],
		[0.28, "io", {"at": Vector3(0, -0.85, -0.2), "go": Vector3(0, 0.2, 0), "pf": Vector3(1.4, 0, 0)}],
		[0.66, "io", {"at": Vector3(0, 0.3, -0.2), "hips": Vector3(-14, 0, 0), "spine": Vector3(-6, 0, 0), "chest": Vector3(-8, 0, 0), "neck": Vector3(8, 0, 0), "head": Vector3(16, 0, 0), "hl": Vector3(3.1, 4.3, 0.7), "hr": Vector3(-3.1, 4.3, 0.7), "rl": Vector3(-40, 0, 50), "rr": Vector3(-40, 0, -50), "pl": Vector3(0.6, -0.8, -0.5), "pr": Vector3(-0.6, -0.8, -0.5), "go": Vector3(0, 0.6, 0.3)}],
		[0.8, "io", {"neck": Vector3(4, 0, 0), "head": Vector3(12, 0, 7), "go": Vector3(0, 0.7, 0)}],
		[0.88, "out", {"at": Vector3(0, 0.2, 0.3), "chest": Vector3(-4, 0, 0), "neck": Vector3(-10, 0, 0), "head": Vector3(-8, 0, 0), "jaw": Vector3(40, 0, 0), "hl": Vector3(3.4, 5.4, 0.5), "hr": Vector3(-3.4, 5.4, 0.5), "go": Vector3(0, 1, 1.4), "pf": Vector3(2.2, 0, 0)}],
		[1.35, "io", {"head": Vector3(-12, 0, 0), "go": Vector3(0, 1, 1.0)}],
		[1.9, "io", {"at": Vector3.ZERO, "hips": Vector3.ZERO, "spine": Vector3.ZERO, "chest": Vector3.ZERO, "neck": Vector3.ZERO, "head": Vector3.ZERO, "jaw": Vector3(8, 0, 0), "hl": Vector3(1.75, 0.7, 1.4), "hr": Vector3(-1.75, 0.7, 1.4), "rl": Vector3.ZERO, "rr": Vector3.ZERO, "go": Vector3.ZERO, "pf": Vector3(0.5, 0, 0)}]]}
	return c

## Written for the low beast she was: she stands upright now, so she leans back less, and reaches higher
func _compile(list: Dictionary) -> Dictionary:
	var l := {}
	for id: String in list:
		var c: Dictionary = (list[id] as Dictionary).duplicate(true)
		if id not in ["hello", "dead"]:
			for k: Array in c["keys"]:
				var p: Dictionary = k[2]
				var back: bool = p.has("hips") and p["hips"].x < -15.0
				for n: String in p:
					var v: Vector3 = p[n]
					match n:
						"hips":
							v.x *= 0.36 if v.x < 0.0 else 1.3
						"spine", "chest":
							v.x *= 0.65 if v.x < 0.0 else 1.25
						"neck", "head":
							if back and v.x > 0.0 or v.x > 15.0:
								v.x *= 0.45
						"hl", "hr":
							if v.y > 1.0:
								v.y += (v.y - 1.0) * 0.32
							else:
								v.y += 0.14
					p[n] = v
		l[id] = c
	return super(l)
