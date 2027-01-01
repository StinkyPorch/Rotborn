class_name EnemySkins
extends RefCounted
## Enemy models. Each type uses its first OPTIONS entry as its standard model (no in-game picker).
## "classic" = the shapes built in code (enemy.gd), now with a procedural run cycle per type.
## The rest are animated CC0 models: Quaternius Ultimate Monsters / Animated Animals
## (models/monsters/) and "Sporebound", a fungus-eaten human built from the same realistic
## base character as the heroes, walking with the zombie clips from the animation library.
## Collision, speed and damage never change with the model.

const DIR := "res://models/monsters/"

## kind -> ordered options. Each: [id, label, file ("" = built in code), height in meters]
const OPTIONS := {
	# (2026-12-22) the Meshy miner and giant were rebuilt in Blender without the holes
	# (models/meshy/*_v2.glb) and are now the standard zombie and first boss. The second entry
	# must be a non-Meshy model: it's the fallback when a rig can't be built (see build).
	"grunt": [["miner", "Fungal miner (Meshy)", "@meshy:miner", 1.85],
		["sporebound", "Sporebound (fungus-eaten human)", "@sporebound", 1.85],
		["classic", "Shroomkin (classic shapes)", "", 0.0],
		["mushnub", "Mushnub (cartoon)", "Mushnub", 1.5],
		["mushnub_evolved", "Fanged Mushnub (cartoon)", "Mushnub_Evolved", 1.7]],
	# (2026-12-22) Rot* models: made in Blender (../blender/bl_enemies.py); only the body. The skeleton,
	# clips and size come from the CC0 animal or monster named last, which wears it (see _wear). "@fixed:" ones are sculpted at their real size,
	# with no clips (enemy.gd _animate moves them). "@rig:" ones (2026-12-26) have a skeleton and clips of
	# their own, from tools/blender/enemy_rigs.py; the height only says how big (1.7 = as made).
	"hound": [["rot_hound", "Rot hound", "RotHound", 1.15, "Wolf"],
		["wolf", "Cave wolf", "Wolf", 1.15],
		["fox", "Cave fox", "Fox", 1.0],
		["classic", "Crawler (classic shapes)", "", 0.0]],
	"spitter": [["rot_toad", "Rot toad", "RotToad", 1.5, "Frog"],
		["frog", "Spore toad (cartoon)", "Frog", 1.5],
		["wizard", "Spore wisp blob (cartoon)", "Wizard", 1.5],
		["classic", "Spitter stalk (classic shapes)", "", 0.0]],
	"bloater": [["rot_puffball", "Rot puffball", "@rig:RotPuffball", 1.7],
		["spiky", "Spiky puffball (cartoon)", "Green_Spiky_Blob", 1.7],
		["pink", "Pink slime (cartoon)", "Pink_Slime", 1.6],
		["classic", "Bloater (classic shapes)", "", 0.0]],
	"bug": [["rot_moth", "Spore moth", "@rig:RotMoth", 0.0],
		["classic", "Spore moth (classic shapes)", "", 0.0],
		["glub", "Glub (winged, cartoon)", "Glub", 1.0],
		["demon", "Imp bat (cartoon)", "Demon", 0.8],
		["skull", "Ghost skull", "Ghost_Skull", 1.0]],
	"burrower": [["rot_grub", "Tunnel grub", "@rig:RotGrub", 0.0],
		["classic", "Burrower (classic shapes)", "", 0.0]],
	"shaman": [["rot_shaman", "Moss shaman", "@rig:RotShaman", 0.0],
		["classic", "Shaman (classic shapes)", "", 0.0]],
	# (2026-12-22) the ranged ones: tinted, with their own parts added in enemy_ranged.gd dress()
	"sniper": [["marksman", "Thorn marksman", "@rig:RotMarksman", 0.0],
		["human", "Thorn marksman (fungus-eaten human)", "@sporebound", 2.05],
		["classic", "Marksman (classic shapes)", "", 0.0]],
	"mortar": [["mortar", "Spore mortar", "@rig:RotPuffball", 1.6],
		["classic", "Mortar (classic shapes)", "", 0.0]],
	"spinner": [["spinner", "Spore dervish", "@dervish", 0.0],
		["moss", "Spore dervish (shaman's body)", "@fixed:RotShaman", 0.0],
		["classic", "Dervish (classic shapes)", "", 0.0]],
	"spitfly": [["spitfly", "Spit moth", "@rig:RotMoth", 0.0],
		["classic", "Spit moth (classic shapes)", "", 0.0]],
	"ray": [["ray", "Spore ray", "@rig:RotRay", 1.9],
		["classic", "Spore ray (classic shapes)", "", 0.0]],
	# (2026-12-26) mini bosses with a body of their own (tools/blender/pack_leader.py, mini_bodies.py); the last entry stands in
	"alpha": [["pack_leader", "Pack Leader", "@beast", 1.56], ["wolf", "Cave wolf", "RotHound", 1.15, "Wolf"]],
	# (2026-12-30: five of them with bones, tools/blender/mini_bosses.py and mini_rig.gd)
	"thief": [["thief", "Thief", "@meshy:thief", 1.5], ["mushnub", "Mushnub (cartoon)", "Mushnub", 1.2]],
	"brute": [["brute", "Rot Brute", "@mini:brute", 1.95], ["mushnub", "Mushnub (cartoon)", "Mushnub", 1.6]],
	"matron": [["matron", "Spore Matron", "@mini:matron", 2.55], ["frog", "Spore toad (cartoon)", "Frog", 1.5]],
	"maw": [["maw", "Deep Maw", "@mini:maw", 1.95], ["classic", "Burrower (classic shapes)", "", 0.0]],
	"prophet": [["prophet", "Pale Prophet", "@mini:prophet", 2.5], ["classic", "Shaman (classic shapes)", "", 0.0]],
	"thorn": [["bramble", "Bramble King", "@meshy:bramble_king", 2.15], ["mushnub", "Mushnub (cartoon)", "Mushnub", 1.6]],
	"bile": [["bilemother", "Bilemother", "@mini:bile", 1.45], ["spiky", "Spiky puffball (cartoon)", "Green_Spiky_Blob", 1.7]],
	"boss": [["matriarch", "Spore Matriarch", "@boss:matriarch", 5.4],
		["mushroom_king", "Mushroom King (cartoon)", "Mushroom_King", 5.6],
		["classic", "Spore Matriarch (classic shapes)", "", 0.0],
		["yeti", "Cave yeti (cartoon)", "Yeti", 5.2]],
	"boss2": [["warden", "Crystal Warden", "@meshy:crystal_warden", 5.9],   # (tools/blender/boss_warden.py; the cartoons stand in without a GPU)
		["orc", "Warden brute (cartoon)", "Orc", 5.6],
		["classic", "Crystal golem (classic shapes)", "", 0.0]],
	"boss3": [["keeper", "Lantern Keeper", "@meshy:lantern_keeper", 5.4], ["skull", "Ghost skull", "Ghost_Skull", 4.6]],
	"king": [["king", "Rot King", "@boss:king", 9.0], ["mushroom", "Mushroom King (cartoon)", "Mushroom_King", 6.8]],
}

## "@rig:" models: the piece a kind doesn't wear, the parts made of ItemKit's paint, the clip it swings
## or bites with, how fast it goes (m/s) when its walk plays at normal speed, and how long a move
## holds it before it may walk again (shorter than the clip: the rest blends into the walk)
const RIG_OFF := {"bug": "sac", "bloater": "pot"}
const RIG_PAINT := {"RotMarksman": "body", "RotPuffball": "pot", "RotMoth": "sac"}
const RIG_PACE := {"bug": 5.5, "spitfly": 5.0, "ray": 6.5, "burrower": 2.6, "bloater": 1.7, "mortar": 1.7, "sniper": 2.2, "shaman": 2.2}
const HOLD := {"aim": 1.8, "lob": 0.95, "heal": 1.05, "curse": 0.95, "rot": 1.0, "emerge": 0.66, "spit": 0.8, "volley": 1.75}

## Animation names to look for, in order (the files name them differently)
const RUN := ["Run", "Gallop", "Fast_Flying", "Walk"]
const IDLE := ["Idle", "Flying_Idle", "Idle_2"]
const ATTACK := ["Punch", "Bite_Front", "Attack", "Headbutt", "Weapon"]
const DEATH := ["Death"]

## How the light falls on the skins (shaders/critter.gdshader): file -> its material -> settings. The colours themselves are
## painted into the files' pictures (tools/blender/skin_paint.py). One material per kind, put on the model itself, so all
## its bodies share it.
const GROWTH := {"edge": Color("ffd8b0"), "edge_power": 0.4, "wet": 0.35, "shine": 0.9}   # mushrooms, leaves, claws on any of them
const LOOKS := {
	"RotHound": {"RotHound": {"edge": Color("ff8a5c"), "shine": 2.2, "shine_col": Color(1.0, 0.42, 0.10, 0.9), "edge_power": 0.5, "wet": 0.25}, "fungus": GROWTH},
	"RotGrub": {"RotGrub": {"edge": Color("ffb0b8"), "shine": 2.2, "edge_power": 0.5, "wet": 0.9}, "fungus": GROWTH},
	"RotPuffball": {"RotPuffball": {"edge": Color("ff9aa8"), "edge_power": 0.4, "wet": 0.8, "shine": 1.5}, "fungus": GROWTH},
	"RotShaman": {"RotShaman": {"edge": Color("a8e0b0"), "edge_power": 0.5, "wet": 0.15, "shine": 2.4}, "fungus": GROWTH},
	"RotToad": {"RotToad": {"edge": Color("d0e880"), "edge_power": 0.4, "wet": 0.55, "shine": 1.2}, "fungus": GROWTH},
	"RotMoth": {"RotMoth": {"edge": Color("ffc0a0"), "shine": 1.8, "edge_power": 0.5, "wet": 0.1}, "fungus": GROWTH, "fungus.001": {}},
	"RotRay": {"RotRay": {"shader": "ray"}},
}

static var _scenes: Dictionary = {}
static var _fungus_mats: Dictionary = {}

## A model file, kept once loaded. (Letting go of one meant reading it from disk again at the
## next spawn: 3 ms each time.)
static func _scene(file: String) -> PackedScene:
	var path := DIR + file + ".glb"
	if not _scenes.has(path):
		_scenes[path] = load(path) if ResourceLoader.exists(path) else null
		if LOOKS.has(file) and _scenes[path] != null:
			_dress(_scenes[path], LOOKS[file])
	return _scenes[path]

# ---------------- Bodies kept for the next one ----------------
# The dead leave their body (what build() makes: model, skeleton, player) here, put back to how it
# was built, and the next enemy of that kind wears it. Only the body: the enemy itself is always new.
# Bodies of bosses and mini bosses are not kept (they are recoloured).
const KEEP := 100                # bodies kept per kind at most
static var _pool := {}           # kind -> bodies nobody wears

## A body for `kind`: one from the pool, or a new one. Null for "classic" shapes.
static func take(kind: String) -> Node3D:
	var free: Array = _pool.get(kind, [])
	while not free.is_empty():
		var b = free.pop_back()
		if is_instance_valid(b):
			return b
	return _make(kind)

## Puts the skins of LOOKS on a model file: on its meshes, which every body made from it shares
static func _dress(ps: PackedScene, looks: Dictionary) -> void:
	var m := ps.instantiate()
	for mi: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(i) as BaseMaterial3D
			if src != null and looks.has(src.resource_name):
				mi.mesh.surface_set_material(i, critter(src, looks[src.resource_name]))
	m.free()

## The painting of `src` in the kind's own colours. No settings: moth wings.
static func critter(src: BaseMaterial3D, look: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	if look.has("shader"):   # (painted by its shader, no pictures)
		m.shader = load("res://shaders/%s.gdshader" % look["shader"])
		m.set_shader_parameter("tex", load("res://textures/boss_detail.png"))
		return m
	m.shader = load("res://shaders/critter_wing.gdshader" if look.is_empty() else "res://shaders/critter.gdshader")
	m.set_shader_parameter("tex", src.albedo_texture if not look.is_empty() else load("res://textures/boss_detail.png"))
	if not look.is_empty():
		m.set_shader_parameter("bump", src.normal_texture)
		m.set_shader_parameter("glow", src.emission_texture)
	for k: String in look:
		m.set_shader_parameter(k, look[k])
	return m

static var _sac_mat: ShaderMaterial
static func _sac() -> ShaderMaterial:
	if _sac_mat == null:
		_sac_mat = ShaderMaterial.new()
		_sac_mat.shader = load("res://shaders/critter_sac.gdshader")
	return _sac_mat

static func _make(kind: String) -> Node3D:
	var h := build(kind)
	if h == null:
		return null
	h.set_meta("pool", kind)
	# how it stands now, for give_back()
	var was: Array = []
	for n: Node3D in [h] + h.find_children("*", "Node3D", true, false):
		if n is BoneAttachment3D:   # (its skeleton moves it)
			continue
		var pose: Array = []
		if n is Skeleton3D:
			for i in n.get_bone_count():
				pose.append([n.get_bone_pose_position(i), n.get_bone_pose_rotation(i), n.get_bone_pose_scale(i)])
		was.append([n, n.transform, n.visible, pose])
	h.set_meta("was", was)
	return h

## Its wearer is gone: back in the pool as good as new (or freed). Takes it off its parent.
static func give_back(h: Node3D) -> void:
	if h.get_parent() != null:
		h.get_parent().remove_child(h)
	var kind: String = h.get_meta("pool", "")
	var free: Array = _pool.get_or_add(kind, [])
	if kind == "" or free.size() >= KEEP:
		h.free()
		return
	for w: Array in h.get_meta("was"):
		var n: Node3D = w[0]
		n.transform = w[1]
		n.visible = w[2]
		if n is GeometryInstance3D:
			n.material_overlay = null
			n.transparency = 0.0
		elif n is Skeleton3D:
			for i in w[3].size():
				n.set_bone_pose_position(i, w[3][i][0])
				n.set_bone_pose_rotation(i, w[3][i][1])
				n.set_bone_pose_scale(i, w[3][i][2])
	var ap: AnimationPlayer = h.get_meta("anim") if h.has_meta("anim") else null
	if ap != null:
		ap.stop(true)
		ap.speed_scale = 1.0
		if h.get_meta("run", "") != "":
			ap.play(h.get_meta("run"))
	var rig = h.get_meta("hero") if h.has_meta("hero") else null
	if rig != null:
		rig.reuse()
	free.append(h)

## Makes bodies until there are `n` spare ones of `kind`, at most `most` now. True if it made any.
static func stock(kind: String, n: int, most: int = 1000) -> bool:
	var free: Array = _pool.get_or_add(kind, [])
	var made := 0
	while free.size() < n and made < most:
		var h := _make(kind)
		if h == null:
			break
		free.append(h)
		made += 1
	return made > 0

## The game closes
static func clear_pool() -> void:
	for kind in _pool:
		for h in _pool[kind]:
			if is_instance_valid(h):
				h.free()
	_pool.clear()

static func _cfg() -> ConfigFile:
	return Heroes._c()

## Each enemy type has one standard model: the first entry in OPTIONS. The other entries are kept
## only as fallbacks to try in code; players can't switch them.
static func choice(kind: String) -> String:
	var opts: Array = OPTIONS.get(kind, [])
	return "classic" if opts.is_empty() else opts[0][0]

static func option(kind: String, id: String) -> Array:
	for o in OPTIONS.get(kind, []):
		if o[0] == id:
			return o
	return ["classic", "classic", "", 0.0]

## Builds the chosen model for `kind`. Returns null for "classic" (or a missing file).
## The result has meta "anim" (AnimationPlayer or null), "hero" (HeroModel or null) and the
## clip names under "run", "idle", "attack", "death".
static func build(kind: String, id: String = "") -> Node3D:
	var o := option(kind, id if id != "" else choice(kind))
	var file: String = o[2]
	if file == "":
		return null
	var height: float = o[3]
	if file == "@sporebound":
		return _sporebound(height)
	if file.begins_with("@boss:"):   # the big rigged bosses (boss_rig.gd)
		var boss = load("res://boss_motion_%s.gd" % file.substr(6)).new()
		if not boss.setup("", height):
			boss.free()
			return build(kind, OPTIONS[kind][1][0])
		var hold := Node3D.new()
		hold.add_child(boss)
		hold.set_meta("anim", null)
		hold.set_meta("hero", boss)
		return hold
	if file.begins_with("@meshy:"):
		var own: String = {"@meshy:crystal_warden": "res://boss_motion_warden.gd", "@meshy:lantern_keeper": "res://boss_motion_keeper.gd"}.get(file, "")   # (these move by themselves)
		var rig: Node3D = MeshyRig.new() if own == "" else load(own).new()
		if not rig.setup(file.substr(7), height):
			rig.free()   # model missing: fall back to the next option
			return build(kind, OPTIONS[kind][1][0])
		var h := Node3D.new()
		h.add_child(rig)
		h.set_meta("anim", null)
		h.set_meta("hero", rig)
		return h
	if file.begins_with("@mini:"):
		var mini = load("res://mini_rig.gd").new()
		if not mini.setup(file.substr(6), height):
			mini.free()
			return build(kind, OPTIONS[kind][1][0])
		var hm := Node3D.new()
		hm.add_child(mini)
		hm.set_meta("anim", null)
		hm.set_meta("hero", mini)
		return hm
	if file.begins_with("@rig:"):
		return _rigged(kind, file.substr(5), height)
	if file == "@beast":
		var beast = load("res://beast_rig.gd").new()
		if not beast.setup("", height):
			beast.free()
			return build(kind, OPTIONS[kind][1][0])
		var hb := Node3D.new()
		hb.add_child(beast)
		hb.set_meta("anim", null)
		hb.set_meta("hero", beast)
		return hb
	if file == "@dervish":   # (item_kit.gd)
		var dv := ItemKit.dervish()
		if dv == null:
			return build(kind, OPTIONS[kind][1][0])
		dv.set_meta("anim", null)
		dv.set_meta("hero", null)
		return dv
	var fixed := file.begins_with("@fixed:")
	var ps := _scene(file.trim_prefix("@fixed:"))
	if ps == null:
		return null
	var holder := Node3D.new()
	var under: PackedScene = _scene(str(o[4])) if o.size() > 4 else null   # whose skeleton and clips it wears
	var worn := under != null
	var m: Node3D = (under if worn else ps).instantiate()
	holder.add_child(m)
	if fixed:
		holder.set_meta("anim", null)
		holder.set_meta("hero", null)
		return holder
	var aabb := HeroModel._local_aabb(m)
	var s := height / maxf(aabb.size.y, 0.01)
	m.scale = Vector3.ONE * s
	m.position.y = -aabb.position.y * s

	if worn:   # (after measuring: mushrooms on top don't shrink the body)
		_wear(m, ps)
	var aps := m.find_children("*", "AnimationPlayer", true, false)
	var ap: AnimationPlayer = aps[0] if not aps.is_empty() else null
	holder.set_meta("anim", ap)
	holder.set_meta("hero", null)
	if ap != null:
		holder.set_meta("run", _find(ap, RUN))
		holder.set_meta("idle", _find(ap, IDLE))
		holder.set_meta("attack", _find(ap, ATTACK))
		holder.set_meta("death", _find(ap, DEATH))
		if kind == "hound":
			holder.set_meta("walk", _find(ap, ["Walk"]))
			var other := _find(ap, ["Idle_2"])
			if other != "":
				ap.get_animation(other).loop_mode = Animation.LOOP_LINEAR
		if kind == "spitter":
			_add_spit(ap, m.find_child("Skeleton3D", true, false) as Skeleton3D)
		for key in ["run", "idle", "walk"]:
			var n: String = holder.get_meta(key, "")
			if n != "":
				ap.get_animation(n).loop_mode = Animation.LOOP_LINEAR
		var r: String = holder.get_meta("run")
		if r != "":
			ap.play(r)
	return holder

## The toad's spit (it came with none and waved an arm, 2026-12-26): it rears back while its throat fills,
## and its head snaps forward as it lets go. Made once from its idle pose; all toads share it.
const SPIT_TIMES := [0.0, 0.26, 0.40, 0.48, 0.62, 0.9]   # (lets go at 0.40: enemy.gd SPIT_WINDUP)
const SPIT_TURNS := {"Torso": [0.0, -0.36, -0.42, 0.52, 0.34, 0.0], "Head": [0.0, -0.30, -0.38, 0.10, 0.12, 0.0],   # forward
	"UpperArm.L": [0.0, 0.55, 0.65, 0.75, 0.40, 0.0], "UpperArm.R": [0.0, 0.55, 0.65, 0.75, 0.40, 0.0]}
const SPIT_THROAT := [1.0, 1.22, 1.38, 0.88, 1.0, 1.0]
static func _add_spit(ap: AnimationPlayer, sk: Skeleton3D) -> void:
	var idle := _find(ap, IDLE)
	if idle == "" or sk == null or ap.has_animation("CharacterArmature|Spit"):
		return
	var from := ap.get_animation(idle)
	var rot := {}
	var out := Animation.new()
	out.length = SPIT_TIMES[-1]
	for t in from.get_track_count():
		var kind := from.track_get_type(t)
		var bone := String(from.track_get_path(t).get_concatenated_subnames())
		if kind == Animation.TYPE_ROTATION_3D:
			rot[bone] = from.rotation_track_interpolate(t, 0.0)
		var to := out.add_track(kind)
		out.track_set_path(to, from.track_get_path(t))
		if kind == Animation.TYPE_POSITION_3D:
			out.position_track_insert_key(to, 0.0, from.position_track_interpolate(t, 0.0))
		elif kind == Animation.TYPE_SCALE_3D and bone != "Neck":
			out.scale_track_insert_key(to, 0.0, from.scale_track_interpolate(t, 0.0))
		elif kind == Animation.TYPE_ROTATION_3D and not SPIT_TURNS.has(bone):
			out.rotation_track_insert_key(to, 0.0, rot[bone])
	for t in out.get_track_count():
		var bone := String(out.track_get_path(t).get_concatenated_subnames())
		if out.track_get_type(t) == Animation.TYPE_SCALE_3D and bone == "Neck":
			for i in SPIT_TIMES.size():
				out.scale_track_insert_key(t, SPIT_TIMES[i], Vector3.ONE * SPIT_THROAT[i])
		elif out.track_get_type(t) == Animation.TYPE_ROTATION_3D and SPIT_TURNS.has(bone):
			var over := Quaternion()   # how everything above this bone is turned
			var b := sk.get_bone_parent(sk.find_bone(bone))
			while b >= 0:
				over = Quaternion(rot.get(sk.get_bone_name(b), sk.get_bone_rest(b).basis.get_rotation_quaternion())) * over
				b = sk.get_bone_parent(b)
			var axis := (over.inverse() * Vector3.RIGHT).normalized()   # (the toad's own left-right line)
			for i in SPIT_TIMES.size():
				out.rotation_track_insert_key(t, SPIT_TIMES[i], (Quaternion(axis, SPIT_TURNS[bone][i]) * Quaternion(rot[bone])).normalized())
	ap.get_animation_library("").add_animation("CharacterArmature|Spit", out)

## A model with bones and clips of its own (tools/blender/enemy_rigs.py)
static func _rigged(kind: String, file: String, height: float) -> Node3D:
	var ps := _scene(file)
	if ps == null:
		return build(kind, OPTIONS[kind][1][0])
	var holder := Node3D.new()
	var m: Node3D = ps.instantiate()
	holder.add_child(m)
	if height > 0.0:
		m.scale = Vector3.ONE * (height / 1.7)
	var paint: String = RIG_PAINT.get(file, "")
	for mi: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
		if mi.name == RIG_OFF.get(kind, ""):
			mi.get_parent().remove_child(mi)
			mi.free()
		elif mi.name == paint:
			mi.material_override = _sac() if paint == "sac" else ItemKit.gear_mat(Color.WHITE, 1.05)
	var ap: AnimationPlayer = m.find_children("*", "AnimationPlayer", true, false)[0]
	holder.set_meta("anim", ap)
	holder.set_meta("hero", null)
	holder.set_meta("rig", true)
	holder.set_meta("run", "run")
	holder.set_meta("idle", "idle" if ap.has_animation("idle") else "run")
	holder.set_meta("attack", "bite" if ap.has_animation("bite") else "")
	holder.set_meta("death", "death")
	for n: String in [holder.get_meta("run"), holder.get_meta("idle")]:
		ap.get_animation(n).loop_mode = Animation.LOOP_LINEAR
	ap.play("run")
	return holder

## Swaps a model's meshes for the ones in `body`, on the model's own skeleton (skins bind by
## bone name), so all its clips keep working
static func _wear(m: Node3D, body: PackedScene) -> void:
	var sk: Skeleton3D = m.find_children("*", "Skeleton3D", true, false)[0]
	for mi in m.find_children("*", "MeshInstance3D", true, false):
		mi.get_parent().remove_child(mi)
		mi.free()
	var b := body.instantiate()
	for mi in b.find_children("*", "MeshInstance3D", true, false):
		mi.owner = null
		mi.get_parent().remove_child(mi)
		sk.add_child(mi)
		mi.transform = Transform3D.IDENTITY
		mi.skeleton = NodePath("..")
	b.free()

static func _find(ap: AnimationPlayer, wanted: Array) -> String:
	var all := ap.get_animation_list()
	for w in wanted:
		for a in all:
			if a == w or a.ends_with("|" + w):
				return a
	return ""

## Realistic human base + peasant clothes, tinted with fungus, a cap growing from the head
static func _sporebound(height: float) -> Node3D:
	var holder := Node3D.new()
	var hm := HeroModel.new()
	holder.add_child(hm)
	var map := {"idle": "Zombie_Idle", "run": "Zombie_Walk_Fwd", "jump": "Zombie_Idle", "slide": "Zombie_Idle", "dead": "Death01"}
	if not hm.setup("peasant_m" if randf() < 0.6 else "peasant_f", "", map, "Zombie_Scratch"):
		return null
	hm.scale = Vector3.ONE * (height / HeroModel.HEIGHT)
	for mi in hm.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var src: Material = mi.get_active_material(i)
			if src is StandardMaterial3D:
				mi.set_surface_override_material(i, _fungus(src))
	# mushroom cap and glowing spots growing out of the head
	var head := hm.skeleton.find_bone("Head")
	if head >= 0:
		var att := BoneAttachment3D.new()
		att.bone_name = "Head"
		hm.skeleton.add_child(att)
		var unit := 1.0 / maxf(hm._to_root(hm.skeleton).basis.get_scale().x * hm._root.scale.x, 0.0001)
		# "up" seen from the head bone (bone axes differ between rigs)
		var sk_up := (hm._to_root(hm.skeleton).basis.inverse() * Vector3.UP).normalized()
		var up := (hm.skeleton.get_bone_global_rest(head).basis.inverse() * sk_up).normalized()
		var side := up.cross(Vector3(0, 0, 1) if absf(up.z) < 0.9 else Vector3(1, 0, 0)).normalized()
		var b := Basis(side, up, side.cross(up)).orthonormalized()
		var cap := Gfx.part(Gfx.sphere(0.24 * unit), DungeonTheme.c("enemy_main"), up * 0.2 * unit, false, 0.4)
		cap.basis = b * Basis.from_scale(Vector3(1.0, 0.5, 1.0))
		att.add_child(cap)
		for k in 4:
			var a := k * TAU / 4.0
			var off := (side * cos(a) + b.z * sin(a)) * 0.15 * unit + up * 0.27 * unit
			att.add_child(Gfx.part(Gfx.sphere(0.035 * unit), DungeonTheme.c("boss_trim"), off, true))
	holder.set_meta("anim", null)
	holder.set_meta("hero", hm)
	return holder

static func _fungus(src: StandardMaterial3D) -> StandardMaterial3D:
	if not _fungus_mats.has(src):
		var m: StandardMaterial3D = src.duplicate()
		m.albedo_color = src.albedo_color * Color(0.62, 0.72, 0.66)
		m.rim_enabled = true
		m.rim = 0.4
		m.rim_tint = 0.6
		_fungus_mats[src] = m
	return _fungus_mats[src]
