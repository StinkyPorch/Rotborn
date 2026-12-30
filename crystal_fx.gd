extends RefCounted
## What the Crystal Warden's and the Lantern Keeper's blows leave in the world (2026-12-26): crystals and bone hands that
## burst out of the floor, splinters, rising motes and a flash of light. Every screen makes its own from its own copy
## of the boss (boss_motion.gd cues, boss_beam.gd): nothing here goes over the network or hurts anyone.
## Models: models/enemies/boss_bits.glb (tools/blender/boss_bits.py). Everything is kept and used again.

const FILE := "res://models/enemies/boss_bits.glb"
const BLUE := Color(0.35, 0.68, 1.0)
const SOUL := Color(0.4, 1.0, 0.7)
const MOST := 48          # things standing in the floor at once
static var _meshes := {}
static var _mats := {}
static var _grown: Array = []       # [node, free, its tween]
static var _puffs := {}             # look -> particles not in use
static var _lamps: Array = []

static func mesh(id: String) -> Mesh:
	if _meshes.is_empty() and ResourceLoader.exists(FILE):
		var s: Node = (load(FILE) as PackedScene).instantiate()
		for mi: MeshInstance3D in s.find_children("*", "MeshInstance3D", true, false):
			_meshes[String(mi.name)] = mi.mesh
		s.free()
	return _meshes.get(id)

static func mat(blue: bool) -> ShaderMaterial:
	if not _mats.has(blue):
		var x := ShaderMaterial.new()
		x.shader = load("res://shaders/hero_grown.gdshader")
		x.set_shader_parameter("hero", Color(0.7, 0.9, 1.0) if blue else Color(0.5, 1.0, 0.75))
		x.set_shader_parameter("rough", 0.25 if blue else 0.7)
		_mats[blue] = x
	return _mats[blue]

## Out of the floor in `up` seconds, stands `hold`, sinks again
static func grow(id: String, at: Vector3, size: float, yaw: float, up: float, hold: float) -> void:
	var main := _main()
	if main == null:
		return
	var slot: Array = []
	for i in range(_grown.size() - 1, -1, -1):
		if not is_instance_valid(_grown[i][0]):
			_grown.remove_at(i)
		elif _grown[i][1] and slot.is_empty():
			slot = _grown[i]
	if slot.is_empty():
		if _grown.size() >= MOST:
			return
		var mi := MeshInstance3D.new()
		mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		main.add_child(mi)
		slot = [mi, true]
		_grown.append(slot)
	var n: MeshInstance3D = slot[0]
	slot[1] = false
	n.mesh = mesh(id)
	n.material_override = mat(id != "hand")
	n.visible = true
	var full := Vector3(size, size, size)
	n.global_transform = Transform3D(Basis(Vector3.UP, yaw).scaled(full * Vector3(0.6, 0.05, 0.6)), at)
	var tw := n.create_tween()
	tw.tween_property(n, "scale", full * Vector3(1.0, 1.12, 1.0), up).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(n, "scale", full, 0.1)
	tw.tween_interval(hold)
	tw.tween_property(n, "scale", full * Vector3(0.75, 0.02, 0.75), 0.28).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.tween_callback(func():
		n.visible = false
		slot[1] = true)

## Splinters (blue) or bits of bone and light flying off
static func shards(at: Vector3, n: int, speed: float, size := 1.0, blue := true) -> void:
	var p := _puff("shards%d|%s|%.1f" % [n, blue, size], func():
		var x := _particles(n, 0.95, mesh("shard"), mat(blue))
		x.gravity = Vector3(0, -15, 0)
		x.angular_velocity_min = -420.0
		x.angular_velocity_max = 420.0
		x.angle_max = 360.0
		x.scale_amount_min = 0.55 * size
		x.scale_amount_max = 1.5 * size
		x.particle_flag_align_y = true
		return x)
	if p != null:
		p.initial_velocity_min = speed * 0.45
		p.initial_velocity_max = speed
		p.global_position = at
		p.restart()

## Lights that drift up out of a circle
static func motes(at: Vector3, n: int, r: float, rise: float, col := SOUL) -> void:
	var p := _puff("motes%d|%s" % [n, col.to_html()], func():
		var x := _particles(n, 1.3, Gfx.shared_sphere(0.05), ItemKit.spark_mat(col, 1.6))
		x.explosiveness = 0.75
		x.gravity = Vector3(0, 1.6, 0)
		x.spread = 28.0
		x.damping_min = 0.6
		x.damping_max = 1.6
		return x)
	if p != null:
		p.emission_sphere_radius = r
		p.initial_velocity_min = rise * 0.4
		p.initial_velocity_max = rise
		p.global_position = at
		p.restart()

static func _particles(n: int, life: float, what: Mesh, look: Material) -> CPUParticles3D:
	var x := CPUParticles3D.new()
	x.emitting = false
	x.one_shot = true
	x.amount = n
	x.lifetime = life
	x.explosiveness = 1.0
	x.mesh = what
	x.material_override = look
	x.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	x.emission_sphere_radius = 0.25
	x.direction = Vector3.UP
	x.spread = 75.0
	x.scale_amount_curve = Fx._shrink()
	x.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return x

static func _puff(key: String, make: Callable) -> CPUParticles3D:
	var main := _main()
	if main == null:
		return null
	var free: Array = _puffs.get_or_add(key, [])
	while not free.is_empty():
		var p = free.pop_back()
		if is_instance_valid(p) and p.is_inside_tree():
			return p
	var x: CPUParticles3D = make.call()
	main.add_child(x)
	x.finished.connect(func(): free.append(x))
	return x

## A flash of light on the ground and on everyone near (three at most, no shadows)
static func light(at: Vector3, col: Color, energy: float, reach: float, secs: float) -> void:
	var main := _main()
	if main == null:
		return
	_lamps = _lamps.filter(func(l): return is_instance_valid(l))
	var l: OmniLight3D = null
	for x: OmniLight3D in _lamps:
		if not x.visible:
			l = x
	if l == null:
		if _lamps.size() >= 3:
			return
		l = OmniLight3D.new()
		l.shadow_enabled = false
		main.add_child(l)
		_lamps.append(l)
	l.visible = true
	l.global_position = at
	l.light_color = col
	l.omni_range = reach
	l.light_energy = energy * 0.6
	var tw := l.create_tween()
	tw.tween_property(l, "light_energy", 0.0, secs).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_callback(func(): l.visible = false)

static func dust(at: Vector3, n: int, speed: float) -> void:
	_quiet(func(main): Fx.burst(main, at, DungeonTheme.c("floor_a").lightened(0.15), n, speed, 0.17))

static func sparks(at: Vector3, col: Color, n: int, speed: float) -> void:
	_quiet(func(main): Fx.burst(main, at, col, n, speed, 0.14))

static func ring(at: Vector3, r: float, col: Color) -> void:
	_quiet(func(main): Fx.shockwave(main, at, r, col))

static func sound(id: String, db: float, pitch: float, at := Vector3.INF) -> void:
	_quiet(func(_main): Sfx.play(id, db, pitch, at))

## The boss is on every screen, so each makes its own: nothing is sent
static func _quiet(what: Callable) -> void:
	var main := _main()
	if main == null:
		return
	var q: bool = Net.quiet
	Net.quiet = true
	what.call(main)
	Net.quiet = q

static func _main() -> Node:
	var s := (Engine.get_main_loop() as SceneTree).current_scene
	return s if s != null and s.get("rounds") != null else null

## Drawn once behind the loading screen (warmup.gd)
static func warm(stage: Node3D) -> void:
	for id in ["post", "hand"]:
		if mesh(id) != null:
			var mi := MeshInstance3D.new()
			mi.mesh = mesh(id)
			mi.material_override = mat(id != "hand")
			stage.add_child(mi)
	for blue in [true, false]:
		shards(stage.global_position, 10, 3.0, 1.0, blue)
	motes(stage.global_position, 12, 0.5, 2.0)
