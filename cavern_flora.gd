class_name CavernFlora
extends RefCounted
## Builders for the Fungal Caverns "trees" and props, so the map isn't one shape repeated.
## Every builder adds meshes under `t` (a node at the pillar's base) and stays inside the
## same 1.3 m collision radius at ground level as the old stalagmites (gameplay unchanged).
## Real models: Quaternius Stylized Nature MegaKit (CC0), in models/nature/.
## Bright colors come from the theme's "palette"; the fog and dark rock keep the cold mood.

const NATURE := "res://models/nature/"
const CavernKit := preload("res://cavern_kit.gd")   # the Blender-made models (2026-12-22); models/nature is the fallback
const KINDS := ["stalagmite", "umbrella", "cluster", "deadwood", "glowtree", "crystals", "shelfstack"]
const WEIGHTS := [14, 20, 16, 10, 10, 14, 12]
const BIG_SHROOMS := ["Mushroom_Common", "Mushroom_RedCap", "Mushroom_Common", "Mushroom_Oyster"]

static var _scenes: Dictionary = {}
static var _leaf_mats: Dictionary = {}

static func pick_kind() -> String:
	var total := 0
	for w in WEIGHTS:
		total += w
	var r := randi() % total
	for i in KINDS.size():
		r -= WEIGHTS[i]
		if r < 0:
			return KINDS[i]
	return KINDS[0]

static func palette(T: Dictionary) -> Color:
	var p: Array = T.get("palette", [T["light"], T["accent"]])
	return p[randi() % p.size()]

## Instantiates a model from models/nature (or null if the file is missing)
## `at`: where it will stand, which picks between the kit's variants (no dice: co-op)
static func model(name: String, at := Vector3.ZERO) -> Node3D:
	var kit := _kit_model(name, at)
	if kit != null:
		return kit
	var path := NATURE + name + ".gltf"
	if not _scenes.has(path):
		_scenes[path] = load(path) if ResourceLoader.exists(path) else null
	var ps: PackedScene = _scenes[path]
	return ps.instantiate() if ps != null else null

const KIT_NAMES := {"TwistedTree": "Sporewood", "DeadTree": "Deadwood"}
static func _kit_model(name: String, at: Vector3) -> Node3D:
	var rock := name.begins_with("Rock_") or name == "Spire"
	var kn := name
	for k in KIT_NAMES:
		if name.begins_with(k):
			kn = KIT_NAMES[k]
	# rocks: the wall color, which scenery.gd _texture_rock turns into sediment rock
	var mi := CavernKit.node(kn, Gfx.material(DungeonTheme.get_data()["wall"]) if rock else null, Vector3.ZERO, Vector3.ONE, 0.0, at)
	if mi == null:
		return null
	if not rock:
		mi.set_surface_override_material(0, CavernKit.fungus())
	var root := Node3D.new()
	root.add_child(mi)
	return root

## Model scaled so its height is `height` meters, feet on the ground
static func placed(name: String, height: float, pos: Vector3, yaw: float = 0.0) -> Node3D:
	var m := model(name, pos + Vector3(yaw, height, 0))
	if m == null:
		return null
	var aabb := _aabb(m)
	var s := height / maxf(aabb.size.y, 0.01)
	m.scale = Vector3.ONE * s
	m.position = pos - Vector3(0, aabb.position.y * s, 0)
	m.rotation.y = yaw
	m.set_meta("model_name", name)   # (scenery.gd _solidify: mushrooms get an exact hitbox)
	return m

## Like placed(), but squeezed to a footprint `width` wide: the mushroom models are wide clumps,
## so giant ones are stretched up into tall cave mushrooms that fit around a pillar.
static func placed_fit(name: String, height: float, width: float, pos: Vector3, yaw: float = 0.0) -> Node3D:
	# giants have their own models, drawn short, medium and tall so none gets pulled out of shape
	var asp := height / maxf(width, 0.01)
	var m := model(name.replace("Mushroom_", "Giant_") + ("_s" if asp < 1.65 else "_m" if asp < 3.0 else "_t")) if name.begins_with("Mushroom_") else null
	if m == null:
		m = model(name, pos)
	if m == null:
		return null
	var aabb := _aabb(m)
	var sy := height / maxf(aabb.size.y, 0.01)
	var sx := minf(width / maxf(maxf(aabb.size.x, aabb.size.z), 0.01), sy)
	m.scale = Vector3(sx, sy, sx)
	m.position = pos - Vector3((aabb.position.x + aabb.size.x * 0.5) * sx, aabb.position.y * sy, (aabb.position.z + aabb.size.z * 0.5) * sx)
	m.rotation.y = yaw
	m.set_meta("model_name", name)   # (scenery.gd _solidify: mushrooms get an exact hitbox)
	return m

## The bare mesh of a single-mesh model, as a new MeshInstance3D scaled to `height`, feet on
## the ground. Much cheaper than placed() (no scene instance), for scattering hundreds of
## small things; Gfx.bake merges them afterwards.
static var _bare: Dictionary = {}   # name -> [mesh, transform inside the model, aabb] or null
static func bare(name: String, height: float, pos: Vector3, yaw: float) -> MeshInstance3D:
	var km := CavernKit.mesh(name, pos)
	if km != null:
		var kb := km.get_aabb()
		var ks := height / maxf(kb.size.y, 0.01)
		var kmi := CavernKit.node(name, null, pos - Vector3(0, kb.position.y * ks, 0), Vector3.ONE * ks, yaw, pos)
		kmi.set_surface_override_material(0, CavernKit.fungus())
		return kmi
	if not _bare.has(name):
		_bare[name] = null
		var m := model(name)
		if m != null:
			var mis := m.find_children("*", "MeshInstance3D", true, false)
			if mis.size() > 0:
				var src: MeshInstance3D = mis[0]
				var xf := Transform3D.IDENTITY
				var n: Node = src
				while n != m and n != null:
					xf = (n as Node3D).transform * xf
					n = n.get_parent()
				_bare[name] = [src.mesh, xf, xf * src.mesh.get_aabb()]
			m.free()
	var e = _bare[name]
	if e == null:
		return null
	var aabb: AABB = e[2]
	var sc := height / maxf(aabb.size.y, 0.01)
	var mi := MeshInstance3D.new()
	mi.mesh = e[0]
	mi.transform = Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * sc), pos - Vector3(0, aabb.position.y * sc, 0)) * e[1]
	# models using the same texture share one material, so merging makes fewer surfaces
	for si in mi.mesh.get_surface_count():
		var src: Material = mi.mesh.surface_get_material(si)
		if src is BaseMaterial3D and (src as BaseMaterial3D).albedo_texture != null:
			var key: String = (src as BaseMaterial3D).albedo_texture.resource_path
			if not _shared_mats.has(key):
				_shared_mats[key] = src
			mi.set_surface_override_material(si, _shared_mats[key])
	return mi

static var _shared_mats: Dictionary = {}   # albedo texture path -> the one material used for it

static func _aabb(root: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var xf := Transform3D.IDENTITY
		var n: Node = mi
		while n != root and n != null:   # not in the tree yet, so walk the parents by hand
			xf = (n as Node3D).transform * xf
			n = n.get_parent()
		var b: AABB = xf * mi.mesh.get_aabb()
		out = b if first else out.merge(b)
		first = false
	return out

## Leaves turned into glowing, colored "spore foliage" (same alpha cut-out as the leaves)
static func glow_leaves(m: Node3D, col: Color) -> void:
	var key := col.to_html()
	for mi in m.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var src: Material = mi.mesh.surface_get_material(i)
			if CavernKit.is_fungus(mi.get_surface_override_material(i)):   # (the kit's trees: tinted spore pads)
				mi.set_surface_override_material(i, CavernKit.fungus(col))
				continue
			if src == null or not ("Leaves" in src.resource_name or "Leaf" in src.resource_name):
				continue
			if not _leaf_mats.has(key):
				var mat := StandardMaterial3D.new()
				if src is BaseMaterial3D:
					mat.albedo_texture = src.albedo_texture
				mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
				mat.alpha_scissor_threshold = 0.4
				mat.cull_mode = BaseMaterial3D.CULL_DISABLED
				mat.albedo_color = col.darkened(0.45)   # 2026-12-17: less neon (was 0.25 / 1.1)
				mat.emission_enabled = true
				mat.emission = col
				mat.emission_energy_multiplier = 0.55
				mat.roughness = 0.9
				_leaf_mats[key] = mat
			mi.set_surface_override_material(i, _leaf_mats[key])

static var _glow_mats: Dictionary = {}
static var _crystal_mats: Dictionary = {}
static var _crystal_shared: ShaderMaterial   # every tint in one, for merged meshes (Gfx.pack_info)
static var _crystal_meshes: Array = []

## Same textured material, with a soft glow in the given color (giant cave mushrooms)
static func glow_model(m: Node3D, col: Color, _energy: float = 0.45) -> void:
	for mi in m.find_children("*", "MeshInstance3D", true, false):
		glow_mesh(mi, col)

## glow_model for a single MeshInstance3D (the bare undergrowth meshes)
static func glow_mesh(mi: MeshInstance3D, col: Color) -> void:
	var energy := 0.13   # one strength for all, so pieces share materials (was 0.5, then 0.2: still blurred under bloom)
	for i in mi.mesh.get_surface_count():
		var src: Material = mi.get_surface_override_material(i)
		if src == null:
			src = mi.mesh.surface_get_material(i)
		if CavernKit.is_fungus(src):
			mi.set_surface_override_material(i, CavernKit.fungus(col))
			continue
		if not (src is BaseMaterial3D):
			continue
		var tex: Texture2D = (src as BaseMaterial3D).albedo_texture
		var key := "%s|%s" % [tex.resource_path if tex != null else str(src.get_instance_id()), col.to_html()]
		if not _glow_mats.has(key):
			var mat: BaseMaterial3D = src.duplicate()
			mat.albedo_color = src.albedo_color.lerp(col, 0.15)
			mat.emission_enabled = true
			mat.emission = col
			mat.emission_energy_multiplier = energy
			mat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
			mat.emission_texture = src.albedo_texture
			mat.rim_enabled = true   # a light rim picks the caps out from the dark
			mat.rim = 0.3
			mat.rim_tint = 0.55
			mat.roughness = minf(src.roughness, 0.7)
			mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC   # crisp at grazing angles
			_glow_mats[key] = mat
		mi.set_surface_override_material(i, _glow_mats[key])

## A real crystal shape (2026-12-18 rebuild: was six plain sides with a single point, which
## read as flat low-poly blades). Seven or eight sides that swell slightly at the waist, a
## shoulder, then a two-stage point: a ring of chamfer facets turned half a side, then the tip.
## Flat-shaded, with the height (0 base .. 1 tip) in the vertex color for the crystal shader.
static func crystal_mesh(variant: int) -> Mesh:
	var km := CavernKit.mesh("Crystal_" + "abcd"[variant % 4])
	if km != null:
		return km
	while _crystal_meshes.size() <= variant:
		var v := _crystal_meshes.size()
		var rng := RandomNumberGenerator.new()
		rng.seed = 7919 * (v + 1)
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var sides := 7 + v % 2
		var body := rng.randf_range(0.6, 0.72)
		var chamfer := body + (1.0 - body) * rng.randf_range(0.45, 0.6)
		var radii: Array = []
		for k in sides:
			radii.append(rng.randf_range(0.88, 1.08))
		var tip := Vector3(rng.randf_range(-0.04, 0.04), 1.0, rng.randf_range(-0.04, 0.04))
		var half := PI / sides
		# rings: [height, radius scale, angle offset]
		var rings := [[-0.05, 1.0, 0.0], [body * 0.45, 1.06, 0.0], [body, rng.randf_range(0.84, 0.94), 0.0],
			[chamfer, rng.randf_range(0.42, 0.52), half]]
		var pts: Array = []
		for r in rings:
			var ring: Array = []
			for k in sides:
				var ang: float = k * TAU / sides + r[2]
				var j: float = radii[k] if r[2] == 0.0 else (radii[k] + radii[(k + 1) % sides]) * 0.5
				ring.append(Vector3(cos(ang) * r[1] * j * 0.18, r[0], sin(ang) * r[1] * j * 0.18))
			pts.append(ring)
		var tris: Array = []
		for k in sides:
			var k1 := (k + 1) % sides
			for ri in 2:   # straight sides: two bands
				var lo: Array = pts[ri]
				var hi: Array = pts[ri + 1]
				tris.append([lo[k], hi[k], hi[k1]])
				tris.append([lo[k], hi[k1], lo[k1]])
			var sh: Array = pts[2]
			var ch: Array = pts[3]
			tris.append([sh[k], ch[k], sh[k1]])                         # chamfer facets
			tris.append([sh[k1], ch[k], ch[k1]])
			tris.append([ch[k], tip, ch[k1]])                           # the point
		for tri in tris:
			var n: Vector3 = (tri[2] - tri[0]).cross(tri[1] - tri[0]).normalized()
			for vtx in tri:
				st.set_normal(n)
				st.set_color(Color(clampf(vtx.y, 0.0, 1.0), 0, 0))
				st.add_vertex(vtx)
		_crystal_meshes.append(st.commit())
	return _crystal_meshes[variant]

## Small shards poking out of the ground around a cluster, so it grows out of a crystal bed
## instead of sitting on the floor like a prop
static func crystal_shards(parent: Node3D, pos: Vector3, col: Color, count: int, radius: float, size: float) -> void:
	for k in count:
		var a := k * TAU / count + randf_range(-0.4, 0.4)
		var mi := MeshInstance3D.new()
		mi.mesh = crystal_mesh(randi() % 4)
		mi.material_override = crystal_material(col)
		var hh := size * randf_range(0.5, 1.0)
		mi.scale = Vector3(hh * 0.45 * 0.5 / 0.18, hh, hh * 0.45 * 0.5 / 0.18)
		mi.position = pos + Vector3(cos(a), 0, sin(a)) * radius * randf_range(0.8, 1.15) - Vector3(0, hh * 0.15, 0)
		var lean := randf_range(0.5, 0.95)   # lean outward
		mi.rotation = Vector3(sin(a) * lean, randf() * TAU, -cos(a) * lean)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mi)

static func crystal_material(col: Color) -> ShaderMaterial:
	var key := col.to_html()
	if not _crystal_mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/crystal.gdshader")
		if ResourceLoader.exists("res://textures/caverns/noises.png"):
			m.set_shader_parameter("noises", load("res://textures/caverns/noises.png"))
		m.set_shader_parameter("tint", col)
		_crystal_mats[key] = m
		if _crystal_shared == null:
			_crystal_shared = m.duplicate()
			_crystal_shared.set_shader_parameter("packed", true)
		Gfx.pack_info[m] = [_crystal_shared, Gfx.pack(col, 0.0)]
	return _crystal_mats[key]

## A cluster of crystals of mixed size leaning out from one spot. Height in metres.
static func crystal_cluster(parent: Node3D, pos: Vector3, col: Color, count: int, height: float, spread: float) -> void:
	for k in count:
		var mi := MeshInstance3D.new()
		mi.mesh = crystal_mesh(randi() % 4)
		mi.material_override = crystal_material(col)
		var hh := height * (1.0 if k == 0 else randf_range(0.3, 0.75))
		var w := hh * (randf_range(0.42, 0.5) if k == 0 else randf_range(0.36, 0.48))   # thicker (was 0.28-0.4)
		mi.scale = Vector3(w * 0.5 / 0.18, hh, w * 0.5 / 0.18)
		var a := randf() * TAU
		var off := Vector3(cos(a), 0, sin(a)) * (0.0 if k == 0 else randf_range(0.2, 1.0) * spread)
		mi.position = pos + off - Vector3(0, hh * 0.1, 0)
		var lean := 0.0 if k == 0 else randf_range(0.25, 0.7)
		mi.rotation = Vector3(cos(a + PI * 0.5) * lean, randf() * TAU, sin(a + PI * 0.5) * -lean)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mi)

## A textured rock pulled up into a tall column (stalagmite), as wide as `width`
static func tall_rock(height: float, width: float, yaw: float) -> Node3D:
	var old := "Rock_Big_%d" % randi_range(1, 2)
	var at := Vector3(yaw, height, width)
	var m := model("Spire", at) if CavernKit.has("Spire") else model(old, at)
	if m == null:
		return null
	var aabb := _aabb(m)
	var sx := width / maxf(aabb.size.x, 0.01)
	var sy := height / maxf(aabb.size.y, 0.01)
	m.scale = Vector3(sx, sy, sx)
	m.position = Vector3(0, -aabb.position.y * sy - 0.2, 0)
	m.rotation.y = yaw
	return m

static func _omni(parent: Node3D, pos: Vector3, color: Color, energy: float, rng: float) -> void:
	var l := OmniLight3D.new()
	l.light_color = color
	l.light_energy = energy
	l.omni_range = rng
	l.position = pos
	l.shadow_enabled = false
	parent.add_child(l)

## Builds one cavern "tree" of the given kind. h = collision height (4..7 m).
## light_budget: returns true while more lights may be added (keeps the GPU happy).
static func build(kind: String, t: Node3D, h: float, T: Dictionary, light_ok: bool) -> void:
	var rock: Color = T["wall"]
	var col := palette(T)
	match kind:
		"umbrella":   # giant textured cave mushroom with a soft glow and a light under the cap
			var nm: String = BIG_SHROOMS[randi() % BIG_SHROOMS.size()]
			var m := placed_fit(nm, h + randf_range(2.0, 5.0), randf_range(4.0, 5.5), Vector3.ZERO, randf() * TAU)
			if m == null:
				build("stalagmite", t, h, T, light_ok)
				return
			glow_model(m, col, 0.35)
			t.add_child(m)
			for k in randi_range(2, 4):   # smaller ones sprouting at its foot
				var a := randf() * TAU
				var sm := placed(BIG_SHROOMS[randi() % 2], randf_range(0.6, 1.6), Vector3(cos(a), 0, sin(a)) * randf_range(0.7, 1.2), randf() * TAU)
				if sm != null:
					glow_model(sm, palette(T), 0.5)
					t.add_child(sm)
			if light_ok:
				_omni(t, Vector3(0, h * 0.8, 0), col, 1.6, 11.0)
		"cluster":   # a clump of real mushrooms of different kinds and heights
			var n := randi_range(3, 5)
			for k in n:
				var a := k * TAU / n + randf() * 0.5
				var rr := 0.0 if k == 0 else randf_range(0.5, 1.0)
				var sh := (h + 0.5) if k == 0 else randf_range(1.0, h * 0.7)
				var m := placed_fit(BIG_SHROOMS[randi() % BIG_SHROOMS.size()], sh, sh * 0.45, Vector3(cos(a) * rr, 0, sin(a) * rr), randf() * TAU)
				if m == null:
					continue
				m.rotation.x = randf_range(-0.1, 0.1)
				glow_model(m, palette(T), 0.4)
				t.add_child(m)
			if light_ok:
				_omni(t, Vector3(0, h * 0.6, 0), col, 1.2, 9.0)
		"deadwood":   # dead tree hung with bright shelf fungus
			var m := placed("DeadTree_%d" % randi_range(1, 5), h + randf_range(2.0, 5.0), Vector3.ZERO, randf() * TAU)
			if m == null:
				build("stalagmite", t, h, T, light_ok)
				return
			t.add_child(m)
			for k in randi_range(3, 6):
				var a := randf() * TAU
				var y := randf_range(0.8, h * 0.8)
				var shelf := placed("Mushroom_Laetiporus", randf_range(0.5, 0.9), Vector3(cos(a) * 0.55, y, sin(a) * 0.55), a + PI * 0.5)
				if shelf != null:
					glow_model(shelf, palette(T), 0.6)
					t.add_child(shelf)
		"glowtree":   # twisted tree whose leaves are glowing spore-fronds
			var m := placed("TwistedTree_%d" % randi_range(1, 5), h + randf_range(4.0, 7.0), Vector3.ZERO, randf() * TAU)
			if m == null:
				build("umbrella", t, h, T, light_ok)
				return
			glow_leaves(m, col)
			t.add_child(m)
			if light_ok:
				_omni(t, Vector3(0, h + 2.0, 0), col, 1.4, 12.0)
		"crystals":   # crystal spires bursting out of a low rock collar and a bed of shards
			var rockm := placed("Rock_Medium_%d" % randi_range(1, 4), 0.9, Vector3.ZERO, randf() * TAU)
			if rockm != null:   # wide and low, hugging the crystals' feet (was a lone 1-1.6 m boulder)
				var ab := _aabb(rockm)
				rockm.scale = Vector3(2.4 / maxf(ab.size.x, 0.1), rockm.scale.y, 2.4 / maxf(ab.size.z, 0.1))
				t.add_child(rockm)
			crystal_cluster(t, Vector3(0, 0.45, 0), col, randi_range(4, 6), h + 1.5, 0.6)
			crystal_shards(t, Vector3(0, 0.1, 0), col, randi_range(5, 7), 1.2, 0.9)
			if randf() < 0.5:
				crystal_cluster(t, Vector3(randf_range(-0.6, 0.6), 0.2, randf_range(-0.6, 0.6)), palette(T), 3, h * 0.5, 0.4)
			if light_ok:
				_omni(t, Vector3(0, 2.0, 0), col, 1.5, 10.0)
		"shelfstack":   # tall rock wrapped in a spiral of shelf and oyster fungus
			var rk := tall_rock(h + 1.0, 2.4, randf() * TAU)
			if rk != null:
				t.add_child(rk)
			var n := randi_range(4, 7)
			for k in n:
				var a := k * 2.4
				var y := 0.8 + k * (h - 1.0) / n
				var rr := 1.05 - 0.4 * y / (h + 1.0)
				var nm := "Mushroom_Oyster" if k % 2 == 0 else "Mushroom_Laetiporus"
				var f := placed(nm, randf_range(0.6, 1.1), Vector3(cos(a) * rr, y, sin(a) * rr), -a + PI * 0.5)
				if f != null:
					glow_model(f, palette(T), 0.6)
					t.add_child(f)
		_:   # "stalagmite": textured rock column with shelf fungus and a few crystals
			var rk := tall_rock(h + 1.5, 2.8, randf() * TAU)
			if rk != null:
				t.add_child(rk)
			for k in randi_range(2, 4):
				var a := randf() * TAU
				var y := randf_range(0.6, h * 0.7)
				var f := placed("Mushroom_Laetiporus", randf_range(0.5, 0.8), Vector3(cos(a) * 1.0, y, sin(a) * 1.0), a + PI * 0.5)
				if f != null:
					glow_model(f, palette(T), 0.6)
					t.add_child(f)
			if randf() < 0.4:
				crystal_cluster(t, Vector3(0.9, 0.3, 0.3), palette(T), 3, 1.6, 0.3)

## Small things hugging a pillar's base (inside its collision ring, so feet never clip them)
static func base_dressing(t: Node3D, T: Dictionary) -> void:
	for k in randi_range(0, 2):
		var a := randf() * TAU
		var rr := randf_range(0.9, 1.3)
		var pos := Vector3(cos(a) * rr, 0, sin(a) * rr)
		match randi() % 4:
			0:
				var m := placed("Mushroom_Common", randf_range(0.3, 0.5), pos, randf() * TAU)
				if m != null:
					t.add_child(m)
			1:
				var m := placed("Pebble_Round_%d" % randi_range(1, 3), randf_range(0.12, 0.2), pos, randf() * TAU)
				if m != null:
					m.scale *= 2.0
					m.scale.y *= 0.5
					t.add_child(m)
			2:
				var m := placed("Plant_7", 0.2, pos, randf() * TAU)
				if m != null:
					t.add_child(m)
			_:
				var m := placed("Mushroom_RedCap", randf_range(0.25, 0.45), pos, randf() * TAU)
				if m != null:
					glow_model(m, palette(T), 0.5)
					t.add_child(m)
