extends RefCounted
## What the broken ring, the area rules, the finds and the rot look like (2026-12-23). Looks only: what you
## bump into is made in ledge.gd and map_finds.gd, and its sizes must stay as they are.
## `into` is the Ledge where a piece belongs to it (still parts go in into.fixed and are merged), else the
## node to fill. `at` is the middle of the walkable top for caps, the floor for everything else.
## area: 0 Old Ruins, 1 Ember Grove, 2 Crystal Garden, 3 Glow Marsh.

const CAPS := [Color(0.42, 0.56, 0.24), Color(0.74, 0.36, 0.18), Color(0.52, 0.32, 0.68), Color(0.2, 0.46, 0.56)]
const Models := preload("res://ring_models.gd")   # the Blender models (2026-12-23); the shapes below are for when they're missing
const Crystals := preload("res://crystal_fx.gd")   # (its pool of particles)
const EMBER := Color(1.0, 0.5, 0.18)
const PUFF_R := 2.7

static func cap(into: Ledge, at: Vector3, r: float, area: int, stem: bool) -> void:
	if Models.cap(into.fixed, at, r, area, stem):
		for k in 5:   # (the same rolls of the map's dice as the plain shapes below)
			randf()
			randf_range(0.2, 0.45)
			randf_range(0.45, 0.8)
		if r > 5.0:
			_lamp(into, at + Vector3(0, 2.3, 0), CAPS[area].lightened(0.3), 1.8, 13.0)
		return
	var col: Color = CAPS[area].lightened(0.1) if at.y < 6.0 else (CAPS[area].darkened(0.1) if r < 5.0 else CAPS[area])
	var lean := Vector3(r, minf(0.9, r * 0.3), r)
	var dome := Gfx.part(Gfx.sphere(1.0), col, at + Vector3(0, -0.4, 0), false, 0.25, 0.75)
	dome.scale = lean
	into.fixed.add_child(dome)
	var gills := Gfx.part(Gfx.sphere(1.0), col.lightened(0.35).darkened(0.3), at + Vector3(0, -0.75, 0), true)
	gills.scale = lean * Vector3(0.9, 0.7, 0.9)
	into.fixed.add_child(gills)
	var disc := Gfx.part(Gfx.cyl(1.0, 0.08), col.lightened(0.16), at + Vector3(0, -0.03, 0))
	disc.scale = Vector3(r * 0.93, 1.0, r * 0.93)
	into.fixed.add_child(disc)
	for k in 5:   # pale spots, so the edge and size read from far off
		var a := randf() * TAU
		into.fixed.add_child(Gfx.part(Gfx.cyl(randf_range(0.2, 0.45), 0.05), col.lightened(0.5), at + Vector3(cos(a), 0, sin(a)) * r * randf_range(0.45, 0.8) + Vector3(0, 0.02, 0)))
	if stem:
		var sr := clampf(r * 0.2, 0.45, 1.1)
		var sm := CylinderMesh.new()
		sm.top_radius = sr * 0.8
		sm.bottom_radius = sr * 1.35
		sm.height = at.y - 0.5
		sm.radial_segments = 14
		into.fixed.add_child(Gfx.part(sm, Color(0.8, 0.74, 0.62), Vector3(at.x, (at.y - 0.5) * 0.5, at.z)))
	if r > 5.0:
		_lamp(into, at + Vector3(0, 2.3, 0), CAPS[area].lightened(0.3), 1.8, 13.0)

static func _lamp(into: Node3D, at: Vector3, col: Color, energy: float, reach: float) -> void:
	var l: OmniLight3D = into.sc._omni(into, at, col, energy, reach)
	l.shadow_enabled = false

static func ledge_top(into: Ledge, side: int, half: float, mat: Material) -> void:
	var w := Ledge.ARENA - Ledge.FLOOR
	var made := Models.has_places()
	if made:
		Models.place(into, side, mat)
	else:
		var top := MeshInstance3D.new()
		top.mesh = Gfx.box(Vector3(half * 2.0, 0.1, w) if side % 2 == 0 else Vector3(w, 0.1, half * 2.0))
		top.material_override = mat
		top.layers = 1 | Scenery.FLOOR_DECAL_LAYER
		top.position = Ledge.side_point(side, 0, w * 0.5, Ledge.H + 0.01)
		into.add_child(top)
	Models.ledge_edge(into.fixed, side, half)
	var col: Color = CAPS[side].lightened(0.35)
	_lamp(into, Ledge.side_point(side, -7.0, 7.0, Ledge.H + 3.5), col, 1.8, 13.0)
	_lamp(into, Ledge.side_point(side, 7.0, 7.0, Ledge.H + 3.5), col, 1.8, 13.0)
	for k in 5:   # a few things against the back wall
		var p := Ledge.side_point(side, randf_range(-11.0, 11.0), randf_range(10.5, 12.0), Ledge.H)
		var m := CavernFlora.placed(["Mushroom_Common", "Mushroom_RedCap", "Rock_Medium_2"][k % 3], randf_range(1.0, 2.6), p, randf() * TAU)
		if m != null and made:   # (rolled all the same: every screen's dice must agree)
			m.free()
		elif m != null:
			if k % 3 < 2:
				CavernFlora.glow_model(m, col, 0.5)
			into.fixed.add_child(m)

## One solid piece of cliff: a0..a1 along the side, y0..y1 high, d0..d1 deep
static func cliff_part(into: Ledge, side: int, a0: float, a1: float, y0: float, y1: float, d0: float, d1: float) -> void:
	var size := Vector3(a1 - a0, y1 - y0, d1 - d0) if side % 2 == 0 else Vector3(d1 - d0, y1 - y0, a1 - a0)
	into.fixed.add_child(Gfx.part(Gfx.box(size), into.T["wall"], Ledge.side_point(side, (a0 + a1) * 0.5, (d0 + d1) * 0.5, (y0 + y1) * 0.5)))

## Broken rock up the tall cliff from y0 to the roof, so it isn't a flat slab. off: how far behind the
## cliff line (0 = nobody can touch it; behind a ledge each piece gets a solid box)
static func crags(into: Ledge, side: int, a0: float, a1: float, y0: float, off := 0.0) -> void:
	var a := a0
	var top := Scenery.CEILING_Y
	while a < a1:
		var w := randf_range(3.0, 6.5)
		var jut := randf_range(0.4, 2.0)
		var lo := y0 + (0.0 if randf() < 0.55 else randf_range(1.0, 7.0))
		var hi := top if randf() < 0.6 else randf_range(lo + 5.0, top)
		var c := Ledge.side_point(side, minf(a + w * 0.5, a1), off - jut * 0.5 + 0.1, (lo + hi) * 0.5)
		var size := Vector3(w, hi - lo, jut) if side % 2 == 0 else Vector3(jut, hi - lo, w)
		var p := Gfx.part(Gfx.box(size), into.T["wall"], c)
		p.rotation.y = randf_range(-0.08, 0.08)
		into.sc._rock_face(p, "Crag" if hi - lo < 11.5 else "Cliff", side, w, hi - lo, jut + 0.2)
		into.fixed.add_child(p)
		if off > 0.0:
			into.solid_box(c, size)
		if randf() < 0.4:
			var f := CavernFlora.placed("Mushroom_Laetiporus", randf_range(1.0, 2.2), Ledge.side_point(side, a + w * 0.5, off - jut * 0.6 + 0.3, randf_range(y0 + 1.0, y0 + 9.0)), 0.0)
			if f != null:
				f.rotation.y = atan2(-Ledge.normal(side).x, -Ledge.normal(side).z)
				CavernFlora.glow_model(f, CavernFlora.palette(into.T), 0.5)
				into.fixed.add_child(f)
		a += w * randf_range(0.8, 1.05)

static func spring(into: Ledge, at: Vector3, _area: int) -> void:
	var col := Color(1.0, 0.45, 0.75)
	if not Models.spring(into, at, col):
		var dome := Gfx.part(Gfx.sphere(1.0), col, at + Vector3(0, 0.12, 0), true)
		dome.scale = Vector3(1.5, 0.32, 1.5)
		into.fixed.add_child(dome)
	var ring := ItemKit.zone(2.0, col, true)
	ring.position = at + Vector3(0, 0.1, 0)
	into.add_child(ring)
	_lamp(into, at + Vector3(0, 1.2, 0), col, 1.0, 6.0)

static func vent(into: Ledge, at: Vector3) -> void:
	if Models.vent(into.fixed, at):
		return
	into.fixed.add_child(Gfx.part(Gfx.cyl(1.9, 0.12), Color(0.35, 0.18, 0.12), at + Vector3(0, 0.03, 0)))
	into.fixed.add_child(Gfx.part(Gfx.cyl(1.3, 0.14), EMBER, at + Vector3(0, 0.05, 0), true))

static func pool(into: Ledge, at: Vector3) -> void:
	var w := MeshInstance3D.new()   # still water with a lit shore: it ends exactly where it stops slowing you
	var flat := PlaneMesh.new()   # (the shader cuts the shore: a disc showed its corners)
	flat.size = Vector2(9.4, 9.4)
	w.mesh = flat
	w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ShaderMaterial.new()
	m.render_priority = -1   # (under warnings and shadows on the ground)
	m.shader = load("res://shaders/water.gdshader")
	m.set_shader_parameter("water_color", Color(0.12, 0.72, 0.80))
	m.set_shader_parameter("glow", 1.7)
	m.set_shader_parameter("edge_radius", 4.6)
	w.material_override = m
	w.position = at + Vector3(0, 0.045, 0)
	into.add_child(w)
	if Models.ok():
		return
	into.fixed.add_child(Gfx.part(Gfx.cyl(4.6, 0.05), Color(0.03, 0.3, 0.36), at + Vector3(0, 0.02, 0), true))
	into.fixed.add_child(Gfx.part(Gfx.cyl(3.3, 0.05), Color(0.05, 0.42, 0.48), at + Vector3(0, 0.03, 0), true))

## A flat cap that floats up on the rot. Fills `into` (it moves); origin = where it lies on the floor.
static func puff(into: Node3D) -> void:
	if Models.puff(into):
		return
	var dome := Gfx.part(Gfx.sphere(1.0), Color(0.82, 0.62, 0.3), Vector3(0, 0.12, 0), false, 0.3, 0.7)
	dome.scale = Vector3(PUFF_R, 0.34, PUFF_R)
	into.add_child(dome)
	for k in 6:
		var a := k * TAU / 6.0
		into.add_child(Gfx.part(Gfx.cyl(0.32, 0.06), Color(1.0, 0.93, 0.7), Vector3(cos(a) * 1.5, 0.4, sin(a) * 1.5), true))

## A small one that only comes up with the rot (map_finds.gd): cool colours, to stand out from the rot and the treasure caps
static func pad(into: Node3D, size: float) -> void:
	if Models.pad(into, size):
		return
	var dome := Gfx.part(Gfx.sphere(1.0), Color(0.3, 0.85, 0.75), Vector3(0, 0.1, 0), false, 0.3, 0.7)
	dome.scale = Vector3(size, 0.3, size)
	into.add_child(dome)

static func ore(into: Node3D) -> void:
	if not Models.ore(into):
		CavernFlora.crystal_cluster(into, Vector3.ZERO, Color(1.0, 0.78, 0.25), 5, 1.7, 0.4)
	_find_lamp(into, Color(1.0, 0.78, 0.25))

## The mother vein: the same crystals grown big, with a ring of young ones round the foot
static func mother_vein(into: Node3D, col: Color) -> void:
	var big := Node3D.new()
	big.scale = Vector3.ONE * 1.7
	into.add_child(big)
	if not Models.ore(big):
		CavernFlora.crystal_cluster(big, Vector3.ZERO, Color(1.0, 0.78, 0.25), 5, 1.7, 0.4)
	for k in 4:
		var a := k * TAU / 4.0 + 0.5
		var s := Node3D.new()
		s.position = Vector3(cos(a), 0, sin(a)) * 1.15
		s.rotation.y = a * 1.7
		s.scale = Vector3.ONE * (0.55 + 0.12 * (k % 2))
		into.add_child(s)
		Models.ore(s)
	_find_lamp(into, col)
	var l := into.get_child(-1) as OmniLight3D
	l.omni_range = 10.0
	l.light_energy = 3.0
	l.position.y = 2.2

static func bloom(into: Node3D) -> void:
	var col := Color(1.0, 0.4, 0.62)
	if Models.bloom(into, col):
		for k in 5:   # (dice, as above)
			randf_range(0.5, 1.1)
			randf()
		_find_lamp(into, col)
		return
	for k in 5:
		var m := CavernFlora.placed(["Mushroom_RedCap", "Mushroom_Oyster"][k % 2], randf_range(0.5, 1.1), Vector3(cos(k * 1.26), 0, sin(k * 1.26)) * 0.6, randf() * TAU)
		if m != null:
			CavernFlora.glow_model(m, col, 0.7)
			into.add_child(m)
	into.add_child(Gfx.part(Gfx.sphere(0.28), col.lightened(0.3), Vector3(0, 0.7, 0), true))
	_find_lamp(into, col)

static func _find_lamp(into: Node3D, col: Color) -> void:
	var l := OmniLight3D.new()
	l.light_color = col
	l.omni_range = 5.0
	l.light_energy = 1.2
	l.shadow_enabled = false
	l.position.y = 1.3
	into.add_child(l)

static func chime(into: Node3D, col: Color) -> void:
	if Models.chime(into, col):
		return
	CavernFlora.crystal_cluster(into, Vector3.ZERO, col, 5, 2.6, 0.5)

## A pale column of light, to find a place by
static var _beam_mats := {}   # kept: a new one had to be compiled again each time
static func beam(into: Node3D, col: Color, h := 14.0) -> void:
	var b := MeshInstance3D.new()
	b.mesh = Gfx.cyl(0.35, h)
	if not _beam_mats.has(col):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.albedo_color = Color(col, 0.16)
		_beam_mats[col] = m
	b.material_override = _beam_mats[col]
	b.position.y = h * 0.5
	b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	into.add_child(b)

static func rot_surface() -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2.ONE * Scenery.ARENA * 2.0
	mi.mesh = pm
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/rot.gdshader")
	m.set_shader_parameter("noise", load("res://textures/caverns/rot_crust.png"))
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

## Falls from the roof; its point is at the node's origin
static func stalactite() -> Node3D:
	var n := Node3D.new()
	if Models.stalactite(n):
		return n
	var rock := Gfx.part(Gfx.cone(1.0, 4.5), Color(0.85, 0.66, 0.5), Vector3(0, 2.25, 0))
	rock.rotation.x = PI
	n.add_child(rock)
	return n

## Where one lands: chips of it hop away and a low skirt of dust rolls out (every screen its own; used again)
static func crumble(at: Vector3) -> void:
	var eye := (Engine.get_main_loop() as SceneTree).root.get_camera_3d()
	if eye == null or eye.global_position.distance_to(at) > 34.0:
		return
	var chips := Crystals._puff("rockchips", func():
		var x := Crystals._particles(12, 0.9, Crystals.mesh("shard"), Models.stone())
		x.gravity = Vector3(0, -17, 0)
		x.initial_velocity_min = 3.0
		x.initial_velocity_max = 8.0
		x.spread = 62.0
		x.particle_flag_align_y = true
		x.angle_max = 360.0
		x.angular_velocity_min = -380.0
		x.angular_velocity_max = 380.0
		x.scale_amount_min = 0.7
		x.scale_amount_max = 1.9
		return x)
	var dust := Crystals._puff("rockdust", func():
		var q := QuadMesh.new()
		q.size = Vector2.ONE * 1.7
		var x := Crystals._particles(9, 1.0, q, _dust_mat())
		x.direction = Vector3(1, 0.12, 0)
		x.spread = 180.0
		x.flatness = 0.88
		x.gravity = Vector3(0, 0.5, 0)
		x.initial_velocity_min = 2.4
		x.initial_velocity_max = 4.6
		x.damping_min = 3.0
		x.damping_max = 4.5
		x.angle_max = 360.0
		x.scale_amount_min = 0.7
		x.scale_amount_max = 1.25
		var c := Curve.new()
		c.max_value = 1.6
		c.add_point(Vector2(0, 0.45))
		c.add_point(Vector2(1, 1.5))
		x.scale_amount_curve = c
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 0.8))
		g.set_color(1, Color(1, 1, 1, 0.0))
		x.color_ramp = g
		return x)
	if chips != null:
		chips.global_position = at + Vector3(0, 0.3, 0)
		chips.restart()
	if dust != null:
		dust.global_position = at + Vector3(0, 0.45, 0)
		dust.restart()

static func _dust_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_color = Color(0.56, 0.50, 0.44)
	m.albedo_texture = Gfx.dot_texture()
	m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA   # (gone right in front of the camera)
	m.distance_fade_min_distance = 1.0
	m.distance_fade_max_distance = 4.0
	return m

## Gas in a tunnel for `secs`
static func gas_cloud() -> CPUParticles3D:
	var c := CPUParticles3D.new()
	c.amount = 18
	c.lifetime = 1.6
	c.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	c.emission_sphere_radius = 1.6
	c.gravity = Vector3(0, 0.5, 0)
	c.scale_amount_min = 0.8
	c.scale_amount_max = 1.7
	var q := QuadMesh.new()   # (soft puffs; they were see-through balls with hard edges that hid the fight)
	q.size = Vector2(2.6, 2.6)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.55, 0.9, 0.15, 0.20)
	m.albedo_texture = Gfx.dot_texture()
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA   # (gone right in front of the camera)
	m.distance_fade_min_distance = 1.0
	m.distance_fade_max_distance = 5.0
	q.material = m
	c.mesh = q
	c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return c

## A round pool r wide at the node's origin. Returns the water: it is scaled down as the pool is used up.
static func healing_pool(into: Node3D, r: float, col: Color) -> Node3D:
	into.add_child(Gfx.part(Gfx.cyl(r + 0.4, 0.08), Color(0.1, 0.2, 0.17), Vector3(0, 0.02, 0)))
	var w := MeshInstance3D.new()
	var cy := CylinderMesh.new()
	cy.top_radius = r
	cy.bottom_radius = r
	cy.height = 0.04
	cy.radial_segments = 32
	w.mesh = cy
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/water.gdshader")
	m.set_shader_parameter("water_color", col)
	m.set_shader_parameter("glow", 1.0)
	m.set_shader_parameter("edge_radius", r)
	w.material_override = m
	w.position.y = 0.08
	into.add_child(w)
	var l := OmniLight3D.new()
	l.light_color = col
	l.omni_range = 9.0
	l.light_energy = 2.0
	l.shadow_enabled = false
	l.position.y = 1.6
	into.add_child(l)
	if Models.healing_pool(into, r, col, w, l):
		return w
	for k in 9:
		var a := k * TAU / 9.0
		var f := CavernFlora.placed(["Fern_1", "Mushroom_Oyster", "Plant_7"][k % 3], 0.6, Vector3(cos(a), 0, sin(a)) * (r + 0.6), a)
		if f != null:
			if k % 3 == 1:
				CavernFlora.glow_model(f, col, 0.8)
			into.add_child(f)
	return w
