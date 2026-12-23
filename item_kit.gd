class_name ItemKit
extends RefCounted
## Blender models for the small things in play (2026-12-22): drops, shots, orbiting blades and orbs,
## the Rot Heart, the cursed shrine and what the ranged enemies carry. Source: tools/blender/c_items.py
## -> models/items/Items.glb, a set of named meshes. Looks only: whoever uses one keeps its own size,
## place and hit test. Every function gives null when a model is missing and the caller then
## builds its old plain shape. Nothing here may call randf()/randi() (co-op shares them).

const FILE := "res://models/items/Items.glb"
static var _meshes := {}
static var _loaded := false
static var _mats := {}
static var _fresh := {}   # materials by look

## The one shader all models use. tint: colour of the parts that take one; fill: light of its own
static func mat(tint: Color = Color.WHITE, energy: float = 1.0, fill: float = 0.03) -> ShaderMaterial:
	var key := "%s|%s|%s" % [tint.to_html(), energy, fill]
	if not _mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/item.gdshader")
		m.set_shader_parameter("tint", tint)
		m.set_shader_parameter("energy", energy)
		m.set_shader_parameter("fill", fill)
		_mats[key] = m
	return _mats[key]

static func mesh(name: String) -> Mesh:
	if not _loaded:
		_loaded = true
		var ps := load(FILE) as PackedScene if ResourceLoader.exists(FILE) else null
		if ps != null:
			var root := ps.instantiate()
			for mi in root.find_children("*", "MeshInstance3D", true, false):
				_meshes[String(mi.name)] = mi.mesh
			root.free()
	return _meshes.get(name)

static func names() -> Array:
	mesh("")   # (reads the file)
	return _meshes.keys()

static func has(name: String) -> bool:
	return mesh(name) != null

static func make(name: String, tint: Color = Color.WHITE, energy: float = 1.0, fill: float = 0.03) -> MeshInstance3D:
	var me := mesh(name)
	if me == null:
		return null
	var mi := MeshInstance3D.new()
	mi.mesh = me
	mi.material_override = mat(tint, energy, fill)
	return mi

## Adds a model to parent; null if it's missing
static func add(parent: Node, name: String, pos := Vector3.ZERO, tint: Color = Color.WHITE, energy: float = 1.0, fill: float = 0.03, shadow := false) -> MeshInstance3D:
	var mi := make(name, tint, energy, fill)
	if mi == null:
		return null
	mi.position = pos
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

# ---------------- Heroes' weapons (hero_model.gd) ----------------
const WEAPONS := {"Hammer_Double": "w_hammer", "Claymore": "w_claymore"}
## A nicer model of the same length and grip for a weapon file, or null
static func weapon(file: String) -> Node3D:
	if not WEAPONS.has(file) or not has(WEAPONS[file]):
		return null
	var root := Node3D.new()
	add(root, WEAPONS[file], Vector3.ZERO, Color.WHITE, 1.1, 0.08, true)
	return root

# ---------------- Drops (pickup.gd) ----------------
## [model, theme colour key or "", glow, light of its own]
const DROPS := {"xp": ["xp", "xp", 1.25, 0.1], "coin": ["coin", "", 0.8, 0.22], "potion": ["potion", "", 0.95, 0.06],
	"rush": ["rush", "", 1.0, 0.06], "chest": ["chest", "", 1.0, 0.1], "relic": ["relic", "boss_trim", 1.15, 0.12]}
static func drop(p: Node3D, kind: String) -> bool:
	var d: Array = DROPS.get(kind, [])
	if d.is_empty() or not has(d[0]):
		return false
	var tint: Color = DungeonTheme.c(d[1]) if d[1] != "" else Color.WHITE
	add(p, d[0], Vector3.ZERO, tint, d[2], d[3], kind == "chest")
	if kind == "chest" or kind == "relic":   # found from across the map
		p.add_child(pillar(DungeonTheme.c("coin") if kind == "chest" else tint, 5.0 if kind == "chest" else 3.4))
	return true

## A soft upright shaft of light, clear at the top
static var _pillar_mesh: ArrayMesh
static func pillar(col: Color, h: float) -> MeshInstance3D:
	if _pillar_mesh == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for k in 3:   # crossed strips, bright in the middle
			var d := Vector3(cos(k * PI / 3.0), 0, sin(k * PI / 3.0))
			for s: float in [-1.0, 1.0]:
				var q := [[Vector3.ZERO, 0.5], [d * s * 0.16, 0.0], [d * s * 0.07 + Vector3.UP, 0.0], [Vector3.UP, 0.0]]
				for i in [0, 1, 2, 0, 2, 3]:
					st.set_color(Color(1, 1, 1, q[i][1]))
					st.add_vertex(q[i][0])
		_pillar_mesh = st.commit()
	var mi := MeshInstance3D.new()
	mi.mesh = _pillar_mesh
	mi.scale = Vector3(1, h, 1)
	mi.material_override = light_mat(col, 0.8)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

## Added light whose strength comes from the corners' alpha (shafts, sweeps, shock rings)
static func light_mat(col: Color, bright: float = 1.0) -> StandardMaterial3D:
	var key := "light|%s|%s" % [col.to_html(), bright]
	if not _fresh.has(key):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		m.vertex_color_use_as_albedo = true
		m.albedo_color = Color(col.r * bright, col.g * bright, col.b * bright, col.a)
		_fresh[key] = m
	return _fresh[key]

## A plain glowing colour that keeps its hue (sparks, bolts, lines)
static func spark_mat(col: Color, bright: float = 1.25) -> StandardMaterial3D:
	var key := "spark|%s|%s" % [col.to_html(), bright]
	if not _fresh.has(key):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(col.r * bright, col.g * bright, col.b * bright)
		_fresh[key] = m
	return _fresh[key]

# ---------------- Shots (projectile.gd) ----------------
## look -> [model, points the way it flies, trail pieces, trail life, trail fall, trail colour]
const HOSTILE := {"": ["glob", false, 10, 0.3, -1.0], "spore": ["spit", false, 12, 0.45, -3.0], "thorn": ["thorn", true, 10, 0.25, 0.0],
	"mote": ["mote", false, 0, 0.0, 0.0], "curse": ["curse", false, 16, 0.6, 0.5]}
const HOT := Color(1.0, 0.3, 0.12)

static func aimed(dir: Vector3) -> Basis:
	return Basis.looking_at(dir, Vector3.UP if absf(dir.y) < 0.99 else Vector3.RIGHT)

## The mesh for a shot, or null for the old shapes. Shots that hurt you have a hot red rim built in.
static func shot(p: Node3D, look: String, hostile: bool, dir: Vector3) -> MeshInstance3D:
	if hostile:
		var h: Array = HOSTILE.get(look, HOSTILE[""])
		var m := make(h[0], Color.WHITE, 1.05, 0.1)
		if m == null:
			return null
		if h[1]:
			m.basis = aimed(dir)
		if h[2] > 0 and (Settings.get_value("fancy_fx") or look == "thorn"):   # (F off: no drips)
			p.add_child(Projectile._trail({"thorn": HOT, "curse": Color(0.72, 0.3, 1.0)}.get(look, DungeonTheme.c("enemy_shot")), h[2], h[3], h[4]))
		return m
	var name: String = look if look in ["arrow", "knife", "star"] else "shard"
	var col := DungeonTheme.c("shot")
	if look == "star":
		col = Heroes.data("emily").get("color", Color(1.0, 0.7, 0.95))
	var s := make(name, col, 1.15, 0.08)
	if s != null and name != "star":
		s.basis = aimed(dir)
	return s

# ---------------- Rings on the ground ----------------
static var _plane: PlaneMesh
static func zone(radius: float, col: Color, goal: bool) -> MeshInstance3D:
	if _plane == null:
		_plane = PlaneMesh.new()
		_plane.size = Vector2(2, 2)
	var m := ShaderMaterial.new()   # (its own: each has its own size and progress)
	m.shader = load("res://shaders/zone.gdshader")
	m.set_shader_parameter("color", col)
	m.set_shader_parameter("radius", radius)
	m.set_shader_parameter("goal", 1.0 if goal else 0.0)
	var mi := MeshInstance3D.new()
	mi.mesh = _plane
	mi.material_override = m
	mi.scale = Vector3(radius, 1.0, radius)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

# ---------------- Rot Heart and cursed shrine (prototypes.gd) ----------------
static func rot_heart(base: Node3D, core: Node3D) -> bool:
	if not has("heart") or not has("heart_roots"):
		return false
	add(core, "heart", Vector3.ZERO, Color.WHITE, 1.2, 0.1, true)
	add(base, "heart_roots", Vector3.ZERO, Color.WHITE, 1.1, 0.06, true)
	return true

static func shrine(base: Node3D, flame: Node3D) -> bool:
	if not has("shrine") or not has("flame"):
		return false
	add(base, "shrine", Vector3.ZERO, Color.WHITE, 1.1, 0.07, true)
	add(flame, "flame", Vector3.ZERO, Color.WHITE, 1.2)
	return true

# ---------------- Enemies ----------------
## The spore dervish's body; its skirt never stops turning
static func dervish() -> Node3D:
	if not has("dervish") or not has("dervish_skirt"):
		return null
	var root := Node3D.new()
	add(root, "dervish", Vector3.ZERO, Color.WHITE, 1.0, 0.08, true)
	var skirt := add(root, "dervish_skirt", Vector3(0, 0.95, 0), Color.WHITE, 1.0, 0.08, true)
	skirt.name = "orbit"
	root.ready.connect(func():
		var tw := skirt.create_tween().set_loops()
		tw.tween_property(skirt, "rotation:y", TAU, 1.6).from(0.0))
	return root

## The second boss (a cartoon brute) made to belong here: matte mossy skin instead of shiny plastic,
## lit eyes and mushrooms growing on the shoulders, back and head
static func overgrow(m: Node3D) -> void:
	for mi in m.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(i) as BaseMaterial3D
			if src == null:
				continue
			var key := "rot|%d" % src.get_instance_id()
			if not _fresh.has(key):
				var c: BaseMaterial3D = src.duplicate()
				c.metallic = 0.0
				c.roughness = 0.9
				c.rim_enabled = true
				c.rim = 0.5
				c.rim_tint = 0.7
				var a := c.albedo_color
				match src.resource_name:
					"Orc_Main":
						c.albedo_color = Color(a.r * 0.72, a.g * 0.74, a.b * 0.8)
					"Orc_Secondary":
						c.albedo_color = Color(0.30, 0.17, 0.22)
					"Orc_Hair":
						c.albedo_color = Color(0.42, 0.10, 0.08)
					"Eye_White":   # (also the teeth and the club's spikes)
						c.albedo_color = Color(0.80, 0.72, 0.55)
				_fresh[key] = c
				_fresh[key + "k"] = src   # (kept, so its id can't be reused)
			mi.set_surface_override_material(i, _fresh[key])
	var sks := m.find_children("*", "Skeleton3D", true, false)
	if sks.is_empty() or not has("cluster"):
		return
	var sk: Skeleton3D = sks[0]
	var unit := 1.0   # metres -> skeleton units (the model stands Z up, facing -Y)
	var n: Node = sk
	while n is Node3D:
		unit /= maxf((n as Node3D).transform.basis.get_scale().x, 0.00001)
		if n == m:
			break
		n = n.get_parent()
	for g: Array in [["UpperArm.L", Vector3(0.0052, 0.001, 0.0186), 1.15, 0.5], ["UpperArm.R", Vector3(-0.0056, 0.001, 0.0180), 0.8, -0.7],
			["Torso", Vector3(0.001, 0.0062, 0.0165), 1.4, 0.0], ["Head", Vector3(0.0035, 0.0005, 0.0268), 0.6, 0.35]]:
		var b := sk.find_bone(g[0])
		if b < 0:
			b = sk.find_bone(String(g[0]).replace(".", "_"))
		if b < 0:
			continue
		var att := BoneAttachment3D.new()
		att.bone_name = sk.get_bone_name(b)
		sk.add_child(att)
		var c := add(att, "cluster", Vector3.ZERO, Color.WHITE, 1.0, 0.05, true)
		var up := Basis(Vector3.RIGHT, PI * 0.5 if g[0] != "Torso" else PI * 0.95) * Basis(Vector3.BACK, -float(g[3]))
		c.transform = sk.get_bone_global_rest(b).affine_inverse() * Transform3D(up.scaled(Vector3.ONE * unit * float(g[2])), g[1])
