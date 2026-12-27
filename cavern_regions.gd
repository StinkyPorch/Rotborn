extends RefCounted
## Four areas of the Fungal Caverns, each with its own colours, and a landmark high on its outer wall
## (2026-12-22). Looks only: no collision, and none of the map's dice are used, so co-op stays in step.
## The floor and the rock take the same areas from shaders/cavern_regions.gdshaderinc: keep both alike.
##   0 Old Ruins (-Z, behind the altar): green and gold, more paving
##   1 Ember Grove (+X): orange, red and amber, more leaf soil
##   2 Crystal Garden (+Z): violet, pink and blue
##   3 Glow Marsh (-X): teal and blue, wet ground

const CavernKit := preload("res://cavern_kit.gd")
const NAMES := ["Old Ruins", "Ember Grove", "Crystal Garden", "Glow Marsh"]
# what the map's six palette colours become in each area (teal, violet, pink, orange, lime, blue)
const COLORS := [
	[Color(0.3, 0.95, 0.6), Color(0.95, 0.85, 0.3), Color(0.7, 1.0, 0.35), Color(1.0, 0.75, 0.25), Color(0.5, 1.0, 0.3), Color(0.3, 0.95, 0.9)],
	[Color(1.0, 0.72, 0.25), Color(1.0, 0.35, 0.3), Color(1.0, 0.3, 0.45), Color(1.0, 0.55, 0.15), Color(0.95, 0.85, 0.3), Color(1.0, 0.45, 0.2)],
	[Color(0.5, 0.5, 1.0), Color(0.75, 0.35, 1.0), Color(1.0, 0.35, 0.8), Color(1.0, 0.45, 0.65), Color(0.6, 0.4, 1.0), Color(0.35, 0.5, 1.0)],
	[Color(0.25, 0.95, 0.9), Color(0.3, 0.6, 1.0), Color(0.45, 0.85, 1.0), Color(0.5, 1.0, 0.75), Color(0.3, 1.0, 0.65), Color(0.3, 0.55, 1.0)],
]

static func at(p: Vector3) -> int:
	var x := p.x + (sin(p.z * 0.11) + sin(p.z * 0.27 + 1.3) * 0.5) * 5.0
	var z := p.z + (sin(p.x * 0.13 + 2.0) + sin(p.x * 0.31) * 0.5) * 5.0
	if absf(x) > absf(z):
		return 1 if x > 0.0 else 3
	return 2 if z > 0.0 else 0

## The area's version of a colour from the map's palette. Any other colour comes back as it was.
static func recolor(c: Color, p: Vector3, pal: Array) -> Color:
	if c.s < 0.3 or c.v < 0.1:
		return c
	var best := -1
	var bd := 0.035
	for i in mini(pal.size(), 6):
		var d := absf(c.h - (pal[i] as Color).h)
		d = minf(d, 1.0 - d)
		if d < bd:
			bd = d
			best = i
	if best < 0:
		return c
	var src: Color = pal[best]
	var to: Color = COLORS[at(p)][best]
	return Color.from_hsv(to.h, clampf(to.s * c.s / maxf(src.s, 0.01), 0.0, 1.0), clampf(to.v * c.v / maxf(src.v, 0.01), 0.0, 1.0), c.a)

## Gives the fungi, crystals, glows and lights under root the colours of the area they stand in
static func paint(root: Node, pal: Array, keep: Array) -> void:
	for n in root.get_children():
		if n in keep or (n is Node3D and n.has_meta("own_colors")):
			continue
		if n is MeshInstance3D:
			var p: Vector3 = n.global_position
			if n.material_override != null:
				n.material_override = _swap(n.material_override, p, pal)
			elif n.mesh != null:
				for i in n.get_surface_override_material_count():
					var m: Material = n.get_surface_override_material(i)
					if m != null:
						n.set_surface_override_material(i, _swap(m, p, pal))
		elif n is OmniLight3D:
			n.light_color = recolor(n.light_color, n.global_position, pal)
		elif n is Sprite3D and n.material_override is StandardMaterial3D:
			n.material_override.albedo_color = recolor(n.material_override.albedo_color, n.global_position, pal)
		paint(n, pal, keep)

static func _swap(m: Material, p: Vector3, pal: Array) -> Material:
	if m is ShaderMaterial:
		var t = m.get_shader_parameter("tint")
		if not (t is Color):
			return m
		var c := recolor(t, p, pal)
		if c == t:
			return m
		if CavernKit.is_fungus(m):
			if float(m.get_shader_parameter("tint_amount")) == 0.0:
				return m
			return CavernKit.fungus(c, float(m.get_shader_parameter("glow")) > 1.0)
		if m == CavernFlora.crystal_material(t):
			return CavernFlora.crystal_material(c)
	elif m is StandardMaterial3D and m.emission_enabled and m.albedo_texture == null:
		var c := recolor(m.albedo_color, p, pal)
		if c != m.albedo_color and m == Gfx.material(m.albedo_color, true):
			return Gfx.material(c, true)
	return m

# ---------------- Landmarks ----------------
const HIGH := 25.0   # height of their middle: out of reach from the ring (13 m)

## out: from the wall towards the middle of the map, for each area
const OUT := [Vector3(0, 0, 1), Vector3(-1, 0, 0), Vector3(0, 0, -1), Vector3(1, 0, 0)]
static func landmarks(sc: Node3D, wall: float) -> void:
	var what := ["Fossil", "Mother", "Geode", "Spring"]
	var tint := [Color(0.45, 1.0, 0.35), Color(1.0, 0.5, 0.15), Color(0.75, 0.35, 1.0), Color(0.3, 0.8, 1.0)]
	for i in 4:
		var y := HIGH + (4.0 if i == 3 else -3.0 if i == 1 else 0.0)
		var pos: Vector3 = -OUT[i] * (wall - 1.6) + Vector3(0, y, 0)
		var mi := CavernKit.node(what[i], CavernKit.fungus(tint[i], true), pos, Vector3.ONE, atan2(OUT[i].x, OUT[i].z))
		if mi == null:
			continue
		mi.set_meta("own_colors", true)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if i == 2 and CavernKit.has("Place_2"):   # (the whole ledge is a geode now)
			mi.free()
		else:
			sc.add_child(mi)
		var l := OmniLight3D.new()
		l.light_color = tint[i]
		l.light_energy = 3.0
		l.omni_range = 24.0
		l.position = pos + OUT[i] * 8.0 + Vector3(0, 1.0, 0)
		l.shadow_enabled = false
		l.set_meta("own_colors", true)
		sc.add_child(l)
		if i == 3:
			_water(sc, pos + OUT[i] * 1.5, OUT[i], y - (14.2 if CavernKit.has("Place_3") else 12.5))

## The spring's water: three moving sheets, one in front of the other
static func _water(sc: Node3D, top: Vector3, out: Vector3, drop: float) -> void:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/cavern_water.gdshader")
	mat.set_shader_parameter("noises", load("res://textures/caverns/noises.png"))
	var side := out.cross(Vector3.UP)
	for k in 3:
		var w: float = [5.4, 3.2, 1.8][k]
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for j in 9:
			var t := j / 8.0
			for s: float in [-1.0, 1.0]:
				st.set_uv(Vector2(s * w * 0.5 + k * 7.0, t * drop))
				st.set_color(Color((s + 1.0) * 0.5, t, 0))
				st.set_normal(out)
				st.add_vertex(top + side * (s * w * 0.5 + [0.0, 1.0, -1.2][k]) + out * (0.25 * k + 1.1 * sqrt(t)) + Vector3(0, 1.0 - t * (drop + 1.0), 0))
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.set_meta("own_colors", true)
		mi.set_meta("no_bake", true)
		sc.add_child(mi)
