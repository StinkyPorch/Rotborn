extends RefCounted
## (Loaded by path: const Ranged := preload("res://enemy_ranged.gd") in enemy.gd)
## Enemies that fight from a distance (2026-12-22), and the shaman's curses. First guesses.
##  sniper  - thorn marksman: a thin line shows where it aims; the line turns white and stops
##            following you, and a moment later one hard, fast thorn flies down it. Step aside.
##  mortar  - lobs spore shells over walls onto where you're heading; circles show where.
##  spinner - plants itself and turns, throwing two slow arms of spores. Walk between them.
##  spitfly - a bloated moth that keeps its height and distance and spits globs down at you.
##  ray     - a gliding toadstool cap, far off and high up: it brakes, its tail comes up over its back and
##            three quills follow one another, at you, ahead of you and further ahead. Turn back or roll.
##  shaman  - besides healing: a slow homing curse you can outrun or put a wall in front of, and
##            a rot circle under you that lingers.
## Every wind-up is an Fx (aim, charge, lob, warn), so joined screens see the same.
## When each kind starts, its share and how many at once: main.gd RANGED.

const KINDS := {"sniper": true, "mortar": true, "spinner": true, "spitfly": true, "ray": true}
const STAND := {"sniper": [24.0, 9.0], "mortar": [20.0, 8.0], "spinner": [12.0, 0.0], "shaman": [11.0, 6.0], "spitfly": [10.0, 5.0], "ray": [17.0, 8.0]}

const SNIPE_EVERY := 4.2
const SNIPE_RANGE := 30.0
const SNIPE_TRACK := 1.0       # the line follows you this long...
const SNIPE_LOCK := 0.45       # ...then stays put this long before the shot
const SNIPE_SPEED := 42.0
const SNIPE_DAMAGE := 20.0
const MORTAR_EVERY := 4.6
const MORTAR_RANGE := 26.0
const MORTAR_WIND := 0.6
const MORTAR_FLIGHT := 1.4     # from the circle showing to the shell landing
const MORTAR_RADIUS := 2.4
const MORTAR_DAMAGE := 17.0
const SPIN_EVERY := 5.5
const SPIN_RANGE := 16.0
const SPIN_WIND := 0.7
const SPIN_TIME := 2.4
const SPIN_GAP := 0.13         # between shots
const SPIN_TURN := 2.1         # radians a second
const SPIN_SPEED := 6.5        # slower than any hero runs
const SPIN_DAMAGE := 8.0
const FLY_EVERY := 3.0
const FLY_WIND := 0.5
const FLY_SPEED := 14.0
const FLY_DAMAGE := 9.0
const FLY_ALT := 4.8
const FLY_LAP := 28.0      # of _weave (2.3 a second): every 12 s it swoops down beside you for 3.5 s,
const FLY_LOW := 8.0       # so the short-range heroes can hit it too
const RAY_EVERY := 5.0
const RAY_RANGE := 32.0
const RAY_WIND := 1.05        # (the clip "volley" shoots at these times: tools/blender/enemy_rigs.py)
const RAY_LOCK := 0.32        # the lines stay put this long before the first
const RAY_GAP := 0.16
const RAY_SHOTS := 3
const RAY_LEAD := [0.0, 0.55, 1.05]   # where each goes: at you, ahead, further ahead
const RAY_SPEED := 30.0
const RAY_DAMAGE := 9.0
const RAY_ALT := 6.0
const RAY_LAP := 34.0         # of _weave: every 15 s a low pass right by you for 4.5 s
const RAY_LOW := 10.5
const CURSE_EVERY := 4.5
const CURSE_RANGE := 18.0
const CURSE_WIND := 0.65
const CURSE_SPEED := 6.8       # outrunnable
const CURSE_TURN := 1.5
const CURSE_LIFE := 5.0
const CURSE_DAMAGE := 14.0
const ROT_EVERY := 9.0
const ROT_RADIUS := 3.0
const ROT_DELAY := 1.2
const ROT_DAMAGE := 12.0       # when it opens...
const ROT_TIME := 4.0          # ...and it stays this long...
const ROT_DPS := 7.0           # ...hurting this much a second
const CURSE_COL := Color(0.72, 0.3, 1.0)
const TINTS := {"sniper": Color(1.0, 0.55, 0.5), "mortar": Color(0.75, 0.55, 0.42), "spinner": Color(0.25, 0.95, 1.4), "spitfly": Color(0.7, 1.05, 0.45), "ray": Color.WHITE}
const GLOWS := {"sniper": Color(1.0, 0.25, 0.2), "mortar": Color(1.0, 0.6, 0.2), "spinner": Color(0.35, 0.75, 1.0), "spitfly": Color(0.65, 1.0, 0.3), "ray": Color(1.0, 0.62, 0.22)}

## [holds from this far, backs off closer than this]. The last few of a round come to you instead
## of making you hunt them across the map.
const LAST_FEW := 8
const LAST_HOLD := 6.0
static func stand(e) -> Array:
	var m: Node = e.get_parent()
	if m.get("to_spawn") == 0 and m.get("round_kind") != "boss" and e.get_tree().get_node_count_in_group("enemies") <= LAST_FEW:
		return [LAST_HOLD, 0.0]
	return STAND.get(e.kind, [0.0, 0.0])

# ---------------- Bodies ----------------
## Collision and numbers (enemy.gd _ready), and plain shapes for when there's no model
static func body(e) -> void:
	e.attack_range = 0.0   # never melees
	e.shoot_cd = randf_range(1.0, 3.0)
	var dark := DungeonTheme.c("enemy_dark")
	match e.kind:
		"sniper":
			e._make_shape(0.45, 1.9)
			e.center_y = 1.1
			e.hit_r = 1.0
		"mortar":
			e._make_shape(0.8, 1.6)
			e.center_y = 0.9
			e.hit_r = 1.3
		"spinner":
			e._make_shape(0.5, 1.9)
			e.center_y = 1.1
			e.hit_r = 1.05
		"spitfly", "ray":
			var cs := CollisionShape3D.new()
			var sph := SphereShape3D.new()
			sph.radius = 0.6
			cs.shape = sph
			e.add_child(cs)
			e.collision_mask = 0
			e.center_y = 0.0
			e.hit_r = 1.05 if e.kind == "spitfly" else 1.35
	if e.skin != null:
		return
	var mid: float = 0.0 if e.flyer() else 0.8
	var b := Gfx.actor(Gfx.sphere(0.5), dark, Vector3(0, mid, 0))
	b.scale.y = 1.5 if mid > 0.0 else 0.8
	e.visual.add_child(b)

## The model's own colours and the parts that tell it apart: a thorn rifle, a mortar tube,
## orbiting spores, a swollen sac
static func dress(e) -> void:
	var root: Node3D = e.skin if e.skin != null else e.visual
	var glow: Color = GLOWS[e.kind]
	if e.skin != null and e.kind != "ray":
		_tint(root, e.kind)
	var bark := Color(0.24, 0.16, 0.12)
	match e.kind:
		"sniper":
			if e._rigged:   # (part of the model)
				return
			var gun := Node3D.new()
			gun.position = Vector3(0.28, 1.35, 0.35)
			e.visual.add_child(gun)
			if ItemKit.add(gun, "rifle", Vector3.ZERO, Color.WHITE, 1.1, 0.08, true) != null:
				return
			for p in [[Gfx.shared_cyl(0.05, 1.7), bark, Vector3(0, 0, 0.5), false], [Gfx.shared_cyl(0.09, 0.5), bark, Vector3(0, 0, -0.1), false],
					[Gfx.shared_sphere(0.09), glow, Vector3(0, 0.02, 1.35), true], [Gfx.shared_sphere(0.07), glow, Vector3(0, 0.13, 0.1), true]]:
				var m := Gfx.actor(p[0], p[1], p[2], p[3])
				m.rotation.x = PI * 0.5
				gun.add_child(m)
			for k in 3:   # thorns down the barrel
				var th := Gfx.actor(Gfx.cone(0.04, 0.2), bark.lightened(0.15), Vector3(0, 0.1, 0.4 + k * 0.28))
				gun.add_child(th)
		"mortar":
			if e._rigged:
				return
			var pot := ItemKit.add(e.visual, "mortar", Vector3(0, 1.22, -0.08), Color.WHITE, 1.0, 0.08, true)
			if pot != null:
				pot.rotation.x = 0.3
				return
			var tube := Gfx.actor(Gfx.cone(0.42, 0.8), bark, Vector3(0, 1.65, -0.1))
			(tube.mesh as CylinderMesh).top_radius = 0.5
			(tube.mesh as CylinderMesh).bottom_radius = 0.34
			tube.rotation.x = 0.35
			e.visual.add_child(tube)
			var mouth := Gfx.actor(Gfx.shared_cyl(0.4, 0.06), glow, Vector3(0, 2.03, 0.04), true)
			mouth.rotation.x = 0.35
			e.visual.add_child(mouth)
		"spinner":
			if e.skin != null and e.skin.has_node("orbit"):
				return   # its own body (item_kit.gd dervish)
			if e.skin != null:   # thinner and taller than the shaman it shares a body with
				e.skin.scale = Vector3(0.82, 1.18, 0.82)
			var ring := Node3D.new()
			ring.name = "orbit"
			ring.position.y = 1.2
			e.visual.add_child(ring)
			for k in 5:
				var a := k * TAU / 5.0
				ring.add_child(Gfx.actor(Gfx.shared_sphere(0.13), glow, Vector3(cos(a), 0, sin(a)) * 0.95, true))
			var tw := ring.create_tween().set_loops()
			tw.tween_property(ring, "rotation:y", TAU, 2.2).from(0.0)
		"spitfly":
			if not e._rigged and ItemKit.add(e.visual, "sac", Vector3(0, -0.3, -0.05), Color.WHITE, 0.9, 0.06, true) == null:
				var sac := Gfx.actor(Gfx.shared_sphere(0.34), glow, Vector3(0, -0.3, -0.05), true)
				sac.scale = Vector3(1.0, 0.85, 1.3)
				e.visual.add_child(sac)
			e.visual.scale = Vector3.ONE * 1.35
			e.base_scale = e.visual.scale

static var _tinted := {}
static func _tint(root: Node, kind: String) -> void:
	if root.has_meta("tinted"):   # (a body from the pool: once is enough)
		return
	root.set_meta("tinted", true)
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null:
			continue
		for i in mi.mesh.get_surface_count():
			var src: Material = mi.get_active_material(i)
			var own: bool = src is ShaderMaterial and src.shader.resource_path.begins_with("res://shaders/critter") and src.get_shader_parameter("tex") != null   # (enemy_skins.gd LOOKS)
			if not src is BaseMaterial3D and not own:
				continue
			var key := "%d|%s" % [src.get_instance_id(), kind]
			if not _tinted.has(key):
				var m: Material = src.duplicate()
				var t: Color = TINTS[kind]
				if own and src.get_shader_parameter("bump") == null:   # its wings: acid green, so you know it from the diving kind
					m.set_shader_parameter("inner", Color(0.10, 0.26, 0.17))
					m.set_shader_parameter("outer", Color(0.50, 0.58, 0.24))
					m.set_shader_parameter("rims", Color(0.93, 0.88, 0.60))
				elif own:
					m.set_shader_parameter("tint", Vector4(t.r, t.g, t.b, 1.0))
				else:
					m.albedo_color = Color(src.albedo_color.r * t.r, src.albedo_color.g * t.g, src.albedo_color.b * t.b, src.albedo_color.a)
				_tinted[key] = [m, src]   # (src kept, so its id can't be reused)
			mi.set_surface_override_material(i, _tinted[key][0])

# ---------------- Fighting (host only) ----------------
static func _muzzle(e) -> Vector3:
	match e.kind:
		"sniper": return e.global_position + Basis(Vector3.UP, e.rotation.y) * (Vector3(0.28, 1.37, 1.75) * e.base_scale.x)
		"mortar": return e.global_position + Vector3(0, 2.0 * e.base_scale.x, 0)
		"shaman": return e.global_position + Vector3(0, 2.1 * e.base_scale.x, 0)
		"spitfly": return e.global_position + Vector3(0, -0.3, 0)
		"ray": return e.global_position + Basis(Vector3.UP, e.rotation.y) * (Vector3(0, 0.95, 0.55) * e.base_scale.x)   # (the sting, up over its back)
	return e.global_position + Vector3(0, 1.2 * e.base_scale.x, 0)

static func _wind(e, act: String, secs: float) -> void:
	e._wind_t = secs
	e._wind_act = act

## Counts a wind-up down: true on the tick it ends
static func _winding(e, delta: float) -> bool:
	if e._wind_t <= 0.0:
		return false
	e._wind_t -= delta
	return e._wind_t <= 0.0

static func tick(e, delta: float, d: float) -> void:
	var col: Color = GLOWS[e.kind]
	var par: Node = e.get_parent()
	if e._spin_t > 0.0:
		if e.kind == "ray":
			_quills(e, delta)
		else:
			_spin(e, delta)
		return
	var fire := _winding(e, delta)
	if e._wind_t > 0.0:
		if e.kind == "sniper":
			_aim_tick(e, delta)
		elif e.kind == "ray":
			_sting_tick(e, delta)
		return
	if fire:
		match e.kind:
			"sniper":
				Sfx.play("snipe", -3.0, 1.0, e.global_position)
				e._hostile_shot(_muzzle(e), e._wind_aim, SNIPE_DAMAGE, SNIPE_SPEED, 1.2, "thorn")
			"mortar":
				_lob(e)
			"spinner":
				e._spin_t = SPIN_TIME
				e._spin_a = randf() * TAU
				e._spin_gap = 0.0
			"ray":
				e._spin_t = RAY_GAP * RAY_SHOTS
				e._spin_gap = 0.0
				e._spin_a = 0.0
			"spitfly":
				Sfx.play("spit_small", -9.0, 1.1, e.global_position)
				var o := _muzzle(e)
				e._hostile_shot(o, e._aim_at(o, FLY_SPEED, 0.45), FLY_DAMAGE, FLY_SPEED, 2.4, "spore")
		return
	e.shoot_cd -= delta
	if e.shoot_cd > 0.0:
		return
	e.shoot_cd = 0.4   # (can't just now: look again shortly)
	match e.kind:
		"sniper":
			if d < SNIPE_RANGE and e._sees_player(delta):
				e.shoot_cd = SNIPE_EVERY
				e._wind_gap = 0.0
				_wind(e, "snipe", SNIPE_TRACK + SNIPE_LOCK)
				e.act("aim")
				Sfx.play("aim", -6.0, 1.0, e.global_position)
		"mortar":
			var tn = Enemy.TunnelNet.current
			var tp: Vector3 = e.target.global_position
			var roof: bool = tn != null and tn.underground(tp) and not tn.underground(e.global_position) and tn.cells[tn.cell_of(tp)]["ramp"] < 0   # (a ramp's hole is open to the sky)
			if d < MORTAR_RANGE and not roof:
				e.shoot_cd = MORTAR_EVERY
				_wind(e, "lob", MORTAR_WIND)
				e.act("lob")
				Fx.charge(par, _muzzle(e), 0.4, col, MORTAR_WIND)
		"spinner":
			if d < SPIN_RANGE and e._sees_player(delta):
				e.shoot_cd = SPIN_EVERY
				_wind(e, "spin", SPIN_WIND)
				e._play_attack()   # (dervish_moves.gd; joined screens see it too)
				Fx.charge(par, _muzzle(e) + Vector3(0, 1.35 * e.base_scale.x, 0), 0.38, col, SPIN_WIND)   # (over its hat: it hid the whole dervish)
				Sfx.play("spin", -7.0, 0.8, e.global_position)
		"ray":
			if d < RAY_RANGE and e._sees_player(delta):
				e.shoot_cd = RAY_EVERY * randf_range(0.9, 1.2)
				e._wind_gap = 0.0
				_wind(e, "volley", RAY_WIND)
				e.act("volley")
				Sfx.play("aim", -9.0, 0.8, e.global_position)
		"spitfly":
			if d < STAND["spitfly"][0] + 6.0 and e._sees_player(delta):
				e.shoot_cd = FLY_EVERY
				_wind(e, "spit", FLY_WIND)
				e.act("spit")
				Fx.charge(par, _muzzle(e), 0.35, col, FLY_WIND)

static func _aim_tick(e, delta: float) -> void:
	var from := _muzzle(e)
	e._wind_gap -= delta
	if e._wind_t > SNIPE_LOCK:   # following you
		var to: Vector3 = e.target.global_position - e.global_position
		e.rotation.y = atan2(to.x, to.z)
		if e._wind_gap <= 0.0:
			e._wind_gap = 0.1
			e._wind_aim = e._aim_at(from, SNIPE_SPEED, 0.0)
			Fx.aim(e.get_parent(), from, _line_end(e, from), GLOWS["sniper"], 0.12, 0.03)
	elif e._wind_gap < 10.0:   # locked: one last line, white and thicker, until it fires
		e._wind_gap = 99.0
		e._wind_aim = e._aim_at(from, SNIPE_SPEED, 0.0)
		Fx.aim(e.get_parent(), from, _line_end(e, from), Color(1.0, 0.9, 0.85), SNIPE_LOCK, 0.07)
		Sfx.play("lock", -5.0, 1.0, e.global_position)

## The ray's sting: one thin line that follows you, then a faint one along each quill's way
static func _sting_tick(e, delta: float) -> void:
	var from := _muzzle(e)
	e._wind_gap -= delta
	if e._wind_t > RAY_LOCK:
		if e._wind_gap <= 0.0 and e._wind_t < RAY_WIND - 0.35:   # (once the tail is up)
			e._wind_gap = 0.1
			e._wind_aim = e._aim_at(from, RAY_SPEED, 0.0)
			Fx.aim(e.get_parent(), from, _line_end(e, from), GLOWS["ray"], 0.12, 0.018)
	elif e._wind_gap < 10.0:
		e._wind_gap = 99.0
		var ways: Array = []
		for k: float in RAY_LEAD:
			e._wind_aim = e._aim_at(from, RAY_SPEED, k)
			ways.append(e._wind_aim)
			Fx.aim(e.get_parent(), from, _line_end(e, from), Color(1.0, 0.8, 0.5), RAY_LOCK + 0.1, 0.03)
		e.set_meta("ways", ways)

static func _quills(e, delta: float) -> void:
	e._spin_t -= delta
	e._spin_gap -= delta
	var n := int(e._spin_a)
	if e._spin_gap > 0.0 or n >= RAY_SHOTS:
		return
	e._spin_gap = RAY_GAP
	e._spin_a = n + 1.0
	e._spin_t = maxf(e._spin_t, RAY_GAP if n + 1 < RAY_SHOTS else 0.05)
	var ways: Array = e.get_meta("ways", [])
	if n < ways.size():
		Sfx.play("snipe", -11.0, 1.35 + 0.08 * n, e.global_position)
		e._hostile_shot(_muzzle(e), ways[n], RAY_DAMAGE, RAY_SPEED, 1.5, "quill")

static func _line_end(e, from: Vector3) -> Vector3:
	var to: Vector3 = from + e._wind_aim * SNIPE_RANGE
	var q := PhysicsRayQueryParameters3D.create(from, to, 1)
	var h: Dictionary = e.get_world_3d().direct_space_state.intersect_ray(q)
	return to if h.is_empty() else h["position"]

## The floor under a point (heroes in mid air: the shell lands below them)
static func _ground(e, p: Vector3) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 1.0, 0), p + Vector3(0, -20.0, 0), 1 | preload("res://ledge.gd").RIM_LAYER)   # (caps only heroes stand on too)
	var h: Dictionary = e.get_world_3d().direct_space_state.intersect_ray(q)
	return p if h.is_empty() else h["position"]

static func _lob(e) -> void:
	Sfx.play("lob", -5.0, 1.0, e.global_position)
	var t: Player = e.target
	var ahead := Vector3(t.velocity.x, 0, t.velocity.z).limit_length(8.0) * MORTAR_FLIGHT * 0.45
	var spots := [t.global_position + ahead]
	if e.rank > 0:   # an elite lobs two more round it
		for k in 2:
			spots.append(spots[0] + Vector3(randf_range(-4, 4), 0, randf_range(-4, 4)))
	for s: Vector3 in spots:
		var at := _ground(e, s)
		Fx.lob(e.get_parent(), _muzzle(e), at, GLOWS["mortar"], MORTAR_FLIGHT)
		blast(e.get_parent(), at, MORTAR_RADIUS, MORTAR_FLIGHT, e._hit_power() * MORTAR_DAMAGE, GLOWS["mortar"], 0.0, 0.0, e.called())

static func _spin(e, delta: float) -> void:
	e._spin_t -= delta
	e._spin_a += SPIN_TURN * delta
	e._spin_gap -= delta
	if e._spin_gap > 0.0:
		return
	e._spin_gap = SPIN_GAP
	Sfx.play("throw", -13.0, 0.9, e.global_position)
	var from := _muzzle(e)
	var to: Vector3 = e.target.global_position + Vector3(0, 1.0, 0) - from
	var tilt := clampf(to.y / maxf(Vector2(to.x, to.z).length(), 2.0), -0.8, 0.8)   # up or down at your height
	for k in 2:
		var a: float = e._spin_a + k * PI
		e._hostile_shot(from, Vector3(cos(a), tilt, sin(a)).normalized(), SPIN_DAMAGE, SPIN_SPEED, 2.6, "mote")

## Shaman: besides its healing (enemy.gd _shaman_tick)
static func shaman(e, delta: float, d: float) -> void:
	e._rot_cd -= delta
	e._curse_cd -= delta
	if _winding(e, delta):
		if e._wind_act == "curse":
			Sfx.play("cast", -6.0, 1.15, e.global_position)
			var o := _muzzle(e)
			var pr: Projectile = e._hostile_shot(o, e._aim_at(o, CURSE_SPEED, 0.0), CURSE_DAMAGE, CURSE_SPEED, CURSE_LIFE, "curse")
			pr.homing_hero = e.target
			pr.turn = CURSE_TURN
		else:
			var at := _ground(e, e.target.global_position)
			blast(e.get_parent(), at, ROT_RADIUS, ROT_DELAY, e._hit_power() * ROT_DAMAGE, CURSE_COL, ROT_TIME, e._hit_power() * ROT_DPS, e.called())
			Sfx.play("hex", -8.0, 0.85, at)
		return
	if e._wind_t > 0.0 or e._chan_t > 0.0 or d > CURSE_RANGE:
		return
	if e._rot_cd <= 0.0:
		e._rot_cd = ROT_EVERY
		e._curse_cd = maxf(e._curse_cd, 1.5)
		_wind(e, "rot", CURSE_WIND)
	elif e._curse_cd <= 0.0 and e._sees_player(delta):
		e._curse_cd = CURSE_EVERY
		_wind(e, "curse", CURSE_WIND)
	else:
		return
	e.act(e._wind_act)
	Fx.charge(e.get_parent(), _muzzle(e), 0.45, CURSE_COL, CURSE_WIND)
	Sfx.play("hex", -8.0, 1.1, e.global_position)

## Spitfly: circles you at its own height and distance, and now and then swoops down beside you
static func fly_goal(e, dist: float) -> Vector3:
	var t: Vector3 = e.target.global_position
	var away: Vector3 = Vector3(e.global_position.x - t.x, 0, e.global_position.z - t.z)
	away = away.normalized() if away.length() > 0.1 else Vector3.RIGHT
	if e.kind == "ray":   # wide rounds high up, and now and then a pass right by you: then everyone reaches it
		if fmod(e._weave, RAY_LAP) > RAY_LAP - RAY_LOW:
			return t + away.rotated(Vector3.UP, 0.9 * e.side) * 2.4 + Vector3(0, 1.5, 0)
		var wide: float = STAND["ray"][0] - 3.0
		return t + away.rotated(Vector3.UP, 0.6 * e.side if dist < wide + 5.0 else 0.0) * wide + Vector3(0, RAY_ALT + sin(e._weave * 0.6) * 0.8, 0)
	if fmod(e._weave, FLY_LAP) > FLY_LAP - FLY_LOW:
		return t + away * 1.8 + Vector3(0, 1.2, 0)
	var keep: float = STAND["spitfly"][0] - 2.0
	var turn: float = 0.35 * e.side if dist < keep + 3.0 else 0.0
	return t + away.rotated(Vector3.UP, turn) * keep + Vector3(0, FLY_ALT + sin(e._weave) * 0.6, 0)

# ---------------- Things that land on a spot ----------------
## A circle on the ground; after `delay` it hurts every hero in it, and may leave a pool behind
static func blast(par: Node, at: Vector3, radius: float, delay: float, dmg: float, col: Color, pool_secs: float = 0.0, dps: float = 0.0, who := "") -> void:
	Fx.warn(par, at, radius, col, delay)
	var h := Hazard.new()
	h.at = at
	h.radius = radius
	h.delay = delay
	h.dmg = dmg
	h.col = col
	h.pool = pool_secs
	h.dps = dps
	h.who = who
	par.add_child(h)

class Hazard extends Node:
	var at := Vector3.ZERO
	var radius := 2.0
	var delay := 1.0
	var dmg := 10.0
	var col := Color.WHITE
	var pool := 0.0
	var dps := 0.0
	var who := ""   # (whose it is, for the end screen)
	var _bite := 0.0

	func _hit(amount: float, r: float) -> void:
		for p in Player.living(get_tree()):
			var to: Vector3 = p.global_position - at
			if Vector2(to.x, to.z).length() < r and to.y > -1.5 and to.y < 2.2:
				p._struck_hint = at if Vector2(to.x, to.z).length() > 0.7 else Vector3.INF
				p.hurt(amount, null, who)

	func _physics_process(delta: float) -> void:
		if delay > 0.0:
			delay -= delta
			if delay > 0.0:
				return
			Fx.burst(get_parent(), at + Vector3(0, 0.4, 0), col, 20, 7.0, 0.14)
			Sfx.play("blast", -5.0, 1.0, at)
			_hit(dmg, radius)
			_bite = 0.5
			if pool > 0.0:
				Fx.warn(get_parent(), at, radius * 0.9, col.darkened(0.3), pool)
			else:
				queue_free()
			return
		pool -= delta
		_bite -= delta
		if _bite <= 0.0:
			_bite = 0.5
			_hit(dps * 0.5, radius * 0.9)
		if pool <= 0.0:
			queue_free()
