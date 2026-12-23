class_name Player
extends CharacterBody3D
## Third-person adventurer. Moves, jumps (twice), slides, and auto-fires bolts.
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
var want_slide := false
var want_ability := false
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
var trades := {}      # merchant wares bought this run: ware -> how many (main.gd merchant_price)
var rerolls := 0   # upgrade rerolls this run: each costs more (main.gd reroll_cost)
var revive_progress := 0.0       # seconds stood on so far while down

func revive_need() -> float:
	return REVIVE_BASE + REVIVE_STEP * revive_tier

# ---- Stats (edit freely) ----
var max_hp: float = 100.0
var hp: float = 100.0
var speed: float = 8.0
static var omen_speed := 1.0   # omens (main.gd OMENS): heroes' speed and damage this round
static var omen_dmg := 1.0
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
var dmg_taken: float = 1.0    # Sellsword passive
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
const ABILITY_CD_MIN := 0.4      # cooldown cuts stop at 60%, so no ability can run without a gap
var ability_cd_mult: float = 1.0:
	set(v):
		ability_cd_mult = maxf(v, ABILITY_CD_MIN)
var nova_every: float = 0.0      # Spore nova: seconds between pulses (0 = none)
var _nova_t: float = 0.0
var blossom: bool = false        # Death blossom: kills burst
var _blossoming := false
var blades: int = 0              # Orbiting blades (non-witch heroes; the witch gets more orbs)
var _blades: Node3D
var _blade_hits: Dictionary = {}
var revives: int = 0             # Second heart
# 2026-12-18 upgrade batch (main.gd _upgrade_pool / _milestone_pool / _epic_pool)
var pierce_bonus: int = 0        # shots pass through this many more enemies
var execute_bonus: float = 0.0   # extra damage to enemies under 30% health
var boss_dmg: float = 1.0        # damage multiplier against bosses
var lifesteal_chance: float = 0.0  # chance per hit to heal 2
var chill_chance: float = 0.0    # chance per hit to slow the enemy for 1.5 s
var frenzy: float = 0.0          # seconds of +25% attack speed after each kill
var _frenzy_t := 0.0
var flat_armor: float = 0.0      # taken off every hit (never below a third of it)
var second_wind: bool = false    # regenerate 3 hp/s while under 30% health
var drop_luck: float = 1.0       # potion / rush vial / spore pouch drop chances multiplied by this
var spore_buffs: Dictionary = {}  # spore pouch buffs (spore_pouch.gd): id -> seconds left
var slide_cd_mult: float = 1.0   # slide cooldown
var xp_mult: float = 1.0
var aura_dmg: float = 0.0        # Static field: damage per pulse (x damage) to enemies within 3.5 m
var _aura_t := 0.0
var chain_every: int = 0         # Chain spark: every Nth attack arcs to 3 more enemies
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
	for id in spore_buffs:
		var b: Dictionary = SporePouch.BUFFS[id]
		out.append(["%s %ds" % [b["name"], ceili(spore_buffs[id])], b["color"]])
	return out

## Ability slot on the HUD
func ability_info() -> Dictionary:
	if hero.is_empty():
		return {}
	return {"name": hero["ability"], "ready": ability_cd <= 0.0, "cd_frac": clampf(ability_cd / (hero["cooldown"] * ability_cd_mult), 0.0, 1.0),
		"active": ability_time > 0.0}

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
			shield_every = 8.0
		"reaper":
			heal_per_kill = 1.0
		"emily":
			_ward_t = WARD_EVERY * 0.5

const SLIDE_LEN := 0.7
const LOOK_SPEED := 2.4   # arrow-key camera speed (radians per second)
const BASE_FOV := 75.0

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
	collision_mask = 1 | Ledge.RIM_LAYER   # the world, plus the low wall round the ring's inner edge (enemies pass it)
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
	cam.fov = BASE_FOV
	pivot.add_child(cam)
	cam.current = is_local
	# Smooth at high refresh rates (2026-12-20): the hero is drawn between physics ticks
	# (physics interpolation, project.godot), and the camera is placed every rendered frame
	# from that smoothed position and the current mouse angle (_process -> _update_cam),
	# not 60 times a second with everything else: that judder read as lag even at 240 fps.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	cam.top_level = true
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF

	if model != null and DungeonTheme.id() == "caverns":   # headlamp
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

# Dust, spores or embers drifting around the player (looks only)
func _add_motes() -> void:
	var col: Color = DungeonTheme.c("motes")
	var rise: float = DungeonTheme.get_data()["motes_rise"]
	# 2026-12-20: toned down (was 900 specks 0.11 across at double brightness, hanging all round
	# you), tinted in the map's spore colors, and rising up off the floor where the map's motes
	# rise (the crypt's dust still drifts down). Thicker plumes come from weather.gd build_vents.
	var p := GPUParticles3D.new()
	p.amount = 240
	p.lifetime = 9.0
	p.preprocess = 9.0
	p.local_coords = false
	p.visibility_aabb = AABB(Vector3(-40, -25, -40), Vector3(80, 50, 80))
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = Vector3(24, 6, 24) if rise < 0.0 else Vector3(24, 0.5, 24)
	m.direction = Vector3(0, signf(rise), 0)
	m.spread = 60.0 if rise < 0.0 else 20.0
	m.initial_velocity_min = absf(rise) * 0.5
	m.initial_velocity_max = absf(rise) * 1.5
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
	var glow := 1.0 if DungeonTheme.id() == "crypt" else 1.3   # spores and embers glow a little
	mat.albedo_color = Color(glow, glow, glow, col.a * 0.8)
	q.material = mat
	p.draw_pass_1 = q
	p.position = Vector3(0, 4, 0) if rise < 0.0 else Vector3(0, 0.3, 0)
	add_child(p)

# Placeholder models built from shapes, one per theme. Same size as the old one.
func _build_model() -> void:
	var main_col := DungeonTheme.c("player_main")
	var trim := DungeonTheme.c("player_trim")
	var skin := DungeonTheme.c("player_skin")
	var glow := DungeonTheme.c("player_glow")
	var dark := Color(0.08, 0.08, 0.1)
	var cm := CapsuleMesh.new()
	cm.radius = 0.45
	cm.height = 1.6
	match DungeonTheme.id():
		"crypt":   # knight: steel armor, red tabard, helm with visor slit, shield on the back
			body.add_child(Gfx.actor(cm, main_col, Vector3(0, 0.9, 0)))
			body.add_child(Gfx.actor(Gfx.box(Vector3(0.5, 0.9, 0.08)), trim, Vector3(0, 0.85, 0.44)))
			body.add_child(Gfx.actor(Gfx.cyl(0.47, 0.1), Color(0.3, 0.2, 0.12), Vector3(0, 0.75, 0)))
			for sx in [-1.0, 1.0]:
				body.add_child(Gfx.actor(Gfx.box(Vector3(0.26, 0.3, 0.42)), dark, Vector3(sx * 0.2, 0.15, 0.06)))
				body.add_child(Gfx.actor(Gfx.sphere(0.22), main_col, Vector3(sx * 0.48, 1.45, 0)))
			var shield := Gfx.actor(Gfx.cyl(0.42, 0.08), trim, Vector3(0, 1.05, -0.5))
			shield.rotation.x = PI / 2.0
			body.add_child(shield)
			body.add_child(Gfx.actor(Gfx.cyl(0.29, 0.5), main_col, Vector3(0, 1.85, 0)))
			body.add_child(Gfx.actor(Gfx.sphere(0.29), main_col, Vector3(0, 2.1, 0)))
			body.add_child(Gfx.actor(Gfx.box(Vector3(0.36, 0.05, 0.05)), dark, Vector3(0, 1.9, 0.28)))
			body.add_child(Gfx.actor(Gfx.box(Vector3(0.06, 0.25, 0.4)), trim, Vector3(0, 2.45, 0)))   # plume
		"caverns":   # delver block figure (only used if the hero model files are missing)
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
		_:   # battlemage: dark robe, hood, staff with a burning tip
			var robe_mesh := Gfx.cone(0.6, 1.6)
			robe_mesh.top_radius = 0.3
			body.add_child(Gfx.actor(robe_mesh, main_col, Vector3(0, 0.8, 0)))
			body.add_child(Gfx.actor(Gfx.cyl(0.36, 0.12), trim, Vector3(0, 1.1, 0)))
			body.add_child(Gfx.actor(Gfx.sphere(0.36), main_col, Vector3(0, 1.55, 0)))
			body.add_child(Gfx.actor(Gfx.sphere(0.27), skin, Vector3(0, 1.85, 0.05)))
			body.add_child(Gfx.actor(Gfx.cone(0.36, 0.7), main_col, Vector3(0, 2.15, -0.05)))   # hood
			body.add_child(Gfx.actor(Gfx.sphere(0.05), glow, Vector3(-0.1, 1.9, 0.29), true))
			body.add_child(Gfx.actor(Gfx.sphere(0.05), glow, Vector3(0.1, 1.9, 0.29), true))
			var staff := Gfx.actor(Gfx.cyl(0.05, 2.4), Color(0.25, 0.15, 0.1), Vector3(0.55, 1.2, 0.1))
			staff.rotation.z = -0.1
			body.add_child(staff)
			body.add_child(Gfx.actor(Gfx.sphere(0.16), glow, Vector3(0.67, 2.45, 0.1), true))
			var ember := OmniLight3D.new()
			ember.light_color = glow
			ember.light_energy = 1.2
			ember.omni_range = 5.0
			ember.position = Vector3(0.67, 2.45, 0.1)
			body.add_child(ember)

## Cyan rim around the hero's model (Settings > Outline strength), plus a faint see-through
## silhouette wherever scenery hides the hero (shaders/xray.gdshader). The silhouette stays on
## even with outlines off, so you never lose yourself behind a mushroom.
static var _xray: ShaderMaterial
static func xray_mat() -> ShaderMaterial:
	if _xray == null:
		_xray = ShaderMaterial.new()
		_xray.shader = load("res://shaders/xray.gdshader")
		_xray.render_priority = 10   # after the decor it shows through
	_xray.set_shader_parameter("color", Settings.get_value("outline_hero"))
	return _xray

func apply_outline(on: bool) -> void:
	var mat: Material = xray_mat()
	if on:
		mat = Enemy.outline_mat(false, true)   # stencil mask -> outline -> (this) silhouette
		mat.next_pass.next_pass = xray_mat()
	for c in body.find_children("*", "MeshInstance3D", true, false):
		c.material_overlay = mat

# ---------------- Animation (hero_model.gd) ----------------
var _air_t := 0.0
func _update_anim(delta: float, moving: bool) -> void:
	if model == null:
		return
	_air_t = 0.0 if is_on_floor() else _air_t + delta
	if is_dead:
		model.set_state("dead")
	elif sliding:
		model.set_state("slide")
	elif _air_t > 0.12:
		model.set_state("jump")
	elif moving:
		model.set_state("run")
	else:
		model.set_state("idle")

func add_trauma(amount: float) -> void:
	trauma = minf(1.0, trauma + amount)
	if net_puppet and Net.is_host() and net_peer > 1:   # their camera shakes
		Net.event_to(net_peer, "shake", [amount], false)

func _unhandled_input(event: InputEvent) -> void:
	if is_local and event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var sens := 0.003 * Settings.mouse_sens   # Settings > Mouse sensitivity (1x = 0.003 rad per pixel)
		yaw -= event.relative.x * sens
		pitch = clampf(pitch - event.relative.y * sens * (-1.0 if Settings.invert_y else 1.0), -1.3, 0.1)

func _physics_process(delta: float) -> void:
	invuln -= delta
	slide_cd -= delta
	_update_stamina(delta)
	rush_time = maxf(0.0, rush_time - delta)
	if not spore_buffs.is_empty():
		for id in spore_buffs.keys():
			spore_buffs[id] -= delta
			if spore_buffs[id] <= 0.0:
				spore_buffs.erase(id)
	if is_local:
		_read_local_input(delta)
	if sim_combat:
		_update_ability(delta)
		if want_ability:
			_use_ability()
	else:
		_net_cosmetic(delta)

	pivot.rotation = Vector3(pitch, yaw, 0.0)
	if is_local:
		_follow_spectate(delta)
		_place_camera(delta)
		_update_night_vision(delta)
		# Camera shake, FOV kick when sliding or rushing
		trauma = maxf(0.0, trauma - delta * 1.4)
		var shake := trauma * trauma * Settings.shake
		cam.h_offset = randf_range(-1.0, 1.0) * shake * 0.5
		cam.v_offset = randf_range(-1.0, 1.0) * shake * 0.5
		_roll = randf_range(-1.0, 1.0) * shake * 0.06
		var fov_target := BASE_FOV + (12.0 if sliding or _dash_t > 0.0 else 0.0) + (6.0 if rush_time > 0.0 else 0.0)
		cam.fov = lerpf(cam.fov, fov_target, 8.0 * delta)
	muzzle.light_energy = maxf(0.0, muzzle.light_energy - delta * 30.0)
	if is_dead:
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

	# Slide: Shift, Ctrl or C. Works while standing still too (slides where the camera faces).
	# (Emily slides like everyone since 2026-12-19; her old Blink, _blink(), is no longer used)
	# Slide and air dash cost stamina (see STAMINA_MAX). Sliding just after a hard landing rolls.
	if want_slide and _fall_pending > 0.0 and is_on_floor():   # a moment late is still a roll
		_land_roll(_fall_pending, 0.0)
		want_slide = false
	if want_slide and not is_on_floor() and air_dash_ready and _spend_stamina(DASH_COST):   # once per jump, even right after a slide
		_air_dash(dir.normalized() if dir.length() > 0.1 else cam_basis * Vector3(0, 0, -1))
	elif want_slide and is_on_floor() and not sliding and slide_cd <= 0.0 and _spend_stamina(DASH_COST):
		sliding = true
		slide_time = SLIDE_LEN
		slide_cd = (SLIDE_LEN + 0.3) * slide_cd_mult
		_sfx("slide", -4.0)
		slide_dir = dir.normalized() if dir.length() > 0.1 else cam_basis * Vector3(0, 0, -1)

	var target := dir * speed * omen_speed
	if hero_id == "bulwark" and ability_time > 0.0:   # shield wall: braced, 60% speed
		target *= 0.6
	if spore_buffs.has("haste"):   # Quickening spores
		target *= 1.35
	var icy := on_ice()
	if sliding:
		slide_time -= delta * (0.45 if icy else 1.0)   # slides last about twice as long on ice
		target = slide_dir * speed * omen_speed * (1.0 + 1.2 * (slide_time / SLIDE_LEN))
		if slide_time <= 0.0:
			sliding = false

	# Visuals: face where you move, crouch and lean while sliding
	var face := slide_dir if sliding else dir
	_aim_t -= delta
	if _aim_t > 0.0 and not sliding and weapon != "orbs":   # turn to face what you're hitting
		body.rotation.y = lerp_angle(body.rotation.y, _aim_yaw, 16.0 * delta)
	elif face.length() > 0.1:
		body.rotation.y = lerp_angle(body.rotation.y, atan2(face.x, face.z), 12.0 * delta)
	if model == null:   # the block figure squashes to slide; real models play a slide clip
		body.scale.y = lerpf(body.scale.y, 0.55 if sliding else 1.0, 12.0 * delta)
		body.rotation.x = lerpf(body.rotation.x, 0.7 if sliding else 0.0, 12.0 * delta)

	# Less air control than ground control, so slide-jumps keep their speed
	var accel := (ICE_ACCEL if icy else 80.0) if is_on_floor() else 25.0
	velocity.x = move_toward(velocity.x, target.x, accel * delta)
	velocity.z = move_toward(velocity.z, target.z, accel * delta)
	if _dash_t > 0.0:   # air dash: a straight burst that hangs in the air for a moment
		_dash_t -= delta
		var ds := speed * omen_speed * (AIR_DASH_SPEED if _dash_t > 0.0 else 1.0)   # back to run speed when it ends
		velocity.x = _dash_dir.x * ds
		velocity.z = _dash_dir.z * ds

	if is_on_floor():
		jumps_left = max_jumps
		air_dash_ready = true
		_dash_t = 0.0
		velocity.y = 0.0
	elif _dash_t > 0.0:
		velocity.y = maxf(velocity.y - gravity * 0.15 * delta, 0.0)
	else:
		velocity.y -= gravity * delta
	if want_jump and jumps_left > 0 and _spend_stamina(JUMP_COST if is_on_floor() else AIR_JUMP_COST):
		if not is_on_floor():   # a jump in mid air breaks the fall: the drop counts from here
			_fall_top = global_position.y
		velocity.y = jump_speed
		jumps_left -= 1
		sliding = false   # jumping out of a slide keeps your momentum
		_sfx("jump", -6.0)
	var was_air := not is_on_floor()
	var was_at := global_position
	move_and_slide()
	_unjam(delta, was_at)
	_fall_check(was_air, delta)
	# last resort: never outside the outer walls, whatever got you there
	var lim := Scenery.ARENA - 0.6
	if absf(global_position.x) > lim or absf(global_position.z) > lim:
		global_position.x = clampf(global_position.x, -lim, lim)
		global_position.z = clampf(global_position.z, -lim, lim)
	if global_position.y < -9.0:   # fell through something: put back on the floor (the tunnels go down to -5)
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
	if sliding:
		return "slide"
	if _air_t > 0.12:
		return "jump"
	return "run" if Vector2(velocity.x, velocity.z).length() > 0.8 else "idle"

## Another player's hero: glide to the reported spot, face and pose as reported
func _net_follow(delta: float) -> void:
	var k := 1.0 - exp(-14.0 * delta)
	if global_position.distance_to(net_pos) > 8.0:
		global_position = net_pos   # big jump (blink, teleport): don't slide across the map
	else:
		global_position = global_position.lerp(net_pos, k)
	body.rotation.y = lerp_angle(body.rotation.y, net_body_yaw, k)
	if model != null:
		model.set_state(net_anim)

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
	slide_time = 0.3
	slide_dir = d.normalized()

## Put the hero somewhere (the sanctum throwing everyone out, a new map). A joined player's
## hero is moved on their screen too, since they move it.
func place_at(pos: Vector3) -> void:
	global_position = pos
	net_pos = pos
	velocity = Vector3.ZERO
	_fall_top = pos.y   # (moved while in the air: that wasn't a fall)
	_fall_pending = 0.0
	reset_physics_interpolation()   # (a jump, not a move: no smoothing across it)
	if net_puppet and Net.is_host() and net_peer > 1:
		Net.event_to(net_peer, "warp", [pos])

## Your own hero: fill the input fields from the keyboard, mouse and controller.
## (Mouse look is in _unhandled_input; arrow keys move the camera too.)
func _read_local_input(delta: float) -> void:
	if input_blocked:   # menu open in a co-op game (keys 1-3, Space and so on go to the menu)
		move_input = Vector2.ZERO
		_clear_wants()
		return
	yaw -= Input.get_axis("look_left", "look_right") * LOOK_SPEED * Settings.pad_sens * delta
	pitch = clampf(pitch + Input.get_axis("look_down", "look_up") * LOOK_SPEED * 0.6 * Settings.pad_sens * (-1.0 if Settings.invert_y else 1.0) * delta, -1.3, 0.1)
	move_input = Input.get_vector("left", "right", "fwd", "back")
	want_jump = Input.is_action_just_pressed("jump")
	want_slide = Input.is_action_just_pressed("slide")
	want_ability = Input.is_action_just_pressed("ability")

## The "just pressed" flags only count for one physics frame
func _clear_wants() -> void:
	want_jump = false
	want_slide = false
	want_ability = false

## Sounds: your own hero plays everything; a teammate's personal sounds (getting hurt, picking
## things up, leveling up, jumping) are left out and the rest is played quieter.
const PERSONAL_SOUNDS := ["hurt", "xp", "coin", "levelup", "gift", "jump", "slide", "powerup"]
func _sfx(sound: String, db: float = 0.0, pitch_scale: float = 1.0) -> void:
	if not Net.is_host():
		if is_local:
			Sfx.play(sound, db, pitch_scale)
		elif not sound in PERSONAL_SOUNDS:
			Sfx.play(sound, db - 8.0, pitch_scale)
		return
	# Hosting: the hero's owner hears it all; everyone else only the shared sounds, quieter
	var who := 1 if is_local else (net_peer if net_puppet else 0)   # (0: a test bot, nobody to tell)
	Net.quiet = true
	if is_local:
		Sfx.play(sound, db, pitch_scale)
	elif not sound in PERSONAL_SOUNDS:
		Sfx.play(sound, db - 8.0, pitch_scale)
	Net.quiet = false
	if who > 1:
		Net.event_to(who, "sound", [sound, db, pitch_scale], false)
	if not sound in PERSONAL_SOUNDS:
		Net.event_others(who, "sound", [sound, db - 8.0, pitch_scale], false)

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
	if _spectate != null:   # back to your own view
		spectate(null)
	hp = maxf(1.0, max_hp * frac)
	invuln = 2.0
	velocity = Vector3.ZERO
	stamina = STAMINA_MAX
	_fall_top = global_position.y
	_fall_pending = 0.0
	Fx.shockwave(get_parent(), global_position + Vector3(0, 0.1, 0), 4.0, Color(0.6, 1.0, 0.7))
	_sfx("mega")

# ---- Over the hero, in the world (co-op, 2026-12-20) ----
# A downed hero gets a ring on the floor (how close to stand, filling up as they're revived)
# and a timer over the body, on every screen. While you're spectating, the heroes still
# standing get a name tag with their health.
var _over: Label3D
var _over_text := ""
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
			text = "REVIVING %s\n%.1f / %d s" % [who, minf(revive_progress, need), roundi(need)]
		else:
			text = "%s IS DOWN\nStand here %d s, or E: %d coins" % [who, roundi(need), cost]
	elif tag and not is_dead:
		text = (("%s  (%s)" % [who, hero_name]) if player_name != "" else who) + "\n%d / %d" % [ceili(maxf(hp, 0.0)), roundi(max_hp)]
	elif nametag:
		text = "%s\n%s" % [player_name, hero_name]
	if text != "" and _over == null:
		_over = Label3D.new()
		_over.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_over.no_depth_test = true   # seen through walls: you can always find a downed teammate
		_over.font_size = 34
		_over.outline_size = 10
		_over.pixel_size = 0.008
		_over.render_priority = 10
		_over.outline_render_priority = 9
		_over.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		add_child(_over)
	if _over != null:
		_over.visible = text != ""
		if text != _over_text:
			_over_text = text
			_over.text = text
		_over.position = Vector3(0, 1.5 if down else 2.7, 0)
		_over.modulate = Color(0.6, 1.0, 0.7) if down else (hero.get("color", Color(1.0, 0.96, 0.9)).lightened(0.35) if nametag else Color(1.0, 0.96, 0.9))
		var view := get_viewport().get_camera_3d()
		if _over.visible and view != null:   # grows with distance so it stays readable far off
			_over.pixel_size = (0.0065 if nametag else 0.008) * clampf(view.global_position.distance_to(global_position) / 10.0, 1.0, 3.0)
	if down and _down_ring == null:
		if _ring_shader == null:
			_ring_shader = Shader.new()
			_ring_shader.code = RING_SHADER
		var plane := PlaneMesh.new()
		plane.size = Vector2.ONE * REVIVE_RANGE * 2.0
		var mat := ShaderMaterial.new()
		mat.shader = _ring_shader
		_down_ring = MeshInstance3D.new()
		_down_ring.mesh = plane
		_down_ring.material_override = mat
		_down_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_down_ring.position = Vector3(0, 0.06, 0)
		add_child(_down_ring)
	if _down_ring != null:
		_down_ring.visible = down
		if down:
			var m: ShaderMaterial = _down_ring.material_override
			m.set_shader_parameter("progress", clampf(revive_progress / revive_need(), 0.0, 1.0))
			m.set_shader_parameter("pulse", 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.006))

# ---------------- Everyone in the run ----------------
## Every hero in the run, alive or down (the "player" group)
static func all_heroes(tree: SceneTree) -> Array:
	return tree.get_nodes_in_group("player")

static func living(tree: SceneTree) -> Array:
	return all_heroes(tree).filter(func(p): return not p.is_dead)

## The living hero nearest to pos (null if everyone is down)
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
var _aim_t := 0.0
var _aim_yaw := 0.0

# Keep the camera on the player's side of walls, pillars and the ceiling. Without this it slid
# behind them at the edge of the map and a wall filled the view as a big black slab.
const CAM_DIST := 8.0
var _cam_d := CAM_DIST
var _roll := 0.0   # camera shake tilt

func _process(_delta: float) -> void:
	if is_local and cam != null:
		_update_cam()

## The camera, every rendered frame: from the hero's position as drawn (between physics ticks),
## turned by the current yaw and pitch (the mouse moves them as it moves), pulled in by walls
## (_place_camera works _cam_d out each tick). While spectating it trails the pivot instead.
func _update_cam() -> void:
	var origin: Vector3
	if pivot.top_level:
		origin = pivot.global_position
	else:
		origin = get_global_transform_interpolated() * pivot.position
	var look := Transform3D(Basis.from_euler(Vector3(pitch, yaw, 0.0)), origin)
	cam.global_transform = look * Transform3D(Basis.from_euler(Vector3(0.0, 0.0, _roll)), Vector3(0, 0, _cam_d))
func _place_camera(delta: float) -> void:
	var from := pivot.global_position
	var back := pivot.global_transform.basis.z.normalized()
	var want := CAM_DIST
	# map bounds and ceiling (the outer walls and ceiling are visuals without collision)
	var lim := Scenery.ARENA - 1.5   # clear of the wall ribs too
	for axis in [0, 2]:
		if absf(back[axis]) > 0.001:
			var room := (signf(back[axis]) * lim - from[axis]) / back[axis]
			want = minf(want, maxf(room, 0.8))
	if back.y > 0.001:
		want = minf(want, maxf((Scenery.CEILING_Y - 0.8 - from.y) / back.y, 0.8))
	# pillars, rocks and the sanctum (world collision, layer 1)
	var q := PhysicsRayQueryParameters3D.create(from, from + back * (want + 0.4), 1, [get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		want = maxf(from.distance_to(hit.position) - 0.4, 0.8)
	# pull in fast, ease back out
	_cam_d = want if want < _cam_d else lerpf(_cam_d, want, minf(1.0, delta * 4.0))
	# (the camera itself is placed every frame in _update_cam)

# Fall damage: dropping more than FALL_SAFE metres (say off the upper ring) hurts,
# FALL_DMG per metre past that. A jump on flat ground is about 1.7 m, a double jump 3.4 m.
# The drop counts from the highest point since you last stood on something, or since you last
# broke the fall in mid air: a double jump or an air dash stops the drop and restarts it there.
# (2026-12-20: it used to always count from the very top, so breaking the fall did nothing.)
const FALL_SAFE := 6.0       # (was 4)
const FALL_DMG := 2.0        # per metre past FALL_SAFE (was 3: walking off the 13 m ring costs 14, was 27)
const FALL_MAX_FRAC := 0.4   # one fall never takes more than this share of your max health
# Landing roll: press slide just before (or right as) you land from a drop that would hurt.
const ROLL_WINDOW := 0.4     # pressed up to this long before landing: damage x ROLL_MULT
const ROLL_PERFECT := 0.15   # pressed within this long before landing: no damage at all
const ROLL_LATE := 0.12      # ...or up to this long after landing (no damage either)
const ROLL_MULT := 0.3
const ROLL_LEN := 0.45       # the roll is a short free slide the way you were going
var _fall_top := 0.0
var _roll_age := INF         # seconds since slide was last pressed in the air
var _fall_pending := 0.0     # a hard landing's damage, held ROLL_LATE s in case you roll late
var _fall_pending_t := 0.0
func _fall_check(was_air: bool, delta: float) -> void:
	_roll_age = 0.0 if want_slide and was_air else _roll_age + delta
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
		var drop := _fall_top - global_position.y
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
	slide_time = ROLL_LEN
	slide_cd = maxf(slide_cd, ROLL_LEN + 0.15)
	_sfx("slide", -4.0)
	var perfect := mult <= 0.0
	if is_local:
		Fx.popup(get_parent(), global_position + Vector3(0, 2.4, 0), "PERFECT ROLL" if perfect else "ROLL",
			Color(0.6, 1.0, 0.75) if perfect else Color(0.85, 0.95, 1.0), 28)
	if dmg * mult >= 1.0:
		_fall_hurt(dmg * mult)

## Safety net: wedged between two rocks so tightly that no direction works, jumping included.
## After half a second of pushing, you're set down in the nearest open spot.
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
	if hero_id == "bulwark" and ability_time > 0.0:   # Shield wall: can't be hurt, by a fall either
		return
	invuln = 0.0
	var before := hp
	hurt(dmg)
	Fx.burst(get_parent(), global_position + Vector3(0, 0.2, 0), Color(0.7, 0.65, 0.6), 14, 4.0, 0.08)
	var lost := roundi(before - hp)   # what it really cost: armor counts, and Bulwark's shield can eat all of it
	if lost > 0:
		Fx.popup(get_parent(), global_position + Vector3(0, 2.4, 0), "-%d" % lost, Color(1.0, 0.45, 0.4), 40)

# Stamina (2026-12-20): jumps, the air dash and the slide use some; it comes back quickly after
# a short pause. Generous on purpose: enough for several dashes and jumps back to back, it only
# stops endless spam. Kept by whoever moves the hero (your own screen for your hero, the host
# for test bots); other players' heroes on your screen never spend it.
const STAMINA_MAX := 100.0
const STAMINA_REGEN := 38.0    # per second once it comes back (2026-12-21: was 32, a little more generous)
const STAMINA_DELAY := 0.65    # seconds after spending before it starts coming back (2026-12-21: was 0.8)
const JUMP_COST := 10.0        # jump off the ground (was 8)
const AIR_JUMP_COST := 15.0    # double jump (any jump in mid air; was 12)
const DASH_COST := 22.0        # slide on the ground, or air dash (landing rolls are free; was 16)
var stamina := STAMINA_MAX
var stamina_denied := 0.0      # >0 for a moment after a move was refused (the HUD bar flashes)
var _stamina_wait := 0.0
func _update_stamina(delta: float) -> void:
	stamina_denied = maxf(0.0, stamina_denied - delta)
	if _stamina_wait > 0.0:
		_stamina_wait -= delta
	else:
		stamina = minf(STAMINA_MAX, stamina + STAMINA_REGEN * delta)

## Pay for a move; false (and nothing spent) if there isn't enough
func _spend_stamina(cost: float) -> bool:
	if stamina < cost:
		stamina_denied = 0.4
		return false
	stamina -= cost
	_stamina_wait = STAMINA_DELAY
	return true

## Standing on the upper ledge hits harder (ledge.gd)
func high_ground() -> float:
	if Ledge.current != null and Ledge.current.on_top(global_position):
		return Ledge.HIGH_GROUND_DMG
	return 1.0

## On a frozen pool? Then you barely grip: slow to start, slow to stop.
const ICE_ACCEL := 7.0
func on_ice() -> bool:
	if global_position.y > 1.0 or global_position.y < -0.5:   # (below ground: the tunnels under a pool)
		return false
	for z in Scenery.ice:
		if Vector2(global_position.x - z.x, global_position.z - z.y).length() < z.z:
			return true
	return false

## Enemies in range. With sight on, ones behind a wall, pillar or rock are left out,
## so nothing hits through solid scenery. (Orbs and blades are physical, they skip it.)
func _enemies_in(radius: float, sight: bool = true) -> Array:
	var here := global_position
	var list := get_tree().get_nodes_in_group("enemies").filter(
		func(e): return not e.dead and not e.burrowed and e.global_position.distance_squared_to(here) < (radius + e.hit_r) * (radius + e.hit_r))
	if sight:
		list = list.filter(func(e): return _can_see(e))
	return list

var _sight_ray: PhysicsRayQueryParameters3D
var _sight_frame := -1
func _can_see(e) -> bool:
	if _sight_ray == null:
		_sight_ray = PhysicsRayQueryParameters3D.new()
		_sight_ray.collision_mask = 1
		_sight_ray.exclude = [get_rid()]
	var f := Engine.get_physics_frames()
	if f != _sight_frame:
		_sight_frame = f
		var ex: Array[RID] = hero_rids(get_tree()).duplicate()   # teammates don't block your shots
		if Sanctum.current != null and is_instance_valid(Sanctum.current) and Sanctum.current.gate_body != null:
			ex.append(Sanctum.current.gate_body.get_rid())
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
	var here := global_position
	list.sort_custom(func(a, b): return a.global_position.distance_squared_to(here) < b.global_position.distance_squared_to(here))
	return list

# Air dash (2026-12-18): Shift / Ctrl / C in mid air. One per jump (it comes back when you
# land), even straight out of a slide. Every hero, Emily too.
const AIR_DASH_TIME := 0.2    # seconds of burst
const AIR_DASH_SPEED := 2.6   # times your run speed (about 6 m in all at speed 8)
var air_dash_ready := true
var _dash_t := 0.0
var _dash_dir := Vector3.ZERO
func _air_dash(d: Vector3) -> void:
	air_dash_ready = false
	_dash_t = AIR_DASH_TIME
	_fall_top = global_position.y   # the dash stops the fall: the drop counts from here
	_dash_dir = Vector3(d.x, 0.0, d.z).normalized()
	slide_cd = (SLIDE_LEN + 0.3) * slide_cd_mult
	velocity.y = maxf(velocity.y, 1.0)
	sliding = false
	_sfx("slide", -3.0, 1.35)
	Fx.burst(get_parent(), global_position + Vector3(0, 1.0, 0), Color(0.75, 0.9, 1.0), 10, 3.5, 0.08)
	add_trauma(0.12)
	if model == null:
		body.rotation.x = 0.5   # lean into it (models keep their jump pose)

func _hit(e, amount: float) -> void:
	var crit := randf() < crit_chance
	e.last_hit_by = self
	e.take_damage(amount * dmg_mult * high_ground() * hit_scale(e) * (crit_mult if crit else 1.0), crit)
	after_hit(e)

## Damage multiplier from upgrades that depend on the target (shots ask too, projectile.gd)
func hit_scale(e) -> float:
	var m := 1.0
	if execute_bonus > 0.0 and e.hp < e.max_hp * 0.3:
		m *= 1.0 + execute_bonus
	if boss_dmg != 1.0 and e.is_boss():
		m *= boss_dmg
	if spore_buffs.has("might"):   # Mighty spores
		m *= 2.0
	m *= omen_dmg   # omens (main.gd OMENS)
	if rush_time > 0.0 and rush_dmg > 0.0:   # rush vial (later rounds hit harder)
		m *= 1.0 + rush_dmg
	return m

# ---- Rush vial / potion scaling (2026-12-20): stay worth it late in a run ----
const RUSH_BASE_TIME := 8.0          # seconds at round 0...
const RUSH_TIME_PER_ROUND := 0.4     # ...plus this per round...
const RUSH_MAX_TIME := 20.0          # ...up to this
const RUSH_DMG_PER_ROUND := 0.03     # +3% damage per round while it lasts...
const RUSH_MAX_DMG := 0.9            # ...up to +90%
const POTION_HEAL := 30.0            # dropped potion: this...
const POTION_MAX_HP_FRAC := 0.1      # ...plus 10% of max health

static func rush_secs(round_n: int) -> float:
	return minf(RUSH_MAX_TIME, RUSH_BASE_TIME + RUSH_TIME_PER_ROUND * round_n)

static func rush_bonus(round_n: int) -> float:
	return minf(RUSH_MAX_DMG, RUSH_DMG_PER_ROUND * round_n)

## The altar card's text for the rush vial
static func rush_desc(round_n: int) -> String:
	var b := roundi(rush_bonus(round_n) * 100.0)
	return "Fire much faster for %d seconds" % int(rush_secs(round_n)) + ("\nand deal +%d%% damage" % b if b > 0 else "")

## Rush vial (drop or altar): fire much faster, longer and harder the later the round
func start_rush(round_n: int) -> void:
	rush_time = maxf(rush_time, rush_secs(round_n))
	rush_dmg = rush_bonus(round_n)

# ---- Night vision (Gloweye spores, SporePouch.BUFFS "nightsight") ----
# Only your own screen: your camera's exposure goes up and a soft light follows your hero,
# both scaled by how dark it is (scenery.daylight), fading in and out.
const NIGHTSIGHT_EXPOSURE := 1.2     # camera exposure x(1 + this) at full night
const NIGHTSIGHT_DAY_FRAC := 0.2     # how much of it still applies in full daylight
const NIGHTSIGHT_LIGHT := 1.6        # energy of the light round your hero at full night
const NIGHTSIGHT_RANGE := 20.0       # its reach (m)
const NIGHTSIGHT_FADE := 1.5         # seconds to fade in or out
var _nv := 0.0
var _nv_light: OmniLight3D
var _nv_attr: CameraAttributesPractical

func _update_night_vision(delta: float) -> void:
	var want := 1.0 if spore_buff("nightsight") > 0.0 and not is_dead else 0.0
	_nv = move_toward(_nv, want, delta / NIGHTSIGHT_FADE)
	if _nv <= 0.0 and _nv_attr == null:
		return
	var dark := 1.0
	var sc = get_parent().get("scenery") if get_parent() != null else null
	if sc != null and sc.get("daylight") != null and float(sc.daylight) >= 0.0:
		dark = lerpf(NIGHTSIGHT_DAY_FRAC, 1.0, 1.0 - clampf(float(sc.daylight), 0.0, 1.0))
	var k := _nv * dark
	if _nv_attr == null:
		_nv_attr = CameraAttributesPractical.new()
		cam.attributes = _nv_attr
		_nv_light = OmniLight3D.new()
		_nv_light.light_color = Color(0.8, 1.0, 0.85)
		_nv_light.omni_range = NIGHTSIGHT_RANGE
		_nv_light.omni_attenuation = 0.6
		_nv_light.shadow_enabled = false
		_nv_light.position = Vector3(0, 2.5, 0)
		add_child(_nv_light)
	_nv_attr.exposure_multiplier = 1.0 + NIGHTSIGHT_EXPOSURE * k
	_nv_light.light_energy = NIGHTSIGHT_LIGHT * k
	_nv_light.visible = k > 0.001

func spore_buff(id: String) -> float:
	return spore_buffs.get(id, 0.0)

## A second pouch of the same kind adds its time (up to a minute)
func add_spore_buff(id: String, secs: float) -> void:
	spore_buffs[id] = minf(60.0, spore_buff(id) + secs)

## On-hit upgrades: lifesteal, chill
func after_hit(e) -> void:
	if lifesteal_chance > 0.0 and randf() < lifesteal_chance:
		hp = minf(max_hp, hp + 2.0)
	if chill_chance > 0.0 and is_instance_valid(e) and not e.dead and randf() < chill_chance:
		e.chill(1.5)

func _period() -> float:
	var p := fire_delay * (0.4 if rush_time > 0.0 else 1.0)
	if hero_id == "reaper" and ability_time > 0.0:
		p *= 0.7
	if _frenzy_t > 0.0:
		p *= 0.8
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
	var first = list[0]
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
		model.attack(_period())
	net_attacks += 1
	muzzle.light_energy = 2.5
	fire_cd = _period()

## Melee heroes get bigger swings from "+1 shot" upgrades instead of more projectiles
func _area() -> float:
	return 1.0 + 0.12 * (projectiles - 1)

## Bloom and Starfall: grow with half of your damage upgrades
func _half_growth() -> float:
	return 1.0 + 0.5 * maxf(0.0, damage / float(hero["damage"]) - 1.0)

func _shoot(list: Array) -> void:
	var origin := global_position + Vector3(0, 1.4, 0)
	var knives := weapon == "knives"
	var count := projectiles * (3 if knives else 1)
	for i in count:
		var t = list[(i / (3 if knives else 1)) % list.size()]
		var pr := Projectile.new()
		pr.shooter = self
		pr.pierce = 1 + pierce_bonus   # (arrows go through one enemy from the start)
		pr.damage = damage * dmg_mult * high_ground()
		pr.crit_chance = crit_chance
		pr.crit_mult = crit_mult
		pr.look = "knife" if knives else "arrow"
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
	_sfx("shoot", -8.0, 1.25 if knives else 1.0)

func _cleave(yaw_dir: float, radius: float, arc: float, amount: float) -> void:
	var fwd := Vector3(sin(yaw_dir), 0, cos(yaw_dir))
	for e in _enemies_in(radius):
		var to: Vector3 = e.global_position - global_position
		to.y = 0.0
		if to.length() < 0.8 or fwd.angle_to(to) < arc * 0.5:
			_hit(e, amount)
	Fx.slash(get_parent(), global_position + Vector3(0, 1.0, 0), yaw_dir, radius, arc, hero["color"])
	_sfx("slide", -6.0, 1.6)

func _slam(radius: float, amount: float) -> void:
	for e in _enemies_in(radius):
		_hit(e, amount)
		if is_instance_valid(e) and not e.dead:
			var push: Vector3 = e.global_position - global_position
			push.y = 0.0
			e.move_and_collide(push.normalized() * 1.2)   # stops at walls instead of shoving through
	Fx.shockwave(get_parent(), global_position + Vector3(0, 0.1, 0), radius, hero["color"])
	add_trauma(0.12)
	_sfx("hit", -2.0, 0.6)

func _spin(radius: float, amount: float) -> void:
	for e in _enemies_in(radius):
		_hit(e, amount)
	Fx.slash(get_parent(), global_position + Vector3(0, 1.0, 0), _aim_yaw, radius, TAU, hero["color"])
	_sfx("slide", -6.0, 1.3)

# ---------------- Emily, the Starweaver ----------------
# Basic attack: homing star bolts (every 4th bursts into 3 little stars on impact).
# Spells: Starfall (Q / Y), Moon ward (casts itself every WARD_EVERY s). She slides like everyone.
# Damage is in line with the others: about 1.1 single-target damage per second from bolts,
# Starfall 7 x 3 in small blasts every 11 s, the ward does no damage (control only).
const WARD_EVERY := 9.0
const WARD_RADIUS := 6.0
const BLINK_DIST := 7.0
const BLINK_CD := 1.1
const STARFALL_RANGE := 16.0
const STAR_BLAST := 2.6
const STAR_DMG := 3.0
var _ward_t := 0.0
var _bolt_n := 0
var _familiar: Node3D
var _sparkles: CPUParticles3D

func _emily_color() -> Color:
	return hero.get("color", Color(1.0, 0.62, 0.92))

func _cast_stars(list: Array) -> void:
	var origin := global_position + Vector3(0, 1.5, 0) + Basis(Vector3.UP, _aim_yaw) * Vector3(0.35, 0, 0.3)
	for i in projectiles:
		var t = list[i % list.size()]
		var pr := Projectile.new()
		pr.shooter = self
		pr.pierce = pierce_bonus
		pr.look = "star"
		pr.speed = 19.0
		pr.damage = damage * dmg_mult * high_ground()
		pr.crit_chance = crit_chance
		pr.crit_mult = crit_mult
		pr.homing = t
		pr.turn = 6.0
		pr.life = attack_range / pr.speed + 0.6
		# leaves the wand at an angle and curves in: looks like a spell, not a bullet
		var to: Vector3 = ((t.global_position + Vector3(0, t.center_y, 0)) - origin).normalized()
		var side := 0.55 * (1.0 if (_bolt_n + i) % 2 == 0 else -1.0)
		pr.dir = (to + to.cross(Vector3.UP) * side + Vector3(0, 0.35, 0)).normalized()
		_bolt_n += 1
		if _bolt_n % 4 == 0:   # every 4th bolt: a burst of 3 little stars where it lands
			pr.on_hit = _star_split.bind(pr.damage * 0.5)
		get_parent().add_child(pr)
		pr.global_position = origin
	Fx.burst(get_parent(), origin, _emily_color(), 5, 2.5, 0.05)
	_sfx("shoot", -10.0, 1.6)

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
	_sfx("mega", -6.0, 1.4)
	for k in 7:
		var off := Vector3(randf_range(-3.0, 3.0), 0, randf_range(-3.0, 3.0)) if k > 0 else Vector3.ZERO
		get_tree().create_timer(0.12 + k * 0.14, false).timeout.connect(_drop_star.bind(center + off))

func _drop_star(at: Vector3) -> void:
	if not is_inside_tree():
		return
	var col := _emily_color()
	var star := Node3D.new()
	get_parent().add_child(star)
	var core := Gfx.part(Gfx.shared_sphere(0.35), col.lightened(0.5), Vector3.ZERO, true)
	star.add_child(core)
	var streak := Gfx.part(Gfx.shared_box(Vector3(0.18, 0.18, 3.2)), col, Vector3(0, 0, 1.6), true)
	star.add_child(streak)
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
			_hit(e, STAR_DMG * _half_growth() * high_ground())
	Fx.shockwave(get_parent(), at + Vector3(0, 0.1, 0), STAR_BLAST, _emily_color())
	Fx.burst(get_parent(), at + Vector3(0, 0.4, 0), Color(1.0, 0.9, 0.6), 16, 6.0, 0.08)
	add_trauma(0.12)
	_sfx("hit", -4.0, 0.7)

# Moon ward: every few seconds a ring of pale light rolls out, slowing and shoving back
# everything nearby. It gives her room to breathe; it does no damage.
func _emily_tick(delta: float) -> void:
	_ward_t -= delta
	if _ward_t <= 0.0:
		_ward_t = WARD_EVERY * ability_cd_mult
		for e in _enemies_in(WARD_RADIUS, false):
			e.chill(2.5)
			if not e.is_boss():
				var push: Vector3 = e.global_position - global_position
				push.y = 0.0
				e.move_and_collide(push.normalized() * 2.0)
		Fx.shockwave(get_parent(), global_position + Vector3(0, 0.15, 0), WARD_RADIUS, Color(0.75, 0.85, 1.0))
		Fx.burst(get_parent(), global_position + Vector3(0, 1.2, 0), Color(0.8, 0.9, 1.0), 18, 5.0, 0.06)
		_sfx("powerup", -10.0, 1.6)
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
	var sm := SphereMesh.new()
	sm.radius = 0.035
	sm.height = 0.07
	sm.radial_segments = 4
	sm.rings = 2
	_sparkles.mesh = sm
	_sparkles.material_override = Gfx.material(_emily_color().lightened(0.4), true)
	add_child(_sparkles)

# Blink: a short teleport (stops short of walls), can't be hit for a moment. Not used since
# 2026-12-19 (Emily slides like the others now); kept in case it comes back as an upgrade.
# (It used to test one ray at hip height, so it could land you half inside a low rock, a
# crate or a hill and leave you stuck. Now the whole body is swept along the path, lifted
# BLINK_LIFT so gentle slopes and pebbles don't stop it; you drop the last bit after.)
const BLINK_LIFT := 0.4
var _blink_shape: CapsuleShape3D
func _blink(d: Vector3) -> void:
	slide_cd = BLINK_CD * slide_cd_mult
	var from := global_position + Vector3(0, 1.0, 0)
	if _blink_shape == null:
		_blink_shape = CapsuleShape3D.new()
		_blink_shape.radius = 0.45
		_blink_shape.height = 1.8
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _blink_shape
	q.transform = Transform3D(Basis(), global_position + Vector3(0, 0.9 + BLINK_LIFT, 0))
	q.motion = d * BLINK_DIST
	q.collision_mask = 1
	q.exclude = [get_rid()]
	var space := get_world_3d().direct_space_state
	var lift := BLINK_LIFT
	var dist := -1.0
	for l in [BLINK_LIFT, 0.05]:   # no room to lift (something overhead): try from where we stand
		q.transform = Transform3D(Basis(), global_position + Vector3(0, 0.9 + l, 0))
		if space.intersect_shape(q, 1).is_empty():
			lift = l
			dist = maxf(0.0, BLINK_DIST * space.cast_motion(q)[0] - 0.05)
			break
	if dist < 0.0:   # already touching something: the old hip-height ray
		lift = 0.0
		var ray := PhysicsRayQueryParameters3D.create(from, from + d * BLINK_DIST, 1, [get_rid()])
		var hit := space.intersect_ray(ray)
		dist = BLINK_DIST if hit.is_empty() else maxf(0.0, from.distance_to(hit["position"]) - 0.8)
	Fx.burst(get_parent(), from, _emily_color(), 16, 4.0, 0.07)
	global_position += d * dist + Vector3(0, lift, 0)
	velocity.x = d.x * speed
	velocity.z = d.z * speed
	invuln = maxf(invuln, 0.35)
	Fx.burst(get_parent(), global_position + Vector3(0, 1.0, 0), Color(1.0, 0.9, 0.7), 20, 5.0, 0.07)
	_sfx("jump", -4.0, 1.8)

# Spore Witch: orbs that circle the hero and hurt what they touch
func _build_orbs() -> void:
	_orbs = Node3D.new()
	_orbs.position.y = 1.1
	add_child(_orbs)

func _update_orbs(delta: float) -> void:
	_clock += delta
	var want := 2 + projectiles + blades
	while _orbs.get_child_count() < want:
		var o := Gfx.part(Gfx.shared_sphere(0.28), hero["color"], Vector3.ZERO, true)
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

## Chain spark (milestone): lightning jumps from the target to up to 3 more nearby enemies
func _chain_spark(from_e) -> void:
	if not is_instance_valid(from_e):
		return
	var at: Vector3 = from_e.global_position + Vector3(0, from_e.center_y, 0)
	var targets := get_tree().get_nodes_in_group("enemies").filter(
		func(e): return e != from_e and not e.dead and e.global_position.distance_to(at) < 8.0)
	targets.sort_custom(func(a, b): return a.global_position.distance_squared_to(at) < b.global_position.distance_squared_to(at))
	var prev := at
	for i in mini(3, targets.size()):
		var e = targets[i]
		var to: Vector3 = e.global_position + Vector3(0, e.center_y, 0)
		Fx.beam(get_parent(), prev, to, Color(0.6, 0.85, 1.0))
		_hit(e, damage)
		prev = to
	if not targets.is_empty():
		_sfx("hit", -6.0, 1.8)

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
	if model != null:
		model.ability()
	_sfx("powerup", -2.0, 1.2)
	match hero_id:
		"delver":   # Volley: a ring of arrows
			var origin := global_position + Vector3(0, 1.4, 0)
			for i in 16:
				var a := i * TAU / 16.0
				var pr := Projectile.new()
				pr.shooter = self
				pr.damage = damage * 1.5 * dmg_mult * high_ground()
				pr.crit_chance = crit_chance
				pr.crit_mult = crit_mult
				pr.look = "arrow"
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
			ability_time = 3.0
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
			_sfx("hit", -8.0, 0.8)
	if blades > 0 and weapon != "orbs":
		_update_blades(delta)

# Orbiting blades for heroes without orbs: they circle at 2.6 m and cut what they touch
func _update_blades(delta: float) -> void:
	if _blades == null:
		_blades = Node3D.new()
		_blades.position.y = 1.0
		add_child(_blades)
	while _blades.get_child_count() < blades:
		var b := Gfx.part(Gfx.box(Vector3(0.12, 0.08, 0.7)), Color(0.85, 0.9, 1.0), Vector3.ZERO, true)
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
				_hit(e, damage * 0.8)

func _update_ability(delta: float) -> void:
	_update_perks(delta)
	ability_cd = maxf(0.0, ability_cd - delta)
	shield_cd = maxf(0.0, shield_cd - delta)
	if regen > 0.0 and not is_dead:
		hp = minf(max_hp, hp + regen * delta)
	if second_wind and not is_dead and hp < max_hp * 0.3:
		hp = minf(max_hp, hp + 3.0 * delta)
	_frenzy_t = maxf(0.0, _frenzy_t - delta)
	if aura_dmg > 0.0 and not is_dead:
		_aura_t -= delta
		if _aura_t <= 0.0:
			_aura_t = 0.6
			var near := _enemies_in(3.5, false)
			for e in near:
				_hit(e, damage * aura_dmg)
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
func on_kill(pos: Vector3 = Vector3.INF) -> void:
	if is_dead:
		return
	if heal_per_kill > 0.0:
		hp = minf(max_hp, hp + heal_per_kill)
	if frenzy > 0.0:
		_frenzy_t = frenzy
	if coin_luck > 0.0:
		var bonus := floori(coin_luck) + (1 if randf() < fmod(coin_luck, 1.0) else 0)   # (past 100%: one for sure, a chance of a second)
		if bonus > 0:
			coins += bonus
			_sfx("coin", -8.0, 1.3)
	# Death blossom: the body bursts and hurts what's near it (bursts don't set off more bursts)
	if blossom and pos != Vector3.INF and not _blossoming:
		_blossoming = true
		for e in get_tree().get_nodes_in_group("enemies"):
			if not e.dead and e.global_position.distance_to(pos) < 3.5 + e.hit_r:
				_hit(e, damage * 1.5)
		Fx.shockwave(get_parent(), pos + Vector3(0, 0.1, 0), 3.5, Color(0.9, 0.5, 1.0))
		_blossoming = false

func hurt(amount: float, from = null) -> void:
	if is_dead or invuln > 0.0:
		return
	if thorns > 0.0 and from != null and is_instance_valid(from) and not from.dead:
		from.last_hit_by = self
		from.take_damage(damage * thorns)
	if flat_armor > 0.0:
		amount = maxf(amount / 3.0, amount - flat_armor)
	if shield_every > 0.0 and shield_cd <= 0.0:   # Bulwark's shield eats the hit
		shield_cd = shield_every
		invuln = 0.25
		Fx.burst(get_parent(), global_position + Vector3(0, 1.2, 0), Color(0.5, 0.7, 1.0), 12, 4.0)
		_sfx("hit", -2.0, 0.5)
		return
	invuln = 0.25
	hp -= amount * dmg_taken
	add_trauma(0.45)
	damaged.emit()
	if hp > 0.0:
		_sfx("hurt")
	if hp <= 0.0 and revives > 0:   # Second heart
		revives -= 1
		hp = max_hp * 0.4
		invuln = 2.0
		Fx.shockwave(get_parent(), global_position + Vector3(0, 0.1, 0), 5.0, Color(1.0, 0.45, 0.5))
		_sfx("mega")
		return
	if hp <= 0.0:
		hp = 0.0   # (a downed teammate's health bar stays on screen in co-op)
		is_dead = true
		died.emit()

func add_xp(amount: float) -> void:
	xp += amount
	while xp >= xp_needed:
		xp -= xp_needed
		level += 1
		xp_needed = floorf(xp_needed * 1.35 + 3.0)
		_sfx("levelup")
		leveled_up.emit()

func collect(kind: String) -> void:
	match kind:
		"xp":
			_sfx("xp", -10.0)
			add_xp(xp_mult)
		"coin":
			_sfx("coin", -4.0)
			coins += coin_mult
		"potion":
			_sfx("powerup")
			hp = minf(max_hp, hp + POTION_HEAL + POTION_MAX_HP_FRAC * max_hp)
		"rush":
			_sfx("powerup")
			start_rush(int(get_parent().get("round_num")) if get_parent() != null and get_parent().get("round_num") != null else 0)
		"glowcap":   # night drop: Gloweye spores (night vision)
			_sfx("powerup")
			add_spore_buff("nightsight", SporePouch.NIGHTSIGHT_TIME)
		"chest":
			_sfx("gift")   # sound file names are unchanged
			hp = max_hp
			coins += 10
			bonus_picked.emit("chest")
		"relic":
			_sfx("mega")
			hp = max_hp
			bonus_picked.emit("relic")
