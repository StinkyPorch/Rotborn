extends Node
## Extra features (2026-12-22): these started as prototypes and are now part of the game, all ON.
## The testing panel (F1 > Extra features) switches them; a debug launch can pick just some:
##   -- --proto=look1,heart   (only those)      -- --proto=none   (all off, the old look)
##
##   look1..look3  three other ways to light the maps
##   heart         Rot Hearts: hold a circle somewhere on the map during a round, or the horde speeds up
##   shrine        Cursed shrine between rounds: stand in it to make the next round nastier, for a relic
##   evolve        Evolutions: two certain upgrades together unlock a new power
##   intro         Boss entrance: letterbox, the camera turns to the boss, its name
##   lastkill      The last kill of a round plays in slow motion
##
## Online the host runs all of it and tells joined players what to show ("extra" events,
## on_net below). The slow motion and the boss camera are for playing alone only.
## Loaded by path from main.gd (no class_name, like dev_tools.gd).

const IDS := ["heart", "shrine", "evolve", "intro", "lastkill"]
const LOOKS := ["Current look", "1  Deep glow", "2  Storybook", "3  Ink and ember"]

var main: Node

# kept across restarts, like the test run setup
static func on(id: String) -> bool:
	return bool((Engine.get_meta("protos", {}) as Dictionary).get(id, true))

static func set_on(id: String, v: bool) -> void:
	var d: Dictionary = Engine.get_meta("protos", {})
	d[id] = v
	Engine.set_meta("protos", d)

static func look() -> int:
	return int((Engine.get_meta("protos", {}) as Dictionary).get("look", 1))

static func set_look(i: int) -> void:
	var d: Dictionary = Engine.get_meta("protos", {})
	d["look"] = clampi(i, 0, LOOKS.size() - 1)
	Engine.set_meta("protos", d)

func _ready() -> void:
	process_priority = 100   # after scenery and weather have set the light for this frame
	if not OS.is_debug_build() or Engine.has_meta("protos"):
		return
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--proto="):
			set_look(0)   # (naming some switches the rest off)
			for id in IDS:
				set_on(id, false)
			for id in a.trim_prefix("--proto=").split(","):
				if id.begins_with("look"):
					set_look(id.trim_prefix("look").to_int())
				elif id in IDS:
					set_on(id, true)

func _exit_tree() -> void:
	if _slow:
		Engine.time_scale = 1.0

## Host: show something on the joined players' screens
func _tell(what: String, args: Array, reliable := true) -> void:
	if Net.is_host():
		Net.event_all("extra", [what, args], reliable)

func _shake_all(amount: float) -> void:
	for p in main.players:
		if is_instance_valid(p):
			p.add_trauma(amount)

## Joined: the host says what is on the map and how far along it is
func on_net(what: String, a: Array) -> void:
	match what:
		"heart":
			_clear_heart()
			_build_heart(a[0])
			_heart_t = a[1]
		"heart_t":
			_heart_t = a[0]
			_heart_held = a[1]
		"heart_end":
			_clear_heart()
		"shrine":
			_drop_shrine()
			_build_shrine(a[0])
		"shrine_t":
			_shrine_t = a[0]
		"shrine_end":
			_drop_shrine()
		"evo":   # your upgrades so far, and what they turned into
			set_state(main.player, a[0])

## Host: someone just came in: what is standing on the map now
func catch_up(id: int) -> void:
	if _heart != null:
		Net.event_to(id, "extra", ["heart", [_heart.global_position, _heart_t]])
	if _shrine != null:
		Net.event_to(id, "extra", ["shrine", [_shrine.global_position]])
	for p in main.players:
		if is_instance_valid(p) and p.net_peer == id:
			Net.event_to(id, "extra", ["evo", [state(p)]])

var _tell_t := 0.0

var _was_active := false
var _boss_seen: Node = null
func _process(delta: float) -> void:
	if main == null or main.player == null or main.scenery == null:
		return
	_tick_look()
	if main.boss != null and is_instance_valid(main.boss) and main.boss != _boss_seen:
		_boss_seen = main.boss
		if on("intro") and main.round_active and not main.game_over:
			_intro(main.boss)
	if Net.is_client():
		_show_heart(delta)
		_show_shrine()
		return
	if main.game_over:
		return
	_tell_t -= delta
	if _tell_t <= 0.0:   # a few times a second: how full the circles are
		_tell_t = 0.15
		if _heart != null:
			_tell("heart_t", [_heart_t, _heart_held], false)
		if _shrine != null:
			_tell("shrine_t", [_shrine_t], false)
	var active: bool = main.round_active
	if active and not _was_active:
		_round_started()
	elif _was_active and not active:
		_round_cleared()
	_was_active = active
	if on("heart"):
		_tick_heart(delta)
	if on("shrine"):
		_tick_shrine(delta)
	if on("evolve"):
		_tick_evolved(delta)

# ---------------- Looks ----------------
# Numbers multiply what the map asks for, so day, night, weather and all three maps still work.
#   fog: distance fog, vol: the hazy light shafts, amb / key: soft and direct light,
#   shade / lift: colours pushed into the dark and light parts of the picture (per map)
const LOOK := [
	{},
	{"fog": 0.55, "vol": 0.3, "amb": 0.62, "key": 1.1, "glow": 1.5, "sat": 1.22, "con": 1.12, "exp": 1.05, "lights": 1.6},
	{"fog": 0.4, "vol": 0.35, "amb": 1.35, "key": 1.5, "glow": 0.9, "sat": 1.28, "con": 1.04, "exp": 1.08, "lights": 1.1},
	{"fog": 1.0, "vol": 0.55, "amb": 0.8, "key": 1.7, "glow": 1.2, "sat": 1.1, "con": 1.26, "exp": 1.12, "lights": 1.35},
]
# fog colour for each map and look (null = the map's own)
const LOOK_FOG := {
	"caverns": [null, Color(0.03, 0.09, 0.13), Color(0.16, 0.2, 0.2), Color(0.09, 0.04, 0.13)],
	"crypt": [null, Color(0.03, 0.05, 0.05), Color(0.16, 0.14, 0.1), Color(0.03, 0.04, 0.07)],
	"forge": [null, Color(0.1, 0.02, 0.01), Color(0.2, 0.07, 0.03), Color(0.07, 0.02, 0.06)],
}
const LOOK_HAZE := {   # tint of the light shafts
	"caverns": [null, Color(0.55, 0.86, 0.95), Color(0.9, 0.97, 0.95), Color(0.8, 0.62, 1.0)],
	"crypt": [null, Color(0.68, 0.86, 0.8), Color(1.0, 0.92, 0.78), Color(0.66, 0.74, 1.0)],
	"forge": [null, Color(1.0, 0.4, 0.2), Color(1.0, 0.6, 0.35), Color(0.9, 0.35, 0.55)],
}
var _look_was := 0
func _tick_look() -> void:
	var sc = main.scenery
	var i := look()
	if i == 0:
		if _look_was != 0:   # put the map's own look back
			_look_was = 0
			var T: Dictionary = sc.T
			sc.env.volumetric_fog_albedo = T["vol_fog"]
			sc.env.adjustment_saturation = T.get("saturation", 1.1)
			sc.env.adjustment_contrast = 1.18
			sc.env.tonemap_exposure = 0.95
			var d: float = sc.daylight
			sc.daylight = -1.0
			sc.set_daylight(d)
		return
	_look_was = i
	var L: Dictionary = LOOK[i]
	var d: float = clampf(sc.daylight, 0.0, 1.0)
	var b: Dictionary = sc._base
	if b.is_empty():
		return
	var env: Environment = sc.env
	var id: String = sc.theme_id
	env.ambient_light_energy = b["amb"] * lerpf(0.75, 1.3 * L["amb"], d)   # (nights stay readable in every look)
	sc.weather.fog_base = b["fog"] * lerpf(1.6, 0.85, d) * L["fog"]
	env.fog_density = sc.weather.fog_base * sc.weather.fog_mult()
	var fc: Color = LOOK_FOG[id][i]
	env.fog_light_color = fc.lerp(Color(0.05, 0.07, 0.16), (1.0 - d) * 0.5)
	env.volumetric_fog_albedo = LOOK_HAZE[id][i]
	env.volumetric_fog_density = b["vol"] * lerpf(1.8, 0.9, d) * L["vol"]
	sc.key_light.light_energy = b["key"] * lerpf(0.2, 1.5, d) * L["key"]
	env.glow_intensity = b["glow"] * lerpf(1.45, 0.9, d) * L["glow"]
	env.adjustment_saturation = float(sc.T.get("saturation", 1.1)) * L["sat"]
	env.adjustment_contrast = 1.18 * L["con"] / 1.1
	env.tonemap_exposure = 0.95 * L["exp"]
	for e in sc._lights:
		if is_instance_valid(e[0]):
			e[0].light_energy = e[1] * lerpf(1.5, 0.85, d) * L["lights"]

# ---------------- Rounds ----------------
func _round_started() -> void:
	_drop_shrine()
	if _cursed_next:
		_cursed_next = false
		_cursed = true
		main.to_spawn = int(main.to_spawn * CURSE_COUNT)
		main._banner("Round %d: CURSED\nMore of them, faster and stronger. Survive it for a relic." % main.round_num, 3.5)
	if on("heart") and main.round_kind == "normal" and main.round_num >= HEART_FROM and main.round_num % 2 == 0:
		_heart_in = 6.0

func _round_cleared() -> void:
	_heart_in = 0.0
	if _heart != null:
		_end_heart(false)
	if _cursed:
		_cursed = false
		if main.players.size() > 1:   # one each
			for h in main.players.duplicate():
				main._offer(h, "relic")
			main._banner("The curse lifts. A relic for each of you.", 3.0)
		else:
			var p = main.player
			main._spawn_pickup("relic", p.global_position + Basis(Vector3.UP, p.yaw) * Vector3(0, 1.2, -3.0))
			main._banner("The curse lifts. A relic is yours.", 3.0)
	if on("lastkill") and main.round_kind != "boss":
		_slowmo()
	if on("shrine") and (main.round_num + 1) % 5 != 0 and main.round_num >= SHRINE_FROM and randf() < SHRINE_CHANCE:
		_spawn_shrine()

## A clear spot on the ground floor, between near and far metres from your hero
func _spot(near: float, far: float, room: float) -> Vector3:
	var me: Vector3 = main._lead_hero().global_position
	for i in 90:
		var a := randf() * TAU
		var r := randf_range(near, far)
		var p := Vector3(me.x + cos(a) * r, 0.0, me.z + sin(a) * r)
		if absf(p.x) < Scenery.FLOOR - 9.0 and absf(p.z) < Scenery.FLOOR - 9.0 and main._spot_is_clear(p, room) \
				and (i >= 70 or main.scenery._is_free(p, room)):   # (_is_free also keeps off the pool; props may be close at a pinch)
			return p + Vector3(0, main.scenery.ground_y(p.x, p.z), 0)
	return Vector3.INF

func _inside(at: Vector3, r: float) -> bool:
	return main.players.any(func(p): return is_instance_valid(p) and not p.is_dead \
		and Vector2(p.global_position.x - at.x, p.global_position.z - at.z).length() < r \
		and absf(p.global_position.y - at.y) < 4.0)

## A flat glowing ring on the floor, and a disc inside it that fills as you hold the spot
func _ring(parent: Node3D, r: float, col: Color) -> MeshInstance3D:
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = r - 0.12
	tm.outer_radius = r
	tm.rings = 48
	tm.ring_segments = 6
	ring.mesh = tm
	ring.material_override = _glow(col, 2.2)
	ring.position.y = 0.08
	ring.scale.y = 0.3
	parent.add_child(ring)
	var disc := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r
	cm.height = 0.02
	disc.mesh = cm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(col, 0.28)
	disc.material_override = m
	disc.position.y = 0.06
	disc.scale = Vector3(0.01, 1, 0.01)
	parent.add_child(disc)
	return disc

func _glow(col: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = energy
	return m

func _tag(parent: Node3D, y: float, col: Color) -> Label3D:
	var l := Label3D.new()
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.fixed_size = true
	l.pixel_size = 0.0011
	l.font_size = 40
	l.outline_size = 12
	l.modulate = col
	l.position.y = y
	parent.add_child(l)
	return l

# ---------------- Rot Hearts ----------------
# Every second normal round a heart of rot pushes up through the floor some way off. While it
# beats, the horde moves faster. Stand in its circle for a while to choke it: running in
# circles stops being free, and there's a reason to go and hold a place.
const HEART_FROM := 2
const HEART_R := 5.0
const HEART_SECS := 9.0       # time to hold the circle (progress is kept if you step out)
const HEART_RUSH := 1.18      # the horde's speed while it beats
const HEART_COL := Color(1.0, 0.18, 0.32)
var _heart: Node3D
var _heart_in := 0.0
var _heart_t := 0.0
var _heart_beat := 0.0
var _heart_disc: MeshInstance3D
var _heart_core: Node3D
var _heart_tag: Label3D
var _rushed := {}             # enemies already sped up

func _tick_heart(delta: float) -> void:
	if _heart_in > 0.0:
		_heart_in -= delta
		if _heart_in <= 0.0:
			_spawn_heart()
	if _heart == null:
		return
	_heart_held = _inside(_heart.global_position, HEART_R)
	if _heart_held:
		_heart_t += delta
	_show_heart(delta)
	for e in get_tree().get_nodes_in_group("enemies"):
		if not _rushed.has(e.get_instance_id()):
			_rushed[e.get_instance_id()] = e
			e.speed *= HEART_RUSH
	if _heart_t >= HEART_SECS:
		_end_heart(true)

var _heart_held := false
func _show_heart(delta: float) -> void:
	if _heart == null:
		return
	_heart_beat += delta
	var pulse := pow(maxf(0.0, sin(_heart_beat * 5.0)), 6.0)
	_heart_core.scale = Vector3.ONE * (1.0 + 0.16 * pulse) * lerpf(1.0, 0.45, _heart_t / HEART_SECS)
	_heart_tag.visible = not main._banner_on   # (the banner says it first)
	if _heart_held:
		_heart_tag.text = "Choking the heart  %d%%" % int(_heart_t / HEART_SECS * 100.0)
	else:
		_heart_tag.text = "ROT HEART\nstand in the circle"
	var k := clampf(_heart_t / HEART_SECS, 0.01, 1.0)
	_heart_disc.scale = Vector3(k, 1, k)

func _spawn_heart() -> void:
	var at := _spot(14.0, 30.0, 3.0)
	if at == Vector3.INF:
		return
	_build_heart(at)
	_tell("heart", [at, 0.0])
	_rushed.clear()
	Fx.shockwave(main, at + Vector3(0, 0.1, 0), HEART_R, HEART_COL)
	Sfx.play("boss_roar", -8.0, 1.5)
	main._banner("A ROT HEART is beating\nThe horde is faster until you choke it. Stand in its circle.", 3.5)

func _clear_heart() -> void:
	if _heart != null:
		_heart.queue_free()
		_heart = null
	_heart_held = false

func _build_heart(at: Vector3) -> void:
	_heart = Node3D.new()
	main.add_child(_heart)
	_heart.global_position = at
	_heart.set_meta("map_mark", HEART_COL)
	_heart.add_to_group("proto_marks")   # (minimap.gd)
	_heart_disc = _ring(_heart, HEART_R, HEART_COL)
	_heart_core = Node3D.new()
	_heart_core.position.y = 1.5
	_heart.add_child(_heart_core)
	for part in [[Vector3(-0.32, 0.25, 0), 0.72], [Vector3(0.36, 0.2, 0.05), 0.66], [Vector3(0.0, -0.35, 0), 0.68], [Vector3(0.05, 0.05, 0.3), 0.55]]:
		var s := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = part[1]
		sm.height = part[1] * 2.1
		s.mesh = sm
		var m := _glow(Color(0.2, 0.025, 0.05), 0.35)
		m.roughness = 0.45
		s.material_override = m
		s.position = part[0]
		_heart_core.add_child(s)
	for i in 16:   # veins and boils of rot that light up from inside
		var v := Vector3(randf_range(-1, 1), randf_range(-0.7, 1), randf_range(-1, 1)).normalized()
		var b := MeshInstance3D.new()
		var bm := SphereMesh.new()
		bm.radius = randf_range(0.07, 0.17)
		bm.height = bm.radius * 2.0
		b.mesh = bm
		b.material_override = _glow(Color(1.0, 0.32, 0.12) if i % 3 else Color(0.7, 1.0, 0.25), 1.6)
		b.position = v * randf_range(0.78, 0.95)
		_heart_core.add_child(b)
	for i in 5:   # shelf fungus growing out of it
		var cap := MeshInstance3D.new()
		var capm := CylinderMesh.new()
		capm.top_radius = 0.05
		capm.bottom_radius = randf_range(0.22, 0.4)
		capm.height = 0.16
		cap.mesh = capm
		cap.material_override = _glow(Color(0.5, 0.42, 0.3), 0.15)
		var ca := i * TAU / 5.0 + randf()
		cap.position = Vector3(cos(ca) * 0.75, randf_range(0.2, 0.85), sin(ca) * 0.75)
		_heart_core.add_child(cap)
	for i in 7:   # roots gripping the floor
		var a := i * TAU / 7.0
		var root := MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.top_radius = 0.05
		c.bottom_radius = 0.2
		c.height = 2.3
		root.mesh = c
		root.material_override = _glow(Color(0.22, 0.03, 0.07), 0.25)
		root.position = Vector3(cos(a) * 0.85, 0.7, sin(a) * 0.85)
		root.rotation = Vector3(sin(a) * -0.75, 0, cos(a) * 0.75)
		_heart.add_child(root)
	var l := OmniLight3D.new()
	l.light_color = HEART_COL
	l.light_energy = 3.0
	l.omni_range = 11.0
	l.position.y = 2.2
	_heart.add_child(l)
	_heart_tag = _tag(_heart, 4.2, Color(1.0, 0.75, 0.78))
	_heart_t = 0.0

func _end_heart(won: bool) -> void:
	var at := _heart.global_position
	_clear_heart()
	_tell("heart_end", [])
	for e in _rushed.values():
		if is_instance_valid(e):
			e.speed /= HEART_RUSH
	_rushed.clear()
	if won:
		Fx.shockwave(main, at + Vector3(0, 0.1, 0), 9.0, Color(0.6, 1.0, 0.6))
		Fx.burst(main, at + Vector3(0, 1.4, 0), HEART_COL, 26, 7.0, 0.16)
		Sfx.play("mega")
		_shake_all(0.4)
		for e in get_tree().get_nodes_in_group("enemies"):
			if not e.dead and e.global_position.distance_to(at) < 9.0:
				main.player._hit(e, main.player.damage * 3.0)
		main._spawn_pickup("chest", at + Vector3(0, 1.2, 0))
		main._banner("The heart stops\nThe horde slows, and it leaves a treasure chest.", 2.8)
	else:
		Fx.burst(main, at + Vector3(0, 1.4, 0), HEART_COL, 12, 3.0, 0.12)

# ---------------- Cursed shrine ----------------
# Some breaks between rounds, a shrine stands nearby. Hold its circle for a moment and the next
# round is cursed: more enemies, faster and stronger, and a relic if you live. Walk past it and
# nothing happens.
const SHRINE_FROM := 3
const SHRINE_CHANCE := 0.6
const SHRINE_R := 2.2
const SHRINE_SECS := 2.0
const CURSE_COUNT := 1.4
const CURSE_SPEED := 1.12
const CURSE_POWER := 1.25
const SHRINE_COL := Color(0.72, 0.3, 1.0)
var _shrine: Node3D
var _shrine_disc: MeshInstance3D
var _shrine_flame: Node3D
var _shrine_tag: Label3D
var _shrine_t := 0.0
var _cursed_next := false
var _cursed := false

func _tick_shrine(delta: float) -> void:
	if _cursed:
		for e in get_tree().get_nodes_in_group("enemies"):
			if not e.has_meta("cursed"):
				e.set_meta("cursed", true)
				e.speed *= CURSE_SPEED
				e.power *= CURSE_POWER
	if _shrine == null:
		return
	if _inside(_shrine.global_position, SHRINE_R):
		_shrine_t += delta
	else:
		_shrine_t = maxf(0.0, _shrine_t - delta * 2.0)
	_show_shrine()
	if _shrine_t >= SHRINE_SECS:
		_cursed_next = true
		Fx.shockwave(main, _shrine.global_position + Vector3(0, 0.1, 0), 7.0, SHRINE_COL)
		Sfx.play("howl", -4.0, 0.6)
		_shake_all(0.35)
		main._banner("CURSE ACCEPTED\nThe next round is nastier. Live through it for a relic.", 3.0)
		_drop_shrine()

func _show_shrine() -> void:
	if _shrine == null:
		return
	_shrine_tag.visible = not main._banner_on
	_shrine_flame.rotation.y = Time.get_ticks_msec() * 0.0014
	_shrine_flame.position.y = 2.55 + sin(Time.get_ticks_msec() * 0.003) * 0.1
	var k := clampf(_shrine_t / SHRINE_SECS, 0.01, 1.0)
	_shrine_disc.scale = Vector3(k, 1, k)

func _spawn_shrine() -> void:
	_drop_shrine()
	var at := _spot(9.0, 18.0, 2.0)
	if at == Vector3.INF:
		return
	_build_shrine(at)
	_tell("shrine", [at])
	Sfx.play("powerup", -8.0, 0.6)

func _build_shrine(at: Vector3) -> void:
	_shrine_t = 0.0
	_shrine = Node3D.new()
	main.add_child(_shrine)
	_shrine.global_position = at
	_shrine.set_meta("map_mark", SHRINE_COL)
	_shrine.add_to_group("proto_marks")
	_shrine_disc = _ring(_shrine, SHRINE_R, SHRINE_COL)
	var stone := Gfx.material(Color(0.2, 0.17, 0.24), false, 0.0, 0.85)
	for b in [[Vector3(1.3, 0.35, 1.3), 0.17], [Vector3(0.9, 0.3, 0.9), 0.5], [Vector3(0.5, 1.2, 0.5), 1.25], [Vector3(0.85, 0.18, 0.85), 1.94]]:
		var mi := MeshInstance3D.new()
		mi.mesh = Gfx.box(b[0])
		mi.material_override = stone
		mi.position.y = b[1]
		_shrine.add_child(mi)
	for i in 4:   # four horns round the bowl
		var a := i * TAU / 4.0 + PI / 4.0
		var h := MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.top_radius = 0.0
		c.bottom_radius = 0.09
		c.height = 0.7
		h.mesh = c
		h.material_override = stone
		h.position = Vector3(cos(a) * 0.45, 2.3, sin(a) * 0.45)
		h.rotation = Vector3(sin(a) * 0.35, 0, -cos(a) * 0.35)
		_shrine.add_child(h)
	_shrine_flame = Node3D.new()
	_shrine.add_child(_shrine_flame)
	for i in 3:
		var f := MeshInstance3D.new()
		var pm := PrismMesh.new()
		pm.size = Vector3(0.34, 0.75, 0.12)
		f.mesh = pm
		f.material_override = _glow(SHRINE_COL.lightened(0.2), 3.0)
		f.rotation.y = i * TAU / 6.0
		_shrine_flame.add_child(f)
	var l := OmniLight3D.new()
	l.light_color = SHRINE_COL
	l.light_energy = 2.5
	l.omni_range = 8.0
	l.position.y = 2.8
	_shrine.add_child(l)
	_shrine_tag = _tag(_shrine, 3.9, Color(0.88, 0.75, 1.0))
	_shrine_tag.text = "CURSED SHRINE\nstand here: harder next round, relic if you live"

func _drop_shrine() -> void:
	if _shrine != null:
		_shrine.queue_free()
		_shrine = null
		_tell("shrine_end", [])

# ---------------- Evolutions ----------------
# Two certain upgrades together turn into something new, once each per run. The second card of
# a pair says so, so you can build towards one.
const EVOS := {
	"Permafrost": {"needs": ["Frost rime", "Long reach"], "desc": "Every 5 s a frost ring chills everything within 10 m", "color": Color(0.55, 0.85, 1.0)},
	"Thunderhead": {"needs": ["Static field", "Lucky charm"], "desc": "Lightning strikes 3 enemies near you every 1.6 s", "color": Color(1.0, 0.95, 0.45)},
	"Red harvest": {"needs": ["Leech moss", "Blood moss"], "desc": "Every 10th kill heals 15 and bursts around you", "color": Color(1.0, 0.3, 0.35)},
	"Comet heels": {"needs": ["Swift boots", "Fleet foot"], "desc": "Your slide leaves a blast behind", "color": Color(1.0, 0.6, 0.25)},
	"Golden rain": {"needs": ["Prospector", "Lodestone"], "desc": "Every 15 coins you pick up burst into a golden shock", "color": Color(1.0, 0.82, 0.25)},
}
var _states := {}   # hero instance id -> state (the host has everyone's, a joined player their own)

## picked: upgrade name -> times taken; evolved: evolution name -> timer
func state(p) -> Dictionary:
	var id: int = p.get_instance_id()
	if not _states.has(id):
		_states[id] = {"picked": {}, "evolved": {}, "kills": 0, "coins": 0, "slid": false}
	return _states[id]

func set_state(p, s: Dictionary) -> void:
	_states[p.get_instance_id()] = s

## main.gd _apply_pick: hero p took this upgrade
func on_pick(p, upgrade_name: String) -> void:
	if Net.is_client():   # (the host counts, and says)
		return
	var S := state(p)
	var picked: Dictionary = S["picked"]
	var evolved: Dictionary = S["evolved"]
	picked[upgrade_name] = int(picked.get(upgrade_name, 0)) + 1
	if not on("evolve"):
		return
	for evo in EVOS:
		if not evolved.has(evo) and EVOS[evo]["needs"].all(func(n): return picked.has(n)):
			evolved[evo] = 0.0
			S["kills"] = p.kills
			S["coins"] = p.coins
			var E: Dictionary = EVOS[evo]
			var c: Color = E["color"]
			Fx.shockwave(main, p.global_position + Vector3(0, 0.1, 0), 7.0, c)
			Fx.burst(main, p.global_position + Vector3(0, 1.2, 0), c, 30, 7.0, 0.14)
			Sfx.play("mega")
			var mine := "EVOLVED: %s\n%s" % [evo.to_upper(), E["desc"]]
			if p.is_local:
				main._banner_local(mine, 4.0)
			elif main.is_remote(p):
				Net.event_to(p.net_peer, "banner", [mine, 4.0])
	if main.is_remote(p):
		Net.event_to(p.net_peer, "extra", ["evo", [S]])

## main.gd _roll_choices: marks cards that would complete (or start) an evolution
func mark_cards(cards: Array) -> Array:
	if not on("evolve"):
		return cards
	var picked: Dictionary = state(main.player)["picked"]
	var evolved: Dictionary = state(main.player)["evolved"]
	return cards.map(func(ch):
		for evo in EVOS:
			var needs: Array = EVOS[evo]["needs"]
			if evolved.has(evo) or not ch["name"] in needs:
				continue
			var other: String = needs[0] if needs[1] == ch["name"] else needs[1]
			var out: Dictionary = ch.duplicate()
			if picked.has(other) and not picked.has(ch["name"]):
				out["desc"] = "%s\nEVOLVES into %s: %s" % [ch["desc"], evo, EVOS[evo]["desc"]]
				out["color"] = EVOS[evo]["color"]
				out["tag"] = "evolution"
			elif not picked.has(ch["name"]):
				out["desc"] = "%s\n(+ %s = %s)" % [ch["desc"], other, evo]
			return out
		return ch)

func _near(at: Vector3, r: float) -> Array:
	return get_tree().get_nodes_in_group("enemies").filter(
		func(e): return not e.dead and e.global_position.distance_to(at) < r + e.hit_r)

func _blast(p, at: Vector3, r: float, mult: float, col: Color) -> void:
	for e in _near(at, r):
		p._hit(e, p.damage * mult)
	Fx.shockwave(main, at + Vector3(0, 0.1, 0), r, col)

func _tick_evolved(delta: float) -> void:
	if get_tree().paused:
		return
	for p in main.players:
		if is_instance_valid(p) and not p.is_dead and _states.has(p.get_instance_id()):
			_tick_hero(p, _states[p.get_instance_id()], delta)

func _tick_hero(p, S: Dictionary, delta: float) -> void:
	var evolved: Dictionary = S["evolved"]
	var sliding: bool = p.net_anim == "slide" if p.net_puppet else p.sliding
	for evo in evolved:
		var c: Color = EVOS[evo]["color"]
		evolved[evo] += delta
		match evo:
			"Permafrost":
				if evolved[evo] >= 5.0:
					evolved[evo] = 0.0
					for e in _near(p.global_position, 10.0):
						e.chill(2.6)
					Fx.shockwave(main, p.global_position + Vector3(0, 0.1, 0), 10.0, c)
			"Thunderhead":
				if evolved[evo] >= 1.6:
					var list := _near(p.global_position, 14.0)
					if list.is_empty():
						continue
					evolved[evo] = 0.0
					list.shuffle()
					for e in list.slice(0, 3):
						Fx.beam(main, e.global_position + Vector3(randf_range(-1.5, 1.5), 13.0, randf_range(-1.5, 1.5)), e.global_position + Vector3(0, 0.6, 0), c)
						p._hit(e, p.damage * 1.5)
			"Red harvest":
				if p.kills - S["kills"] >= 10:
					S["kills"] = p.kills
					p.hp = minf(p.max_hp, p.hp + 15.0)
					_blast(p, p.global_position, 6.0, 2.0, c)
			"Comet heels":
				if sliding and not S["slid"]:
					_blast(p, p.global_position, 4.0, 2.0, c)
			"Golden rain":
				if p.coins < S["coins"]:   # (spent some)
					S["coins"] = p.coins
				elif p.coins - S["coins"] >= 15:
					S["coins"] = p.coins
					_blast(p, p.global_position, 8.0, 3.0, c)
	S["slid"] = sliding

# ---------------- Boss entrance and last kill ----------------
const INTRO_SECS := 2.6
var _slow := false

## The last kill of a round: a blink of slow motion
func _slowmo() -> void:
	if main.players.size() > 1 or Net.online():
		return
	_slow = true
	Engine.time_scale = 0.25
	get_tree().create_timer(0.55, true, false, true).timeout.connect(func():
		_slow = false
		Engine.time_scale = 1.0)

func _intro(boss) -> void:
	var p = main.player
	var bars := CanvasLayer.new()
	bars.layer = 8
	add_child(bars)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bars.add_child(root)
	var strips: Array = []
	for top in [true, false]:
		var r := ColorRect.new()
		r.color = Color(0.01, 0.015, 0.01)
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.set_anchors_preset(Control.PRESET_TOP_WIDE if top else Control.PRESET_BOTTOM_WIDE)
		root.add_child(r)
		strips.append(r)
	var title := Label.new()
	title.text = str(main.boss_title).to_upper()
	title.add_theme_font_override("font", main.hud.bold)
	title.add_theme_font_size_override("font_size", 64)
	title.add_theme_color_override("font_color", Color(1.0, 0.9, 0.75))
	title.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	title.add_theme_constant_override("outline_size", 14)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	title.offset_top = -215
	title.offset_bottom = -125
	title.modulate.a = 0.0
	root.add_child(title)
	var tw := create_tween().set_parallel(true)
	tw.tween_method(func(h: float):
		strips[0].offset_bottom = h
		strips[1].offset_top = -h, 0.0, 92.0, 0.35).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(title, "modulate:a", 1.0, 0.4).set_delay(0.5)
	main.hud.show_banner("")
	main.banner_t = 0.0
	if main.players.size() <= 1 and not Net.online():   # alone: the camera goes and looks at it while both of you wait
		p.invuln = maxf(p.invuln, INTRO_SECS + 1.0)
		p.input_blocked = true
		p.fire_cd = INTRO_SECS
		main.hud.visible = false
		boss.set_physics_process(false)
		var cam := Camera3D.new()
		main.add_child(cam)
		cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		cam.fov = 58.0
		var from: Transform3D = p.cam.global_transform
		var bpos: Vector3 = boss.global_position
		var dir: Vector3 = _open_side(bpos, ((p.global_position - bpos) * Vector3(1, 0, 1)).normalized(), boss)
		var look_at_p: Vector3 = bpos + Vector3(0, 2.2, 0)
		var near_pos: Vector3 = _clear_view(look_at_p, bpos + dir * 9.5 + Vector3(0, 2.6, 0), boss)
		var to := Transform3D(Basis.IDENTITY, near_pos).looking_at(look_at_p, Vector3.UP)
		cam.global_transform = from
		cam.make_current()
		if boss.visual != null:   # it turns to face you
			boss.visual.rotation.y = atan2(dir.x, dir.z)
		var ct := create_tween()
		ct.tween_method(func(k: float): cam.global_transform = from.interpolate_with(to, k), 0.0, 1.0, 0.75).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_CUBIC)
		ct.tween_method(func(k: float): cam.global_transform = Transform3D(to.basis, to.origin.lerp(look_at_p, k)), 0.0, 0.12, INTRO_SECS - 1.35)
		ct.tween_method(func(k: float): cam.global_transform = Transform3D(to.basis, to.origin.lerp(look_at_p, 0.12)).interpolate_with(p.cam.global_transform, k), 0.0, 1.0, 0.6).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_CUBIC)
		ct.tween_callback(func():
			p.cam.make_current()
			cam.queue_free()
			p.input_blocked = false
			main.hud.visible = true
			if is_instance_valid(boss):
				boss.set_physics_process(true))
	var out := create_tween()
	out.tween_interval(INTRO_SECS - 0.35)
	out.tween_property(root, "modulate:a", 0.0, 0.35)
	out.tween_callback(bars.queue_free)

## Pull the intro camera in front of anything solid between it and the boss
func _clear_view(from: Vector3, to: Vector3, boss) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(from, to, 1, [boss.get_rid()])
	var hit: Dictionary = main.get_world_3d().direct_space_state.intersect_ray(q)
	return to if hit.is_empty() else from.lerp(hit["position"], 0.88)

## The side of the boss with the most open ground, as near to the hero's side as possible, so
## the camera doesn't end up behind a rock
func _open_side(at: Vector3, want: Vector3, boss) -> Vector3:
	var space: PhysicsDirectSpaceState3D = main.get_world_3d().direct_space_state
	var best := want
	var best_score := -INF
	for i in 12:
		var d := want.rotated(Vector3.UP, i * TAU / 12.0)
		var score := d.dot(want) * 2.0
		for off in [-2.2, 0.0, 2.2]:
			var side := d.cross(Vector3.UP) * float(off)
			var q := PhysicsRayQueryParameters3D.create(at + side + Vector3(0, 2.0, 0), at + d * 10.5 + side * 0.6 + Vector3(0, 2.6, 0), 1, [boss.get_rid()])
			var hit: Dictionary = space.intersect_ray(q)
			score += 10.0 if hit.is_empty() else (hit["position"] as Vector3).distance_to(at) * 0.6
		if score > best_score:
			best_score = score
			best = d
	return best
