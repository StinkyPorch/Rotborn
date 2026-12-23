class_name Scenery
extends Node3D
## Builds the whole map for the current DungeonTheme: lighting, post-processing, floor,
## walls, landmarks, pillars and props. Collision sizes and counts match the original
## arena, so the game plays the same in every theme.

# 2026-12-18: map grown from 62/48 to 72/58 (the ground floor is about 45% bigger) and the
# ring raised from 6.5 m to 13 m so it reads as a level of its own
const ARENA := 72.0       # half-size of the whole map, out to the outer walls
const FLOOR := 58.0       # half-size of the ground level; the upper ring runs from here to ARENA
const RING_H := 13.0      # height of the upper ring (ledge.gd)
const PILLAR_RADIUS := 1.3  # pillar collision radius
const PILLAR_COUNT := 48    # "trees" on the ground floor
const PILLAR_GAP := 2.6     # least open space between a pillar and anything else (m)
const COVER_COUNT := 15     # boulders / crates
const CEILING_Y := 38.0   # visual only
const WALL_COLL_H := 80.0 # outer walls block everything up to here (no jumping out)

# Quality switches. F toggles the heavy effects in game if it runs slowly.
const FANCY_FX := true     # glow, ambient occlusion, volumetric fog
const FLOOR_SHADER := true # procedural tiled floor (false = flat color)

var blockers: Array = []   # Vector3(x, z, radius): enemies never spawn inside these
var keepout: Array = []    # Vector3(x, z, radius): pillars and props never overlap these
var env: Environment
var fx_on: bool = FANCY_FX
var T: Dictionary
var theme_id: String
var sanctum: Sanctum   # coin-locked room (replaces the old solid building)
var ledge: Ledge       # the raised upper level with its ramp (ledge.gd)
var weather: Weather   # clouds, aurora, rain, mist and spores (weather.gd)
const LavaRiver := preload("res://lava_river.gd")
var lava: Node3D       # the forge's river of lava (lava_river.gd), null on the other maps
const Tunnels := preload("res://tunnels.gd")
var tunnels: Node3D    # underground tunnels: an entrance hole, branches, exit holes (tunnels.gd)
var key_light: DirectionalLight3D
var ground_body: Node3D
const MAX_FLORA_LIGHTS := 18   # colored lights under caps and in crystals (caverns)
var _flora_lights := 0   # kept out of Gfx.bake so its decal layer survives
var floor_mat: ShaderMaterial
var daylight := -1.0     # 1 = day, 0 = night (see set_daylight)
var _base := {}          # the look's own values, which day and night scale from
var _lights: Array = []  # [OmniLight3D, base energy]
static var ice: Array = []   # Vector3(x, z, radius): frozen pools, slippery for the player

func build() -> void:
	var t_build := Time.get_ticks_msec()
	ice = []
	T = DungeonTheme.get_data()
	theme_id = DungeonTheme.id()
	_build_environment()
	weather = Weather.new()
	add_child(weather)
	weather.build(T)
	weather.env = env
	_build_ground()
	_build_landmarks()
	_build_pillars()
	_build_wall_dressing()
	_build_cliffs()
	if theme_id == "caverns":
		_build_terraces()
		_build_overgrowth()
		_build_glow_floor()
	_build_ring_dressing()
	_build_cover()
	var under: Node3D = null
	if theme_id == "caverns":
		under = _build_undergrowth()
		_build_grass_moss()
		_texture_rock(self)
	weather.build_vents(_spore_spots(), theme_id == "forge")   # (before the merge below: it looks for the mushrooms)
	# ~600-900 separate static parts -> a few merged meshes per 50 m square of the map
	# (one per material; plain colors share one vertex-color material, see Gfx.bake).
	# The sanctum is left as is because its walls and roof move.
	var keep: Array = [sanctum, ground_body, ledge, weather, under] if under != null else [sanctum, ground_body, ledge, weather]
	if lava != null:
		keep.append(lava)
	Gfx.bake(self, 50.0, keep)
	sanctum.merge_parts()
	if OS.is_debug_build() and OS.has_environment("ROTBORN_DEBUG_MAP"):
		print("map: undergrowth parts ", under.get_child_count() if under != null else 0, ", built before merge in ", Time.get_ticks_msec() - t_build, " ms")
	if under != null:   # small stuff: its own merged chunks that fade out with distance
		Gfx.lod_bias = 3.0
		var chunks := Gfx.bake(under, 30.0)
		Gfx.lod_bias = 1.0
		for mi in chunks:
			mi.visibility_range_end = 48.0   # (from a chunk's centre; chunks are 30 m)
			mi.visibility_range_end_margin = 6.0
			mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED   # (fading pushed them into the slower transparent pass)
	Gfx.clear_cache()   # mesh data read for merging isn't needed again
	if OS.is_debug_build() and OS.has_environment("ROTBORN_DEBUG_MAP"):
		print("map: built in ", Time.get_ticks_msec() - t_build, " ms")
	_capture_base()

# ---------------- Light, fog, post-processing ----------------
func _build_environment() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = T["bg"]
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = T["ambient"]
	env.ambient_light_energy = T["ambient_energy"]
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.95
	env.fog_enabled = true
	env.fog_light_color = T["fog"]
	env.fog_density = T["fog_density"]
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.18   # deeper darks so models read as shaded, not flat
	env.adjustment_saturation = T.get("saturation", 1.1)
	env.glow_intensity = 0.7
	env.glow_bloom = 0.06
	env.glow_hdr_threshold = 1.0
	env.ssao_radius = 1.2
	env.ssao_intensity = 2.5
	env.ssao_power = 1.6
	env.volumetric_fog_density = 0.02
	env.volumetric_fog_albedo = T["vol_fog"]
	env.volumetric_fog_length = 70.0
	_apply_fx()
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	# Dim light from above (cracks in the ceiling), so the arena stays readable
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-62, -35, 0)
	key.light_color = T["key_light"]
	key.light_energy = T["key_energy"]
	key.shadow_enabled = true
	key.directional_shadow_max_distance = 70.0
	add_child(key)
	key_light = key
	apply_shadows(Settings.get_value("shadows"))

# Flat dark-colored walls, ribs, boulders and the sealed room read as untextured black slabs
# in the dark. In the caverns they get layered sediment rock (shaders/sediment.gdshader,
# 2026-12-18: bands of ochre and umber instead of the old grey-blue rock texture), projected in
# world space so merged pieces line up and nothing needs UVs. The boulder models get it too,
# so mountains and wall boulders match the cliffs. Parts in RUIN_STONE (the altar's broken
# pillars, the buried temple) get carved stone instead.
const RUIN_STONE := Color(0.5, 0.47, 0.42)   # marker color for worked stone (see _texture_rock)
const RUIN_MOSS := Color(0.22, 0.34, 0.11)
var _rock_mat: Material
var _ruin_mat: ShaderMaterial
func _texture_rock(root: Node) -> void:
	var path := "res://models/nature/Rocks_Diffuse.png"
	if not ResourceLoader.exists(path):
		return
	if _rock_mat == null:
		var sm := ShaderMaterial.new()
		sm.shader = load("res://shaders/sediment.gdshader")
		sm.set_shader_parameter("detail", load(path))
		_rock_mat = sm
		_ruin_mat = ShaderMaterial.new()
		_ruin_mat.shader = load("res://shaders/ruin.gdshader")
		_ruin_mat.set_shader_parameter("detail", load(path))
		_ruin_mat.set_shader_parameter("moss_color", RUIN_MOSS)
	var wall: Color = T["wall"]
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var m = mi.material_override
		if m is StandardMaterial3D and not m.emission_enabled and m.albedo_texture == null:
			if (m.albedo_color as Color).is_equal_approx(wall):
				mi.material_override = _rock_mat
			elif (m.albedo_color as Color).is_equal_approx(RUIN_STONE):
				mi.material_override = _ruin_mat
		elif m == null and mi.mesh != null:   # boulder models: swap their rock surfaces
			for si in mi.mesh.get_surface_count():
				var src: Material = mi.mesh.surface_get_material(si)
				if src is BaseMaterial3D and src.albedo_texture != null \
						and src.albedo_texture.resource_path.ends_with("/Rocks_Diffuse.png"):
					mi.set_surface_override_material(si, _rock_mat)

# ---------------- Day and night ----------------
# Underground, "day" is light pouring down through the cracks in the ceiling; at night the
# shafts go dark, the fog thickens and the fungus, crystals and lamps glow brighter.
func _capture_base() -> void:
	_base = {"amb": env.ambient_light_energy, "amb_c": env.ambient_light_color, "fog": env.fog_density,
		"fog_c": env.fog_light_color, "vol": env.volumetric_fog_density, "key": key_light.light_energy,
		"key_c": key_light.light_color, "glow": env.glow_intensity,
		"floor_glow": T["floor_glow"], "floor_glow_b": T.get("floor_glow_b", T["floor_glow"])}
	_lights.clear()
	for l in find_children("*", "OmniLight3D", true, false):
		_lights.append([l, l.light_energy])
	daylight = -1.0
	set_daylight(1.0)

const NIGHT_TINT := Color(0.32, 0.38, 0.75)   # moonlit blue the ambient light shifts to
const SUN_TINT := Color(1.0, 0.93, 0.8)       # warm daylight added to the shafts

func set_daylight(d: float) -> void:
	d = clampf(d, 0.0, 1.0)
	if _base.is_empty() or absf(d - daylight) < 0.003:
		return
	daylight = d
	env.ambient_light_energy = _base["amb"] * lerpf(0.5, 1.3, d)
	env.ambient_light_color = (_base["amb_c"] as Color).lerp(NIGHT_TINT, (1.0 - d) * 0.6)
	weather.fog_base = _base["fog"] * lerpf(1.6, 0.85, d)   # the weather applies it (mist thickens it)
	weather.daylight = d
	env.fog_light_color = (_base["fog_c"] as Color).lerp(NIGHT_TINT * 0.25, (1.0 - d) * 0.5)
	env.volumetric_fog_density = _base["vol"] * lerpf(1.8, 0.9, d)
	key_light.light_energy = _base["key"] * lerpf(0.2, 1.5, d)
	key_light.light_color = (_base["key_c"] as Color).lerp(SUN_TINT, d * 0.35).lerp(NIGHT_TINT, (1.0 - d) * 0.5)
	env.glow_intensity = _base["glow"] * lerpf(1.45, 0.9, d)
	for e in _lights:
		if is_instance_valid(e[0]):
			e[0].light_energy = e[1] * lerpf(1.5, 0.85, d)
	if floor_mat != null:
		var g := lerpf(1.6, 0.85, d)
		floor_mat.set_shader_parameter("glow_color", (_base["floor_glow"] as Color) * g)
		floor_mat.set_shader_parameter("glow_color_b", (_base["floor_glow_b"] as Color) * g)

## 0 High (4 cascades, the original look), 1 Medium (2 cascades), 2 Off
func apply_shadows(level: int) -> void:
	key_light.shadow_enabled = level < 2
	key_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if level == 0 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS

func _apply_fx() -> void:
	env.glow_enabled = fx_on
	env.ssao_enabled = fx_on
	env.volumetric_fog_enabled = fx_on

func toggle_fx() -> void:
	fx_on = not fx_on
	_apply_fx()

# ---------------- Floor, walls, ceiling ----------------
func _build_ground() -> void:
	var ground := _add_block(Vector3(0, -0.5, 0), Vector3(ARENA * 2.0, 1, ARENA * 2.0), T["floor_a"])
	ground.layers = 1 | FLOOR_DECAL_LAYER   # floor decals (moss patches) paint only this
	ground_body = ground.get_parent()
	if FLOOR_SHADER:
		var mat := ShaderMaterial.new()
		mat.shader = load("res://shaders/floor.gdshader")
		mat.set_shader_parameter("color_a", T["floor_a"])
		mat.set_shader_parameter("color_b", T["floor_b"])
		mat.set_shader_parameter("grout_color", T["grout"])
		mat.set_shader_parameter("glow_color", T["floor_glow"])
		mat.set_shader_parameter("glow_color_b", T.get("floor_glow_b", T["floor_glow"]))
		mat.set_shader_parameter("rock_tint", T.get("rock_tint", Color(0, 0, 0)))
		mat.set_shader_parameter("style", T["floor_style"])
		mat.set_shader_parameter("tile_size", T["tile"])
		floor_mat = mat
		ground.material_override = mat
	var wall: Color = T["wall"]
	for s in [-1.0, 1.0]:
		# Outer walls: collision far above anything you could stand on, so no prop, jump or
		# boulder can get you over them (player.gd also clamps you inside as a last resort).
		var hc := WALL_COLL_H
		_add_block(Vector3(s * (ARENA + 0.5), hc * 0.5 - 1.0, 0), Vector3(1, hc, ARENA * 2.0 + 2.0), wall).visible = false
		_add_block(Vector3(0, hc * 0.5 - 1.0, s * (ARENA + 0.5)), Vector3(ARENA * 2.0 + 2.0, hc, 1), wall).visible = false
		_visual(Gfx.box(Vector3(1, CEILING_Y, ARENA * 2.0 + 2.0)), wall, Vector3(s * (ARENA + 0.5), CEILING_Y * 0.5, 0))
		_visual(Gfx.box(Vector3(ARENA * 2.0 + 2.0, CEILING_Y, 1)), wall, Vector3(0, CEILING_Y * 0.5, s * (ARENA + 0.5)))
	var ceil := _visual(Gfx.box(Vector3(ARENA * 2.0 + 2.0, 1.0, ARENA * 2.0 + 2.0)), T["ceiling"], Vector3(0, CEILING_Y, 0))
	ceil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

## Holes in the ground floor (the tunnels' ramps, tunnels.gd): the one big ground slab is
## replaced by pieces that leave these rectangles (x/z, world space) open. Same body, same
## look, same decal layer.
func cut_ground(holes: Array) -> void:
	if holes.is_empty() or ground_body == null:
		return
	var mat: Material = null
	for c in ground_body.get_children():
		if c is MeshInstance3D:
			mat = c.material_override
		if c is MeshInstance3D or c is CollisionShape3D:
			ground_body.remove_child(c)
			c.queue_free()
	var a := ARENA
	var xs: Array = [-a, a]
	for h: Rect2 in holes:
		xs.append(h.position.x)
		xs.append(h.end.x)
	xs.sort()
	for i in xs.size() - 1:
		var x0: float = xs[i]
		var x1: float = xs[i + 1]
		if x1 - x0 < 0.01:
			continue
		var cuts: Array = []   # z ranges taken out of this strip
		for h: Rect2 in holes:
			if h.position.x < x1 - 0.01 and h.end.x > x0 + 0.01:
				cuts.append([h.position.y, h.end.y])
		cuts.sort_custom(func(p, q): return p[0] < q[0])
		var z := -a
		for cut in cuts + [[a, a]]:
			if cut[0] > z + 0.01:
				_ground_piece(Vector3((x0 + x1) * 0.5, -0.5, (z + cut[0]) * 0.5), Vector3(x1 - x0, 1.0, cut[0] - z), mat)
			z = maxf(z, cut[1])

func _ground_piece(pos: Vector3, size: Vector3, mat: Material) -> void:
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.position = pos - ground_body.position
	ground_body.add_child(cs)
	var mi := MeshInstance3D.new()
	mi.mesh = Gfx.box(size)
	mi.material_override = mat
	mi.position = pos - ground_body.position
	mi.layers = 1 | FLOOR_DECAL_LAYER
	ground_body.add_child(mi)

func _add_block(pos: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var b := StaticBody3D.new()
	b.position = pos
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	b.add_child(cs)
	var mi := Gfx.part(Gfx.box(size), color, Vector3.ZERO, false, 0.0, 0.9)
	b.add_child(mi)
	add_child(b)
	return mi

# Collision for wall dressing (bulges, boulders, crystals) so you can't walk into them
func _wall_solid(parent: Node3D, shape: Shape3D, pos: Vector3) -> void:
	var b := StaticBody3D.new()
	b.position = pos
	var cs := CollisionShape3D.new()
	cs.shape = shape
	b.add_child(cs)
	parent.add_child(b)

# Convex hull of an ellipsoid with these half-sizes (collision shapes can't be scaled unevenly)
static var _ellipsoids := {}
func _ellipsoid_shape(r: Vector3) -> ConvexPolygonShape3D:
	var key := Vector3(snappedf(r.x, 0.1), snappedf(r.y, 0.1), snappedf(r.z, 0.1))
	if _ellipsoids.has(key):
		return _ellipsoids[key]
	var pts := PackedVector3Array()
	for a in 7:
		var lat := -PI * 0.5 + PI * a / 6.0
		for o in 10:
			var lon := TAU * o / 10.0
			pts.append(Vector3(cos(lat) * cos(lon) * key.x, sin(lat) * key.y, cos(lat) * sin(lon) * key.z))
	var sh := ConvexPolygonShape3D.new()
	sh.points = pts
	_ellipsoids[key] = sh
	return sh

# Mesh with no collision, added to the map
func _visual(mesh: Mesh, color: Color, pos: Vector3, glow: bool = false) -> MeshInstance3D:
	var mi := Gfx.part(mesh, color, pos, glow)
	add_child(mi)
	return mi

func _solid(pos: Vector3, shape: Shape3D, shape_y: float) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.position = pos
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position.y = shape_y
	b.add_child(cs)
	add_child(b)
	return b

# ---- Model hitboxes (2026-12-19) ----
# The boxes and cylinders under the rocks, mushrooms and crystals were smaller than the models
# (a mountain's box stopped below the top of its rock, a hill's mushroom had a 3 m post for a
# 7 m cap), so you could jump into the top of one and stand there hidden inside it. Now every
# model under `root` that is at least HULL_MIN m across also gets a collision copy of its own
# surface. The old shapes stay (they keep you out of the insides). Mark a node with
# set_meta("no_hull", true) to leave it and its children out (wall fungus: no ladders).
const HULL_MIN := 0.7
var _faces_cache := {}   # mesh -> its triangles (mushrooms)
var _hull_cache := {}    # mesh -> the points of its simplified wrap (the same rocks and crystals repeat a lot)
func _solidify(root: Node3D, skip: Array = []) -> void:
	var body := StaticBody3D.new()
	body.name = "ModelHitboxes"
	body.collision_layer = 1
	body.collision_mask = 0
	root.add_child(body)
	var inv := root.global_transform.affine_inverse()
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		if mi in skip or mi.mesh == null or _no_hull(mi, root):
			continue
		var xf: Transform3D = inv * mi.global_transform
		var ab: AABB = xf * mi.mesh.get_aabb()
		if maxf(ab.size.x, maxf(ab.size.y, ab.size.z)) < HULL_MIN:
			continue   # pebbles, small mushrooms, shards: still walk-through
		var cs := CollisionShape3D.new()
		if _model_name(mi, root).begins_with("Mushroom"):
			# caps hang out over their stems: an exact copy of the surface, so you can stand
			# on the cap and still walk under it
			if not _faces_cache.has(mi.mesh):
				_faces_cache[mi.mesh] = mi.mesh.get_faces()
			var faces: PackedVector3Array = _faces_cache[mi.mesh]
			if faces.is_empty():
				continue
			var moved := PackedVector3Array()
			moved.resize(faces.size())
			for i in faces.size():
				moved[i] = xf * faces[i]
			var shape := ConcavePolygonShape3D.new()
			shape.backface_collision = true   # solid from both sides: no slipping in through a gap
			shape.set_faces(moved)
			cs.shape = shape
			hull_faces += faces.size() / 3
		elif mi.mesh is BoxMesh:   # an exact box. (2026-12-22: a wrap a hair off the box under it jammed heroes for good, unable to move or jump, at the crypt and forge mountains)
			var bx := BoxShape3D.new()
			bx.size = (mi.mesh as BoxMesh).size * xf.basis.get_scale().abs()
			cs.shape = bx
			cs.transform = Transform3D(xf.basis.orthonormalized(), xf.origin)
		else:
			# rocks, crystals, boxes: a simplified wrap round the model (much cheaper than its
			# every triangle, and these shapes have no overhangs to walk under)
			if not _hull_cache.has(mi.mesh):
				var cvx: ConvexPolygonShape3D = mi.mesh.create_convex_shape(true, true)
				_hull_cache[mi.mesh] = cvx.points if cvx != null else PackedVector3Array()
			var pts: PackedVector3Array = _hull_cache[mi.mesh]
			if pts.size() < 4:
				continue
			var moved := PackedVector3Array()
			moved.resize(pts.size())
			for i in pts.size():
				moved[i] = xf * pts[i]
			var shape := ConvexPolygonShape3D.new()
			shape.points = moved
			cs.shape = shape
			hull_points += pts.size()
		body.add_child(cs)

var hull_faces := 0    # exact triangles added this map (for checking the cost)
var hull_points := 0   # wrap points added this map

func _no_hull(n: Node, root: Node) -> bool:
	while n != null and n != root:
		if n.has_meta("no_hull"):
			return true
		n = n.get_parent()
	return false

func _reserve(pos: Vector3, radius: float, block_spawns: bool) -> void:
	keepout.append(Vector3(pos.x, pos.z, radius))
	if block_spawns:
		blockers.append(Vector3(pos.x, pos.z, radius))

func _is_free(pos: Vector3, radius: float) -> bool:
	for k in keepout:
		if Vector2(pos.x - k.x, pos.z - k.y).length() < k.z + radius:
			return false
	return true

func _omni(parent: Node3D, pos: Vector3, color: Color, energy: float, rng: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = color
	l.light_energy = energy
	l.omni_range = rng
	l.position = pos
	parent.add_child(l)
	return l

# ---------------- Landmarks ----------------
# Same slots as the original map: a big centerpiece north of spawn, a building to the
# west, a pool to the south-east and 8 light posts in a ring.
func _build_landmarks() -> void:
	_reserve(Vector3.ZERO, 6.0, false)   # keep the player's start area open
	_centerpiece(Vector3(0, 0, -20))
	_add_sanctum()
	if theme_id == "forge":   # 2026-12-20: a river of lava across the map instead of the round lava pool
		lava = LavaRiver.new()
		add_child(lava)
		lava.build(self)
	else:
		_pool(Vector3(20, 0, 14), 8.0)
	_add_ring()
	_build_hills()
	_build_formations()
	if theme_id == "caverns":
		_build_bridge_trees()
	# underground tunnels (tunnels.gd), before the pillars and props. (2026-12-22: before the ruins
	# and logs too: those filled the floor first and left 3 cavern maps in 10 with no tunnels.)
	tunnels = Tunnels.new()
	add_child(tunnels)
	tunnels.build(self)
	if theme_id == "caverns":
		_build_points_of_interest()
		_build_logs()
	if theme_id == "caverns":
		_build_fungal_shelves()   # (before the rim, which leaves a gap where each one meets the ring)
	ledge.build_rim()   # after the bridges: the inner wall leaves gaps where they meet the ring
	for i in 8:
		var a := i * TAU / 8.0 + 0.2
		var lp := Vector3(cos(a) * 34.0, 0, sin(a) * 34.0)
		if _is_free(lp, 1.2):
			_lamp(lp)

func _centerpiece(pos: Vector3) -> void:
	if theme_id == "caverns":
		_watchtower(pos)   # (2026-12-21; the ruined dais was _ruin_altar)
		return
	var cyl := CylinderShape3D.new()
	cyl.radius = 2.2
	cyl.height = 16.0
	var t := _solid(pos, cyl, 8.0)
	_reserve(pos, 7.0, true)
	var light: Color = T["light"]
	var accent: Color = T["accent"]
	match theme_id:
		"crypt":   # ruined altar with a hovering, glowing soul stone
			t.add_child(Gfx.part(Gfx.cyl(5.5, 0.6), T["floor_b"], Vector3(0, 0.3, 0)))
			t.add_child(Gfx.part(Gfx.cyl(4.2, 0.6), T["wall"], Vector3(0, 0.9, 0)))
			t.add_child(Gfx.part(Gfx.box(Vector3(3.2, 1.6, 2.0)), T["wall"], Vector3(0, 2.0, 0)))
			for i in 6:
				var a := i * TAU / 6.0
				var h := randf_range(6.0, 12.0)
				t.add_child(Gfx.part(Gfx.box(Vector3(1.0, h, 1.0)), T["wall"], Vector3(cos(a) * 4.6, h * 0.5, sin(a) * 4.6)))
			t.add_child(Gfx.part(Gfx.sphere(0.8), accent, Vector3(0, 6.0, 0), true))
			_omni(t, Vector3(0, 6.0, 0), accent, 4.0, 22.0)
			_omni(t, Vector3(0, 3.0, 3.0), light, 2.0, 12.0)
		"caverns":   # giant glowing mushroom (real model) with a ring of smaller ones
			var big := CavernFlora.placed_fit("Mushroom_Common", 14.0, 11.0, Vector3.ZERO, 0.6)
			if big != null:
				CavernFlora.glow_model(big, Color(0.75, 0.35, 1.0), 0.5)
				t.add_child(big)
				for k in 7:
					var a := k * TAU / 7.0 + randf() * 0.3
					var sm := CavernFlora.placed(["Mushroom_RedCap", "Mushroom_Common"][k % 2], randf_range(1.2, 3.0), Vector3(cos(a), 0, sin(a)) * randf_range(3.5, 5.0), randf() * TAU)
					if sm != null:
						CavernFlora.glow_model(sm, CavernFlora.palette(T), 0.6)
						t.add_child(sm)
			else:
				t.add_child(Gfx.part(Gfx.cyl(1.6, 10.0), Color(0.82, 0.78, 0.7), Vector3(0, 5.0, 0)))
			_omni(t, Vector3(0, 8.5, 0), light, 4.0, 24.0)
		"forge":   # great anvil and forge furnace
			t.add_child(Gfx.part(Gfx.cyl(4.0, 1.2), T["floor_b"], Vector3(0, 0.6, 0)))
			t.add_child(Gfx.part(Gfx.box(Vector3(3.0, 3.0, 3.0)), Color(0.2, 0.18, 0.18), Vector3(0, 2.7, 0), false, 0.0, 0.4, 0.8))
			t.add_child(Gfx.part(Gfx.box(Vector3(5.6, 1.2, 2.2)), Color(0.25, 0.23, 0.24), Vector3(0, 4.8, 0), false, 0.0, 0.35, 0.9))
			var chimney := Gfx.part(Gfx.cyl(1.6, 10.0), T["wall"], Vector3(0, 11.0, -2.5))
			t.add_child(chimney)
			t.add_child(Gfx.part(Gfx.box(Vector3(2.0, 1.4, 0.2)), accent, Vector3(0, 2.4, 1.55), true))
			for i in 8:
				var a := i * TAU / 8.0
				t.add_child(Gfx.part(Gfx.box(Vector3(0.5, 0.15, 1.6)), accent, Vector3(cos(a) * 4.8, 0.05, sin(a) * 4.8), true))
			_omni(t, Vector3(0, 2.4, 3.0), accent, 5.0, 22.0)
	# Loose decoration around its base (visual only)
	for i in 5:
		var a := i * TAU / 9.0 + randf() * 0.3
		var r := randf_range(3.6, 5.4)
		_cover(pos + Vector3(cos(a) * r, 0, sin(a) * r), randf_range(0.7, 1.3), false)

# ---------------- The altar (caverns): an overgrown ruin ----------------
# 2026-12-18, look 3 "overgrown ruin" (was a giant glowing mushroom). A stepped stone dais
# you can walk up, ringed by broken pillars wrapped in fungus, with a lantern flame on top.
# The altar shop works as before: stand within main.gd ALTAR_RANGE (7 m) of the middle.
const DAIS_STEPS := [[6.4, 0.3], [5.3, 0.6], [4.2, 0.9]]   # radius, top height
const ALTAR_FLAME := Color(1.0, 0.68, 0.3)
func _ruin_altar(pos: Vector3) -> void:
	var t := StaticBody3D.new()
	t.position = pos
	add_child(t)
	_reserve(pos, 7.0, true)
	# Dais: three ten-sided steps. Collision is one smooth cone through the step edges, so
	# you (and enemies) walk straight up it instead of bumping on each step.
	for st in DAIS_STEPS:
		var m := CylinderMesh.new()
		m.top_radius = st[0]
		m.bottom_radius = st[0] + 0.05
		m.height = st[1]
		m.radial_segments = 10
		m.rings = 1
		var step := Gfx.part(m, RUIN_STONE, Vector3(0, st[1] * 0.5, 0))
		step.rotation.y = 0.31
		t.add_child(step)
	var cone := PackedVector3Array()
	for k in 16:
		var a := k * TAU / 16.0
		cone.append(Vector3(cos(a) * 6.9, 0.0, sin(a) * 6.9))
		cone.append(Vector3(cos(a) * 4.2, 0.9, sin(a) * 4.2))
	var dais := ConvexPolygonShape3D.new()
	dais.points = cone
	var dcs := CollisionShape3D.new()
	dcs.shape = dais
	t.add_child(dcs)
	# Cracked slabs and moss on the top step
	for k in 5:
		var a := randf() * TAU
		var r := randf_range(1.6, 3.6)
		var slab := Gfx.part(Gfx.box(Vector3(randf_range(0.8, 1.4), 0.12, randf_range(0.7, 1.2))), RUIN_STONE, Vector3(cos(a) * r, 0.93, sin(a) * r))
		slab.rotation = Vector3(randf_range(-0.06, 0.06), randf() * TAU, randf_range(-0.06, 0.06))
		t.add_child(slab)
	for k in 7:
		var a := randf() * TAU
		var st: Array = DAIS_STEPS[randi() % 3]
		var moss := Gfx.part(Gfx.cyl(randf_range(0.5, 1.1), 0.04), RUIN_MOSS, Vector3(cos(a) * (st[0] - 0.4), st[1] + 0.01, sin(a) * (st[0] - 0.4)))
		moss.scale = Vector3(1.0, 1.0, randf_range(0.4, 0.8))
		moss.rotation.y = a
		t.add_child(moss)
	# Lantern: plinth, column, an open stone cage and a flame
	var lantern := CylinderShape3D.new()
	lantern.radius = 0.9
	lantern.height = 5.0
	var lcs := CollisionShape3D.new()
	lcs.shape = lantern
	lcs.position.y = 0.9 + 2.5
	t.add_child(lcs)
	t.add_child(Gfx.part(Gfx.box(Vector3(1.7, 0.5, 1.7)), RUIN_STONE, Vector3(0, 1.15, 0)))
	t.add_child(Gfx.part(Gfx.box(Vector3(1.3, 0.25, 1.3)), RUIN_STONE, Vector3(0, 1.52, 0)))
	t.add_child(Gfx.part(Gfx.cyl(0.42, 1.7), RUIN_STONE, Vector3(0, 2.5, 0)))
	t.add_child(Gfx.part(Gfx.box(Vector3(1.3, 0.22, 1.3)), RUIN_STONE, Vector3(0, 3.45, 0)))   # bowl floor
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			t.add_child(Gfx.part(Gfx.box(Vector3(0.18, 1.0, 0.18)), RUIN_STONE, Vector3(sx * 0.52, 4.05, sz * 0.52)))
	var cap := CylinderMesh.new()   # four-sided stone roof
	cap.top_radius = 0.0
	cap.bottom_radius = 1.05
	cap.height = 0.7
	cap.radial_segments = 4
	var roof := Gfx.part(cap, RUIN_STONE, Vector3(0, 4.9, 0))
	roof.rotation.y = PI / 4.0
	t.add_child(roof)
	t.add_child(Gfx.part(Gfx.sphere(0.2), ALTAR_FLAME, Vector3(0, 3.75, 0), true))   # hot core
	var flame := CPUParticles3D.new()
	flame.amount = 26
	flame.lifetime = 0.7
	flame.position = Vector3(0, 3.65, 0)
	flame.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	flame.emission_sphere_radius = 0.12
	flame.direction = Vector3.UP
	flame.spread = 12.0
	flame.gravity = Vector3(0, 1.2, 0)
	flame.initial_velocity_min = 0.3
	flame.initial_velocity_max = 0.7
	flame.scale_amount_min = 0.7
	flame.scale_amount_max = 1.2
	var fc := Curve.new()
	fc.add_point(Vector2(0.0, 1.0))
	fc.add_point(Vector2(1.0, 0.0))
	flame.scale_amount_curve = fc
	var fg := Gradient.new()
	fg.set_color(0, Color(1.0, 0.9, 0.55, 1.0))
	fg.set_color(1, Color(1.0, 0.35, 0.1, 0.0))
	flame.color_ramp = fg
	var fm := SphereMesh.new()
	fm.radius = 0.16
	fm.height = 0.42
	fm.radial_segments = 8
	fm.rings = 4
	var fmat := StandardMaterial3D.new()
	fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fmat.vertex_color_use_as_albedo = true
	fmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	fmat.albedo_color = Color(1.6, 1.3, 1.0)
	fm.material = fmat
	flame.mesh = fm
	t.add_child(flame)
	_omni(t, Vector3(0, 3.9, 0), ALTAR_FLAME, 3.2, 16.0)
	_omni(t, Vector3(0, 8.0, 0), T["light"], 2.0, 20.0)   # cool fill from above, lights the pillars
	# Broken pillars on the lowest step. The first two still carry a lintel, like a gateway.
	var heights := [7.6, 7.6, 3.0, 5.6, 1.5, 8.6, 4.2, 2.2]
	var n := heights.size()
	var a0 := randf() * TAU
	var tops: Array = []
	for i in n:
		var a := a0 + i * TAU / n + (0.0 if i < 2 else randf_range(-0.12, 0.12))
		var pp := Vector3(cos(a) * 5.85, 0.3, sin(a) * 5.85)
		var h: float = heights[i] * randf_range(0.95, 1.05) if i >= 2 else heights[i]
		tops.append(pp + Vector3(0, h, 0))
		_ruin_pillar(t, pp, h, a, i >= 2 and h < 7.0)
	var l0: Vector3 = tops[0]
	var l1: Vector3 = tops[1]
	var lintel := Gfx.part(Gfx.box(Vector3(l0.distance_to(l1) + 1.4, 0.7, 1.1)), RUIN_STONE, (l0 + l1) * 0.5 + Vector3(0, 0.55, 0))
	lintel.rotation.y = -atan2(l1.z - l0.z, l1.x - l0.x)
	t.add_child(lintel)
	for k in 5:   # moss hanging off the lintel
		var f := randf_range(0.15, 0.85)
		var hang := randf_range(0.8, 2.2)
		var v := Gfx.part(Gfx.box(Vector3(0.12, hang, 0.08)), RUIN_MOSS, l0.lerp(l1, f) + Vector3(0, 0.2 - hang * 0.5, 0))
		v.rotation.y = lintel.rotation.y
		t.add_child(v)
	# A fallen pillar lies in pieces just off the dais
	var fa := a0 + TAU / n * 4.5
	var fdir := Vector3(-sin(fa), 0, cos(fa))
	var fstart := Vector3(cos(fa), 0, sin(fa)) * 7.6
	for k in 3:
		var drum := Gfx.part(Gfx.cyl(0.5, 1.5), RUIN_STONE, fstart + fdir * (k * 1.65 - 1.6) + Vector3(0, 0.5, 0))
		drum.rotation = Vector3(0, fa + PI / 2.0, PI / 2.0 + randf_range(-0.1, 0.1))   # lying along fdir
		t.add_child(drum)
		if k == 1:
			var bs := BoxShape3D.new()
			bs.size = Vector3(1.0, 1.0, 4.8)
			var cs := CollisionShape3D.new()
			cs.shape = bs
			cs.position = fstart + Vector3(0, 0.5, 0)
			cs.rotation.y = -fa
			t.add_child(cs)
	_reserve(pos + fstart, 2.6, true)
	# Glowing mushrooms tucked around the foot of the dais
	for k in 9:
		var a := randf() * TAU
		var sm := CavernFlora.placed(["Mushroom_RedCap", "Mushroom_Common"][k % 2], randf_range(0.6, 1.4), Vector3(cos(a), 0, sin(a)) * randf_range(6.5, 7.2), randf() * TAU)
		if sm != null:
			CavernFlora.glow_model(sm, CavernFlora.palette(T), 0.6)
			t.add_child(sm)

## One broken pillar: base, shaft (snapped off with a jagged top unless it is whole), moss
## wrapping part of the shaft and shelf fungus climbing it
# ---------------- The watchtower (the altar, 2026-12-21) ----------------
# A ruined stone watchtower in the middle of the map with a beacon fire on top and a beam of
# light over it, so you can always see where the altar is. The shop works at its foot (main.gd
# ALTAR_RANGE). Not climbable: enemies can't follow you up, so it would be a safe perch.
const TOWER_H := 13.0
## Altar look (2026-12-21 prototypes): "classic" (stone tower, three roof mushrooms),
## "rootbound", "lantern" or "heart". See _altar_* below.
var altar_look := "lantern"
const BEACON := Color(1.0, 0.6, 0.22)
# ---- Altar look prototypes (2026-12-21): same stone tower, more fungus, much more glow ----
const ALTAR_BARK := Color(0.32, 0.22, 0.15)
const ALTAR_STALK := Color(0.88, 0.84, 0.74)

## The tower's outer radius at height y
func _tower_r(y: float) -> float:
	return lerpf(2.7, 2.2, clampf((y - 0.8) / TOWER_H, 0.0, 1.0))

## A cylinder from a to b
func _seg(parent: Node3D, a: Vector3, b: Vector3, r: float, col: Color, glow: bool = false) -> MeshInstance3D:
	var d := b - a
	var m := Gfx.part(Gfx.cyl(r, d.length() + r * 0.5), col, (a + b) * 0.5, glow)
	if d.length() > 0.001 and absf(d.normalized().dot(Vector3.UP)) < 0.999:
		m.basis = Basis(Quaternion(Vector3.UP, d.normalized()))
	parent.add_child(m)
	return m

## A soft additive glow (billboard sprite: not a mesh, so the map merge leaves it alone)
func _halo(parent: Node3D, pos: Vector3, radius: float, col: Color, strength: float = 0.5) -> void:
	var sp := Sprite3D.new()
	sp.texture = Gfx.dot_texture()
	sp.pixel_size = radius * 2.0 / 32.0
	sp.position = pos
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.albedo_texture = Gfx.dot_texture()
	m.albedo_color = Color(col, strength)
	m.no_depth_test = false
	sp.material_override = m
	sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(sp)

## A light that slowly breathes between lo and hi energy
func _breathing_light(parent: Node3D, pos: Vector3, col: Color, lo: float, hi: float, rng: float, secs: float = 2.6) -> void:
	var l := _omni(parent, pos, col, lo, rng)
	var tw := l.create_tween().set_loops()
	tw.tween_property(l, "light_energy", hi, secs).set_trans(Tween.TRANS_SINE)
	tw.tween_property(l, "light_energy", lo, secs).set_trans(Tween.TRANS_SINE)

## A glowing mushroom on the floor: pale stalk, glowing cap with a halo
func _glow_shroom(parent: Node3D, pos: Vector3, h: float, r: float, col: Color) -> void:
	_seg(parent, pos, pos + Vector3(randf_range(-0.15, 0.15), h, randf_range(-0.15, 0.15)), r * 0.22, ALTAR_STALK)
	var c := pos + Vector3(0, h, 0)
	var cap := Gfx.part(Gfx.sphere(1.0), col, c, true)
	cap.scale = Vector3(r, r * 0.55, r)
	parent.add_child(cap)
	var gill := Gfx.part(Gfx.cyl(r * 0.9, 0.04), col.lightened(0.4), c + Vector3(0, -0.06, 0), true)
	parent.add_child(gill)
	_halo(parent, c, r * 2.6, col, 0.35)

## Glowing cracks zigzagging up the stone
func _glow_cracks(t: Node3D, count: int, col: Color, col2: Color) -> void:
	for k in count:
		var a := k * TAU / count + randf_range(-0.2, 0.2)
		var y := randf_range(1.0, 2.0)
		var side := 1.0
		while y < TOWER_H - 0.3:
			var len := randf_range(0.6, 1.3)
			var aa := a + randf_range(-0.05, 0.05)
			var r := _tower_r(y) + 0.02
			var c := col if randf() < 0.7 else col2
			var v := Gfx.part(Gfx.box(Vector3(0.08, len, 0.05)), c, Vector3(cos(aa) * r, y + len * 0.5, sin(aa) * r), true)
			v.rotation = Vector3(0, -aa + PI * 0.5, side * randf_range(0.25, 0.55))
			t.add_child(v)
			a += side * 0.05
			side = -side
			y += len * 0.85
			if randf() < 0.15:   # a short branch
				var b := Gfx.part(Gfx.box(Vector3(0.05, 0.5, 0.04)), c, Vector3(cos(aa + 0.08) * r, y, sin(aa + 0.08) * r), true)
				b.rotation = Vector3(0, -aa + PI * 0.5, -side * 1.0)
				t.add_child(b)

## "rootbound": three huge glowing-veined roots coil up the tower from the floor and burst into
## a crown of glowing mushrooms; glowing shelf fungus grows on the roots; a spore pool at the foot.
func _altar_rootbound(t: Node3D, ty: float, glow: Color) -> void:
	var glow2 := Color(0.75, 0.35, 1.0) if glow.b < 0.95 else Color(0.3, 0.95, 0.9)
	for root in 3:
		var a0 := root * TAU / 3.0 + 0.5
		var pts: Array[Vector3] = []
		for i in 4:   # spreading over the floor
			var rr := 6.2 - i * 0.9
			pts.append(Vector3(cos(a0 - 0.5 + i * 0.12) * rr, 0.15 + i * 0.12, sin(a0 - 0.5 + i * 0.12) * rr))
		var n := 64
		for i in n:   # then coiling up, hugging the stone
			var y := 0.9 + i * (ty - 0.6) / n
			var a := a0 + i * 0.12
			var rr := _tower_r(y) + 0.22
			pts.append(Vector3(cos(a) * rr, y, sin(a) * rr))
		for i in pts.size() - 1:
			var thick := lerpf(0.4, 0.14, float(i) / pts.size())
			_seg(t, pts[i], pts[i + 1], thick, ALTAR_BARK.lerp(Color(0.2, 0.3, 0.15), randf() * 0.3))
			if true:   # glowing vein along the root
				_seg(t, pts[i] + Vector3(0, thick * 0.85, 0), pts[i + 1] + Vector3(0, thick * 0.85, 0), 0.05, glow, true)
			if i % 9 == 5:   # a glowing nodule
				var nod := Gfx.part(Gfx.sphere(thick * 0.75), glow2, pts[i] + Vector3(0, thick * 0.4, 0), true)
				t.add_child(nod)
				_halo(t, nod.position, 1.1, glow2, 0.4)
		_glow_shroom(t, pts[0] + Vector3(0, 0.1, 0), 0.9, 0.45, glow2)   # root tip
	# the crown: glowing mushrooms bursting out of the roof
	_glow_shroom(t, Vector3(0, ty + 0.3, 0), 4.0, 2.2, glow)
	_glow_shroom(t, Vector3(1.6, ty + 0.3, 0.6), 2.2, 1.1, glow2)
	_glow_shroom(t, Vector3(-1.4, ty + 0.3, -1.0), 1.6, 0.9, glow.lerp(glow2, 0.5))
	_glow_shroom(t, Vector3(-0.6, ty + 0.3, 1.7), 2.8, 1.0, glow)
	# spore pool round the plinth
	var pool := TorusMesh.new()
	pool.inner_radius = 3.5
	pool.outer_radius = 4.3
	pool.rings = 24
	pool.ring_segments = 6
	var pm := Gfx.part(pool, glow.darkened(0.2), Vector3(0, 0.02, 0), true)
	pm.scale.y = 0.08
	t.add_child(pm)
	_breathing_light(t, Vector3(0, 1.2, 0), glow, 1.2, 2.4, 9.0)
	_breathing_light(t, Vector3(0, ty + 3.0, 0), glow, 3.0, 5.0, 16.0, 3.4)

## "lantern": the tower is a lantern. Glowing cracks run up the stone, the windows blaze, and a
## single huge glowing cap roofs it, its gills lighting the tower and glowing tendrils hanging
## from its rim. A ring of glowing lantern-mushrooms stands round the foot.
func _altar_lantern(t: Node3D, ty: float, glow: Color) -> void:
	var glow2 := Color(1.0, 0.55, 0.85)
	_glow_cracks(t, 7, glow, glow2)
	for k in 3:   # halo on the window slits
		var a := PI * 0.5 + k * TAU / 3.0
		var y := 5.5 + k * 2.2
		var r := _tower_r(y) + 0.3
		_halo(t, Vector3(cos(a) * r, y, sin(a) * r), 1.3, BEACON, 0.55)
	# the great cap
	var stem := Gfx.part(Gfx.cyl(0.9, 2.0), ALTAR_STALK, Vector3(0, ty + 1.2, 0))
	t.add_child(stem)
	var c := Vector3(0, ty + 2.6, 0)
	var cap := Gfx.part(Gfx.sphere(1.0), glow.darkened(0.35), c, false, 0.5)
	cap.scale = Vector3(4.4, 2.0, 4.4)
	t.add_child(cap)
	var gills := Gfx.part(Gfx.cyl(4.2, 0.1), glow, c + Vector3(0, -0.05, 0), true)
	t.add_child(gills)
	for k in 14:   # glowing spots
		var a := k * 2.4
		var e := 0.35 + 0.5 * fmod(k * 0.37, 1.0)
		var sp := Gfx.part(Gfx.sphere(0.32), glow2, c + Vector3(cos(a) * 4.4 * e, 2.0 * sqrt(1.0 - e * e) + 0.02, sin(a) * 4.4 * e), true)
		sp.scale.y = 0.45
		t.add_child(sp)
	for k in 16:   # tendrils hanging off the rim, glowing bulbs on the ends
		var a := k * TAU / 16.0 + randf() * 0.2
		var p := c + Vector3(cos(a) * 4.0, -0.15, sin(a) * 4.0)
		var len := randf_range(1.2, 3.4)
		var q := p
		for s in 3:
			var nq := q + Vector3(randf_range(-0.12, 0.12), -len / 3.0, randf_range(-0.12, 0.12))
			_seg(t, q, nq, 0.035, glow.lightened(0.2), true)
			q = nq
		t.add_child(Gfx.part(Gfx.sphere(0.13), glow2, q, true))
	_halo(t, c + Vector3(0, -0.4, 0), 7.0, glow, 0.28)
	_breathing_light(t, c + Vector3(0, -1.2, 0), glow, 3.0, 5.5, 14.0)
	# lantern mushrooms round the foot
	for k in 9:
		var a := k * TAU / 9.0 + PI / 9.0
		if absf(wrapf(a - PI * 0.5, -PI, PI)) < 0.4:
			continue   # leave the door clear
		_glow_shroom(t, Vector3(cos(a) * 4.8, 0, sin(a) * 4.8), randf_range(1.3, 2.2), randf_range(0.55, 0.8), glow if k % 2 == 0 else glow2)
	_breathing_light(t, Vector3(0, 1.5, 0), glow2, 1.0, 2.0, 8.0, 1.9)

## "heart": the tower guards a glowing spore heart. Glowing mycelium bands hug the stone, glowing
## threads run out over the floor to the edge of the shop ring, and on the roof a crown of curled
## shelf-caps cradles a big pulsing orb.
func _altar_heart(t: Node3D, ty: float, glow: Color) -> void:
	var glow2 := Color(0.75, 0.35, 1.0) if glow.b < 0.95 else Color(1.0, 0.35, 0.7)
	for y in [4.0, 8.5, 12.6]:   # mycelium bands over the stone ones
		var band := TorusMesh.new()
		band.inner_radius = _tower_r(y) + 0.1
		band.outer_radius = _tower_r(y) + 0.32
		band.rings = 24
		band.ring_segments = 8
		t.add_child(Gfx.part(band, glow, Vector3(0, y + 0.2, 0), true))
	_glow_cracks(t, 4, glow2, glow)
	# mycelium threads over the floor
	for k in 18:
		var a := k * TAU / 18.0 + randf() * 0.2
		var p := Vector3(cos(a) * 3.4, 0.03, sin(a) * 3.4)
		var dir := a
		for s in 5:
			dir += randf_range(-0.35, 0.35)
			var q := p + Vector3(cos(dir), 0, sin(dir)) * randf_range(0.6, 0.9)
			_seg(t, p, q, 0.035, glow if k % 3 else glow2, true)
			if randf() < 0.2:   # a tiny glowing button mushroom where it branches
				t.add_child(Gfx.part(Gfx.sphere(0.09), glow2, q + Vector3(0, 0.08, 0), true))
			p = q
	# the crown of curled caps round the heart
	var hc := Vector3(0, ty + 2.4, 0)
	for k in 7:
		var a := k * TAU / 7.0
		var base := Vector3(cos(a) * 1.9, ty + 0.3, sin(a) * 1.9)
		var tip := Vector3(cos(a) * 2.6, ty + 3.6, sin(a) * 2.6)
		_seg(t, base, tip, 0.18, ALTAR_STALK)
		var petal := Gfx.part(Gfx.sphere(1.0), Color(0.82, 0.5, 0.3), tip, false)
		petal.basis = Basis(Vector3.UP, -a) * Basis(Vector3.FORWARD, 0.55)
		petal.scale = Vector3(0.9, 0.22, 0.9)
		t.add_child(petal)
		var under := Gfx.part(Gfx.sphere(1.0), glow, tip + Vector3(0, -0.1, 0), true)
		under.basis = petal.basis
		under.scale = Vector3(0.8, 0.12, 0.8)
		t.add_child(under)
	t.add_child(Gfx.part(Gfx.sphere(1.5), glow.lightened(0.35), hc, true))
	t.add_child(Gfx.part(Gfx.sphere(0.9), Color(1, 1, 1), hc, true))
	_halo(t, hc, 6.0, glow, 0.55)
	_halo(t, hc, 2.6, Color(1, 1, 1), 0.5)
	_breathing_light(t, hc, glow, 3.5, 7.0, 18.0, 1.6)
	_breathing_light(t, Vector3(0, 0.8, 0), glow2, 1.0, 2.2, 9.0, 2.2)
	for k in 6:   # a few glowing mushrooms in the threads
		var a := k * TAU / 6.0 + 0.3
		if absf(wrapf(a - PI * 0.5, -PI, PI)) < 0.45:
			continue
		_glow_shroom(t, Vector3(cos(a) * 5.4, 0, sin(a) * 5.4), randf_range(0.7, 1.2), randf_range(0.4, 0.6), glow if k % 2 else glow2)

## A giant mushroom growing out of the watchtower's roof: a stem and a flat, walkable cap
## whose top is h above `base`
func _crown_mushroom(t: Node3D, base: Vector3, h: float, r: float, col: Color) -> void:
	var stem := Gfx.part(Gfx.cyl(r * 0.22, h), Color(0.85, 0.8, 0.7), base + Vector3(0, h * 0.5 - 0.2, 0))
	t.add_child(stem)
	var c := base + Vector3(0, h, 0)
	var cap := Gfx.part(Gfx.sphere(1.0), col, c + Vector3(0, -0.36, 0), true)   # (top flush with the collision)
	cap.scale = Vector3(r, 0.5, r)
	t.add_child(cap)
	var under := Gfx.part(Gfx.sphere(1.0), col.darkened(0.45), c + Vector3(0, -0.55, 0))
	under.scale = Vector3(r * 0.95, 0.3, r * 0.95)
	t.add_child(under)
	for k in 6:   # pale spots on the cap
		var a := k * TAU / 6.0 + randf() * 0.5
		var sp := Gfx.part(Gfx.sphere(0.12 * r), Color(1.0, 0.95, 0.85), c + Vector3(cos(a) * r * 0.55, 0.02, sin(a) * r * 0.55), true)
		sp.scale.y = 0.4
		t.add_child(sp)
	var cs := CollisionShape3D.new()
	var cy := CylinderShape3D.new()
	cy.radius = r * 0.92
	cy.height = 0.5
	cs.shape = cy
	cs.position = c + Vector3(0, -0.1, 0)
	t.add_child(cs)

func _watchtower(pos: Vector3) -> void:
	var t := StaticBody3D.new()
	t.position = pos
	t.rotation.y = atan2(-pos.x, -pos.z)   # its door (+Z) faces the middle
	add_child(t)
	_reserve(pos, 7.0, true)
	var cs := CollisionShape3D.new()
	var cy := CylinderShape3D.new()
	cy.radius = 2.8
	cy.height = TOWER_H + 1.1   # (its top is the walkable roof: 2026-12-21)
	cs.shape = cy
	cs.position.y = cy.height * 0.5
	t.add_child(cs)
	var plinth := CylinderMesh.new()
	plinth.top_radius = 3.2
	plinth.bottom_radius = 3.5
	plinth.height = 0.8
	plinth.radial_segments = 8
	t.add_child(Gfx.part(plinth, RUIN_STONE, Vector3(0, 0.4, 0)))
	var shaft := CylinderMesh.new()
	shaft.top_radius = 2.2
	shaft.bottom_radius = 2.7
	shaft.height = TOWER_H
	shaft.radial_segments = 8
	t.add_child(Gfx.part(shaft, RUIN_STONE, Vector3(0, 0.8 + TOWER_H * 0.5, 0)))
	for y in [4.0, 8.5, 12.6]:   # stone bands
		var band := CylinderMesh.new()
		var r := lerpf(2.7, 2.2, (y - 0.8) / TOWER_H) + 0.18
		band.top_radius = r
		band.bottom_radius = r
		band.height = 0.35
		band.radial_segments = 8
		t.add_child(Gfx.part(band, RUIN_STONE, Vector3(0, y, 0)))
	for k in 3:   # glowing window slits
		var a := PI * 0.5 + k * TAU / 3.0
		var y := 5.5 + k * 2.2
		var r2 := lerpf(2.7, 2.2, (y - 0.8) / TOWER_H)
		var slit := Gfx.part(Gfx.box(Vector3(0.3, 1.1, 0.2)), BEACON, Vector3(cos(a) * r2, y, sin(a) * r2), true)
		slit.rotation.y = -a + PI * 0.5
		t.add_child(slit)
	# top (2026-12-21, "more mushroomy"): the tower has been claimed by fungus. A giant glowing
	# mushroom grows out of its top for a roof, shelf fungus spirals up the stone, spore veins
	# glow in the walls, spores drift up from the cap, and a soft beam keeps it easy to find.
	var spore := CavernFlora.palette(T)
	var top := CylinderMesh.new()
	top.top_radius = 2.6
	top.bottom_radius = 2.3
	top.height = 0.6
	top.radial_segments = 8
	var ty := 0.8 + TOWER_H
	t.add_child(Gfx.part(top, RUIN_STONE, Vector3(0, ty, 0)))
	# (2026-12-21) the spiral of shelf-fungus steps up the side is gone (user: "remove the step
	# ladder"); the roof's three giant mushrooms stay as decoration
	match altar_look:
		"rootbound":
			_altar_rootbound(t, ty, spore)
		"lantern":
			_altar_lantern(t, ty, spore)
		"heart":
			_altar_heart(t, ty, spore)
		_:
			var crown_a := PI * 0.5 + 0.75 + 15 * 0.62   # (where the old steps ended)
			_crown_mushroom(t, Vector3(cos(crown_a) * 1.6, ty + 0.3, sin(crown_a) * 1.6), 1.5, 1.1, spore.lerp(Color(0.9, 0.55, 0.3), 0.5))
			_crown_mushroom(t, Vector3(cos(crown_a + 2.0) * 2.5, ty + 0.3, sin(crown_a + 2.0) * 2.5), 2.9, 1.0, spore.lerp(Color(0.8, 0.3, 0.6), 0.4))
			_crown_mushroom(t, Vector3(0, ty + 0.3, 0), 4.3, 1.9, spore)
			for k in 4:   # glowing spore veins running up the stone
				var a := k * TAU / 4.0 + 0.4
				var y := 1.2
				while y < TOWER_H - 0.5:
					var len := randf_range(0.8, 1.6)
					var r := lerpf(2.7, 2.2, (y - 0.8) / TOWER_H) + 0.02
					var aa := a + randf_range(-0.12, 0.12)
					var vein := Gfx.part(Gfx.box(Vector3(0.09, len, 0.05)), spore, Vector3(cos(aa) * r, y + len * 0.5, sin(aa) * r), true)
					vein.rotation = Vector3(0, -aa + PI * 0.5, randf_range(-0.4, 0.4))
					t.add_child(vein)
					y += len * 0.9
	var motes := CPUParticles3D.new()   # spores rising off the cap
	motes.amount = 40
	motes.lifetime = 4.0
	motes.position = Vector3(0, ty + 5.0, 0)
	motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	motes.emission_sphere_radius = 3.5
	motes.direction = Vector3.UP
	motes.spread = 30.0
	motes.gravity = Vector3(0, 0.6, 0)
	motes.initial_velocity_min = 0.3
	motes.initial_velocity_max = 0.9
	var mm := SphereMesh.new()
	mm.radius = 0.07
	mm.height = 0.14
	mm.radial_segments = 6
	mm.rings = 3
	var mmat := StandardMaterial3D.new()
	mmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mmat.albedo_color = spore * 1.6
	mm.material = mmat
	motes.mesh = mm
	t.add_child(motes)
	_omni(t, Vector3(0, ty + 2.0, 0), spore, 4.5, 32.0)
	var beam := CylinderMesh.new()   # a soft spore-coloured pillar of light, seen from anywhere
	beam.top_radius = 0.3
	beam.bottom_radius = 1.4
	beam.height = CEILING_Y - ty - 7.0
	beam.radial_segments = 10
	var bm := StandardMaterial3D.new()
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	bm.albedo_color = Color(spore, 0.16)
	var bmi := MeshInstance3D.new()
	bmi.mesh = beam
	bmi.material_override = bm
	bmi.position.y = ty + 7.0 + beam.height * 0.5
	bmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	t.add_child(bmi)
	# the door with a torch either side
	t.add_child(Gfx.part(Gfx.box(Vector3(1.6, 2.6, 0.4)), Color(0.05, 0.04, 0.03), Vector3(0, 2.1, 2.55)))
	t.add_child(Gfx.part(Gfx.box(Vector3(2.2, 0.4, 0.6)), RUIN_STONE, Vector3(0, 3.55, 2.6)))
	for sx: float in [-1.3, 1.3]:
		t.add_child(Gfx.part(Gfx.cyl(0.07, 0.6), Color(0.3, 0.2, 0.1), Vector3(sx, 2.4, 2.75)))
		t.add_child(Gfx.part(Gfx.sphere(0.16), BEACON, Vector3(sx, 2.8, 2.75), true))
	_omni(t, Vector3(0, 2.8, 3.6), BEACON, 2.0, 9.0)
	# moss, shelf fungus and mushrooms round the foot
	var col := CavernFlora.palette(T)
	for k in 5:
		var a := randf() * TAU
		var y := randf_range(1.5, 9.0)
		var r3 := lerpf(2.7, 2.2, (y - 0.8) / TOWER_H)
		var f := CavernFlora.placed("Mushroom_Laetiporus", randf_range(0.6, 1.0), Vector3(cos(a) * r3, y, sin(a) * r3), -a + PI * 0.5)
		if f != null:
			CavernFlora.glow_model(f, col, 0.6)
			t.add_child(f)
	for k in 8:
		var a := randf() * TAU
		var sm := CavernFlora.placed(SMALL_SHROOMS[k % 3], randf_range(0.4, 1.1), Vector3(cos(a), 0, sin(a)) * randf_range(3.6, 4.6), randf() * TAU)
		if sm != null:
			CavernFlora.glow_model(sm, CavernFlora.palette(T), 0.5)
			t.add_child(sm)
	# the path to the door (2026-12-21, was glowing discs): worn flagstones with moss between,
	# lit by little glowing mushrooms either side every few steps
	var door := pos + (Vector3.ZERO - pos).normalized() * 3.6
	var fwd := door.normalized()
	var across := fwd.cross(Vector3.UP)
	var n := int(door.length() / 0.95)
	for i in n:
		var f := (i + 0.5) / n
		var p := door * f
		for s: float in [-0.5, 0.5]:
			if randf() < 0.1:
				continue   # a missing stone
			var flag := CylinderMesh.new()   # rounded, uneven flagstones, sunk into the floor
			flag.top_radius = randf_range(0.36, 0.46)
			flag.bottom_radius = flag.top_radius + 0.04
			flag.height = 0.14
			flag.radial_segments = randi_range(6, 8)
			flag.rings = 1
			var st := Gfx.part(flag, RUIN_STONE.lerp(Color(0.55, 0.5, 0.4), randf()).darkened(randf_range(0.0, 0.2)),
				p + across * (s * 0.9 + randf_range(-0.06, 0.06)) + fwd * randf_range(-0.08, 0.08) + Vector3(0, -0.04, 0))   # (only 3 cm proud: no sunken feet)
			st.rotation = Vector3(randf_range(-0.04, 0.04), randf() * TAU, randf_range(-0.04, 0.04))
			st.scale = Vector3(1.0, 1.0, randf_range(0.8, 1.0))
			add_child(st)
		if i % 4 == 2:
			for s: float in [-1.0, 1.0]:
				var sm := CavernFlora.placed(SMALL_SHROOMS[randi() % 3], randf_range(0.6, 0.9), p + across * s * randf_range(1.5, 1.8), randf() * TAU)
				if sm != null:
					CavernFlora.glow_model(sm, BEACON.lerp(CavernFlora.palette(T), 0.5), 0.8)
					add_child(sm)


# ---------------- Terraced cliffs and fungal shelves (the ring, 2026-12-21) ----------------
# The ring read as one straight wall in a square. Now its cliff faces are broken by rounded
# rock terraces (two rows, overhanging: each step is taller than a double jump, so nobody climbs
# past the lock), and giant shelf fungus ledges grow out from the ring's inner edge at its
# height: once the ring is open you can walk out onto them (they count as ring, ledge.bridges).
const TERRACE_ROWS := [4.6, 9.2]
## y < 0: keep off the whole ramp (shelves: so you can't step onto one from the ramp before the
## ring opens). A terrace at height y may sit over the ramp with headroom, or under its surface.
func _terrace_skip(side: int, along: float, margin: float, y: float = -1.0) -> bool:
	if not _in_grotto(side, along, margin).is_empty():
		return true   # the temple's mouth
	var a0 := Ledge.RAMP_A0 - 3.0 - margin
	var a1 := Ledge.RAMP_A1 + 4.0 + margin
	if along < a0 or along > a1:
		return false
	if y < 0.0:
		return true
	var span := Ledge.RAMP_A1 - Ledge.RAMP_A0
	var h0 := Ledge.H * clampf((along - margin - Ledge.RAMP_A0) / span, 0.0, 1.0)
	var h1 := Ledge.H * clampf((along + margin + 2.0 - Ledge.RAMP_A0) / span, 0.0, 1.0)
	return not (y - 1.0 > h1 + 3.0 or y + 1.0 < h0 - 0.6)

# ---------------- Fallen logs, moss and grass (2026-12-21) ----------------
const BARK := Color(0.3, 0.2, 0.13)
const HEARTWOOD := Color(0.62, 0.45, 0.28)
const MOSS_COL := Color(0.22, 0.36, 0.13)
const LOGS := 16

func _build_logs() -> void:
	var made := 0
	for tries in 200:
		if made >= LOGS:
			break
		var pos := Vector3(randf_range(-FLOOR + 6.0, FLOOR - 6.0), 0, randf_range(-FLOOR + 6.0, FLOOR - 6.0))
		if pos.length() < 12.0 or not _is_free(pos, 3.2) or ground_y(pos.x, pos.z) > 0.05:
			continue
		_log(pos, randf() * TAU, randf_range(3.0, 6.0), randf_range(0.35, 0.6), false)
		made += 1

## A log lying on the ground along `yaw`: bark, pale cut ends (a dark hole when hollow), moss
## along the top, shelf fungus and little mushrooms on its sides, ferns round it. Solid.
func _log(pos: Vector3, yaw: float, length: float, r: float, hollow: bool) -> void:
	var body := StaticBody3D.new()
	body.position = pos
	body.rotation.y = yaw
	add_child(body)
	_reserve(pos, length * 0.5 + 0.5, false)
	var trunk := Gfx.part(Gfx.cyl(r, length), BARK.lerp(Color(0.25, 0.22, 0.18), randf() * 0.5), Vector3(0, r * 0.9, 0))
	trunk.rotation.z = PI * 0.5
	body.add_child(trunk)
	for sx: float in [-1.0, 1.0]:   # the cut ends: heartwood rings, or a dark hollow
		var end := Gfx.part(Gfx.cyl(r * 0.9, 0.04), HEARTWOOD if not hollow else Color(0.06, 0.04, 0.03), Vector3(sx * (length * 0.5 + 0.01), r * 0.9, 0))
		end.rotation.z = PI * 0.5
		body.add_child(end)
		if not hollow:
			var ring := Gfx.part(Gfx.cyl(r * 0.5, 0.05), HEARTWOOD.darkened(0.25), Vector3(sx * (length * 0.5 + 0.02), r * 0.9, 0))
			ring.rotation.z = PI * 0.5
			body.add_child(ring)
	for k in int(length / 1.2):   # moss in lumps along the top
		var m := Gfx.part(Gfx.sphere(1.0), MOSS_COL.lightened(randf() * 0.15), Vector3(-length * 0.45 + (k + randf()) * 1.2, r * 1.75, randf_range(-0.1, 0.1)))
		m.scale = Vector3(randf_range(0.5, 0.8), 0.15, r * 0.75)
		body.add_child(m)
	for k in 2:   # snapped-off branch stubs
		var st := Gfx.part(Gfx.cyl(r * 0.22, r * 1.1), BARK, Vector3(randf_range(-length * 0.3, length * 0.3), r * 1.6, randf_range(-0.2, 0.2)))
		st.rotation = Vector3(randf_range(-0.6, 0.6), 0, randf_range(-0.5, 0.5))
		body.add_child(st)
	var glow := CavernFlora.palette(T)
	for k in randi_range(2, 4):   # shelf fungus and mushrooms on the sides
		var sz := -1.0 if randf() < 0.5 else 1.0
		var f := CavernFlora.placed("Mushroom_Laetiporus" if k % 2 == 0 else "Mushroom_Oyster", randf_range(0.35, 0.6) * (1.0 + r), Vector3(randf_range(-length * 0.4, length * 0.4), r * randf_range(0.6, 1.3), sz * r * 0.95), 0.0 if sz > 0 else PI)
		if f != null:
			if randf() < 0.5:
				CavernFlora.glow_model(f, glow, 0.5)
			body.add_child(f)
	for k in 3:   # ferns and small mushrooms round it
		var fp := Vector3(randf_range(-length * 0.5, length * 0.5), 0, (r + randf_range(0.1, 0.5)) * (-1.0 if randf() < 0.5 else 1.0))
		var pl := CavernFlora.placed(SMALL_PLANTS[randi() % SMALL_PLANTS.size()] if k < 2 else SMALL_SHROOMS[randi() % 3], randf_range(0.35, 0.7), fp, randf() * TAU)
		if pl != null:
			body.add_child(pl)
	var cs := CollisionShape3D.new()
	var cy := CylinderShape3D.new()
	cy.radius = r
	cy.height = length
	cs.shape = cy
	cs.position.y = r * 0.9
	cs.rotation.z = PI * 0.5
	body.add_child(cs)

## Grass tufts and moss patches over the ground floor, in patches (a noise map), clear of
## everything reserved. Two MultiMeshes, so thousands cost two draws.
func _build_grass_moss() -> void:
	var noise := FastNoiseLite.new()
	noise.seed = randi()
	noise.frequency = 0.035
	var thin: float = [0.4, 0.7, 1.0, 1.0, 1.0][Settings.quality_now()]
	var tufts: Array = []
	var moss: Array = []
	var step := 1.15
	var n := int(FLOOR * 2.0 / step)
	for gx in n:
		for gz in n:
			var p := Vector3(-FLOOR + (gx + randf()) * step, 0, -FLOOR + (gz + randf()) * step)
			if absf(p.x) > FLOOR - 1.0 or absf(p.z) > FLOOR - 1.0:
				continue
			var dens := clampf(0.5 + 0.7 * noise.get_noise_2d(p.x, p.z), 0.0, 1.0)
			if not _is_free(p, 0.3):
				continue
			p.y = ground_y(p.x, p.z)
			if randf() < dens * 0.9 * thin:
				var b := Basis(Vector3.UP, randf() * TAU).scaled(Vector3.ONE * randf_range(0.6, 1.25) * (0.7 + dens * 0.5))
				tufts.append([Transform3D(b, p), MOSS_COL.lerp(Color(0.42, 0.55, 0.2), randf()).lerp(Color(0.3, 0.45, 0.3), randf() * 0.3)])
			if randf() < (1.0 - dens) * 0.1 * thin:   # a soft clump of moss: a few low mounds
				for k in randi_range(2, 4):
					var off := Vector3(randf_range(-0.4, 0.4), -0.03, randf_range(-0.4, 0.4))
					var mb := Basis(Vector3.UP, randf() * TAU).scaled(Vector3(randf_range(0.3, 0.6), randf_range(0.06, 0.12), randf_range(0.25, 0.5)))
					moss.append([Transform3D(mb, p + off), MOSS_COL.darkened(randf_range(0.1, 0.4)).lerp(Color(0.25, 0.3, 0.12), randf() * 0.4)])
	_multi(_tuft_mesh(), tufts, false)
	var mound := SphereMesh.new()
	mound.radius = 1.0
	mound.height = 2.0
	mound.radial_segments = 8
	mound.rings = 4
	_multi(mound, moss, false)

func _tuft_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 7:
		var a := i * TAU / 7.0 + randf() * 0.4
		var out := Vector3(cos(a), 0, sin(a))
		var side := out.cross(Vector3.UP) * 0.035
		var base := out * 0.06
		var h := randf_range(0.3, 0.55)
		var tip := out * randf_range(0.12, 0.22) + Vector3(0, h, 0)
		st.set_color(Color(0.45, 0.45, 0.45))
		st.add_vertex(base - side)
		st.set_color(Color(0.45, 0.45, 0.45))
		st.add_vertex(base + side)
		st.set_color(Color(1.25, 1.3, 1.1))
		st.add_vertex(tip)
	st.generate_normals()
	return st.commit()

func _multi(mesh: Mesh, parts: Array, glow: bool) -> void:
	if parts.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = parts.size()
	for i in parts.size():
		mm.set_instance_transform(i, parts[i][0])
		mm.set_instance_color(i, parts[i][1])
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 1.0
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	if glow:
		mat.emission_enabled = true
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.visibility_range_end = 70.0
	add_child(mmi)

# ---------------- Overgrowth (2026-12-21) ----------------
# Lots more shelf fungus and vines: vines hang from the whole ring edge (some with a glowing
# bulb) and down the outer walls from high up, and shelf fungus is stacked up the cliffs.
# All visual (no collision), merged with the rest of the map.
const VINE_GREENS := [Color(0.12, 0.24, 0.08), Color(0.16, 0.3, 0.1), Color(0.1, 0.2, 0.12), Color(0.2, 0.28, 0.08)]
## Vines are drawn as three MultiMeshes (stems, leaves, bulbs): thousands of pieces in three
## draws, and nothing for the map's merge step to chew through (it took 25 s as separate parts)
var _vine_parts := {"stem": [], "leaf": [], "bulb": []}   # [Transform3D, Color]
func _vine(_parent: Node3D, top: Vector3, length: float, sway: Vector3, bulb: bool) -> void:
	var col: Color = VINE_GREENS[randi() % VINE_GREENS.size()]
	var segs := maxi(2, int(length / 1.6))
	var p := top
	for i in segs:
		var step := length / segs
		var nxt := p + Vector3(0, -step, 0) + sway * randf_range(-0.25, 0.25)
		var mid := (p + nxt) * 0.5
		var d := nxt - p
		var basis := Basis.from_euler(Vector3(atan2(d.z, -d.y), 0, -atan2(d.x, -d.y))).scaled(Vector3(1.0, step + 0.05, 1.0))
		_vine_parts["stem"].append([Transform3D(basis, mid), col])
		if randf() < 0.7:
			var lb := Basis(Vector3.UP, randf() * TAU).scaled(Vector3(1.0, 0.35, 0.7))
			_vine_parts["leaf"].append([Transform3D(lb, mid + Vector3(randf_range(-0.1, 0.1), 0, randf_range(-0.1, 0.1))), col.lightened(0.15)])
		p = nxt
	if bulb:
		_vine_parts["bulb"].append([Transform3D(Basis(), p), CavernFlora.palette(T)])

func _flush_vines(parent: Node3D) -> void:
	var meshes := {"stem": Gfx.box(Vector3(0.07, 1.0, 0.07)), "leaf": Gfx.sphere(0.16), "bulb": Gfx.sphere(0.12)}
	(meshes["leaf"] as SphereMesh).radial_segments = 6
	(meshes["leaf"] as SphereMesh).rings = 3
	(meshes["bulb"] as SphereMesh).radial_segments = 8
	(meshes["bulb"] as SphereMesh).rings = 4
	for k in _vine_parts:
		var parts: Array = _vine_parts[k]
		if parts.is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = meshes[k]
		mm.instance_count = parts.size()
		for i in parts.size():
			mm.set_instance_transform(i, parts[i][0])
			mm.set_instance_color(i, parts[i][1])
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.roughness = 0.9
		if k == "bulb":
			mat.emission_enabled = true
			mat.emission_energy_multiplier = 1.2
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = mat
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mmi)
	_vine_parts = {"stem": [], "leaf": [], "bulb": []}

func _build_overgrowth() -> void:
	var root := Node3D.new()
	add_child(root)
	for side in 4:
		var out := -Ledge.normal(side)
		var along_dir := Ledge.tangent(side)
		# vines over the ring's edge, all the way along
		var a := -FLOOR
		while a < FLOOR:
			a += randf_range(1.0, 2.2)
			if randf() < 0.25:
				continue
			var top := Ledge.side_point(side, a, -randf_range(0.2, 1.4), RING_H + 0.05)
			_vine(root, top, randf_range(1.5, 9.0), along_dir, randf() < 0.25)
		# vines down the outer wall, from high up
		var b := -ARENA + 2.0
		while b < ARENA - 2.0:
			b += randf_range(2.4, 4.4)
			var wt := Ledge.normal(side) * (ARENA - 0.1) + along_dir * b + Vector3(0, randf_range(18.0, 30.0), 0)
			_vine(root, wt, randf_range(4.0, 12.0), along_dir, randf() < 0.15)
		# shelf fungus stacked up the cliff face, in little clusters
		for k in 10:
			var ca := randf_range(-FLOOR + 3.0, FLOOR - 3.0)
			var cy := randf_range(1.5, RING_H - 1.5)
			var col := CavernFlora.palette(T)
			for j in randi_range(2, 4):
				var f := CavernFlora.placed("Mushroom_Laetiporus", randf_range(0.7, 1.8),
					Ledge.side_point(side, ca + randf_range(-0.8, 0.8), -0.6, cy + j * randf_range(0.5, 0.9)), 0.0)
				if f != null:
					f.rotation.y = atan2(out.x, out.z)
					if randf() < 0.5:
						CavernFlora.glow_model(f, col, 0.5)
					root.add_child(f)
	# a few strands down the watchtower
	if theme_id == "caverns":
		var tp := Vector3(0, 0, -20)
		for k in 7:
			var ang := randf() * TAU
			_vine(root, tp + Vector3(cos(ang) * 2.35, TOWER_H + 0.5, sin(ang) * 2.35), randf_range(3.0, 8.0), Vector3(cos(ang), 0, sin(ang)) * 0.3, randf() < 0.3)
	_flush_vines(root)

func _build_terraces() -> void:
	var moss: Color = T.get("moss_colors", [Color(0.1, 0.3, 0.25, 1.0)])[0]
	moss = Color(moss.r, moss.g, moss.b)
	for side in 4:
		var body := StaticBody3D.new()
		add_child(body)
		for row in TERRACE_ROWS.size():
			var y: float = TERRACE_ROWS[row]
			var along := -FLOOR + randf_range(1.0, 4.0)
			while along < FLOOR - 2.0:
				var w := randf_range(3.5, 6.5)
				var a := along + w * 0.5
				along += w + randf_range(0.5, 3.0)
				if _terrace_skip(side, a, w * 0.5, y) or randf() < 0.15:
					continue
				var depth := randf_range(1.4, 2.6) * (0.8 if row == 1 else 1.0)
				var r := Vector3(w * 0.5, randf_range(0.6, 0.9), depth)
				var c := Ledge.side_point(side, a, -0.2, y)
				var lump := Gfx.part(Gfx.sphere(1.0), T["wall"], c)
				lump.scale = r if side % 2 == 0 else Vector3(r.z, r.y, r.x)
				body.add_child(lump)
				var cs := CollisionShape3D.new()
				cs.shape = _ellipsoid_shape(lump.scale)
				cs.position = c
				body.add_child(cs)
				var cap := Gfx.part(Gfx.sphere(1.0), moss, c + Vector3(0, r.y * 0.35, 0) - Ledge.normal(side) * 0.1)
				cap.scale = lump.scale * Vector3(0.9, 0.75, 0.9)
				body.add_child(cap)
				if randf() < 0.55:   # glowing shelf fungus under the lip
					var f := CavernFlora.placed("Mushroom_Laetiporus", randf_range(0.8, 1.4), Ledge.side_point(side, a + randf_range(-w * 0.3, w * 0.3), -depth + 0.3, y - r.y - 0.4), 0.0)
					if f != null:
						var out := -Ledge.normal(side)
						f.rotation.y = atan2(out.x, out.z)
						CavernFlora.glow_model(f, CavernFlora.palette(T), 0.5)
						body.add_child(f)

func _build_fungal_shelves() -> void:
	var shelf_col := Color(0.78, 0.5, 0.26)
	var ends: Array = []
	for b in ledge.bridges:
		ends.append(b[1])
	for side in 4:
		var count := randi_range(5, 6)   # (2026-12-21: was 2-3)
		for k in count:
			for tries in 30:
				var along := randf_range(-FLOOR + 10.0, FLOOR - 10.0)
				var r := randf_range(3.0, 4.4)
				if _terrace_skip(side, along, r + 3.0):
					continue
				var c := Ledge.side_point(side, along, -r * 0.75, Ledge.H)
				var clear := true
				for e: Vector3 in ends:
					if Vector2(e.x - c.x, e.z - c.z).length() < r + 3.5:
						clear = false
				if not clear:
					continue
				ends.append(c)
				_fungal_shelf(side, along, c, r, shelf_col)
				break

func _fungal_shelf(side: int, along: float, c: Vector3, r: float, col: Color) -> void:
	var body := StaticBody3D.new()
	body.position = c
	add_child(body)
	var lean := Vector3(r, 0.55, r * 0.85) if side % 2 == 0 else Vector3(r * 0.85, 0.55, r)
	var cap := Gfx.part(Gfx.sphere(1.0), col, Vector3(0, -0.35, 0), false, 0.25, 0.75)
	cap.scale = lean
	body.add_child(cap)
	var glow := CavernFlora.palette(T)
	var gills := Gfx.part(Gfx.sphere(1.0), glow.darkened(0.3), Vector3(0, -0.6, 0), true)   # the glowing underside
	gills.scale = lean * Vector3(0.92, 0.6, 0.92)
	body.add_child(gills)
	var top := Gfx.part(Gfx.cyl(1.0, 0.08), col.lightened(0.15), Vector3(0, -0.02, 0))
	top.scale = Vector3(lean.x * 0.92, 1.0, lean.z * 0.92)
	body.add_child(top)
	var cs := CollisionShape3D.new()
	var cy := CylinderShape3D.new()
	cy.radius = r * 0.82
	cy.height = 0.6
	cs.shape = cy
	cs.position.y = -0.3
	body.add_child(cs)
	for k in 3:   # smaller shelves stacked round the rim and under it
		var a := randf() * TAU
		var f := CavernFlora.placed("Mushroom_Laetiporus", randf_range(0.7, 1.3), Vector3(cos(a) * r * 0.8, randf_range(-1.6, -0.6), sin(a) * r * 0.7), -a + PI * 0.5)
		if f != null:
			CavernFlora.glow_model(f, glow, 0.6)
			body.add_child(f)
	_omni(body, Vector3(0, -1.2, 0), glow, 1.2, 7.0).shadow_enabled = false
	# it counts as ring (high ground, enemy routing) and the rim leaves a gap where it meets it
	ledge.bridges.append([c, Ledge.side_point(side, along, 1.0, Ledge.H), r * 0.5])
	ledge.bridges.append([c, c, r * 0.8])

# ---------------- Points of interest (2026-12-21) ----------------
# The ground floor felt empty, and the box hallways near the corners (a tunnel through a
# mountain, three grottos cut into the cliffs) felt out of place now there are real tunnels
# underground. Those are off (GROTTOS_ON, _mountain's tunnel) and these fill the floor
# instead: a few of each, wherever there's room, each one solid where it should be.
const GROTTOS_ON := false
const POI_KINDS := ["fallen", "arch", "garden", "ring", "arch", "colonnade", "rotunda", "ruinwall", "obelisk",
	"colonnade", "ruinwall", "obelisk"]   # (2026-12-21: more ruins)
var poi_spots: Array = []   # [kind, position] of each one built
func _build_points_of_interest() -> void:
	var kinds := POI_KINDS.duplicate()
	kinds.shuffle()
	var made := 0
	for kind in kinds:
		for tries in 40:
			var pos := Vector3(randf_range(-FLOOR + 10.0, FLOOR - 10.0), 0, randf_range(-FLOOR + 10.0, FLOOR - 10.0))
			if pos.length() < 14.0 or not _is_free(pos, 5.5):
				continue
			pos.y = ground_y(pos.x, pos.z)
			if pos.y > 0.05:
				continue   # (not on the hills)
			match kind:
				"fallen": _poi_fallen(pos)
				"arch": _poi_arch(pos)
				"garden": _poi_garden(pos)
				"colonnade": _poi_colonnade(pos)
				"rotunda": _poi_rotunda(pos)
				"ruinwall": _poi_ruinwall(pos)
				"obelisk": _poi_obelisk(pos)
				_: _poi_ring(pos)
			made += 1
			poi_spots.append([kind, pos])
			break
	if OS.is_debug_build() and OS.has_environment("ROTBORN_DEBUG_MAP"):
		print("map: %d points of interest" % made)

## (2026-12-21: was a giant mushroom on its side, which read as a sideways mushroom) a huge
## hollow fallen trunk, mossy and sprouting fungus: you can hide behind it
func _poi_fallen(pos: Vector3) -> void:
	_log(pos, randf() * TAU, 8.5, 1.05, true)


## A ruined archway: two worked-stone pillars (one may have snapped) and a lintel or its pieces
func _poi_arch(pos: Vector3) -> void:
	var body := StaticBody3D.new()
	body.position = pos
	body.rotation.y = randf() * TAU
	add_child(body)
	var whole := randf() < 0.6
	var h := randf_range(5.0, 6.5)
	_ruin_pillar(body, Vector3(-2.2, 0, 0), h, PI, false)
	_ruin_pillar(body, Vector3(2.2, 0, 0), h if whole else h * 0.45, 0.0, not whole)
	if whole:
		body.add_child(Gfx.part(Gfx.box(Vector3(6.0, 0.7, 1.1)), RUIN_STONE, Vector3(0, h + 0.3, 0)))
	else:   # the lintel lies broken at its foot
		var piece := Gfx.part(Gfx.box(Vector3(3.2, 0.7, 1.1)), RUIN_STONE, Vector3(3.2, 0.35, 1.2))
		piece.rotation.y = 0.5
		body.add_child(piece)
	for k in 4:
		var moss := Gfx.part(Gfx.cyl(randf_range(0.6, 1.2), 0.04), RUIN_MOSS, Vector3(randf_range(-3, 3), 0.02, randf_range(-2, 2)))
		body.add_child(moss)
	_reserve(pos, 5.0, true)

## A crystal garden: a ring of clusters round a tall one, softly lit
func _poi_garden(pos: Vector3) -> void:
	var body := StaticBody3D.new()
	body.position = pos
	add_child(body)
	var col := CavernFlora.palette(T)
	CavernFlora.crystal_cluster(body, Vector3.ZERO, col, 6, randf_range(3.5, 4.5), 0.5)
	var cs := CollisionShape3D.new()
	var cy := CylinderShape3D.new()
	cy.radius = 1.0
	cy.height = 3.0
	cs.shape = cy
	cs.position.y = 1.5
	body.add_child(cs)
	for k in 5:
		var a := k * TAU / 5.0 + randf_range(-0.3, 0.3)
		CavernFlora.crystal_cluster(body, Vector3(cos(a), 0, sin(a)) * randf_range(3.0, 4.0), CavernFlora.palette(T), randi_range(3, 4), randf_range(1.0, 1.8), 0.4)
	_omni(body, Vector3(0, 2.5, 0), col, 1.6, 9.0).shadow_enabled = false
	_reserve(pos, 5.0, true)

## A colonnade: a row of pillars, some snapped off, drums lying where they fell
func _poi_colonnade(pos: Vector3) -> void:
	var body := StaticBody3D.new()
	body.position = pos
	body.rotation.y = randf() * TAU
	add_child(body)
	var n := randi_range(4, 5)
	for i in n:
		var x := (i - (n - 1) * 0.5) * 2.6
		var broken := randf() < 0.45
		_ruin_pillar(body, Vector3(x, 0, 0), randf_range(5.0, 6.2) * (0.4 if broken else 1.0), PI * 0.5, broken)
		if broken:
			var drum := Gfx.part(Gfx.cyl(0.5, 1.4), RUIN_STONE, Vector3(x + randf_range(-0.5, 0.5), 0.5, randf_range(1.2, 2.2)))
			drum.rotation = Vector3(0, randf() * TAU, PI * 0.5)
			body.add_child(drum)
	body.add_child(Gfx.part(Gfx.box(Vector3(n * 2.6 + 0.8, 0.25, 1.8)), RUIN_STONE, Vector3(0, 0.12, 0)))   # the old floor
	_reserve(pos, n * 1.5 + 1.5, true)

## A rotunda: a ring of pillars round a small round dais, a glow in the middle
func _poi_rotunda(pos: Vector3) -> void:
	var body := StaticBody3D.new()
	body.position = pos
	add_child(body)
	body.add_child(Gfx.part(Gfx.cyl(3.4, 0.3), RUIN_STONE, Vector3(0, 0.15, 0)))
	for i in 6:
		var a := i * TAU / 6.0
		_ruin_pillar(body, Vector3(cos(a) * 3.0, 0.3, sin(a) * 3.0), randf_range(3.5, 5.0) * (0.5 if i % 3 == 1 else 1.0), a, i % 3 == 1)
	var col := CavernFlora.palette(T)
	body.add_child(Gfx.part(Gfx.cyl(0.6, 0.6), RUIN_STONE, Vector3(0, 0.6, 0)))
	body.add_child(Gfx.part(Gfx.sphere(0.3), col, Vector3(0, 1.2, 0), true))
	_omni(body, Vector3(0, 1.6, 0), col, 1.4, 8.0).shadow_enabled = false
	_reserve(pos, 4.6, true)

## A ruined wall: a broken stretch of masonry with an arched window, moss along its foot
func _poi_ruinwall(pos: Vector3) -> void:
	var body := StaticBody3D.new()
	body.position = pos
	body.rotation.y = randf() * TAU
	add_child(body)
	var segs := [[-3.2, 4.2], [-1.6, 2.2], [1.6, 2.2], [3.2, randf_range(2.0, 3.8)]]   # x, height (a gap in the middle is the window)
	for sg in segs:
		var h: float = sg[1]
		var part := Gfx.part(Gfx.box(Vector3(1.6, h, 0.8)), RUIN_STONE, Vector3(sg[0], h * 0.5, 0))
		body.add_child(part)
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(1.6, h, 0.8)
		cs.shape = bs
		cs.position = Vector3(sg[0], h * 0.5, 0)
		body.add_child(cs)
	body.add_child(Gfx.part(Gfx.box(Vector3(1.8, 0.9, 0.8)), RUIN_STONE, Vector3(0, 0.45, 0)))   # the sill under the window
	var lin := Gfx.part(Gfx.box(Vector3(5.0, 0.6, 0.9)), RUIN_STONE, Vector3(0, 3.0, 0))
	body.add_child(lin)
	for k in 3:
		var rub := Gfx.part(Gfx.box(Vector3(randf_range(0.4, 0.8), 0.4, randf_range(0.4, 0.7))), RUIN_STONE, Vector3(randf_range(-3, 3), 0.2, randf_range(0.8, 1.6)))
		rub.rotation = Vector3(randf_range(-0.3, 0.3), randf() * TAU, randf_range(-0.3, 0.3))
		body.add_child(rub)
	body.add_child(Gfx.part(Gfx.box(Vector3(7.0, 0.05, 1.6)), RUIN_MOSS, Vector3(0, 0.03, 0.6)))
	_reserve(pos, 4.8, true)

## An obelisk: a tall tapering standing stone with glowing runes up one face
func _poi_obelisk(pos: Vector3) -> void:
	var body := StaticBody3D.new()
	body.position = pos
	body.rotation.y = randf() * TAU
	add_child(body)
	body.add_child(Gfx.part(Gfx.box(Vector3(2.2, 0.5, 2.2)), RUIN_STONE, Vector3(0, 0.25, 0)))
	var h := randf_range(6.0, 8.0)
	var shaft := CylinderMesh.new()
	shaft.top_radius = 0.35
	shaft.bottom_radius = 0.75
	shaft.height = h
	shaft.radial_segments = 4
	var sp := Gfx.part(shaft, RUIN_STONE, Vector3(0, 0.5 + h * 0.5, 0))
	sp.rotation.y = PI * 0.25
	body.add_child(sp)
	var cs := CollisionShape3D.new()
	var cy := CylinderShape3D.new()
	cy.radius = 0.9
	cy.height = h + 0.5
	cs.shape = cy
	cs.position.y = (h + 0.5) * 0.5
	body.add_child(cs)
	var col := CavernFlora.palette(T)
	for k in 5:
		var y := 1.2 + k * (h - 2.0) / 5.0
		var rune := Gfx.part(Gfx.box(Vector3(0.22, 0.22, 0.05)), col, Vector3(0, y, 0.75 - y / h * 0.4), true)
		rune.rotation.z = PI * 0.25
		body.add_child(rune)
	_omni(body, Vector3(0, 2.0, 1.4), col, 1.0, 6.0).shadow_enabled = false
	_reserve(pos, 2.6, true)

## A fairy ring: glowing mushrooms in a circle, a soft light in the middle (walk-through)
func _poi_ring(pos: Vector3) -> void:
	var root := Node3D.new()
	root.position = pos
	add_child(root)
	var col := CavernFlora.palette(T)
	var r := randf_range(2.6, 3.6)
	for k in 14:
		var a := k * TAU / 14.0 + randf_range(-0.08, 0.08)
		var sm := CavernFlora.placed(SMALL_SHROOMS[k % 3], randf_range(0.45, 0.9), Vector3(cos(a), 0, sin(a)) * r, randf() * TAU)
		if sm != null:
			CavernFlora.glow_model(sm, col, 0.6)
			root.add_child(sm)
	_omni(root, Vector3(0, 1.2, 0), col, 1.4, r * 2.4).shadow_enabled = false
	_reserve(pos, r + 1.0, false)

func _ruin_pillar(t: Node3D, pp: Vector3, h: float, a: float, broken: bool) -> void:
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.62
	cyl.height = h
	cs.shape = cyl
	cs.position = pp + Vector3(0, h * 0.5, 0)
	t.add_child(cs)
	t.add_child(Gfx.part(Gfx.box(Vector3(1.35, 0.45, 1.35)), RUIN_STONE, pp + Vector3(0, 0.22, 0)))
	var shaft_h := h - (0.45 if broken else 0.9)
	var shaft := CylinderMesh.new()
	shaft.top_radius = 0.46
	shaft.bottom_radius = 0.52
	shaft.height = shaft_h
	shaft.radial_segments = 14
	t.add_child(Gfx.part(shaft, RUIN_STONE, pp + Vector3(0, 0.45 + shaft_h * 0.5, 0)))
	if broken:   # a tilted stub and a chunk make the snapped-off top
		var stub := Gfx.part(Gfx.cyl(0.44, 0.5), RUIN_STONE, pp + Vector3(0.08, h - 0.05, 0))
		stub.rotation = Vector3(randf_range(-0.35, 0.35), randf() * TAU, randf_range(0.25, 0.45))
		t.add_child(stub)
		var chunk := Gfx.part(Gfx.box(Vector3(0.55, 0.5, 0.45)), RUIN_STONE, pp + Vector3(cos(a) * 0.9, 0.25 - 0.3, sin(a) * 0.9))
		chunk.rotation = Vector3(randf_range(-0.4, 0.4), randf() * TAU, randf_range(-0.4, 0.4))
		t.add_child(chunk)
	else:   # whole: a capital
		t.add_child(Gfx.part(Gfx.box(Vector3(1.25, 0.45, 1.25)), RUIN_STONE, pp + Vector3(0, h - 0.22, 0)))
	# moss wrapping a band of the shaft, thickest low down
	var m0 := randf_range(0.4, 1.0)
	var m1 := minf(h - 0.3, m0 + randf_range(1.2, 3.0))
	var band := CylinderMesh.new()
	band.top_radius = 0.49
	band.bottom_radius = 0.56
	band.height = m1 - m0
	band.radial_segments = 14
	t.add_child(Gfx.part(band, RUIN_MOSS, pp + Vector3(0, (m0 + m1) * 0.5, 0)))
	var n := clampi(int(h / 1.6), 1, 4)
	for k in n:   # shelf fungus spiralling up the outside face
		var ya := a + randf_range(-1.2, 1.2)
		var y := 0.9 + k * (h - 1.2) / n + randf_range(0.0, 0.4)
		var f := CavernFlora.placed("Mushroom_Laetiporus", randf_range(0.45, 0.75), pp + Vector3(cos(ya) * 0.5, y, sin(ya) * 0.5), -ya + PI * 0.5)
		if f != null:
			CavernFlora.glow_model(f, CavernFlora.palette(T), 0.6)
			t.add_child(f)

# Same slot as the old building, but hollow: a room you can unseal with coins.
# 2026-12-21: the room is built into the west cliff (it stood alone on the floor and looked
# lacklustre): the ring's rock is cut out round it like a grotto (_pick_grottos adds the cut),
# its front wall is flush with the cliff face and rough rock frames the doorway.
const TEMPLE_SIDE := 3        # the west cliff (Ledge.normal(3) is -X)
const TEMPLE_ALONG := -38.0   # clear of that side's ramp (along -16 .. 30)
var temple_cut := {}
func _add_sanctum() -> void:
	sanctum = Sanctum.new()
	sanctum.position = Ledge.side_point(TEMPLE_SIDE, TEMPLE_ALONG, Sanctum.HD + 0.1)
	var out := -Ledge.normal(TEMPLE_SIDE)
	sanctum.rotation.y = atan2(out.x, out.z)   # its door (+Z) faces out of the cliff
	add_child(sanctum)
	sanctum.build(T, theme_id)
	temple_cut = {"side": TEMPLE_SIDE, "along": TEMPLE_ALONG, "width": Sanctum.HW * 2.0 + 0.6,
		"depth": Sanctum.HD * 2.0 + 0.6, "height": 5.6, "kind": "temple"}
	_reserve(Ledge.side_point(TEMPLE_SIDE, TEMPLE_ALONG, -4.0), 6.5, true)   # a clear way to the door

# Old solid building, no longer used (kept for reference)
func _building(pos: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = Vector3(9, 4, 7)
	var c := _solid(pos, shape, 2.0)
	c.rotation.y = atan2(-pos.x, -pos.z)   # face the middle of the map
	_reserve(pos, 6.5, true)
	var light: Color = T["light"]
	match theme_id:
		"crypt":   # mausoleum with columns and a lit doorway
			c.add_child(Gfx.part(Gfx.box(Vector3(9, 4, 7)), T["wall"], Vector3(0, 2, 0)))
			var roof := PrismMesh.new()
			roof.size = Vector3(10, 2.0, 8)
			c.add_child(Gfx.part(roof, T["floor_b"], Vector3(0, 5.0, 0)))
			for sx in [-3.5, -1.5, 1.5, 3.5]:
				c.add_child(Gfx.part(Gfx.cyl(0.35, 4.0), T["floor_a"], Vector3(sx, 2.0, 3.7)))
			c.add_child(Gfx.part(Gfx.box(Vector3(1.8, 2.8, 0.15)), light, Vector3(0, 1.4, 3.55), true))
			_omni(c, Vector3(0, 1.8, 4.8), light, 2.5, 10.0)
		"caverns":   # crystal cluster growing out of a boulder
			c.add_child(Gfx.part(Gfx.box(Vector3(9, 4, 7)), T["wall"], Vector3(0, 2, 0)))
			var bould := Gfx.part(Gfx.sphere(4.5), T["wall"], Vector3(0, 3.0, 0))
			bould.scale = Vector3(1.1, 0.6, 0.85)
			c.add_child(bould)
			for k in 9:
				var cr := Gfx.part(Gfx.cone(0.6, randf_range(2.5, 5.5)), T["accent"], Vector3(randf_range(-3.5, 3.5), 5.0, randf_range(-2.5, 2.5)), true)
				cr.rotation = Vector3(randf_range(-0.5, 0.5), 0, randf_range(-0.5, 0.5))
				c.add_child(cr)
			_omni(c, Vector3(0, 6.0, 3.0), T["accent"], 3.0, 14.0)
		"forge":   # smelter with glowing grates
			c.add_child(Gfx.part(Gfx.box(Vector3(9, 4, 7)), Color(0.2, 0.17, 0.16), Vector3(0, 2, 0), false, 0.0, 0.5, 0.6))
			c.add_child(Gfx.part(Gfx.box(Vector3(9.4, 0.4, 7.4)), Color(0.3, 0.27, 0.25), Vector3(0, 4.2, 0), false, 0.0, 0.4, 0.8))
			for sx in [-2.5, 2.5]:
				c.add_child(Gfx.part(Gfx.cyl(0.8, 5.0), T["wall"], Vector3(sx, 6.5, -1.5)))
			for sx in [-2.8, 0.0, 2.8]:
				c.add_child(Gfx.part(Gfx.box(Vector3(1.6, 1.2, 0.1)), T["accent"], Vector3(sx, 1.4, 3.55), true))
			_omni(c, Vector3(0, 1.6, 4.8), T["accent"], 3.0, 11.0)

func _pool(pos: Vector3, radius: float) -> void:
	var glow := theme_id != "crypt"
	# The water sits clearly above its stone rim. (They used to share the same top height, so
	# the two surfaces fought over every pixel and the pool flashed cyan as the camera moved.)
	# Its own water shader keeps the glow soft and moving instead of one flat emissive disc.
	var disc := CylinderMesh.new()
	disc.top_radius = radius
	disc.bottom_radius = radius
	disc.height = 0.04
	disc.radial_segments = 48
	disc.rings = 1
	var wm := ShaderMaterial.new()
	var frozen := theme_id != "forge"   # the forge's pool is lava
	if frozen:   # frozen over: slippery (player.gd reads Scenery.ice)
		wm.shader = load("res://shaders/ice.gdshader")
		wm.set_shader_parameter("deep_color", T["pool"])
		wm.set_shader_parameter("edge_radius", radius)
		ice.append(Vector3(pos.x, pos.z, radius))
	else:
		wm.shader = load("res://shaders/water.gdshader")
		wm.set_shader_parameter("water_color", T["pool"])
		wm.set_shader_parameter("glow", 1.0 if glow else 0.0)
		wm.set_shader_parameter("edge_radius", radius)
	var p := MeshInstance3D.new()
	p.mesh = disc
	p.material_override = wm
	p.position = pos + Vector3(0, 0.1, 0)        # top at 0.12
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	var rim_mesh := CylinderMesh.new()
	rim_mesh.top_radius = radius + 0.6
	rim_mesh.bottom_radius = radius + 0.75
	rim_mesh.height = 0.1
	rim_mesh.radial_segments = 48
	var rim := Gfx.part(rim_mesh, T["floor_b"], pos + Vector3(0, 0.03, 0))   # top at 0.08
	add_child(rim)
	if glow:
		var l := OmniLight3D.new()
		l.light_color = T["pool"]
		l.light_energy = 2.0
		l.omni_range = radius * 1.8
		l.position = pos + Vector3(0, 1.5, 0)
		add_child(l)
	_reserve(pos, radius + 1.0, false)

# ---------------- Spore vents (2026-12-20) ----------------
# Where little plumes of spores rise from the ground (weather.gd build_vents): round the big
# mushrooms in the caverns (grouped, busiest spots first), along the lava river in the forge
# (embers), and by the stagnant pool, the altar and the braziers in the crypt.
const SPORE_CELL := 7.0
func _spore_spots() -> Array:
	var out: Array = tunnels.vent_spots() if tunnels != null else []   # (first: weather.gd keeps only VENT_MAX)
	match theme_id:
		"caverns":
			var cells := {}
			for n in find_children("*", "Node3D", true, false):
				if not n.has_meta("model_name"):
					continue
				var nm := str(n.get_meta("model_name"))
				if not nm.begins_with("Mushroom") or nm == "Mushroom_Laetiporus":   # (shelf fungus sits high on trunks)
					continue
				var p: Vector3 = (n as Node3D).global_position
				var key := Vector3i(floori(p.x / SPORE_CELL), floori(p.y / 4.0), floori(p.z / SPORE_CELL))
				var c: Array = cells.get(key, [Vector3.ZERO, 0])
				cells[key] = [c[0] + p, c[1] + 1]
			var list: Array = cells.values()
			list.sort_custom(func(a, b): return a[1] > b[1])
			for c in list:
				out.append(c[0] / float(c[1]))
		"forge":
			if lava != null:
				out.append_array(lava.vent_spots(11.0))
		_:
			out.append(Vector3(20, 0, 14))   # the stagnant pool
			out.append(Vector3(0, 0, -20))   # the altar
			for i in 8:   # the braziers
				var a := i * TAU / 8.0 + 0.2
				out.append(Vector3(cos(a) * 34.0, 0, sin(a) * 34.0))
	return out

# ---------------- Bridge trees: giant trees that join the upper ring (2026-12-18) ----------------
# Two huge trees near opposite corners of the ground floor. Each rises to ring height, where a
# ring of shelf fungus round its trunk makes a platform, with a glowing crown above. Two thick
# branches run from the platform to the ring on both sides of the corner: walkable bridges, so
# the ring has diagonal short cuts instead of being one big square. While the ring is locked
# its edge barrier (ledge.gd) keeps you off them.
const BRIDGE_TREE_SPOTS := [[17.0, 17.0], [15.0, 20.0], [20.0, 15.0], [22.0, 22.0], [13.0, 24.0], [24.0, 13.0],
	[26.0, 19.0], [19.0, 26.0], [12.0, 12.0], [28.0, 28.0]]   # trunk distance in from a corner (x, z)
const PLATFORM_R := 4.2
const BRIDGE_HW := 1.6   # half the width of a branch bridge's walkway
var _bark_mat: StandardMaterial3D
func _build_bridge_trees() -> void:
	# opposite corners first, so the two trees sit across the map from each other
	var corners := [[1.0, 1.0], [-1.0, -1.0]] if randf() < 0.5 else [[1.0, -1.0], [-1.0, 1.0]]
	corners += [[-corners[0][0], corners[0][1]], [corners[0][0], -corners[0][1]]]
	var made := 0
	for sg in corners:
		if made >= 2:
			break
		for c in BRIDGE_TREE_SPOTS:
			var pos := Vector3(sg[0] * (FLOOR - c[0]), 0.0, sg[1] * (FLOOR - c[1]))
			if _is_free(pos, 4.5):
				_bridge_tree(pos, sg[0], sg[1])
				made += 1
				break

func _bark() -> StandardMaterial3D:
	if _bark_mat == null:
		_bark_mat = StandardMaterial3D.new()
		var tex := "res://models/nature/Bark_TwistedTree.png"
		if ResourceLoader.exists(tex):
			_bark_mat.albedo_texture = load(tex)
		var nrm := "res://models/nature/Bark_TwistedTree_Normal.png"
		if ResourceLoader.exists(nrm):
			_bark_mat.normal_enabled = true
			_bark_mat.normal_texture = load(nrm)
		_bark_mat.albedo_color = Color(1.25, 1.05, 0.9)   # the bark texture is dark; in the cave light it went black
		_bark_mat.rim_enabled = true
		_bark_mat.rim = 0.25
		_bark_mat.uv1_triplanar = true
		_bark_mat.uv1_world_triplanar = true
		_bark_mat.uv1_scale = Vector3(0.35, 0.18, 0.35)
		_bark_mat.roughness = 0.9
		_bark_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return _bark_mat

func _bark_part(mesh: Mesh, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _bark()
	mi.position = pos
	return mi

func _bridge_tree(pos: Vector3, sx: float, sz: float) -> void:
	var body := StaticBody3D.new()
	body.position = pos
	add_child(body)
	_reserve(pos, 5.0, true)
	var col := CavernFlora.palette(T)
	# Trunk: tapering, slightly twisting segments from the floor up past the platform
	var segs := 6
	var top_y := RING_H + 5.0
	var off := Vector3.ZERO
	for k in segs:
		var y0 := top_y * k / segs
		var y1 := top_y * (k + 1) / segs
		var r0 := lerpf(2.3, 1.2, float(k) / segs)
		var r1 := lerpf(2.3, 1.2, float(k + 1) / segs)
		var m := CylinderMesh.new()
		m.bottom_radius = r0
		m.top_radius = r1
		m.height = (y1 - y0) + 0.6
		m.radial_segments = 14
		var nxt := Vector3(randf_range(-0.35, 0.35), 0, randf_range(-0.35, 0.35))
		var seg := _bark_part(m, off.lerp(nxt, 0.5) + Vector3(0, (y0 + y1) * 0.5, 0))
		seg.rotation = Vector3(nxt.z - off.z, randf() * TAU, off.x - nxt.x) * 0.15
		body.add_child(seg)
		off = nxt
	var tcs := CollisionShape3D.new()
	var tcyl := CylinderShape3D.new()
	tcyl.radius = 1.9
	tcyl.height = top_y + 8.0
	tcs.shape = tcyl
	tcs.position.y = tcyl.height * 0.5
	body.add_child(tcs)
	for k in 6:   # roots flaring out across the floor
		var a := k * TAU / 6.0 + randf_range(-0.25, 0.25)
		var rm := CylinderMesh.new()
		rm.top_radius = 0.25
		rm.bottom_radius = 0.75
		rm.height = randf_range(3.0, 4.2)
		rm.radial_segments = 8
		var root := _bark_part(rm, Vector3(cos(a), 0, sin(a)) * 2.4 + Vector3(0, 0.45, 0))
		root.rotation = Vector3(0, -a, 0)
		root.rotate_object_local(Vector3(0, 0, 1), -(PI * 0.5 + 0.35))   # thin end out from the trunk, sloping down
		body.add_child(root)
	# Crown: a huge twisted tree model with glowing fronds, standing on the platform
	var crown := CavernFlora.placed("TwistedTree_%d" % randi_range(1, 5), 17.0, Vector3(0, RING_H - 3.0, 0), randf() * TAU)
	if crown != null:
		var ab := CavernFlora._aabb(crown)
		var w := maxf(ab.size.x, ab.size.z)
		if w > 18.0:   # keep it under the ceiling and inside the map
			crown.scale *= 18.0 / w
		CavernFlora.glow_leaves(crown, col)
		body.add_child(crown)
	_omni(body, Vector3(0, RING_H + 7.0, 0), col, 2.4, 22.0)
	# Platform: a broad ring of shelf fungus round the trunk at ring height
	var plat := CylinderMesh.new()
	plat.top_radius = PLATFORM_R
	plat.bottom_radius = PLATFORM_R * 0.55
	plat.height = 0.9
	plat.radial_segments = 20
	var pm := Gfx.part(plat, Color(0.55, 0.4, 0.3), Vector3(0, RING_H - 0.45, 0), false, 0.3, 0.8)
	body.add_child(pm)
	body.add_child(Gfx.part(Gfx.cyl(PLATFORM_R + 0.1, 0.12), col.darkened(0.5), Vector3(0, RING_H - 0.82, 0), true))   # glowing gills under the rim
	var pcs := CollisionShape3D.new()
	var pcyl := CylinderShape3D.new()
	pcyl.radius = PLATFORM_R
	pcyl.height = 0.9
	pcs.shape = pcyl
	pcs.position.y = RING_H - 0.45
	body.add_child(pcs)
	for k in 9:
		var a := k * TAU / 9.0
		var shelf := CavernFlora.placed("Mushroom_Laetiporus", randf_range(0.9, 1.4), Vector3(cos(a), 0, sin(a)) * (PLATFORM_R - 0.2) + Vector3(0, RING_H - 1.2, 0), -a + PI * 0.5)
		if shelf != null:
			CavernFlora.glow_model(shelf, col, 0.6)
			body.add_child(shelf)
	# Branch bridges: from the platform to the ring on both sides of the corner
	for dir: Vector3 in [Vector3(sx, 0, 0), Vector3(0, 0, sz)]:
		var start := pos + dir * (PLATFORM_R - 0.6)
		var end := pos + dir * ((FLOOR + 1.2) - absf(pos.dot(dir)))   # 1.2 m onto the ring top
		_branch_bridge(body, start - pos, end - pos, col)
		ledge.bridges.append([Vector3(start.x, RING_H, start.z), Vector3(end.x, RING_H, end.z), BRIDGE_HW])
	ledge.bridges.append([Vector3(pos.x, RING_H, pos.z), Vector3(pos.x, RING_H, pos.z), PLATFORM_R - 0.4])
	if OS.is_debug_build() and OS.has_environment("ROTBORN_DEBUG_MAP"):
		print("map: bridge tree at ", pos)

## One thick branch lying from a (local to the tree) out to b, its top flush with the ring.
## The walkway is a flat box of collision; the branch sags a little in the middle.
func _branch_bridge(body: StaticBody3D, a: Vector3, b: Vector3, col: Color) -> void:
	var len := a.distance_to(b)
	var dir := (b - a).normalized()
	var yaw := atan2(dir.x, dir.z)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(BRIDGE_HW * 2.0, 0.6, len)
	cs.shape = bs
	cs.position = (a + b) * 0.5 + Vector3(0, RING_H - 0.3, 0)
	cs.rotation.y = yaw
	body.add_child(cs)
	var n := 4
	for k in n:   # the log, in a few slightly sagging, tapering pieces
		var f0 := float(k) / n
		var f1 := float(k + 1) / n
		var sag := sin(PI * (f0 + f1) * 0.5) * 0.25
		var m := CylinderMesh.new()
		m.bottom_radius = lerpf(1.55, 1.25, f0)
		m.top_radius = lerpf(1.55, 1.25, f1)
		m.height = len / n + 0.5
		m.radial_segments = 12
		var r: float = m.bottom_radius
		var piece := _bark_part(m, a.lerp(b, (f0 + f1) * 0.5) + Vector3(0, RING_H - r + 0.08 - sag, 0))
		piece.rotation = Vector3(PI * 0.5, yaw, 0)   # lying along the bridge
		body.add_child(piece)
	# a strip of moss along the top, small mushrooms, and glowing vines hanging below
	var moss := Gfx.part(Gfx.box(Vector3(1.3, 0.05, len - 0.6)), Color(0.13, 0.2, 0.07), (a + b) * 0.5 + Vector3(0, RING_H + 0.05, 0))
	moss.rotation.y = yaw
	body.add_child(moss)
	var side := Vector3(dir.z, 0, -dir.x)
	for k in 6:
		var p := a.lerp(b, randf_range(0.1, 0.9)) + side * randf_range(-1.1, 1.1) * (1.0 if k % 2 == 0 else -1.0)
		var sm := CavernFlora.placed(SMALL_SHROOMS[k % 3], randf_range(0.3, 0.6), p + Vector3(0, RING_H - 0.1, 0), randf() * TAU)
		if sm != null:
			if k % 2 == 0:
				CavernFlora.glow_model(sm, col, 0.6)
			body.add_child(sm)
	for k in 7:
		var hang := randf_range(1.5, 4.5)
		var p := a.lerp(b, randf_range(0.05, 0.95)) + side * randf_range(-1.0, 1.0)
		body.add_child(Gfx.part(Gfx.box(Vector3(0.08, hang, 0.08)), col.darkened(0.35), p + Vector3(0, RING_H - 1.4 - hang * 0.5, 0), k % 3 == 0))

# ---------------- Grottos: caves cut into the cliff under the ring (2026-12-18) ----------------
# Three per map, each a different size and kind, at spots along the cliffs clear of the ramps.
# The ring's rock is solid there except for the cave (ledge.gd _side_pieces), so they read as
# part of the cliff rather than props standing on the floor. Inside: dim light and dressing.
const GROTTO_ALONG := [-41.0, -32.0, 37.0, 44.0]   # cave centres along a side (ramps run -16..30)
const GROTTO_KINDS := ["crystal", "spring", "fungus"]
var grottos: Array = []
func _pick_grottos() -> void:
	grottos.clear()
	if not temple_cut.is_empty():
		grottos.append(temple_cut)   # the sealed room's hollow in the cliff
	if theme_id != "caverns" or not GROTTOS_ON:
		return
	var sides := [0, 1, 2, 3]
	sides.shuffle()
	var kinds := GROTTO_KINDS.duplicate()
	kinds.shuffle()
	for k in 3:
		var g := {"side": sides[k], "along": GROTTO_ALONG[randi() % GROTTO_ALONG.size()] + randf_range(-1.5, 1.5),
			"width": randf_range(6.0, 8.5), "depth": randf_range(7.0, 10.5), "height": randf_range(4.6, 6.2), "kind": kinds[k]}
		grottos.append(g)
		# keep the mouth clear (no pillars or cover in front of it, no spawns inside)
		_reserve(Ledge.side_point(g["side"], g["along"], -2.5), g["width"] * 0.6 + 1.0, true)
		_reserve(Ledge.side_point(g["side"], g["along"], g["depth"] * 0.5), g["width"] * 0.5, true)

## Is `along` on this side inside a grotto mouth (plus a margin)?
func _in_grotto(side: int, along: float, margin: float) -> Dictionary:
	for g in grottos:
		if g["side"] == side and absf(along - g["along"]) < g["width"] * 0.5 + margin:
			return g
	return {}

func _grotto_box(parent: Node3D, g: Dictionary, along: float, y: float, depth: float, size_adz: Vector3) -> MeshInstance3D:
	var side: int = g["side"]
	var sz := size_adz if side % 2 == 0 else Vector3(size_adz.z, size_adz.y, size_adz.x)
	var part := Gfx.part(Gfx.box(sz), T["wall"], Ledge.side_point(side, along, depth, y))
	parent.add_child(part)
	return part

func _build_grotto(g: Dictionary) -> void:
	var side: int = g["side"]
	var a: float = g["along"]
	var w: float = g["width"]
	var d: float = g["depth"]
	var hc: float = g["height"]
	var out := -Ledge.normal(side)   # from the cave toward the middle of the map
	var yaw_out := atan2(out.x, out.z)
	var root := Node3D.new()
	add_child(root)
	# the inside faces of the rock: two sides, the back and a rough ceiling (all sediment rock)
	for sgn in [-1.0, 1.0]:
		_grotto_box(root, g, a + sgn * (w * 0.5 + 0.4), hc * 0.5, d * 0.5, Vector3(0.8, hc + 0.2, d + 0.2))
	_grotto_box(root, g, a, hc * 0.5, d + 0.4, Vector3(w + 1.6, hc + 0.2, 0.8))
	_grotto_box(root, g, a, hc + 0.4, d * 0.5, Vector3(w + 1.6, 0.8, d + 0.2))
	for k in 5:   # hanging lumps so the ceiling isn't flat
		var lump := _grotto_box(root, g, a + randf_range(-w * 0.35, w * 0.35), hc - randf_range(0.1, 0.5), randf_range(1.0, d - 0.8),
			Vector3(randf_range(1.0, 2.2), randf_range(0.6, 1.4), randf_range(1.0, 2.2)))
		lump.rotation = Vector3(randf_range(-0.3, 0.3), randf() * TAU, randf_range(-0.3, 0.3))
	for k in (0 if g["kind"] == "temple" else 6):   # boulders along the inside walls (not in the temple)
		var sgn := -1.0 if k % 2 == 0 else 1.0
		var sz := randf_range(0.8, 1.6)
		var rk := CavernFlora.placed("Rock_Medium_%d" % randi_range(1, 4), sz, Ledge.side_point(side, a + sgn * (w * 0.5 - 0.5), randf_range(1.0, d - 1.0)), randf() * TAU)
		if rk != null:
			root.add_child(rk)
	# the mouth: rough rocks either side and a sagging lintel, moss hanging from it
	for sgn in [-1.0, 1.0]:
		var jag := Gfx.part(Gfx.box(Vector3(1.6, hc + 1.5, 1.8)), T["wall"], Ledge.side_point(side, a + sgn * (w * 0.5 + 0.5), -0.5, (hc + 1.5) * 0.5))
		jag.rotation = Vector3(randf_range(-0.08, 0.08), yaw_out + randf_range(-0.3, 0.3), sgn * randf_range(0.03, 0.12))
		root.add_child(jag)
	var lintel := Gfx.part(Gfx.box(Vector3(w + 2.4, 1.4, 1.6)) if side % 2 == 0 else Gfx.box(Vector3(1.6, 1.4, w + 2.4)),
		T["wall"], Ledge.side_point(side, a, -0.4, hc + 0.3))
	lintel.rotation.y = randf_range(-0.05, 0.05)
	root.add_child(lintel)
	var moss: Color = T.get("moss_colors", [Color(0.1, 0.3, 0.25, 1.0)])[0]
	for k in randi_range(5, 8):
		var len := randf_range(0.6, 2.4)
		root.add_child(Gfx.part(Gfx.box(Vector3(0.12, len, 0.08)), Color(moss.r, moss.g, moss.b).darkened(randf_range(0.0, 0.3)),
			Ledge.side_point(side, a + randf_range(-w * 0.45, w * 0.45), -1.25, hc - 0.4 - len * 0.5)))
	# inside, by kind
	var col := CavernFlora.palette(T)
	if g["kind"] == "temple":   # the sealed room fills it (sanctum.gd): just the rock round its mouth
		return
	match g["kind"]:
		"crystal":   # lined with crystals, brightest at the back
			for k in 7:
				var sgn := -1.0 if k % 2 == 0 else 1.0
				var dd := d - 0.8 if k == 6 else randf_range(1.5, d - 1.0)
				var aa := a if k == 6 else a + sgn * (w * 0.5 - 0.6)
				CavernFlora.crystal_cluster(root, Ledge.side_point(side, aa, dd), col, randi_range(3, 5), randf_range(1.2, 2.6) if k < 6 else 3.2, 0.5)
			for k in 3:
				var cc := CavernFlora.crystal_mesh(k)
				var hang := MeshInstance3D.new()   # crystals growing down from the ceiling
				hang.mesh = cc
				hang.material_override = CavernFlora.crystal_material(col)
				var hh := randf_range(0.8, 1.5)
				hang.scale = Vector3(hh * 0.4 / 0.36, hh, hh * 0.4 / 0.36)
				hang.position = Ledge.side_point(side, a + randf_range(-w * 0.3, w * 0.3), randf_range(2.0, d - 1.5), hc + 0.1)
				hang.rotation = Vector3(PI + randf_range(-0.3, 0.3), randf() * TAU, randf_range(-0.3, 0.3))
				root.add_child(hang)
			_omni(root, Ledge.side_point(side, a, d * 0.6, hc * 0.6), col, 2.2, d + 4.0)
		"spring":   # a glowing pool at the back, ferns round it
			var pool := CylinderMesh.new()
			pool.top_radius = minf(w, d) * 0.32
			pool.bottom_radius = pool.top_radius
			pool.height = 0.04
			pool.radial_segments = 32
			var wm := ShaderMaterial.new()
			wm.shader = load("res://shaders/water.gdshader")
			wm.set_shader_parameter("water_color", T["pool"])
			wm.set_shader_parameter("glow", 1.0)
			wm.set_shader_parameter("edge_radius", pool.top_radius)
			var pm := MeshInstance3D.new()
			pm.mesh = pool
			pm.material_override = wm
			pm.position = Ledge.side_point(side, a, d * 0.62, 0.06)
			root.add_child(pm)
			root.add_child(Gfx.part(Gfx.cyl(pool.top_radius + 0.35, 0.08), T["floor_b"], Ledge.side_point(side, a, d * 0.62, 0.02)))
			for k in 8:
				var ang := k * TAU / 8.0
				var fp := pm.position + Vector3(cos(ang), 0, sin(ang)) * (pool.top_radius + 0.6)
				fp.y = 0.0
				var fern := CavernFlora.placed(["Fern_1", "Fern_2", "Plant_2"][k % 3], randf_range(0.4, 0.8), fp, randf() * TAU)
				if fern != null:
					root.add_child(fern)
			_omni(root, pm.position + Vector3(0, 1.2, 0), T["pool"], 2.4, d + 3.0)
		_:   # "fungus": a den of glowing mushrooms, one big cap in the middle
			var big := CavernFlora.placed_fit("Mushroom_Common", hc - 0.6, 3.0, Ledge.side_point(side, a, d * 0.6), randf() * TAU)
			if big != null:
				CavernFlora.glow_model(big, col, 0.6)
				root.add_child(big)
			for k in 12:
				var sm := CavernFlora.placed(SMALL_SHROOMS[k % 3], randf_range(0.4, 1.1),
					Ledge.side_point(side, a + randf_range(-w * 0.42, w * 0.42), randf_range(0.8, d - 0.6)), randf() * TAU)
				if sm != null:
					CavernFlora.glow_model(sm, CavernFlora.palette(T), 0.6)
					root.add_child(sm)
			for k in 4:
				var shelf := CavernFlora.placed("Mushroom_Laetiporus", randf_range(0.5, 0.8),
					Ledge.side_point(side, a + (w * 0.5 - 0.2) * (-1.0 if k % 2 == 0 else 1.0), randf_range(1.0, d - 1.0), randf_range(1.0, hc - 1.0)), 0.0)
				if shelf != null:
					CavernFlora.glow_model(shelf, col, 0.6)
					root.add_child(shelf)
			_omni(root, Ledge.side_point(side, a, d * 0.5, hc - 1.0), col, 2.0, d + 4.0)
	if OS.is_debug_build() and OS.has_environment("ROTBORN_DEBUG_MAP"):
		print("map: grotto ", g["kind"], " side ", side, " along ", snappedf(a, 0.1), " at ", Ledge.side_point(side, a, 0.0))

# ---------------- Cliffs: the face of the upper ring, seen from the ground ----------------
# Rough rock columns of different widths and depths, all full height and flush with the
# ring's top (so there's no ledge to stand on). Each has collision. In the caverns: moss
# hanging from the rim, shelf fungus and crystals at the foot.
func _build_cliffs() -> void:
	var caverns := theme_id == "caverns"
	var moss: Color = T.get("moss_colors", [Color(0.1, 0.3, 0.25, 1.0)])[0]
	moss = Color(moss.r, moss.g, moss.b)
	for side in 4:
		var body := StaticBody3D.new()
		add_child(body)
		# Solid rock face behind the columns, the full length of the side. The ring itself is
		# only collision plus a thin top, so where the columns stop (over each ramp) you used
		# to see through it to the outer wall, with the ring's floor floating in mid air.
		# (split around the grotto mouths, with the face above each mouth kept)
		var spans: Array = [[-FLOOR, FLOOR]]
		for g in grottos:
			if g["side"] != side:
				continue
			var g0: float = g["along"] - g["width"] * 0.5
			var g1: float = g["along"] + g["width"] * 0.5
			var nxt: Array = []
			for sp in spans:
				if g1 <= sp[0] or g0 >= sp[1]:
					nxt.append(sp)
					continue
				if g0 > sp[0]:
					nxt.append([sp[0], g0])
				if g1 < sp[1]:
					nxt.append([g1, sp[1]])
			spans = nxt
			var above: float = RING_H - 0.1 - g["height"]
			var abox := Vector3(g1 - g0, above, 1.0) if side % 2 == 0 else Vector3(1.0, above, g1 - g0)
			add_child(Gfx.part(Gfx.box(abox), T["wall"], Ledge.side_point(side, g["along"], 0.5, g["height"] + above * 0.5)))
		for sp in spans:
			var ln: float = sp[1] - sp[0]
			var back := Vector3(ln, RING_H - 0.1, 1.0) if side % 2 == 0 else Vector3(1.0, RING_H - 0.1, ln)
			add_child(Gfx.part(Gfx.box(back), T["wall"], Ledge.side_point(side, (sp[0] + sp[1]) * 0.5, 0.5, (RING_H - 0.1) * 0.5)))
		var along := -FLOOR
		var k := 0
		while along < FLOOR:
			var w := randf_range(1.6, 3.2)
			var a := along + w * 0.5
			along += w * randf_range(0.75, 0.95)
			k += 1
			if a > Ledge.RAMP_A0 - 1.5 and a < Ledge.RAMP_A1 + 1.5:
				continue   # the ramp runs here
			var depth := randf_range(0.3, 1.5)
			var hgt := RING_H
			var bottom := 0.0
			var gr := _in_grotto(side, a, w * 0.5)
			if not gr.is_empty():   # over a cave mouth: the column hangs from the rim down to the lintel
				bottom = gr["height"] + 0.9
				hgt = RING_H - bottom
				k = 2   # (so no fungus or crystals get placed at its missing foot)
			var c := Ledge.side_point(side, a, -depth * 0.5, bottom + hgt * 0.5)
			var size := Vector3(w, hgt, depth + 0.2) if side % 2 == 0 else Vector3(depth + 0.2, hgt, w)
			var part := Gfx.part(Gfx.box(size), T["wall"], c)
			part.rotation.y = randf_range(-0.06, 0.06)
			add_child(part)
			var cs := CollisionShape3D.new()
			var bs := BoxShape3D.new()
			bs.size = size
			cs.shape = bs
			cs.position = c
			cs.rotation.y = part.rotation.y
			body.add_child(cs)
			if not caverns:
				continue
			if k % 3 == 0:   # moss hanging over the rim
				for m in randi_range(2, 4):
					var len := randf_range(0.8, 3.2)
					var strand := Gfx.part(Gfx.box(Vector3(0.12, len, 0.08)), moss.darkened(randf_range(0.0, 0.3)),
						Ledge.side_point(side, a + randf_range(-w * 0.4, w * 0.4), -depth - 0.08, RING_H - len * 0.5))
					add_child(strand)
			if k % 5 == 1:   # shelf fungus climbing the column
				var vc := CavernFlora.palette(T)
				for m in 3:
					var shelf := CavernFlora.placed("Mushroom_Laetiporus", randf_range(0.5, 0.8),
						Ledge.side_point(side, a + randf_range(-0.5, 0.5), -depth - 0.2, 1.0 + m * 1.6), 0.0)
					if shelf != null:
						var out := -Ledge.normal(side)
						shelf.rotation.y = atan2(out.x, out.z)
						CavernFlora.glow_model(shelf, vc, 0.35)
						add_child(shelf)
			if k % 7 == 3 and not (a > Ledge.RAMP_A0 - 7.0 and a < Ledge.RAMP_A0):   # crystals at the foot (solid, but too low to climb out from; none in the mouth of a ramp)
				var cp := Ledge.side_point(side, a, -depth - 0.7)
				CavernFlora.crystal_cluster(self, cp, CavernFlora.palette(T), randi_range(3, 5), randf_range(1.2, 2.2), 0.5)
				var cc := CylinderShape3D.new()
				cc.radius = 0.8
				cc.height = 2.0
				var ccs := CollisionShape3D.new()
				ccs.shape = cc
				ccs.position = cp + Vector3(0, 1.0, 0)
				body.add_child(ccs)
				_reserve(cp, 1.2, true)

# ---------------- The upper ring's outer wall and walkway ----------------
# The ring is a 14 m band between the cliff edge and the outer wall. It used to be a bare
# floor in front of a flat 30 m slab, which read as a big empty area. Now the outer wall is
# broken rock: buttresses of different widths, depths and heights (some up to the ceiling),
# with rubble at their feet, and a few of the map's "trees" (the theme's pillars) growing up
# there. Everything stays in the outer third of the band: the inner 9 m is a clear walkway
# (enemies spawn and walk there, main.gd / ledge.gd).
const RING_CLEAR := 9.5   # nothing solid closer to the cliff edge than this (m)

func _build_ring_dressing() -> void:
	var caverns := theme_id == "caverns"
	var deep := ARENA - FLOOR   # depth of the outer wall, from the cliff edge
	var moss: Color = T.get("moss_colors", [Color(0.1, 0.3, 0.25, 1.0)])[0]
	moss = Color(moss.r, moss.g, moss.b)
	for side in 4:
		var body := StaticBody3D.new()
		add_child(body)
		var along := -ARENA
		var k := 0
		while along < ARENA:
			var w := randf_range(2.0, 4.6)
			var a := along + w * 0.5
			along += w * randf_range(0.7, 0.9)
			k += 1
			var jut := randf_range(0.6, 2.4) if randf() < 0.8 else randf_range(2.4, 3.2)
			var h := randf_range(3.5, 11.0) if randf() < 0.8 else CEILING_Y - RING_H
			var c := Ledge.side_point(side, a, deep - jut * 0.5 + 0.1, RING_H + h * 0.5)
			var size := Vector3(w, h, jut + 0.2) if side % 2 == 0 else Vector3(jut + 0.2, h, w)
			var part := Gfx.part(Gfx.box(size), T["wall"], c)
			part.rotation.y = randf_range(-0.07, 0.07)
			add_child(part)
			var cs := CollisionShape3D.new()
			var bs := BoxShape3D.new()
			bs.size = size
			cs.shape = bs
			cs.position = c
			cs.rotation.y = part.rotation.y
			body.add_child(cs)
			var out := -Ledge.normal(side)   # from the wall toward the middle of the map
			var foot := deep - jut - 0.1      # depth of the column's front face
			# rubble at the foot (visual only, low enough to walk over)
			if k % 3 == 0:
				for r in randi_range(1, 2):
					var rp := Ledge.side_point(side, a + randf_range(-w * 0.4, w * 0.4), foot - randf_range(0.2, 0.9), RING_H)
					if caverns:
						var rk := CavernFlora.placed("Rock_Medium_%d" % randi_range(1, 4), randf_range(0.3, 0.7), rp, randf() * TAU)
						if rk != null:
							add_child(rk)
					else:
						var sz := randf_range(0.3, 0.7)
						var stone := Gfx.part(Gfx.box(Vector3(sz, sz * 0.7, sz)), T["wall"] if randf() < 0.6 else T["floor_b"], rp + Vector3(0, sz * 0.3, 0))
						stone.rotation = Vector3(randf_range(-0.4, 0.4), randf() * TAU, randf_range(-0.4, 0.4))
						add_child(stone)
			if not caverns:
				if theme_id == "forge" and k % 5 == 2:   # a seam of lava down the rock
					var seam := Gfx.part(Gfx.box(Vector3(0.25, h * 0.8, 0.12) if side % 2 == 0 else Vector3(0.12, h * 0.8, 0.25)), T["accent"],
						Ledge.side_point(side, a + randf_range(-w * 0.3, w * 0.3), foot - 0.02, RING_H + h * 0.45), true)
					add_child(seam)
				continue
			if k % 3 == 0:   # moss hanging off the top of the column
				for m in randi_range(2, 3):
					var len := randf_range(0.8, minf(3.0, h * 0.5))
					add_child(Gfx.part(Gfx.box(Vector3(0.12, len, 0.08)), moss.darkened(randf_range(0.0, 0.3)),
						Ledge.side_point(side, a + randf_range(-w * 0.4, w * 0.4), foot - 0.05, RING_H + minf(h, 9.0) - len * 0.5)))
			if k % 4 == 1:   # shelf fungus up the face (cheap now: merged at a simpler LOD)
				var vc := CavernFlora.palette(T)
				for m in 3:
					var shelf := CavernFlora.placed("Mushroom_Laetiporus", randf_range(0.5, 0.8),
						Ledge.side_point(side, a + randf_range(-0.6, 0.6), foot - 0.2, RING_H + 1.0 + m * 1.5), 0.0)
					if shelf != null:
						shelf.rotation.y = atan2(out.x, out.z)
						CavernFlora.glow_model(shelf, vc, 0.35)
						add_child(shelf)
			elif k % 4 == 3:   # mushrooms or crystals at the foot
				var fp := Ledge.side_point(side, a, foot - 0.8, RING_H)
				if randf() < 0.5:
					CavernFlora.crystal_cluster(self, fp, CavernFlora.palette(T), randi_range(3, 5), randf_range(1.2, 2.4), 0.5)
				else:
					for m in randi_range(2, 4):
						var sm := CavernFlora.placed(["Mushroom_RedCap", "Mushroom_Common"][m % 2], randf_range(0.5, 1.4),
							fp + Vector3(randf_range(-0.8, 0.8), 0, randf_range(-0.8, 0.8)) * (out.abs() * -1.0 + Vector3.ONE), randf() * TAU)
						if sm != null:
							CavernFlora.glow_model(sm, CavernFlora.palette(T), 0.5)
							add_child(sm)
		# a few of the theme's pillars up there too, against the wall, away from the ramp tops
		var slots := [-50.0, -20.0, 8.0, 44.0]
		slots.shuffle()
		for i in 1:
			var a: float = slots[i] + randf_range(-4.0, 4.0)
			_add_pillar(Ledge.side_point(side, a, randf_range(RING_CLEAR + PILLAR_RADIUS + 0.3, deep - PILLAR_RADIUS - 1.0), RING_H))

# ---------------- Mountains and caves on the ground floor ----------------
# 2026-12-18: the floor felt too open. Two craggy rock mountains you go round (and can hide
# behind), and two caves: rock mounds with a tunnel straight through, dim inside, with a
# light and crystals. All solid; enemies path round or through them like any other rock.
# Each one lists a few spots, best first; it takes the first that's clear (the ramps,
# hills, the sealed room and the pool all keep space around them).
const MOUNTAINS := [   # [x, z, footprint radius] choices
	[[42.0, -42.0, 9.0], [44.0, -36.0, 8.0], [-40.0, -40.0, 8.0]],
	[[-44.0, 42.0, 8.0], [-42.0, 46.0, 7.0], [40.0, 44.0, 8.0]],
]
const CAVES := [   # [x, z, yaw of the tunnel] choices
	[[-40.0, -45.0, 0.0], [-45.0, -38.0, PI * 0.5], [10.0, -42.0, 0.0]],
	[[46.0, 47.5, PI * 0.25], [-46.0, -20.0, PI * 0.5], [20.0, -46.0, 0.0]],
]
const CAVE_R := 10.0   # room a cave needs around its centre
const CAVE_ROOF := 7.0  # top of a cave's roof (HC + 2), where a tunnel mountain's peak stands

func _build_formations() -> void:
	var first := true
	for choices in MOUNTAINS:
		for m in choices:
			var pos := Vector3(m[0], 0, m[1])
			if _is_free(pos, m[2]):
				_mountain(pos, m[2], false)   # (2026-12-21: no tunnel hallway through it any more)
				first = false
				break
	# (2026-12-18: the two free-standing caves are gone. Caves are now part of the map: the
	# grottos in the cliffs, and the first mountain has a tunnel through its foot.)

## A rock crag: a tall peak with lower spurs around it, each piece solid
var tunnel_at := Vector4.ZERO   # x, y, z, yaw of the mountain tunnel (w = 0 and xyz = 0: none)
## tunnel: a cave runs through its foot (along a random direction), the peak sits on its roof
func _mountain(pos: Vector3, r: float, tunnel: bool = false) -> void:
	var body := StaticBody3D.new()
	body.position = pos
	add_child(body)
	var caverns := theme_id == "caverns"
	var pieces := [[Vector3.ZERO, r * 0.55, randf_range(14.0, 18.0)]]   # offset, half width, height
	if tunnel:
		var yaw := randf() * PI
		_cave(pos, yaw)
		tunnel_at = Vector4(pos.x, pos.y, pos.z, yaw)
		var ax := Vector3(cos(yaw), 0, -sin(yaw))    # the tunnel's direction (its local x)
		var side_dir := Vector3(sin(yaw), 0, cos(yaw))
		pieces = [[Vector3(0, CAVE_ROOF, 0), r * 0.5, randf_range(8.0, 11.0)]]   # peak on the roof
		for sgn in [-1.0, 1.0]:
			for k in 3:
				var off: Vector3 = ax * randf_range(-r * 0.6, r * 0.6) + side_dir * sgn * randf_range(7.0, 8.5)
				pieces.append([off, randf_range(r * 0.25, r * 0.38), randf_range(5.0, 11.0)])
	else:
		for k in 6:
			var a := k * TAU / 6.0 + randf_range(-0.3, 0.3)
			var d := randf_range(r * 0.45, r * 0.7)
			pieces.append([Vector3(cos(a) * d, 0, sin(a) * d), randf_range(r * 0.25, r * 0.4), randf_range(4.0, 10.0)])
	for p in pieces:
		var off: Vector3 = p[0]
		var hw: float = p[1]
		var h: float = p[2]
		var yaw := randf() * TAU
		var size := Vector3(hw * 2.0, h, hw * 2.0 * randf_range(0.75, 1.1))
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(size.x * 0.9, size.y, size.z * 0.9)
		cs.shape = bs
		cs.position = off + Vector3(0, h * 0.5, 0)
		cs.rotation.y = yaw
		var rk: Node3D = CavernFlora.placed("Rock_Big_%d" % randi_range(1, 2), h, off, yaw) if caverns else null
		if rk != null:   # stretch the boulder model over the box it stands for
			var ab := CavernFlora._aabb(rk)
			var s := rk.scale.y
			rk.scale = Vector3(size.x / maxf(ab.size.x, 0.1), s, size.z / maxf(ab.size.z, 0.1))
			body.add_child(rk)
		else:
			body.add_child(cs)   # (a boulder gets only its own wrap from _solidify: a box just under it can jam a hero between the two)
			var part := Gfx.part(Gfx.box(size), T["wall"], off + Vector3(0, h * 0.5, 0))
			part.rotation.y = yaw
			body.add_child(part)
			var cap := Gfx.part(Gfx.box(Vector3(size.x * 0.7, size.y * 0.2, size.z * 0.7)), T["wall"], off + Vector3(0, h + size.y * 0.06, 0))
			cap.rotation = Vector3(randf_range(-0.2, 0.2), yaw + 0.4, randf_range(-0.2, 0.2))
			body.add_child(cap)
	if caverns:   # crystals and fungus clinging to the lower slopes
		for k in 3:
			var a := randf() * TAU
			CavernFlora.crystal_cluster(body, Vector3(cos(a), 0, sin(a)) * (r * 0.85), CavernFlora.palette(T), randi_range(3, 5), randf_range(1.5, 3.0), 0.6)
	_solidify(body)   # (the boxes alone stopped below the rocks' tops)
	_reserve(pos, r + 1.5, true)
	if OS.is_debug_build() and OS.has_environment("ROTBORN_DEBUG_MAP"):
		print("map: mountain at ", pos)

## A rock mound with a tunnel through it (along local X), lit inside
func _cave(pos: Vector3, yaw: float) -> void:
	const L := 16.0    # tunnel length
	const W := 6.5     # inner width
	const HC := 5.0    # inner height
	const WALL := 3.5  # side wall thickness
	var body := StaticBody3D.new()
	body.position = pos
	body.rotation.y = yaw
	add_child(body)
	var wall: Color = T["wall"]
	var boxes := [   # [center, size]: two side walls and the roof
		[Vector3(0, HC * 0.5 + 0.5, W * 0.5 + WALL * 0.5), Vector3(L, HC + 1.0, WALL)],
		[Vector3(0, HC * 0.5 + 0.5, -W * 0.5 - WALL * 0.5), Vector3(L, HC + 1.0, WALL)],
		[Vector3(0, HC + 1.0, 0), Vector3(L, 2.0, W + WALL * 2.0)],
	]
	for b in boxes:
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = b[1]
		cs.shape = bs
		cs.position = b[0]
		body.add_child(cs)
		body.add_child(Gfx.part(Gfx.box(b[1]), wall, b[0]))
	# the mound over it, and ragged rocks framing both mouths
	var mound := Gfx.part(Gfx.sphere(1.0), wall, Vector3(0, HC + 2.6, 0))   # its bottom stays above the tunnel roof
	mound.scale = Vector3(L * 0.5, 2.6, W * 0.5 + WALL + 0.8)
	body.add_child(mound)
	for end in [-1.0, 1.0]:
		for side in [-1.0, 1.0]:
			var chunk := Gfx.part(Gfx.box(Vector3(2.2, randf_range(3.5, 6.5), 2.4)), wall,
				Vector3(end * (L * 0.5 - 0.6), 2.2, side * (W * 0.5 + 1.4)))
			chunk.rotation = Vector3(randf_range(-0.15, 0.15), randf_range(-0.4, 0.4), side * randf_range(0.05, 0.2))
			body.add_child(chunk)
		var lintel := Gfx.part(Gfx.box(Vector3(2.0, 1.4, W + 2.0)), wall, Vector3(end * (L * 0.5 - 0.4), HC + 0.4, 0))
		lintel.rotation.x = randf_range(-0.08, 0.08)
		body.add_child(lintel)
	# inside: a dim glow so you can see who's in there with you
	var glow: Color = CavernFlora.palette(T) if theme_id == "caverns" else T["accent"]
	_omni(body, Vector3(0, HC - 0.8, 0), glow, 1.6, 9.0)
	if theme_id == "caverns":
		for side in [-1.0, 1.0]:
			CavernFlora.crystal_cluster(body, Vector3(randf_range(-4.0, 4.0), 0, side * (W * 0.5 - 0.5)), glow, randi_range(3, 4), randf_range(0.8, 1.4), 0.3)
	_solidify(body)   # the mound and the rocks round the mouths
	_reserve(pos, CAVE_R, true)
	if OS.is_debug_build() and OS.has_environment("ROTBORN_DEBUG_MAP"):
		print("map: cave at ", pos)

# ---------------- Hills: walkable mounds that break up the flat floor ----------------
const HILLS := [   # x, z, radius, height, flat top?
	[-18.0, 24.0, 9.0, 2.6, false], [28.0, -12.0, 10.0, 3.0, false], [-22.0, -30.0, 8.0, 2.2, true],
	[8.0, 34.0, 7.5, 1.8, true], [34.0, 32.0, 8.0, 2.4, false], [-36.0, -10.0, 6.0, 1.6, false],
]

var _hills: Array = []   # the HILLS entries actually built
func _build_hills() -> void:
	_hills.clear()
	for h in HILLS:
		var pos := Vector3(h[0], 0, h[1])
		if not _is_free(pos, h[2] * 0.8):
			continue
		_hill(pos, h[2], h[3], h[4])
		_hills.append(h)

## Floor height here (the hills; everything else on the ground floor is at 0)
func ground_y(x: float, z: float) -> float:
	var y := 0.0
	for h in _hills:
		y = maxf(y, _hill_height(Vector2(x - h[0], z - h[1]).length(), h[2], h[3], h[4]))
	return y

# ---------------- Undergrowth: the "mushroom forest" floor (caverns, 2026-12-18) ----------------
# Clumps of small mushrooms, ferns, leafy plants and pebbles scattered over the ground floor,
# thick in some patches and thin in others (a noise map), clear of pillars, landmarks, pools,
# ramps and the start area. Nothing here has collision: it's all ankle height. The meshes are
# placed bare (no model instances) and merged into chunks that fade out past ~50 m.
const UNDERGROWTH_CELL := 4.0
const SMALL_SHROOMS := ["Mushroom_Common", "Mushroom_RedCap", "Mushroom_Oyster"]
const SMALL_PLANTS := ["Plant_1", "Plant_7", "Fern_1", "Fern_2", "Plant_2"]
const PEBBLES := ["Pebble_Round_1", "Pebble_Round_2", "Pebble_Round_3"]
func _build_undergrowth() -> Node3D:
	var root := Node3D.new()
	add_child(root)
	var noise := FastNoiseLite.new()
	noise.seed = randi()
	noise.frequency = 0.045
	var pal: Array = T.get("palette", [T["light"]])
	var glows := [pal[randi() % pal.size()], pal[randi() % pal.size()]]   # two glow colors, so the pieces share materials
	var n := int(FLOOR * 2.0 / UNDERGROWTH_CELL)
	# lighter on the Low and Medium quality presets (it costs ~2.5 ms a frame at full density on
	# integrated graphics); Custom counts as full
	var thin: float = [0.45, 0.7, 1.0, 1.0, 1.0][Settings.quality_now()]
	for gx in n:
		for gz in n:
			var pos := Vector3(-FLOOR + (gx + randf()) * UNDERGROWTH_CELL, 0.0, -FLOOR + (gz + randf()) * UNDERGROWTH_CELL)
			if absf(pos.x) > FLOOR - 1.5 or absf(pos.z) > FLOOR - 1.5:
				continue
			var dens := clampf(0.5 + 0.6 * noise.get_noise_2d(pos.x, pos.z), 0.0, 1.0)
			if randf() > lerpf(0.1, 0.95, dens) * thin or not _is_free(pos, 0.7):
				continue
			var items := 1 + int(dens * 3.5 + randf())
			for k in items:
				var a := randf() * TAU
				var p := pos + Vector3(cos(a), 0, sin(a)) * randf_range(0.0, 1.3)
				p.y = ground_y(p.x, p.z) - 0.03
				var r := randf()
				var mi: MeshInstance3D
				if r < 0.55:
					var tall := randf() < 0.08 + dens * 0.1
					mi = CavernFlora.bare(SMALL_SHROOMS[randi() % 3], randf_range(0.8, 1.4) if tall else randf_range(0.22, 0.6), p, randf() * TAU)
					if mi != null and randf() < 0.4:
						CavernFlora.glow_mesh(mi, glows[randi() % 2])
				elif r < 0.82:
					mi = CavernFlora.bare(SMALL_PLANTS[randi() % SMALL_PLANTS.size()], randf_range(0.25, 0.65), p, randf() * TAU)
				else:
					mi = CavernFlora.bare(PEBBLES[randi() % 3], randf_range(0.08, 0.22), p, randf() * TAU)
				if mi != null:
					mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					root.add_child(mi)
	return root

# ---------------- Glowing floor fungus (2026-12-21) ----------------
# Bioluminescent things scattered over the cave floor, in the map's glow colours:
# - clusters of tall glowing mushrooms (some with a soft light)
# - puffball mounds: little heaps of glowing spheres
# - coral fungus: clumps of glowing fingers reaching up
# - fairy rings: a circle of tiny glowing caps
# - mycelium threads: glowing veins branching across the floor
# None of it blocks movement. It all merges into the map chunks (Gfx.bake) except the halos.
const GLOW_SPOTS := 110
const GLOW_LIGHTS := 18
func _build_glow_floor() -> void:
	var pal: Array = T.get("palette", [T["light"]])
	var lights := 0
	var placed := 0
	for attempt in GLOW_SPOTS * 6:
		if placed >= GLOW_SPOTS:
			break
		var pos := Vector3(randf_range(-FLOOR + 4.0, FLOOR - 4.0), 0, randf_range(-FLOOR + 4.0, FLOOR - 4.0))
		if not _is_free(pos, 1.6):
			continue
		pos.y = ground_y(pos.x, pos.z)
		placed += 1
		var col: Color = pal[randi() % pal.size()]
		var kind := randi() % 5
		match kind:
			0:   # tall glowing mushroom cluster
				for k in randi_range(3, 6):
					var a := randf() * TAU
					var p := pos + Vector3(cos(a), 0, sin(a)) * randf_range(0.0, 1.1)
					p.y = ground_y(p.x, p.z) - 0.02
					_glow_shroom(self, p, randf_range(0.45, 1.6), randf_range(0.22, 0.5), col if randf() < 0.75 else pal[randi() % pal.size()])
				if lights < GLOW_LIGHTS:
					lights += 1
					_omni(self, pos + Vector3(0, 1.2, 0), col, 0.9, 6.0)
			1:   # puffball mound
				for k in randi_range(5, 11):
					var a := randf() * TAU
					var rr := randf_range(0.08, 0.3)
					var p := pos + Vector3(cos(a), 0, sin(a)) * randf_range(0.0, 0.8)
					p.y = ground_y(p.x, p.z) + rr * 0.6
					var ball := Gfx.part(Gfx.sphere(rr), col.lerp(Color(1, 1, 1), randf() * 0.25), p, true)
					ball.scale.y = 0.85
					add_child(ball)
				_halo(self, pos + Vector3(0, 0.3, 0), 1.6, col, 0.3)
			2:   # coral fungus: glowing fingers
				for k in randi_range(6, 12):
					var a := randf() * TAU
					var p := pos + Vector3(cos(a), 0, sin(a)) * randf_range(0.0, 0.6)
					p.y = ground_y(p.x, p.z) - 0.02
					var h := randf_range(0.25, 0.85)
					var tip := p + Vector3(randf_range(-0.18, 0.18), h, randf_range(-0.18, 0.18))
					_seg(self, p, tip, randf_range(0.035, 0.06), col.darkened(0.35))
					add_child(Gfx.part(Gfx.sphere(0.07), col.lightened(0.3), tip, true))
				_halo(self, pos + Vector3(0, 0.5, 0), 1.4, col, 0.28)
			3:   # fairy ring of tiny glowing caps
				var rad := randf_range(1.0, 1.8)
				var n := int(rad * 9.0)
				for k in n:
					var a := k * TAU / n + randf_range(-0.1, 0.1)
					var p := pos + Vector3(cos(a), 0, sin(a)) * rad * randf_range(0.92, 1.08)
					p.y = ground_y(p.x, p.z) - 0.01
					var h := randf_range(0.06, 0.18)
					add_child(Gfx.part(Gfx.cyl(0.02, h), Color(0.9, 0.88, 0.8), p + Vector3(0, h * 0.5, 0)))
					var cap := Gfx.part(Gfx.sphere(randf_range(0.05, 0.09)), col, p + Vector3(0, h, 0), true)
					cap.scale.y = 0.5
					add_child(cap)
			_:   # mycelium threads branching over the floor, a glowing knot in the middle
				for k in randi_range(5, 8):
					var dir := randf() * TAU
					var p := pos + Vector3(0, 0.03, 0)
					for st in 4:
						dir += randf_range(-0.5, 0.5)
						var q := p + Vector3(cos(dir), 0, sin(dir)) * randf_range(0.4, 0.8)
						q.y = ground_y(q.x, q.z) + 0.03
						_seg(self, p, q, 0.025, col, true)
						p = q
				var knot := Gfx.part(Gfx.sphere(0.16), col.lightened(0.3), pos + Vector3(0, 0.08, 0), true)
				knot.scale.y = 0.5
				add_child(knot)

func _hill_height(r: float, radius: float, height: float, flat: bool) -> float:
	if r >= radius:
		return 0.0
	if flat:
		return height * smoothstep(radius, radius * 0.45, r)
	return height * (0.5 + 0.5 * cos(PI * r / radius))

func _hill(pos: Vector3, radius: float, height: float, flat: bool) -> void:
	# Built by hand (not read back from the mesh) so collision also exists in headless runs.
	# Both windings are emitted, so it shows whichever way the engine counts front faces.
	var rings := 12
	var segs := 28
	var faces := PackedVector3Array()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pt := func(ri: int, si: int) -> Vector3:
		var r := radius * float(ri) / rings
		var a := TAU * float(si) / segs
		var wob := 1.0 + 0.08 * sin(a * 3.0 + pos.x) * float(ri) / rings   # not a perfect circle
		return Vector3(cos(a) * r * wob, _hill_height(r, radius, height, flat) - 0.02, sin(a) * r * wob)
	var nrm := func(v: Vector3) -> Vector3:   # from the slope of the height curve
		var r := Vector2(v.x, v.z).length()
		var e := 0.05
		var dh := (_hill_height(r + e, radius, height, flat) - _hill_height(maxf(r - e, 0.0), radius, height, flat)) / (2.0 * e)
		var dirv := Vector2(v.x, v.z).normalized() if r > 0.001 else Vector2.ZERO
		return Vector3(-dirv.x * dh, 1.0, -dirv.y * dh).normalized()
	for ri in rings:
		for si in segs:
			var a: Vector3 = pt.call(ri, si)
			var b: Vector3 = pt.call(ri + 1, si)
			var c: Vector3 = pt.call(ri + 1, si + 1)
			var d: Vector3 = pt.call(ri, si + 1)
			for v in [a, c, b, a, d, c, a, b, c, a, c, d]:
				st.set_normal(nrm.call(v))
				st.add_vertex(v)
			for v in ([a, c, b, a, d, c] if ri > 0 else [a, c, b]):   # (at the peak the second one has no area, and bodies caught on it)
				faces.append(v)
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(faces)
	shape.backface_collision = true
	_hill_rest(pos, radius, height, flat, st.commit(), shape)

func _hill_rest(pos: Vector3, radius: float, height: float, flat: bool, mesh: ArrayMesh, shape: Shape3D) -> void:
	var body := StaticBody3D.new()
	body.position = pos
	add_child(body)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = floor_mat if floor_mat != null else Gfx.material(T["floor_a"], false)
	body.add_child(mi)
	_reserve(pos, radius + 1.0, true)
	if theme_id == "caverns":   # something on top: a big mushroom or a crystal spire
		var top := Vector3(randf_range(-1.0, 1.0), _hill_height(1.0, radius, height, flat), randf_range(-1.0, 1.0))
		if randf() < 0.5:
			var m := CavernFlora.placed_fit(["Mushroom_Common", "Mushroom_RedCap"][randi() % 2], randf_range(3.0, 7.0), 1.4, top, randf() * TAU)
			if m != null:
				CavernFlora.glow_model(m, CavernFlora.palette(T), 0.35)
				body.add_child(m)
				var cyl := CylinderShape3D.new()
				cyl.radius = 0.6
				cyl.height = 3.0
				var ccs := CollisionShape3D.new()
				ccs.shape = cyl
				ccs.position = top + Vector3(0, 1.5, 0)
				body.add_child(ccs)
		else:
			CavernFlora.crystal_cluster(body, top, CavernFlora.palette(T), randi_range(3, 6), randf_range(1.5, 3.5), 0.5)
		for k in randi_range(2, 4):   # a few rocks on the slopes
			var a := randf() * TAU
			var r := randf_range(radius * 0.3, radius * 0.75)
			var rp := Vector3(cos(a) * r, _hill_height(r, radius, height, flat) - 0.15, sin(a) * r)
			var rk := CavernFlora.placed("Rock_Medium_%d" % randi_range(1, 4), randf_range(0.4, 1.0), rp, randf() * TAU)
			if rk != null:
				body.add_child(rk)
	_solidify(body, [mi])   # the mushroom or crystals on top and the rocks (the hill itself already fits)

# Upper level: a raised ring around the whole map (ledge.gd), with a ramp on each side
func _add_ring() -> void:
	ledge = Ledge.new()
	add_child(ledge)
	_pick_grottos()
	ledge.grottos = grottos
	ledge.build(T, floor_mat)
	for g in grottos:
		_build_grotto(g)
	for i in 4:   # keep pillars, cover and spawns off the ramps
		var a := Ledge.RAMP_A0 - 2.0
		while a <= Ledge.RAMP_A1:
			_reserve(Ledge.side_point(i, a, -Ledge.RAMP_W * 0.5), 4.5, true)
			a += 6.0

func _lamp(pos: Vector3) -> void:
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.2
	cyl.height = 4.5
	var l := _solid(pos, cyl, 2.25)
	_reserve(pos, 1.2, true)
	var light: Color = T["light"]
	match theme_id:
		"crypt":   # iron brazier on a stand
			l.add_child(Gfx.part(Gfx.cyl(0.12, 3.8), Color(0.15, 0.14, 0.14), Vector3(0, 1.9, 0), false, 0.0, 0.5, 0.7))
			l.add_child(Gfx.part(Gfx.cyl(0.5, 0.4), Color(0.15, 0.14, 0.14), Vector3(0, 3.9, 0), false, 0.0, 0.5, 0.7))
			l.add_child(Gfx.part(Gfx.cone(0.4, 0.8), light, Vector3(0, 4.4, 0), true))
		"caverns":   # tall glowing mushroom (real model), each in its own color
			light = CavernFlora.palette(T)
			var mm := CavernFlora.placed_fit("Mushroom_RedCap", 4.6, 2.2, Vector3.ZERO, randf() * TAU)
			if mm != null:
				CavernFlora.glow_model(mm, light, 0.8)
				l.add_child(mm)
			else:
				l.add_child(Gfx.part(Gfx.cyl(0.18, 4.0), Color(0.8, 0.78, 0.7), Vector3(0, 2.0, 0)))
		"forge":   # chained cauldron of fire
			l.add_child(Gfx.part(Gfx.box(Vector3(0.3, 3.6, 0.3)), Color(0.12, 0.1, 0.1), Vector3(0, 1.8, 0), false, 0.0, 0.4, 0.8))
			l.add_child(Gfx.part(Gfx.cyl(0.55, 0.5), Color(0.12, 0.1, 0.1), Vector3(0, 3.85, 0), false, 0.0, 0.4, 0.8))
			l.add_child(Gfx.part(Gfx.sphere(0.45), light, Vector3(0, 4.2, 0), true))
	_omni(l, Vector3(0, 4.0, 0), light, T["light_energy"], 12.0)

# ---------------- Pillars (same count and collision as the old trees) ----------------
func _build_pillars() -> void:
	var made := 0
	var tries := 0
	# 2026-12-17: fewer and further apart (was 65 with 0.8 m gaps): the floor felt crowded
	while made < PILLAR_COUNT and tries < 800:
		tries += 1
		var pos := Vector3(randf_range(-FLOOR + 3.5, FLOOR - 3.5), 0.0, randf_range(-FLOOR + 3.5, FLOOR - 3.5))
		if _is_free(pos, PILLAR_RADIUS + PILLAR_GAP):
			_add_pillar(pos)
			made += 1

## Pillar heights: about a third short, half normal, a sixth towering (2026-12-17: "some
## super tall and some short and some normal")
static func _pillar_height() -> float:
	var r := randf()
	if r < 0.32:
		return randf_range(2.2, 3.8)
	if r < 0.84:
		return randf_range(4.5, 8.0)
	return randf_range(11.0, 18.0)

func _add_pillar(pos: Vector3) -> void:
	var h := _pillar_height()
	var cyl := CylinderShape3D.new()
	cyl.radius = PILLAR_RADIUS
	cyl.height = h
	var t := _solid(pos, cyl, h * 0.5)
	_reserve(pos, PILLAR_RADIUS, true)
	t.rotation.y = randf() * TAU
	match theme_id:
		"crypt":   # broken stone column, some with a torch sconce
			t.add_child(Gfx.part(Gfx.box(Vector3(2.4, 0.5, 2.4)), T["floor_b"], Vector3(0, 0.25, 0)))
			t.add_child(Gfx.part(Gfx.cyl(1.05, h - 0.5), T["wall"], Vector3(0, 0.5 + (h - 0.5) * 0.5, 0)))
			if randf() < 0.5:
				t.add_child(Gfx.part(Gfx.box(Vector3(2.2, 0.5, 2.2)), T["floor_b"], Vector3(0, h + 0.25, 0)))
			else:
				var chunk := Gfx.part(Gfx.box(Vector3(1.2, 0.8, 1.0)), T["wall"], Vector3(1.3, 0.4, 0.6))
				chunk.rotation = Vector3(0.3, 0.4, 0.5)
				t.add_child(chunk)
			if randf() < 0.18:
				t.add_child(Gfx.part(Gfx.cyl(0.08, 0.6), Color(0.3, 0.2, 0.1), Vector3(0, 2.6, 1.15)))
				t.add_child(Gfx.part(Gfx.cone(0.15, 0.4), T["light"], Vector3(0, 3.05, 1.15), true))
				_omni(t, Vector3(0, 3.1, 1.6), T["light"], 1.4, 8.0)
		"caverns":   # eight kinds of cavern "tree" in many colors (cavern_flora.gd)
			var kind := CavernFlora.pick_kind()
			var light_ok := _flora_lights < MAX_FLORA_LIGHTS and randf() < 0.45
			if light_ok:
				_flora_lights += 1
			CavernFlora.build(kind, t, h, T, light_ok)
			CavernFlora.base_dressing(t, T)
		"forge":   # basalt column banded with glowing veins
			t.add_child(Gfx.part(Gfx.box(Vector3(1.9, h, 1.9)), T["wall"], Vector3(0, h * 0.5, 0), false, 0.0, 0.6))
			for k in 2:
				var y := randf_range(0.8, h - 0.5)
				t.add_child(Gfx.part(Gfx.box(Vector3(1.95, 0.08, 1.95)), T["accent"], Vector3(0, y, 0), true))
			t.add_child(Gfx.part(Gfx.box(Vector3(2.3, 0.3, 2.3)), T["floor_b"], Vector3(0, 0.15, 0)))

# ---------------- Wall decoration (replaces the distant forest) ----------------
func _build_wall_dressing() -> void:
	var count := 10
	for side in 4:
		for i in count:
			var f := (i + 0.5) / count * 2.0 - 1.0
			var along := f * (ARENA - 2.0)
			# (all of this sits up on the ring, against the outer wall)
			var pos: Vector3
			var rot := 0.0
			# n sits on the inner face of the wall, local +Z points into the arena
			match side:
				0:
					pos = Vector3(along, 0, -ARENA)
				1:
					pos = Vector3(along, 0, ARENA)
					rot = PI
				2:
					pos = Vector3(-ARENA, 0, along)
					rot = PI * 0.5
				_:
					pos = Vector3(ARENA, 0, along)
					rot = -PI * 0.5
			var n := Node3D.new()
			n.position = pos + Vector3(0, RING_H, 0)
			n.rotation.y = rot
			add_child(n)
			match theme_id:
				"crypt":   # buttress + burial niches
					n.add_child(Gfx.part(Gfx.box(Vector3(1.4, CEILING_Y, 0.8)), T["floor_b"], Vector3(0, CEILING_Y * 0.5, 0.0)))
					n.add_child(Gfx.part(Gfx.box(Vector3(2.0, 0.9, 0.3)), T["grout"], Vector3(2.4, 2.0, 0.05)))
					n.add_child(Gfx.part(Gfx.sphere(0.25), T["enemy_main"], Vector3(2.4, 2.0, 0.2)))
				"caverns":   # rock bulges, boulders and crystal veins in many colors
					var b := Gfx.part(Gfx.sphere(2.2), T["wall"], Vector3(0, randf_range(1.0, 6.0), 0.0))
					b.scale = Vector3(1.4, randf_range(1.0, 2.5), 0.5)
					n.add_child(b)
					_wall_solid(n, _ellipsoid_shape(Vector3(2.2 * 1.4, 2.2 * b.scale.y, 2.2 * 0.5)), b.position)
					if i % 2 == 0:
						var rk := CavernFlora.placed("Rock_Big_%d" % randi_range(1, 2), [randf_range(1.2, 2.0), randf_range(2.5, 4.0), randf_range(6.0, 9.0)][randi() % 3], Vector3(randf_range(-2.0, 2.0), 0, 0.6), randf() * TAU)
						if rk != null:
							n.add_child(rk)
							var ab := CavernFlora._aabb(rk)
							var cyl := CylinderShape3D.new()
							cyl.radius = maxf(ab.size.x, ab.size.z) * rk.scale.x * 0.42
							cyl.height = ab.size.y * rk.scale.y
							_wall_solid(n, cyl, Vector3(rk.position.x, cyl.height * 0.5, 0.6))
					if i % 3 == 0:   # crystals breaking out of the wall
						CavernFlora.crystal_cluster(n, Vector3(1.8, 0.4, 0.6), CavernFlora.palette(T), randi_range(4, 6), 2.8, 0.6)
						var cc := CylinderShape3D.new()
						cc.radius = 0.9
						cc.height = 2.6
						_wall_solid(n, cc, Vector3(1.8, 1.3, 0.6))
					if i % 4 == 1:   # shelf fungus climbing the wall
						var vc := CavernFlora.palette(T)
						for k in 4:
							var shelf := CavernFlora.placed("Mushroom_Laetiporus", randf_range(0.6, 0.9), Vector3(-1.5 + sin(k * 1.3) * 0.5, 1.0 + k * 1.6, 0.6), 0.0)
							if shelf != null:
								shelf.set_meta("no_hull", true)   # (solid shelves would make a ladder up the wall)
								CavernFlora.glow_model(shelf, vc, 0.6)
								n.add_child(shelf)
				"forge":   # pillar with a lava fall down the wall
					n.add_child(Gfx.part(Gfx.box(Vector3(1.6, CEILING_Y, 0.8)), T["floor_b"], Vector3(0, CEILING_Y * 0.5, 0.0)))
					if i % 3 == 1:
						n.add_child(Gfx.part(Gfx.box(Vector3(1.4, CEILING_Y, 0.1)), T["accent"], Vector3(2.6, CEILING_Y * 0.5, 0.06), true))
			if theme_id == "caverns":
				_solidify(n)   # boulders and crystals against the wall
			if i % 3 == 1:
				_omni(n, Vector3(0, 4.0, 2.0), T["light"], T["light_energy"] * 0.8, 10.0)

# Floor patches: moss (caverns), grime (crypt), ash (forge). These used to be squashed
# spheres that stuck up through the floor, poked through pillars and swallowed the
# player's feet, and their bent normals caught the blue light as shiny circles.
# Now they are Decals: painted flat onto the floor only (cull mask), never onto
# models, so nothing can clip through them.
const FLOOR_DECAL_LAYER := 1 << 10   # render layer only the floor is on

func _build_rubble() -> void:
	var count := 70
	var cols: Array
	match theme_id:
		"crypt":
			cols = [Color(0.12, 0.11, 0.09, 0.8), Color(0.18, 0.2, 0.12, 0.6)]
		"caverns":
			cols = T.get("moss_colors", [Color(0.12, 0.3, 0.28, 0.85)])
		_:
			cols = [Color(0.16, 0.14, 0.13, 0.85), Color(0.3, 0.1, 0.04, 0.6)]
	var tex := _blob_texture()
	var made := 0
	var tries := 0
	while made < count and tries < 400:
		tries += 1
		var pos := Vector3(randf_range(-ARENA + 2.0, ARENA - 2.0), 0.0, randf_range(-ARENA + 2.0, ARENA - 2.0))
		var r := randf_range(1.5, 4.0)
		var d := Decal.new()
		d.texture_albedo = tex
		var c: Color = cols[randi() % cols.size()]
		d.modulate = Color(c.r, c.g, c.b, 1.0)
		d.albedo_mix = c.a
		if theme_id == "caverns" and randf() < 0.45:   # some moss glows faintly
			d.texture_emission = tex
			d.emission_energy = 0.6
		d.size = Vector3(r * 2.0, 0.6, r * 2.0 * randf_range(0.7, 1.3))
		d.position = pos
		d.rotation.y = randf() * TAU
		d.cull_mask = FLOOR_DECAL_LAYER
		d.upper_fade = 0.2
		d.lower_fade = 0.2
		d.distance_fade_enabled = true
		d.distance_fade_begin = 55.0
		d.distance_fade_length = 10.0
		add_child(d)
		made += 1

# Soft round blot with a ragged edge, made in code (white; the decal tints it)
static var _blob: Texture2D
func _blob_texture() -> Texture2D:
	if _blob != null:
		return _blob
	var n := 64
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.seed = 7
	noise.frequency = 0.08
	for y in n:
		for x in n:
			var dx := (x + 0.5) / n * 2.0 - 1.0
			var dy := (y + 0.5) / n * 2.0 - 1.0
			var d := sqrt(dx * dx + dy * dy) + noise.get_noise_2d(x, y) * 0.35
			var a := clampf(1.0 - smoothstep(0.45, 0.95, d), 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, a))
	_blob = ImageTexture.create_from_image(img)
	return _blob

# ---------------- Cover (same count and box collision as before) ----------------
func _build_cover() -> void:
	var made := 0
	var tries := 0
	while made < COVER_COUNT and tries < 300:
		tries += 1
		var pos := Vector3(randf_range(-FLOOR + 5.0, FLOOR - 5.0), 0.0, randf_range(-FLOOR + 5.0, FLOOR - 5.0))
		var size := randf_range(0.9, 1.6) if randf() < 0.4 else randf_range(1.6, 3.0)
		if _is_free(pos, size + 1.5):
			_cover(pos, size, true)
			made += 1

# Crypt: sarcophagus-like stone block. Caverns: crystal-crusted boulder. Forge: iron-bound crate.
func _cover(pos: Vector3, size: float, solid: bool) -> void:
	var body: Node3D
	if solid:
		var bs := BoxShape3D.new()
		bs.size = Vector3(size, size, size)
		body = _solid(pos, bs, size * 0.5)
		_reserve(pos, size * 0.8, true)
	else:
		body = Node3D.new()
		body.position = pos
		add_child(body)
	body.rotation.y = randf() * TAU
	var half := size * 0.5
	match theme_id:
		"crypt":
			body.add_child(Gfx.part(Gfx.box(Vector3(size, size, size)), T["floor_a"], Vector3(0, half, 0)))
			body.add_child(Gfx.part(Gfx.box(Vector3(size * 1.08, size * 0.12, size * 1.08)), T["wall"], Vector3(0, size * 0.98, 0)))
			body.add_child(Gfx.part(Gfx.box(Vector3(size * 0.12, size * 0.5, size * 1.01)), T["floor_b"], Vector3(0, size * 0.55, 0)))
		"caverns":   # crystal outcrop, or a real boulder with fungus on top (same box collision)
			var cc := CavernFlora.palette(T)
			if randf() < 0.6:   # 2026-12-18: crystals grow from a low rock collar, not perched on a boulder
				var collar := CavernFlora.placed("Rock_Medium_%d" % randi_range(1, 4), size * 0.42, Vector3.ZERO, randf() * TAU)
				if collar != null:
					var cab := CavernFlora._aabb(collar)
					collar.scale = Vector3(size * 1.15 / maxf(cab.size.x, 0.1), collar.scale.y, size * 1.15 / maxf(cab.size.z, 0.1))
					body.add_child(collar)
				CavernFlora.crystal_cluster(body, Vector3(0, size * 0.2, 0), cc, randi_range(4, 6), size * 1.6, size * 0.3)
				CavernFlora.crystal_shards(body, Vector3(0, 0.05, 0), cc, randi_range(4, 6), size * 0.6, size * 0.45)
				if solid:
					_solidify(body)   # (the crystals stood well above the box)
				return
			var rk := CavernFlora.placed("Rock_Medium_%d" % randi_range(1, 4), size * 1.05, Vector3.ZERO, randf() * TAU)
			if rk != null:
				var ab := CavernFlora._aabb(rk)
				rk.scale = Vector3(size * 1.05 / maxf(ab.size.x, 0.1), rk.scale.y, size * 1.05 / maxf(ab.size.z, 0.1))
				body.add_child(rk)
			else:
				body.add_child(Gfx.part(Gfx.box(Vector3(size, size, size)), T["wall"], Vector3(0, half, 0)))
			for k in randi_range(2, 4):   # mushrooms on the boulder
				var m := CavernFlora.placed("Mushroom_RedCap" if k % 2 == 0 else "Mushroom_Common", randf_range(0.35, 0.6),
					Vector3(randf_range(-half, half) * 0.5, size * 0.95, randf_range(-half, half) * 0.5), randf() * TAU)
				if m != null:
					CavernFlora.glow_model(m, CavernFlora.palette(T), 0.5)
					body.add_child(m)
		"forge":
			var iron := Color(0.28, 0.25, 0.24)
			body.add_child(Gfx.part(Gfx.box(Vector3(size, size, size)), Color(0.22, 0.13, 0.08), Vector3(0, half, 0)))
			body.add_child(Gfx.part(Gfx.box(Vector3(size * 1.03, size * 0.12, size * 1.03)), iron, Vector3(0, size * 0.2, 0), false, 0.0, 0.4, 0.8))
			body.add_child(Gfx.part(Gfx.box(Vector3(size * 1.03, size * 0.12, size * 1.03)), iron, Vector3(0, size * 0.8, 0), false, 0.0, 0.4, 0.8))
			if randf() < 0.3:
				body.add_child(Gfx.part(Gfx.box(Vector3(size * 0.7, size * 0.1, size * 0.7)), T["accent"], Vector3(0, size * 1.01, 0), true))
	if solid:
		_solidify(body)   # boulders, crystal outcrops, crates: the model itself is solid

## The cavern model a mesh belongs to ("Rock_Big_1", "Mushroom_Common"...), or ""
func _model_name(n: Node, root: Node) -> String:
	while n != null and n != root:
		if n.has_meta("model_name"):
			return str(n.get_meta("model_name"))
		n = n.get_parent()
	return ""
