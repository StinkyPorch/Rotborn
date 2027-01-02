class_name Enemy
extends CharacterBody3D
## kind: "grunt" (normal), "hound" (fast, fragile), "boss",
## "spitter" (keeps its distance and spits spores), "bloater" (slow, bursts when close),
## "boss2" (second boss: shot rings and summons spitters; every 20th round),
## "bug" (flying: circles overhead, then dives at you).
## Each kind wears its standard model from enemy_skins.gd. Classic
## shape models get a procedural run cycle per kind; real models play their own clips.

# ---- Tuning for the newer enemies (guesses for a playtest, edit freely) ----
const TunnelNet := preload("res://tunnels.gd")
const NavGrid := preload("res://nav_grid.gd")   # ground-floor pathing   # underground tunnels: waypoint() leads in and out
const Crowd := preload("res://crowd.gd")   # lists, spacing and animations shared by all of them
const Climb := preload("res://climb.gd")   # up walls, rocks and cliffs
const Ranged := preload("res://enemy_ranged.gd")   # sniper, mortar, spinner, spitfly and the shaman's curses
const SPIT_RANGE := 13.0       # spitters stop and shoot from this far
const SPIT_EVERY := 1.9        # (2026-12-21: spitters were too tame; was 2.6)
const SPIT_DAMAGE := 9.0      # (was 8)
const SPIT_SPEED := 16.0       # glob speed (was 10, easy to stroll out of the way)
const SPIT_LEAD_MIN := 0.45    # they always aim a bit ahead of you now (was none before round 15)
const BURST_RADIUS := 3.2      # bloater explosion reach
const BURST_DAMAGE := 15.0
const BLOAT_AT := 2.3          # this close it blows itself up...
const BLOAT_FUSE := 0.45       # ...and bursts after this long
const BOSS2_SUMMON_EVERY := 9.0
# Second boss (the Crystal Warden). 2026-12-20: it
# was far too slow and easy to dodge. It now surges when you're far, winds up each volley
# (stands still, flashes, rumbles: BOSS2_TELL), fires rings in pairs and aims shard fans
# ahead of where you're running. (Its walk speed is in main.gd _spawn_enemy.)
const BOSS2_RING_EVERY := 3.2  # seconds between rings of shots (was 4.0)
const BOSS2_RING_SHOTS := 14   # (was 10)
const BOSS2_RING_SPEED := 14.0 # (was 11)
const BOSS2_RING_FOLLOW := 0.45   # a second ring, turned half a gap, this long after the first
const BOSS2_AIM_EVERY := 2.4   # aimed shard fan between the rings
const BOSS2_AIM_SHOTS := 5
const BOSS2_AIM_SPREAD := 0.15 # radians between shards
const BOSS2_AIM_SPEED := 21.0
const BOSS2_AIM_DAMAGE := 12.0
const BOSS2_LEAD := 0.8        # share of your movement it aims ahead for (1 = perfect lead)
const BOSS2_TELL := 0.45       # wind-up before each volley
const BOSS2_SURGE := 1.5       # walks this much faster while its target is far...
const BOSS2_SURGE_FROM := 11.0 # ...more than this many metres away
const PACK_SURGE := 1.4        # the Pack Leader, between two attacks
const PACK_SURGE_FROM := 6.0

# Elites and mini bosses (rank 1 and 2, set by main.gd): bigger copies of a normal kind.
# Their health, speed and damage come from main.gd; these are looks and moves.
const ELITE_SCALE := 1.22
const MINI_SCALE := 1.75
const MINI_NAMES := {"hound": "The Pack Leader", "grunt": "The Rot Brute", "spitter": "The Spore Matron"}
const MINI_TELL := 0.45        # wind-up before a mini boss's slam or lunge
const MINI_SLAM_EVERY := 3.3   # Rot Brute: ground slam...
const MINI_SLAM_RADIUS := 4.5  # ...this far round it (a ring shows the reach during the wind-up)...
const MINI_SLAM_MULT := 1.3    # ...for this many times its touch damage
const HUNT_LEAP := 19.0        # the Pack Leader's hounds jump in this fast (hunt)...
const HUNT_TIRED := 0.8        # ...and are out of breath this long after
const MINI_SPIT_SHOTS := 3     # Spore Matron: globs per spit...
const MINI_SPIT_SPREAD := 0.22 # ...this many radians apart
const MINI_COINS := 8
const MINI_COINS_EXTRA := 3   # from mini bosses beyond the planned one
const MINI_XP := 6
# Melee swings (2026-12-21): damage used to land the instant you were in reach, measured centre
# to centre, so big enemies hit you from what looked like well clear of them. Now a swing
# starts a bit closer in and lands after a short windup, only if you're still close.
const SWING_TIME := 0.22     # windup before the hit lands (s)
const SWING_BIG := 0.4       # for big ones (bosses, mini bosses), easier to read
# (2026-12-26: it started at 0.9 of attack_range and slowed down for it, so whoever just kept walking was never bitten)
const SWING_START := 1.3      # a swing starts within this share of attack_range (mini bosses and bosses: SWING_START_BIG)...
const SWING_START_BIG := 1.1
const SWING_STEP := {"hound": 11.0}   # ...it throws itself after you meanwhile, this fast at least (m/s)...
const SWING_STEP_ANY := 6.0
const SWING_COMMIT := 0.08    # ...until this long before it lands...
const SWING_HOLD := 1.15      # ...and it lands if you're still within this share: a roll or a dash is out of it
const SWING_STAYED := 0.7     # (2026-12-29) whoever hasn't moved this far since it began doesn't get away by a hand's breadth
const REACH_UP := 2.3         # how much higher than its own feet it can hit (up at someone on a log or a cap)...
const REACH_UP_MINI := 2.8
const REACH_UP_BOSS := 3.6
const REACH_DOWN := 1.6       # ...and lower
var _swing_from := Vector3.ZERO
# Co-op XP (2026-12-21): the killer's drop is the biggest chunk; every other hero still
# standing gets this share of it straight away, wherever they are
const XP_SHARE := 0.3

# Flying bugs
const BUG_ALT := 3.2           # cruising height
const BUG_DIVE_RANGE := 7.5    # starts a dive when this close (flat distance)
const BUG_DIVE_TELL := 0.22    # hangs there with its wings up before it dives...
const BUG_DIVE_TIME := 1.4     # ...and gives up after this long
const BUG_DIVE_SPEED := 1.5    # times its normal speed while diving (2026-12-19: was 1.7)

const Moves := preload("res://mini_moves.gd")   # mini bosses, and what team size adds to boss fights
# Every big boss. hp and speed: main.gd _spawn_enemy (hp: times BOSS_HP_*). Who comes when: main.gd boss_of.
const BOSSES := {
	"boss": {"name": "", "hp": 1.5, "speed": 3.4, "col": Color(0.3, 0.88, 0.78)},   # (the Spore Matriarch: her name is DungeonTheme's)
	"boss2": {"name": "The Crystal Warden", "hp": 1.25, "speed": 3.4, "col": Color(0.45, 0.75, 1.0)},
	"boss3": {"name": "The Lantern Keeper", "hp": 1.2, "speed": 3.5, "col": Color(0.45, 1.0, 0.72)},   # (boss_tricks.gd)
	"king": {"name": "The Rot King", "hp": 1.9, "speed": 3.5, "col": Color(1.0, 0.42, 0.24)},
}
static func boss_name(id: String) -> String:
	return DungeonTheme.s("boss") if id == "boss" else str(BOSSES[id]["name"])


func flyer() -> bool:
	return kind == "bug" or kind == "spitfly" or kind == "ray"

func is_boss() -> bool:
	return BOSSES.has(kind)
## Looks come from DungeonTheme; stats and collision are the same in every theme.

var kind: String = "grunt"
var hp: float = 3.0
var max_hp: float = 3.0
var speed: float = 3.5
var touch_damage: float = 8.0
var power: float = 1.0          # damage multiplier from round scaling (main.gd _difficulty)
static var loot := 1.0          # chance each ordinary drop really falls (main.gd _set_loot)
static var team_dmg := 1.0      # co-op: on top of power, from main.gd TEAM_DMG (heroes in the run now)
var haste := 1.0                 # after someone in the tunnels (deep.gd)
static var omen_speed := 1.0     # omens (main.gd OMENS): this round's enemy speed and damage
static var omen_dmg := 1.0
var rank := 0                   # 0 normal, 1 elite, 2 mini boss (main.gd; set before it's added)
var pays := true                # false: came on top of the round's count (swarms, helpers, the risen): no loot, no experience (main.gd _set_loot)
var variant := ""               # "swarm": a small, weak, fast one (rounds_extra.gd); a mini boss: which one (mini_moves.gd MINIS)
var moves = null                # bosses and mini bosses, where they think: mini_moves.gd
var rage_t := 0.0               # >0: running down whoever is reviving a teammate (rounds_extra.gd)
const RAGE_SPEED := 1.4
const SWARM_SCALE := 0.7
const KIND_NAMES := {"grunt": "a Fungal Miner", "hound": "a Cave Crawler", "spitter": "a Spitter", "bloater": "a Bloater", "burrower": "a Burrower",
	"shaman": "a Shaman", "bug": "a Spore Moth", "lantern": "a Lantern"}
## What it is called when it gets you ("Felled by ...")
func called() -> String:
	if is_boss():
		return boss_name(kind)
	if title != "":
		return title
	return KIND_NAMES.get(kind, "a " + kind.capitalize()).replace("a ", "an Elite " if rank == 1 else "a ")

var title := ""                 # a mini boss's name
var lead := 0.0                 # spitters: share of your movement they aim ahead for (main.gd)
var attack_range: float = 1.7
var attack_delay: float = 0.8
var center_y: float = 1.0   # height shots aim at
var hit_r: float = 1.1      # size of the area shots can hit
var attack_cd: float = 0.0
var _swing_t := 0.0   # >0 while a melee swing winds up
var shoot_cd: float = 2.0
var summon_cd: float = 5.0
var target: Player            # the hero it's after: the nearest living one, looked at again every RETARGET_EVERY s
var last_hit_by: Player       # who gets the kill (and its coins, healing and on-kill upgrades)
var _retarget_t := 0.0
const RETARGET_EVERY := 2.0
var dead: bool = false
var blocked: bool = false   # stopped by something last frame?
var side: float = 1.0       # which way to sidestep around obstacles
var visual: Node3D
var base_scale: Vector3 = Vector3.ONE
var skin: Node3D             # chosen model (enemy_skins.gd) or null for the classic shapes
var _anim: AnimationPlayer
var _rigged := false         # its model has clips of its own (tools/blender/enemy_rigs.py)
var _walk_pace := 3.5        # m/s at which its walk plays at normal speed
var _wings: Array = []       # the plain moth's wing pivots (_animate flaps them)
var _hero_skin = null        # HeroModel or MeshyRig (both have set_state / attack)
var _gait_t := 0.0
var _own_pace := randf_range(0.92, 1.08)   # no two in step
var _attack_anim_t := 0.0
# bug state
var _dive := 0.0      # >0 while diving
var _retreat := 0.0   # >0 while pulling up after a dive
var _weave := 0.0
# Online co-op: on a joined player's screen enemies are copies (net_puppet) that move,
# turn and attack as the host reports; the host runs the real ones
var net_id := 0
var net_puppet := false
var net_pos := Vector3.ZERO
var net_yaw := 0.0
var net_attacks := 0
var net_missing := 0   # snapshots in a row it was left out of (joined screens)
static var _next_net_id := 0

# Baked body mesh per look + kind (see Gfx.bake). Built from the parts the first time.
static var _baked: Dictionary = {}
static var _flash_mat: ShaderMaterial   # white overlay shown for a moment when hit
var _flash_t := 0.0

func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON   # drawn smoothly between ticks
	reset_physics_interpolation.call_deferred()   # (once it's been put in place: no streak from the origin)
	add_to_group("enemies")
	collision_layer = 2
	# Crowd: enemies no longer collide with each other in the physics engine
	# (that cost grew with the square of the crowd). Spacing comes from _separation() instead.
	collision_mask = 1 | Player.HERO_LAYER   # ground, pillars and heroes only
	# A bit over the default 45: the top of a tunnel ramp has a 13 cm lip, which a hound's narrow
	# capsule meets at 47 degrees. It took that for a wall, so no hound could follow you down.
	floor_max_angle = deg_to_rad(52.0)
	floor_snap_length = 0.3   # (at the default 0.1 anything crossing the very top of a hill stopped dead there)
	if net_puppet:   # a copy: nothing to bump into
		collision_layer = 0
		collision_mask = 0
	else:
		_next_net_id = _next_net_id % 60000 + 1   # (sent as 16 bits: net_world.gd)
		net_id = _next_net_id
	side = 1.0 if randf() < 0.5 else -1.0
	max_hp = hp
	visual = Node3D.new()
	add_child(visual)
	# (first: the _build functions make plain shapes only when there's no model)
	skin = EnemySkins.build("thief") if variant == "thief" else EnemySkins.take(kind) if rank < 2 and not is_boss() else EnemySkins.build(variant if rank == 2 and EnemySkins.OPTIONS.has(variant) else kind)
	match kind:
		"hound":
			_build_hound()
		"boss":
			_build_boss()
		"boss2":
			_build_boss2()
		"boss3", "king":
			_build_trickster()
		"lantern":
			_build_lantern()
		"spitter":
			_build_spitter()
		"bloater":
			_build_bloater()
		"bug":
			_build_bug()
		"burrower":
			_build_burrower()
		"shaman":
			_build_shaman()
		"sniper", "mortar", "spinner", "spitfly", "ray":
			Ranged.body(self)
		_:
			_build_grunt(false)
	_gait_t = randf() * 10.0
	_weave = randf() * TAU
	if skin != null:   # the chosen model (collision and stats are the shapes')
		visual.add_child(skin)
		if flyer() and float(EnemySkins.option(kind, EnemySkins.choice(kind))[3]) > 0.0:   # flyers: center the model on the node (that's where shots aim)
			skin.position.y = -0.5 * float(EnemySkins.option(kind, EnemySkins.choice(kind))[3])
		visual.scale = Vector3.ONE   # model is already the right size (bosses too)
		base_scale = Vector3.ONE
		_anim = (skin.get_meta("anim") if skin.has_meta("anim") else null)
		_hero_skin = (skin.get_meta("hero") if skin.has_meta("hero") else null)
		if _hero_skin != null and "foe" in _hero_skin:   # (boss_rig.gd looks at heroes and shakes the ground)
			_hero_skin.foe = self
		_rigged = skin.has_meta("rig")
		if _rigged:
			_walk_pace = EnemySkins.RIG_PACE.get(kind, 3.5)
		if _hero_skin is HeroModel:
			_hero_skin.snap_state("run")
		elif _hero_skin != null:
			_hero_skin.set_state("run")
		if _anim != null and _anim.is_playing():
			_anim.seek(randf() * _anim.current_animation_length)
	elif kind != "lantern":
		_bake_visual()
	if Ranged.KINDS.has(kind):
		Ranged.dress(self)
	if rank > 0:
		_apply_rank()
	if affix != "":
		_apply_affix()
	if variant == "swarm":
		_resize(SWARM_SCALE)
	elif variant == "thief":
		touch_damage = 0.0
		attack_range = 0.0
		var look := THIEF.new()
		look.foe = self
		add_child(look)
	if rank == 2:
		Moves.dress(self)
	if AFFIXES.has(affix):
		BuffGrowth.dress(self)
	if not net_puppet and (rank == 2 or is_boss()):
		moves = Moves.new(self)
		if variant == "alpha":
			pack = PackLeader.new(self)
		if is_boss():
			arts = Arts.new(self)
		if kind == "boss3" or kind == "king":
			tricks = Tricks.new(self)
	_nav_big = is_boss() or (rank == 2 and kind in ["grunt", "bloater", "burrower"])
	for c in get_children():
		if c is CollisionShape3D and c.shape is CapsuleShape3D:
			body_r = c.shape.radius
	CharLight.mark(visual)
	if rank < 2 and not is_boss() and kind != "lantern":
		_grow()
	set_process(false)
	_flash.call_deferred(false)   # puts the outline on once the model is in place

## Elites and mini bosses: the same model and moves, scaled up (body, reach and hit box).
## Elites always carry a modifier and a gold outline; mini bosses get the bosses' red outline and a glow.
# Modifiers (2026-12-22; were elites only, with a ring, a bubble and a word): any enemy can carry
# one (main.gd MOD_*), and an elite always does. It shows as something grown on the enemy's head
# (buff_growth.gd). What each does:
#   fast      quicker, attacks sooner              shielded  soaks up half its health first
#   volatile  a circle where it dies, then a burst regen     heals until it's hit, and again soon after
#   vampiric  hits harder, its hits heal it        splitting two small ones when it dies
#   frost     its hits slow you
const AFFIXES := {"fast": [Color(1.0, 0.82, 0.15), "FAST"], "shielded": [Color(0.2, 0.42, 1.0), "SHIELDED"],
	"volatile": [Color(1.0, 0.33, 0.08), "VOLATILE"], "regen": [Color(0.2, 1.0, 0.3), "REGENERATING"],
	"vampiric": [Color(1.0, 0.05, 0.22), "VAMPIRIC"], "splitting": [Color(0.72, 0.25, 1.0), "SPLITTING"],
	"frost": [Color(0.4, 0.92, 1.0), "FROST"]}
const SPLITLING := "bit"        # what a splitting one leaves: not a modifier of its own
const FAST_SPEED := 1.35
const SHIELD_SHARE := 0.5
const REGEN_RATE := 0.05        # share of its health a second...
const REGEN_WAIT := 2.0         # ...after this long without a hit
const VAMP_DMG := 1.15
const VAMP_HEAL := 0.35         # share of its health per hit that lands
const SPLIT_INTO := 2
const SPLIT_HP := 0.3
const SPLIT_SCALE := 0.68
const FROST_SECS := 1.6         # (player.gd FROST_SLOW)
const VOLATILE_DELAY := 0.7
var affix := ""
var buff_growth: MeshInstance3D = null
var shield_broke := false
var shield := 0.0
var _regen_wait := 0.0
# ranged attacks (enemy_ranged.gd): the wind-up now running
var _wind_t := 0.0
var _wind_act := ""
var _wind_gap := 0.0
var _wind_aim := Vector3.FORWARD
var _spin_t := 0.0
var _spin_a := 0.0
var _spin_gap := 0.0
var _curse_cd := 2.0
var _rot_cd := 5.0

func _apply_affix() -> void:
	match affix:
		"fast":
			attack_delay *= 0.8
			if not net_puppet:   # (a copy is told its speed)
				speed *= FAST_SPEED
		"shielded":
			shield = hp * SHIELD_SHARE
		"vampiric":
			power *= VAMP_DMG
		SPLITLING:
			_resize(SPLIT_SCALE)

## A hit of its own landed on a hero (melee, a dive or a shot)
func _landed(p: Player) -> void:
	if dead:
		return
	match affix:
		"vampiric":
			hp = minf(max_hp, hp + max_hp * VAMP_HEAL)
			Fx.beam(get_parent(), p.global_position + Vector3(0, 1.0, 0), global_position + Vector3(0, center_y, 0), AFFIXES["vampiric"][0])
		"frost":
			p.frost(FROST_SECS)
			Fx.burst(get_parent(), p.global_position + Vector3(0, 1.0, 0), AFFIXES["frost"][0], 10, 3.0, 0.08)

func _regen(delta: float) -> void:
	_regen_wait -= delta
	if _regen_wait <= 0.0 and hp < max_hp:
		hp = minf(max_hp, hp + max_hp * REGEN_RATE * delta)

func _split() -> void:
	var par := get_parent()
	for i in SPLIT_INTO:
		var e := Enemy.new()
		e.kind = kind
		e.affix = SPLITLING
		e.pays = false
		e.target = target
		e.hp = max_hp * SPLIT_HP
		e.speed = speed * 1.1
		e.power = power * 0.7
		par.add_child(e)
		var a := TAU * i / SPLIT_INTO + rotation.y
		e.global_position = global_position + Vector3(cos(a), 0.0, sin(a)) * 0.5 + Vector3(0, 0.1, 0)
		e._knock = Vector3(cos(a), 0, sin(a)) * 3.5

func _apply_rank() -> void:
	_resize(MINI_SCALE if rank == 2 else ELITE_SCALE)
	if rank == 2:
		var glow := OmniLight3D.new()
		glow.light_color = Moves.MINIS[variant]["color"] if Moves.MINIS.has(variant) else DungeonTheme.c("boss_trim").lightened(0.35)
		glow.light_energy = 1.6
		glow.omni_range = 5.5
		glow.position.y = maxf(center_y, 1.0)
		add_child(glow)
		shoot_cd = 2.0
		if kind == "bloater":   # the Bilemother swings instead of bursting
			attack_range = 3.0

## Bigger or smaller all over: body, reach and hit box
func _resize(s: float) -> void:
	base_scale *= s
	visual.scale = base_scale
	center_y *= s
	hit_r *= s
	attack_range *= s
	for c in get_children():
		if c is CollisionShape3D and c.shape is CapsuleShape3D:
			var cap: CapsuleShape3D = c.shape.duplicate()
			cap.height = c.shape.height * s   # (first: a radius over half the height stretches the height, and
			cap.radius = c.shape.radius * s   # the Bilemother floated 0.9 m up on what that added)
			c.shape = cap
			c.position *= s

## It comes up out of the rot, or unfolds in the air, instead of just being there
const GROW := 0.38
var _grow_tw: Tween
func _grow() -> void:
	visual.scale = base_scale * 0.12
	_grow_tw = create_tween()
	_grow_tw.tween_property(visual, "scale", base_scale * Vector3(0.88, 1.14, 0.88), GROW * 0.6).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	_grow_tw.tween_property(visual, "scale", base_scale, GROW * 0.4).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)

# Swap the separate parts for one shared merged mesh (same look, far fewer draw calls)
func _bake_visual() -> void:
	var key := kind
	if _baked.has(key) and is_instance_valid(_baked[key]):
		for c in visual.get_children():
			if c.name.begins_with("wing_"):
				continue
			visual.remove_child(c)
			c.free()
		var mi := MeshInstance3D.new()
		mi.mesh = _baked[key]
		visual.add_child(mi)
		return
	var vs := visual.scale
	visual.scale = Vector3.ONE   # bake in the visual's own space; the boss scale stays on the node
	var keep: Array = visual.get_children().filter(func(c): return c.name.begins_with("wing_"))
	var out := Gfx.bake(visual, 0.0, keep)
	visual.scale = vs
	if out.size() >= 1:
		_baked[key] = out[0].mesh

func _make_shape(radius: float, height: float) -> void:
	var shape := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = radius
	cap.height = height
	shape.shape = cap
	shape.position.y = height * 0.5
	add_child(shape)

# Normal enemy. big = true builds the boss version (the boss scales it up 2.6x).
func _build_grunt(big: bool) -> void:
	if kind == "grunt" and rank < 2:
		touch_damage = 7.0   # (2026-12-26: was 8, but it steps into its swing now)
	_make_shape(1.5 if big else 0.6, 5.5 if big else 1.9)
	if skin != null:
		return
	var main_col := DungeonTheme.c("enemy_main")
	var dark := DungeonTheme.c("enemy_dark")
	var eye := DungeonTheme.c("enemy_eye")
	var trim := DungeonTheme.c("boss_trim")
	# shroomkin: walking mushroom with a glowing spotted cap
	var stalk := Gfx.cone(0.5, 1.6)
	stalk.top_radius = 0.35
	visual.add_child(Gfx.actor(stalk, dark, Vector3(0, 0.8, 0)))
	for sx in [-1.0, 1.0]:
		visual.add_child(Gfx.actor(Gfx.box(Vector3(0.22, 0.25, 0.3)), dark, Vector3(sx * 0.22, 0.12, 0.05)))
		var arm := Gfx.actor(Gfx.cyl(0.07, 0.7), dark, Vector3(sx * 0.5, 1.15, 0.1))
		arm.rotation.z = sx * 0.6
		visual.add_child(arm)
	var cap := Gfx.actor(Gfx.sphere(0.75), main_col, Vector3(0, 1.85, 0))
	cap.scale = Vector3(1.0, 0.55, 1.0)
	visual.add_child(cap)
	for k in 6:
		var a := k * TAU / 6.0 + 0.3
		visual.add_child(Gfx.actor(Gfx.sphere(0.09), trim, Vector3(cos(a) * 0.5, 2.05, sin(a) * 0.5), true))
	for sx in [-1.0, 1.0]:
		visual.add_child(Gfx.actor(Gfx.sphere(0.07), eye, Vector3(sx * 0.13, 1.4, 0.36), true))
	if big:   # a ring of smaller caps sprouting from the big one
		for k in 7:
			var a := k * TAU / 7.0
			var small_cap := Gfx.actor(Gfx.sphere(0.25), trim, Vector3(cos(a) * 0.6, 2.25, sin(a) * 0.6), true)
			small_cap.scale = Vector3(1.0, 0.5, 1.0)
			visual.add_child(small_cap)

# Fast, fragile enemy: a box dog with glowing shell plates and antennae
func _build_hound() -> void:
	_make_shape(0.4, 1.1)
	touch_damage = 5.0   # (2026-12-26: was 6, and most bites missed)
	attack_range = 1.5
	attack_delay = 0.6
	center_y = 0.6
	hit_r = 0.9
	if skin != null:
		return
	var eye := DungeonTheme.c("enemy_eye")
	var fur := Color(0.2, 0.25, 0.3)
	var dark := Color(0.1, 0.12, 0.15)
	visual.add_child(Gfx.actor(Gfx.box(Vector3(0.5, 0.5, 1.1)), fur, Vector3(0, 0.65, 0)))
	visual.add_child(Gfx.actor(Gfx.box(Vector3(0.38, 0.38, 0.42)), fur, Vector3(0, 0.85, 0.7)))
	visual.add_child(Gfx.actor(Gfx.box(Vector3(0.22, 0.2, 0.3)), dark, Vector3(0, 0.78, 1.0)))
	visual.add_child(Gfx.actor(Gfx.sphere(0.05), eye, Vector3(-0.1, 0.93, 0.9), true))
	visual.add_child(Gfx.actor(Gfx.sphere(0.05), eye, Vector3(0.1, 0.93, 0.9), true))
	for k in 3:
		visual.add_child(Gfx.actor(Gfx.box(Vector3(0.56, 0.08, 0.3)), DungeonTheme.c("boss_trim"), Vector3(0, 0.92, -0.35 + k * 0.33), true))
	for sx in [-1.0, 1.0]:
		var ant := Gfx.actor(Gfx.cyl(0.02, 0.5), dark, Vector3(sx * 0.1, 1.1, 1.0))
		ant.rotation.x = 0.7
		visual.add_child(ant)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			visual.add_child(Gfx.actor(Gfx.box(Vector3(0.14, 0.45, 0.14)), dark, Vector3(sx * 0.18, 0.22, sz * 0.4)))
	var tail := Gfx.actor(Gfx.box(Vector3(0.1, 0.1, 0.45)), dark, Vector3(0, 0.9, -0.7))
	tail.rotation.x = -0.5
	visual.add_child(tail)

func _build_boss() -> void:
	touch_damage = 25.0
	attack_range = 3.4
	attack_delay = 1.0
	center_y = 3.4
	hit_r = 2.3
	base_scale = Vector3.ONE * 2.6
	visual.scale = base_scale
	_build_grunt(true)

# Spore spitter: thin stalk, small cap, a tube mouth that glows. Same colors as grunts.
func _build_spitter() -> void:
	_make_shape(0.5, 1.7)
	attack_range = 0.0   # never melees
	shoot_cd = randf_range(1.0, SPIT_EVERY)
	if skin != null:
		return
	var main_col := DungeonTheme.c("enemy_main")
	var dark := DungeonTheme.c("enemy_dark")
	var eye := DungeonTheme.c("enemy_eye")
	var stalk := Gfx.cone(0.35, 1.5)
	stalk.top_radius = 0.18
	visual.add_child(Gfx.actor(stalk, dark, Vector3(0, 0.75, 0)))
	var cap := Gfx.actor(Gfx.sphere(0.55), main_col, Vector3(0, 1.6, 0))
	cap.scale = Vector3(1.0, 0.5, 1.0)
	visual.add_child(cap)
	var tube := Gfx.actor(Gfx.cyl(0.12, 0.45), eye, Vector3(0, 1.25, 0.35), true)
	tube.rotation.x = PI / 2.0
	visual.add_child(tube)
	for sx in [-1.0, 1.0]:
		visual.add_child(Gfx.actor(Gfx.sphere(0.06), eye, Vector3(sx * 0.12, 1.45, 0.25), true))
		visual.add_child(Gfx.actor(Gfx.box(Vector3(0.18, 0.2, 0.25)), dark, Vector3(sx * 0.18, 0.1, 0.05)))

# Bloater: a swollen puffball covered in glowing pores. Slow, tough, bursts.
func _build_bloater() -> void:
	_make_shape(0.8, 1.8)
	attack_range = 0.0   # does its damage by bursting
	center_y = 0.9
	hit_r = 1.3
	if skin != null:
		return
	var main_col := DungeonTheme.c("enemy_main")
	var trim := DungeonTheme.c("boss_trim")
	var dark := DungeonTheme.c("enemy_dark")
	var ball := Gfx.actor(Gfx.sphere(0.9), main_col.lerp(dark, 0.3), Vector3(0, 1.0, 0))
	ball.scale = Vector3(1.0, 0.9, 1.0)
	visual.add_child(ball)
	for k in 10:
		var a := k * TAU / 10.0
		var y := 0.7 + (k % 3) * 0.3
		visual.add_child(Gfx.actor(Gfx.sphere(0.12), trim, Vector3(cos(a) * 0.82, y, sin(a) * 0.82), true))
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			visual.add_child(Gfx.actor(Gfx.cyl(0.1, 0.3), dark, Vector3(sx * 0.4, 0.15, sz * 0.4)))

# Flying bug: spore moth. Body, head, two pairs of wings that flap (see _gait), glowing eyes.
func _build_bug() -> void:
	var cs := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 0.5
	cs.shape = sph
	add_child(cs)
	collision_mask = 0   # flies over pillars, walls and other enemies
	touch_damage = 4.0   # (2026-12-19: was 5, bugs were too strong)
	attack_range = 1.4
	attack_delay = 2.0   # (was 1.6)
	center_y = 0.0       # the body is at the node's own height
	hit_r = 0.85
	if skin != null:
		return
	var main_col := DungeonTheme.c("enemy_main")
	var trim := DungeonTheme.c("boss_trim")
	var eye := DungeonTheme.c("enemy_eye")
	var body := Gfx.actor(Gfx.sphere(0.22), main_col.darkened(0.3), Vector3(0, 0, -0.15))
	body.scale = Vector3(1.0, 0.9, 2.2)
	visual.add_child(body)
	visual.add_child(Gfx.actor(Gfx.sphere(0.17), main_col.darkened(0.45), Vector3(0, 0.03, 0.3)))
	for sx in [-1.0, 1.0]:
		visual.add_child(Gfx.actor(Gfx.sphere(0.05), eye, Vector3(sx * 0.1, 0.08, 0.42), true))
		var ant := Gfx.actor(Gfx.cyl(0.012, 0.35), main_col, Vector3(sx * 0.07, 0.22, 0.48))
		ant.rotation = Vector3(0.9, 0, -sx * 0.35)
		visual.add_child(ant)
	# wings live on pivots so they can flap (not baked)
	for sx in [-1.0, 1.0]:
		for k in 2:
			var piv := Node3D.new()
			piv.name = "wing_%s_%d" % ["l" if sx > 0 else "r", k]
			piv.position = Vector3(sx * 0.1, 0.12, 0.08 - k * 0.22)
			visual.add_child(piv)
			var w := MeshInstance3D.new()
			var q := SphereMesh.new()
			q.radius = 0.5
			q.height = 0.04
			q.radial_segments = 12
			q.rings = 2
			w.mesh = q
			w.scale = Vector3(1.0, 1.0, 0.55 - k * 0.12)
			w.position = Vector3(sx * 0.5, 0, 0)
			var wm := StandardMaterial3D.new()
			wm.albedo_color = Color(trim.r, trim.g, trim.b, 0.55)
			wm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			wm.emission_enabled = true
			wm.emission = trim
			wm.emission_energy_multiplier = 0.8
			wm.cull_mode = BaseMaterial3D.CULL_DISABLED
			w.material_override = wm
			w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			piv.add_child(w)

# The Lantern Keeper and the Rot King (boss_tricks.gd fights for them)
const Caves := preload("res://ring_caves.gd")
const Tricks := preload("res://boss_tricks.gd")
const SOUL_LANTERN := preload("res://soul_lantern.gd")
const THIEF := preload("res://thief.gd")
var errand := Vector3.INF      # walks here instead of at its hero, and hits nobody on the way (the thief: prototypes.gd)
var tricks = null
const Arts := preload("res://boss_arts.gd")
var arts = null                 # the big bosses' heavy attacks
const PackLeader := preload("res://pack_leader.gd")
var pack = null                 # how the Pack Leader fights
var stance := 0.0               # how close it is to breaking (0..1), and whether it is down or spent now: the boss bar
var stance_open := false
## A pose for one of those (meshy_rig.gd), on every screen
## The Warden and the Keeper bring their own weight, light and death (boss_motion.gd)
func _own() -> bool:
	return _hero_skin != null and _hero_skin.get("own_weight") == true

func art_pose(id: String, secs: float) -> void:
	if _hero_skin is MeshyRig:
		_hero_skin.pose(id, secs)
	elif rank == 2 and skin != null:
		_gesture(id, secs)
	if Net.is_host():
		get_parent().rounds._tell("pose", [net_id, id, secs])

## The mini bosses without bones to pose: the whole body does it, up and back and then down as the attack goes off
var _gest_tw: Tween
var _gest_end := 0              # (ms: hits don't rock it out of this)
func _gesture(id: String, secs: float) -> void:
	if _gest_tw != null:
		_gest_tw.kill()
	_gest_end = Time.get_ticks_msec() + int(secs * 1000.0) + 350
	_gest_tw = create_tween()
	var worn = skin.get_node_or_null("Worn")
	var g: Array = {   # turn, how high, how stretched: drawn back, and let go
		"puff": [Vector3(-0.12, 0, 0), 0.0, Vector3(1.28, 0.8, 1.28), Vector3(0.2, 0, 0), 0.12, Vector3(0.85, 1.25, 0.9)],
		"rear": [Vector3(-0.75, 0, 0), 0.25, Vector3(0.95, 1.0, 1.08), Vector3(0.28, 0, 0), 0.0, Vector3(1.15, 0.8, 1.05)],
		"flare": [Vector3(-0.7, 0, 0), 0.3, Vector3(1.25, 1.1, 1.0), Vector3(0.45, 0, 0), 0.0, Vector3(0.9, 1.0, 1.15)],
	}.get(id, [Vector3(-0.2, 0, 0), 0.55, Vector3(1.0, 1.1, 1.0), Vector3(0.22, 0, 0), 0.0, Vector3(1.05, 0.92, 1.05)])
	var y0 := skin.position.y if _skin_at == Vector3.INF else _skin_at.y
	for part in 3:
		var last := part == 2
		var d: float = [secs * 0.75, minf(0.13, secs * 0.25), 0.3][part]
		var ease_: int = [Tween.EASE_OUT, Tween.EASE_IN, Tween.EASE_IN_OUT][part]
		_gest_tw.tween_property(skin, "rotation", Vector3.ZERO if last else g[part * 3], d).set_ease(ease_).set_trans(Tween.TRANS_QUAD)
		_gest_tw.parallel().tween_property(skin, "position:y", y0 if last else y0 + g[part * 3 + 1], d).set_ease(ease_).set_trans(Tween.TRANS_QUAD)
		_gest_tw.parallel().tween_property(skin, "scale", Vector3.ONE if last else g[part * 3 + 2], d).set_ease(ease_).set_trans(Tween.TRANS_QUAD)
		if worn != null and variant == "prophet":   # its halo turns once round
			_gest_tw.parallel().tween_property(worn, "rotation:z", [0.9, 1.2, TAU][part], d)
	if worn != null and variant == "prophet":
		_gest_tw.tween_callback(func(): worn.rotation.z = 0.0)

# No build melts a boss (2026-12-24): only so much of its health can go in a second, however hard you hit. Up to
# PACE it all counts; past that a quarter, up to half as much again. While it is spent, on its knees or stunned
# (boss_arts.gd, boss_tricks.gd) more gets through.
const PACE := {"boss": 1.0 / 88.0, "boss2": 1.0 / 88.0, "boss3": 1.0 / 95.0, "king": 1.0 / 150.0}   # share of its health a second: a big boss...
const PACE_MINI := 1.0 / 22.0    # ...a mini boss
const PACE_OPEN := 2.2
const PACE_HELD := 2.5           # this many seconds' worth can go in one blow
var _give := 1.0                 # how full both are (1 = full)
var _give2 := 1.0
var _give_at := 0
func _armour(amount: float) -> float:
	var k := float(PACE.get(kind, PACE_MINI) if is_boss() else PACE_MINI) * max_hp
	var f := Engine.get_physics_frames()
	var secs := (f - _give_at) / float(Engine.physics_ticks_per_second)
	_give_at = f
	var wide: bool = arts != null and arts.open or pack != null and pack.open or tricks != null and _tell_t > 0.0 and _tell_act == ""
	_give = minf(1.0, _give + secs * (PACE_OPEN if wide else 1.0) / PACE_HELD)
	_give2 = minf(1.0, _give2 + secs * (PACE_OPEN if wide else 1.0) / PACE_HELD)
	var full := k * PACE_HELD
	var a := minf(amount, _give * full)
	_give -= a / full
	var b := minf((amount - a) * 0.25, _give2 * full * 0.5)
	_give2 -= b / (full * 0.5)
	return a + b
func _build_trickster() -> void:
	var king := kind == "king"
	touch_damage = 26.0 if king else 20.0
	attack_range = 4.7 if king else 3.3
	attack_delay = 1.1
	center_y = 4.4 if king else 3.0
	hit_r = 3.4 if king else 2.3
	_make_shape(1.8 if king else 1.4, 8.0 if king else 5.0)
	if skin == null:
		visual.add_child(Gfx.actor(Gfx.sphere(2.0), DungeonTheme.c("enemy_dark"), Vector3(0, 2.5, 0)))

func _build_lantern() -> void:
	touch_damage = 0.0
	attack_range = 0.0
	speed = 0.0
	center_y = 1.25
	hit_r = 1.0
	_make_shape(0.6, 2.2)
	var l = SOUL_LANTERN.new()
	l.foe = self
	visual.add_child(l)

## It has hidden its soul (boss_tricks.gd): a ghost of itself, and shots go straight through
var veiled := false
func set_veil(on: bool) -> void:
	if on == veiled:
		return
	veiled = on
	_flash(false)
	if _own():
		_hero_skin.veil(on)
		return
	for g in visual.find_children("*", "GeometryInstance3D", true, false):
		g.transparency = 0.66 if on else 0.0

# Second boss: a hulking crystal-studded golem (scaled up like the first boss)
func _build_boss2() -> void:
	touch_damage = 22.0
	attack_range = 3.2
	attack_delay = 1.0
	center_y = 3.0
	hit_r = 2.4
	shoot_cd = 2.5
	base_scale = Vector3.ONE * 2.4
	visual.scale = base_scale
	_make_shape(1.5, 5.5)
	if skin != null:
		return
	var main_col := DungeonTheme.c("enemy_dark")
	var trim := DungeonTheme.c("boss_trim")
	var eye := DungeonTheme.c("enemy_eye")
	visual.add_child(Gfx.actor(Gfx.box(Vector3(1.1, 0.9, 0.8)), main_col, Vector3(0, 1.4, 0)))
	visual.add_child(Gfx.actor(Gfx.box(Vector3(0.8, 0.5, 0.6)), main_col, Vector3(0, 0.75, 0)))
	visual.add_child(Gfx.actor(Gfx.box(Vector3(0.5, 0.45, 0.5)), main_col, Vector3(0, 2.1, 0.05)))
	for sx in [-1.0, 1.0]:
		visual.add_child(Gfx.actor(Gfx.box(Vector3(0.3, 0.6, 0.35)), main_col, Vector3(sx * 0.25, 0.3, 0)))
		var arm := Gfx.actor(Gfx.box(Vector3(0.35, 1.1, 0.4)), main_col, Vector3(sx * 0.8, 1.2, 0.05))
		arm.rotation.z = sx * 0.15
		visual.add_child(arm)
		visual.add_child(Gfx.actor(Gfx.sphere(0.07), eye, Vector3(sx * 0.12, 2.15, 0.3), true))
		for k in 3:
			var cr := Gfx.actor(Gfx.cone(0.12, 0.6 + k * 0.15), trim, Vector3(sx * (0.3 + k * 0.15), 2.0 + k * 0.05, -0.25 + k * 0.1), true)
			cr.rotation = Vector3(-0.3, 0, -sx * (0.3 + k * 0.2))
			visual.add_child(cr)
	visual.add_child(Gfx.actor(Gfx.sphere(0.22), eye, Vector3(0, 1.45, 0.42), true))   # glowing core

## A joined player's copy: glide to where the host has it, play its walk and attacks
func _net_follow(delta: float) -> void:
	var k := 1.0 - exp(-12.0 * delta)
	var before := global_position
	if global_position.distance_to(net_pos) > 10.0:
		global_position = net_pos
	else:
		global_position = global_position.lerp(net_pos, k)
	rotation.y = lerp_angle(rotation.y, net_yaw, k)
	var moved := Vector2(global_position.x - before.x, global_position.z - before.z).length() / maxf(delta, 0.001)
	if flyer():   # (2026-12-26: its wings stood still here)
		_animate(delta, true)
	else:
		_animate(delta, moved > 0.3 or net_climb == 1)
		_climb_look(delta)

## Joined screens: the host says it took a hit (numbers and sparks come from the host)
func net_hit_flash() -> void:
	_react()
	_flash(true)

## Joined screens: the host says it died (its sound, sparks and drops come from the host)
func net_die() -> void:
	if dead:
		return
	dead = true
	remove_from_group("enemies")
	_leave_corpse()
	queue_free()

# A crowd's pace (was "far ones think every second or third tick"): an enemy looks
# around and decides (_think) every tick only while something is happening to it. Otherwise it
# decides every 2nd to 5th tick, the nearer the more often, and in between just walks on the way
# it was going. Wind-ups still end on their exact tick, and a hit makes it think at once.
# On open ground (nav_grid.gd: flat, nothing near) it walks without the physics engine at all,
# out of the physics space (_step); near walls, slopes and heroes it's an ordinary body again.
const PACE_FROM := 24      # this many alive
const PACE_NEAR := 5.0     # metres from its hero: every 2nd tick up to here...
const PACE_MID := 11.0     # ...every 3rd up to here...
const PACE_FAR := 20.0     # ...every 4th up to here, every 5th past it
const PACE_CROWD := 90
const GAIT_NEAR := 22.0    # walks that are moved by code move every tick up to here
const TICK := 1.0 / 60.0
var _wait := 0             # ticks until it thinks again
var _owed := 0.0           # time since it last did
var _near := false
var _close := true
var _coast := Vector3.ZERO # how it moves meanwhile
var _dt := TICK            # the time this think covers
var _slot := -1            # its place in crowd.gd's lists
var _light := false        # walking on open ground: not in the physics space
# worked out once, on its first think (_prep): asked for all the time
var _prepped := false
var _flies := false
var _is_boss := false
var _stands_off := false   # keeps its distance (enemy_ranged.gd, shaman)
var _can_light := false
var _gaits := false        # its walk is moved by code (_animate): every tick when it's near
var _was_moving := -1      # the model's state: -1 not told yet
var _act := 0              # what it does besides walking and swinging
enum { ACT_NONE, ACT_BOSS, ACT_BOSS2, ACT_TRICKS, ACT_SPIT, ACT_BLOAT, ACT_SHAMAN, ACT_RANGED }

func _prep() -> void:
	_prepped = true
	_flies = flyer()
	_is_boss = is_boss()
	_stands_off = Ranged.KINDS.has(kind) or kind == "shaman"
	_can_light = not _flies and not _is_boss and rank < 2 and body_r < 0.95
	_act = {"boss": ACT_BOSS, "boss2": ACT_BOSS2, "boss3": ACT_TRICKS, "king": ACT_TRICKS, "spitter": ACT_SPIT, "bloater": ACT_BLOAT, "shaman": ACT_SHAMAN,
		"sniper": ACT_RANGED, "mortar": ACT_RANGED, "spinner": ACT_RANGED}.get(kind, ACT_NONE)
	_gaits = _hero_skin == null and (_anim == null or kind == "spitter")
	if _flies or net_puppet:   # they bump into nothing
		PhysicsServer3D.body_set_space(get_rid(), RID())
	for c in get_children():   # the shape goes onto the body itself: one node fewer to move
		if c is CollisionShape3D:
			var xf: Transform3D = c.transform
			var shape: Shape3D = c.shape
			remove_child(c)
			c.free()
			if not _flies and not net_puppet:
				var o := create_shape_owner(self)
				shape_owner_add_shape(o, shape)
				shape_owner_set_transform(o, xf)
	Crowd.animate(self)

func _physics_process(delta: float) -> void:
	if dead:   # killed earlier this same frame (it's only freed at the end of it): no last hit
		return
	if kind == "lantern":   # (it stands where it grew)
		return
	if _wait > 0:
		_wait -= 1
		_owed += delta
		if _coast != Vector3.ZERO:
			position += _coast * delta
		if _gaits and _near:
			_animate(delta, _was_moving == 1)
		return
	if not _prepped:
		_prep()
	if net_puppet:
		_net_follow(delta)
		return
	_dt = delta + _owed
	_owed = 0.0
	_think(_dt)

## Ticks to skip after this think, d metres from its hero. Not while anything is going on.
func _pace(d: float) -> void:
	_coast = Vector3.ZERO
	_near = d < GAIT_NEAR
	_close = d < PACE_MID
	if Crowd.n < PACE_FROM or rank == 2 or _is_boss or climbing or sliding or rage_t > 0.0 or _hunt_t > 0.0 or _lunge_t > 0.0 \
			or _tell_t > 0.0 or _spin_t > 0.0 or _spit_wind > 0.0 or _erupt_t > 0.0 or _chan_t > 0.0:
		return
	var gap := 1 if d < PACE_NEAR else (2 if d < PACE_MID else (3 if d < PACE_FAR else 4))
	var ends := maxf(_swing_t, _wind_t)
	if ends > 0.0:   # winding up: there on the tick it ends
		gap = mini(1, ceili(ends / TICK - 0.01) - 1)
	elif _flies:
		if _dive > 0.0:
			return
	elif not _light:
		if not is_on_floor():
			return
		gap = 1   # (near walls: not far without looking)
	elif d < attack_range + 1.5 and attack_cd > 0.0 and attack_cd < 0.1:
		gap = mini(1, ceili(attack_cd / TICK) - 1)
	if Crowd.n > PACE_CROWD and ends <= 0.0:   # a real swarm: a tick more
		gap += 1
	if _knock != Vector3.ZERO:
		gap = mini(gap, 1)
	if gap > 0:   # (each on its own ticks, so they spread out)
		gap -= (Engine.get_physics_frames() + net_id) % (gap + 1)
	_wait = maxi(gap, 0)
	_coast = velocity
	if not _flies:
		_coast.y = 0.0
	if _coast.length_squared() < 0.0004:
		_coast = Vector3.ZERO

## One tick of walking at `velocity`: over open ground just there, else through the physics engine.
## True if something was in the way (_wall_n: which way that faces).
var _wall_n := Vector3.ZERO
func _step() -> bool:
	var here := position
	var grid = NavGrid.current
	if _can_light and grid != null and (_light or is_on_floor()):
		var x := here.x + velocity.x * TICK
		var z := here.z + velocity.z * TICK
		var y: float = grid.bare_y(Vector3(x, 0.0, z), body_r)   # (INF where it isn't open)
		if absf(y - here.y) < 0.07:
			var hit := false
			var reach := body_r + HERO_R
			for h in Crowd.hero_at:   # heroes are solid: round them, not through
				var ox := x - h.x
				var oz := z - h.z
				if ox < reach and ox > -reach and oz < reach and oz > -reach and absf(h.y - y) < 1.9:
					var gap := sqrt(ox * ox + oz * oz)
					if gap < reach and gap > 0.01:
						ox /= gap
						oz /= gap
						var out := minf(reach - gap, 0.1)
						x += ox * out
						z += oz * out
						_wall_n = Vector3(ox, 0.0, oz)
						hit = true
			if not _light:
				_light = true
				PhysicsServer3D.body_set_space(get_rid(), RID())
			if x != here.x or z != here.z or y != here.y:
				position = Vector3(x, y, z)
			return hit
	_heavy()
	if velocity.length_squared() < 0.0004 and is_on_floor():   # standing still
		return false
	move_and_slide()
	if is_on_wall():
		_wall_n = get_wall_normal()
		return true
	return false
const HERO_R := 0.45

## Back in the physics space
func _heavy() -> void:
	if _light:
		_light = false
		PhysicsServer3D.body_set_space(get_rid(), get_world_3d().space)

## Heroes' hits that push it bodily (it stops at walls)
func shove(by: Vector3) -> void:
	_heavy()
	if _flies and _prepped:
		position += by
	else:
		move_and_collide(by)
	_wait = 0

const TURN := 13.0             # radians a second a common one turns at (it snapped round in one tick)
const TURN_FAST := 9.0         # ...on four legs
func _face(yaw: float) -> void:
	var by := angle_difference(rotation.y, yaw)
	if absf(by) > 0.004:
		if _can_light:
			by = clampf(by, -_turn_most, _turn_most)
		rotation.y += by
var _turn_most := 9.0          # how far it may turn in this think

func _think(delta: float) -> void:
	_turn_most = (TURN_FAST if kind == "hound" else TURN) * delta
	if affix == "regen":
		_regen(delta)
	_retarget_t -= delta
	if _retarget_t <= 0.0 or target == null or not is_instance_valid(target) or target.is_dead:
		_retarget_t = RETARGET_EVERY
		var t := Player.nearest_living(get_tree(), global_position)
		if t != null:
			target = t
		if target == null or not is_instance_valid(target) or target.is_dead:
			return   # everyone is down
	Crowd.refresh(get_tree())
	if rage_t > 0.0:
		rage_t -= delta
	if dazed > 0.0:   # stands there with its head ringing (ledge_marks.gd)
		dazed -= delta
		velocity = Vector3.ZERO
		_swing_t = 0.0
		attack_cd = maxf(attack_cd, 0.5)
		_animate(delta, false)
		return
	if scared > 0.0:   # off, away from the heroes (nothing does this at the moment)
		scared -= delta
		if _flies:   # (_fly backs off by itself then)
			_dive = 0.0
			_wind_t = 0.0
			_retreat = maxf(_retreat, 0.2)
		elif not climbing and not burrowed and _tell_t <= 0.0 and _lunge_t <= 0.0 and _spin_t <= 0.0 and _erupt_t <= 0.0 and _chan_t <= 0.0:
			_run_off(delta)
			return
	if moves != null:
		moves.tick(delta)
	if arts != null and arts.tick(delta) or pack != null and pack.tick(delta):
		return
	var here := global_position
	var hero := target.global_position
	if _flies:
		_fly(delta)
		_animate(TICK if _near else delta, true)
		_pace(Vector2(hero.x - here.x, hero.z - here.z).length())
		return
	if climbing:   # up a wall, a rock or the cliff (climb.gd)
		Climb.tick(self, delta)
		_climb_look(delta)
		return
	var to_player := Vector3(hero.x - here.x, 0.0, hero.z - here.z)
	var d := to_player.length()
	# Walk to the player (or cut them off if they run in circles)
	_track_kiting(get_tree())
	var goal := _cut_off_goal(d) if target.circling else hero
	if _hunt_t > 0.0:
		_hunt_t -= delta
		goal = Vector3(hero.x + _hunt_off.x, hero.y, hero.z + _hunt_off.z)
	if errand != Vector3.INF:
		goal = errand
	if _light and target.on_open:   # both out in the open: no tunnels or climbs to think of
		_at_foot = false
	else:
		if TunnelNet.current != null and (target.below or not _light and TunnelNet.current.underground(here)):   # either of you in the tunnels: by the holes and corridors
			goal = TunnelNet.current.waypoint(here, goal)
		if Caves.current != null and (here.y > 11.8 or hero.y > 11.8):   # the caves up there
			goal = Caves.current.next(here, goal)
		if not Climb.is_up(self, goal):
			_at_foot = false
		else:
			goal = Climb.floor_goal(self, goal)
	if NavGrid.current != null and _lunge_t <= 0.0:   # across the floor: round logs, ruins and rocks (nav_grid.gd)
		goal = NavGrid.current.steer(self, goal, delta)
	var to := Vector3(goal.x - here.x, 0.0, goal.z - here.z)
	var gd := to.length()
	var dir := to / gd if gd > 0.01 else Vector3.ZERO
	var fleeing := false
	var hold := _act == ACT_SPIT and d < SPIT_RANGE and _sees_player(delta)
	if _stands_off:   # stays back: holds at range, backs off if you close in
		var stand: Array = Ranged.stand(self)   # [holds from here, backs off from here]
		if d < stand[1] and d > 0.01 and _sees_player(delta):
			dir = -to_player / d
			fleeing = true
		else:
			hold = d < stand[0] and _sees_player(delta)
	if _at_foot or blocked or _stuck_n >= 2 or _leap_wait != 0.0:
		if not hold and not fleeing and _tell_t <= 0.0 and _lunge_t <= 0.0 and _swing_t <= 0.0 and _wind_t <= 0.0 \
				and Climb.watch(self, hero if _at_foot else goal, delta):
			return
	else:
		_climb_cd -= delta
	if _detour_t > 0.0:   # keep sliding along whatever was in the way for a moment
		_detour_t -= delta
		dir = (_detour_dir * 0.85 + dir * 0.15).normalized()
	elif blocked:   # walk around pillars, rocks and other enemies instead of pushing into them
		var n := _wall_n
		n.y = 0.0
		if n.length() > 0.1 and dir.dot(n) < -0.05:
			n = n.normalized()
			var t := n.cross(Vector3.UP)
			var along := t.dot(dir)
			if absf(along) < 0.2:   # hit it head-on: go round our usual side
				t *= side
			elif along < 0.0:
				t = -t
			_detour_dir = (t + n * 0.25).normalized()
			_detour_t = 0.35
			dir = _detour_dir
		else:
			dir = (dir + dir.cross(Vector3.UP) * side).normalized()
	var chill_k := _chill_mult()
	var move := 0.0 if (hold or _spit_wind > 0.0 or _tell_t > 0.0 or _wind_t > 0.0 or _spin_t > 0.0 or _tired > 0.0 or _chan_t > 0.0) else speed * chill_k * _hop_speed() * omen_speed
	if _is_boss:
		if _act == ACT_BOSS2 and d > BOSS2_SURGE_FROM:
			move *= BOSS2_SURGE
		elif _act == ACT_BOSS:
			if d > M_SURGE_FROM:
				move *= M_SURGE * (1.15 if _phase >= 3 else 1.0)
			_tick_pools(delta)
		elif _act == ACT_TRICKS:
			if veiled:
				move *= 0.45
			elif d > M_SURGE_FROM:
				move *= M_SURGE
			_tick_pools(delta)
	elif pack != null and d > PACK_SURGE_FROM:   # (faster than you run: there is no walking away from a wolf)
		move *= PACK_SURGE
	if _tired > 0.0:
		_tired -= delta
	if _hunt_t > 0.0:   # to its place round the prey, and waits there
		move = minf(maxf(speed, 9.5) * chill_k * omen_speed * 1.15, gd * 5.0)
	if _lunge_t > 0.0:   # a hound jumping in (or the Matriarch's charge): straight on, fast
		_lunge_t -= delta
		dir = _lunge_dir
		move = (speed * M_CHARGE_SPEED if _is_boss else HUNT_LEAP) * chill_k * omen_speed
		if _lunge_t <= 0.0 and not _is_boss:
			_tired = HUNT_TIRED
		if not _charge_hit:
			for p in Player.living(get_tree()):
				var off: Vector3 = p.global_position - global_position
				if Vector2(off.x, off.z).length() < hit_r + (1.0 if _is_boss else 0.6) and absf(off.y) < 2.5:
					_charge_hit = true
					p.add_trauma(0.6 if _is_boss else 0.2)
					p.hurt(_hit_power() * (M_CHARGE_DMG if _is_boss else touch_damage * 1.3), self)
	var near_up := absf(hero.y - here.y) < 1.4
	if near_up and _lunge_t <= 0.0 and _hunt_t <= 0.0 and _tired <= 0.0 and attack_range > 0.0:   # in reach: stands and swings (fast ones ran past you, slid round you and never landed a hit; 2026-12-22)
		if d < attack_range * 0.75:
			move = 0.0
		elif _swing_t > 0.0:
			move = maxf(move, SWING_STEP.get(kind, SWING_STEP_ANY) * chill_k) if _swing_t > SWING_COMMIT else move * 0.5
	if kind == "burrower":
		move = _burrow_move(delta, d, move)
	_stuck_clock += delta
	if _stuck_clock >= 0.6:
		_check_stuck(dir, move, d)
	var push := _separation()
	if _knock == Vector3.ZERO:
		velocity.x = dir.x * move + push.x
		velocity.z = dir.z * move + push.y
	else:
		var kick := _knock.length()
		move *= 1.0 - clampf(kick / 5.0, 0.0, 0.6)   # slowed while being knocked back (2026-12-21: was stopped dead)
		velocity.x = dir.x * move + _knock.x + push.x
		velocity.z = dir.z * move + _knock.z + push.y
		_knock = _knock.move_toward(Vector3.ZERO, kick * KNOCK_DECAY * delta + 0.5 * delta)
	_break_cd -= delta
	if _light or is_on_floor():
		velocity.y = 0.0
		sliding = false
	else:
		velocity.y -= 24.0 * delta
		sliding = velocity.y < -4.0
		if sliding:   # down the cliff or off a rock: along it, not in a wide arc
			velocity = Vector3(velocity.x * SLIDE_HUG, maxf(velocity.y, -SLIDE_SPEED), velocity.z * SLIDE_HUG)
	blocked = _step() and not (near_up and d < attack_range)   # (your hero isn't something to walk round)
	var moving := move > 0.01 and velocity.x * velocity.x + velocity.z * velocity.z > 0.09
	if _gaits:
		_animate(TICK if _near else delta, moving)
	elif int(moving) != _was_moving or _attack_anim_t > 0.0 or _on_slope or _hero_skin != null and not _light:   # (the model is told when something changes)
		_animate(delta, moving)
	if sliding or _tilt != 0.0:
		_climb_look(delta)
	if hold or _wind_t > 0.0:
		_face(atan2(to_player.x, to_player.z))   # face the player while shooting
	elif dir.length_squared() > 0.0001:
		_face(atan2(dir.x, dir.z))
	attack_cd -= delta
	if _swing_t > 0.0 or pack == null and attack_cd <= 0.0 and d < attack_range * SWING_START and _hunt_t <= 0.0 and _lunge_t <= 0.0 and _tell_t <= 0.0 and _tired <= 0.0:
		_melee(delta, d)
	if _tell_t > 0.0:   # winding up a slam, a lunge or a volley
		_tell_t -= delta
		if _tell_t <= 0.0:
			_release(_tell_act)
	if rank == 2 and kind == "grunt":
		_mini_attacks(delta, d)
	match _act:
		ACT_NONE:
			pass
		ACT_BOSS:
			_boss1_attacks(delta, d)
		ACT_BOSS2:
			_boss2_attacks(delta)
		ACT_TRICKS:
			if _rain_t > 0.0:
				_rain_t -= delta
				if _rain_t <= 0.0:
					_m_rain_land()
			tricks.tick(delta, d)
		ACT_SPIT:
			shoot_cd -= delta
			if shoot_cd <= 0.0 and d < SPIT_RANGE + 2.0:
				shoot_cd = SPIT_EVERY * (0.7 if rank == 2 else 1.0)
				_spit()
		ACT_BLOAT:
			if _wind_t > 0.0:   # blowing up
				_wind_t -= delta
				if _wind_t <= 0.0:
					die()
					return
			elif rank < 2 and d < BLOAT_AT and absf(hero.y - here.y) < REACH_UP:   # (2026-12-26: burst at once, with no warning)
				_wind_t = BLOAT_FUSE
				act("swell")
				Fx.warn(get_parent(), here, BURST_RADIUS, DungeonTheme.c("boss_trim"), BLOAT_FUSE)
				Sfx.play("swell", -4.0, 1.0, global_position)
		ACT_SHAMAN:
			_shaman_tick(delta)
			Ranged.shaman(self, delta, d)
		ACT_RANGED:
			Ranged.tick(self, delta, d)
	_pace(d)

## Swings and the gate (walking, or hanging on a wall beside you: climb.gd)
func _reaches(up: float) -> bool:
	if up < 0.0:
		return -up < (3.4 if _is_boss else 2.2 if rank == 2 else REACH_DOWN)
	return up < (REACH_UP_BOSS if _is_boss else REACH_UP_MINI if rank == 2 else REACH_UP)

func _melee(delta: float, d: float) -> void:
	if _swing_t > 0.0:   # mid-swing: it lands only if you're still there (step or dash out to dodge it)
		_swing_t -= delta
		if _swing_t <= 0.0 and is_instance_valid(target) and not target.is_dead and _reaches(target.global_position.y - global_position.y) \
				and (d < attack_range * SWING_HOLD or d < attack_range * (SWING_START + 0.1) and target.global_position.distance_squared_to(_swing_from) < SWING_STAYED * SWING_STAYED):
			var before := target.hp
			if rank == 2:
				target.no_cover()
			target.hurt(_hit_power() * (float(pack.DMG["bite"]) if pack != null else touch_damage), self)   # (the Pack Leader hanging on a wall bites as hard as on the floor)
			if target.hp < before:
				_landed(target)
	elif d < attack_range * (SWING_START_BIG if _is_boss or rank == 2 else SWING_START) and attack_cd <= 0.0 and not burrowed and _erupt_t <= 0.0 and _reaches(target.global_position.y - global_position.y):
		_swing_from = target.global_position
		_swing_t = SWING_BIG if hit_r >= 1.5 else SWING_TIME
		attack_cd = attack_delay + _swing_t
		_play_attack()

# ---- Crowd: soft spacing from a shared grid (crowd.gd) ----
const SEP_EVERY := 3           # recompute the push every 3rd physics frame...
const SEP_FAR := 6             # ...or every 6th, further than PACE_MID from its hero
const SEP_MAX_NEIGHBORS := 10  # stop after this many overlaps (a dense crowd doesn't need more)
const SEP_STRENGTH := 6.0      # push speed when fully overlapping (guess)

var _sep_push := Vector2.ZERO
var _sep_at := -9
func _separation() -> Vector2:
	var f := Engine.get_physics_frames()
	if _sep_at >= 0 and f - _sep_at < (SEP_EVERY if _close else SEP_FAR) or _slot < 0:
		return _sep_push
	_sep_at = f if _sep_at >= 0 else f - net_id % SEP_EVERY   # (not all in the same tick)
	Crowd.sep_grid(get_tree())
	if _slot >= Crowd.n:   # (just taken off the list)
		return Vector2.ZERO
	_sep_push = Crowd.push(_slot, position, SEP_MAX_NEIGHBORS) * SEP_STRENGTH * (0.3 if _is_boss or rank == 2 else 1.0)
	return _sep_push

# ---- Circle kiting (2026-12-20): heroes who run round in circles get cut off ----
# Each hero's heading is sampled every KITE_SAMPLE s. A steady turn one way (smoothed turn
# rate over KITE_TURN rad/s while moving faster than KITE_SPEED) counts as circling. Then a
# share of the enemies after that hero (CUT_SHARE_*) stop chasing its back and head for the
# spot on its circle where they'd meet it; the rest keep chasing, so it gets flanked.
# Zigzags and single sharp turns cancel out or fade (the turn rate is capped per sample).
const KITE_SAMPLE := 0.1
const KITE_SMOOTH := 2.5       # seconds of smoothing on the turn rate
const KITE_RATE_CAP := 1.2     # rad/s: a single sample counts for at most this
const KITE_TURN := 0.22        # rad/s of steady turning that counts as circling
const KITE_SPEED := 3.5        # m/s: slower than this isn't kiting
const CUT_SHARE_SOLO := 0.4    # share of enemies that cut you off (bosses always do)...
const CUT_SHARE_TEAM := 0.6    # ...with two or more heroes up
const CUT_NEAR := 4.5          # this close, everyone just goes for you
const CUT_MAX_ANGLE := 2.0     # radians: furthest round the circle a cutter aims ahead
static var _kite: Dictionary = {}   # hero instance id -> heading tracker
static var _kite_frame := -1
static var _kite_team := 1          # living heroes

static func _track_kiting(tree: SceneTree) -> void:
	var f := Engine.get_physics_frames()
	if f == _kite_frame:
		return
	var stale := _kite_frame < 0 or f - _kite_frame > 30   # nobody walked for a while: start over
	var dt := float(f - _kite_frame) / float(Engine.physics_ticks_per_second)
	_kite_frame = f
	var heroes := Crowd.heroes
	_kite_team = heroes.size()
	var keep := {}
	for p in heroes:
		var id: int = p.get_instance_id()
		var pos: Vector3 = p.global_position
		var k = null if stale else _kite.get(id)
		if k == null:
			k = {"from": pos, "acc": 0.0, "head": 0.0, "moving": false, "turn": 0.0, "spd": 0.0, "vel": Vector3.ZERO}
		else:
			k["acc"] += dt
			if k["acc"] >= KITE_SAMPLE:
				var v: Vector3 = (pos - k["from"]) / k["acc"]
				v.y = 0.0
				var spd := v.length()
				var a := 1.0 - exp(-k["acc"] / KITE_SMOOTH)
				if spd > 1.0 and spd < 20.0:   # (faster: a dash or a teleport, not running)
					var head := atan2(v.x, v.z)
					var rate := 0.0
					if k["moving"]:
						rate = clampf(wrapf(head - k["head"], -PI, PI) / k["acc"], -KITE_RATE_CAP, KITE_RATE_CAP)
					k["turn"] = lerpf(k["turn"], rate, a)
					k["head"] = head
					k["moving"] = true
					k["vel"] = v
				elif spd <= 1.0:
					k["turn"] = lerpf(k["turn"], 0.0, a)
					k["moving"] = false
				k["spd"] = lerpf(k["spd"], minf(spd, 12.0), a)
				k["from"] = pos
				k["acc"] = 0.0
		keep[id] = k
		p.circling = k["moving"] and k["spd"] >= KITE_SPEED and absf(k["turn"]) >= KITE_TURN
	_kite = keep

## Which way a running hero is about to be going (zero while they stand or stroll)
static func run_ahead(p) -> Vector3:
	var k = _kite.get(p.get_instance_id())
	if k == null or not k["moving"] or k["spd"] < KITE_SPEED:
		return Vector3.ZERO
	return (k["vel"] as Vector3).normalized().rotated(Vector3.UP, clampf(k["turn"] * 1.5, -1.2, 1.2))

## Where to walk: the target itself, or (cutters, while it circles) the spot on its circle
## where we'd meet it
func _cut_off_goal(d: float) -> Vector3:
	var tp := target.global_position
	if kind == "spitter" or kind == "shaman" or Ranged.KINDS.has(kind) or d < CUT_NEAR or tp.y > 3.0 or absf(global_position.y - tp.y) > 2.0:
		return tp
	var k = _kite.get(target.get_instance_id())
	if k == null or not k["moving"] or k["spd"] < KITE_SPEED or absf(k["turn"]) < KITE_TURN:
		return tp
	var role := float(posmod(net_id * 7919 + 13, 100)) / 100.0   # fixed per enemy
	var share := CUT_SHARE_TEAM if _kite_team > 1 else CUT_SHARE_SOLO
	if not is_boss() and role >= share:
		return tp   # a chaser
	var w: float = k["turn"]
	var v: Vector3 = k["vel"]
	var radius: float = k["spd"] / absf(w)
	var center := tp + Vector3(v.z, 0, -v.x).normalized() * signf(w) * radius
	var reach := maxf(speed, 1.0)
	var ahead := 0.8 + role   # cutters spread out: some meet it sooner, some further round
	var fut := tp
	var t := d / reach * ahead
	for i in 2:   # aim, then aim again from where that put it
		fut = center + (tp - center).rotated(Vector3.UP, clampf(w * t, -CUT_MAX_ANGLE, CUT_MAX_ANGLE))
		t = Vector2(fut.x - global_position.x, fut.z - global_position.z).length() / reach * ahead
	fut.x = clampf(fut.x, -Scenery.FLOOR + 2.0, Scenery.FLOOR - 2.0)
	fut.z = clampf(fut.z, -Scenery.FLOOR + 2.0, Scenery.FLOOR - 2.0)
	fut.y = tp.y
	return fut

## Damage per hit: round and map scaling, and co-op (more heroes, harder hits)
func _hit_power() -> float:
	return power * team_dmg * omen_dmg

## Aim from origin at the target's chest, ahead of where it's running by `amount` (0..1)
func _aim_at(origin: Vector3, shot_speed: float, amount: float) -> Vector3:
	var chest := target.global_position + Vector3(0, 1.0, 0)
	var at := chest
	if amount > 0.0:
		var v := Vector3(target.velocity.x, 0, target.velocity.z).limit_length(12.0)
		for i in 2:
			at = chest + v * (origin.distance_to(at) / maxf(shot_speed, 1.0)) * amount
	return (at - origin).normalized()

# ---- Wind-ups: stand still and show it's coming, then do it ----
var _tell_t := 0.0
var _tell_act := ""
var _lunge_t := 0.0
var _lunge_dir := Vector3.ZERO
var _aim_cd := 1.5
var _ring2_t := 0.0
var _ring_off := 0.0

const TELL_POSE := {"ring": "cast", "aim": "point", "m_fan": "point", "m_rain": "cast", "m_brood": "cast", "moves": "cast", "m_charge": "brace", "m_slam": "swing_both"}
const MINI_POSE := {"alpha": "roar", "brute": "swing_both", "thorn": "cast", "bile": "cast", "prophet": "lift", "matron": "puff", "maw": "rear"}
func _tell(act: String, secs: float) -> void:
	_tell_t = secs
	_tell_act = act
	if _own():
		if arts.now == "" and (act in ["ring", "aim"] or (act == "moves" and secs > 0.5)):   # (a small thing in between doesn't break off a big blow)
			art_pose({"ring": "ring", "aim": "volley", "moves": "root" if kind == "boss2" else "hands"}[act], maxf(secs, 1.0) if act == "moves" else secs)
	elif _is_boss and TELL_POSE.has(act):
		art_pose(act if _hero_skin != null and _hero_skin.has_method("has_pose") and _hero_skin.has_pose(act) else TELL_POSE[act], secs)
	elif rank == 2 and MINI_POSE.has(variant):
		art_pose(MINI_POSE[variant], secs)
	if act == "spring":
		Sfx.play("snarl", -7.0, 1.2, global_position)
	else:
		Fx.burst(get_parent(), global_position + Vector3(0, center_y, 0), DungeonTheme.c("boss_trim").lightened(0.3), 14, 3.0, 0.12)
		Sfx.play("tell", -4.0, 0.9 if _is_boss else 1.1, global_position)
	var col := DungeonTheme.c("boss_trim").lightened(0.3)
	match act:
		"slam":   # the circle stays until it lands, and is as wide as the blow
			Fx.warn(get_parent(), get_parent().rounds.floor_at(global_position, global_position.y), MINI_SLAM_RADIUS, Moves.MINIS[variant]["color"] if Moves.MINIS.has(variant) else col, secs)
		"ring":
			Fx.shockwave(get_parent(), global_position + Vector3(0, 0.1, 0), 4.0, col)
	if _own() or _hero_skin != null and _hero_skin.has_method("flash"):   # (boss_motion.gd and boss_rig.gd show it in their own way)
		return
	var tw := create_tween()   # swells up while it winds up
	tw.tween_property(visual, "scale", base_scale * 1.12, secs * 0.8)
	tw.tween_property(visual, "scale", base_scale, 0.12)

## Co-op: one volley for each hero the fight allows (mini_moves.gd TARGETS)
func _at_each(volley: Callable) -> void:
	var keep := target
	for p in moves.targets():
		target = p
		volley.call()
	target = keep

func _release(act: String) -> void:
	match act:
		"ring":
			_ring_off = randf() * TAU
			_shoot_ring(_ring_off)
			_ring2_t = BOSS2_RING_FOLLOW
		"aim":
			_at_each(_shoot_aimed)
		"slam":
			_slam()
		"spring":
			var way := (_leap_at - global_position) * Vector3(1, 0, 1)
			_lunge_dir = way.normalized() if way.length() > 0.1 else Vector3.BACK
			_lunge_t = clampf((way.length() + 1.2) / HUNT_LEAP, 0.12, 0.6)
			_charge_hit = false
			attack_cd = _lunge_t + HUNT_TIRED + 0.2
			_play_attack()
		"m_fan":
			_at_each(_m_fan)
		"m_slam":
			_m_slam()
		"m_rain":
			_m_rain()
		"m_charge":
			var aim := _aim_at(global_position + Vector3(0, 1.0, 0), speed * M_CHARGE_SPEED, 0.5)
			_lunge_dir = Vector3(aim.x, 0, aim.z).normalized()
			_lunge_t = M_CHARGE_TIME
			_charge_hit = false
			Sfx.play("voice_boss", -4.0, 1.15, global_position)
		"m_brood":
			var m := get_parent()
			if m.has_method("_spawn_enemy"):
				Sfx.play("summon", -4.0, 1.0, global_position)
				for i in (2 if _phase < 3 else 3):
					var e = m._spawn_enemy("bloater" if i == 0 else "grunt")
					if e != null:
						e.pays = false
						e.global_position = global_position + Vector3(randf_range(-3, 3), 0.3, randf_range(-3, 3))

# ---- Climbing (climb.gd, 2026-12-22): nowhere is safe to stand ----
const SLIDE_SPEED := 12.0     # coming down off something: slides, never faster than this
const SLIDE_HUG := 0.4        # share of its walk speed it keeps while it slides
const TILT_CLIMB := -1.15     # four-legged and crawling things point up the wall...
const TILT_CLIMB_MAN := 0.3   # ...two-legged ones lean into it and claw their way up
const TILT_SLIDE := 0.6
var climbing := false
var sliding := false
var sunk := false             # head under the rising rot (round_events.gd): can't be seen or shot
var body_r := 0.6             # radius of its body (_ready)
var _climb_pts := PackedVector3Array()
var _climb_i := 0
var _climb_up := false        # after a hero up there (or only taking the short way over)
var _climb_leap := false
var _climb_hang := false
var _climb_crouch := 0.0
var _climb_check := 0.0
var _climb_cd := 0.0
var _at_foot := false
var _leap_wait := 0.0
var _nav_over := false        # nav_grid.gd: over is much shorter than round
var _nav_len := 0.0
var _over_no := 0.0
var net_climb := 0            # joined screens: 1 climbing, 2 sliding down
var _tilt := 0.0
var _claw_t := 0.0

## 0 walking, 1 climbing, 2 sliding down (snapshots carry it with the yaw)
func climb_state() -> int:
	return net_climb if net_puppet else (1 if climbing else (2 if sliding else 0))

## Lean into the wall, claw and kick up dust (the host's enemies and joined screens' copies)
func _climb_look(delta: float) -> void:
	var st := climb_state()
	if st == 0 and _tilt == 0.0:
		return
	var man := _is_boss or kind in ["grunt", "shaman", "sniper", "spinner"]
	var want := 0.0
	if st == 1:
		want = TILT_CLIMB_MAN if man else TILT_CLIMB
	elif st == 2:
		want = TILT_SLIDE
	_tilt = move_toward(_tilt, want, delta * 6.0)
	visual.rotation.x = _tilt
	if st == 0:
		return
	_claw_t -= delta
	if _claw_t <= 0.0:
		_claw_t = randf_range(0.35, 0.6)
		if st == 1 and _hero_skin != null and _swing_t <= 0.0:
			_hero_skin.attack(0.45)   # arm over arm
		var q: bool = Net.quiet   # (each screen makes its own dust)
		Net.quiet = true
		Fx.burst(get_parent(), global_position + Basis(Vector3.UP, rotation.y) * Vector3(0, 0.3, body_r), DungeonTheme.c("floor_a").lightened(0.2), 3, 1.8, 0.08)
		Net.quiet = q

## Second boss: paired rings, aimed shard fans between them, and summons
func _boss2_attacks(delta: float) -> void:
	if _ring2_t > 0.0:
		_ring2_t -= delta
		if _ring2_t <= 0.0:
			_shoot_ring(_ring_off + PI / BOSS2_RING_SHOTS)   # into the gaps of the first
	summon_cd -= delta
	if summon_cd <= 0.0:
		summon_cd = BOSS2_SUMMON_EVERY
		_summon()
	if _tell_t > 0.0:
		return
	shoot_cd -= delta
	_aim_cd -= delta
	if shoot_cd <= 0.0:
		shoot_cd = BOSS2_RING_EVERY
		_aim_cd = maxf(_aim_cd, BOSS2_TELL + BOSS2_RING_FOLLOW + 0.4)   # not right on top of a ring
		_tell("ring", BOSS2_TELL)
	elif _aim_cd <= 0.0:
		_aim_cd = BOSS2_AIM_EVERY
		_tell("aim", BOSS2_TELL * 0.8)

func _shoot_aimed() -> void:
	Sfx.play("cast", -3.0, 1.15, global_position)
	var origin := global_position + Vector3(0, center_y, 0)
	var aim := _aim_at(origin, BOSS2_AIM_SPEED, BOSS2_LEAD)
	for i in BOSS2_AIM_SHOTS:
		var ang := (i - (BOSS2_AIM_SHOTS - 1) * 0.5) * BOSS2_AIM_SPREAD
		_hostile_shot(origin, aim.rotated(Vector3.UP, ang), BOSS2_AIM_DAMAGE, BOSS2_AIM_SPEED, 2.5)

## Mini bosses' own moves (the Spore Matron spits instead: _spit_fire)
func _mini_attacks(delta: float, d: float) -> void:
	if _tell_t > 0.0:
		return
	shoot_cd -= delta
	if shoot_cd <= 0.0 and variant != "thorn" and d < MINI_SLAM_RADIUS + 1.5:
		shoot_cd = MINI_SLAM_EVERY
		_tell("slam", MINI_TELL + 0.15)

# ---- The Pack Leader's hounds (pack_leader.gd) ----
var _hunt_t := 0.0              # >0: going to its place round the prey
var _hunt_off := Vector3.ZERO
var _leap_at := Vector3.ZERO
var _tired := 0.0
func hunt(prey: Player, off: Vector3, secs: float) -> void:
	target = prey
	_retarget_t = secs + 1.5
	_hunt_off = off
	_hunt_t = secs
	_wait = 0

## All together: down, and then right through `at`
func spring(at: Vector3, secs: float) -> void:
	_hunt_t = 0.0
	_swing_t = 0.0
	_leap_at = at
	_tell("spring", secs)

func _slam() -> void:
	Sfx.play("slam_big", -3.0, 1.0, global_position)
	Fx.shockwave(get_parent(), global_position + Vector3(0, 0.1, 0), MINI_SLAM_RADIUS, DungeonTheme.c("hit"))
	for p in Player.living(get_tree()):
		var to: Vector3 = p.global_position - global_position
		if Vector2(to.x, to.z).length() < MINI_SLAM_RADIUS and absf(to.y) < REACH_UP_MINI:
			p.add_trauma(0.4)
			p.hurt(_hit_power() * touch_damage * MINI_SLAM_MULT, self)

# Slowed (Emily's Moon ward): moves at CHILL_SPEED for a moment, tinted pale blue
const CHILL_SPEED := 0.55
var _chill_t := 0.0
var dazed := 0.0
func daze(secs: float) -> void:
	dazed = maxf(dazed, secs)
	_wait = 0

# Scared off (nothing does this at the moment): runs from its hero and does nothing else
const SCARED_RUN := 1.2
var scared := 0.0
func scare(secs: float) -> void:
	scared = maxf(scared, secs)
	_wait = 0
	if climbing:   # lets go of the wall
		Climb.stop(self)

func _run_off(delta: float) -> void:
	var off := Vector3(global_position.x - target.global_position.x, 0.0, global_position.z - target.global_position.z)
	var d := off.length()
	var dir := off / d if d > 0.05 else Vector3(sin(rotation.y), 0, cos(rotation.y))
	_swing_t = 0.0
	_wind_t = 0.0
	_spit_wind = -1.0
	attack_cd = maxf(attack_cd, 0.6)
	if _detour_t > 0.0:   # along the wall for a moment
		_detour_t -= delta
		dir = _detour_dir
	elif blocked and Vector2(_wall_n.x, _wall_n.z).length() > 0.1:
		var n := Vector3(_wall_n.x, 0, _wall_n.z).normalized()
		var t := n.cross(Vector3.UP)
		var along := t.dot(dir)
		t *= side if absf(along) < 0.2 else signf(along)
		_detour_dir = (t + n * 0.25).normalized()
		_detour_t = 0.35
		dir = _detour_dir
	var move := speed * _chill_mult() * omen_speed * SCARED_RUN
	var push := _separation()
	velocity.x = dir.x * move + push.x + _knock.x
	velocity.z = dir.z * move + push.y + _knock.z
	_knock = _knock.move_toward(Vector3.ZERO, _knock.length() * KNOCK_DECAY * delta + 0.5 * delta)
	velocity.y = 0.0 if _light or is_on_floor() else velocity.y - 24.0 * delta
	sliding = velocity.y < -4.0
	if sliding:
		velocity = Vector3(velocity.x * SLIDE_HUG, maxf(velocity.y, -SLIDE_SPEED), velocity.z * SLIDE_HUG)
	blocked = _step()
	_animate(TICK if _near else delta, true)
	_face(atan2(dir.x, dir.z))
	_pace(d)

## Knocked off its feet by a rotling (rotling.gd burst): thrown back a little, whatever blow it was at is off
func trip(from: Vector3) -> void:
	var away := Vector3(global_position.x - from.x, 0.0, global_position.z - from.z)
	_knock = (away.normalized() if away.length() > 0.05 else Vector3.BACK) * 9.0 * (0.7 if rank == 1 else 1.0)
	_swing_t = 0.0
	attack_cd = maxf(attack_cd, 0.8)

func chill(seconds: float) -> void:
	_chill_t = maxf(_chill_t, seconds)
const RELIC_FROM := ["boss3", "king"]
func _chill_mult() -> float:
	var rage := RAGE_SPEED if rage_t > 0.0 else 1.0
	if _chill_t <= 0.0:
		return rage * haste
	_chill_t -= _dt
	return CHILL_SPEED * rage * haste

# Spitters only stop to shoot when nothing solid is in the way (checked twice a second)
var _sees := true
var _sees_t := 0.0
func _sees_player(delta: float) -> bool:
	_sees_t -= delta
	if _sees_t <= 0.0:
		_sees_t = 0.5
		var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, center_y, 0),
			target.global_position + Vector3(0, 1.0, 0), 1, Player.hero_rids(get_tree()))
		_sees = get_world_3d().direct_space_state.intersect_ray(q).is_empty()
	return _sees

# Stuck check: every 0.6 s, if we wanted to move but barely did (wedged in a corner,
# between rocks, in a crowd), swap sides and detour sideways for longer each time.
var _detour_t := 0.0
var _detour_dir := Vector3.ZERO
var _stuck_clock := 0.0
var _stuck_from := Vector3.ZERO
var _stuck_n := 0

func _check_stuck(dir: Vector3, move: float, d: float) -> void:
	var moved := Vector2(global_position.x - _stuck_from.x, global_position.z - _stuck_from.z).length()
	var wanted := move > 0.01 and d > attack_range + 0.6
	if wanted and moved < move * _stuck_clock * 0.25:
		_stuck_n += 1
		side = -side
		var sidestep := dir.cross(Vector3.UP) * side
		if _stuck_n >= 3:   # really wedged: back off first, then go round
			sidestep = (sidestep - dir * 0.8).normalized()
		_detour_dir = sidestep.rotated(Vector3.UP, randf_range(-0.4, 0.4)).normalized()
		_detour_t = minf(0.6 + 0.35 * _stuck_n, 2.0)
	else:
		_stuck_n = 0
	_stuck_clock = 0.0
	_stuck_from = global_position

# ---------------- Movement animation ----------------
## Real models: their own run/idle clips, sped up with the enemy's speed.
## Classic shapes: a different procedural gait per kind (waddle, gallop, hop, wobble, stomp, flap).
func _animate(delta: float, moving: bool) -> void:
	_was_moving = int(moving)
	_attack_anim_t -= delta
	if _hero_skin != null:
		_hero_skin.set_state("run" if moving else "idle")
		if _hero_skin is MeshyRig and not _is_boss:
			var s := _slope()
			_on_slope = s != Vector2.ZERO
			_hero_skin.slope = s
		return
	if _anim != null and kind == "spitter":
		_animate_frog(delta, moving)
		return
	if _anim != null:
		if _attack_anim_t > 0.0:
			return
		var want: String = skin.get_meta("run", "") if moving else skin.get_meta("idle", "")
		if want == "":
			want = skin.get_meta("run", "")
		if kind == "hound":   # (held up in the crowd it walks: a gallop that slow looked like swimming)
			if moving and _trots:
				want = skin.get_meta("walk")
			elif not moving and _stands != "" and _anim.has_animation(_stands):
				want = _stands
		if want != "" and _anim.current_animation != want:
			_anim.play(want, 0.2)
		if not moving or _flies:   # (on foot: bank)
			_anim.speed_scale = (clampf(speed / _walk_pace, 0.8, 2.2) if moving else 1.0) * _own_pace
		return
	_gait_t += delta * (speed / 3.5 if moving else 0.4)
	var t := _gait_t
	var bs := base_scale.x
	match kind:
		"grunt":   # side-to-side waddle
			visual.position.y = absf(sin(t * 6.0)) * 0.12 * bs
			visual.rotation.z = sin(t * 6.0) * 0.14
			visual.rotation.x = 0.08 if moving else 0.0
		"hound":   # gallop: pitch rock and bounce
			visual.position.y = absf(sin(t * 9.0)) * 0.16
			visual.rotation.x = sin(t * 9.0) * 0.18
		"spitter":   # little hops
			var h := maxf(0.0, sin(t * 7.0))
			visual.position.y = h * 0.35
			visual.rotation.x = -h * 0.1
		"bloater":   # heavy wobble
			visual.position.y = absf(sin(t * 4.0)) * 0.06
			visual.rotation.z = sin(t * 4.0) * 0.08
			visual.rotation.x = cos(t * 4.0) * 0.05
		"boss", "boss2", "king":   # slow stomp with a lurch on each step
			var step := absf(sin(t * 3.0))
			visual.position.y = step * 0.25
			visual.rotation.z = sin(t * 3.0) * 0.06
			visual.rotation.x = 0.05
		"bug", "spitfly", "ray":   # wings flap fast, body bobs
			if _wings.is_empty():
				_wings = visual.find_children("wing_*", "", true, false)
			for w in _wings:
				if is_instance_valid(w):
					var sgn := 1.0 if w.name.begins_with("wing_l") else -1.0
					w.rotation.z = sgn * sin(t * 38.0 + (0.6 if w.name.ends_with("1") else 0.0)) * 0.8
			visual.position.y = sin(t * 5.0) * 0.12
		"burrower":   # rears and plunges as it crawls
			visual.position.y = absf(sin(t * 5.0)) * 0.10 * bs
			visual.rotation.x = sin(t * 5.0) * 0.09
			visual.rotation.y = sin(t * 2.5) * 0.10
		"sniper":   # (the plain shapes, as below)
			visual.position.y = (-0.07 * absf(sin(t * 6.0)) if moving else 0.012 * sin(t * 2.0)) * bs
			visual.rotation.z = sin(t * 6.0) * 0.035 if moving else 0.0
			visual.rotation.x = 0.07 if moving else 0.0
		"spinner":
			_dance += delta
			if skin != null:
				Dervish.tick(skin, visual, _dance, _dance_clock(delta), delta, moving, bs)
			else:
				visual.position.y = absf(sin(t * 3.5)) * 0.07 * bs
		"shaman":   # sways along, leaning on the staff
			visual.position.y = absf(sin(t * 3.5)) * 0.07 * bs
			visual.rotation.z = sin(t * 3.5) * 0.07
			visual.rotation.x = 0.06 if moving else 0.0

var _trots := false
var _stands := "Idle_2" if randf() < 0.5 else ""   # (a hound's other way of standing)
## It leans into its turns (crowd.gd, each time its clip moves on)
## Its legs go as fast as it really gets on (2026-12-30: by its top speed, so one held up in the crowd ran on the spot)
const PACES := {"hound": 3.9}   # m/s its run covers at normal speed (EnemySkins.RIG_PACE has the others)
const PACE_MOST := 2.6
const WALK_PACE := 1.3          # ...and the hound's walk
# How far the body tips forward as it sets off, and back as it stops: radians for 1 m/s in a second, and at most
const HEAVES := {"hound": [0.004, 0.06], "sniper": [0.014, 0.20], "shaman": [0.012, 0.16], "burrower": [0.005, 0.07], "bloater": [0.010, 0.14], "mortar": [0.010, 0.12]}
var _heave := 0.0
var _heave_to := 0.0
var _bank_yaw := INF
var _bank_at := Vector3.INF
var _bank_t := 0.0
var _went := 0.0
func bank(dt: float) -> void:
	if not _flies and _attack_anim_t <= 0.0 and kind != "spitter":
		_bank_t += dt
		if _bank_at == Vector3.INF:
			_bank_at = position
			_went = speed
		elif _bank_t > 0.06:
			var gone := Vector2(position.x - _bank_at.x, position.z - _bank_at.z).length() / _bank_t
			_bank_at = position
			_bank_t = 0.0
			var was := _went
			_went = lerpf(_went, gone if gone < 40.0 else speed, 0.45)
			if HEAVES.has(kind):
				_heave_to = clampf((_went - was) / 0.07 * HEAVES[kind][0], -HEAVES[kind][1], HEAVES[kind][1])
			if kind == "hound" and skin.get_meta("walk", "") != "" and _trots != (_went < (2.6 if _trots else 2.0) * base_scale.y):
				_trots = not _trots
				if _was_moving == 1:
					_anim.play(skin.get_meta("walk" if _trots else "run"), 0.25)
			if _was_moving == 1:
				_anim.speed_scale = clampf(_went / ((WALK_PACE if _trots else float(PACES.get(kind, _walk_pace))) * base_scale.y), 0.35, PACE_MOST)
		_heave = lerpf(_heave, _heave_to, 1.0 - exp(-dt * 8.0))
		_slope_look(dt)
	if _bank_yaw == INF:
		_bank_yaw = rotation.y
	var r := clampf(wrapf(rotation.y - _bank_yaw, -PI, PI) / maxf(dt, 0.001), -6.0, 6.0)
	_bank_yaw = rotation.y
	var want := -r * (0.085 if _flies else (0.07 if kind == "hound" else 0.03))
	var z := lerpf(visual.rotation.z, want, 1.0 - exp(-dt * 6.0))
	if absf(z - visual.rotation.z) > 0.002:
		visual.rotation.z = z

## On a slope it lies along it, and its feet reach the ground on both sides
func _slope() -> Vector2:   # how much the floor rises a metre to its side and in front of it
	if _light or _flies or climbing or sliding or net_puppet or not is_on_floor():
		return Vector2.ZERO
	var up := get_floor_normal()
	if up.y < 0.6 or up.y > 0.999:
		return Vector2.ZERO
	up = up.rotated(Vector3.UP, -rotation.y)
	return Vector2(-up.x, -up.z) / up.y
const FLAT_KINDS := ["hound", "burrower", "bloater", "mortar"]
var _lies_on := Vector2.ZERO
var _on_slope := false
func _slope_look(dt: float) -> void:
	if _tilt != 0.0:
		return
	var s := _slope() if kind in FLAT_KINDS else Vector2.ZERO
	if s == Vector2.ZERO and _lies_on == Vector2.ZERO:
		if absf(visual.rotation.x - _heave) > 0.002:
			visual.rotation.x = _heave
		return
	_lies_on = _lies_on.lerp(s, 1.0 - exp(-dt * 10.0))
	if s == Vector2.ZERO and _lies_on.length_squared() < 0.0001:
		_lies_on = Vector2.ZERO
	visual.rotation.x = _heave - atan(_lies_on.y)
	visual.position.y = -body_r * (sqrt(1.0 + _lies_on.length_squared()) - 1.0)   # (a round foot stands off a slope)

## Spitter frog: hops instead of running (a jump clip plus a real arc), squashes on landing,
## puffs up before spitting, flinches when hit. Its average speed is unchanged (_hop_speed).
var _hop := 0.0
const Dervish := preload("res://dervish_moves.gd")
var _dance := 99.0      # seconds since the dervish began to wind up its whirl
var _dance_t := float(get_instance_id() % 89) * 0.1
func _dance_clock(delta: float) -> float:   # (_gait_t runs with its speed: too jumpy for something that floats)
	_dance_t += delta
	return _dance_t
var _flinch_t := 0.0
var _recoil_t := 0.0
func _animate_frog(delta: float, moving: bool) -> void:
	var ground := 0.0
	var sq := Vector3.ONE
	if _spit_wind > 0.0:   # throat puff, growing until it spits
		_spit_wind -= delta
		var k := 1.0 - clampf(_spit_wind / SPIT_WINDUP, 0.0, 1.0)
		sq = Vector3(1.0 + 0.22 * k, 1.0 - 0.12 * k, 1.0 + 0.3 * k)
		if _spit_wind <= 0.0:
			_spit_fire()
	elif moving:
		_hop += delta * clampf(speed / 3.5, 0.8, 1.8) * 1.9   # hops per second
		var ph := fposmod(_hop, 1.0)
		if ph < 0.62:   # in the air
			var t := ph / 0.62
			ground = sin(t * PI) * 0.55
			sq = Vector3(0.92, 1.12, 0.92) if t < 0.5 else Vector3.ONE
		else:   # landing squash, then the crouch for the next hop
			var t2 := (ph - 0.62) / 0.38
			var s := sin(t2 * PI)
			sq = Vector3(1.0 + 0.18 * s, 1.0 - 0.2 * s, 1.0 + 0.18 * s)
		var jump := _frog_clip("Jump")
		if _attack_anim_t <= 0.0 and jump != "" and _anim.current_animation != jump:
			_anim.play(jump, 0.1)
		_anim.speed_scale = 1.0 / maxf(0.62 / maxf(clampf(speed / 3.5, 0.8, 1.8) * 1.9, 0.01) / 0.33, 0.1)   # one jump clip per hop
	else:
		var idle := _frog_clip("Idle")
		if _attack_anim_t <= 0.0 and idle != "" and _anim.current_animation != idle:
			_anim.play(idle, 0.2)
			_anim.speed_scale = 1.0
		var br := sin(_gait_t * 3.0)   # breathing: the belly goes out as it settles
		sq = Vector3(1.0 - 0.03 * br, 1.0 + 0.045 * br, 1.0 - 0.03 * br)
		_gait_t += delta * _own_pace
	if _flinch_t > 0.0:
		_flinch_t -= delta
		sq *= Vector3(1.08, 0.9, 1.08)
	visual.position.y = ground
	_recoil_t -= delta
	if _flash_t <= 0.0 and _recoil_t <= 0.0:   # (the hit pop and recoil tweens own the scale for a moment)
		visual.scale = visual.scale.lerp(base_scale * sq, minf(1.0, delta * 18.0))

## Spitters move in bursts: fast in the air, stopped on landing. Same average speed.
func _hop_speed() -> float:
	if kind != "spitter" or _anim == null or _spit_wind > 0.0:
		return 1.0
	var ph := fposmod(_hop, 1.0)
	return 1.45 if ph < 0.62 else 0.25

## It feels a hit: squashed for a moment and rocked away from whoever dealt it (2026-12-24)
const SOFT_KINDS := ["bloater", "mortar"]
var _react_tw: Tween
var _react_next := 0
var _skin_at := Vector3.INF     # where the model stands in us
func _react() -> void:
	var now := Time.get_ticks_msec()
	if now < _react_next:   # (a crowd under fire: not more often than you can see)
		return
	_react_next = now + 90
	if _own():
		var hit := _away().rotated(Vector3.UP, -rotation.y)
		_hero_skin.rock(Vector2(-hit.x, hit.z) * 0.14)
		return
	if _react_tw != null:
		_react_tw.kill()
	if _grow_tw != null:
		_grow_tw.kill()
	if _hero_skin != null and _hero_skin.has_method("flash"):   # (too heavy to be squeezed)
		var at := -_away().rotated(Vector3.UP, -rotation.y)
		_hero_skin.rock(Vector2(at.x, -at.z) * 0.14)
		return
	_react_tw = create_tween().set_parallel(true)
	if kind in SOFT_KINDS:   # (it wobbles like the bag it is)
		_react_tw.tween_property(visual, "scale", base_scale, 0.8).from(base_scale * Vector3(1.2, 0.8, 1.2)).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	else:
		_react_tw.tween_property(visual, "scale", base_scale, 0.16).from(base_scale * Vector3(1.13, 0.93, 1.13))
	if skin == null:
		return
	var away := -_away().rotated(Vector3.UP, -rotation.y)   # towards the hitter, as it stands
	var k := 0.25 if _is_boss else (0.5 if rank > 0 else 1.0)
	if _hero_skin is MeshyRig:
		_hero_skin.rock(Vector2(away.x, -away.z) * 0.55 * k)
		return
	if now < _gest_end:
		return
	if _was_moving != 1 and _attack_anim_t <= 0.0 and _anim != null and _spit_wind <= 0.0:   # standing, and it has a clip for it
		var clip := ("Idle_HitReact_Left" if away.x > 0.0 else "Idle_HitReact_Right") if kind == "hound" else ("CharacterArmature|HitReact" if kind == "spitter" else "")
		if clip != "" and _anim.has_animation(clip):
			_anim.play(clip, 0.05)
			_anim.speed_scale = 1.6
			_attack_anim_t = 0.28
	# thrown back at once from wherever it is, a little round as well, then it catches itself
	_react_tw.tween_property(skin, "rotation", Vector3(-away.z, randf_range(-0.5, 0.5), away.x) * 0.27 * k, 0.05).set_ease(Tween.EASE_OUT)
	_react_tw.tween_property(skin, "rotation", Vector3.ZERO, 0.34).set_delay(0.10).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

## The way a hit pushes it: from the one who dealt it, or backwards
func _away() -> Vector3:
	var d := Vector3.ZERO
	if last_hit_by != null and is_instance_valid(last_hit_by):
		d = global_position - last_hit_by.global_position
		d.y = 0.0
	return d.normalized() if d.length() > 0.05 else -global_basis.z.normalized()

const BITE_AT := 0.24          # when the jaws shut in the grub's bite...
const SNAP_AT := 0.4          # ...and the hound's clip
## A bite or a butt: it draws back while the swing winds up, and throws itself forward as it lands
var _lunge_tw: Tween
func _lunge_anim() -> void:
	if skin == null or _hero_skin is MeshyRig or _stands_off or kind in ["spitter", "burrower", "shaman"] or burrowed:
		return
	if _skin_at == Vector3.INF:
		_skin_at = skin.position
	if _lunge_tw != null:
		_lunge_tw.kill()
	var hit := SWING_BIG if hit_r >= 1.5 else SWING_TIME
	var far := clampf(hit_r * 0.6, 0.25, 0.8)
	_lunge_tw = create_tween()
	_lunge_tw.tween_property(skin, "position", _skin_at - Vector3(0, 0.12, 0.6) * far, hit * 0.7).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	_lunge_tw.tween_property(skin, "position", _skin_at + Vector3(0, 0.1, 1.0) * far, hit * 0.3).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	_lunge_tw.tween_property(skin, "position", _skin_at, 0.25).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)

func _play_attack() -> void:
	if _hero_skin == null or not _hero_skin.has_method("flash"):   # (boss_rig.gd puts its own weight into it)
		_lunge_anim()
	net_attacks += 1   # (joined screens play it when the count goes up)
	if kind == "spinner":
		_dance = 0.0
	if kind == "burrower":
		if burrowed:   # (its bites used to show the warning ring too)
			_erupt_fx()
			return
	elif kind == "shaman":
		_pulse_fx()
		_play_clip("heal")
	var lands := SWING_BIG if hit_r >= 1.5 else SWING_TIME
	if _rigged:
		_play_clip(skin.get_meta("attack"))
		if not _flies and _attack_anim_t > 0.0:   # (its jaws shut as it bites you: the big ones take longer over it)
			_anim.speed_scale = BITE_AT / lands
			_attack_anim_t *= lands / BITE_AT
		return
	if _hero_skin != null:
		if _hero_skin is MeshyRig:
			var hit := SWING_BIG if hit_r >= 1.5 else SWING_TIME
			_hero_skin.attack(hit + 0.4, hit)
		else:
			_hero_skin.attack(0.6)
	elif _anim != null and skin.get_meta("attack", "") != "":
		_anim.play(skin.get_meta("attack", ""), 0.05)
		if kind == "hound":
			_anim.speed_scale = SNAP_AT / lands
			_attack_anim_t = lands + 0.16
		else:
			_anim.speed_scale = 1.3
			_attack_anim_t = 0.5

## One of its own moves, here and on joined screens: aim, lob, spit, curse, rot, dive, swell
func act(id: String) -> void:
	_play_clip(id)
	if _rigged and Net.is_host():
		Net.event_all("eact", [net_id, id])

func _play_clip(id: String) -> void:
	if dead or not _rigged or not _anim.has_animation(id):
		return
	_anim.speed_scale = 1.0
	_anim.play(id, 0.02 if id == "emerge" else 0.08)
	_anim.seek(0.0)
	_attack_anim_t = EnemySkins.HOLD.get(id, _anim.get_animation(id).length)

## Flying bug: weave toward you at cruising height, dive at your chest, pull up and away
func _fly(delta: float) -> void:
	var me := global_position
	var aim := target.global_position + Vector3(0, 1.1, 0)
	var flat := Vector2(aim.x - me.x, aim.z - me.z)
	var dist := flat.length()
	attack_cd -= delta
	_weave += delta * 2.3
	var goal: Vector3
	var spd := speed * _chill_mult() * omen_speed
	var hangs := kind == "spitfly" or kind == "ray"   # (stay off and shoot: enemy_ranged.gd)
	if hangs and scared <= 0.0:
		goal = Ranged.fly_goal(self, dist)
		if _wind_t > 0.0 or _spin_t > 0.0:   # hangs still while its sac swells
			spd *= 0.15
		Ranged.tick(self, delta, dist)
	elif _retreat > 0.0:
		_retreat -= delta
		var away := Vector3(me.x - aim.x, 0, me.z - aim.z).normalized()
		goal = me + away * 4.0 + Vector3(0, BUG_ALT + 1.0 + target.global_position.y - me.y, 0)
	elif _dive > 0.0:
		_dive -= delta
		goal = aim
		spd *= BUG_DIVE_SPEED if _dive < BUG_DIVE_TIME else 0.1   # (first it throws its wings up: you see it coming)
		if me.distance_to(aim) < attack_range:
			var before := target.hp
			target.hurt(_hit_power() * touch_damage, self)
			if target.hp < before:
				_landed(target)
			_play_attack()
			_dive = 0.0
			_retreat = 1.1 - 0.7 * target.rooted   # (someone standing still: straight back at them)
			attack_cd = attack_delay * (1.0 - 0.6 * target.rooted)
		elif _dive <= 0.0:
			_retreat = 0.8
			_attack_anim_t = 0.0
	else:
		var side_v := Vector3(-flat.y, 0, flat.x).normalized() * sin(_weave) * 2.5 if dist > 0.1 else Vector3.ZERO
		goal = Vector3(aim.x, target.global_position.y + BUG_ALT + sin(_weave * 0.7) * 0.6, aim.z) + side_v   # cruise above you, wherever you stand
		if dist < BUG_DIVE_RANGE and attack_cd <= 0.0:
			_dive = BUG_DIVE_TIME + BUG_DIVE_TELL
			act("dive")
	if _dive <= 0.0:
		goal = _out_of_view(goal)
	var tn = TunnelNet.current
	# (over a ramp's hole but up in the open is not in the tunnels: they hung there over its top, 2027-01-01)
	if tn != null and (me.y < 0.8 and tn.underground(me) or tn.underground(target.global_position)):
		var twp: Vector3 = tn.waypoint(me, target.global_position)   # through the holes, not the rock
		if twp != target.global_position:
			goal = twp + Vector3(0, 1.4, 0)
			_dive = 0.0
	var to := goal - me
	if to.length() > 0.05:
		velocity = velocity.move_toward(to.normalized() * spd, 30.0 * delta)
	if _dive <= 0.0:
		velocity = (velocity + _air_room() * 22.0 * delta).limit_length(maxf(spd, 1.0) * 1.25)
	var next := me + velocity * TICK   # (the ticks it skipped it moved along already: _coast)
	if tn != null and me.y < 0.3 and tn.underground(me) and not tn.cells.has(tn.cell_of(next)):
		# in the tunnels it stays in them (no flying through the rock): along the wall, whichever way is free
		if tn.cells.has(tn.cell_of(Vector3(next.x, me.y, me.z))):
			next.z = me.z
			velocity.z = 0.0
		elif tn.cells.has(tn.cell_of(Vector3(me.x, me.y, next.z))):
			next.x = me.x
			velocity.x = 0.0
		else:
			next = Vector3(me.x, next.y, me.z)
			velocity = Vector3(0, velocity.y, 0)
	global_position = next
	global_position.x = clampf(global_position.x, -Scenery.ARENA + 1.0, Scenery.ARENA - 1.0)
	global_position.z = clampf(global_position.z, -Scenery.ARENA + 1.0, Scenery.ARENA - 1.0)
	# can reach you up on the ring; in the tunnels it may fly down to just over their floor
	var low := 0.6
	var high := Scenery.RING_H + 5.0
	if tn != null and tn.cells.has(tn.cell_of(global_position)):
		var tc: Vector2i = tn.cell_of(global_position)
		low = tn.floor_y(tc, global_position) + 0.6
		if global_position.y < 0.0 and tn.cells[tc]["ramp"] < 0:
			high = TunnelNet.CEIL - 0.5   # under the corridor's ceiling
	global_position.y = clampf(global_position.y, low, high)
	var face := Vector3(velocity.x, 0, velocity.z)
	if kind == "spitfly" or kind == "ray" and (_wind_t > 0.0 or _spin_t > 0.0):   # looks at you
		face = Vector3(target.global_position.x - me.x, 0, target.global_position.z - me.z)
	if kind == "ray":   # a big glider: it comes round slowly and leans into it
		var by := angle_difference(rotation.y, atan2(face.x, face.z)) if face.length() > 0.2 else 0.0
		rotation.y += clampf(by, -2.6 * delta, 2.6 * delta) if _wind_t <= 0.0 else by * minf(1.0, 9.0 * delta)
		visual.rotation.z = lerpf(visual.rotation.z, clampf(-by * 0.9, -0.6, 0.6) if _wind_t <= 0.0 and _spin_t <= 0.0 else 0.0, minf(1.0, 4.0 * delta))
	elif face.length() > 0.2:
		rotation.y = atan2(face.x, face.z)
	visual.rotation.x = clampf(-velocity.y * 0.08, -0.6, 0.6)

## Your camera hangs behind and above you, right where they cruise: they go round to the front of you instead
const VIEW_BACK := 9.0
func _out_of_view(goal: Vector3) -> Vector3:
	var m := get_parent()
	if m.get("player") != target:   # (where the others look isn't known here)
		return goal
	var t := target.global_position
	var back := Vector3(sin(target.yaw), 0, cos(target.yaw))
	var off := Vector3(goal.x - t.x, 0, goal.z - t.z)
	var behind := off.dot(back)
	if behind > VIEW_BACK or behind < -1.5:
		return goal
	var wide := off - back * behind
	var side_v := wide.normalized() if wide.length() > 0.3 else Vector3(back.z, 0, -back.x) * side
	if kind == "bug":   # each at its own place, well out to one side: the middle stays clear
		var role := float(posmod(net_id * 7919 + 13, 100)) / 100.0
		side_v = Vector3(back.z, 0, -back.x) * side
		return Vector3(t.x, goal.y + role * 0.8, t.z) - back * (role * 3.6 - 0.6) + side_v * (4.6 - role * 1.4) + wide * 0.3
	return Vector3(t.x, goal.y, t.z) - back * 1.5 + side_v * maxf(off.length(), 1.8)

## They keep off each other (a flock hung in one spot, all inside one another)
const FLY_ROOM := 2.3
var _air_push := Vector3.ZERO
var _air_n := randi() % 6
func _air_room() -> Vector3:
	_air_n -= 1
	if _air_n > 0:
		return _air_push
	_air_n = 6
	_air_push = Vector3.ZERO
	for i in Crowd.fly:
		if i == _slot or i >= Crowd.n:
			continue
		var by := position - Crowd.at[i]
		var gap := by.length()
		if gap < FLY_ROOM * base_scale.x and gap > 0.01:
			_air_push += by / gap * (1.0 - gap / (FLY_ROOM * base_scale.x))
	_air_push = _air_push.limit_length(1.0)
	return _air_push

func _hostile_shot(origin: Vector3, dir: Vector3, dmg: float, spd: float, life: float, look: String = "") -> Projectile:
	var pr := Projectile.new()
	pr.look = look
	pr.from_enemy = self
	pr.from_name = called()
	pr.hostile = true
	pr.player_ref = target
	pr.damage = dmg * _hit_power()
	pr.speed = spd
	pr.life = life
	pr.dir = dir
	get_parent().add_child(pr)
	pr.global_position = origin
	return pr

## Spitter: the throat puffs up for SPIT_WINDUP seconds (a tell you can react to), then it
## lurches forward and the spore glob flies (_spit_fire).
const SPIT_WINDUP := 0.4
var _spit_wind := -1.0
func _spit() -> void:
	_spit_wind = SPIT_WINDUP
	if _anim != null and _anim.has_animation(_frog_clip("Spit")):   # (enemy_skins.gd _add_spit)
		_anim.speed_scale = 1.0
		_anim.play(_frog_clip("Spit"), 0.06)
		_anim.seek(0.0)
		_attack_anim_t = SPIT_WINDUP + 0.45
		net_attacks += 1   # (joined screens show the wind-up too)
	else:
		_play_attack()

func _spit_fire() -> void:
	if net_puppet:   # (a joined screen: the host fires, this only showed the wind-up)
		return
	Sfx.play("spit_small", -10.0, 1.0, global_position)
	if rank == 2 and moves != null:
		_at_each(_matron_fan)
	else:
		var o := global_position + Vector3(0, center_y, 0) + Basis(Vector3.UP, rotation.y) * Vector3(0, 0, 0.6 * base_scale.z)
		_hostile_shot(o, _aim_at(o, SPIT_SPEED, maxf(lead, SPIT_LEAD_MIN)), SPIT_DAMAGE, SPIT_SPEED, 2.5, "spore")   # (lead grows late in a run: main.gd)
	_recoil_t = 0.32
	var tw := create_tween()   # recoil: snaps long and thin, then settles
	tw.tween_property(visual, "scale", base_scale * Vector3(0.85, 1.1, 1.25), 0.06)
	tw.tween_property(visual, "scale", base_scale, 0.25).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)

## The Spore Matron spits a fan
func _matron_fan() -> void:
	var origin := global_position + Vector3(0, center_y, 0) + Basis(Vector3.UP, rotation.y) * Vector3(0, 0, 0.6 * base_scale.z)
	var aim := _aim_at(origin, SPIT_SPEED, maxf(lead, 0.6))
	for i in MINI_SPIT_SHOTS:
		var ang := (i - (MINI_SPIT_SHOTS - 1) * 0.5) * MINI_SPIT_SPREAD
		_hostile_shot(origin, aim.rotated(Vector3.UP, ang), SPIT_DAMAGE, SPIT_SPEED + 1.0, 2.5, "spore")

## The frog's clips are named "CharacterArmature|X"
func _frog_clip(n: String) -> String:
	if _anim == null:
		return ""
	for a in _anim.get_animation_list():
		if a == n or a.ends_with("|" + n):
			return a
	return ""

func _shoot_ring(off: float) -> void:
	Sfx.play("cast", 0.0, 1.0, global_position)
	target.add_trauma(0.15)
	var origin := global_position + Vector3(0, 1.5, 0)
	for i in BOSS2_RING_SHOTS:
		var a := off + i * TAU / BOSS2_RING_SHOTS
		_hostile_shot(origin, Vector3(cos(a), 0, sin(a)), 10.0, BOSS2_RING_SPEED, 3.5)

const BOSS2_BROOD_MAX := 8   # she stops summoning while this many spitters are up
func _summon() -> void:
	var m := get_parent()
	if m.has_method("_spawn_enemy"):
		Sfx.play("summon", -5.0, 1.15, global_position)
		if _own():
			art_pose("call", 1.0)
		var up := get_tree().get_nodes_in_group("enemies").filter(func(e): return e.kind == "spitter" and not e.dead).size()
		for i in mini(2, BOSS2_BROOD_MAX - up):
			var e = m._spawn_enemy("spitter")
			if e != null:
				e.pays = false

# Bloater burst: hurts the player if close (visual burst for everyone)
func _burst() -> void:
	Fx.burst(get_parent(), global_position + Vector3(0, 1.0, 0), DungeonTheme.c("boss_trim"), 30, 7.0, 0.14)
	Sfx.play("blast", -2.0, 1.1, global_position)
	for p in Player.living(get_tree()):   # hurts every hero close enough, not just its target
		var to: Vector3 = p.global_position - global_position
		if to.length() < BURST_RADIUS + 3.0:
			p.add_trauma(0.35)
		if to.length() < BURST_RADIUS + 0.2 and absf(to.y) < REACH_UP + 0.1:
			p.hurt(_hit_power() * BURST_DAMAGE, null, called())   # (null: no thorns for it, it's gone)

func _shoot_fan() -> void:
	Sfx.play("cast", -1.0, 1.2, global_position)
	target.add_trauma(0.2)
	var origin := global_position + Vector3(0, center_y + 0.8, 0)
	var aim := ((target.global_position + Vector3(0, 1.0, 0)) - origin).normalized()
	for ang in [-0.25, 0.0, 0.25]:
		var pr := Projectile.new()
		pr.hostile = true
		pr.player_ref = target
		pr.damage = 12.0 * _hit_power()
		pr.speed = 14.0
		pr.life = 3.0
		pr.dir = aim.rotated(Vector3.UP, ang)
		get_parent().add_child(pr)
		pr.global_position = origin

# Knockback (2026-12-21): heroes' hits push enemies back from whoever hit them; melee hits
# push hard and break a swing that's winding up, so getting in close and hitting first works.
const KNOCK_MELEE := 3.2      # m/s of push from a claymore, hammer or scythe hit (about 0.4 m; 2026-12-21: was 7, far too much)
const KNOCK_ORBS := 1.2
const KNOCK_RANGED := 0.6
const SWING_BREAK_CD := 1.6   # a swing can be broken by a hit at most this often (no stun-locking)
var _break_cd := 0.0
const KNOCK_DECAY := 6.0      # how fast the push dies away
const MELEE_WEAPONS := ["cleave", "slam", "spin"]
var _knock := Vector3.ZERO
var _nav_path := PackedVector2Array()   # nav_grid.gd: the path it's following across the floor
var _nav_i := 0
var _nav_age := 9.0
var _nav_job := []       # a path it has asked for
var _nav_see := false   # nothing between it and the goal, last it looked
var _nav_look := 0.0    # until it next checks for a corner to cut
var _nav_every := 1.0
var _nav_goal := Vector2i(-99, -99)
var _nav_direct := true
var _nav_big := false   # too wide for 1 m gaps: takes nav_grid.gd's roomier routes

## The way the last blow went (sparks fly along it), a little upward
func _blow_way() -> Vector3:
	if last_hit_by == null or not is_instance_valid(last_hit_by):
		return Vector3.ZERO
	var d: Vector3 = global_position - last_hit_by.global_position
	d.y = 0.0
	return (d.normalized() + Vector3(0, 0.45, 0)).normalized() if d.length_squared() > 0.01 else Vector3.ZERO

func _take_knock() -> void:
	var by := last_hit_by
	if by == null or not is_instance_valid(by):
		return
	var away := global_position - by.global_position
	away.y = 0.0
	if away.length() < 0.01:
		return
	var melee: bool = by.weapon in MELEE_WEAPONS
	var k: float = KNOCK_MELEE if melee else (KNOCK_ORBS if by.weapon == "orbs" else KNOCK_RANGED)
	k *= (0.15 if is_boss() else (0.35 if rank == 2 else (0.7 if rank == 1 else 1.0))) * (1.0 - 0.7 * by.rooted)   # (2026-12-30: a tank who never moved kept a whole swarm at arm's length)
	_knock = (_knock + away.normalized() * k).limit_length(KNOCK_MELEE * 1.2)
	if melee and not is_boss() and rank < 2 and _swing_t > 0.0 and _break_cd <= 0.0 and randf() > 0.7 * by.rooted:   # the swing is broken (less often by someone standing still)
		_break_cd = SWING_BREAK_CD
		_swing_t = 0.0
		attack_cd = maxf(attack_cd, 0.35)

# Damage numbers (2026-12-24: every hit had one, and a crowd was a wall of them): only crits and
# big hits, and never more than a few at once.
const BIG_HIT := 2.0           # times what one basic hit of that hero does
const NUM_GAP := 300           # ms between two numbers on the same enemy...
const NUM_FEW := 5             # ...and no more than this many on the whole screen in NUM_SPAN ms
const NUM_SPAN := 450
var _num_at := -9999
static var _nums: Array[int] = []

func _show_hit(amount: float, crit: bool) -> void:
	var by := last_hit_by if last_hit_by != null and is_instance_valid(last_hit_by) else target
	var big: bool = by != null and is_instance_valid(by) and amount >= by.damage * BIG_HIT
	if not (crit or big):
		return
	var now := Time.get_ticks_msec()
	while not _nums.is_empty() and now - _nums[0] > NUM_SPAN:
		_nums.pop_front()
	if now - _num_at < NUM_GAP or _nums.size() >= NUM_FEW:
		return
	_num_at = now
	_nums.append(now)
	var top := global_position + Vector3(randf_range(-0.7, 0.7), center_y + hit_r * 0.6 + randf_range(0.0, 0.5), randf_range(-0.7, 0.7))
	Fx.popup(get_parent(), top, Fx.dmg_text(amount) + ("!" if crit else ""),
		Color(1.0, 0.85, 0.25) if crit else Color.WHITE, 64 if crit else 56)

func take_damage(amount: float, crit: bool = false) -> void:
	if dead or burrowed or veiled:   # (a burrower under the ground can't be hit, nor a boss hiding in its lanterns)
		return
	_take_knock()
	_wait = 0   # (it feels it now)
	_regen_wait = REGEN_WAIT
	if shield > 0.0:   # a shielded one's ward takes it first
		var soak := minf(shield, amount)
		shield -= soak
		amount -= soak
		if shield <= 0.0:
			shield_broke = true
			BuffGrowth.pop(self)
			Fx.burst(get_parent(), global_position + Vector3(0, center_y, 0), AFFIXES["shielded"][0], 22, 6.0, 0.1)
			Sfx.play("block", -3.0, 1.1, global_position)
	if _is_boss or rank == 2:
		amount = minf(_armour(amount), hp)
		if arts != null and hp > amount:
			arts.hurt(amount / max_hp)
		elif pack != null and hp > amount:
			pack.hurt(amount / max_hp)
	hp -= amount
	_hit_sound(crit)
	if kind == "spitter":
		_flinch_t = 0.15
	_show_hit(amount, crit)
	var way := _blow_way()
	Fx.burst(get_parent(), global_position + Vector3(0, center_y, 0) - way * hit_r * 0.5, DungeonTheme.c("hit"), 6, 6.5, 0.07, way)
	_react()
	_flash(true)
	if hp <= 0.0:
		die()

# Outline overlays (shaders/outline.gdshader), shared by every enemy of a color.
# Settings > Outline strength (0..1): 0 = off, 1 = the original full rim. Lower values make
# the rim thinner and dimmer, so it helps you spot them without shouting.
static var _outlines := {}
static var _strength := -1.0
const OUTLINE_WIDTH := {"hero": 0.06, "boss": 0.09, "fine": 0.02, "elite": 0.06, "enemy": 0.045}   # at full strength

static func outline_strength() -> float:
	if _strength < 0.0:
		_strength = clampf(float(Settings.get_value("outline_strength")), 0.0, 1.0)
	return _strength

## The overlay to put on a model: a stencil mask pass (shaders/outline_mask.gdshader) with the
## outline itself chained after it as next_pass, so the rim only draws outside the silhouette.
## The hero uses stencil mark 2 and enemies 1, so overlapping hero and enemy outlines both show.
static var _masks := {}
static var _stencil_shaders := {}
static func outline_mat(boss: bool = false, hero: bool = false, elite: bool = false, fine := false) -> ShaderMaterial:
	var key := "hero" if hero else ("fine" if fine else "boss" if boss else ("elite" if elite else "enemy"))
	if not _outlines.has(key):
		var ref := 2 if hero else 1
		var m := ShaderMaterial.new()
		m.shader = _stencil_shader("res://shaders/outline.gdshader", ref)
		m.render_priority = 1   # after every mask (transparent pass, sorted by priority first)
		_outlines[key] = m
		var mask := ShaderMaterial.new()
		mask.shader = _stencil_shader("res://shaders/outline_mask.gdshader", ref)
		mask.render_priority = 0
		mask.next_pass = m
		_masks[key] = mask
		_style_outline(key)
	return _masks[key]

## A copy of a stencil shader with its reference swapped ("compare_..., 1;" in the file -> ref)
static func _stencil_shader(path: String, ref: int) -> Shader:
	var k := "%s|%d" % [path, ref]
	if not _stencil_shaders.has(k):
		var src: Shader = load(path)
		if ref == 1:
			_stencil_shaders[k] = src
		else:
			var s := Shader.new()
			var re := RegEx.create_from_string("(stencil_mode[^;]*compare_\\w+,\\s*)1;")
			s.code = re.sub(src.code, "${1}%d;" % ref)
			_stencil_shaders[k] = s
	return _stencil_shaders[k]

static func _style_outline(key: String) -> void:
	var s := outline_strength()
	var m: ShaderMaterial = _outlines[key]
	match key:   # colors from Settings > Visibility (bosses keep their red so they stand apart)
		"hero": m.set_shader_parameter("color", Settings.get_value("outline_hero"))
		"boss", "fine": m.set_shader_parameter("color", Color(1.0, 0.2, 0.15))   # (fine: a body with candles and claws)
		"elite": m.set_shader_parameter("color", Color(1.0, 0.75, 0.2))   # elites: gold
		_: m.set_shader_parameter("color", Settings.get_value("outline_enemy"))
	m.set_shader_parameter("width", OUTLINE_WIDTH[key] * lerpf(0.3, 1.0, s))
	m.set_shader_parameter("brightness", lerpf(0.4, 1.0, s))
	m.set_shader_parameter("far", 0.0044 * s)   # (about 2 pixels at the usual half strength)

## Settings color pickers: every outline shares these materials, so this recolors them all
static func refresh_outline_colors() -> void:
	for key in _outlines:
		_style_outline(key)

## Settings slider: restyles the shared materials, and puts outlines on or takes them off
## everything already in the level when it crosses 0.
static func set_outline_strength(s: float, main: Node) -> void:
	var was_on := outline_strength() > 0.0
	_strength = clampf(s, 0.0, 1.0)
	for key in _outlines:
		_style_outline(key)
	if main != null and was_on != (_strength > 0.0):
		set_outlines(main, _strength > 0.0)

## Turns outlines on or off for everything already in the level.
static func set_outlines(main: Node, on: bool) -> void:
	if not main.is_inside_tree():
		return
	for e in main.get_tree().get_nodes_in_group("enemies"):
		e._flash(false)
	for p in Player.all_heroes(main.get_tree()):
		p.apply_outline(on)

static var _flash_big: ShaderMaterial
static func flash_mat(big := false) -> ShaderMaterial:
	if big:   # (a boss is under fire all the time: it stays itself)
		if _flash_big == null:
			_flash_big = flash_mat().duplicate()
			_flash_big.set_shader_parameter("color", Color(1.0, 0.85, 0.7))
			_flash_big.set_shader_parameter("middle", 0.02)
			_flash_big.set_shader_parameter("edge", 0.4)
		return _flash_big
	if _flash_mat == null:
		_flash_mat = ShaderMaterial.new()
		_flash_mat.shader = load("res://shaders/flash.gdshader")
	return _flash_mat

# Hit flash: a white overlay on the body for a few frames (visual only)
var _flash_next := 0
func _flash(on: bool) -> void:
	if on:   # under steady fire it blinks, not one white shape you can't make out
		var now := Time.get_ticks_msec()
		if now < _flash_next:
			return
		_flash_next = now + 220
		if _own():
			_hero_skin.flash()
			return
	set_process(on)   # _process only counts the flash down; idle the rest of the time
	if _hero_skin != null and _hero_skin.has_method("flash"):   # (boss_rig.gd: by itself, the outline stays)
		_hero_skin.flash(on)
		if on:
			_flash_t = 0.07
			return
	var rest = outline_mat(is_boss() or rank == 2, false, rank == 1, _own()) if outline_strength() > 0.0 and not veiled else null
	for c in visual.find_children("*", "GeometryInstance3D", true, false):
		c.material_overlay = flash_mat(_is_boss or is_boss()) if on else (rest if c is MeshInstance3D else null)
	if on:
		_flash_t = 0.07

func _process(delta: float) -> void:
	if _flash_t > 0.0:
		_flash_t -= delta
		if _flash_t <= 0.0:
			_flash(false)

const HIT_SOUND := {"bow": "hit_arrow", "knives": "hit_blade", "cleave": "hit_cleave", "slam": "hit_hammer", "spin": "hit_scythe",
	"orbs": "hit_magic", "stars": "hit_magic"}
const DIE_SOUND := {"grunt": "die_grunt", "hound": "die_hound", "spitter": "die_toad", "bloater": "die_puff", "mortar": "die_puff", "bug": "die_bug",
	"spitfly": "die_bug", "ray": "die_bug", "burrower": "die_grub", "shaman": "die_man", "sniper": "die_man", "spinner": "die_man"}
static var _elite_ms := -9999

## A blow is loudest for whoever struck it; the others hear it from over there
func _hit_sound(crit: bool) -> void:
	var by: Player = last_hit_by if last_hit_by != null and is_instance_valid(last_hit_by) else null
	var what: String = "hit_stone" if kind == "boss2" else (HIT_SOUND.get(by.weapon, "hit") if by != null else "hit")
	if by == null:
		Sfx.play(what, -6.0, 1.0, global_position)
		return
	by._sfx(what, -6.0, 1.0, global_position)
	if crit:
		by._sfx("crit", -9.0, 1.0, global_position)

func die() -> void:
	if dead:   # (a bloater shot in the frame it reached you used to die, pay out and burst twice)
		return
	if Net.is_host():   # joined screens drop their copy as a corpse
		Net.event_all("edie", [net_id])
	dead = true
	if pack != null:
		pack.fallen()
	remove_from_group("enemies")
	# the kill goes to whoever landed the last hit (bloater bursts and the like: its target)
	var killer: Player = last_hit_by if last_hit_by != null and is_instance_valid(last_hit_by) else target
	if killer != null and is_instance_valid(killer):
		killer.kills += 1
		killer.on_kill(global_position, pays)
		if is_boss():
			killer.bosses_killed += 1
		last_hit_by = killer
	if killer != null and is_instance_valid(killer) and pays:   # co-op: the rest of the team gets a share
		var orbs := 8 if is_boss() else (MINI_XP if rank == 2 else (2 if rank == 1 else 1))
		for p in Player.living(get_tree()):
			if p != killer:
				p.add_xp(orbs * XP_SHARE * p.xp_mult * Player.xp_scale)
	Sfx.play("boss_die" if is_boss() else ("die_big" if rank == 2 else DIE_SOUND.get(kind, "die_grunt")), 0.0 if is_boss() or rank == 2 else -3.0,
		1.0 if is_boss() or rank == 2 else (0.85 if rank == 1 else (1.2 if base_scale.x < 0.9 else 1.0)), global_position)
	if kind == "bloater" and rank < 2:
		_burst()
	if get_parent().get("rounds") != null:   # modifiers that do something when one dies
		get_parent().rounds.enemy_died(self)
	var boom := is_boss() or rank == 2
	Fx.burst(get_parent(), global_position + Vector3(0, center_y, 0), DungeonTheme.c("hit"),
		45 if boom else 18, 8.0 if boom else 7.0, 0.2 if boom else 0.1, Vector3.ZERO if boom else _blow_way())
	if boom:
		for p in Player.all_heroes(get_tree()):   # a boss going down shakes everyone
			p.add_trauma(0.8)
		Fx.hitstop(get_tree(), 0.12)
	elif rank == 1 and pays and killer != null and is_instance_valid(killer) and not get_parent().has_rule("elites"):   # an elite: whoever got it feels it
		var now := Time.get_ticks_msec()
		if now - _elite_ms > 400:
			_elite_ms = now
			killer.add_trauma(0.3)
			killer._sfx("kill_elite", -5.0)
	if is_boss():
		for i in 10:
			_drop("coin")
		for i in 8:
			_drop("xp")
		_drop("relic" if kind in RELIC_FROM else "chest")   # (they come every 3 rounds now: a relic from each was far too much)
		_drop_pouch()   # bosses always drop a spore pouch
	elif rank == 2:   # mini boss: a rich drop
		if pays:
			for i in MINI_COINS:
				_drop("coin")
			for i in MINI_XP:
				_drop("xp")
			_drop("potion")
			_drop_pouch()
		else:   # an extra one: a few coins, no experience
			for i in MINI_COINS_EXTRA:
				_drop("coin")
		var m := get_parent()
		if title != "" and m != null and m.has_method("_banner"):
			m._banner("%s IS SLAIN" % title.to_upper(), 2.5)
	else:
		if affix == "volatile" and kind != "bloater":   # get out of the circle
			Ranged.blast(get_parent(), global_position, BURST_RADIUS, VOLATILE_DELAY, _hit_power() * BURST_DAMAGE, AFFIXES["volatile"][0], 0.0, 0.0, called())
		elif affix == "splitting":
			_split()
		elif affix == SPLITLING:   # (its parent dropped the loot)
			_leave_corpse()
			queue_free()
			return
		if not pays:
			_leave_corpse()
			queue_free()
			return
		if rank == 1 and not get_parent().has_rule("elites"):   # elite: a little extra (not when they all are)
			_drop("coin")
			_drop("coin")
			_drop("xp")
			if randf() < 0.08:
				_drop_pouch()
		elif affix != "" and randf() < 0.5:   # an ordinary one with a modifier: sometimes a coin more
			_drop("coin")
		var night: bool = get_parent() != null and get_parent().get("is_night") == true
		for i in randi_range(1, 2) + (1 if night else 0):
			if randf() < loot:
				_drop("coin")
		_drop("xp")
		var luck: float = (last_hit_by.drop_luck if last_hit_by != null else 1.0) * loot  # the killer's luck
		if randf() < SporePouch.DROP_CHANCE * luck:
			_drop_pouch()
		if randf() < 0.04 * luck * Player.THREAT.DEPTH.potions():
			_drop("potion")
		elif randf() < 0.02 * luck:
			_drop("rush")
	_leave_corpse()
	queue_free()

# The body topples and sinks into the floor for a moment. Pure decoration: the enemy
# itself (collision, group, targeting) is already gone.
static var falls_until := 0     # a boss with a death of its own is still falling (ms; main.gd _queue_menu)
func _leave_corpse() -> void:
	_flash_t = 0.0
	for c in visual.find_children("*", "GeometryInstance3D", true, false):
		c.material_overlay = null   # corpses drop the outline
	if skin != null and (_anim != null or _hero_skin != null):   # models play their own death clip, then sink into the floor
		if _hero_skin != null:
			_hero_skin.set_state("dead")
		elif _anim != null and skin.get_meta("death", "") != "":
			_anim.speed_scale = 1.1 if _rigged else 1.4
			_anim.play(skin.get_meta("death", ""), 0.05)
		var parent0 := get_parent()
		var xf0 := visual.global_transform
		remove_child(visual)
		parent0.add_child(visual)
		visual.global_transform = xf0
		if _own():   # it falls and comes apart by itself, right here
			falls_until = Time.get_ticks_msec() + int(_hero_skin.death_secs * 850.0)
			var last := visual.create_tween()
			last.tween_interval(_hero_skin.death_secs)
			last.tween_callback(visual.queue_free)
			return
		var light := rank == 0 and not _is_boss and not flyer()
		var slide := _away() * (0.0 if _is_boss else (0.35 if rank > 0 else randf_range(0.5, 1.25)))
		var tws := visual.create_tween().set_parallel(true)   # knocked over by the last hit
		tws.tween_property(visual, "global_position:x", xf0.origin.x + slide.x, 0.45).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		tws.tween_property(visual, "global_position:z", xf0.origin.z + slide.z, 0.45).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		tws.tween_property(visual, "scale", base_scale, 0.12)
		tws.tween_property(skin, "rotation", Vector3(0, 0.0 if _is_boss else randf_range(-0.5, 0.5), 0), 0.3)
		if _skin_at != Vector3.INF:
			tws.tween_property(skin, "position", _skin_at, 0.2)
		var lies := visual.position.y
		if light:   # off its feet for a moment
			var toss := visual.create_tween()
			toss.tween_property(visual, "position:y", lies + randf_range(0.06, 0.32), 0.13).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
			toss.tween_property(visual, "position:y", lies, 0.18).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
			tws.tween_property(visual, "rotation:z", 0.0, 0.2)
		if _rigged and flyer():   # out of the air and onto the floor, then as the others
			var ray := PhysicsRayQueryParameters3D.create(xf0.origin, xf0.origin + Vector3(0, -14.0, 0), 1)
			var under: Dictionary = parent0.get_world_3d().direct_space_state.intersect_ray(ray) if parent0 is Node3D else {}
			lies = (under["position"].y if not under.is_empty() else 0.0) + 0.16 * base_scale.y
			var fall := sqrt(maxf(xf0.origin.y - lies, 0.1) / 11.0)
			_anim.speed_scale = 0.42 / maxf(fall, 0.2)
			tws.tween_property(visual, "position:y", lies, fall).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
			tws.tween_property(visual, "rotation:x", 0.0, fall)
		var tw0 := visual.create_tween()
		if _hero_skin != null and _hero_skin.has_method("death_secs"):   # (dies its own way and rots away: boss_rig.gd)
			tw0.tween_interval(_hero_skin.death_secs())
		else:
			tw0.tween_interval(2.0 if rank == 2 else (1.15 if _rigged else 0.8))   # (a mini boss lies there for a moment)
			tw0.tween_property(visual, "position:y", lies - 1.5 * maxf(1.0, hit_r), 0.7)
		tw0.tween_callback(_done_with.bind(visual, _spare_body()))
		return
	var parent := get_parent()
	var xf := visual.global_transform
	remove_child(visual)
	parent.add_child(visual)
	visual.global_transform = xf
	var tw := visual.create_tween()
	if kind == "spinner" and skin != null and skin.has_node("body"):
		Dervish.fall(skin, visual)
		tw.tween_interval(1.15)
		tw.tween_property(visual, "position:y", visual.position.y - 1.0 * base_scale.y, 0.6)
		tw.tween_callback(_done_with.bind(visual, _spare_body()))
		return
	tw.set_parallel(true)
	tw.tween_property(visual, "rotation:x", visual.rotation.x - 1.4, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(visual, "position:y", visual.position.y - 1.2 * base_scale.y, 0.6).set_delay(0.3)
	tw.tween_property(visual, "scale", base_scale * 0.6, 0.6).set_delay(0.3)
	tw.chain().tween_callback(_done_with.bind(visual, _spare_body()))

## The model, if another enemy may wear it after this one
func _spare_body() -> Node3D:
	return skin if skin != null and rank < 2 and not is_boss() and variant != "thief" else null

## The corpse has sunk away: its model goes back to the pool (enemy_skins.gd), the rest is freed.
## (Static: the enemy itself is long gone by then.)
static func _done_with(vis: Node3D, body: Node3D) -> void:
	if body != null and is_instance_valid(body):
		EnemySkins.give_back(body)
	vis.queue_free()

## Gone without dying (a boss's leftovers, a copy the host no longer has)
func vanish() -> void:
	if skin != null and _spare_body() != null and not dead:
		dead = true
		EnemySkins.give_back(skin)
		skin = null
		_anim = null
		_hero_skin = null
	remove_from_group("enemies")
	queue_free()

func _drop_pouch() -> void:
	var p := SporePouch.new()
	p.player = target
	get_parent().add_child(p)
	p.global_position = global_position + Vector3(randf_range(-0.5, 0.5), 0.0, randf_range(-0.5, 0.5))

func _drop(drop_kind: String) -> void:
	var p := Pickup.new()
	p.kind = drop_kind
	p.player = target
	get_parent().add_child(p)
	p.global_position = global_position + Vector3(randf_range(-0.8, 0.8), 0.8, randf_range(-0.8, 0.8))


# ---------------- New mobs (2026-12-21) ----------------
# Burrower: a mycelium grub that travels under the floor (a moving mound of dirt and spores;
# it can't be hit down there), surfaces next to you with a warning ring, erupts (hurts
# everyone close), then fights above ground for a few seconds before diving again.
# Spore shaman: a fragile hooded mushroom that hangs back and, every few seconds, channels a
# pulse that heals the enemies round it. Kill it first.
const BURROW_SPEED := 1.7      # times its walk speed while under the ground
const BURROW_SURFACE := 2.6    # surfaces when this close to its target
const ERUPT_TELL := 0.85       # the warning ring before it bursts out
const ERUPT_RADIUS := 2.8
const ERUPT_DAMAGE := 14.0
const SURFACE_TIME := 4.5      # how long it stays up before it can dive again...
const SURFACE_MINI := 9.0      # ...the Deep Maw longer (2026-12-30: over half its fight nobody could hit it)
const UNDER_MINI := 3.0        # ...and comes up after this long down there, within 9 m of you
var _under_t := 0.0
func _up_for() -> float:
	return SURFACE_MINI if rank == 2 else SURFACE_TIME
const SHAMAN_RANGE := 11.0     # holds this far from you...
const SHAMAN_FLEE := 6.0       # ...and backs away if you're closer than this
const SHAMAN_EVERY := 5.0      # seconds between healing pulses
const SHAMAN_CHANNEL := 0.8
const SHAMAN_RADIUS := 8.0
const SHAMAN_HEAL := 0.3       # share of each enemy's max health a pulse gives back
var burrowed := false
var _erupt_t := 0.0
var _surface_t := 0.0
var _mound: Node3D
var _dig_tw: Tween
var _chan_t := 0.0

func _build_burrower() -> void:
	_make_shape(0.55, 1.4)
	touch_damage = 10.0
	attack_range = 1.8
	center_y = 0.8
	hit_r = 1.15
	_build_mound()
	set_burrowed.call_deferred(not net_puppet)   # comes out of the spawn hole already underground
	if skin != null:
		return
	var main_col := DungeonTheme.c("enemy_main")
	var dark := DungeonTheme.c("enemy_dark")
	var eye := DungeonTheme.c("enemy_eye")
	var trim := DungeonTheme.c("boss_trim")
	for i in 4:   # a fat segmented grub, rearing up at the front
		var seg := Gfx.actor(Gfx.sphere(0.5 - i * 0.06), main_col.lerp(dark, 0.25 * (i % 2)), Vector3(0, 0.55 + (3 - i) * 0.18, 0.45 - i * 0.42))
		seg.scale = Vector3(1.0, 0.85, 0.9)
		visual.add_child(seg)
		for sx: float in [-1.0, 1.0]:   # little legs
			var lg := Gfx.actor(Gfx.cyl(0.05, 0.4), dark, Vector3(sx * 0.42, 0.2, 0.45 - i * 0.42))
			lg.rotation.z = sx * 0.6
			visual.add_child(lg)
		for k in 2:   # mycelium spikes along the back
			var sp := Gfx.actor(Gfx.cone(0.07, 0.35), trim, Vector3((k - 0.5) * 0.25, 0.95 + (3 - i) * 0.18, 0.4 - i * 0.42), true)
			sp.rotation.x = -0.4
			visual.add_child(sp)
	var mouth := Gfx.actor(Gfx.cyl(0.32, 0.1), Color(0.08, 0.02, 0.03), Vector3(0, 1.15, 0.85))   # round lamprey mouth
	mouth.rotation.x = PI * 0.5
	visual.add_child(mouth)
	for k in 8:   # ring of teeth
		var a := k * TAU / 8.0
		var t := Gfx.actor(Gfx.cone(0.05, 0.18), Color(0.95, 0.92, 0.82), Vector3(cos(a) * 0.27, 1.15 + sin(a) * 0.27, 0.9))
		t.rotation = Vector3(PI * 0.5, 0, -a)
		visual.add_child(t)
	for sx: float in [-0.3, 0.3]:
		visual.add_child(Gfx.actor(Gfx.sphere(0.08), eye, Vector3(sx, 1.5, 0.6), true))

## What you see while it's under the ground
func _build_mound() -> void:
	_mound = Node3D.new()
	add_child(_mound)
	var mi := MeshInstance3D.new()
	mi.mesh = ItemKit.mesh("mound")   # earth pushed up, clods and torn roots (tools/blender/foe_gear.py)
	mi.material_override = ItemKit.gear_mat()
	mi.scale = Vector3.ONE * maxf(base_scale.x, 1.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mound.add_child(mi)
	_mound.visible = false

func set_burrowed(on: bool) -> void:
	var was := burrowed
	burrowed = on
	if visual != null:
		if _dig_tw != null:
			_dig_tw.kill()
		var bones: bool = _hero_skin != null and _hero_skin.has_method("dive")   # (the Deep Maw: mini_rig.gd)
		if on and not was and (_rigged or bones) and visual.visible and _prepped:   # noses down into its hole first
			if bones:
				_hero_skin.dive()
			else:
				_play_clip("dive")
			_dig_tw = create_tween()
			_dig_tw.tween_interval(0.42)
			_dig_tw.tween_callback(func(): visual.visible = false)
		else:
			visual.visible = not on
			if was and not on and not bones:
				_play_clip("emerge")
	if _mound != null:
		_mound.visible = on
	if not net_puppet:
		collision_layer = 0 if on else 2   # shots and swings pass over it

## Host: under the ground it races at you; close enough, it stops and erupts after a tell.
## Returns this frame's walk speed.
func _burrow_move(delta: float, d: float, move: float) -> float:
	if _mound != null and burrowed and Engine.get_physics_frames() % 6 == 0:
		Fx.burst(get_parent(), global_position + Vector3(0, 0.2, 0), DungeonTheme.c("floor_a").lightened(0.2), 2, 1.5, 0.08)
	if _erupt_t > 0.0:
		_erupt_t -= delta
		if _erupt_t <= 0.0:
			_erupt()
		return 0.0
	if burrowed:
		_under_t += delta
		if rank == 2 and _under_t > UNDER_MINI and d < 9.0 and d >= BURROW_SURFACE:   # long enough: up it comes, and its cracks run the rest of the way
			_erupt_t = ERUPT_TELL
			_play_attack()
			return 0.0
		if d < BURROW_SURFACE:
			if absf(target.global_position.y - global_position.y) < 1.6:
				_erupt_t = ERUPT_TELL
				_play_attack()   # the warning ring (joined screens too)
				return 0.0
			set_burrowed(false)   # you're up on a rock: it comes up anyway, or nobody could ever hit it
			_surface_t = _up_for()
			attack_cd = maxf(attack_cd, 0.8)
			Fx.burst(get_parent(), global_position + Vector3(0, 0.3, 0), DungeonTheme.c("floor_a"), 12, 3.0, 0.12)
			return move
		return move * BURROW_SPEED
	_under_t = 0.0
	_surface_t -= delta
	if _surface_t <= 0.0 and d > 5.0:
		set_burrowed(true)
		Fx.burst(get_parent(), global_position + Vector3(0, 0.3, 0), DungeonTheme.c("floor_a"), 12, 3.0, 0.12)
	return move

func _erupt() -> void:
	set_burrowed(false)
	_surface_t = _up_for()
	attack_cd = 0.8
	Sfx.play("erupt", -4.0, 1.0, global_position)
	for p in Player.living(get_tree()):
		var to: Vector3 = p.global_position - global_position
		if to.length() < ERUPT_RADIUS + 3.0:
			p.add_trauma(0.3)
		if to.length() < ERUPT_RADIUS and absf(to.y) < 2.0:
			p.hurt(_hit_power() * ERUPT_DAMAGE, self)

## The warning ring, then dirt flying when it bursts out (host and joined screens)
func _erupt_fx() -> void:
	var at := global_position
	var par := get_parent()
	Fx.shockwave(par, at + Vector3(0, 0.05, 0), ERUPT_RADIUS, DungeonTheme.c("boss_trim"))
	var t := get_tree().create_timer(ERUPT_TELL, false)
	t.timeout.connect(func():
		if is_instance_valid(par):
			Fx.burst(par, at + Vector3(0, 0.4, 0), DungeonTheme.c("floor_a").lightened(0.1), 26, 7.0, 0.16)
			Fx.burst(par, at + Vector3(0, 0.6, 0), DungeonTheme.c("boss_trim"), 12, 5.0, 0.1)
		if is_instance_valid(self) and net_puppet:
			set_burrowed(false))

func _build_shaman() -> void:
	_make_shape(0.45, 1.8)
	attack_range = 0.0   # never melees
	center_y = 1.0
	hit_r = 1.0
	shoot_cd = randf_range(2.0, SHAMAN_EVERY)
	if skin != null:
		return
	var dark := DungeonTheme.c("enemy_dark")
	var heal := Color(0.45, 1.0, 0.5)
	var robe := Gfx.cone(0.55, 1.3)   # a hooded robe of moss
	robe.top_radius = 0.22
	visual.add_child(Gfx.actor(robe, Color(0.22, 0.32, 0.16), Vector3(0, 0.65, 0)))
	var cap := Gfx.actor(Gfx.cone(0.6, 0.9), Color(0.45, 0.2, 0.5), Vector3(0, 1.75, 0))   # a tall drooping cap
	cap.rotation.x = 0.25
	visual.add_child(cap)
	var brim := Gfx.actor(Gfx.cyl(0.62, 0.06), Color(0.35, 0.15, 0.4), Vector3(0, 1.35, 0))
	visual.add_child(brim)
	for sx: float in [-0.13, 0.13]:   # eyes glowing under the cap
		visual.add_child(Gfx.actor(Gfx.sphere(0.06), heal, Vector3(sx, 1.2, 0.3), true))
	var staff := Gfx.actor(Gfx.cyl(0.04, 2.0), dark, Vector3(0.5, 1.0, 0.2))
	staff.rotation.z = -0.1
	visual.add_child(staff)
	visual.add_child(Gfx.actor(Gfx.sphere(0.17), heal, Vector3(0.6, 2.05, 0.2), true))   # glowing orb on top
	for k in 4:   # little mushrooms growing on its shoulders
		var a := k * TAU / 4.0 + 0.4
		var m := Gfx.actor(Gfx.sphere(0.09), Color(0.9, 0.5, 0.3), Vector3(cos(a) * 0.3, 1.25, sin(a) * 0.3))
		m.scale.y = 0.5
		visual.add_child(m)

## Host: every few seconds it stops, channels, and heals everything round it
func _shaman_tick(delta: float) -> void:
	if _chan_t > 0.0:
		_chan_t -= delta
		if _chan_t <= 0.0:
			for e in get_tree().get_nodes_in_group("enemies"):
				if e == self or e.dead or e.is_boss() or e.global_position.distance_to(global_position) > SHAMAN_RADIUS:
					continue
				var gain: float = e.max_hp * SHAMAN_HEAL * (0.5 if e.rank == 2 else 1.0)
				if e.hp < e.max_hp:
					e.hp = minf(e.max_hp, e.hp + gain)
					Fx.beam(get_parent(), global_position + Vector3(0, 2.0, 0), e.global_position + Vector3(0, e.center_y, 0), Color(0.45, 1.0, 0.5))
		return
	shoot_cd -= delta
	if shoot_cd <= 0.0:
		shoot_cd = SHAMAN_EVERY
		_chan_t = SHAMAN_CHANNEL
		_play_attack()

func _pulse_fx() -> void:
	var at := global_position
	var par := get_parent()
	Fx.burst(par, at + Vector3(0, 2.0, 0), Color(0.45, 1.0, 0.5), 14, 2.5, 0.1)
	Sfx.play("chant", -10.0, 1.0, global_position)
	var t := get_tree().create_timer(SHAMAN_CHANNEL, false)
	t.timeout.connect(func():
		if is_instance_valid(par):
			Fx.shockwave(par, at + Vector3(0, 0.1, 0), SHAMAN_RADIUS, Color(0.45, 1.0, 0.5)))


# ---------------- The Spore Matriarch (first boss), 2026-12-21 overhaul ----------------
# She was slow and only fired three slow globs every 3.5 s. Now she has three phases (100%,
# under 60%, under 30% health) and five moves, each with a wind-up you can read:
#   fan    - an aimed spread of spore globs (5, then 7), leading where you run
#   slam   - when you're close: a big shockwave round her (the ring shows its reach)
#   rain   - glowing circles appear under every hero; a moment later spore mortars land there
#            and leave a pool that hurts while you stand in it (phase 2+)
#   charge - when you're far: she roars, then barrels at you in a straight line (phase 2+)
#   brood  - buds a bloater and grunts out of her body (phase 2+, slow cooldown)
# Phase changes: a roar, a shockwave and a banner; every cooldown gets shorter.
const M_SURGE_FROM := 10.0     # walks faster when her target is this far...
const M_SURGE := 1.35          # ...by this much (was 1.45)
const M_TELL := 0.6            # wind-up for most moves
const M_FAN_EVERY := 3.0
const M_FAN_DMG := 14.0
const M_FAN_SPEED := 17.0
const M_SLAM_EVERY := 4.5
const M_SLAM_RADIUS := 6.0
const M_SLAM_DMG := 24.0
const M_RAIN_EVERY := 7.5
const M_RAIN_DELAY := 1.15     # from the circles showing to the mortars landing
const M_RAIN_RADIUS := 2.3
const M_RAIN_DMG := 16.0
const M_POOL_TIME := 4.0       # the spore pool a mortar leaves...
const M_POOL_DPS := 8.0        # ...hurts this much a second while you stand in it
const M_CHARGE_EVERY := 8.0
const M_CHARGE_FROM := 9.0     # only charges at a target further than this
const M_CHARGE_SPEED := 3.4    # times her walk speed
const M_CHARGE_TIME := 1.1
const M_CHARGE_DMG := 26.0
const M_BROOD_EVERY := 16.0
var _phase := 1
var _m_cd := {"fan": 1.5, "slam": 2.0, "rain": 4.0, "charge": 5.0, "brood": 8.0}
var _charge_hit := false
var _pools: Array = []          # [pos, seconds left]
var _rain_at: Array = []        # spots the next mortars land on
var _rain_t := 0.0

func _boss1_attacks(delta: float, d: float) -> void:
	var want := 3 if hp < max_hp * 0.3 else (2 if hp < max_hp * 0.6 else 1)
	if want > _phase:
		_phase = want
		_enrage()
	var quick: float = [1.0, 1.0, 0.75, 0.55][_phase]   # cooldowns shrink each phase
	for k in _m_cd:
		_m_cd[k] -= delta / quick
	if _rain_t > 0.0:
		_rain_t -= delta
		if _rain_t <= 0.0:
			_m_rain_land()
	if _tell_t > 0.0 or _lunge_t > 0.0:
		return
	var tp := target.global_position
	if d < M_SLAM_RADIUS - 0.5 and _m_cd["slam"] <= 0.0 and absf(tp.y - global_position.y) < 2.5:
		_m_cd["slam"] = M_SLAM_EVERY
		Fx.warn(get_parent(), global_position, M_SLAM_RADIUS, DungeonTheme.c("boss_trim"), M_TELL + 0.15)
		_tell("m_slam", M_TELL + 0.15)
	elif _phase >= 2 and d > M_CHARGE_FROM and _m_cd["charge"] <= 0.0:
		_m_cd["charge"] = M_CHARGE_EVERY
		_m_cd["fan"] = maxf(_m_cd["fan"], 1.5)
		_tell("m_charge", M_TELL + 0.2)
	elif _phase >= 2 and _m_cd["rain"] <= 0.0:
		_m_cd["rain"] = M_RAIN_EVERY
		_tell("m_rain", 0.4)
	elif _phase >= 2 and _m_cd["brood"] <= 0.0:
		_m_cd["brood"] = M_BROOD_EVERY
		_tell("m_brood", M_TELL)
	elif _m_cd["fan"] <= 0.0 and d < 26.0:
		_m_cd["fan"] = M_FAN_EVERY
		_tell("m_fan", M_TELL * 0.75)

func _enrage() -> void:
	Sfx.play("voice_boss", 0.0, 1.0 if _phase == 2 else 0.88, global_position)
	Fx.shockwave(get_parent(), global_position + Vector3(0, 0.1, 0), 9.0, DungeonTheme.c("boss_trim"))
	for p in Player.living(get_tree()):
		p.add_trauma(0.5)
	var m := get_parent()
	if m.has_method("_banner"):
		var nm: String = m.boss_title if m.get("boss_title") else "The boss"
		m._banner("%s %s!" % [nm.to_upper(), "IS ENRAGED" if _phase == 2 else "IS FRENZIED"], 2.5)
	_tell("", 1.1)   # she rears up and wails before she goes on
	art_pose("m_roar", 1.5)
	speed *= 1.12
	visual.scale = base_scale * 1.05   # swells a little each phase
	base_scale = visual.scale

func _m_fan() -> void:
	Sfx.play("spit", -1.0, 0.85, global_position)
	target.add_trauma(0.2)
	var origin := global_position + Vector3(0, center_y + 0.8, 0)
	var aim := _aim_at(origin, M_FAN_SPEED, 0.6)
	var n := 5 if _phase < 3 else 7
	for i in n:
		var ang := (i - (n - 1) * 0.5) * 0.16
		_hostile_shot(origin, aim.rotated(Vector3.UP, ang), M_FAN_DMG, M_FAN_SPEED, 3.0, "spore")

func _m_slam() -> void:
	Sfx.play("slam_big", 0.0, 0.9, global_position)
	Fx.shockwave(get_parent(), global_position + Vector3(0, 0.1, 0), M_SLAM_RADIUS, DungeonTheme.c("hit"))
	Fx.burst(get_parent(), global_position + Vector3(0, 0.4, 0), DungeonTheme.c("boss_trim"), 30, 8.0, 0.15)
	for p in Player.living(get_tree()):
		var to: Vector3 = p.global_position - global_position
		if Vector2(to.x, to.z).length() < M_SLAM_RADIUS + 3.0:
			p.add_trauma(0.45)
		if Vector2(to.x, to.z).length() < M_SLAM_RADIUS and absf(to.y) < 2.5:
			p.hurt(_hit_power() * M_SLAM_DMG, self)

## Circles under every hero (and, later on, a couple more round them); mortars land after a beat
func _m_rain() -> void:
	_rain_at.clear()
	var col := DungeonTheme.c("boss_trim")
	for p in Player.living(get_tree()):
		var ahead: Vector3 = p.global_position + Vector3(p.velocity.x, 0, p.velocity.z) * 0.5
		_rain_at.append(Vector3(ahead.x, p.global_position.y, ahead.z))
		for k in (1 if _phase < 3 else 3):
			var a := randf() * TAU
			_rain_at.append(p.global_position + Vector3(cos(a), 0, sin(a)) * randf_range(3.0, 5.5))
	for at: Vector3 in _rain_at:
		Fx.warn(get_parent(), at, M_RAIN_RADIUS, col, M_RAIN_DELAY)
	_rain_t = M_RAIN_DELAY
	Sfx.play("lob", -2.0, 0.85, global_position)
	Fx.burst(get_parent(), global_position + Vector3(0, center_y + 1.5, 0), col, 20, 6.0, 0.14)

func _m_rain_land() -> void:
	var col := DungeonTheme.c("boss_trim")
	for at: Vector3 in _rain_at:
		Fx.burst(get_parent(), at + Vector3(0, 0.4, 0), col, 16, 6.0, 0.14)
		for p in Player.living(get_tree()):
			var to: Vector3 = p.global_position - at
			if Vector2(to.x, to.z).length() < M_RAIN_RADIUS and absf(to.y) < 2.5:
				p.add_trauma(0.3)
				p.hurt(_hit_power() * M_RAIN_DMG, self)
		Fx.warn(get_parent(), at, M_RAIN_RADIUS * 0.8, col.darkened(0.3), M_POOL_TIME)   # the pool left behind
		_pools.append([at, M_POOL_TIME])
	Sfx.play("blast", -2.0, 0.85, _rain_at[0] if not _rain_at.is_empty() else global_position)
	_rain_at.clear()

var _pool_tick := 0.0
func _tick_pools(delta: float) -> void:
	_pool_tick -= delta
	var bite := _pool_tick <= 0.0   # hurts in ticks, twice a second
	if bite:
		_pool_tick = 0.5
	for i in range(_pools.size() - 1, -1, -1):
		_pools[i][1] -= delta
		if _pools[i][1] <= 0.0:
			_pools.remove_at(i)
			continue
		var at: Vector3 = _pools[i][0]
		for p in Player.living(get_tree()):
			var to: Vector3 = p.global_position - at
			if bite and Vector2(to.x, to.z).length() < M_RAIN_RADIUS * 0.8 and absf(to.y) < 1.5:
				p.hurt(_hit_power() * M_POOL_DPS * 0.5, null, called())
