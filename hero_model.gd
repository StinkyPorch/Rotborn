class_name HeroModel
extends Node3D
## A hero's 3D model with its weapon and animations, built from one of the LOOKS below.
## Used by the player and by the hero picker's preview.
##
## Most looks are Quaternius Universal Base Characters (realistic proportions, CC0) wearing
## Modular Character Outfits, animated with the Universal Animation Library (27 clips in
## models/heroes/hero_anims.res). "kaykit_rogue" is the old cartoony model, kept to compare.
##
## Animation: an AnimationTree with a locomotion state (idle, run, jump, slide, dead) and two
## upper-body one-shots on top (attack, ability), so a hero can swing while running.

const DIR := "res://models/heroes/"
const HEIGHT := 1.85   # meters, a normal adult (the old figure was 2.2 m and chunky)

## Model options shown in the hero picker. body + outfit + hair are glTF files in DIR.
const LOOKS := {
	"ranger_m": {"name": "Ranger (male)", "body": "Superhero_Male", "outfit": "Male_Ranger", "hair": []},
	"ranger_f": {"name": "Ranger (female)", "body": "Superhero_Female", "outfit": "Female_Ranger", "hair": []},
	"peasant_m": {"name": "Militia (male)", "body": "Superhero_Male", "outfit": "Male_Peasant", "hair": ["Hair_SimpleParted", "Hair_Beard"]},
	"peasant_f": {"name": "Militia (female)", "body": "Superhero_Female", "outfit": "Female_Peasant", "hair": ["Hair_Buns"]},
	"hero_m": {"name": "Bodysuit (male)", "body": "Superhero_Male", "outfit": "", "hair": ["Hair_Buzzed"]},
	"hero_f": {"name": "Bodysuit (female)", "body": "Superhero_Female", "outfit": "", "hair": ["Hair_Long"]},
	# Emily's look: the dress outfit dyed lilac and plum, long hair, a pointed hat with a
	# glowing star on the tip, a starry robe and a star wand (built in code, see _add_hat,
	# _add_robe and WEAPONS)
	"starweaver": {"name": "Starweaver", "body": "Superhero_Female", "outfit": "Female_Peasant", "hair": ["Hair_Long"],
		"tint": Color(0.78, 0.6, 1.0), "hat": Color(0.32, 0.16, 0.5),
		"robe": {"top": Color(0.4, 0.2, 0.62), "bottom": Color(0.07, 0.06, 0.2),
			"trim": Color(1.0, 0.78, 0.35), "star": Color(1.0, 0.86, 0.62)}},
	# (2026-12-22) The seven heroes' own models, made in Blender (../blender/bl_heroes.py): head,
	# clothes and gear in one file. "whole": they replace the body's meshes instead of going on top
	# (the bare body used to poke through the clothes). Skeleton and clips are still the body's.
	"delver": {"name": "Delver", "body": "Superhero_Male", "outfit": "forged/delver", "hair": [], "whole": true},
	"huntress": {"name": "Huntress", "body": "Superhero_Female", "outfit": "rot/Huntress", "hair": [], "whole": true},
	"sellsword": {"name": "Sellsword", "body": "Superhero_Male", "outfit": "rot/Sellsword", "hair": [], "whole": true},
	"witch": {"name": "Spore Witch", "body": "Superhero_Female", "outfit": "rot/Witch", "hair": [], "whole": true},
	"bulwark": {"name": "Bulwark", "body": "Superhero_Male", "outfit": "rot/Bulwark", "hair": [], "whole": true},
	"emily": {"name": "Starcap", "body": "Superhero_Female", "outfit": "rot/Emily", "hair": ["Hair_Long"], "whole": true,
		"hat": Color(0.32, 0.16, 0.5),
		"robe": {"top": Color(0.4, 0.2, 0.62), "bottom": Color(0.07, 0.06, 0.2),
			"trim": Color(1.0, 0.78, 0.35), "star": Color(1.0, 0.86, 0.62)}},
	"reaper": {"name": "Reaper", "body": "Superhero_Female", "outfit": "rot/Reaper", "hair": [], "whole": true},
	"mannequin": {"name": "Faceless mannequin", "body": "Mannequin_F", "outfit": "", "hair": []},
	"kaykit_rogue": {"name": "KayKit rogue (old, cartoony)", "body": "", "outfit": "", "hair": []},
}
const LOOK_ORDER := ["ranger_m", "ranger_f", "peasant_m", "peasant_f", "hero_m", "hero_f", "starweaver", "mannequin", "kaykit_rogue"]

## Weapons: model file, length in meters, grip point along the model's Y axis, hand.
## The grip frame is worked out from the hand bones (index and pinky knuckles), so the
## handle runs through the fist. If a weapon sits wrong in game, tweak "grip" or "roll" here.
const SHIELD_OFF := 0.07   # metres, so the fist stays behind it
const WEAPONS := {
	"bow": [{"file": "Crossbow", "grip": 0.0, "hand": "r", "roll": PI}],   # (no "len": made in its real size)
	"knives": [{"file": "Dagger", "len": 0.42, "grip": -0.1, "hand": "r", "roll": PI}],
	"cleave": [{"file": "Claymore", "len": 1.45, "grip": 0.85, "hand": "r", "roll": 0.0}],
	"orbs": [],
	"stars": [{"proc": "wand", "len": 0.62, "grip": 0.12, "hand": "r", "roll": 0.0, "tilt": 0.7, "aims": true}],   # tilt: laid along the fingers, not straight across the fist
	"slam": [{"file": "Hammer_Double", "len": 1.15, "grip": -1.0, "hand": "r", "roll": 0.0},
		{"file": "Shield_Round", "len": 0.75, "grip": 0.0, "hand": "l", "roll": 0.0, "shield": true}],
	"spin": [{"file": "Scythe", "len": 1.9, "grip": -0.6, "hand": "r", "roll": 0.0}],
}

## Clip per weapon for the attack one-shot, and per ability
const ATTACK_ANIM := {"bow": "Pistol_Shoot", "knives": "OverhandThrow", "cleave": "Sword_Regular_A",
	"orbs": "Spell_Simple_Shoot", "slam": "Sword_Attack", "spin": "Sword_Regular_B", "stars": "Spell_Simple_Shoot"}
const ABILITY_ANIM := {"bow": "Spell_Simple_Shoot", "knives": "Slide_Start", "cleave": "Sword_Regular_B",
	"orbs": "Spell_Simple_Shoot", "slam": "Shield_OneShot", "spin": "Spell_Simple_Shoot", "stars": "Spell_Simple_Shoot"}

const UAL := {"idle": "Idle", "run": "Jog_Fwd", "jump": "Jump", "slide": "Slide", "dead": "Death01"}
## Poses of the Shift and Ctrl moves (hero_moves.gd ANIMS): [clip, speed]
const MOVE_POSES := {"roll": ["Roll", 2.8], "step": ["Sprint", 1.6], "charge": ["Sprint", 1.7], "mist": ["Sprint", 0.8],
	"hook": ["Jump", 1.0], "leap": ["Jump", 1.6], "vault": ["Jump", 1.6], "float": ["Jump", 0.5]}
## The stance a hero takes with their weapon (others: Idle), and swings that take turns
const STANCES := {"cleave": "Sword_Idle", "slam": "Idle_Shield"}
const SWINGS := {"cleave": ["Sword_Regular_A", "Sword_Regular_B"]}
## Where in its clip a swing starts (seconds): the blow lands at once, so the slow lift before it is
## left out (2026-12-26: the sword came round a moment after the enemies were hit)
const LEAD := {"Sword_Regular_A": 0.11, "Sword_Regular_B": 0.14, "Sword_Attack": 0.22}
const KAYKIT := {"idle": "Idle", "run": "Running_A", "jump": "Jump_Idle", "slide": "Dodge_Forward", "dead": "Death_A"}

static var _scenes: Dictionary = {}
static var _lib: AnimationLibrary
static var _mannequin_mats: Array = []

var look_id := "ranger_m"
var weapon := "bow"
var shield_hand := Basis()       # the shield hand's own frame: X to the knuckles, Z out of its back (hero_heavy.gd)
var held := {"l": [], "r": []}   # points along what is in each hand, in the hand bone's space
var skeleton: Skeleton3D
var player: AnimationPlayer
var tree: AnimationTree
var names: Dictionary = UAL
var _state := ""
var _attack_ts: AnimationNodeTimeScale
var _root: Node3D
var _custom_map: Dictionary = {}   # different clips for idle/run/... (the Sporebound enemy)
var _custom_attack := ""
var _outfit_meshes: Array = []
var _hair_meshes: Array = []
## A hero's own hat (Emily's), worn whatever the look; set before setup(). Alpha 0 = none.
var hat_color := Color(0, 0, 0, 0)
## A hero's signature gear (heroes.gd "gear"), worn whatever the look; set before setup().
## So every hero reads at a glance: a cape, shoulder plates, horns... in the hero's colour.
var gear: Dictionary = {}

const GROWTH := preload("res://hero_growth.gd")
static func _scene(file: String) -> PackedScene:
	var path := DIR + file + ".glb"
	if not _scenes.has(path):
		_scenes[path] = load(path) if ResourceLoader.exists(path) else null
	return _scenes[path]

static func look_name(id: String) -> String:
	return LOOKS.get(id, LOOKS["ranger_m"])["name"]

## Builds the model. Returns false if the files are missing (the caller can fall back).
func setup(p_look: String, p_weapon: String, p_map: Dictionary = {}, p_attack: String = "") -> bool:
	look_id = p_look if LOOKS.has(p_look) else "ranger_m"
	weapon = p_weapon
	_custom_map = p_map
	_custom_attack = p_attack
	if look_id == "kaykit_rogue":
		return _setup_kaykit()
	var L: Dictionary = LOOKS[look_id]
	var ps := _scene(L["body"])
	if ps == null:
		return false
	_root = ps.instantiate()
	add_child(_root)
	skeleton = _root.find_children("*", "Skeleton3D", true, false)[0]
	if L.get("whole", false) and (GROWTH.forged(look_id) or _scene(L["outfit"]) != null):   # (models/heroes/rot is not in the shipped game: the bare body stayed in under the clothes)
		for mi in skeleton.find_children("*", "MeshInstance3D", true, false):
			mi.get_parent().remove_child(mi)
			mi.free()
	# outfit and hair: move their skinned meshes onto our skeleton (skins bind by bone name)
	var outfit: String = "forged/" + look_id if GROWTH.forged(look_id) else L["outfit"]
	var extra: Array = [] if GROWTH.forged(look_id) else L["hair"].duplicate()
	if outfit != "":
		extra.push_front(outfit)
	for f in extra:
		var eps := _scene(f)
		if eps == null:
			continue
		var e: Node = eps.instantiate()
		for mi in e.find_children("*", "MeshInstance3D", true, false):
			if f == outfit:
				_outfit_meshes.append(mi)
			elif f in L["hair"]:
				_hair_meshes.append(mi)
			mi.owner = null
			mi.get_parent().remove_child(mi)
			skeleton.add_child(mi)
			mi.skeleton = NodePath("..")
		e.free()
	if look_id == "mannequin":
		_tint_mannequin()
	if L.has("tint"):
		_tint_outfit(L["tint"], L["outfit"])
	if L.has("robe") and not GROWTH.forged(look_id):
		_add_robe(L["robe"])
	_fit_and_face(HEIGHT * (GROWTH.height(look_id) if _custom_map.is_empty() else 1.0))
	var hat: Color = hat_color if hat_color.a > 0.0 else L.get("hat", hat_color)
	if hat.a > 0.0 and not GROWTH.forged(look_id):   # (theirs is sculpted)
		_add_hat(hat)
	_add_gear(gear, L)
	_build_anim(_ual_lib(), UAL if _custom_map.is_empty() else _custom_map)
	if _custom_map.is_empty():
		GROWTH.dress(self)
		LIFE.give(self)
	CharLight.mark(self)
	return true

func _setup_kaykit() -> bool:
	var path := "res://models/kaykit/Rogue_Hooded.glb"
	if not ResourceLoader.exists(path):
		return false
	_root = load(path).instantiate()
	add_child(_root)
	skeleton = _root.find_children("*", "Skeleton3D", true, false)[0]
	for mi in _root.find_children("*", "MeshInstance3D", true, false):
		if not mi.name.begins_with("Rogue_"):
			mi.visible = mi.name == "1H_Crossbow"
	_fit_and_face(2.0)   # no hat here: the cartoon head would swallow it
	var ap: AnimationPlayer = _root.find_children("*", "AnimationPlayer", true, false)[0]
	var lib := ap.get_animation_library("")
	for a in ["Idle", "Running_A", "Jump_Idle"]:
		if lib.has_animation(a):
			lib.get_animation(a).loop_mode = Animation.LOOP_LINEAR
	ap.active = false
	_build_anim(lib, KAYKIT, ap)
	return true

static func _ual_lib() -> AnimationLibrary:
	if _lib == null:
		_lib = load(DIR + "hero_anims.res")
		for a in ["Idle", "Jog_Fwd", "Sprint", "Jump", "Slide", "Walk", "Sword_Idle", "Idle_Shield", "Zombie_Walk_Fwd", "Zombie_Idle"]:
			if _lib.has_animation(a):
				_lib.get_animation(a).loop_mode = Animation.LOOP_LINEAR
	return _lib

func _tint_mannequin() -> void:
	if _mannequin_mats.is_empty():
		var a := StandardMaterial3D.new()
		a.albedo_color = Color(0.22, 0.24, 0.28)
		a.roughness = 0.45
		a.metallic = 0.3
		var b := StandardMaterial3D.new()
		b.albedo_color = Color(0.2, 0.9, 0.85)
		b.emission_enabled = true
		b.emission = Color(0.2, 0.9, 0.85)
		b.emission_energy_multiplier = 1.2
		_mannequin_mats = [a, b]
	for mi in skeleton.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var m: Material = mi.mesh.surface_get_material(i)
			var joints := m != null and "Joint" in m.resource_name
			mi.set_surface_override_material(i, _mannequin_mats[1] if joints else _mannequin_mats[0])

## Scale to HEIGHT and turn the model so it faces +Z (the direction player.gd moves "forward")
const FOOT_LIFT := 0.05   # (2026-12-21) the idle pose puts the feet ~3 cm under the floor and the soles lower: boots sank in
func _fit_and_face(height: float = HEIGHT) -> void:
	var head := _bone_pos(["Head", "head"])
	var toe := _bone_pos(["ball_l", "toes.l", "toe.l"])
	var foot := _bone_pos(["foot_l", "foot.l"])
	var top := head.y + 0.12 * absf(head.y) if head != Vector3.INF else 0.0
	if top <= 0.01:   # no head bone: use the mesh bounds
		var aabb := AABB()
		var first := true
		for mi in _root.find_children("*", "MeshInstance3D", true, false):
			if not mi.visible:
				continue
			var b: AABB = (_root.global_transform.affine_inverse() * mi.global_transform) * mi.get_aabb() if is_inside_tree() else mi.get_aabb()
			aabb = b if first else aabb.merge(b)
			first = false
		top = aabb.end.y
	if top > 0.01:
		_root.scale = Vector3.ONE * (height / top)
	if toe != Vector3.INF and foot != Vector3.INF:
		var fwd := toe - foot
		fwd.y = 0.0
		if fwd.length() > 0.0001:
			_root.rotation.y = atan2(fwd.x, fwd.z) * -1.0   # turn toes onto +Z
	_root.position.y += FOOT_LIFT

## A bone's rest position in the model root's space (before our scaling), or INF
func _bone_pos(candidates: Array) -> Vector3:
	for n in candidates:
		var i := skeleton.find_bone(n)
		if i >= 0:
			var xf := _to_root(skeleton) * skeleton.get_bone_global_rest(i)
			return xf.origin
	return Vector3.INF

func _to_root(n: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var cur: Node = n
	while cur != _root and cur != null:
		xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf

# ---------------- Animation ----------------
func _build_anim(lib: AnimationLibrary, map: Dictionary, existing: AnimationPlayer = null) -> void:
	names = map
	if existing != null:
		player = existing
	else:
		player = AnimationPlayer.new()
		player.name = "HeroAnim"
		_root.add_child(player)
		player.add_animation_library("", lib)
	tree = AnimationTree.new()
	_root.add_child(tree)
	tree.anim_player = tree.get_path_to(player)
	tree.root_node = tree.get_path_to(_root)
	tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE
	var bt := AnimationNodeBlendTree.new()
	var loco := AnimationNodeTransition.new()
	loco.xfade_time = 0.24
	loco.xfade_curve = _ease()
	var states := ["idle", "run", "jump", "slide", "dead"]
	if map == UAL:
		states.append_array(MOVE_POSES.keys())
	_states = states
	for i in states.size():
		loco.add_input(states[i])
		var an := AnimationNodeAnimation.new()
		if map == UAL and states[i] == "dead":   # (falls quicker than the clip, and plays it back to get up)
			an.animation = map["dead"]
			bt.add_node("dead_clip", an)
			bt.add_node("dead", AnimationNodeTimeScale.new())
			bt.connect_node("dead", 0, "dead_clip")
			_gets_up = true
			continue
		if MOVE_POSES.has(states[i]):
			an.animation = MOVE_POSES[states[i]][0]
			bt.add_node(states[i] + "_clip", an, Vector2(-200, i * 120))
			bt.add_node(states[i], AnimationNodeTimeScale.new(), Vector2(0, i * 120))
			bt.connect_node(states[i], 0, states[i] + "_clip")
			continue
		if map == UAL and states[i] == "run":   # jog into sprint with the speed (hero_motion.gd)
			_paced_run(bt)
			continue
		an.animation = map[states[i]]
		if map == UAL and states[i] == "idle" and STANCES.has(weapon):
			an.animation = STANCES[weapon]
			player.get_animation(STANCES[weapon]).loop_mode = Animation.LOOP_LINEAR
		bt.add_node(states[i], an, Vector2(0, i * 120))
	bt.add_node("loco", loco, Vector2(300, 200))
	for i in states.size():
		bt.connect_node("loco", i, states[i])
	# upper-body one-shots
	var filter := _upper_body_paths()
	var atk := AnimationNodeAnimation.new()
	atk.animation = ATTACK_ANIM.get(weapon, "Spell_Simple_Shoot") if map != KAYKIT else "1H_Ranged_Shoot"
	if _custom_attack != "":
		atk.animation = _custom_attack
	bt.add_node("atk_anim", atk, Vector2(300, 500))
	_attack_ts = AnimationNodeTimeScale.new()
	bt.add_node("atk_speed", _attack_ts, Vector2(450, 500))
	bt.add_node("atk_from", AnimationNodeTimeSeek.new(), Vector2(380, 500))
	bt.connect_node("atk_from", 0, "atk_anim")
	bt.connect_node("atk_speed", 0, "atk_from")
	var shot := AnimationNodeOneShot.new()
	shot.fadein_time = 0.06
	shot.fadeout_time = 0.28
	shot.fadeout_curve = _ease()
	shot.filter_enabled = true
	for p in filter:
		shot.set_filter_path(p, true)
	bt.add_node("attack", shot, Vector2(600, 300))
	bt.connect_node("attack", 0, "loco")
	bt.connect_node("attack", 1, "atk_speed")
	var ab := AnimationNodeAnimation.new()
	ab.animation = ABILITY_ANIM.get(weapon, "Spell_Simple_Shoot") if map != KAYKIT else "1H_Ranged_Shoot"
	bt.add_node("ab_anim", ab, Vector2(600, 600))
	var shot2 := AnimationNodeOneShot.new()
	shot2.fadein_time = 0.08
	shot2.fadeout_time = 0.3
	shot2.fadeout_curve = _ease()
	shot2.filter_enabled = true
	for p in filter:
		shot2.set_filter_path(p, true)
	bt.add_node("ability", shot2, Vector2(850, 300))
	bt.connect_node("ability", 0, "attack")
	bt.connect_node("ability", 1, "ab_anim")
	bt.connect_node("output", 0, "ability")
	tree.tree_root = bt
	tree.active = true
	for s in states:
		if MOVE_POSES.has(s):
			tree.set("parameters/%s/scale" % s, MOVE_POSES[s][1])
	set_state("idle")
	if map == UAL:
		motion = MOTION.new()
		if motion.setup(self, skeleton):
			skeleton.add_child(motion)
		else:
			motion.free()
			motion = null
	if motion != null:   # (the bones move every frame: smoothed between ticks as well, what the hands hold trailed behind them)
		skeleton.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_attach_weapons()

const LIFE := preload("res://hero_life.gd")
var life = null              # stance, habits, swings, cloth (null: enemies)
const MOTION := preload("res://hero_motion.gd")
var motion = null            # leans, turning legs, landings, the crossbow (null: enemies)
var paced := false
var jog_len := 1.0
var sprint_len := 1.0
var _swing_n := 0
func _paced_run(bt: AnimationNodeBlendTree) -> void:
	paced = true
	jog_len = player.get_animation("Jog_Fwd").length
	sprint_len = player.get_animation("Sprint").length
	for c in [["run_jog", "Jog_Fwd"], ["run_sprint", "Sprint"]]:
		var an := AnimationNodeAnimation.new()
		an.animation = c[1]
		bt.add_node(c[0] + "_clip", an)
		bt.add_node(c[0], AnimationNodeTimeScale.new())
		bt.connect_node(c[0], 0, c[0] + "_clip")
	var mix := AnimationNodeBlend2.new()
	mix.sync = true   # (both keep time, so the feet match)
	bt.add_node("run", mix)
	bt.connect_node("run", 0, "run_jog")
	bt.connect_node("run", 1, "run_sprint")

static var _curve: Curve
static func _ease() -> Curve:   # slow in, slow out
	if _curve == null:
		_curve = Curve.new()
		_curve.add_point(Vector2(0, 0), 0, 0)
		_curve.add_point(Vector2(1, 1), 0, 0)
	return _curve

## Spine and everything above it, as animation track paths
func _upper_body_paths() -> Array:
	var out: Array = []
	var start := -1
	for i in skeleton.get_bone_count():
		var n := skeleton.get_bone_name(i).to_lower()
		if n.begins_with("spine") or n == "chest":
			start = i
			break
	if start < 0:
		return out
	var base := String(_root.get_path_to(skeleton))
	var stack := [start]
	while not stack.is_empty():
		var b: int = stack.pop_back()
		out.append(NodePath("%s:%s" % [base, skeleton.get_bone_name(b)]))
		for c in skeleton.get_bone_children(b):
			stack.append(c)
	return out

## locomotion: idle, run, jump, slide, dead, and the moves' poses
var _states: Array = []
var _lean_tw: Tween
const FALL_SPEED := 1.9        # how much faster than its clip a hero goes down...
const RISE_SPEED := 4.4        # ...and gets up again
const RISE_MS := 470
var _gets_up := false
const STILL := 3               # ticks
var _still_at := 0             # standing still since then (tick)
var _rise_end := 0             # getting up until then (ms), 0 = not
func set_state(s: String) -> void:
	if not s in _states:   # (a model without the moves' poses)
		s = "jump" if MOVE_POSES.has(s) else ("idle" if not _states.is_empty() else s)
	if _gets_up and _state == "dead" and tree != null:   # (told every tick by player.gd)
		var now := Time.get_ticks_msec()
		if s == "dead":
			if _rise_end > 0:
				_rise_end = 0
				tree.set("parameters/dead/scale", FALL_SPEED)
			return
		if s == "idle" or s == "run":
			if _rise_end == 0:
				_rise_end = now + RISE_MS
				tree.set("parameters/dead/scale", -RISE_SPEED)
			if now < _rise_end:
				return
		_rise_end = 0
	if s == "idle" and _state == "run" and motion != null and motion.host != null:   # (turning right round, the speed goes through nothing: that isn't standing still)
		var at := Engine.get_physics_frames()
		if _still_at == 0:
			_still_at = at
		if at - _still_at < STILL:
			return
	_still_at = 0
	if s == _state or tree == null:
		return
	if s == "dead" and _gets_up:
		tree.set("parameters/dead/scale", FALL_SPEED)
	_lean(s)
	_state = s
	tree.set("parameters/loco/transition_request", s)

## Worn by another enemy from now on (enemy_skins.gd give_back)
var _used := false
func reuse() -> void:
	if _lean_tw != null:
		_lean_tw.kill()
		_lean_tw = null
	_used = true
	_state = ""
	if tree != null:
		tree.set("parameters/attack/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_ABORT)
		tree.set("parameters/atk_speed/scale", 1.0)

## Straight into a state, no fading over from the last one (a reused body was lying dead)
func snap_state(s: String) -> void:
	set_state(s)
	if _used and tree != null:
		tree.advance(0.0)
		tree.advance(0.3)

## Scythe vault: a flip, turning about the hips. Charges lean into it. The rest: upright.
func _lean(s: String) -> void:
	var to := {"vault": TAU, "charge": 0.35, "mist": 0.3, "hook": 0.7, "float": 0.12}.get(s, 0.0) as float
	if _lean_tw != null:
		_lean_tw.kill()
		_lean_tw = null
	elif to == 0.0:
		return
	var from := wrapf(rotation.x, -PI, PI)
	_lean_tw = create_tween()
	_lean_tw.tween_method(func(a: float):
		rotation.x = a
		position = Vector3(0, 1.0, 0) - Vector3(0, cos(a), sin(a)), from, to, 0.55 if s == "vault" else 0.12)
	if to == 0.0:
		_lean_tw.tween_callback(func(): _lean_tw = null)

## See-through by this much (0 = solid): Spore Witch's Mist step
func fade(k: float) -> void:
	for mi in find_children("*", "GeometryInstance3D", true, false):
		mi.transparency = k

# ---- Where shots leave from (2026-12-22) ----
const ARM_AIM := preload("res://arm_aim.gd")
var arm = null               # points the weapon arm at the target (weapons with "aims")
var _tip: Node3D             # the wand's star
var _tip_light: OmniLight3D

## The tip of the weapon in the world, INF if this one has none
func muzzle_pos() -> Vector3:
	return _tip.global_position if _tip != null and _tip.is_inside_tree() else Vector3.INF

## A bolt leaves the wand: it flicks, and the star on it flares
func cast_flick(at: Vector3) -> void:
	if arm != null:
		arm.aim_at(at)
		arm.flick()
	flare(1.0)

func flare(k: float) -> void:
	if _tip == null or DisplayServer.get_name() == "headless":
		return
	if _tip_light == null:
		_tip_light = OmniLight3D.new()
		_tip_light.omni_range = 2.5
		_tip_light.light_color = Color(1.0, 0.75, 0.95)
		_tip_light.shadow_enabled = false
		_tip.add_child(_tip_light)
	var tw := _tip.create_tween().set_parallel(true)
	tw.tween_property(_tip_light, "light_energy", 0.0, 0.25).from(1.2 * k)
	var star := _tip.get_parent().get_node_or_null("Star")
	if star != null:
		tw.tween_property(star, "scale", Vector3.ONE, 0.25).from(Vector3.ONE * (1.0 + 1.4 * k))

## What the bow or the knives are aimed at (world)
func aim_at(at: Vector3) -> void:
	if motion != null:
		motion.aim_at(at)

## Plays the attack swing on the upper body, sped up to fit `period` seconds if needed
func attack(period: float = 1.0) -> void:
	if tree == null:
		return
	if motion != null:
		motion.shot(period)
		if life != null:
			life.swing()
		if weapon in ["bow", "knives"]:   # (hero_motion.gd)
			return
		if life != null and life.blows != null and weapon in ["cleave", "slam", "spin"]:   # (hero_blows.gd)
			if weapon == "spin":
				motion.whirl(period)
			else:
				life.blows.blow()
			return
		if weapon == "spin":
			motion.whirl(period)
		if SWINGS.has(weapon):
			_swing_n += 1
			(tree.tree_root as AnimationNodeBlendTree).get_node("atk_anim").animation = SWINGS[weapon][_swing_n % SWINGS[weapon].size()]
	var anim_name: String = (tree.tree_root as AnimationNodeBlendTree).get_node("atk_anim").animation
	var len := 0.6
	if player.has_animation(anim_name):
		len = player.get_animation(anim_name).length
	tree.set("parameters/atk_speed/scale", clampf(len / maxf(period * 0.9, 0.05), 1.0, 4.0))
	if motion != null and LEAD.has(anim_name):
		tree.set("parameters/atk_from/seek_request", LEAD[anim_name])
	tree.set("parameters/attack/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)

func ability() -> void:
	if arm != null:   # Emily: the wand goes up to the sky
		arm.raise_up(0.9)
		flare(1.8)
		return
	if life != null and life.blows != null and weapon in ["orbs", "cleave"]:   # (Bloom, Whirlwind: hero_blows.gd)
		if weapon == "orbs":
			life.blows.bloom()
		return
	if weapon == "knives":   # Shadow dash: her own run, leaning into it (the clip folded her in half, face to the ground)
		if motion != null:
			motion.rock(motion._facing(), 0.45)
		return
	if weapon == "bow" and motion != null:   # Volley: up with the crossbow, and the kick of a shot
		motion.shot(0.62)
		return
	if tree != null:
		tree.set("parameters/ability/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)

# ---------------- Signature gear (2026-12-20) ----------------
# Built in code from simple shapes on the skeleton's bones, like Emily's hat. Keys in a hero's
# "gear" (all optional): tint (dyes the outfit), cape, pauldrons, horns, headband, cap (a
# mushroom cap with glowing spots), glow (a soft light in the hero's colour at the chest).

## A frame on a bone, in metres: +Y up, +Z towards the hero's back, +X to one side.
func _bone_frame(bone: String) -> Node3D:
	var bi := skeleton.find_bone(bone)
	if bi < 0:
		return null
	var att := BoneAttachment3D.new()
	att.bone_name = bone
	skeleton.add_child(att)
	var to_m := (_to_root(skeleton).basis.get_scale().x) * _root.scale.x
	var sk := _to_root(skeleton).basis.orthonormalized().inverse()
	var toe := _bone_pos(["ball_l", "toes.l", "toe.l"])
	var foot := _bone_pos(["foot_l", "foot.l"])
	var face := Vector3(0, 0, 1)
	if toe != Vector3.INF and foot != Vector3.INF and Vector2(toe.x - foot.x, toe.z - foot.z).length() > 0.0001:
		face = Vector3(toe.x - foot.x, 0, toe.z - foot.z).normalized()
	var rb := skeleton.get_bone_global_rest(bi).basis.orthonormalized().inverse()
	var up := (rb * (sk * Vector3.UP)).normalized()
	var back := (rb * (sk * -face)).normalized()
	var x := up.cross(back).normalized()
	var f := Node3D.new()
	f.transform = Transform3D(Basis(x, up, x.cross(up).normalized()).scaled(Vector3.ONE / maxf(to_m, 0.0001)), Vector3.ZERO)
	att.add_child(f)
	return f

func _gear_part(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	if mesh is PrimitiveMesh:   # on the mesh itself: the hero outline (player.gd apply_outline) reads surface materials
		(mesh as PrimitiveMesh).material = mat
	else:
		mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi

func _add_gear(g: Dictionary, L: Dictionary) -> void:
	if g.is_empty():
		return
	if g.has("tint") and not L.has("tint") and not _outfit_meshes.is_empty():
		_tint_outfit(g["tint"], "")
	if g.has("cape"):
		_add_cape(g["cape"], g.get("cape_trim", Color(0, 0, 0, 0)))
	if g.has("pauldrons"):
		_add_pauldrons(g["pauldrons"])
	if g.has("horns"):
		_add_horns(g["horns"])
	if g.has("headband"):
		_add_headband(g["headband"])
	if g.has("cap"):
		_add_cap(g["cap"])
	if g.has("glow"):
		var f := _bone_frame("spine_03")
		if f != null:
			var l := OmniLight3D.new()
			l.light_color = g["glow"]
			l.light_energy = 0.6
			l.omni_range = 2.2
			l.shadow_enabled = false
			l.position = Vector3(0, 0.05, -0.25)
			f.add_child(l)

## A cape from the shoulders to the knees (2026-12-20 rebuild). It used to be three stiff boxes
## on the model's root at the chest's resting place: nothing moved it with the body, so it
## floated, cut through the back when running, and on models that face the other way it hung
## on the chest. Now it's cloth skinned to the skeleton, like Emily's robe: fitted to this
## model's own back (sampled from its mesh in the rest pose, a little off it), flaring out
## below the hips, following the spine above and the thighs a little below. Trim on the hem.
## Works out which way the model faces and how tall it is, so it fits every look.
const CAPE_ARC := 1.45       # half the angle round the back it covers (radians, ~83 degrees)
const CAPE_RINGS := 22
const CAPE_SIDES := 18
const CAPE_GAP := 0.035      # off the body (in a 1.75 m hero's metres)
const CAPE_FLARE := 0.3      # wider per metre below the hips
const CAPE_LEG := 0.4        # how much of a thigh's swing the cape follows
const CAPE_BONES := ["pelvis", "spine_01", "spine_02", "spine_03", "thigh_l", "thigh_r"]
static var _cape_mesh: Dictionary = {}   # look id + colours -> ArrayMesh

func _add_cape(col: Color, trim: Color) -> void:
	for n in CAPE_BONES:
		if skeleton.find_bone(n) < 0:
			return   # not the Universal skeleton: no cape
	var key := "%s|%s|%s" % [look_id, col.to_html(), trim.to_html()]
	if not _cape_mesh.has(key):
		_cape_mesh[key] = _build_cape_mesh(col, trim)
	if _cape_mesh[key] == null:
		return
	var mi := MeshInstance3D.new()
	mi.name = "Cape"
	mi.mesh = _cape_mesh[key]
	skeleton.add_child(mi)
	mi.skeleton = NodePath("..")
	mi.skin = skeleton.create_skin_from_rest_transforms()
	var cloth := StandardMaterial3D.new()
	cloth.vertex_color_use_as_albedo = true   # (the hem trim is in the vertex colours)
	cloth.cull_mode = BaseMaterial3D.CULL_DISABLED
	cloth.roughness = 0.85
	cloth.rim_enabled = true
	cloth.rim = 0.2
	mi.material_override = cloth

## A bone's rest position in the skeleton's own space
func _rest(bone: String) -> Vector3:
	return skeleton.get_bone_global_rest(skeleton.find_bone(bone)).origin

func _build_cape_mesh(col: Color, trim: Color) -> ArrayMesh:
	# the body's frame in skeleton space: up, which way it faces, how tall it is
	var up := Vector3.UP
	var hips := _rest("pelvis")
	var chest := _rest("spine_03")
	var face := Vector3(0, 0, 1)
	for pair in [["ball_l", "foot_l"], ["ball_r", "foot_r"]]:
		if skeleton.find_bone(pair[0]) >= 0 and skeleton.find_bone(pair[1]) >= 0:
			var d := _rest(pair[0]) - _rest(pair[1])
			d.y = 0.0
			if d.length() > 0.0001:
				face = d.normalized()
				break
	var back := -face
	var right := up.cross(back).normalized()   # (either side: the arc is symmetric)
	var head_i := skeleton.find_bone("Head")
	var top_y := chest.y + (chest.y - hips.y) * 0.45   # about the base of the neck
	if head_i >= 0:
		top_y = lerpf(chest.y, _rest("Head").y, 0.55)
	var knee_y := hips.y * 0.5
	if skeleton.find_bone("calf_l") >= 0:
		knee_y = _rest("calf_l").y
	var unit := maxf(top_y - knee_y, 0.01) / 0.95   # (a 1.75 m hero: neck 1.43 to knee 0.48)
	var hem_y := knee_y - 0.06 * unit
	var axis := Vector2((hips.x + chest.x) * 0.5, (hips.z + chest.z) * 0.5)
	var R := CAPE_RINGS
	var S := CAPE_SIDES
	var dy := (top_y - hem_y) / float(R - 1)
	# 1. how far the body reaches out behind, at each height and angle round the back
	var rad := PackedFloat32Array()
	rad.resize(R * S)
	rad.fill(-1.0)
	var arm_cut := 0.24 * unit
	for mi in skeleton.find_children("*", "MeshInstance3D", true, false):
		if mi in _hair_meshes or mi.mesh == null or mi.name == "Cape" or mi.name == "Robe":
			continue
		var xf := _to_skel(mi)
		for si in mi.mesh.get_surface_count():
			var verts: PackedVector3Array = mi.mesh.surface_get_arrays(si)[Mesh.ARRAY_VERTEX]
			for v0 in verts:
				var v: Vector3 = xf * v0
				if v.y > top_y + dy or v.y < hem_y - dy:
					continue
				var off := Vector3(v.x - axis.x, 0, v.z - axis.y)
				var bk := off.dot(back)
				var sd := off.dot(right)
				if absf(sd) > arm_cut:
					continue   # the arms (the rest pose is a T)
				var ang := atan2(sd, bk)
				if absf(ang) > CAPE_ARC + 0.2:
					continue
				var ring := clampi(roundi((top_y - v.y) / dy), 0, R - 1)
				var side := clampi(roundi((ang / CAPE_ARC * 0.5 + 0.5) * (S - 1)), 0, S - 1)
				var k := ring * S + side
				rad[k] = maxf(rad[k], Vector2(off.x, off.z).length())
	# 2. fill holes, stand it off the body, flare it below the hips, smooth (never inward)
	for i in R:
		for j in S:
			if rad[i * S + j] >= 0.0:
				continue
			var best := -1.0
			for step in range(1, S):
				for jj in [j - step, j + step]:
					if jj >= 0 and jj < S and rad[i * S + jj] >= 0.0:
						best = maxf(best, rad[i * S + jj])
				if best >= 0.0:
					break
			if best < 0.0 and i > 0:
				best = rad[(i - 1) * S + j]
			rad[i * S + j] = best if best >= 0.0 else 0.15 * unit
	var hip_i := clampi(roundi((top_y - hips.y) / dy), 0, R - 1)
	for i in R:
		for j in S:
			rad[i * S + j] += CAPE_GAP * unit + (0.03 * unit if i > hip_i else 0.0)
	var fit := rad.duplicate()
	for p in 3:   # blur along the arc and down
		var o := rad.duplicate()
		for i in R:
			for j in S:
				var c := rad[i * S + j] * 0.5 + (rad[i * S + mini(j + 1, S - 1)] + rad[i * S + maxi(j - 1, 0)]) * 0.25
				if i > 0 and i < R - 1:
					c = c * 0.6 + (rad[(i - 1) * S + j] + rad[(i + 1) * S + j]) * 0.2
				o[i * S + j] = c
		rad = o
	for k in rad.size():
		rad[k] = maxf(rad[k], fit[k])
	for i in range(hip_i + 1, R):   # hangs down and out from the hips instead of hugging the legs
		var drop := (i - hip_i) * dy
		for j in S:
			rad[i * S + j] = maxf(rad[i * S + j], rad[hip_i * S + j] + drop * CAPE_FLARE)
	# 3. the surface, the hem trim in the vertex colours, the bone weights
	var pos := PackedVector3Array()
	var cols := PackedColorArray()
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	var torso := []
	for n in ["pelvis", "spine_01", "spine_02", "spine_03"]:
		torso.append([skeleton.find_bone(n), _rest(n).y])
	var thigh_l := skeleton.find_bone("thigh_l")
	var thigh_r := skeleton.find_bone("thigh_r")
	var left_sign := signf(_rest("thigh_l").dot(right) - _rest("thigh_r").dot(right))
	var trim_h := 0.05 * unit
	for i in R:
		var y := top_y - i * dy
		var arc := CAPE_ARC * lerpf(1.08, 1.0, float(i) / (R - 1))   # wraps a little further round the shoulders
		for j in S:
			var ang := lerpf(-arc, arc, float(j) / (S - 1))
			var r := rad[i * S + j]
			var p3 := Vector3(axis.x, y, axis.y) + (back * cos(ang) + right * sin(ang)) * r
			pos.append(p3)
			cols.append(trim if trim.a > 0.0 and y - hem_y < trim_h else col.darkened(0.15 * float(i) / R))
			var w := {}
			if y >= hips.y:   # the spine, between the two nearest bones
				for k in torso.size() - 1:
					var lo: float = torso[k][1]
					var hi: float = torso[k + 1][1]
					if y <= hi or k == torso.size() - 2:
						var t := clampf((y - lo) / maxf(hi - lo, 0.0001), 0.0, 1.0)
						w[torso[k][0]] = 1.0 - t
						w[torso[k + 1][0]] = t
						break
			else:   # the hips, and a little of the thigh on that side (the middle splits)
				var leg := smoothstep(hips.y, hem_y, y) * CAPE_LEG
				var sx := sin(ang) * left_sign
				var lw := clampf(0.5 + sx * 0.8, 0.0, 1.0)
				w[torso[0][0]] = 1.0 - leg
				w[thigh_l] = w.get(thigh_l, 0.0) + leg * lw
				w[thigh_r] = w.get(thigh_r, 0.0) + leg * (1.0 - lw)
			var ids := w.keys()
			for n in 4:
				bones.append(ids[n] if n < ids.size() else 0)
				weights.append(w[ids[n]] if n < ids.size() else 0.0)
	var idx := PackedInt32Array()
	for i in R - 1:
		for j in S - 1:
			var a0 := i * S + j
			var b0 := a0 + S
			idx.append_array([a0, a0 + 1, b0, a0 + 1, b0 + 1, b0])
	var nrm := PackedVector3Array()
	nrm.resize(pos.size())
	for i in R:
		for j in S:
			var tu := pos[i * S + mini(j + 1, S - 1)] - pos[i * S + maxi(j - 1, 0)]
			var tv := pos[mini(i + 1, R - 1) * S + j] - pos[maxi(i - 1, 0) * S + j]
			var n := tv.cross(tu).normalized()
			var outward := Vector3(pos[i * S + j].x - axis.x, 0, pos[i * S + j].z - axis.y)
			nrm[i * S + j] = n if n.dot(outward) >= 0.0 else -n
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = pos
	arr[Mesh.ARRAY_NORMAL] = nrm
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_BONES] = bones
	arr[Mesh.ARRAY_WEIGHTS] = weights
	arr[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return mesh

## Round plates on both shoulders, with a glowing rim in the hero's colour
func _add_pauldrons(col: Color) -> void:
	var metal := Gfx.material(Color(0.55, 0.58, 0.64), false, 0.3, 0.35, 0.8)
	var rim := Gfx.material(col, true)
	for b in ["upperarm_l", "upperarm_r"]:
		var f := _bone_frame(b)
		if f == null:
			continue
		var s := SphereMesh.new()
		s.radius = 0.12
		s.height = 0.15
		s.is_hemisphere = true
		_gear_part(f, s, metal, Vector3(0, 0.05, 0))
		var r := TorusMesh.new()
		r.inner_radius = 0.105
		r.outer_radius = 0.13
		_gear_part(f, r, rim, Vector3(0, 0.05, 0))

## Two curved horns on the head
func _add_horns(col: Color) -> void:
	var f := _bone_frame("Head")
	if f == null:
		return
	var bone := Gfx.material(Color(0.12, 0.1, 0.12), false, 0.2, 0.5)
	var glow := Gfx.material(col, true)
	for sx in [-1.0, 1.0]:
		var base := _cone(0.045, 0.16)
		_gear_part(f, base, bone, Vector3(0.07 * sx, 0.2, 0.0), Vector3(0.35, 0, -0.55 * sx))
		var tip := _cone(0.025, 0.1)
		_gear_part(f, tip, glow, Vector3(0.14 * sx, 0.3, 0.05), Vector3(0.7, 0, -0.9 * sx))

## A cloth band round the head with two tails flying out behind
func _add_headband(col: Color) -> void:
	var f := _bone_frame("Head")
	if f == null:
		return
	var cloth := Gfx.material(col, true)   # (glows a little: it has to read at a distance)
	var band := TorusMesh.new()
	band.inner_radius = 0.13   # (sits on top of a hood too)
	band.outer_radius = 0.158
	_gear_part(f, band, cloth, Vector3(0, 0.12, 0.01), Vector3(0.12, 0, 0))
	for sx in [-1.0, 1.0]:
		var tail := BoxMesh.new()
		tail.size = Vector3(0.04, 0.22, 0.012)
		_gear_part(f, tail, cloth, Vector3(0.04 * sx, 0.0, 0.19), Vector3(-0.6, 0, 0.25 * sx))

## A mushroom cap worn as a hat, with glowing spots
func _add_cap(col: Color) -> void:
	var f := _bone_frame("Head")
	if f == null:
		return
	var cap := SphereMesh.new()
	cap.radius = 0.24
	cap.height = 0.2
	cap.is_hemisphere = true
	_gear_part(f, cap, Gfx.material(col.darkened(0.35), false, 0.0, 0.7), Vector3(0, 0.14, 0.0), Vector3(0.1, 0, 0))
	var spot_mat := Gfx.material(col.lightened(0.4), true)
	var dot := SphereMesh.new()
	dot.radius = 0.03
	dot.height = 0.03
	for k in 6:
		var a := k * TAU / 6.0 + 0.4
		_gear_part(f, dot, spot_mat, Vector3(cos(a) * 0.14, 0.24 - 0.02 * (k % 2), sin(a) * 0.14))
	_gear_part(f, dot, spot_mat, Vector3(0, 0.33, 0))

# ---------------- Emily's look ----------------
## Dyes the outfit: multiplies its own colors, so the cloth pattern stays
func _tint_outfit(tint: Color, _outfit: String) -> void:
	for mi in _outfit_meshes:
		for i in mi.mesh.get_surface_count():
			var src: Material = mi.mesh.surface_get_material(i)
			if src is BaseMaterial3D:
				var m: BaseMaterial3D = src.duplicate()
				m.albedo_color = (src as BaseMaterial3D).albedo_color * tint
				mi.set_surface_override_material(i, m)

## Pointed wizard hat with a slight droop and a glowing star on the tip, on the head bone
func _add_hat(col: Color) -> void:
	var head := skeleton.find_bone("Head")
	if head < 0:
		head = skeleton.find_bone("head")
	if head < 0:
		return
	var att := BoneAttachment3D.new()
	att.bone_name = skeleton.get_bone_name(head)
	skeleton.add_child(att)
	# work in meters, upright in model space, whatever the bone's own axes are
	var to_m := (_to_root(skeleton).basis.get_scale().x) * _root.scale.x
	var bone_rest := skeleton.get_bone_global_rest(head)
	var sk := _to_root(skeleton).basis.orthonormalized().inverse()   # model space -> skeleton space
	var toe := _bone_pos(["ball_l", "toes.l", "toe.l"])
	var foot := _bone_pos(["foot_l", "foot.l"])
	var face := Vector3(0, 0, 1)
	if toe != Vector3.INF and foot != Vector3.INF and Vector2(toe.x - foot.x, toe.z - foot.z).length() > 0.0001:
		face = Vector3(toe.x - foot.x, 0, toe.z - foot.z).normalized()
	var rb := bone_rest.basis.orthonormalized().inverse()
	var up_local := (rb * (sk * Vector3.UP)).normalized()
	var fwd_local := (rb * (sk * -face)).normalized()   # the hat's -Z (where the tip bends) points back
	var x := up_local.cross(fwd_local).normalized()
	var basis := Basis(x, up_local, x.cross(up_local).normalized()).scaled(Vector3.ONE / maxf(to_m, 0.0001))
	var hat := Node3D.new()
	hat.transform = Transform3D(basis, up_local * (0.17 / maxf(to_m, 0.0001)))
	att.add_child(hat)
	var felt := Gfx.material(col, false, 0.15, 0.9)
	var brim := CylinderMesh.new()
	brim.top_radius = 0.27
	brim.bottom_radius = 0.29
	brim.height = 0.025
	var b := MeshInstance3D.new()
	b.mesh = brim
	b.material_override = felt
	hat.add_child(b)
	var band := CylinderMesh.new()
	band.top_radius = 0.15
	band.bottom_radius = 0.155
	band.height = 0.05
	var bd := MeshInstance3D.new()
	bd.mesh = band
	bd.position.y = 0.03
	bd.material_override = Gfx.material(Color(1.0, 0.78, 0.35), true)
	hat.add_child(bd)
	# the cone in two pieces, the top one bent back a little (a soft, floppy point)
	var low := CylinderMesh.new()
	low.top_radius = 0.085
	low.bottom_radius = 0.15
	low.height = 0.24
	var l := MeshInstance3D.new()
	l.mesh = low
	l.position.y = 0.13
	l.material_override = felt
	hat.add_child(l)
	var tip := Node3D.new()
	tip.position.y = 0.25
	tip.rotation.x = 0.45   # flops backwards
	hat.add_child(tip)
	var top := CylinderMesh.new()
	top.top_radius = 0.0
	top.bottom_radius = 0.085
	top.height = 0.2
	var t := MeshInstance3D.new()
	t.mesh = top
	t.position.y = 0.1
	t.material_override = felt
	tip.add_child(t)
	var star := _star_mesh(0.06, Color(1.0, 0.85, 0.4))
	star.position.y = 0.21
	tip.add_child(star)

## Emily's robe: a long starry gown from under the arms to just above the ankles, open at
## the front below the waist so her legs can stride through. Made to fit her body and
## skinned to her skeleton, so it bends at the waist and the skirt swings with her legs.
## Deep purple at the top fading to night blue at the hem, little twinkling stars, and gold
## trim on the neckline, waist, hem and opening (shaders/starweave.gdshader).
const ROBE_TOP := 1.33     # meters in the body's rest pose: just under the arms
const ROBE_WAIST := 1.06
const ROBE_HIP := 0.95     # below this it only flares out, like a skirt
const ROBE_HEM := 0.2      # just above the ankles
const ROBE_RINGS := 40
const ROBE_SIDES := 40
const ROBE_CZ := -0.035    # the body's center line front to back
const ROBE_GAP := 0.025    # how far the cloth sits off the body
const ROBE_FLARE := 0.14   # meters wider per meter below the hips
const ROBE_OPEN := 0.5     # half-width of the front opening at the hem (radians)
const ROBE_OPEN_TOP := 0.98   # the opening starts here, just below the waist sash
const ROBE_LEG := 0.72     # how much of a thigh's swing the skirt follows (1 = all of it)

static var _robe_mesh: Dictionary = {}   # look id -> ArrayMesh (built once, shared)

func _add_robe(cols: Dictionary) -> void:
	for n in ["pelvis", "spine_01", "spine_02", "spine_03", "thigh_l", "thigh_r", "calf_l", "calf_r"]:
		if skeleton.find_bone(n) < 0:
			return   # not the Universal skeleton: no robe
	if not _robe_mesh.has(look_id):
		_robe_mesh[look_id] = _build_robe_mesh()
	var mi := MeshInstance3D.new()
	mi.name = "Robe"
	mi.mesh = _robe_mesh[look_id]
	skeleton.add_child(mi)
	mi.skeleton = NodePath("..")
	mi.skin = skeleton.create_skin_from_rest_transforms()
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/starweave.gdshader")
	m.set_shader_parameter("top_col", cols["top"])
	m.set_shader_parameter("bottom_col", cols["bottom"])
	m.set_shader_parameter("trim_col", cols["trim"])
	m.set_shader_parameter("star_col", cols["star"])
	m.set_shader_parameter("waist_v", (ROBE_TOP - ROBE_WAIST) / (ROBE_TOP - ROBE_HEM))
	m.set_shader_parameter("open_v", (ROBE_TOP - ROBE_OPEN_TOP) / (ROBE_TOP - ROBE_HEM))
	mi.material_override = m

## A mesh's transform relative to the skeleton
func _to_skel(n: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var cur: Node = n
	while cur != skeleton and cur != null:
		xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf

func _build_robe_mesh() -> ArrayMesh:
	var R := ROBE_RINGS
	var S := ROBE_SIDES
	var dy := (ROBE_TOP - ROBE_HEM) / float(R - 1)
	# 1. how far the body (and outfit) reaches out at each height and angle, in the rest pose
	var rad := PackedFloat32Array()
	rad.resize(R * S)
	rad.fill(-1.0)
	for mi in skeleton.find_children("*", "MeshInstance3D", true, false):
		if mi in _hair_meshes or mi.mesh == null:
			continue
		var xf := _to_skel(mi)
		for si in mi.mesh.get_surface_count():
			var verts: PackedVector3Array = mi.mesh.surface_get_arrays(si)[Mesh.ARRAY_VERTEX]
			for v0 in verts:
				var v: Vector3 = xf * v0
				if v.y > ROBE_TOP + dy or v.y < ROBE_HEM - dy or absf(v.x) > 0.26:
					continue   # outside the robe, or the arms (the rest pose is a T)
				var ring := clampi(roundi((ROBE_TOP - v.y) / dy), 0, R - 1)
				var side := posmod(roundi(atan2(v.x, v.z - ROBE_CZ) / TAU * S), S)
				var k := ring * S + side
				rad[k] = maxf(rad[k], Vector2(v.x, v.z - ROBE_CZ).length())
	# 2. fill holes, add the gap, flare the skirt, smooth
	for i in R:
		var row := []
		for j in S:
			row.append(rad[i * S + j])
		if row.max() < 0.0:   # nothing at this height: copy the ring above
			for j in S:
				rad[i * S + j] = rad[(i - 1) * S + j] if i > 0 else 0.15
			continue
		for j in S:
			if row[j] >= 0.0:
				continue
			var best := 0.0
			for step in range(1, S):   # nearest sample either way round
				var a: float = row[(j + step) % S]
				var b: float = row[posmod(j - step, S)]
				if a >= 0.0 or b >= 0.0:
					best = maxf(a, b)
					break
			rad[i * S + j] = best
	for i in R:   # a little more room over the hips and thighs, which move the most
		var extra := ROBE_GAP + (0.03 if ROBE_TOP - i * dy < ROBE_HIP else 0.0)
		for j in S:
			rad[i * S + j] += extra
	var fit := rad.duplicate()
	rad = _smooth_rings(rad, R, S, 3)
	for k in rad.size():   # smoothing must never pull the cloth inside the body
		rad[k] = maxf(rad[k], fit[k])
	var hip := roundi((ROBE_TOP - ROBE_HIP) / dy)
	for i in range(hip + 1, R):
		var drop := (i - hip) * dy
		for j in S:
			var k := i * S + j
			rad[k] = maxf(rad[k], maxf(rad[k - S], rad[hip * S + j] + drop * ROBE_FLARE))
	var flared := rad.duplicate()
	rad = _smooth_rings(rad, R, S, 2)
	for k in rad.size():
		rad[k] = maxf(rad[k], flared[k])
	# 3. the surface: rings top to bottom, each one a strip that starts at the left edge of
	# the front opening, goes round the back and ends at its right edge (no gap above it)
	var pos := PackedVector3Array()
	var uv := PackedVector2Array()
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	for i in R:
		var y := ROBE_TOP - i * dy
		var gap := ROBE_OPEN * smoothstep(ROBE_OPEN_TOP, ROBE_HEM, y) if y < ROBE_OPEN_TOP else 0.0
		for j in S + 1:
			var a := gap + float(j) / S * (TAU - 2.0 * gap)   # angle from the front, + is her left
			var f := a / TAU * S
			var j0 := int(floor(f))
			var r := lerpf(rad[i * S + posmod(j0, S)], rad[i * S + posmod(j0 + 1, S)], f - j0)
			pos.append(Vector3(sin(a) * r, y, ROBE_CZ + cos(a) * r))
			uv.append(Vector2(float(j) / S, float(i) / (R - 1)))
			var bw := _robe_weights(y, sin(a))
			bones.append_array(bw[0])
			weights.append_array(bw[1])
	var W := S + 1
	var nrm := PackedVector3Array()
	nrm.resize(pos.size())
	for i in R:
		for j in W:
			var jl := maxi(j - 1, 0)
			var jr := mini(j + 1, S)
			var tu := pos[i * W + jr] - pos[i * W + jl]
			var tv := pos[mini(i + 1, R - 1) * W + j] - pos[maxi(i - 1, 0) * W + j]
			nrm[i * W + j] = tv.cross(tu).normalized()
	var idx := PackedInt32Array()
	for i in R - 1:
		for j in S:
			var a0 := i * W + j
			var b0 := a0 + W
			idx.append_array([a0, a0 + 1, b0, a0 + 1, b0 + 1, b0])   # clockwise from outside: Godot's front face
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = pos
	arr[Mesh.ARRAY_NORMAL] = nrm
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_BONES] = bones
	arr[Mesh.ARRAY_WEIGHTS] = weights
	arr[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return mesh

## Blurs the radii around each ring, then a little between rings
static func _smooth_rings(rad: PackedFloat32Array, R: int, S: int, passes: int) -> PackedFloat32Array:
	for p in passes:
		var o := rad.duplicate()
		for i in R:
			for j in S:
				var c := rad[i * S + j] * 0.5 + (rad[i * S + (j + 1) % S] + rad[i * S + posmod(j - 1, S)]) * 0.25
				if i > 0 and i < R - 1:
					c = c * 0.6 + (rad[(i - 1) * S + j] + rad[(i + 1) * S + j]) * 0.2
				o[i * S + j] = c
		rad = o
	return rad

## 4 bones and weights for a robe point at height y; sx is -1 (her right side) to 1 (left).
## Above the hips it follows the spine; the skirt goes over to the thighs (and a little to
## the shins near the hem), left side to the left leg, right to the right, the front and
## back middle half and half, so it parts and swings when she runs.
func _robe_weights(y: float, sx: float) -> Array:
	var w := {}
	var torso := [["pelvis", ROBE_HIP], ["spine_01", 1.06], ["spine_02", 1.17], ["spine_03", 1.29]]
	if y >= ROBE_HIP:
		for k in torso.size() - 1:
			var lo: float = torso[k][1]
			var hi: float = torso[k + 1][1]
			if y <= hi or k == torso.size() - 2:
				var t := clampf((y - lo) / (hi - lo), 0.0, 1.0)
				w[torso[k][0]] = 1.0 - t
				w[torso[k + 1][0]] = t
				break
	else:
		var leg := smoothstep(ROBE_HIP, 0.62, y) * ROBE_LEG
		var calf := smoothstep(0.55, 0.25, y) * 0.35
		var left := clampf(0.5 + sx * 0.9, 0.0, 1.0)
		w["pelvis"] = 1.0 - leg
		w["thigh_l"] = leg * left * (1.0 - calf)
		w["calf_l"] = leg * left * calf
		w["thigh_r"] = leg * (1.0 - left) * (1.0 - calf)
		w["calf_r"] = leg * (1.0 - left) * calf
	var list := []
	for n in w:
		if w[n] > 0.0001:
			list.append([w[n], skeleton.find_bone(n)])
	list.sort_custom(func(a, b): return a[0] > b[0])
	list.resize(mini(list.size(), 4))
	var total := 0.0
	for e in list:
		total += e[0]
	var b := PackedInt32Array()
	var ws := PackedFloat32Array()
	for k in 4:
		b.append(list[k][1] if k < list.size() else 0)
		ws.append(list[k][0] / total if k < list.size() else 0.0)
	return [b, ws]

## A little five-pointed star (flat, glowing), for the hat tip and the wand
static var _stars := {}   # size -> mesh (Emily's ring of five took 6 ms to build)
static func _star_mesh(r: float, col: Color) -> MeshInstance3D:
	if not _stars.has(r):
		_stars[r] = _star_shape(r)
	var mi := MeshInstance3D.new()
	mi.mesh = _stars[r]
	var m := Gfx.material(col, true).duplicate()
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	return mi

static func _star_shape(r: float) -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts: Array = []
	for k in 10:
		var a := PI * 0.5 + k * TAU / 10.0
		var rr := r if k % 2 == 0 else r * 0.45
		pts.append(Vector3(cos(a) * rr, sin(a) * rr, 0.0))
	for k in 10:
		for zf in [1.0, -1.0]:   # both faces, a little thickness in the middle
			st.set_normal(Vector3(0, 0, zf))
			st.add_vertex(Vector3(0, 0, r * 0.25 * zf))
			st.add_vertex(pts[k])
			st.add_vertex(pts[(k + 1) % 10])
	return st.commit()

## Emily's wand: a slim dark-wood rod with a gold cap and a star on the end.
## Built along +Y (like the weapon models) so the hand code can size and grip it.
static func _wand() -> Node3D:
	var w := Node3D.new()
	var made := GROWTH.weapon("Wand", "emily")
	if made != null:
		w.add_child(made)
		var end := Node3D.new()   # bolts leave from here (muzzle_pos)
		end.name = "Tip"
		end.position.y = 0.6
		w.add_child(end)
		return w
	var rod := CylinderMesh.new()
	rod.top_radius = 0.012
	rod.bottom_radius = 0.018
	rod.height = 0.5
	var r := MeshInstance3D.new()
	r.mesh = rod
	r.position.y = 0.25
	r.material_override = Gfx.material(Color(0.25, 0.14, 0.12), false, 0.0, 0.6)
	w.add_child(r)
	var cap := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.022
	cm.bottom_radius = 0.016
	cm.height = 0.04
	cap.mesh = cm
	cap.position.y = 0.5
	cap.material_override = Gfx.material(Color(1.0, 0.78, 0.35), false, 0.0, 0.3, 0.8)
	w.add_child(cap)
	var star := _star_mesh(0.06, Color(1.0, 0.75, 0.95))
	star.name = "Star"
	star.position.y = 0.56
	w.add_child(star)
	var tip := Node3D.new()   # bolts leave from here (muzzle_pos)
	tip.name = "Tip"
	tip.position.y = 0.6
	w.add_child(tip)
	return w

# ---------------- Weapons in the hands ----------------
func _attach_weapons() -> void:
	if look_id == "kaykit_rogue":
		return
	for w in WEAPONS.get(weapon, []):
		var ps: PackedScene = null
		if not w.has("proc"):
			ps = _scene("weapons/" + w["file"])
			if ps == null and GROWTH.weapon(w["file"], look_id) == null:
				continue
		var side: String = w["hand"]
		var hand := skeleton.find_bone("hand_" + side)
		var idx := skeleton.find_bone("index_01_" + side)
		var pinky := skeleton.find_bone("pinky_01_" + side)
		var mid := skeleton.find_bone("middle_01_" + side)
		if hand < 0 or idx < 0 or pinky < 0 or mid < 0:
			continue
		var att := BoneAttachment3D.new()
		att.bone_name = "hand_" + side
		skeleton.add_child(att)
		var inv := skeleton.get_bone_global_rest(hand).affine_inverse()
		var i_l := inv * skeleton.get_bone_global_rest(idx).origin
		var p_l := inv * skeleton.get_bone_global_rest(pinky).origin
		var m_l := inv * skeleton.get_bone_global_rest(mid).origin
		var y := (i_l - p_l).normalized()          # handle runs pinky -> index
		var x := m_l - y * m_l.dot(y)              # blade edge / axe head toward the knuckles
		x = x.normalized()
		var z := x.cross(y).normalized()
		var basis := Basis(x, y, z)
		if w.get("shield", false):   # shield: face out from the back of the hand, rim along the grip
			var back := -z if side == "l" else z
			basis = Basis(y, back.cross(y), back)
			shield_hand = Basis(x, back.cross(x), back)
		basis = basis.rotated(basis.y, w.get("roll", 0.0))
		if w.has("tilt"):
			basis = basis.rotated(basis.z, -float(w["tilt"]))
		var inst: Node3D = _wand() if w.has("proc") else ps.instantiate() if ps != null else Node3D.new()
		var nicer := GROWTH.weapon(w.get("file", ""), look_id)
		if nicer == null:
			nicer = ItemKit.weapon(w.get("file", ""))
		if nicer != null:
			inst.free()
			inst = nicer
		_brighten_weapon(inst)
		var aabb := _local_aabb(inst)
		var model_len := maxf(aabb.size.y, 0.001)
		# bone space units -> meters: the skeleton's own scale times our fit scale
		var to_m := (_to_root(skeleton).basis.get_scale().x) * _root.scale.x
		var s: float = w.get("len", model_len) / model_len / maxf(to_m, 0.0001)
		var grip := m_l * 0.55
		inst.transform = Transform3D(basis.scaled(Vector3.ONE * s), grip - basis.scaled(Vector3.ONE * s) * Vector3(0, w["grip"], 0))
		att.add_child(inst)
		# (hero_heavy.gd keeps these points out of the belly)
		if w.get("shield", false):
			inst.position += basis.z * SHIELD_OFF / maxf(to_m, 0.0001)
			var mid_l := aabb.get_center()
			for q in 8:
				var a := TAU * q / 8.0
				held[side].append(inst.transform * (mid_l + Vector3(cos(a) * aabb.size.x, sin(a) * aabb.size.y, 0.0) * 0.5))
		else:
			for q in 9:
				held[side].append(inst.transform * Vector3(0, lerpf(aabb.position.y, aabb.end.y, q / 8.0), 0))
		if motion != null and side == "r":
			motion.grip_y = basis.y.normalized()
		if motion != null and weapon == "spin":
			motion.tool = inst
			motion.tool_x = basis.x.normalized()
		if motion != null and weapon == "knives":
			motion.knife = inst
		if motion != null and weapon == "bow":
			motion.bow_grip = basis.y.normalized()
			motion.bow_front = -basis.x.normalized()
			motion.bow_at = grip
			motion.bow = inst
			held[side] = []
			for q in [Vector3(0.21, 0.03, 0), Vector3(0.1, 0.045, 0), Vector3(0.02, -0.06, 0), Vector3(-0.35, 0.05, 0), Vector3(-0.44, 0.045, 0), Vector3(-0.35, 0.062, 0.2), Vector3(-0.35, 0.062, -0.2), Vector3(-0.238, 0.072, 0.4), Vector3(-0.238, 0.072, -0.4)]:
				held[side].append(inst.transform * (q as Vector3))
		if inst.has_node("Tip"):
			_tip = inst.get_node("Tip")
		if w.get("aims", false) and _custom_map.is_empty():
			arm = ARM_AIM.new()
			if arm.setup(skeleton, basis.y):
				skeleton.add_child(arm)
			else:
				arm.free()
				arm = null

## The weapon models are fully metallic, so with little around to reflect they showed up almost
## black. Less mirror and a soft rim of light make them read (shared materials).
static var _weapon_mats: Dictionary = {}
static func _brighten_weapon(inst: Node3D) -> void:
	for mi in inst.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(i) as BaseMaterial3D
			if src == null or src.emission_enabled:
				continue
			if not _weapon_mats.has(src):
				var m: BaseMaterial3D = src.duplicate()
				var c := m.albedo_color
				m.metallic = minf(m.metallic, 0.45)
				m.roughness = clampf(m.roughness, 0.35, 0.6)
				c.v = clampf(c.v * 0.62 + 0.04, 0.0, 1.0)
				m.albedo_color = c
				m.rim_enabled = true
				m.rim = 0.35
				m.rim_tint = 0.4
				_weapon_mats[src] = m
			mi.set_surface_override_material(i, _weapon_mats[src])

static func _local_aabb(root: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var xf := Transform3D.IDENTITY
		var n: Node = mi
		while n != root and n != null:
			xf = (n as Node3D).transform * xf
			n = n.get_parent()
		var b: AABB = xf * mi.mesh.get_aabb()
		out = b if first else out.merge(b)
		first = false
	return out

## A cone (point up), r at the base, h tall, its middle at the origin
static func _cone(r: float, h: float) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = 0.0
	c.bottom_radius = r
	c.height = h
	return c
