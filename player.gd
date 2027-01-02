class_name Player
extends CharacterBody3D
## Third-person adventurer. Moves, jumps (twice), has two movement moves (hero_moves.gd), and auto-fires bolts.
## The model, shot color and floating particles come from DungeonTheme.

signal died
signal damaged
signal leveled_up
signal bonus_picked(kind: String)   # "chest" or "relic"

# ---- Who controls this hero (co-op step 1, 2026-12-19: see COOP_PLAN.md) ----
# There can be several heroes in a run. The local one is yours: it reads the keyboard, mouse
# and controller, owns the camera and plays its own sounds. Any other hero is driven through
# the same input fields below, by a test bot (player_bot.gd) now and by the network later.
var is_local := true
const HERO_LAYER := 1 << 4       # physics layer 5: heroes only. Enemies collide with it; heroes
                                 # don't (teammates pass through each other) and world rays skip it.
var hero_override := ""          # play this hero instead of the one picked on the title screen
var move_input := Vector2.ZERO   # -1..1 per axis, like Input.get_vector("left", "right", "fwd", "back")
var want_jump := false           # "just pressed" flags: set by whoever drives the hero, used up here
var want_slide := false          # Shift: the hero's first movement move (hero_moves.gd)
var want_move2 := false          # Ctrl or C: the second
var want_ability := false
var board_pad := false           # the Tab board is up and being used with a controller (tab_board.gd)
var input_blocked := false       # your hero while a menu is open in co-op (main.gd): stands still

# ---- Online co-op (step 3: net.gd, net_world.gd) ----
# net_peer: which player this hero belongs to (1 = the host, a joined player's id, 100+ for
# test bots; 0 = offline). net_puppet: its position comes over the network instead of from
# its own movement (the other players' heroes). sim_combat: it attacks, uses abilities and
# runs its upgrades here. Only the host fights: on a joined player's screen every hero,
# your own included, shows the attacks the host reports.
var net_peer := 0
var net_puppet := false
var sim_combat := true
var net_pos := Vector3.ZERO
var net_body_yaw := 0.0
var net_anim := "idle"
var net_attacks := 0             # host: attacks made (snapshots carry it); joined: the last count seen

# ---- Reviving a downed hero (co-op, 2026-12-20; main.gd _update_revives) ----
# A living teammate standing on a downed hero brings them back. The first revive takes
# REVIVE_BASE seconds, each one after that REVIVE_STEP longer (5, 10, 15...); every round
# cleared takes one step off again (never under REVIVE_BASE). The host decides; snapshots
# carry revive_tier and revive_progress so every screen can draw the ring over the body.
const REVIVE_BASE := 5.0
const REVIVE_STEP := 5.0
const REVIVE_RANGE := 2.2        # metres (flat) a teammate must be from the body
var revive_tier := 0
var blessings := 0   # altar blessings bought this run (each costs more)
var trades := {}      # merchant wares bought this run: ware -> how many (wares.gd)
var draughts := 0  # bought at the altar this run: each makes the next dearer (main.gd shop_price)
var vials := 0
var ready_up := false   # between rounds: start the next one (main.gd press_ready)
var rerolls := 0   # upgrade rerolls this run: each costs more (main.gd reroll_cost)
var revive_progress := 0.0       # seconds stood on so far while down

func revive_need() -> float:
	return REVIVE_BASE + REVIVE_STEP * revive_tier

# ---- Stats (edit freely) ----
var max_hp: float = 100.0
var hp: float = 100.0
var speed: float = 8.0
static var entrance_safe := 0.0   # nobody can be hurt for this long after a boss's entrance (boss_intro.gd)
static var omen_speed := 1.0   # omens (main.gd OMENS): heroes' speed and damage this round
static var omen_dmg := 1.0
static var omen_stamina := 1.0   # times stamina coming back
static var omen_moves := 1.0     # times how fast Shift and Ctrl come back (Q: rounds_extra.gd "silence")
static var omen_frail := 1.0     # times damage heroes take
static var omen_bond := 0.0      # Blood bond: share of a hit every teammate feels
var jump_speed: float = 9.0
var gravity: float = 24.0
var max_jumps: int = 2
var damage: float = 1.0
var fire_delay: float = 0.7
var projectiles: int = 1
var pickup_range: float = 4.0
var attack_range: float = 30.0
var rush_time: float = 0.0
var rush_dmg: float = 0.0        # extra damage while rushing (start_rush; host-side, like all combat)
var crit_chance: float = 0.05
var crit_mult: float = 2.0

# ---- Progress ----
var xp: float = 0.0
var xp_needed: float = 5.0
var level: int = 1
var coins: int = 0
var kills: int = 0
var bosses_killed: int = 0
var is_dead: bool = false
var ling_at := Vector3.INF   # down in co-op: where their rotling is (rotling.gd; INF: none)
var ling_yaw := 0.0
var hero_name: String = "Delver"   # shown on the HUD hero plate
var player_name: String = ""       # online co-op: the name its player typed (lobby), shown over the hero

## Who this is, for banners and tags: the player's name online, else the hero's
func display_name() -> String:
	return player_name if player_name != "" else hero_name

# ---- Hero (heroes.gd): weapon, passive and ability ----
var hero_id: String = "delver"
var hero: Dictionary
var weapon: String = "bow"
var model: HeroModel          # null = the old block figure
const HERO_MOVES := preload("res://hero_moves.gd")
var moves = HERO_MOVES.new(self)   # the Shift and Ctrl moves
var dmg_taken: float = 1.0:   # Sellsword passive, Thick hide, Heart of the mountain
	set(v):
		dmg_taken = maxf(v, TAKEN_MIN)
var regen: float = 0.0        # Spore Witch passive
var heal_per_kill: float = 0.0  # Reaper passive
var shield_every: float = 0.0   # Bulwark passive: blocks one hit this often
var shield_cd: float = 0.0
var ability_cd: float = 0.0
var ability_time: float = 0.0   # >0 while a timed ability runs (whirlwind, shield wall, death mark)
var dmg_mult: float = 1.0       # Death mark
var _spin_tick: float = 0.0
var _orbs: Node3D
var _orb_hits: Dictionary = {}  # enemy id -> time it can be hit again by an orb
var _clock: float = 0.0
# Power-up and milestone perks (main.gd upgrade lists)
var coin_luck: float = 0.0       # chance per kill of a bonus coin
var coin_mult: int = 1           # coins per coin pickup
# Balance (2026-12-22): damage and attack speed upgrades add up instead of multiplying each other
# (six Whetstones = +120%, not x3), extra shots are weaker than the first, and healing from
# fighting has a limit per second. The numbers behind each card are in main.gd (pools).
const RATE_MAX := 1.5            # attack speed upgrades stop at +150%
const PERIOD_MIN := 0.3          # with everything running (rush, Bloodrush, Death mark): never under this x the weapon's own delay
const EXTRA_SHOT := 0.45         # each shot after the first deals this share of the damage
const CRIT_MAX := 0.75
const TAKEN_MIN := 0.5           # damage reduction stops at half (2026-12-29: was 60%)
const ARMOUR_LEAST := 0.7        # flat armour leaves at least this much of a hit (was half: small bites did nothing)
const LEECH_RATE := 4.0          # healing from kills and hits: at most this much health a second...
const LEECH_POOL := 12.0         # ...saved up to this much
const SPEED_MAX := 1.6           # move speed upgrades stop at +60%
const BLADE_DMG := 0.45          # Orbiting blades: x your damage per cut...
var blade_mult := 1.0            # ...x this (every pair after the first adds half)
var dmg_up := 0.0                # damage from upgrades so far (0.4 = +40%)
var rate_up := 0.0               # attack speed from upgrades so far
var _leech := LEECH_POOL

func add_damage(share: float) -> void:
	damage *= (1.0 + dmg_up + share) / (1.0 + dmg_up)
	dmg_up += share

func add_rate(share: float) -> void:
	var to := minf(rate_up + share, RATE_MAX)
	fire_delay *= (1.0 + rate_up) / (1.0 + to)
	rate_up = to

func add_speed(share: float) -> void:
	speed = minf(speed + float(hero["speed"]) * share, maxf(speed, float(hero["speed"]) * SPEED_MAX))

## Healing from fighting (Leech moss, Harvest), out of a pool that refills slowly
func leech(amount: float) -> void:
	var got := minf(amount, minf(_leech, max_hp - hp))
	if got > 0.0:
		_leech -= got
		hp += got

const ABILITY_CD_MIN := 0.4      # cooldown cuts stop at 60%, so no ability can run without a gap
var ability_cd_mult: float = 1.0:
	set(v):
		ability_cd_mult = maxf(v, ABILITY_CD_MIN)
var nova_every: float = 0.0      # Spore nova: seconds between pulses (0 = none)
var _nova_t: float = 0.0
var blossom: bool = false        # Death blossom: kills burst
var blossom_dmg := 0.35          # x your damage, BLOSSOM_R round the body (2027-01-01: was 0.8 within 3.5 m, far too strong)
const BLOSSOM_R := 2.8
var _blossoming := false
var blades: int = 0              # Orbiting blades (non-witch heroes; the witch gets more orbs)
var _blades: Node3D
var _blade_hits: Dictionary = {}
var revives: int = 0             # Second heart
# 2026-12-18 upgrade batch (main.gd _upgrade_pool / _milestone_pool / _epic_pool)
var pierce_bonus: int = 0        # shots pass through this many more enemies
var execute_bonus: float = 0.0   # extra damage to enemies under 30% health
var boss_dmg: float = 1.0        # damage multiplier against bosses
var lifesteal_chance: float = 0.0  # chance per hit to heal 1
var chill_chance: float = 0.0    # chance per hit to slow the enemy for 1.5 s
var frenzy: float = 0.0          # seconds of +25% attack speed after each kill
var _frenzy_t := 0.0
var berserk := 0.0               # Berserker's rhythm: this much more attack speed at no health, none at full
var overcharged := false         # Overcharge: Mighty spores for a few seconds after your ability
const OVERCHARGE := 5.0
var wild := 0.0                  # host: what the cavern upgrades add, x your damage a second (cavern_cards.gd, for threat.gd)
var flat_armor: float = 0.0      # taken off every hit (never below half of it)
var second_wind: bool = false    # regenerate 3 hp/s while under 30% health
var drop_luck: float = 1.0       # potion / rush vial / spore pouch drop chances multiplied by this
var spore_buffs: Dictionary = {}  # spore pouch buffs (spore_pouch.gd): id -> seconds left
const MOVE_CD_MIN := 0.65        # Shift and Ctrl cooldown cuts stop at 35% in all
var slide_cd_mult: float = 1.0:  # Shift and Ctrl cooldowns (Swift boots)
	set(v):
		slide_cd_mult = maxf(v, MOVE_CD_MIN)
var _q_denied := 0.0             # >0 just after Q was pressed too early (the HUD slot shakes)
var xp_mult: float = 1.0
static var xp_scale := 1.0       # what one soul orb is worth this round (main.gd _set_loot)
const SECOND_UNDER := 0.4       # Second wind: under this share of full health...
const SECOND_HEAL := 0.05       # ...this much of it back a second
var aura_dmg: float = 0.0        # Static field: damage per pulse (x damage) to enemies within 3.5 m
var _aura_t := 0.0
var chain_every: int = 0         # Chain spark: every Nth attack arcs to a few more enemies
var _chain_n := 0
var thorns: float = 0.0          # enemies that hit you take this x your damage

## Extra HUD chips [text, color]
func status_chips() -> Array:
	var out: Array = []
	if shield_every > 0.0:
		out.append(["SHIELD READY" if shield_cd <= 0.0 else "SHIELD %ds" % ceili(shield_cd), Color(0.5, 0.7, 1.0)])
	if ability_time > 0.0:
		out.append(["%s %.0fs" % [hero["ability"].to_upper(), ceilf(ability_time)], hero["color"]])
	if revives > 0:
		out.append(["SECOND HEART" + (" x%d" % revives if revives > 1 else ""), Color(1.0, 0.45, 0.5)])
	if shaken:
		out.append(["Shaken -%d%% XP" % roundi((1.0 - SHAKEN_XP) * 100.0), Color(1.0, 0.45, 0.4)])
	for id in spore_buffs:
		var b: Dictionary = SporePouch.BUFFS[id]
		out.append(["%s %ds" % [b["name"], ceili(spore_buffs[id])], b["color"]])
	return out

## Ability slot on the HUD
func ability_info() -> Dictionary:
	if hero.is_empty():
		return {}
	return {"name": hero["ability"], "secs": ability_cd, "full": hero["cooldown"] * ability_cd_mult,
		"active": ability_time > 0.0, "denied": _q_denied > 0.0}

func _apply_hero() -> void:
	hero_id = hero_override if hero_override != "" else Heroes.current()
	hero = Heroes.data(hero_id)
	hero_name = hero["name"]
	weapon = hero["weapon"]
	max_hp = hero["hp"]
	hp = max_hp
	speed = hero["speed"]
	damage = hero["damage"]
	fire_delay = hero["delay"]
	attack_range = hero["range"]
	match hero_id:
		"delver":
			crit_chance += 0.05
		"sellsword":
			dmg_taken = 0.85
		"witch":
			regen = 1.0
		"bulwark":
			shield_every = 12.0
		"reaper":
			heal_per_kill = 1.0
		"emily":
			_ward_t = WARD_EVERY * 0.5

const SLIDE_LEN := 0.7
const LOOK_SPEED := 2.4   # arrow-key camera speed (radians per second)

var yaw: float = 0.0
var pitch: float = -0.35
var jumps_left: int = 2
var sliding: bool = false
var slide_time: float = 0.0
var slide_cd: float = 0.0
var slide_dir: Vector3 = Vector3.ZERO
var fire_cd: float = 0.0
var invuln: float = 0.0
var pivot: Node3D
var body: Node3D
var cam: Camera3D
var muzzle: OmniLight3D
var trauma: float = 0.0   # camera shake amount, 0 to 1

func _ready() -> void:
	add_to_group("player")
	reset_physics_interpolation.call_deferred()   # (once it's been put in place)
	collision_layer = HERO_LAYER   # its own layer: heroes pass through each other (co-op)
	collision_mask = 1 | Ledge.RIM_LAYER   # the world, plus what only heroes bump into (tunnels.gd)
	for w in get_tree().get_nodes_in_group(Scenery.WRAPS):   # (scenery.gd _fit_heroes has the real surface)
		add_collision_exception_with(w)
	var shape := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.45
	cap.height = 1.8
	shape.shape = cap
	shape.position.y = 0.9
	add_child(shape)

	body = Node3D.new()
	add_child(body)
	_apply_hero()
	model = HeroModel.new()
	body.add_child(model)
	model.hat_color = Heroes.data(hero_id).get("hat", Color(0, 0, 0, 0))
	model.gear = Heroes.data(hero_id).get("gear", {})   # signature cape, plates, horns... (hero_model.gd)
	if not model.setup(Heroes.look(hero_id), weapon):
		model.queue_free()
		model = null
		_build_model()   # model files missing: the old block figure
	if weapon == "orbs":
		_build_orbs()

	pivot = Node3D.new()
	pivot.position = Vector3(0, 1.7, 0)
	add_child(pivot)
	cam = Camera3D.new()
	CharLight.follow(cam)
	cam.position = Vector3(0, 0, 8)
	cam.fov = Settings.fov
	pivot.add_child(cam)
	cam.current = is_local
	# Smooth at high refresh rates (2026-12-20): the hero is drawn between physics ticks
	# (physics interpolation, project.godot), and the camera is placed every rendered frame
	# from that smoothed position and the current mouse angle (_process -> _update_cam),
	# not 60 times a second with everything else: that judder read as lag even at 240 fps.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	cam.top_level = true
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	if is_local:
		add_child(ZOOM.new())

	if model != null:   # headlamp
		var lamp := SpotLight3D.new()
		lamp.light_color = DungeonTheme.c("player_glow").lerp(Color.WHITE, 0.4)
		lamp.light_energy = 6.0
		lamp.spot_range = 24.0
		lamp.spot_angle = 38.0
		lamp.position = Vector3(0, 1.7, 0.35)
		lamp.rotation.y = PI   # spotlights shine down -Z; the body faces +Z
		lamp.rotation.x = -0.25
		body.add_child(lamp)

	var aura := OmniLight3D.new()   # soft light around the hero so you never lose them in the dark
	aura.light_color = Color(0.75, 0.9, 1.0)
	aura.light_energy = 0.9
	aura.omni_range = 7.0
	aura.shadow_enabled = false
	aura.position = Vector3(0, 2.6, 0)
	add_child(aura)
	apply_outline.call_deferred(Enemy.outline_strength() > 0.0)

	muzzle = OmniLight3D.new()   # quick flash of light each time you fire
	muzzle.light_color = DungeonTheme.c("shot")
	muzzle.light_energy = 0.0
	muzzle.omni_range = 8.0
	muzzle.position = Vector3(0, 1.6, 0)
	add_child(muzzle)
	_add_motes()

# Spores drifting around the player (looks only)
func _add_motes() -> void:
	var col: Color = DungeonTheme.c("motes")
	var rise: float = DungeonTheme.get_data()["motes_rise"]
	# 2026-12-20: toned down (was 900 specks 0.11 across at double brightness, hanging all round
	# you), tinted in the map's spore colors, and rising up off the floor. Thicker plumes come from weather.gd build_vents.
	var p := GPUParticles3D.new()
	p.amount = 240
	p.lifetime = 9.0
	p.preprocess = 9.0
	p.local_coords = false
	p.visibility_aabb = AABB(Vector3(-40, -25, -40), Vector3(80, 50, 80))
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = Vector3(24, 0.5, 24)
	m.direction = Vector3(0, 1, 0)
	m.spread = 20.0
	m.initial_velocity_min = rise * 0.5
	m.initial_velocity_max = rise * 1.5
	m.gravity = Vector3(0.15, rise * 0.2, 0.1)
	m.turbulence_enabled = true
	m.turbulence_noise_strength = 0.6
	m.scale_min = 0.4
	m.scale_max = 1.0
	m.color_initial_ramp = Weather.spore_ramp(DungeonTheme.get_data())
	p.process_material = m
	var q := QuadMesh.new()
	q.size = Vector2(0.065, 0.065)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.billboard_keep_scale = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_texture = Gfx.dot_texture()   # soft round speck (was a hard square)
	mat.vertex_color_use_as_albedo = true    # (the ramp's color)
	var glow := 1.3   # the spores glow a little
	mat.albedo_color = Color(glow, glow, glow, col.a * 0.8)
	q.material = mat
	p.draw_pass_1 = q
	p.position = Vector3(0, 0.3, 0)
	add_child(p)

# Placeholder model built from shapes: a delver (only used if the hero model files are missing)
func _build_model() -> void:
	var main_col := DungeonTheme.c("player_main")
	var trim := DungeonTheme.c("player_trim")
	var skin := DungeonTheme.c("player_skin")
	var glow := DungeonTheme.c("player_glow")
	var dark := Color(0.08, 0.08, 0.1)
	var cm := CapsuleMesh.new()
	cm.radius = 0.45
	cm.height = 1.6
	body.add_child(Gfx.actor(cm, main_col, Vector3(0, 0.9, 0)))
	body.add_child(Gfx.actor(Gfx.cyl(0.47, 0.12), dark, Vector3(0, 0.85, 0)))
	for sx in [-1.0, 1.0]:
		body.add_child(Gfx.actor(Gfx.box(Vector3(0.26, 0.3, 0.42)), dark, Vector3(sx * 0.2, 0.15, 0.06)))
	body.add_child(Gfx.actor(Gfx.box(Vector3(0.7, 0.8, 0.4)), trim, Vector3(0, 1.1, -0.55)))   # pack
	body.add_child(Gfx.actor(Gfx.cyl(0.12, 0.7), Color(0.6, 0.5, 0.35), Vector3(0, 1.6, -0.55)))   # rolled bedroll
	body.add_child(Gfx.actor(Gfx.sphere(0.3), skin, Vector3(0, 1.85, 0)))
	body.add_child(Gfx.actor(Gfx.cyl(0.33, 0.22), trim, Vector3(0, 2.05, 0)))   # cap
	body.add_child(Gfx.actor(Gfx.cyl(0.08, 0.08), glow, Vector3(0, 2.05, 0.32), true))   # lamp
	var lamp := SpotLight3D.new()
	lamp.light_color = glow
	lamp.light_energy = 6.0
	lamp.spot_range = 24.0
	lamp.spot_angle = 30.0
	lamp.position = Vector3(0, 2.05, 0.36)
	lamp.rotation.y = PI   # spotlights shine down -Z; the body faces +Z
	lamp.rotation.x = -0.25   # tilt slightly down
	body.add_child(lamp)

## Cyan rim around the hero's model (Settings > Outline strength), plus a faint see-through
## silhouette wherever scenery hides the hero (shaders/xray.gdshader). The silhouette stays on
## even with outlines off, so you never lose yourself behind a mushroom.
static var _xray: ShaderMaterial
static var _seen: ShaderMaterial   # marks where the hero is in plain sight, first (shaders/xray_seen.gdshader)
static func xray_mat() -> ShaderMaterial:
	if _xray == null:
		_xray = ShaderMaterial.new()
		_xray.shader = load("res://shaders/xray.gdshader")
		_xray.render_priority = 10   # after the decor it shows through
		_seen = ShaderMaterial.new()
		_seen.shader = load("res://shaders/xray_seen.gdshader")
		_seen.render_priority = 9
		_seen.next_pass = _xray
	_xray.set_shader_parameter("color", Settings.get_value("outline_hero"))
	return _seen

func apply_outline(on: bool) -> void:
	var mat: Material = xray_mat()
	if on:
		mat = Enemy.outline_mat(false, true)   # stencil mask -> outline -> (this) silhouette
		mat.next_pass.next_pass = xray_mat()
	for c in body.find_children("*", "MeshInstance3D", true, false):
		c.material_overlay = mat

# ---------------- Animation (hero_model.gd) ----------------
var _air_t := 0.0
var _slide_look := "roll"      # a landing roll, or Huntress's dash (both sat down on the floor and slid, 2026-12-30)
func _update_anim(delta: float, moving: bool) -> void:
	moves.look(net_anim if net_puppet else anim_now(), delta)
	if model == null:
		return
	_air_t = 0.0 if is_on_floor() or _caught_t > 0.1 else _air_t + delta
	if is_dead:
		model.set_state("dead")
	elif moves.busy():
		model.set_state(moves.pose())
	elif sliding:
		model.set_state(_slide_look)
	elif _air_t > 0.12:
		model.set_state("jump")
	elif moving:
		model.set_state("run")
	else:
		model.set_state("idle")

func add_trauma(amount: float) -> void:
	trauma = minf(1.0, trauma + amount)
	if is_local and Settings.BINDS.pad and Settings.rumble > 0.0:
		Input.start_joy_vibration(0, minf(1.0, amount) * 0.5 * Settings.rumble, minf(1.0, amount) * Settings.rumble, 0.1 + 0.25 * minf(1.0, amount))
	if net_puppet and Net.is_host() and net_peer > 1:   # their camera shakes
		Net.event_to(net_peer, "shake", [amount], false)

func _unhandled_input(event: InputEvent) -> void:
	if is_local and event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var sens := 0.003 * Settings.mouse_sens   # Settings > Mouse sensitivity (1x = 0.003 rad per pixel)
		yaw -= event.relative.x * sens
		pitch = clampf(pitch - event.relative.y * sens * (-1.0 if Settings.invert_y else 1.0), -1.3, LOOK_UP)

# Staying in one spot (2026-12-29): 0 on the move, 1 after a couple of seconds within ROOM of the same place.
# threat.gd: a crowd bites deeper then, and healing from fighting slows down. Counted by whoever runs the enemies.
const ROOT_ROOM := 1.7
const ROOT_FROM := 0.7
const ROOT_FULL := 2.2
var rooted := 0.0
var saving := 0.0           # > 0: standing on a teammate to bring them back (rounds_extra.gd reviving)
const SAVING_TAKES := 0.5   # of every hit while at it
var _root_t := 0.0
var _root_at := Vector3.INF
func _count_rooted(delta: float) -> void:
	var here := global_position
	if _root_at == Vector3.INF or entrance_safe > 0.0 or saving > 0.0 or here.distance_squared_to(_root_at) > 36.0:   # (waiting for a boss's entrance isn't their choice)
		_root_at = here
		_root_t = 0.0
	_root_at = _root_at.lerp(here, minf(1.0, delta * 1.1))   # (a spot that trails after you: small steps to and fro don't shake it)
	var off := Vector2(here.x - _root_at.x, here.z - _root_at.z).length_squared()
	_root_t = minf(ROOT_FULL, _root_t + delta) if off < ROOT_ROOM * ROOT_ROOM else maxf(0.0, _root_t - delta * 4.0)
	rooted = clampf((_root_t - ROOT_FROM) / (ROOT_FULL - ROOT_FROM), 0.0, 1.0)

func _physics_process(delta: float) -> void:
	invuln -= delta
	_cover_t -= delta
	saving = maxf(0.0, saving - delta)
	_count_rooted(delta)
	slide_cd -= delta
	_update_stamina(delta)
	moves.tick(delta)
	_q_denied = maxf(0.0, _q_denied - delta)
	rush_time = maxf(0.0, rush_time - delta)
	if not spore_buffs.is_empty():
		for id in spore_buffs.keys():
			spore_buffs[id] -= delta
			if spore_buffs[id] <= 0.0:
				spore_buffs.erase(id)
	if is_local:
		_read_local_input(delta)
		if want_ability and ability_cd > 0.0 and not is_dead:
			if ability_cd > PRESS_EARLY:
				_q_denied = 0.2
			else:
				_q_kept = ability_cd + 0.1   # a moment too early: it goes off when it's ready
		elif _q_kept > 0.0:
			_q_kept -= delta
			if ability_cd <= 0.0 and not is_dead:
				_q_kept = 0.0
				want_ability = true
	if sim_combat:
		_update_ability(delta)
		if want_ability:
			_use_ability()
	else:
		_net_cosmetic(delta)

	pivot.rotation = Vector3(pitch, yaw, 0.0)
	if is_local:
		_follow_spectate(delta)
		_settle_cam(delta)
		_place_camera(delta)
		# (shake, dip and FOV are drawn every frame: _update_cam)
		trauma = maxf(0.0, trauma - delta * 1.4)
	muzzle.light_energy = maxf(0.0, muzzle.light_energy - delta * 30.0)
	if is_dead:
		if is_local and get_parent().get("lings") != null:   # you run about as a rotling (rotling.gd)
			get_parent().lings.steer(self, delta)
		_clear_wants()
		if net_puppet:   # the body goes where its own player's screen puts it (it drops when they fall mid-air)
			_net_follow(delta)
		elif not is_on_floor():   # down in mid-air: the body falls to the floor, where a teammate can reach it
			velocity = Vector3(0.0, velocity.y - gravity * delta, 0.0)
			move_and_slide()
		_update_anim(delta, false)
		return
	if net_puppet:   # another player's hero: follow where the network says it is
		_net_follow(delta)
		_clear_wants()
		if sim_combat:
			_try_fire(delta)
		return

	var v := move_input.limit_length(1.0)
	var cam_basis := Basis(Vector3.UP, yaw)
	var dir := cam_basis * Vector3(v.x, 0.0, v.y)

	# Shift, and Ctrl or C: the hero's own two moves (hero_moves.gd). They work standing still too
	# (the camera's way) and have real cooldowns, no stamina. Just after a hard landing: a roll.
	if (want_slide or want_move2) and _fall_pending > 0.0 and is_on_floor():   # a moment late is still a roll
		_land_roll(_fall_pending, 0.0)
		want_slide = false
		want_move2 = false
	if want_slide or want_move2:
		moves.press(0 if want_slide else 1, dir if dir.length() > 0.1 else cam_basis * Vector3(0, 0, -1))
	else:
		moves.press_kept(dir if dir.length() > 0.1 else cam_basis * Vector3(0, 0, -1), delta)

	frost_t -= delta
	var target := dir * speed * omen_speed * (FROST_SLOW if frost_t > 0.0 else 1.0)
	if hero_id == "bulwark" and ability_time > 0.0:   # shield wall: braced, 60% speed
		target *= 0.6
	if spore_buffs.has("haste"):   # Quickening spores
		target *= SporePouch.HASTE
	if sliding:   # (a landing roll, or Huntress's Shadow dash)
		slide_time -= delta
		target = slide_dir * speed * omen_speed * (1.0 + 1.2 * (slide_time / SLIDE_LEN))
		if slide_time <= 0.0:
			sliding = false

	# Visuals: face where you move, crouch and lean while sliding
	var face: Vector3 = slide_dir if sliding else (moves.facing() if moves.facing() != Vector3.ZERO else dir)
	_aim_t -= delta
	_keep_aim(delta)
	if _aim_t > 0.0 and not sliding and moves.facing() == Vector3.ZERO and weapon != "orbs":   # turn to face what you're hitting
		_turn_to(_aim_yaw, 15.0, delta)
	elif face.length() > 0.1:
		_turn_to(atan2(face.x, face.z), 12.0, delta)
	if model == null:   # the block figure squashes to slide; real models play a slide clip
		body.scale.y = lerpf(body.scale.y, 0.55 if sliding else 1.0, 12.0 * delta)
		body.rotation.x = lerpf(body.rotation.x, 0.7 if sliding else 0.0, 12.0 * delta)

	# Less air control than ground control, so slide-jumps keep their speed
	var accel := 80.0 if is_on_floor() else 25.0
	velocity.x = move_toward(velocity.x, target.x, accel * delta)
	velocity.z = move_toward(velocity.z, target.z, accel * delta)
	moves.drive(dir, delta)

	if is_on_floor() and moves.act != "hook":
		jumps_left = max_jumps
		velocity.y = 0.0
	elif not moves.vertical(delta):
		velocity.y -= gravity * delta
	moves.launch()
	if want_jump:
		_jump_kept = JUMP_EARLY
	elif _jump_kept > 0.0:   # pressed just before the ground (or a jump) was there
		_jump_kept -= delta
		want_jump = jumps_left > 0
	if want_jump and jumps_left > 0:
		_jump_kept = 0.0
	if want_jump and jumps_left > 0 and _spend_stamina(JUMP_COST if is_on_floor() else AIR_JUMP_COST):
		if not is_on_floor():   # a jump in mid air breaks the fall: the drop counts from here
			_fall_top = global_position.y
		velocity.y = jump_speed
		jumps_left -= 1
		sliding = false   # jumping out of a slide or a dash keeps your momentum
		if moves.act != "leap":
			moves.stop()
		_sfx("jump" if is_on_floor() else "jump_air", -6.0)
	var was_air := not is_on_floor()
	var was_at := global_position
	_step_up(delta)
	var fall_v := velocity.y
	move_and_slide()
	_unjam(delta, was_at)
	_fall_check(was_air, delta)
	_aloft = _aloft + delta if not is_on_floor() else 0.0
	if was_air and is_on_floor() and _aloft_was > 0.2:
		_touch_down(-fall_v)
	_aloft_was = _aloft
	if is_local:
		_footsteps(delta)
	# caught between a steep stone and a wall: falling, but going nowhere. That is standing (jumps come back)
	_caught_t = _caught_t + delta if not is_on_floor() and velocity.y < 0.0 and global_position.y > was_at.y - 0.0005 else 0.0
	if _caught_t > 0.1:
		velocity.y = 0.0
		jumps_left = max_jumps
		_fall_top = global_position.y
	# last resort: never outside the outer walls, whatever got you there
	var lim := Scenery.ARENA - 0.6
	if absf(global_position.x) > lim or absf(global_position.z) > lim:
		global_position.x = clampf(global_position.x, -lim, lim)
		global_position.z = clampf(global_position.z, -lim, lim)
	if global_position.y < -11.5:   # fell through something: put back on the floor (the tunnels go down to -8.5)
		var safe := Scenery.FLOOR - 8.0
		global_position = Vector3(clampf(global_position.x, -safe, safe), 1.0, clampf(global_position.z, -safe, safe))
		reset_physics_interpolation()
		velocity = Vector3.ZERO
	_update_anim(delta, Vector2(velocity.x, velocity.z).length() > 0.8)
	_clear_wants()

	if sim_combat:
		_try_fire(delta)

# ---- Online co-op ----
## The pose name the model is in (sent with the hero's position)
func anim_now() -> String:
	if is_dead:
		return "dead"
	if moves.busy():
		return moves.pose()
	if sliding:
		return _slide_look
	if _air_t > 0.12:
		return "jump"
	return "run" if Vector2(velocity.x, velocity.z).length() > 0.8 else "idle"

## Another player's hero: glide to the reported spot, face and pose as reported
func _net_follow(delta: float) -> void:
	var k := 1.0 - exp(-14.0 * delta)
	if _anim_was == "jump" and net_anim in ["idle", "run"]:   # a teammate lands
		_touch_down(9.0)
	_anim_was = net_anim
	if global_position.distance_to(net_pos) > 8.0:
		global_position = net_pos   # big jump (blink, teleport): don't slide across the map
	else:
		global_position = global_position.lerp(net_pos, k)
	body.rotation.y = lerp_angle(body.rotation.y, net_body_yaw, k)
	if model != null:
		model.set_state(net_anim)
	moves.look(net_anim, delta)

## A joined player's screen: orbs and blades still circle (the host does their damage), and
## the ability key asks the host to cast it
func _net_cosmetic(delta: float) -> void:
	if weapon == "orbs" and not is_dead:
		_update_orbs(delta)
	elif blades > 0 and not is_dead:
		_update_blades(delta)
	if want_ability and is_local and not is_dead and not hero.is_empty() and ability_cd <= 0.0:
		Net.request("ability")
		ability_cd = hero["cooldown"] * ability_cd_mult   # until the host's next report
		if model != null:
			model.ability()
		if hero_id == "huntress":   # the dash moves you, and you move your own hero
			_dash_move()

## Huntress's Shadow dash: the movement part
func _dash_move() -> void:
	var v := move_input
	var d := Basis(Vector3.UP, yaw) * Vector3(v.x, 0, v.y)
	if d.length() < 0.1:
		d = Basis(Vector3.UP, yaw) * Vector3(0, 0, -1)
	velocity = d.normalized() * 30.0
	invuln = 0.5
	sliding = true
	_slide_look = "step"
	slide_time = 0.3
	slide_dir = d.normalized()

## Put the hero somewhere (the rot carrying them off, a new map). A joined player's
## hero is moved on their screen too, since they move it.
## Slowed for a moment by a frost enemy's hit (enemy.gd). Movement runs on your own screen, so
## a joined player's game is told.
const FROST_SLOW := 0.7
var frost_t := 0.0
func frost(secs: float) -> void:
	frost_t = maxf(frost_t, secs)
	if net_puppet and Net.is_host() and net_peer > 1:
		Net.event_to(net_peer, "frost", [secs])

var net_warps := 0   # how often the host has moved this hero (its own screen says which one it has done: net_world.gd)
func place_at(pos: Vector3) -> void:
	global_position = pos
	net_pos = pos
	velocity = Vector3.ZERO
	_fall_top = pos.y   # (moved while in the air: that wasn't a fall)
	_fall_pending = 0.0
	reset_physics_interpolation()   # (a jump, not a move: no smoothing across it)
	_cam_off = Vector3.ZERO
	_cam_off_was = Vector3.ZERO
	_dip = 0.0
	_dip_v = 0.0
	if net_puppet and Net.is_host() and net_peer > 1:
		net_warps += 1
		Net.event_to(net_peer, "warp", [pos, net_warps])

## Your own hero: fill the input fields from the keyboard, mouse and controller.
## (Mouse look is in _unhandled_input; arrow keys move the camera too.)
func _read_local_input(delta: float) -> void:
	if input_blocked:   # menu open in a co-op game (keys 1-3, Space and so on go to the menu)
		move_input = Vector2.ZERO
		_clear_wants()
		_drop_kept()
		return
	yaw -= Input.get_axis("look_left", "look_right") * LOOK_SPEED * Settings.pad_sens * delta
	pitch = clampf(pitch + Input.get_axis("look_down", "look_up") * LOOK_SPEED * 0.6 * Settings.pad_sens * (-1.0 if Settings.invert_y else 1.0) * delta, -1.3, LOOK_UP)
	move_input = Input.get_vector("left", "right", "fwd", "back")
	want_jump = Input.is_action_just_pressed("jump")
	want_slide = Input.is_action_just_pressed("slide")
	want_move2 = Input.is_action_just_pressed("move2")
	want_ability = Input.is_action_just_pressed("ability")
	if hush > 0:   # (that press closed a menu)
		hush -= 1
		_clear_wants()
		_drop_kept()
	if board_pad:   # (A, X, Y and RB work the Tab board while Back is held)
		_clear_wants()

# A press a moment too early isn't lost (2026-12-28): it is kept until the hero can do it
const JUMP_EARLY := 0.12     # a jump, this long before landing with none left in the air
const PRESS_EARLY := 0.3     # Q, Shift, Ctrl: this long before they're ready (earlier: the slot shakes)
var _jump_kept := 0.0
var _q_kept := 0.0
func _drop_kept() -> void:
	_jump_kept = 0.0
	_q_kept = 0.0
	moves.kept = -1

var hush := 0   # physics ticks in which button presses don't count (menus.gd, main.gd)

## The "just pressed" flags only count for one physics frame
const HURT_VOICE := {"huntress": 1.22, "witch": 1.28, "emily": 1.25, "delver": 1.04, "reaper": 0.96, "sellsword": 0.86, "bulwark": 0.8}
func _clear_wants() -> void:
	want_jump = false
	want_slide = false
	want_move2 = false
	want_ability = false

## Sounds: your own hero plays everything; a teammate's personal sounds (getting hurt, picking
## things up, leveling up, jumping) are left out and the rest is played quieter.
## (2026-12-30: a teammate's come from where they are, or from `at`: what they hit.)
const PERSONAL_SOUNDS := ["hurt", "xp", "coin", "levelup", "gift", "jump", "jump_air", "roll", "powerup", "heal", "boing", "updraft", "fling", "ready", "bless", "buy"]
const OTHERS_DB := -6.0
func _sfx(sound: String, db: float = 0.0, pitch_scale: float = 1.0, at := Vector3.INF) -> void:
	var there := at if at != Vector3.INF else global_position + Vector3(0, 1.0, 0)
	if not Net.is_host():
		if is_local:
			Sfx.play(sound, db, pitch_scale)
		elif not sound in PERSONAL_SOUNDS:
			Sfx.play(sound, db + OTHERS_DB, pitch_scale, there)
		return
	# Hosting: the hero's owner hears it all; everyone else only the shared sounds, quieter
	var who := 1 if is_local else (net_peer if net_puppet else 0)   # (0: a test bot, nobody to tell)
	Net.quiet = true
	if is_local:
		Sfx.play(sound, db, pitch_scale)
	elif not sound in PERSONAL_SOUNDS:
		Sfx.play(sound, db + OTHERS_DB, pitch_scale, there)
	Net.quiet = false
	if not Sfx.may_send(sound, get_instance_id()):
		return
	if who > 1:
		Net.event_to(who, "sound", [sound, db, pitch_scale], false)
	if not sound in PERSONAL_SOUNDS:
		Net.event_others(who, "sound", [sound, db + OTHERS_DB, pitch_scale, there], false)

## Your own footsteps: soft, a stride apart, wet in the rot and in the healing pool. Only on this screen.
const STRIDE := 2.3
var _stride := 0.0
var _was_wet := false
func _footsteps(delta: float) -> void:
	if not is_on_floor() or is_dead or sliding or moves.busy():
		return
	_stride += Vector2(velocity.x, velocity.z).length() * delta
	if _stride < STRIDE:
		return
	_stride = 0.0
	var main = get_parent()
	var wet: bool = main != null and main.get("round_ev") != null and global_position.y < main.round_ev.level + 0.1
	for pool in get_tree().get_nodes_in_group("healing_pool"):
		wet = wet or (pool.left > 0.0 and pool.holds(self))
	var q: bool = Net.quiet
	Net.quiet = true
	if wet and not _was_wet:
		Sfx.play("splash", -9.0)
	_was_wet = wet
	Sfx.play("step_wet" if wet else "step", -7.0, STEP_PITCH.get(hero_id, 1.0))
	Net.quiet = q
const STEP_PITCH := {"huntress": 1.15, "witch": 1.1, "emily": 1.15, "sellsword": 0.9, "bulwark": 0.8}

## Co-op, while you're down: the camera follows this teammate (null: back on your own hero).
## The pivot leaves the hero and trails them; you still turn the view yourself.
var _spectate: Player = null
func spectate(target: Player) -> void:
	_spectate = target
	if target == null:
		pivot.top_level = false
		pivot.position = Vector3(0, 1.7, 0)
	else:
		pivot.top_level = true
		pivot.global_position = target.global_position + Vector3(0, 1.7, 0)
	pivot.reset_physics_interpolation()

## The camera goes round this point instead (your rotling, every tick)
func view_from(at: Vector3) -> void:
	var far := not pivot.top_level or pivot.global_position.distance_to(at) > 3.0
	pivot.top_level = true
	pivot.global_position = at
	if far:
		pivot.reset_physics_interpolation()

func _follow_spectate(delta: float) -> void:
	if _spectate == null:
		return
	if not is_instance_valid(_spectate):
		spectate(null)
		return
	var goal := _spectate.global_position + Vector3(0, 1.7, 0)
	pivot.global_position = pivot.global_position.lerp(goal, minf(1.0, delta * 10.0))

## Back on your feet (a teammate picked you up, or the round ended while you were down)
func revive(frac: float) -> void:
	if not is_dead:
		return
	is_dead = false
	revive_progress = 0.0
	ling_at = Vector3.INF
	if is_local:   # back to your own view
		spectate(null)
	hp = maxf(1.0, max_hp * frac)
	invuln = 3.5   # (was 2: up again in the middle of what took you down)
	velocity = Vector3.ZERO
	stamina = STAMINA_MAX
	_fall_top = global_position.y
	_fall_pending = 0.0
	Fx.shockwave(get_parent(), global_position + Vector3(0, 0.1, 0), 4.0, Color(0.6, 1.0, 0.7))
	_sfx("revive")

# ---- Over the hero, in the world (co-op, 2026-12-20) ----
# A downed hero gets a ring on the floor (how close to stand, filling up as they're revived)
# and a timer over the body, on every screen. While you're spectating, the heroes still
# standing get a name tag with their health.
var _over: Node3D   # its sign (world_sign.gd)
var _down_ring: MeshInstance3D
static var _ring_shader: Shader
const RING_SHADER := """
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
uniform float progress = 0.0;
uniform float pulse = 0.0;
uniform vec4 col : source_color = vec4(0.5, 1.0, 0.6, 1.0);
void fragment() {
	vec2 d = UV - vec2(0.5);
	float r = length(d) * 2.0;
	float ang = fract(atan(d.x, -d.y) / 6.2831853 + 1.0);
	float band = smoothstep(0.80, 0.85, r) * (1.0 - smoothstep(0.95, 1.0, r));
	float filled = step(ang, progress) * step(0.001, progress);
	float inner = (1.0 - smoothstep(0.0, 0.8, r)) * (0.06 + 0.08 * pulse);
	ALBEDO = mix(vec3(0.75), col.rgb * 1.6, filled);
	ALPHA = band * mix(0.15 + 0.2 * pulse, 1.0, filled) + inner;
}
"""

## main.gd, every frame. tag: show this hero's name and health (you're spectating).
## coop: a downed hero shows its revive ring and timer. cost: coins for an instant revive.
## named: online, a teammate always shows its player's name and hero over its head.
func update_overlay(tag: bool, coop: bool, cost: int, named: bool = false) -> void:
	var down := is_dead and coop
	var text := ""
	var who := display_name().to_upper()
	var nametag := player_name != "" and named and not down and not is_dead and not tag
	if down:
		var need := revive_need()
		if revive_progress > 0.01:
			text = "Reviving %s\n%.1f / %d s" % [who, minf(revive_progress, need), roundi(need)]
		else:
			text = "%s is down\n%d s on them, or %d coins" % [who, roundi(need), cost]
	elif tag and not is_dead:
		text = (("%s  (%s)" % [who, hero_name]) if player_name != "" else who) + "\n%d / %d" % [ceili(maxf(hp, 0.0)), roundi(max_hp)]
	elif nametag:
		text = "%s\n%s" % [player_name, hero_name]
	if text != "" and _over == null:
		_over = preload("res://world_sign.gd").put(self, 2.7, Color.WHITE)   # (seen through walls: you can always find a downed teammate)
	if _over != null:
		_over.visible = text != ""
		_over.text = text
		_over.bare = not down
		_over.near = 40.0
		_over.icon = "plus" if down else ""
		_over.k = (clampf(revive_progress / revive_need(), 0.0, 1.0) if revive_progress > 0.01 else -1.0) if down else (clampf(hp / maxf(max_hp, 1.0), 0.0, 1.0) if tag else -1.0)
		_over.position = Vector3(0, 1.7 if down else 2.5, 0)
		_over.col = Color(0.45, 1.0, 0.6) if down else hero.get("color", Color(1.0, 0.96, 0.9))
	if down and _down_ring == null:
		_down_ring = down_ring()
		_down_ring.position = Vector3(0, 0.06, 0)
		add_child(_down_ring)
	if _down_ring != null:
		_down_ring.visible = down
		if down:
			var m: ShaderMaterial = _down_ring.material_override
			m.set_shader_parameter("progress", clampf(revive_progress / revive_need(), 0.0, 1.0))
			m.set_shader_parameter("pulse", 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.006))

static func down_ring() -> MeshInstance3D:
	if _ring_shader == null:
		_ring_shader = Shader.new()
		_ring_shader.code = RING_SHADER
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * REVIVE_RANGE * 2.0
	var mat := ShaderMaterial.new()
	mat.shader = _ring_shader
	var ring := MeshInstance3D.new()
	ring.mesh = plane
	ring.material_override = mat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return ring

# ---------------- Everyone in the run ----------------
## Every hero in the run, alive or down (the "player" group)
static func all_heroes(tree: SceneTree) -> Array:
	return tree.get_nodes_in_group("player")

static func living(tree: SceneTree) -> Array:
	return all_heroes(tree).filter(func(p): return not p.is_dead)

## The living hero nearest to pos (null if everyone is down)
# (enemies ask these of every hero, all the time: crowd.gd and enemy.gd _track_kiting keep them)
var on_open := false     # on open ground (nav_grid.gd)
var below := false       # in the tunnels
var perched := false   # standing on a thing, not on the ground (crowd.gd)
var circling := false    # running round in circles

static func nearest_living(tree: SceneTree, pos: Vector3) -> Player:
	var best: Player = null
	var best_d := INF
	for p in all_heroes(tree):
		if p.is_dead:
			continue
		var d: float = p.global_position.distance_squared_to(pos)
		if d < best_d:
			best_d = d
			best = p
	return best

## Physics bodies of every hero, for sight and shot rays to look past (refreshed once a frame)
static var _rids: Array[RID] = []
static var _rids_frame := -1
static func hero_rids(tree: SceneTree) -> Array[RID]:
	var f := Engine.get_physics_frames()
	if f != _rids_frame:
		_rids_frame = f
		_rids.clear()
		for p in all_heroes(tree):
			_rids.append(p.get_rid())
	return _rids

# ---------------- Weapons (one per hero, see heroes.gd) ----------------
const AIMERS := ["bow", "knives", "stars"]
const STICK := 2.5     # metres nearer another one has to be before he turns to it
const AIM_KEEP := 0.45 # seconds he stays turned to where the last one was
var _foe = null        # who the next shot goes to
var _foe_t := 0.0
var _turn_v := 0.0

## A shooter keeps facing who they shoot at, from shot to shot, and turns to the next one while the bolt is
## being drawn (2026-12-31: he faced them for a third of a second after each shot and turned back to run, right
## round and back for every shot, and each one left while he still looked the other way)
func _keep_aim(delta: float) -> void:
	if not weapon in AIMERS or is_dead:
		return
	_foe_t -= delta
	if _foe_t <= 0.0 or not _foe_ok(_foe):
		_foe_t = 0.12
		_foe = _pick_foe()
	if _foe == null:
		return
	var to: Vector3 = _foe.global_position - global_position
	if Vector2(to.x, to.z).length() > 0.4:
		_aim_yaw = atan2(to.x, to.z)
	_aim_t = AIM_KEEP
	if model != null and model.motion != null:
		model.motion.follow(_foe.global_position + Vector3(0, _foe.center_y, 0))

func _foe_ok(e) -> bool:
	return e != null and is_instance_valid(e) and not e.dead and not e.veiled and not e.burrowed

## The nearest they can see, but the same one again unless another is a good deal nearer
func _pick_foe():
	var near := _visible_nearest(attack_range, 1)
	if near.is_empty():
		return null
	if _foe_ok(_foe) and _foe != near[0]:
		var d: float = _foe.global_position.distance_to(global_position)
		if d < attack_range and d < near[0].global_position.distance_to(global_position) + STICK and _can_see(_foe):
			return _foe
	return near[0]

## Round to a way to face: quick, but with a start and an end to it
func _turn_to(want: float, rate: float, delta: float) -> void:
	var off := wrapf(want - body.rotation.y, -PI, PI)
	if absf(off) > 2.6 and absf(_turn_v) > 1.0 and signf(off) != signf(_turn_v):   # (nearly right behind: go on the way he's going)
		off += TAU * signf(_turn_v)
	_turn_v = lerpf(_turn_v, clampf(off * rate, -13.0, 13.0), 1.0 - exp(-30.0 * delta))
	body.rotation.y = wrapf(body.rotation.y + _turn_v * delta, -PI, PI)

var _aim_t := 0.0
var _aim_yaw := 0.0

# Keep the camera on the player's side of walls, pillars and the ceiling. Without this it slid
# behind them at the edge of the map and a wall filled the view as a big black slab.
const CAM_DIST := 8.0
const ZOOM := preload("res://cam_zoom.gd")   # (your own hero only: the mouse wheel)
var cam_want := CAM_DIST     # metres behind, with nothing in the way (cam_zoom.gd sets it)
const LOOK_UP := 0.1         # how far up the view tilts
const CAM_LIFT := 0.6        # metres higher while the crosshair dot is on
var _lift := 0.0
var _lift_was := 0.0
var _cam_d := CAM_DIST
var _cam_was := CAM_DIST   # last tick's: the camera glides between the two (_update_cam)
var _cam_wait := 0.0
var _roll := 0.0   # camera shake tilt

func _process(_delta: float) -> void:
	if is_local and cam != null:
		_draw_shake(_delta)
		_update_cam()

# What the camera makes softer or gives weight to (2026-12-28). Steps and blinks: it catches up instead of jumping
# (_cam_off, how far it is behind). Landings and heavy blows: a small dip on a spring. Worked out each tick, drawn between.
var _cam_off := Vector3.ZERO
var _cam_off_was := Vector3.ZERO
var _dip := 0.0
var _dip_was := 0.0
var _dip_v := 0.0
var _aloft := 0.0        # seconds in the air
var _aloft_was := 0.0
var _anim_was := ""      # (a teammate's pose last tick)
func _settle_cam(delta: float) -> void:
	_cam_off_was = _cam_off
	_cam_off *= exp(-(16.0 if _cam_off.length_squared() > 1.0 else 9.0) * delta)
	_dip_was = _dip
	_dip_v += (-_dip * 260.0 - _dip_v * 26.0) * delta
	_dip += _dip_v * delta

## The hero was moved in one go: the camera glides after it
func cam_glide(by: Vector3) -> void:
	if is_local and not pivot.top_level:
		_cam_off -= by
		_cam_off_was -= by

## A small knock down, in metres (Settings > Screen shake counts)
func cam_dip(deep: float) -> void:
	if is_local:
		_dip_v = maxf(_dip_v - deep * 44.0 * Settings.shake, -14.0)

## Feet on the ground again: dust, a thud and a dip, by how fast it came down. Every screen does its own.
func _touch_down(v: float) -> void:
	if v < 6.0 or is_dead:
		return
	var q: bool = Net.quiet
	Net.quiet = true
	var k := clampf((v - 7.0) / 12.0, 0.0, 1.0)
	Fx.burst(get_parent(), global_position + Vector3(0, 0.12, 0), Color(0.78, 0.73, 0.66), 14 if k > 0.5 else 8, 3.0 + 2.5 * k, 0.12)
	if is_local and not (moves.act == "leap" and moves.LAND.has(hero_id)):   # (their slam has its own)
		Sfx.play("land", lerpf(-15.0, -5.0, k), 1.1 - 0.2 * k)
		cam_dip(0.03 + 0.17 * k)
	Net.quiet = q

## Each blow of a heavy weapon is felt a little (it only swings when it reaches somebody)
const BLOW_DIP := {"slam": 0.035, "cleave": 0.014, "spin": 0.014}
func feel_blow() -> void:
	if is_local and BLOW_DIP.has(weapon):
		cam_dip(BLOW_DIP[weapon])

## Shake and FOV, every frame. The shake is a smooth wander (it was a new random spot 60 times a second).
var _noise: FastNoiseLite
var _shake_t := 0.0
func _draw_shake(delta: float) -> void:
	if _noise == null:
		_noise = FastNoiseLite.new()
		_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
		_noise.frequency = 1.0
	var shake := trauma * trauma * Settings.shake
	if shake > 0.0001:
		_shake_t = fmod(_shake_t + delta * 11.0, 1000.0)
		cam.h_offset = _noise.get_noise_2d(_shake_t, 0.0) * shake * 0.6
		cam.v_offset = _noise.get_noise_2d(_shake_t, 50.0) * shake * 0.6
		_roll = _noise.get_noise_2d(_shake_t, 100.0) * shake * 0.07
	else:
		cam.h_offset = 0.0
		cam.v_offset = 0.0
		_roll = 0.0
	var fov_target: float = Settings.fov + (12.0 if sliding or moves.act in ["dash", "hook"] else (5.0 if moves.busy() else 0.0)) + (6.0 if rush_time > 0.0 else 0.0)
	cam.fov = lerpf(cam.fov, fov_target, 1.0 - exp(-8.0 * delta))

## The camera, every rendered frame: from the hero's position as drawn (between physics ticks),
## turned by the current yaw and pitch (the mouse moves them as it moves), pulled in by walls
## (_place_camera works _cam_d out each tick). While spectating it trails the pivot instead.
func _update_cam() -> void:
	var origin: Vector3
	if pivot.top_level:
		origin = pivot.get_global_transform_interpolated().origin
	else:
		origin = get_global_transform_interpolated() * pivot.position + _cam_off_was.lerp(_cam_off, Engine.get_physics_interpolation_fraction())
	var look := Transform3D(Basis.from_euler(Vector3(pitch, yaw, 0.0)), origin)
	var f := Engine.get_physics_interpolation_fraction()
	cam.global_transform = look * Transform3D(Basis.from_euler(Vector3(0.0, 0.0, _roll)), Vector3(0, lerpf(_lift_was, _lift, f), lerpf(_cam_was, _cam_d, f)))
	cam.global_position.y += lerpf(_dip_was, _dip, f)
	_clear_lens()
	var gap := lerpf(_cam_was, _cam_d, f)
	_step_aside(not pivot.top_level and not is_dead and gap < (NEAR_SHOW if _aside else NEAR_HIDE))

## With a wall right behind you the camera ends up in your own back and the hero filled the whole
## screen: this close it isn't drawn (your own camera only), so you see what you are fighting.
const NEAR_HIDE := 2.8
const NEAR_SHOW := 3.3
const HIDDEN_LAYER := 1 << 18
var _aside := false
func _step_aside(on: bool) -> void:
	if on == _aside:
		return
	_aside = on
	cam.cull_mask &= ~HIDDEN_LAYER
	for v: VisualInstance3D in body.find_children("*", "GeometryInstance3D", true, false):
		if on:
			v.set_meta("layers_was", v.layers)
			v.layers = HIDDEN_LAYER
		elif v.has_meta("layers_was"):
			v.layers = v.get_meta("layers_was")
			v.remove_meta("layers_was")

## The same for an enemy right at the lens (a moth over your shoulder filled the screen): this close it isn't drawn.
## Only the look of it, and only here. (Bosses: _room_to_boss.)
const LENS_HIDE := 2.0
const LENS_SHOW := 2.5
var _lens := {}   # instance id -> [enemy, its meshes] (given back even if it's gone: another may wear that model next)
func _clear_lens() -> void:
	var at := cam.global_position
	for id: int in _lens.keys():
		var was = _lens[id][0]
		if not is_instance_valid(was) or was.dead or _lens_gap(was, at) > LENS_SHOW:
			_lens_show(_lens[id][1], false)
			_lens.erase(id)
	for e: Enemy in get_tree().get_nodes_in_group("enemies"):
		var p := e.position
		if absf(p.x - at.x) < 3.5 and absf(p.z - at.z) < 3.5 and not _lens.has(e.get_instance_id()) and not e.is_boss() and _lens_gap(e, at) < LENS_HIDE:
			var parts := e.visual.find_children("*", "GeometryInstance3D", true, false)
			_lens[e.get_instance_id()] = [e, parts]
			_lens_show(parts, true)

func _lens_gap(e: Enemy, at: Vector3) -> float:   # to the line up its body, less how fat it is
	var p := e.global_position
	p.y = clampf(at.y, p.y - e.hit_r * 0.4, p.y + e.center_y * 2.0)
	return p.distance_to(at) - e.hit_r * 0.4

func _lens_show(parts: Array, hide: bool) -> void:
	cam.cull_mask &= ~HIDDEN_LAYER
	for v in parts:
		if not is_instance_valid(v):
			continue
		if hide:
			v.set_meta("layers_was", v.layers)
			v.layers = HIDDEN_LAYER
		elif v.has_meta("layers_was"):
			v.layers = v.get_meta("layers_was")
			v.remove_meta("layers_was")

## A big boss right behind you: the camera comes in front of it, or its back is all you see
var _boss_room := CAM_DIST
const BOSS_ROOM_MIN := 2.6
func _room_to_boss(from: Vector3, back: Vector3) -> float:
	var b = get_parent().get("boss") if get_parent() != null else null
	if b == null or not is_instance_valid(b) or b.dead:
		return cam_want
	var rel := Vector2(b.global_position.x - from.x, b.global_position.z - from.z)
	var way := Vector2(back.x, back.z)
	var r: float = b.hit_r * 0.75 + 0.4
	var a := way.length_squared()
	var along := rel.dot(way)
	if a < 0.05 or along <= 0.0:   # (looking straight down, or it is in front)
		return cam_want
	var disc := along * along - a * (rel.length_squared() - r * r)
	if disc <= 0.0:
		return cam_want
	var near := maxf((along - sqrt(disc)) / a - 0.3, BOSS_ROOM_MIN)
	if from.y + back.y * near > b.global_position.y + b.center_y * 2.0:   # (over its head)
		return cam_want
	return minf(near, cam_want)

func _place_camera(delta: float) -> void:
	_cam_was = _cam_d
	_lift_was = _lift
	var from := pivot.global_position + (Vector3.ZERO if pivot.top_level else _cam_off)
	var back := pivot.global_transform.basis.z.normalized()
	var want := cam_want
	# map bounds and ceiling (the outer walls and ceiling are visuals without collision)
	var lim := Scenery.ARENA - 1.5   # clear of the wall ribs too
	for axis in [0, 2]:
		if absf(back[axis]) > 0.001:
			var room := (signf(back[axis]) * lim - from[axis]) / back[axis]
			want = minf(want, maxf(room, 0.8))
	if back.y > 0.001:
		want = minf(want, maxf((Scenery.CEILING_Y - 0.8 - from.y) / back.y, 0.8))
	# pillars and rocks (world collision, layer 1)
	var q := PhysicsRayQueryParameters3D.create(from, from + back * (want + 0.4), 1, [get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		want = maxf(from.distance_to(hit.position) - 0.4, 0.8)
	_boss_room = lerpf(_boss_room, _room_to_boss(from, back), minf(1.0, delta * 7.0))
	want = minf(want, _boss_room)
	# pull in fast, ease back out
	_cam_wait -= delta   # (and not at once: running past a row of posts it pumped in and out)
	if want < _cam_d:
		if want < _cam_d - 0.3:
			_cam_wait = 0.15
		_cam_d = want
	elif _cam_wait <= 0.0:
		_cam_d = lerpf(_cam_d, want, minf(1.0, delta * 4.0))
	# with the crosshair dot on, the camera rides a little higher, so the dot is over the hero's head and not on it
	var up := 0.0
	if Settings.crosshair_on:
		up = CAM_LIFT * _cam_d / CAM_DIST
		var cam_at := from + back * _cam_d
		var over := PhysicsRayQueryParameters3D.create(cam_at, cam_at + pivot.global_transform.basis.y.normalized() * (up + 0.4), 1, [get_rid()])
		var roof := get_world_3d().direct_space_state.intersect_ray(over)
		if not roof.is_empty():
			up = clampf(cam_at.distance_to(roof.position) - 0.4, 0.0, up)
	_lift = up if up < _lift else lerpf(_lift, up, minf(1.0, delta * 4.0))
	# (the camera itself is placed every frame in _update_cam)

# Fall damage: dropping more than FALL_SAFE metres (say off the upper ring) hurts,
# FALL_DMG per metre past that. A jump on flat ground is about 1.7 m, a double jump 3.4 m.
# The drop counts from the highest point since you last stood on something, or since you last
# broke the fall in mid air: a double jump or a move (hero_moves.gd) stops the drop and restarts it there.
# (2026-12-20: it used to always count from the very top, so breaking the fall did nothing.)
const FALL_SAFE := 6.0       # (was 4)
const FALL_DMG := 2.0        # per metre past FALL_SAFE (was 3: walking off the 13 m ring costs 14, was 27)
const FALL_MAX_FRAC := 0.4   # one fall never takes more than this share of your max health
# Landing roll: press Shift or Ctrl just before (or right as) you land from a drop that would hurt.
const ROLL_WINDOW := 0.4     # pressed up to this long before landing: damage x ROLL_MULT
const ROLL_PERFECT := 0.15   # pressed within this long before landing: no damage at all
const ROLL_LATE := 0.12      # ...or up to this long after landing (no damage either)
const ROLL_MULT := 0.3
const ROLL_LEN := 0.45       # the roll is a short free slide the way you were going
var _fall_top := 0.0
var _roll_age := INF         # seconds since Shift or Ctrl was last pressed in the air
var _fall_pending := 0.0     # a hard landing's damage, held ROLL_LATE s in case you roll late
var _fall_pending_t := 0.0
## Thrown up by a spring, a vent or the rot (ledge.gd throw): that landing doesn't hurt
var soft_land := false
func _fall_check(was_air: bool, delta: float) -> void:
	_roll_age = 0.0 if (want_slide or want_move2) and was_air else _roll_age + delta
	if _fall_pending > 0.0:   # landed hard a moment ago and didn't roll in time
		_fall_pending_t -= delta
		if _fall_pending_t <= 0.0:
			var d := _fall_pending
			_fall_pending = 0.0
			_fall_hurt(d)
	if not is_on_floor():
		if not was_air:
			_fall_top = global_position.y
		_fall_top = maxf(_fall_top, global_position.y)
		return
	if was_air:
		var drop := _fall_top - global_position.y if not soft_land else 0.0
		soft_land = false
		if drop > FALL_SAFE and not is_dead:
			var dmg := minf((drop - FALL_SAFE) * FALL_DMG, max_hp * FALL_MAX_FRAC)
			if _roll_age <= ROLL_PERFECT:
				_land_roll(dmg, 0.0)
			elif _roll_age <= ROLL_WINDOW:
				_land_roll(dmg, ROLL_MULT)
			else:
				_fall_pending = dmg
				_fall_pending_t = ROLL_LATE
		_roll_age = INF

## Rolled out of a hard landing: take dmg x mult and tumble on the way you were going
func _land_roll(dmg: float, mult: float) -> void:
	_fall_pending = 0.0
	var flat := Vector3(velocity.x, 0.0, velocity.z)
	slide_dir = flat.normalized() if flat.length() > 0.5 else Vector3(sin(body.rotation.y), 0.0, cos(body.rotation.y))
	sliding = true
	_slide_look = "roll"
	slide_time = ROLL_LEN
	slide_cd = maxf(slide_cd, ROLL_LEN + 0.15)
	_sfx("roll", -4.0)
	var perfect := mult <= 0.0
	if is_local:
		Fx.popup(get_parent(), global_position + Vector3(0, 2.4, 0), "PERFECT ROLL" if perfect else "ROLL",
			Color(0.6, 1.0, 0.75) if perfect else Color(0.85, 0.95, 1.0), 28)
	if dmg * mult >= 1.0:
		_fall_hurt(dmg * mult)

## Over low rims, roots and stones without a jump: whatever stops you that is no higher than STEP_UP lifts you
## as you walk into it (2026-12-26, when everything you see became solid)
const STEP_UP := 0.5
func _ignored() -> Array[RID]:   # (what it passes through may be gone by now: those come back as null)
	var out: Array[RID] = [get_rid()]
	for b in get_collision_exceptions():
		if is_instance_valid(b):
			out.append(b.get_rid())
	return out
var _step_left := 0.0
func _step_up(delta: float) -> void:
	_step_left = 0.12 if is_on_floor() else _step_left - delta
	var flat := Vector3(velocity.x, 0.0, velocity.z)
	if _step_left <= 0.0 or velocity.y > 0.5 or flat.length_squared() < 0.6 or not test_move(global_transform, flat * delta):
		return
	var dir := flat.normalized()
	var top := -1.0
	var skip := _ignored()
	var side := Vector3(-dir.z, 0, dir.x)
	for reach: float in [0.5, 0.62, 0.8]:   # (the furthest and the sides: a rounded rim's edge is too steep to count, its top starts further in)
		for off: float in [0.0, 0.25, -0.25]:
			var at := global_position + dir * reach + side * off
			var q := PhysicsRayQueryParameters3D.create(at + Vector3(0, STEP_UP + 0.05, 0), at + Vector3(0, 0.03, 0), collision_mask, skip)
			var hit := get_world_3d().direct_space_state.intersect_ray(q)
			if not hit.is_empty() and hit.normal.y > 0.6:
				top = maxf(top, hit.position.y - global_position.y)
	if top < 0.03:
		return
	var over := global_transform.translated(Vector3(0, top + 0.03, 0))
	if test_move(global_transform, Vector3(0, top + 0.03, 0)) or test_move(over, flat * delta):
		return
	var way := KinematicCollision3D.new()   # only as high as the next bit of the way needs
	var ahead := over.translated(flat * delta)
	var drop := top + 0.03
	if test_move(ahead, Vector3(0, -drop, 0), way):
		drop = -way.get_travel().y
	var up := minf(top + 0.03 - drop + 0.01, 6.0 * delta)
	global_position.y += up
	if is_local:
		_cam_off.y -= up   # (the camera climbs after you, evenly)
	velocity.y = maxf(velocity.y, 0.0)
	_step_left = 0.12

## Safety net: wedged between two rocks so tightly that no direction works, jumping included.
## After half a second of pushing, you're set down in the nearest open spot.
var _caught_t := 0.0
var _jam_t := 0.0
func _unjam(delta: float, was_at: Vector3) -> void:
	if move_input == Vector2.ZERO:
		_jam_t = 0.0
		return
	if global_position.distance_to(was_at) > 0.0005:
		_jam_t = 0.0
		return
	_jam_t += delta
	if _jam_t < 0.5:
		return
	_jam_t = 0.0
	for i in 8:
		if not test_move(global_transform, Vector3(cos(i * TAU / 8.0), 0.0, sin(i * TAU / 8.0)) * 0.15):
			return   # just walking into a wall
	if not test_move(global_transform, Vector3(0, 0.3, 0)):
		return
	for r: float in [0.6, 1.0, 1.5, 2.2, 3.0]:
		for i in 12:
			var at := global_position + Vector3(cos(i * TAU / 12.0) * r, 0.4, sin(i * TAU / 12.0) * r)
			if not test_move(Transform3D(global_basis, at), Vector3(0, 0.01, 0)) and not test_move(Transform3D(global_basis, at), Vector3(0.3, 0, 0)):
				global_position = at
				velocity = Vector3.ZERO
				reset_physics_interpolation()
				return

func _fall_hurt(dmg: float) -> void:
	if is_dead:
		return
	if not sim_combat:   # a joined player's own hero: the host keeps its health
		Net.request("fall", [dmg])
		return
	if entrance_safe > 0.0 or get_tree().paused:   # (a joined player's fall can arrive during a boss's entrance)
		return
	if hero_id == "bulwark" and ability_time > 0.0:   # Shield wall: can't be hurt, by a fall either
		return
	invuln = 0.0
	var before := hp
	hurt(dmg, null, "a long fall")
	Fx.burst(get_parent(), global_position + Vector3(0, 0.2, 0), Color(0.7, 0.65, 0.6), 14, 4.0, 0.08)
	var lost := roundi(before - hp)   # what it really cost: armor counts, and Bulwark's shield can eat all of it
	if lost > 0:
		Fx.popup(get_parent(), global_position + Vector3(0, 2.4, 0), "-%d" % lost, Color(1.0, 0.45, 0.4), 40)

# Stamina (2026-12-20): jumps use some (the Shift and Ctrl moves have cooldowns instead); it comes back quickly after
# a short pause. Generous on purpose: enough for several dashes and jumps back to back, it only
# stops endless spam. Kept by whoever moves the hero (your own screen for your hero, the host
# for test bots); other players' heroes on your screen never spend it.
const STAMINA_MAX := 100.0
const STAMINA_REGEN := 38.0    # per second once it comes back (2026-12-21: was 32, a little more generous)
const STAMINA_DELAY := 0.65    # seconds after spending before it starts coming back (2026-12-21: was 0.8)
const JUMP_COST := 10.0        # jump off the ground (was 8)
const AIR_JUMP_COST := 15.0    # double jump (any jump in mid air; was 12)
var stamina := STAMINA_MAX
var stamina_denied := 0.0      # >0 for a moment after a move was refused (the HUD bar flashes)
var _stamina_wait := 0.0
func _update_stamina(delta: float) -> void:
	stamina_denied = maxf(0.0, stamina_denied - delta)
	if _stamina_wait > 0.0:
		_stamina_wait -= delta
	else:
		stamina = minf(STAMINA_MAX, stamina + STAMINA_REGEN * omen_stamina * delta)

## Pay for a move; false (and nothing spent) if there isn't enough
func _spend_stamina(cost: float) -> bool:
	if stamina < cost:
		stamina_denied = 0.4
		return false
	stamina -= cost
	_stamina_wait = STAMINA_DELAY
	return true

## Enemies in range. With sight on, ones behind a wall, pillar or rock are left out,
## so nothing hits through solid scenery. (Orbs and blades are physical, they skip it.)
func _enemies_in(radius: float, sight: bool = true) -> Array:
	var list := Crowd.near(get_tree(), global_position, radius)
	if not sight:
		return list
	var seen := []
	for e in list:
		if _can_see(e):
			seen.append(e)
	return seen
const Crowd := preload("res://crowd.gd")   # this tick's enemies

var _sight_ray: PhysicsRayQueryParameters3D
var _sight_frame := -1
func _can_see(e) -> bool:
	if e.veiled:   # (a boss hiding in its lanterns: nothing to aim at)
		return false
	if _sight_ray == null:
		_sight_ray = PhysicsRayQueryParameters3D.new()
		_sight_ray.collision_mask = 1
		_sight_ray.exclude = [get_rid()]
	var f := Engine.get_physics_frames()
	if f != _sight_frame:
		_sight_frame = f
		var ex: Array[RID] = hero_rids(get_tree()).duplicate()   # teammates don't block your shots
		_sight_ray.exclude = ex
	_sight_ray.from = global_position + Vector3(0, 1.4, 0)
	_sight_ray.to = e.global_position + Vector3(0, e.center_y, 0)
	return get_world_3d().direct_space_state.intersect_ray(_sight_ray).is_empty()

## The nearest `count` enemies in range that can be seen, nearest first
func _visible_nearest(radius: float, count: int) -> Array:
	var out: Array = []
	for e in _nearest(_enemies_in(radius, false)):
		if _can_see(e):
			out.append(e)
			if out.size() >= count:
				break
	return out

func _nearest(list: Array) -> Array:
	if list.size() < 2:
		return list
	var here := global_position
	list.sort_custom(func(a, b): return a.global_position.distance_squared_to(here) < b.global_position.distance_squared_to(here))
	return list

# ---- How they're doing (the Tab scoreboard, hero_card.gd). Counted by the host, sent in the snapshots ----
var dealt := 0.0        # health really taken off enemies (what's left over on a kill doesn't count)
var best_hit := 0.0
var hurt_sum := 0.0     # health lost to hits
var downs := 0
var saves := 0          # teammates brought back
var rating := 1.0       # build strength next to what's normal by now (threat.gd)

func deal(e, amount: float, crit := false) -> void:
	var was: float = maxf(0.0, e.hp) + e.shield
	e.take_damage(amount, crit)
	var took: float = was - maxf(0.0, e.hp) - e.shield
	if took > 0.0:
		dealt += took
		best_hit = maxf(best_hit, took)

func _hit(e, amount: float) -> void:
	var crit := randf() < crit_chance
	e.last_hit_by = self
	deal(e, THREAT.blow(self, e, amount * dmg_mult * hit_scale(e) * (crit_mult if crit else 1.0)), crit)
	after_hit(e)

## Damage multiplier from upgrades that depend on the target (shots ask too, projectile.gd)
const SPARE := preload("res://spare_cards.gd")
func hit_scale(e) -> float:
	var m := 1.0
	if execute_bonus > 0.0 and e.hp < e.max_hp * 0.3:
		m *= 1.0 + execute_bonus
	if boss_dmg != 1.0 and (e.is_boss() or e.rank == 2):
		m *= boss_dmg
	if spore_buffs.has("might"):   # Mighty spores
		m *= SporePouch.MIGHT
	m *= omen_dmg   # omens (main.gd OMENS)
	if not trades.is_empty():
		m *= SPARE.boost(self, e)
	if rush_time > 0.0 and rush_dmg > 0.0:   # rush vial (later rounds hit harder)
		m *= 1.0 + rush_dmg
	return m

# ---- Rush vial / potion scaling (2026-12-20): stay worth it late in a run ----
const RUSH_BASE_TIME := 8.0          # seconds at round 0...
const RUSH_TIME_PER_ROUND := 0.4     # ...plus this per round...
const RUSH_MAX_TIME := 20.0          # ...up to this
const RUSH_DMG_PER_ROUND := 0.015    # +1.5% damage per round while it lasts...
const RUSH_MAX_DMG := 0.4            # ...up to +40%
const POTION_HEAL := 22.0            # dropped potion: this...
const POTION_MAX_HP_FRAC := 0.1      # ...plus 10% of max health

static func rush_secs(round_n: int) -> float:
	return minf(RUSH_MAX_TIME, RUSH_BASE_TIME + RUSH_TIME_PER_ROUND * round_n)

static func rush_bonus(round_n: int) -> float:
	return minf(RUSH_MAX_DMG, RUSH_DMG_PER_ROUND * round_n)

## The altar card's text for the rush vial
static func rush_desc(round_n: int) -> String:
	var b := roundi(rush_bonus(round_n) * 100.0)
	return "+65%% attack speed\n%sFor %d s" % ["+%d%% damage. " % b if b > 0 else "", int(rush_secs(round_n))]

## Rush vial (drop or altar): fire much faster, longer and harder the later the round
func start_rush(round_n: int) -> void:
	rush_time = maxf(rush_time, rush_secs(round_n))
	rush_dmg = rush_bonus(round_n)

func spore_buff(id: String) -> float:
	return spore_buffs.get(id, 0.0)

## A second pouch of the same kind adds its time (up to a minute)
func add_spore_buff(id: String, secs: float) -> void:
	spore_buffs[id] = minf(SporePouch.BUFF_MOST, spore_buff(id) + secs)

## On-hit upgrades: lifesteal, chill
func after_hit(e) -> void:
	if lifesteal_chance > 0.0 and randf() < lifesteal_chance:
		leech(1.0)
	if chill_chance > 0.0 and is_instance_valid(e) and not e.dead and randf() < chill_chance:
		e.chill(1.5)

func _period() -> float:
	var p := fire_delay * (0.6 if rush_time > 0.0 else 1.0)
	if hero_id == "reaper" and ability_time > 0.0:
		p *= 0.7
	if _frenzy_t > 0.0:
		p *= 0.8
	if berserk > 0.0:
		p /= 1.0 + berserk * clampf(1.0 - hp / max_hp, 0.0, 1.0)
	p = maxf(p, float(hero["delay"]) * PERIOD_MIN)
	if hero_id == "emily" and moves.hovering():   # Star float
		p *= moves.FLOAT_RATE
	return p

func _try_fire(delta: float) -> void:
	fire_cd -= delta
	if weapon == "orbs":
		_update_orbs(delta)
		return
	if fire_cd > 0.0:
		return
	# ranged weapons need one target per shot, melee just needs one to swing at (the swing
	# finds everything in reach itself). Line of sight is checked nearest first, only until
	# there are enough: it was one raycast per enemy in range, every shot.
	var need := projectiles if weapon in ["bow", "knives", "stars"] else 1
	var list := _visible_nearest(attack_range, need)
	if list.is_empty():
		return
	if weapon in AIMERS:
		if net_puppet:   # (their own screen turns them; the host picks who is hit)
			_foe = _pick_foe()
		if _foe_ok(_foe) and _foe.global_position.distance_to(global_position) < attack_range + 1.0 and _can_see(_foe):   # the one he's turned to
			list.erase(_foe)
			list.push_front(_foe)
			if list.size() > need:
				list.pop_back()
	var first = list[0]
	if weapon == "stars" and model != null and model.arm != null and not model.arm.ready_to_shoot():
		# the wand comes up first (a tenth of a second), so the bolt really leaves from it
		_wand_to(first)
		if Net.is_host() and _wand_told <= 0.0:
			_wand_told = 0.4
			Net.event_all("wand", [net_peer, first.net_id], false)
		_wand_told -= delta
		_aim_yaw = atan2(first.global_position.x - global_position.x, first.global_position.z - global_position.z)
		_aim_t = 0.35
		return
	var to: Vector3 = first.global_position - global_position
	_aim_yaw = atan2(to.x, to.z)
	_aim_t = 0.35
	match weapon:
		"bow", "knives":
			_shoot(list)
		"cleave":
			_cleave(_aim_yaw, attack_range * _area(), deg_to_rad(150.0), damage * 1.0)
		"slam":
			_slam(attack_range * _area(), damage)
		"spin":
			_spin(attack_range * _area(), damage)
		"stars":
			_cast_stars(list)
	_count_attack(first)
	if model != null:
		model.aim_at(first.global_position + Vector3(0, first.center_y, 0))
	if model != null and model.arm == null:   # (Emily's arm is moved by arm_aim.gd)
		model.attack(_period())
	net_attacks += 1
	feel_blow()
	muzzle.light_energy = 2.5
	fire_cd = _period()

## Melee heroes get bigger swings from "+1 shot" upgrades instead of more projectiles
func _area() -> float:
	return 1.0 + 0.12 * (projectiles - 1)

## Bloom and Starfall: grow with half of your damage upgrades
func _half_growth() -> float:
	return 1.0 + 0.5 * maxf(0.0, damage / float(hero["damage"]) - 1.0)

## Bolts and knives start at the weapon hand held out towards the target, not inside the chest
func _front_hand() -> Vector3:
	var chest := global_position + Vector3(0, 1.4, 0)
	var at := chest + Basis(Vector3.UP, _aim_yaw) * Vector3(-0.22, 0.05, 0.55)
	var q := PhysicsRayQueryParameters3D.create(chest, at, 1, hero_rids(get_tree()))
	return at if get_world_3d().direct_space_state.intersect_ray(q).is_empty() else chest

func _shoot(list: Array) -> void:
	var origin := _front_hand()
	var knives := weapon == "knives"
	var count := projectiles * (3 if knives else 1)
	for i in count:
		var t = list[(i / (3 if knives else 1)) % list.size()]
		var pr := Projectile.new()
		pr.shooter = self
		pr.from_hand = true
		pr.pierce = 1 + pierce_bonus   # (bolts go through one enemy from the start)
		pr.damage = damage * dmg_mult * (1.0 if i < (3 if knives else 1) else EXTRA_SHOT)
		pr.crit_chance = crit_chance
		pr.crit_mult = crit_mult
		pr.look = "knife" if knives else "bolt"
		var d: Vector3 = ((t.global_position + Vector3(0, t.center_y, 0)) - origin).normalized()
		if knives:
			d = d.rotated(Vector3.UP, ((i % 3) - 1) * 0.18)
			pr.pierce = 2 + pierce_bonus
			pr.life = attack_range / pr.speed + 0.2
		elif i > 0:
			d = (d + Vector3(randf_range(-0.06, 0.06), 0.0, randf_range(-0.06, 0.06))).normalized()
		pr.dir = d
		get_parent().add_child(pr)
		pr.global_position = origin
	_sfx("throw" if knives else "bow", -5.0)

func _cleave(yaw_dir: float, radius: float, arc: float, amount: float) -> void:
	var fwd := Vector3(sin(yaw_dir), 0, cos(yaw_dir))
	for e in _enemies_in(radius):
		var to: Vector3 = e.global_position - global_position
		to.y = 0.0
		if to.length() < 0.8 or fwd.angle_to(to) < arc * 0.5:
			_hit(e, amount)
	Fx.slash(get_parent(), global_position + Vector3(0, 1.0, 0), yaw_dir, radius, arc, hero["color"])
	_sfx("swing_sword", -4.0)

func _slam(radius: float, amount: float) -> void:
	for e in _enemies_in(radius):
		_hit(e, amount)
		if is_instance_valid(e) and not e.dead:
			var push: Vector3 = e.global_position - global_position
			push.y = 0.0
			e.shove(push.normalized() * 0.7)   # stops at walls instead of shoving through
	Fx.shockwave(get_parent(), global_position + Vector3(0, 0.1, 0), radius, hero["color"])
	add_trauma(0.12)
	_sfx("swing_hammer", -5.0)

func _spin(radius: float, amount: float) -> void:
	for e in _enemies_in(radius):
		_hit(e, amount)
	Fx.slash(get_parent(), global_position + Vector3(0, 1.0, 0), _aim_yaw, radius, TAU, hero["color"] if ability_time <= 0.0 else Color(1.0, 0.75, 0.6))   # (Death mark: white hot)
	_sfx("swing_scythe", -4.0)

# ---------------- Emily, the Starweaver ----------------
# Basic attack: homing star bolts (every 4th bursts into 3 little stars on impact).
# Spells: Starfall (Q / Y), Moon ward (casts itself every WARD_EVERY s). She slides like everyone.
# Damage is in line with the others: about 1.1 single-target damage per second from bolts,
# Starfall 7 x 3 in small blasts every 11 s, the ward does no damage (control only).
const WARD_EVERY := 9.0
const WARD_RADIUS := 6.0
const STARFALL_RANGE := 16.0
const STAR_BLAST := 2.6
const STAR_DMG := 2.4
var _ward_t := 0.0
var _bolt_n := 0
var _familiar: Node3D
var _sparkles: CPUParticles3D

var _wand_told := 0.0

## Point the wand at an enemy
func _wand_to(e) -> void:
	if model != null and model.arm != null and e != null and is_instance_valid(e):
		model.arm.aim_at(e.global_position + Vector3(0, e.center_y, 0))

## Where spells leave from: the wand's tip, if nothing solid is between it and her
func _wand_tip() -> Vector3:
	var chest := global_position + Vector3(0, 1.4, 0)
	var tip: Vector3 = model.muzzle_pos() if model != null else Vector3.INF
	if tip == Vector3.INF or tip.distance_to(chest) > 2.5:
		return _front_hand()
	var q := PhysicsRayQueryParameters3D.create(chest, tip, 1, hero_rids(get_tree()))
	return tip if get_world_3d().direct_space_state.intersect_ray(q).is_empty() else chest

## A joined player's screen: this hero's shot just left (net_world.gd "shot"). Turns them and
## their arm to it, and says where it should start on this screen.
func show_shot(at: Vector3, dir: Vector3, target) -> Vector3:
	if not net_puppet:   # your own hero faces what the host has it shoot at, like alone
		_aim_yaw = atan2(dir.x, dir.z)
		if target != null:
			_aim_yaw = atan2(target.global_position.x - global_position.x, target.global_position.z - global_position.z)
			_foe = target
			_foe_t = 0.12
		_aim_t = 0.35
	if model != null:
		model.aim_at(target.global_position + Vector3(0, target.center_y, 0) if target != null else at + dir * 8.0)
	if weapon != "stars" or model == null or model.arm == null:
		return at
	_wand_to(target)
	model.cast_flick(target.global_position + Vector3(0, target.center_y, 0) if target != null else at + dir * 8.0)
	var tip := _wand_tip()
	return tip if tip.distance_to(at) < 3.0 else at

func _emily_color() -> Color:
	return hero.get("color", Color(1.0, 0.62, 0.92))

func _cast_stars(list: Array) -> void:
	var aim_e = list[0]
	if model != null:
		model.cast_flick(aim_e.global_position + Vector3(0, aim_e.center_y, 0))
	var origin := _wand_tip()
	for i in projectiles:
		var t = list[i % list.size()]
		var pr := Projectile.new()
		pr.shooter = self
		pr.from_hand = true
		pr.pierce = pierce_bonus
		pr.look = "star"
		pr.speed = 19.0
		pr.damage = damage * dmg_mult * (1.0 if i == 0 else EXTRA_SHOT)
		pr.crit_chance = crit_chance
		pr.crit_mult = crit_mult
		pr.homing = t
		pr.turn = 6.0
		pr.life = attack_range / pr.speed + 0.6
		# leaves the wand at an angle and curves in: looks like a spell, not a bullet
		var to: Vector3 = ((t.global_position + Vector3(0, t.center_y, 0)) - origin).normalized()
		var side := 0.35 * (1.0 if (_bolt_n + i) % 2 == 0 else -1.0)
		pr.dir = (to + to.cross(Vector3.UP) * side + Vector3(0, 0.22, 0)).normalized()
		_bolt_n += 1
		if _bolt_n % 4 == 0:   # every 4th bolt: a burst of 3 little stars where it lands
			pr.on_hit = _star_split.bind(pr.damage * 0.5)
		get_parent().add_child(pr)
		pr.global_position = origin
	Fx.burst(get_parent(), origin, _emily_color().lightened(0.3), 9, 2.5, 0.04)
	_sfx("cast_star", -7.0)

func _star_split(pos: Vector3, amount: float) -> void:
	var near := get_tree().get_nodes_in_group("enemies").filter(
		func(e): return not e.dead and e.global_position.distance_to(pos) < 7.0 and e.global_position.distance_to(pos) > 0.8)
	for k in 3:
		var pr := Projectile.new()
		pr.shooter = self
		pr.look = "star"
		pr.speed = 15.0
		pr.damage = amount
		pr.life = 0.8
		pr.turn = 8.0
		var a := k * TAU / 3.0 + randf() * 0.5
		pr.dir = Vector3(cos(a), 0.5, sin(a)).normalized()
		if not near.is_empty():
			pr.homing = near[k % near.size()]
		get_parent().add_child.call_deferred(pr)
		pr.set_deferred("global_position", pos)
	Fx.burst(get_parent(), pos, _emily_color().lightened(0.3), 10, 4.0, 0.06)

## Starfall and Moon ward leave from the raised wand: sparks off the tip (and a ray to the sky)
func _wand_spell(col: Color, ray: bool) -> void:
	get_tree().create_timer(0.14, false).timeout.connect(func():
		if not is_inside_tree() or is_dead:
			return
		var tip := _wand_tip()
		Fx.burst(get_parent(), tip, col.lightened(0.3), 18, 4.0, 0.05)
		if ray:
			Fx.beam(get_parent(), tip, tip + Vector3(0, 12.0, 0), col))

# Starfall: shooting stars rain onto the thickest crowd near you
func _starfall() -> void:
	var list := _enemies_in(STARFALL_RANGE, false)
	var center := global_position + Basis(Vector3.UP, yaw) * Vector3(0, 0, -6)
	var best := -1
	for e in list:   # the enemy with the most others close by marks the spot
		var n := 0
		for o in list:
			if o.global_position.distance_squared_to(e.global_position) < 16.0:
				n += 1
		if n > best:
			best = n
			center = e.global_position
	center.y = global_position.y if absf(center.y - global_position.y) < 2.0 else center.y
	_wand_spell(_emily_color(), true)
	for k in 7:
		var off := Vector3(randf_range(-3.0, 3.0), 0, randf_range(-3.0, 3.0)) if k > 0 else Vector3.ZERO
		get_tree().create_timer(0.12 + k * 0.14, false).timeout.connect(_drop_star.bind(center + off))

func _drop_star(at: Vector3) -> void:
	if not is_inside_tree():
		return
	var col := _emily_color()
	var star := Node3D.new()
	get_parent().add_child(star)
	var core := HeroModel._star_mesh(0.5, col.lightened(0.3))   # (it was a ball with a long box behind it)
	star.add_child(core)
	for k in 2:   # a soft tail, and a thin hot thread down it
		var tail := MeshInstance3D.new()
		tail.mesh = Fx.mote_mesh([0.42, 0.14][k], [2.0, 1.6][k])
		tail.material_override = Fx.mote_mat(col)
		tail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tail.rotation.x = PI * 0.5   # (its length runs back the way it came)
		tail.position.z = [1.7, 1.3][k]
		star.add_child(tail)
	var light := OmniLight3D.new()
	light.light_color = col
	light.light_energy = 2.0
	light.omni_range = 6.0
	star.add_child(light)
	var from := at + Vector3(randf_range(-5.0, 5.0), 16.0, randf_range(-5.0, 5.0))
	star.global_position = from
	star.look_at(at, Vector3.UP)
	var tw := star.create_tween()
	tw.tween_property(star, "global_position", at + Vector3(0, 0.3, 0), 0.32).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func():
		_star_impact(at)
		star.queue_free())

func _star_impact(at: Vector3) -> void:
	for e in get_tree().get_nodes_in_group("enemies"):
		if not e.dead and e.global_position.distance_to(at) < STAR_BLAST + e.hit_r:
			_hit(e, STAR_DMG * maxf(1.0, damage / float(hero["damage"])))
	Fx.shockwave(get_parent(), at + Vector3(0, 0.1, 0), STAR_BLAST, _emily_color())
	Fx.burst(get_parent(), at + Vector3(0, 0.4, 0), Color(1.0, 0.9, 0.6), 16, 6.0, 0.08)
	add_trauma(0.12)
	_sfx("star_hit", -5.0, 1.0, at)

# Moon ward: every few seconds a ring of pale light rolls out, slowing and shoving back
# everything nearby. It gives her room to breathe; it does no damage.
func _emily_tick(delta: float) -> void:
	_ward_t -= delta
	if _ward_t <= 0.0:
		_ward_t = WARD_EVERY * ability_cd_mult
		if model != null and model.arm != null:
			model.ability()
		Net.event_all("cast", [net_peer], false)
		_wand_spell(Color(0.8, 0.9, 1.0), false)
		for e in _enemies_in(WARD_RADIUS, false):
			e.chill(2.5)
			if not e.is_boss():
				var push: Vector3 = e.global_position - global_position
				push.y = 0.0
				e.shove(push.normalized() * 2.0)
		Fx.shockwave(get_parent(), global_position + Vector3(0, 0.15, 0), WARD_RADIUS, Color(0.75, 0.85, 1.0))
		_sfx("ward", -5.0)
	if _familiar == null:
		_build_familiar()
	_familiar.rotation.y += delta * 1.6   # her little star companion circles her
	var star: Node3D = _familiar.get_child(0)
	star.position.y = 2.1 + 0.15 * sin(Time.get_ticks_msec() * 0.0024)
	star.rotation.z += delta * 2.0
	_sparkles.emitting = Vector2(velocity.x, velocity.z).length() > 1.0

func _build_familiar() -> void:
	_familiar = Node3D.new()
	add_child(_familiar)
	var star := HeroModel._star_mesh(0.14, Color(1.0, 0.85, 0.5))
	star.position = Vector3(0.9, 2.1, 0)
	_familiar.add_child(star)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.8, 0.9)
	l.light_energy = 0.8
	l.omni_range = 4.0
	star.add_child(l)
	_sparkles = CPUParticles3D.new()   # a trail of sparkles at her feet while she moves
	_sparkles.amount = 24
	_sparkles.lifetime = 0.8
	_sparkles.local_coords = false
	_sparkles.position.y = 0.15
	_sparkles.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_sparkles.emission_sphere_radius = 0.35
	_sparkles.gravity = Vector3(0, 0.6, 0)
	_sparkles.initial_velocity_min = 0.1
	_sparkles.initial_velocity_max = 0.5
	_sparkles.scale_amount_min = 0.4
	_sparkles.scale_amount_max = 1.0
	_sparkles.mesh = Fx.mote_mesh(0.06, 0.06)
	_sparkles.material_override = Fx.mote_mat(_emily_color().lightened(0.2))
	add_child(_sparkles)

# Spore Witch: orbs that circle the hero and hurt what they touch
func _build_orbs() -> void:
	_orbs = Node3D.new()
	_orbs.position.y = 1.1
	add_child(_orbs)

func _update_orbs(delta: float) -> void:
	_clock += delta
	var want := 2 + projectiles + blades
	while _orbs.get_child_count() < want:
		var o := ItemKit.make("orb", hero["color"], 1.15)
		if o == null:
			o = Gfx.part(Gfx.shared_sphere(0.28), hero["color"], Vector3.ZERO, true)
		o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_orbs.add_child(o)
	var n := _orbs.get_child_count()
	var r := attack_range * (1.4 if ability_time > 0.0 else 1.0)
	var spin_speed := 2.6 / maxf(_period(), 0.2)
	for i in n:
		var a := _clock * spin_speed + i * TAU / n
		(_orbs.get_child(i) as Node3D).position = Vector3(cos(a) * r, 0.25 * sin(_clock * 3.0 + i), sin(a) * r)
	if not sim_combat:
		return
	var enemies := _enemies_in(r + 1.0, false)
	_prune_hits(_orb_hits)
	for i in n:
		var op := (_orbs.get_child(i) as Node3D).global_position
		for e in enemies:
			if not is_instance_valid(e) or e.dead:
				continue
			var id: int = e.get_instance_id()
			if _orb_hits.get(id, 0.0) > _clock:
				continue
			if op.distance_to(e.global_position + Vector3(0, e.center_y, 0)) < e.hit_r + 0.35:
				# (2026-12-22: was a fixed 0.5 s, so attack speed upgrades and the rush vial did
				# nothing for her. Her own delay is 0.5, so the base rate is the same.)
				_orb_hits[id] = _clock + _period()
				_hit(e, damage)
				if fire_cd <= 0.0:   # one "attack" per period, however many the orbs touch (Chain spark)
					fire_cd = _period()
					_count_attack(e)

func _count_attack(target) -> void:
	_chain_n += 1
	if chain_every > 0 and _chain_n % chain_every == 0:
		_chain_spark(target)

const CHAIN_TO := 3      # (2026-12-23: was 3 and 0.7, barely felt; 2027-01-01: 4 and 1.5 doubled a hero's damage at level 5)
const CHAIN_DMG := 1.0   # times your damage
## Chain spark (milestone): lightning jumps from the target to more nearby enemies
func _chain_spark(from_e) -> void:
	if not is_instance_valid(from_e):
		return
	var at: Vector3 = from_e.global_position + Vector3(0, from_e.center_y, 0)
	var targets := get_tree().get_nodes_in_group("enemies").filter(
		func(e): return e != from_e and not e.dead and e.global_position.distance_to(at) < 8.0)
	targets.sort_custom(func(a, b): return a.global_position.distance_squared_to(at) < b.global_position.distance_squared_to(at))
	var prev := at
	for i in mini(CHAIN_TO, targets.size()):
		var e = targets[i]
		var to: Vector3 = e.global_position + Vector3(0, e.center_y, 0)
		Fx.beam(get_parent(), prev, to, Color(0.6, 0.85, 1.0))
		_hit(e, damage * CHAIN_DMG)
		prev = to
	if not targets.is_empty():
		_sfx("zap", -7.0)

## Orb and blade hit timers: drop the expired ones now and then (one entry per enemy touched)
func _prune_hits(d: Dictionary) -> void:
	if d.size() < 64:
		return
	for k in d.keys():
		if d[k] <= _clock:
			d.erase(k)

# ---------------- Abilities (Q) ----------------
func _use_ability() -> void:
	if hero.is_empty() or ability_cd > 0.0 or is_dead:
		return
	ability_cd = hero["cooldown"] * ability_cd_mult
	if overcharged:
		add_spore_buff("might", maxf(0.0, OVERCHARGE - spore_buff("might")))
	if model != null:
		model.ability()
	Net.event_others(net_peer, "cast", [net_peer], false)
	_sfx("q_" + hero_id, -2.0)
	match hero_id:
		"delver":   # Volley: a ring of bolts
			var origin := global_position + Vector3(0, 1.4, 0)
			for i in 16:
				var a := i * TAU / 16.0
				var pr := Projectile.new()
				pr.shooter = self
				pr.damage = damage * 1.5 * dmg_mult
				pr.crit_chance = crit_chance
				pr.crit_mult = crit_mult
				pr.look = "bolt"
				pr.pierce = 2 + pierce_bonus
				pr.dir = Vector3(cos(a), 0, sin(a))
				get_parent().add_child(pr)
				pr.global_position = origin
		"huntress":   # Shadow dash
			if net_puppet:
				invuln = 0.5   # (the player dashes their hero themselves)
			else:
				_dash_move()
			Fx.burst(get_parent(), global_position + Vector3(0, 1, 0), hero["color"], 14, 5.0)
		"sellsword":   # Whirlwind
			ability_time = 2.5
			_spin_tick = 0.0
		"witch":   # Bloom
			for e in _enemies_in(7.0):
				_hit(e, 6.0 * _half_growth())
			hp = minf(max_hp, hp + 20.0)
			Fx.shockwave(get_parent(), global_position + Vector3(0, 0.2, 0), 7.0, hero["color"])
			ability_time = 3.0   # orbs swing wider for a moment
		"bulwark":   # Shield wall
			ability_time = 2.5
		"reaper":   # Death mark
			ability_time = 6.0
			dmg_mult = 2.0
		"emily":   # Starfall
			_starfall()

func _update_perks(delta: float) -> void:
	if is_dead:
		return
	if hero_id == "emily":
		_emily_tick(delta)
	if nova_every > 0.0:
		_nova_t -= delta
		if _nova_t <= 0.0:
			_nova_t = nova_every
			for e in _enemies_in(6.0):
				_hit(e, damage * 2.0)
			Fx.shockwave(get_parent(), global_position + Vector3(0, 0.1, 0), 6.0, Color(0.55, 1.0, 0.6))
			_sfx("nova", -6.0)
	if blades > 0 and weapon != "orbs":
		_update_blades(delta)

# Orbiting blades for heroes without orbs: they circle at 2.6 m and cut what they touch
func _update_blades(delta: float) -> void:
	if _blades == null:
		_blades = Node3D.new()
		_blades.position.y = 1.0
		add_child(_blades)
	while _blades.get_child_count() < blades:
		var b := ItemKit.make("blade", (hero["color"] as Color).lightened(0.25), 1.0, 0.1)
		if b == null:
			b = Gfx.part(Gfx.box(Vector3(0.12, 0.08, 0.7)), Color(0.85, 0.9, 1.0), Vector3.ZERO, true)
		b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_blades.add_child(b)
	_clock += delta
	var n := _blades.get_child_count()
	for i in n:
		var a := _clock * 3.2 + i * TAU / n
		var bl := _blades.get_child(i) as Node3D
		bl.position = Vector3(cos(a) * 2.6, 0.0, sin(a) * 2.6)
		bl.rotation.y = -a
	if not sim_combat:
		return
	var enemies := _enemies_in(3.6, false)
	_prune_hits(_blade_hits)
	for i in n:
		var bp := (_blades.get_child(i) as Node3D).global_position
		for e in enemies:
			if not is_instance_valid(e) or e.dead:
				continue
			var id: int = e.get_instance_id()
			if _blade_hits.get(id, 0.0) > _clock:
				continue
			if bp.distance_to(e.global_position + Vector3(0, e.center_y, 0)) < e.hit_r + 0.5:
				_blade_hits[id] = _clock + 0.45
				_hit(e, damage * BLADE_DMG * blade_mult)

## Static field for the slow, heavy weapons: a share of one big blow every 0.6 s was more than their own swings
func aura_share() -> float:
	return clampf(0.65 / float(hero.get("delay", 0.6)), 0.45, 1.0)

func _update_ability(delta: float) -> void:
	_update_perks(delta)
	ability_cd = maxf(0.0, ability_cd - delta)
	shield_cd = maxf(0.0, shield_cd - delta)
	_leech = minf(LEECH_POOL, _leech + LEECH_RATE * delta * (1.0 - 0.7 * rooted))
	if regen > 0.0 and not is_dead:
		hp = minf(max_hp, hp + regen * delta)
	if second_wind and not is_dead and hp < max_hp * SECOND_UNDER:
		hp = minf(max_hp, hp + max_hp * SECOND_HEAL * delta)
	_frenzy_t = maxf(0.0, _frenzy_t - delta)
	if aura_dmg > 0.0 and not is_dead:
		_aura_t -= delta
		if _aura_t <= 0.0:
			_aura_t = 0.6
			var near := _enemies_in(3.5, false)
			for e in near:
				_hit(e, damage * aura_dmg * aura_share())
			if not near.is_empty():
				Fx.shockwave(get_parent(), global_position + Vector3(0, 0.1, 0), 3.5, Color(0.55, 0.8, 1.0))
	if ability_time <= 0.0:
		return
	ability_time -= delta
	match hero_id:
		"sellsword":
			_spin_tick -= delta
			if _spin_tick <= 0.0:
				_spin_tick = 0.25
				_aim_yaw += 1.6
				for e in _enemies_in(4.5 * _area()):
					_hit(e, damage * 0.6)
				Fx.slash(get_parent(), global_position + Vector3(0, 1.0, 0), _aim_yaw, 4.5 * _area(), TAU, hero["color"])
				if model != null:
					model.attack(0.25)
		"bulwark":
			invuln = maxf(invuln, 0.1)
	if ability_time <= 0.0:
		dmg_mult = 1.0

## Called by enemies when they die to one of your hits (enemy.gd die())
func on_kill(pos: Vector3 = Vector3.INF, pays: bool = true) -> void:
	if is_dead:
		return
	if heal_per_kill > 0.0:
		leech(heal_per_kill)
	if frenzy > 0.0:
		_frenzy_t = frenzy
	if coin_luck > 0.0 and pays:
		var bonus := floori(coin_luck) + (1 if randf() < fmod(coin_luck, 1.0) else 0)   # (past 100%: one for sure, a chance of a second)
		if bonus > 0:
			coins += bonus
			_sfx("coin", -8.0, 1.3)
	# Death blossom: the body bursts and hurts what's near it (bursts don't set off more bursts)
	if blossom and pos != Vector3.INF and not _blossoming:
		_blossoming = true
		for e in get_tree().get_nodes_in_group("enemies"):
			if not e.dead and e.global_position.distance_to(pos) < BLOSSOM_R + e.hit_r:
				_hit(e, damage * blossom_dmg)
		Fx.shockwave(get_parent(), pos + Vector3(0, 0.1, 0), BLOSSOM_R, Color(0.9, 0.5, 1.0))
		_blossoming = false

const THREAT := preload("res://threat.gd")
var slain_by := ""
var lend := 1.0   # threat.gd: more damage while friends are far ahead (host-side)   # what took you down, for the end screen ("" = no one in particular)
# A hit keeps others off for a moment: COVER seconds. (2026-12-29: from everything. A moth's nibble guarded you from a
# whole swarm and from a boss.) Now a much bigger blow gets through, less what the last one took, and bites only wait
# BITE_GAP for each other, less still for someone who stays put: being surrounded adds up.
const COVER := 0.25
const BITE_GAP := 0.25
const BITE_GAP_ROOTED := 0.22
var _cover_t := 0.0
var _cover_hit := 0.0
var _covered := -99   # the frame of the last hit (test scripts look here)
## A mini boss's own bite always lands
func no_cover() -> void:
	_cover_t = 0.0

## Where the last hit came from (INF: nowhere in particular), for the red edge (hud.gd). What hits without a body
## (a shot, a blast on the ground) says so in _struck_hint just before hurt().
var struck_from := Vector3.INF
var _struck_hint := Vector3.INF
func hurt(amount: float, from = null, who := "") -> void:   # (who: what the end screen says when it wasn't somebody's blow)
	var way := _struck_hint
	_struck_hint = Vector3.INF
	if is_dead or invuln > 0.0 or entrance_safe > 0.0:
		return
	var foe: Enemy = from if is_instance_valid(from) and from is Enemy else null
	var small := foe != null and foe.rank < 2 and not foe.is_boss()
	if moves.guard_t > 0.0:   # Shield rush
		amount *= moves.RUSH_GUARD
	if flat_armor > 0.0:
		amount = maxf(amount * ARMOUR_LEAST, amount - flat_armor)
	amount = THREAT.struck(self, amount * THREAT.bite(self))   # (the tougher you are for this round, the harder they hit; and the stronger your build)
	amount *= dmg_taken * omen_frail
	if saving > 0.0:
		amount *= SAVING_TAKES
	if small:
		amount = maxf(amount, THREAT.mob_bite(self) * (moves.RUSH_GUARD if moves.guard_t > 0.0 else 1.0))
		if foe != null and foe.kind == "hound":   # (few get close alive, so the ones that do hang on to whoever stands there)
			amount *= 1.0 + THREAT.HOUND_HANG * rooted
	elif foe != null:
		amount *= THREAT.square(self)
	amount = minf(amount, max_hp * THREAT.ONE_BLOW)
	if _cover_t > 0.0 and not (small and COVER - _cover_t >= lerpf(BITE_GAP, BITE_GAP_ROOTED, rooted)):
		if rooted < 0.2 or amount < _cover_hit * lerpf(3.0, 1.5, rooted):   # (on the move it keeps everything off, as it always did)
			return
		amount -= _cover_hit
	struck_from = from.global_position if is_instance_valid(from) and from is Node3D else way
	if thorns > 0.0 and from != null and is_instance_valid(from) and not from.dead:
		from.last_hit_by = self
		deal(from, THREAT.blow(self, from, damage * thorns))
	if shield_every > 0.0 and shield_cd <= 0.0:   # Bulwark's shield eats the hit
		shield_cd = shield_every
		_cover_t = COVER
		_cover_hit = amount
		Fx.burst(get_parent(), global_position + Vector3(0, 1.2, 0), Color(0.5, 0.7, 1.0), 12, 4.0)
		_sfx("block", -3.0)
		return
	_cover_t = COVER
	_cover_hit = amount
	_covered = Engine.get_physics_frames()
	hurt_sum += minf(hp, amount)
	hp -= amount
	if omen_bond > 0.0:
		_share_wound(amount / omen_frail * omen_bond)
	if net_puppet and Net.is_host() and net_peer > 1:   # (their screen shakes when it sees its health drop; this says where from)
		Net.event_to(net_peer, "struck", [struck_from], false)
	else:
		add_trauma(0.45)
	damaged.emit()
	if hp > 0.0:
		_sfx("hurt", -3.0, HURT_VOICE.get(hero_id, 1.0))
	if hp <= 0.0 and revives > 0:   # Second heart
		revives -= 1
		hp = max_hp * 0.4
		invuln = 2.0
		Fx.shockwave(get_parent(), global_position + Vector3(0, 0.1, 0), 5.0, Color(1.0, 0.45, 0.5))
		_sfx("revive")
		return
	if hp <= 0.0:
		hp = 0.0   # (a downed teammate's health bar stays on screen in co-op)
		is_dead = true
		downs += 1
		slain_by = from.called() if is_instance_valid(from) and from is Enemy else who
		died.emit()

## Blood bond (main.gd OMENS): the others feel part of it, but it can't take anyone down
func _share_wound(amount: float) -> void:
	for p in living(get_tree()):
		if p != self and p.invuln <= 0.0:
			p.hp = maxf(minf(p.hp, 1.0), p.hp - amount)
			p.add_trauma(0.2)
			Fx.beam(get_parent(), global_position + Vector3(0, 1.1, 0), p.global_position + Vector3(0, 1.1, 0), Color(0.9, 0.1, 0.2))

# What the next level costs next to the last. (2026-12-30: 1.35 all the way was one level in three rounds after round 10)
const XP_MORE := 1.35
const XP_EASY := 7            # from this level on...
const XP_MORE_LATE := 1.1
# Going down late in a run costs something (2026-12-30, the user's pick; main.gd _pay_for_down): coins on the ground,
# and less experience until you get through a whole round on your feet. (While down you earn none anyway)
const SHAKEN_XP := 0.6
var shaken := false
var fell_in := 0   # the round you last went down in (host)
func add_xp(amount: float) -> void:
	xp += amount * (SHAKEN_XP if shaken else 1.0)
	while xp >= xp_needed:
		xp -= xp_needed
		level += 1
		xp_needed = floorf(xp_needed * (XP_MORE if level < XP_EASY else XP_MORE_LATE) + 3.0)
		_sfx("levelup", -2.0)
		if not is_dead:
			Fx.shockwave(get_parent(), global_position + Vector3(0, 0.1, 0), 2.6, Color(1.0, 0.8, 0.35))
		leveled_up.emit()

func collect(kind: String) -> void:
	match kind:
		"xp":
			_sfx("xp", -10.0)
			add_xp(xp_mult * xp_scale)
		"coin":
			_sfx("coin", -4.0)
			coins += coin_mult
		"potion":
			_sfx("heal")
			hp = minf(max_hp, hp + POTION_HEAL + POTION_MAX_HP_FRAC * max_hp)
		"rush":
			_sfx("powerup")
			start_rush(int(get_parent().get("round_num")) if get_parent() != null and get_parent().get("round_num") != null else 0)
		"chest":
			_sfx("gift")   # sound file names are unchanged
			hp = max_hp
			coins += 10
			bonus_picked.emit("chest")
		"relic":
			_sfx("bless")
			hp = max_hp
			bonus_picked.emit("relic")
