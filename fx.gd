class_name Fx
extends RefCounted
## Small visual effects: particle bursts, floating damage numbers, hit-stop.

# Finished bursts wait here to be reused instead of being freed and rebuilt each hit: look and particle
# count -> bursts. (Giving one another mesh waits for the graphics card to send its old particles
# back: 2-4 ms.)
static var _idle := {}

const FAN := 48.0   # how wide sparks spray that fly one way

## The bursts a crowd uses most, made before the run (many at once when a big hit lands)
static func ready_bursts(main: Node) -> void:
	for b: Array in [[6, 0.07, 30], [18, 0.1, 16], [10, 0.12, 8]]:   # hits, deaths, arrivals
		var free: Array = _idle.get_or_add(_burst_key(DungeonTheme.c("hit"), _sparks(b[0]), b[1]), [])
		for i in b[2]:
			free.append(_new_burst(main, DungeonTheme.c("hit"), _sparks(b[0]), b[1], free))

static func _sparks(amount: int) -> int:   # (F: fewer)
	return amount if Settings.get_value("fancy_fx") else maxi(3, amount / 2)

static func _burst_key(color: Color, amount: int, size: float) -> String:
	return "burst|%s|%s|%d" % [size, color.to_html(), amount]

static func _new_burst(parent: Node, color: Color, amount: int, size: float, home: Array) -> CPUParticles3D:
	# bright colours fly as thin sparks along their path, dull ones (dust, bark) as soft clouds
	var dust := color.v < 0.8 and color.s < 0.55
	var p := CPUParticles3D.new()
	p.emitting = false
	p.mesh = mote_mesh(size * 2.6, size * 2.6) if dust else mote_mesh(size * 1.0, size * 2.6)
	p.material_override = _dust_mat(color) if dust else mote_mat(color)
	p.particle_flag_align_y = not dust
	p.amount = amount
	p.one_shot = true
	p.lifetime = 0.55
	p.explosiveness = 1.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.2
	p.direction = Vector3(0, 1, 0)
	p.spread = 180.0
	p.gravity = Vector3(0, -9.0, 0)
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.3
	p.scale_amount_curve = _shrink()   # they burn out instead of vanishing
	if dust:   # (a cloud spreads, slows and thins out)
		p.scale_amount_curve = _swell()
		p.color_ramp = _thin()
		p.lifetime = 0.8
		p.gravity = Vector3(0, -1.2, 0)
		p.damping_min = 4.0
		p.damping_max = 7.0
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # tiny glowing sparks
	parent.add_child(p)
	p.finished.connect(func(): home.append(p))
	return p

static func burst(parent: Node, pos: Vector3, color: Color, amount: int = 10, speed: float = 5.0, size: float = 0.12, way := Vector3.ZERO) -> void:
	if Net.is_host():   # joined players see it too (net.gd)
		Net.fx_all("burst", [pos, color, amount, speed, size, way])
	var p: CPUParticles3D = null
	amount = _sparks(amount)
	# reuse a finished burst under the same parent (others stay in the pool for their own
	# parent; they used to be dropped from it and sat idle in the scene for good)
	var free: Array = _idle.get_or_add(_burst_key(color, amount, size), [])
	var i := free.size() - 1
	while i >= 0:
		var c = free[i]
		if not is_instance_valid(c):
			free.remove_at(i)
		elif c.get_parent() == parent:
			p = c
			free.remove_at(i)
			break
		i -= 1
	if p == null:
		p = _new_burst(parent, color, amount, size, free)
	p.initial_velocity_min = speed * 0.5
	p.initial_velocity_max = speed
	p.direction = Vector3.UP if way == Vector3.ZERO else way   # (a blow sprays them the way it went, 2026-12-26)
	p.spread = 180.0 if way == Vector3.ZERO else FAN
	p.global_position = pos
	p.restart()

## A soft glowing card for sparks and motes (shaders/mote.gdshader): half its width, half its length
static func mote_mesh(wide: float, long: float) -> QuadMesh:
	var key := "mote|%s|%s" % [wide, long]
	if not Gfx._meshes.has(key):
		var q := QuadMesh.new()
		q.size = Vector2(wide, long) * 2.0
		Gfx._meshes[key] = q
	return Gfx._meshes[key]

static var _swelling: Curve
static func _swell() -> Curve:
	if _swelling == null:
		_swelling = Curve.new()
		_swelling.add_point(Vector2(0, 0.45))
		_swelling.add_point(Vector2(1, 1.0))
	return _swelling

static var _thinning: Gradient
static func _thin() -> Gradient:
	if _thinning == null:
		_thinning = Gradient.new()
		_thinning.colors = PackedColorArray([Color(1, 1, 1, 0.85), Color(1, 1, 1, 0.0)])
	return _thinning

static func _dust_mat(color: Color) -> ShaderMaterial:
	var key := "dust|" + color.to_html()
	if not Gfx._mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/dust.gdshader")
		m.set_shader_parameter("color", color)
		Gfx._mats[key] = m
	return Gfx._mats[key]

static func mote_mat(color: Color) -> ShaderMaterial:
	var key := "mote|" + color.to_html()
	if not Gfx._mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/mote.gdshader")
		m.set_shader_parameter("color", color)
		Gfx._mats[key] = m
	return Gfx._mats[key]

static var _shrink_curve: Curve
static func _shrink() -> Curve:
	if _shrink_curve == null:
		_shrink_curve = Curve.new()
		_shrink_curve.add_point(Vector2(0, 1))
		_shrink_curve.add_point(Vector2(0.45, 0.8))
		_shrink_curve.add_point(Vector2(1, 0))
	return _shrink_curve

## Damage you deal is stored in small units (a basic shot is about 0.7). Everything the player
## reads (hit numbers, hero stats, ability text) shows it times DMG_SHOWN so hits are whole
## numbers ("8", not "0.8"). Display only: no balance number changes.
const DMG_SHOWN := 10.0
static func dmg_text(amount: float) -> String:
	return str(maxi(1, roundi(amount * DMG_SHOWN)))

static func popup(parent: Node, pos: Vector3, text: String, color: Color, font_size: int = 44, hold: float = 0.0) -> void:
	if Net.is_host():
		Net.fx_all("popup", [pos, text, color, font_size, hold])
	var l := Label3D.new()
	l.text = text
	l.font = preload("res://mush_ui.gd").font()
	l.font_size = roundi(font_size * 0.78) if text.is_valid_int() else font_size   # (plain hits: there are lots of them)
	l.pixel_size = 0.01
	l.modulate = color
	l.outline_size = 12
	l.outline_modulate = Color(0, 0, 0, 0.85)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.shaded = false
	parent.add_child(l)
	l.global_position = pos
	var eye := parent.get_viewport().get_camera_3d()
	if eye != null:   # (right in front of the camera they covered half the screen)
		l.pixel_size *= clampf(-(eye.global_transform.affine_inverse() * pos).z / 9.0, 0.06, 1.0)   # (depth, and small enough for a camera squeezed against a wall)
	var tw := l.create_tween()
	tw.set_parallel(true)
	tw.tween_property(l, "position:y", l.position.y + 1.6, 0.7 + hold)
	tw.tween_property(l, "modulate:a", 0.0, 0.45).set_delay(0.25 + hold)
	tw.chain().tween_callback(l.queue_free)

# Brief slow-motion freeze for big moments
static func hitstop(tree: SceneTree, duration: float = 0.07) -> void:
	if tree.get_nodes_in_group("player").size() > 1:
		return   # co-op: slowing the whole game for one hero's big moment would slow everyone's
	Engine.time_scale = 0.15
	tree.create_timer(duration, true, false, true).timeout.connect(func(): Engine.time_scale = 1.0)

# ---------------- Melee and area effects (hero weapons) ----------------
static var _arcs: Dictionary = {}

## Flat glowing sweep (annular sector) that fades out: a sharp bright edge, clear towards the hero
## and towards the end it started from, so you can see the enemies through it. arc in radians, TAU = full circle.
static func slash(parent: Node, pos: Vector3, yaw: float, radius: float, arc: float, color: Color) -> void:
	if Net.is_host():
		Net.fx_all("slash", [pos, yaw, radius, arc, color])
	var key := "%.2f|%.2f" % [radius, arc]
	if not _arcs.has(key):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var steps := maxi(8, int(arc * 10.0))
		var inner := radius * 0.55
		var full := arc > TAU - 0.05
		for i in steps:
			var a0 := -arc * 0.5 + arc * float(i) / steps
			var a1 := -arc * 0.5 + arc * float(i + 1) / steps
			var p0 := Vector3(sin(a0), 0, cos(a0))
			var p1 := Vector3(sin(a1), 0, cos(a1))
			var k0 := 1.0 if full else pow(float(i) / steps, 1.3)
			var k1 := 1.0 if full else pow(float(i + 1) / steps, 1.3)
			for band: Array in [[inner, 0.0, radius * 0.93, 0.42], [radius * 0.93, 1.0, radius, 0.75]]:   # soft body, bright edge
				for v: Array in [[p0, 0, k0], [p0, 2, k0], [p1, 2, k1], [p0, 0, k0], [p1, 2, k1], [p1, 0, k1]]:
					st.set_normal(Vector3.UP)
					st.set_color(Color(1, 1, 1, float(band[int(v[1]) + 1]) * float(v[2])))
					st.add_vertex((v[0] as Vector3) * float(band[v[1]]))
		_arcs[key] = st.commit()
	var mi := MeshInstance3D.new()
	mi.mesh = _arcs[key]
	mi.material_override = ItemKit.light_mat(color, 1.25)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	mi.global_position = pos
	mi.rotation.y = yaw
	var tw := mi.create_tween()
	tw.set_parallel(true)
	# whips round and settles, then goes (2026-12-26: it slid round evenly while it faded)
	tw.tween_property(mi, "rotation:y", yaw + 0.12, 0.13).from(yaw - 0.75).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(mi, "scale", Vector3.ONE, 0.10).from(Vector3(0.82, 1.0, 0.82)).set_ease(Tween.EASE_OUT)
	tw.tween_property(mi, "transparency", 1.0, 0.15).from(0.0).set_delay(0.05)
	tw.chain().tween_callback(mi.queue_free)

## A glowing bolt between two points that fades fast (Chain spark)
static func beam(parent: Node, a: Vector3, b: Vector3, color: Color) -> void:
	if Net.is_host():
		Net.fx_all("beam", [a, b, color])
	var len := a.distance_to(b)
	if len < 0.05:
		return
	var mi := MeshInstance3D.new()
	mi.mesh = _bolt_mesh()
	mi.material_override = ItemKit.spark_mat(color, 1.5)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	var up := Vector3.UP if absf((b - a).normalized().y) < 0.99 else Vector3.RIGHT
	mi.global_transform = Transform3D(Basis.looking_at(b - a, up).scaled_local(Vector3(1, 1, len)), (a + b) * 0.5)
	var tw := mi.create_tween()
	var thin := Transform3D(mi.global_transform.basis.scaled_local(Vector3(0.05, 0.05, 1.0)), mi.global_position)
	tw.tween_property(mi, "global_transform", thin, 0.22).set_ease(Tween.EASE_IN)   # narrows away
	tw.tween_callback(mi.queue_free)
	var q: bool = Net.quiet   # (the beam already shows this on joined screens)
	Net.quiet = true
	burst(parent, b, color, 6, 3.0, 0.06)
	Net.quiet = q

## Ring that races outward along the floor (slams, bursts)
static var _ring_mesh: ArrayMesh   # one shared ring (it was rebuilt for every shockwave)
## A warning circle on the ground: a glowing rim and a fill, for `secs` seconds
## (boss attacks about to land there, and spore pools). Shown on joined screens too.
static func warn(parent: Node, pos: Vector3, radius: float, color: Color, secs: float) -> void:
	if Net.is_host():
		Net.fx_all("warn", [pos, radius, color, secs])
	var root := Node3D.new()
	parent.add_child(root)
	root.global_position = pos + Vector3(0, 0.04, 0)
	# always a hot rim (shaders/zone.gdshader): nothing the heroes do looks like it. For a blow about
	# to land the front reaches the rim as it lands; a pool that stays is full at once.
	var z := ItemKit.zone(radius, color, false)
	root.add_child(z)
	var m: ShaderMaterial = z.material_override
	var tw := root.create_tween()
	if secs <= 2.5:
		tw.tween_method(func(k: float): m.set_shader_parameter("grow", k), 0.05, 0.99, secs)
		tw.tween_callback(_thorns.bind(parent, pos, radius, color))
		tw.tween_method(func(k: float): m.set_shader_parameter("scar", k), 0.01, 1.0, 0.8)
		tw.tween_callback(root.queue_free)
		return
	else:
		tw.tween_method(func(k: float): m.set_shader_parameter("fade", k), 0.0, 1.0, 0.2)
		tw.tween_interval(secs - 0.2)
	tw.tween_method(func(k: float): m.set_shader_parameter("fade", k), 1.0, 0.0, 0.15)
	tw.tween_callback(root.queue_free)

## It lands: thorns of root and stone burst up in a ring, leaning out, and sink away again (every screen does this by itself,
## at the end of its own warning)
static var _crown: Array = []   # a few shapes, shared
static var _up := 0
static func _thorns(parent: Node, pos: Vector3, radius: float, color: Color) -> void:
	if not is_instance_valid(parent) or _up >= 28:   # (a whole field of them going off: enough to see)
		return
	while _crown.size() < 3:
		_crown.append(_crown_mesh(_crown.size()))
	var mi := MeshInstance3D.new()
	mi.mesh = _crown[randi() % 3]
	mi.material_override = _burst_mat()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-1.3, -0.2, -1.3), Vector3(2.6, 1.6, 2.6))
	parent.add_child(mi)
	mi.global_position = pos
	mi.rotation.y = randf() * TAU
	mi.scale = Vector3(radius, clampf(radius * 0.55, 0.7, 2.1), radius)
	mi.set_instance_shader_parameter("tone", color)
	_up += 1
	mi.tree_exited.connect(func(): _up -= 1)
	var tw := mi.create_tween()
	tw.tween_method(func(k: float): mi.set_instance_shader_parameter("age", k), 0.0, 1.0, 0.75)
	tw.tween_callback(mi.queue_free)
	var q: bool = Net.quiet   # (joined screens do this themselves)
	Net.quiet = true
	burst(parent, pos + Vector3(0, 0.3, 0), Color(0.34, 0.28, 0.22), 10, 4.0 + radius, 0.2)
	Net.quiet = q

static var _bmat: ShaderMaterial
static func _burst_mat() -> ShaderMaterial:
	if _bmat == null:
		_bmat = ShaderMaterial.new()
		_bmat.shader = load("res://shaders/ground_burst.gdshader")
	return _bmat

## One thorn into st: from `at`, `high` tall, `thick` at its foot, bending towards `out`. late 0..1: when it comes up
static func _thorn(st: SurfaceTool, at: Vector3, out: Vector3, high: float, thick: float, bend: float, late: float, thin: float = 1.0) -> void:   # thin: squeezed along z (the mesh is stretched that way)
	var rows := []
	for i in 5:
		var k := i / 4.0
		rows.append([at + Vector3(0, high * (k - 0.12 * bend * k * k), 0) + out * bend * k * k, thick * (1.0 - k) * (1.0 + 0.25 * sin(k * 9.0 + at.x * 20.0)), k])
	for i in 4:
		for s in 5:
			for c: Array in [[i, s], [i + 1, s], [i + 1, s + 1], [i, s], [i + 1, s + 1], [i, s + 1]]:
				var a: float = (int(c[1]) % 5) * TAU / 5.0
				var row: Array = rows[c[0]]
				var d := Vector3(cos(a), 0, sin(a))
				st.set_normal((d + Vector3(0, 0.25, 0)).normalized())
				st.set_uv(Vector2(late, row[2]))
				st.set_uv2(Vector2(high, 0))
				st.add_vertex(row[0] + d * Vector3(1, 1, thin) * row[1])

static func _crown_mesh(n: int) -> ArrayMesh:
	var r := RandomNumberGenerator.new()
	r.seed = 40 + n
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 13:   # the wreath
		var a := (i + r.randf_range(-0.3, 0.3)) * TAU / 13.0
		var d := Vector3(cos(a), 0, sin(a))
		_thorn(st, d * r.randf_range(0.66, 0.84), d, r.randf_range(0.55, 1.0), r.randf_range(0.045, 0.085), r.randf_range(0.10, 0.28), r.randf_range(0.3, 0.55))
	for i in 7:    # ...and the first ones, in the middle
		var a := (i + r.randf_range(-0.4, 0.4)) * TAU / 7.0
		var d := Vector3(cos(a), 0, sin(a))
		_thorn(st, d * r.randf_range(0.18, 0.46), d, r.randf_range(0.4, 0.8), r.randf_range(0.04, 0.07), r.randf_range(0.05, 0.2), r.randf_range(0.0, 0.2))
	return st.commit()

## The ground torn open from `from` along `way`: a crack runs out for `secs`, then slabs and thorns break up along it,
## nearest first. Looks only (boss_arts.gd rip hurts). Shown on joined screens too.
static var _ridge: Array = []
const RIP_BREAK := 0.45   # how long the breaking takes to run from one end to the other
static func rip(parent: Node, from: Vector3, way: Vector3, far: float, wide: float, color: Color, secs: float, stay: float = 0.0) -> void:   # stay: it stands open and seeps this long
	if Net.is_host():
		Net.fx_all("rip", [from, way, far, wide, color, secs, stay])
	while _ridge.size() < 3:
		_ridge.append(_ridge_mesh(_ridge.size()))
	var root := Node3D.new()
	parent.add_child(root)
	root.global_position = from + Vector3(0, 0.05, 0)
	root.rotation.y = atan2(way.x, way.z)
	var flat := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(1, 1)
	pm.center_offset = Vector3(0, 0, 0.5)
	flat.mesh = pm
	flat.scale = Vector3(wide * 2.0, 1, far)
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/rip.gdshader")
	m.set_shader_parameter("color", color)
	m.set_shader_parameter("size", Vector2(wide * 2.0, far))
	m.set_shader_parameter("seed", randf() * 40.0)
	flat.material_override = m
	flat.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(flat)
	var mi := MeshInstance3D.new()
	mi.mesh = _ridge[randi() % 3]
	mi.material_override = _burst_mat()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.scale = Vector3(wide, clampf(wide * 1.1, 0.8, 1.9), far)
	mi.visible = false
	root.add_child(mi)
	mi.set_instance_shader_parameter("tone", color)
	mi.set_instance_shader_parameter("run", 1.0)
	var tw := root.create_tween()
	tw.tween_method(func(k: float): m.set_shader_parameter("grow", k), 0.0, 1.0, secs)
	tw.tween_callback(func(): mi.visible = true)
	tw.tween_method(func(k: float): mi.set_instance_shader_parameter("age", k); m.set_shader_parameter("open", minf(1.0, k * 2.6)); m.set_shader_parameter("fade", 1.0 - smoothstep(0.7, 1.0, k) if stay <= 0.0 else 1.0), 0.0, 1.0, RIP_BREAK * 2.6)
	if stay > 0.0:
		tw.parallel().tween_method(func(k: float): m.set_shader_parameter("seep", k), 0.0, 1.0, RIP_BREAK * 1.6)
		tw.tween_interval(maxf(0.05, stay - RIP_BREAK * 1.6))
		tw.tween_method(func(k: float): m.set_shader_parameter("fade", k), 1.0, 0.0, 0.35)
	tw.tween_callback(root.queue_free)

static func _ridge_mesh(n: int) -> ArrayMesh:
	var r := RandomNumberGenerator.new()
	r.seed = 90 + n
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 26:
		var k := (i + r.randf()) / 26.0
		var side := 1.0 if i % 2 == 0 else -1.0
		var d := Vector3(side, 0, 0)
		_thorn(st, Vector3(side * r.randf_range(0.25, 0.62), 0, k), d, r.randf_range(0.45, 1.0) * (1.0 - 0.35 * k), r.randf_range(0.09, 0.17), r.randf_range(0.15, 0.45), k, 0.1)
	return st.commit()

## A thin straight line that stays `secs` seconds: where a sniper aims
static func aim(parent: Node, a: Vector3, b: Vector3, color: Color, secs: float, width: float) -> void:
	if Net.is_host():
		Net.fx_all("aim", [a, b, color, secs, width])
	var len := a.distance_to(b)
	if len < 0.1:
		return
	var mi := MeshInstance3D.new()
	mi.mesh = Gfx.shared_box(Vector3(1, 1, 1))
	mi.material_override = ItemKit.spark_mat(color, 1.3)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	var up := Vector3.UP if absf((b - a).normalized().y) < 0.99 else Vector3.RIGHT
	mi.global_transform = Transform3D(Basis.looking_at(b - a, up).scaled_local(Vector3(width, width, len)), (a + b) * 0.5)
	var tw := mi.create_tween()
	tw.tween_interval(secs)
	tw.tween_callback(mi.queue_free)

## A ball of light swelling for `secs` seconds: something is about to be fired from here
static func charge(parent: Node, pos: Vector3, size: float, color: Color, secs: float) -> void:
	if Net.is_host():
		Net.fx_all("charge", [pos, size, color, secs])
	var mi := MeshInstance3D.new()
	mi.mesh = Gfx.shared_sphere(1.0, 24, 12)
	mi.material_override = _charge_mat(color)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	mi.global_position = pos
	var tw := mi.create_tween()
	tw.tween_property(mi, "scale", Vector3.ONE * size * 1.15, secs).from(Vector3.ONE * 0.05).set_ease(Tween.EASE_IN)
	tw.tween_property(mi, "scale", Vector3.ONE * 0.01, 0.08)
	tw.tween_callback(mi.queue_free)

## A shell flying a high arc from a to b in `secs` seconds (looks only: the landing is a Hazard)
static func lob(parent: Node, a: Vector3, b: Vector3, color: Color, secs: float) -> void:
	if Net.is_host():
		Net.fx_all("lob", [a, b, color, secs])
	var mi := ItemKit.make("shell", Color.WHITE, 1.1, 0.1)   # a lumpy spore shell, tumbling
	if mi == null:
		mi = Gfx.part(Gfx.shared_sphere(0.35, 12, 6), color, Vector3.ZERO, true)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.add_child(Projectile._trail(color, 14, 0.45, -1.0))
	parent.add_child(mi)
	mi.global_position = a
	var high := 5.0 + a.distance_to(b) * 0.2
	var tw := mi.create_tween()
	tw.tween_method(func(t: float): mi.global_position = a.lerp(b, t) + Vector3(0, 4.0 * t * (1.0 - t) * high, 0); mi.rotation = Vector3(t * 9.0, t * 5.0, 0), 0.0, 1.0, secs)
	tw.tween_callback(mi.queue_free)

static func shockwave(parent: Node, pos: Vector3, radius: float, color: Color) -> void:
	if Net.is_host():
		Net.fx_all("shockwave", [pos, radius, color])
	if _ring_mesh == null:
		_ring_mesh = _shock_mesh()
	var mi := MeshInstance3D.new()
	mi.mesh = _ring_mesh
	mi.material_override = ItemKit.light_mat(color, 1.3)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	mi.global_position = pos
	var tw := mi.create_tween()
	tw.set_parallel(true)
	tw.tween_property(mi, "scale", Vector3(radius, 1.0, radius), 0.25).from(Vector3(0.3, 1.0, 0.3)).set_ease(Tween.EASE_OUT)
	tw.tween_property(mi, "transparency", 1.0, 0.3).set_delay(0.05)
	tw.chain().tween_callback(mi.queue_free)
	burst(parent, pos + Vector3(0, 0.3, 0), color, 14, 6.0, 0.1)

## A thin bright front with a soft wake behind it, and a low upright lip so it shows from the side
static func _shock_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := [[0.62, 0.0, 0.0], [0.93, 0.0, 0.38], [0.965, 0.03, 1.0], [1.0, 0.0, 0.9], [1.0, 0.28, 0.0]]   # radius, height, strength
	for i in 40:
		var a := i * TAU / 40.0
		var b := (i + 1) * TAU / 40.0
		for r in rows.size() - 1:
			for c: Array in [[a, r], [a, r + 1], [b, r + 1], [a, r], [b, r + 1], [b, r]]:
				var row: Array = rows[c[1]]
				st.set_color(Color(1, 1, 1, row[2]))
				st.add_vertex(Vector3(cos(c[0]) * row[0], row[1], sin(c[0]) * row[0]))
	return st.commit()

## A four-sided spindle 1 long, thick in the middle (bolts of light)
static var _bolt: ArrayMesh
static func _bolt_mesh() -> ArrayMesh:
	if _bolt == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var mid := [Vector3(0.055, 0, 0.1), Vector3(0, 0.055, 0.1), Vector3(-0.055, 0, 0.1), Vector3(0, -0.055, 0.1)]
		for k in 4:
			for v: Vector3 in [Vector3(0, 0, 0.5), mid[k], mid[(k + 1) % 4], Vector3(0, 0, -0.5), mid[(k + 1) % 4], mid[k]]:
				st.add_vertex(v)
		_bolt = st.commit()
	return _bolt

static func _charge_mat(color: Color) -> ShaderMaterial:
	var key := "charge|" + color.to_html()
	if not Gfx._mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/charge.gdshader")
		m.set_shader_parameter("color", color)
		Gfx._mats[key] = m
	return Gfx._mats[key]
