class_name Fx
extends RefCounted
## Small visual effects: particle bursts, floating damage numbers, hit-stop.

# Finished bursts wait here to be reused instead of being freed and rebuilt each hit
static var _idle: Array = []

static func burst(parent: Node, pos: Vector3, color: Color, amount: int = 10, speed: float = 5.0, size: float = 0.12) -> void:
	if Net.is_host():   # joined players see it too (net.gd)
		Net.fx_all("burst", [pos, color, amount, speed, size])
	var p: CPUParticles3D = null
	# reuse a finished burst under the same parent (others stay in the pool for their own
	# parent; they used to be dropped from it and sat idle in the scene for good)
	var i := _idle.size() - 1
	while i >= 0:
		var c = _idle[i]
		if not is_instance_valid(c):
			_idle.remove_at(i)
		elif c.get_parent() == parent:
			p = c
			_idle.remove_at(i)
			break
		i -= 1
	if p == null:
		p = CPUParticles3D.new()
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
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # tiny glowing sparks
		parent.add_child(p)
		p.finished.connect(func(): _idle.append(p))
	p.amount = amount
	p.initial_velocity_min = speed * 0.5
	p.initial_velocity_max = speed
	var key := "burst|%s|%s" % [size, color.to_html()]
	if not Gfx._meshes.has(key):
		var m := SphereMesh.new()
		m.radius = size
		m.height = size * 2.0
		m.radial_segments = 6
		m.rings = 3
		m.material = Gfx.material(color, true)
		Gfx._meshes[key] = m
	p.mesh = Gfx._meshes[key]
	p.global_position = pos
	p.restart()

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
	l.font_size = font_size
	l.pixel_size = 0.01
	l.modulate = color
	l.outline_size = 12
	l.outline_modulate = Color(0, 0, 0, 0.85)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.shaded = false
	parent.add_child(l)
	l.global_position = pos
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

## Flat glowing sweep (annular sector) that fades out. arc in radians, TAU = full circle.
static func slash(parent: Node, pos: Vector3, yaw: float, radius: float, arc: float, color: Color) -> void:
	if Net.is_host():
		Net.fx_all("slash", [pos, yaw, radius, arc, color])
	var key := "%.2f|%.2f" % [radius, arc]
	if not _arcs.has(key):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var steps := maxi(8, int(arc * 10.0))
		var inner := radius * 0.55
		for i in steps:
			var a0 := -arc * 0.5 + arc * float(i) / steps
			var a1 := -arc * 0.5 + arc * float(i + 1) / steps
			var p0 := Vector3(sin(a0), 0, cos(a0))
			var p1 := Vector3(sin(a1), 0, cos(a1))
			for v in [p0 * inner, p0 * radius, p1 * radius, p0 * inner, p1 * radius, p1 * inner]:
				st.set_normal(Vector3.UP)
				st.add_vertex(v)
		_arcs[key] = st.commit()
	var mi := MeshInstance3D.new()
	mi.mesh = _arcs[key]
	var mkey := "slash|" + color.to_html()
	if not Gfx._mats.has(mkey):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.albedo_color = Color(color.r * 1.6, color.g * 1.6, color.b * 1.6, 0.8)
		Gfx._mats[mkey] = m
	mi.material_override = Gfx._mats[mkey]
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	mi.global_position = pos
	mi.rotation.y = yaw
	var tw := mi.create_tween()
	tw.set_parallel(true)
	tw.tween_property(mi, "rotation:y", yaw + 0.5, 0.18)
	tw.tween_property(mi, "transparency", 1.0, 0.22).from(0.0)
	tw.chain().tween_callback(mi.queue_free)

## A glowing bolt between two points that fades fast (Chain spark)
static func beam(parent: Node, a: Vector3, b: Vector3, color: Color) -> void:
	if Net.is_host():
		Net.fx_all("beam", [a, b, color])
	var len := a.distance_to(b)
	if len < 0.05:
		return
	var mi := MeshInstance3D.new()
	mi.mesh = Gfx.shared_box(Vector3(0.09, 0.09, 1.0))
	mi.material_override = Gfx.material(color, true)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	var up := Vector3.UP if absf((b - a).normalized().y) < 0.99 else Vector3.RIGHT
	mi.global_transform = Transform3D(Basis.looking_at(b - a, up).scaled_local(Vector3(1, 1, len)), (a + b) * 0.5)
	var tw := mi.create_tween()
	tw.tween_property(mi, "transparency", 1.0, 0.25)
	tw.tween_callback(mi.queue_free)
	var q: bool = Net.quiet   # (the beam already shows this on joined screens)
	Net.quiet = true
	burst(parent, b, color, 6, 3.0, 0.06)
	Net.quiet = q

## Ring that races outward along the floor (slams, bursts)
static var _ring_mesh: TorusMesh   # one shared ring (it was rebuilt for every shockwave)
## A warning circle on the ground: a glowing rim and a faint fill that stays `secs` seconds
## (boss attacks about to land there, and spore pools). Shown on joined screens too.
static func warn(parent: Node, pos: Vector3, radius: float, color: Color, secs: float) -> void:
	if Net.is_host():
		Net.fx_all("warn", [pos, radius, color, secs])
	var root := Node3D.new()
	parent.add_child(root)
	root.global_position = pos + Vector3(0, 0.04, 0)
	var rim := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = radius - 0.12
	tm.outer_radius = radius
	tm.rings = 40
	tm.ring_segments = 4
	rim.mesh = tm
	rim.scale.y = 0.2
	rim.material_override = Gfx.material(color, true)
	rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(rim)
	var fill := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = 0.02
	cm.radial_segments = 32
	fill.mesh = cm
	var fm := StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fm.albedo_color = Color(color, 0.22)
	fill.material_override = fm
	fill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(fill)
	var tw := root.create_tween()
	tw.tween_property(fill, "scale", Vector3.ONE, minf(secs, 1.2)).from(Vector3(0.1, 1.0, 0.1))
	tw.tween_interval(maxf(secs - 1.2, 0.0))
	tw.tween_property(root, "scale", Vector3(1.0, 0.0, 1.0), 0.15)
	tw.tween_callback(root.queue_free)

static func shockwave(parent: Node, pos: Vector3, radius: float, color: Color) -> void:
	if Net.is_host():
		Net.fx_all("shockwave", [pos, radius, color])
	if _ring_mesh == null:
		_ring_mesh = TorusMesh.new()
		_ring_mesh.inner_radius = 0.85
		_ring_mesh.outer_radius = 1.0
		_ring_mesh.rings = 32
		_ring_mesh.ring_segments = 4
	var mi := MeshInstance3D.new()
	mi.mesh = _ring_mesh
	mi.material_override = Gfx.material(color, true)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	mi.global_position = pos
	var tw := mi.create_tween()
	tw.set_parallel(true)
	tw.tween_property(mi, "scale", Vector3(radius, 0.3, radius), 0.25).from(Vector3(0.3, 0.3, 0.3))
	tw.tween_property(mi, "transparency", 1.0, 0.3).set_delay(0.05)
	tw.chain().tween_callback(mi.queue_free)
	burst(parent, pos + Vector3(0, 0.3, 0), color, 14, 6.0, 0.1)
