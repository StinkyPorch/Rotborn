class_name Weather
extends Node3D
## Sky and weather under the cavern ceiling (2026-12-18).
## - Clouds: soft banks drifting just under the ceiling, thick by day, thin and blue at night.
## - Aurora: glowing curtains rippling under the ceiling, every night.
## - One weather per day and per night, rolled when the phase changes (main.gd calls roll()):
##   Mist (ground fog banks, thicker fog), Dripping rain (water falling from the ceiling),
##   Spore drift (day: glowing spores rising off the floor) or Glowfall (night: glowing spores drifting down).
## Everything fades in and out over a few seconds. Scenery.set_daylight drives the day/night mix.
## 2026-12-20: spores toned down (fewer, smaller, dimmer), tinted in the map's own colors
## (DungeonTheme "spores"), and they rise from the ground: the weather ones from the floor around
## you, and always-on little plumes (build_vents) round the
## mushrooms.

const DAY_WEATHER := [["Clear", 35], ["Mist", 25], ["Dripping rain", 20], ["Spore drift", 20]]
const NIGHT_WEATHER := [["Clear", 30], ["Mist", 25], ["Glowfall", 30], ["Dripping rain", 15]]
const FADE := 4.0            # seconds to fade a weather in or out
const CLOUD_Y := 27.0        # height of the cloud layer (the ceiling is at Scenery.CEILING_Y)
const MIST_FOG := 1.7        # fog density multiplier while misty

const TunnelNet := preload("res://tunnels.gd")
var player: Node3D
var env: Environment
var fog_base := 0.02         # fog density from the time of day (Scenery.set_daylight)
var current := "Clear"
var daylight := 1.0
var T: Dictionary
var _mix := {}               # weather name -> 0..1 how much it shows right now
var _clouds: Array = []      # [MeshInstance3D, ShaderMaterial, drift velocity]
var _mist: Array = []
var _aurora: Array = []      # ShaderMaterial
var _rain: GPUParticles3D
var _spores: GPUParticles3D
var _air: GPUParticles3D   # always-on spores floating through the air round you (2026-12-21)
var _noise: NoiseTexture2D

func build(theme: Dictionary) -> void:
	T = theme
	_noise = NoiseTexture2D.new()
	_noise.width = 256
	_noise.height = 256
	_noise.seamless = true
	var fn := FastNoiseLite.new()
	fn.frequency = 0.012
	fn.fractal_octaves = 4
	_noise.noise = fn
	var a := Scenery.ARENA
	# Cloud layer: flat cards facing down, spread over the whole map
	for i in 16:
		var size := randf_range(20.0, 34.0)
		var mi := _cloud_card(size, false)
		mi.position = Vector3(randf_range(-a, a), CLOUD_Y + randf_range(-2.5, 3.0), randf_range(-a, a))
		mi.rotation = Vector3(PI * 0.5, randf() * TAU, 0)
		_clouds.append([mi, mi.material_override, Vector3(randf_range(0.4, 0.9), 0, randf_range(-0.3, 0.3))])
	# Ground mist: camera-facing banks low over the floor (only seen in "Mist")
	for i in 14:
		var mi := _cloud_card(randf_range(12.0, 20.0), true)
		mi.scale.y = 0.4
		mi.position = Vector3(randf_range(-Scenery.FLOOR, Scenery.FLOOR), 2.0, randf_range(-Scenery.FLOOR, Scenery.FLOOR))
		_mist.append([mi, mi.material_override, Vector3(randf_range(-0.5, 0.5), 0, randf_range(-0.5, 0.5))])
	# Aurora: three long wavy ribbons crossing the map under the ceiling
	var pal: Array = T.get("palette", [Color(0.3, 1.0, 0.6), Color(0.6, 0.3, 1.0)])
	for i in 3:
		var mat := ShaderMaterial.new()
		mat.shader = load("res://shaders/aurora.gdshader")
		mat.set_shader_parameter("seed", randf() * 100.0)
		var low: Color = [Color(0.25, 1.0, 0.6), Color(0.3, 0.95, 0.9), Color(0.45, 1.0, 0.4)][i]
		var high: Color = [Color(0.6, 0.3, 1.0), Color(1.0, 0.35, 0.7), pal[randi() % pal.size()]][i]
		mat.set_shader_parameter("low_color", low)
		mat.set_shader_parameter("high_color", high)
		var mi := MeshInstance3D.new()
		mi.mesh = _ribbon(i)
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false
		add_child(mi)
		_aurora.append(mat)
	_rain = _particles_rain()
	_spores = _particles_spores()
	_air = _particles_air()
	for w in ["Clear", "Mist", "Dripping rain", "Spore drift", "Glowfall"]:
		_mix[w] = 0.0
	_mix["Clear"] = 1.0

func _cloud_card(size: float, billboard: bool) -> MeshInstance3D:
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/cloud.gdshader")
	mat.set_shader_parameter("noise_tex", _noise)
	mat.set_shader_parameter("seed", randf())
	mat.set_shader_parameter("billboard", 1.0 if billboard else 0.0)
	mat.set_shader_parameter("drift", Vector2(randf_range(0.004, 0.012), randf_range(-0.006, 0.006)))
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi

## A curtain: a strip 9-12 m tall snaking across the map. UV.x along it, UV.y up it.
func _ribbon(i: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 80
	var a := Scenery.ARENA * 0.9
	var ang := randf() * TAU
	var dir := Vector3(cos(ang), 0, sin(ang))
	var side := Vector3(-dir.z, 0, dir.x)
	var off := side * randf_range(-25.0, 25.0)
	var y0 := Scenery.CEILING_Y - 12.0 - i * 1.5
	var h := randf_range(9.0, 12.0)
	var ph := randf() * TAU
	var pts: Array = []
	for k in n + 1:
		var f := float(k) / n
		var p := off + dir * lerpf(-a, a, f) + side * (sin(f * 6.0 + ph) * 9.0 + sin(f * 13.0) * 3.0)
		pts.append(p)
	for k in n:
		var p0: Vector3 = pts[k]
		var p1: Vector3 = pts[k + 1]
		var nrm := (p1 - p0).cross(Vector3.UP).normalized()
		var f0 := float(k) / n
		var f1 := float(k + 1) / n
		var quad := [[p0, f0, 0.0], [p0 + Vector3(0, h, 0), f0, 1.0], [p1 + Vector3(0, h, 0), f1, 1.0],
			[p0, f0, 0.0], [p1 + Vector3(0, h, 0), f1, 1.0], [p1, f1, 0.0]]
		for v in quad:
			st.set_normal(nrm)
			st.set_uv(Vector2(v[1], v[2]))
			st.add_vertex((v[0] as Vector3) + Vector3(0, y0, 0))
	return st.commit()

func _particles_rain() -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = 1600
	p.lifetime = 1.5
	p.local_coords = false
	p.visibility_aabb = AABB(Vector3(-40, -40, -40), Vector3(80, 60, 80))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(30, 1, 30)
	pm.direction = Vector3(0, -1, 0)
	pm.spread = 2.0
	pm.initial_velocity_min = 18.0
	pm.initial_velocity_max = 22.0
	pm.gravity = Vector3(0, -6, 0)
	p.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.025, 0.7)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	m.billboard_keep_scale = true
	m.albedo_color = Color(0.7, 0.85, 1.0, 0.35)
	q.material = m
	p.draw_pass_1 = q
	p.emitting = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	return p

## The map's spore colors as a ramp each particle picks one color from (DungeonTheme "spores")
static func spore_ramp(theme: Dictionary) -> GradientTexture1D:
	var cols: Array = theme.get("spores", theme.get("palette", [Color(0.5, 1.0, 0.8)]))
	var g := Gradient.new()
	g.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	g.offsets = PackedFloat32Array([0.0])
	g.colors = PackedColorArray([cols[0]])
	for k in range(1, cols.size()):
		g.add_point(float(k) / cols.size(), cols[k])
	var gt := GradientTexture1D.new()
	gt.gradient = g
	gt.width = 64
	return gt

static func _fade_curve() -> CurveTexture:
	var fade := Curve.new()
	fade.add_point(Vector2(0.0, 0.0))
	fade.add_point(Vector2(0.15, 1.0))
	fade.add_point(Vector2(0.75, 1.0))
	fade.add_point(Vector2(1.0, 0.0))
	var ct := CurveTexture.new()
	ct.curve = fade
	return ct

const SPORE_AMOUNT := 660     # weather spores (2026-12-21: tripled, was 220)
const SPORE_SIZE := 0.055     # (was 0.09)
const SPORE_GLOW := 1.1       # brightness (was 1.3 by day, 1.6 at night)
## (2026-12-21) spore size, weather and vents alike: a bit bigger by day, much bigger at night
## (eased with the daylight, so they swell through dusk)
const SPORE_DAY_SCALE := 2.6
const SPORE_NIGHT_SCALE := 4.8
var _spore_quads: Array = []   # [QuadMesh, base size]
var _spore_k := -1.0
func _particles_spores() -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = SPORE_AMOUNT
	p.lifetime = 10.0
	p.local_coords = false
	p.visibility_aabb = AABB(Vector3(-40, -20, -40), Vector3(80, 40, 80))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(30, 0.4, 30)   # set_current: a thin layer on the floor, or high up for Glowfall
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 25.0
	pm.initial_velocity_min = 0.3
	pm.initial_velocity_max = 0.7
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 0.4
	pm.turbulence_noise_scale = 6.0
	pm.scale_min = 0.5
	pm.scale_max = 1.1
	pm.scale_curve = _fade_curve()
	pm.color_initial_ramp = spore_ramp(T)
	p.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(SPORE_SIZE, SPORE_SIZE)
	_spore_quads.append([q, q.size])
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = _dot_texture()
	q.material = m
	p.draw_pass_1 = q
	p.emitting = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	return p

## Spores always hanging in the air round you, drifting every which way (not only in Spore
## drift weather): about two thirds as many by day as at night
const AIR_AMOUNT := 1400
const AIR_BOX := Vector3(26, 7, 26)   # half-size of the volume round you they fill
func _particles_air() -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = AIR_AMOUNT
	p.lifetime = 12.0
	p.preprocess = 12.0
	p.local_coords = false
	p.visibility_aabb = AABB(-AIR_BOX - Vector3(6, 4, 6), (AIR_BOX + Vector3(6, 4, 6)) * 2.0)
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = AIR_BOX
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 180.0
	pm.initial_velocity_min = 0.05
	pm.initial_velocity_max = 0.35
	pm.gravity = Vector3(0, 0.025, 0)
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 0.6
	pm.turbulence_noise_scale = 5.0
	pm.scale_min = 0.5
	pm.scale_max = 1.1
	pm.scale_curve = _fade_curve()
	pm.color_initial_ramp = spore_ramp(T)
	pm.color = Color(1, 1, 1) * SPORE_GLOW
	p.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(SPORE_SIZE, SPORE_SIZE)
	_spore_quads.append([q, q.size])
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = _dot_texture()
	q.material = m
	p.draw_pass_1 = q
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	return p

func _dot_texture() -> Texture2D:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(0.5, 0.0)
	t.width = 32
	t.height = 32
	return t

## Pick the weather for a new day or night. Returns its name ("Clear" for none).
func roll(night: bool) -> String:
	var table: Array = NIGHT_WEATHER if night else DAY_WEATHER
	var total := 0
	for e in table:
		total += e[1]
	var r := randi() % total
	for e in table:
		r -= e[1]
		if r < 0:
			current = e[0]
			break
	return set_current(current)

## Show this weather (joined players get the host's pick)
func set_current(w: String) -> String:
	current = w if _mix.has(w) or w == "Clear" else "Clear"
	# spores, in the map's own colors: rising up off the floor by day, drifting down at night
	var pm: ParticleProcessMaterial = _spores.process_material
	if current == "Glowfall":
		pm.emission_box_extents = Vector3(30, 2.0, 30)
		pm.direction = Vector3(0, -1, 0)
		pm.initial_velocity_min = 0.1
		pm.initial_velocity_max = 0.3
		pm.gravity = Vector3(0, -0.3, 0)
		pm.color = Color(1, 1, 1) * SPORE_GLOW * 1.15
	else:
		pm.emission_box_extents = Vector3(30, 0.4, 30)
		pm.direction = Vector3(0, 1, 0)
		pm.initial_velocity_min = 0.3
		pm.initial_velocity_max = 0.7
		pm.gravity = Vector3(0, 0.05, 0)
		pm.color = Color(1, 1, 1) * SPORE_GLOW
	return current

# ---------------- Spore vents (2026-12-20) ----------------
# Little plumes of spores always rising from the ground at the spots Scenery picks (round the
# mushrooms). Each is a small particle ring that only draws near you.
const VENT_MAX := 22          # plumes per map
const VENT_AMOUNT := 36       # spores in each (2026-12-21: tripled, was 12)
const VENT_RADIUS := 2.2      # spread round the spot (m)
const VENT_RANGE := 45.0      # drawn only this close to the camera
var _vents: Array = []
func build_vents(spots: Array) -> void:
	if spots.is_empty():
		return
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	pm.emission_ring_axis = Vector3.UP
	pm.emission_ring_radius = VENT_RADIUS
	pm.emission_ring_inner_radius = 0.4
	pm.emission_ring_height = 0.3
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 12.0
	pm.initial_velocity_min = 0.25
	pm.initial_velocity_max = 0.55
	pm.gravity = Vector3(0, 0.03, 0)
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 0.3
	pm.turbulence_noise_scale = 3.0
	pm.scale_min = 0.6
	pm.scale_max = 1.2
	pm.scale_curve = _fade_curve()
	pm.color_initial_ramp = spore_ramp(T)
	pm.color = Color(1, 1, 1) * 1.25
	var q := QuadMesh.new()
	q.size = Vector2(0.05, 0.05)
	_spore_quads.append([q, q.size])
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = _dot_texture()
	q.material = m
	var life := 7.0
	for k in mini(spots.size(), VENT_MAX):
		var p := GPUParticles3D.new()
		p.amount = VENT_AMOUNT
		p.lifetime = life
		p.preprocess = life
		p.randomness = 0.4
		p.local_coords = false
		p.process_material = pm
		p.draw_pass_1 = q
		p.visibility_aabb = AABB(Vector3(-5, -1, -5), Vector3(10, 10, 10))
		p.visibility_range_end = VENT_RANGE
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		p.position = (spots[k] as Vector3) + Vector3(0, 0.15, 0)
		add_child(p)
		_vents.append(p)

## How misty it is right now (Scenery multiplies its fog by this)
func fog_mult() -> float:
	return lerpf(1.0, MIST_FOG, _mix.get("Mist", 0.0))

var _painted := Vector3.INF
var sky: ShaderMaterial       # the sky through the broken roof (Scenery.weather_sky)
func _process(delta: float) -> void:
	for w in _mix:
		_mix[w] = move_toward(_mix[w], 1.0 if w == current else 0.0, delta / FADE)
	var night := 1.0 - daylight
	var sk := lerpf(SPORE_DAY_SCALE, SPORE_NIGHT_SCALE, smoothstep(0.0, 1.0, clampf(night, 0.0, 1.0)))
	if absf(sk - _spore_k) > 0.02:   # (resizing rebuilds the quad: only when it has changed)
		_spore_k = sk
		for e in _spore_quads:
			(e[0] as QuadMesh).size = (e[1] as Vector2) * sk
	if env != null:
		env.fog_density = fog_base * fog_mult()
	var center := player.global_position if player != null else Vector3.ZERO
	# clouds: drift, wrap round the map, pale by day and blue-grey and thinner by night
	var a := Scenery.ARENA + 10.0
	var day_tint: Color = Color(0.68, 0.64, 0.58)
	var night_tint: Color = Color(0.16, 0.2, 0.34)
	var tint := day_tint.lerp(night_tint, night)
	var wet: float = _mix["Mist"] + _mix["Dripping rain"]
	var cloud_op: float = 0.5 * wet   # (the sky has clouds of its own; these are the low ones that come with bad weather)
	var now := Vector3(night, _mix["Mist"], _mix["Dripping rain"])
	var recolour := now != _painted   # (the colours only move at dusk, dawn and when the weather turns)
	_painted = now
	if recolour and sky != null:
		sky.set_shader_parameter("daylight", daylight)
		sky.set_shader_parameter("overcast", clampf(wet, 0.0, 1.0))
	for c in _clouds:
		var mi: MeshInstance3D = c[0]
		mi.position += (c[2] as Vector3) * delta
		if mi.position.x > a: mi.position.x -= a * 2.0
		if mi.position.z > a: mi.position.z -= a * 2.0
		if mi.position.z < -a: mi.position.z += a * 2.0
		if recolour:
			var mat: ShaderMaterial = c[1]
			mat.set_shader_parameter("tint", tint)
			mat.set_shader_parameter("opacity", cloud_op)
	var mist: float = _mix["Mist"]
	for c in _mist:
		var mi: MeshInstance3D = c[0]
		mi.visible = mist > 0.01
		if not mi.visible:
			continue
		mi.position += (c[2] as Vector3) * delta
		var lim := Scenery.FLOOR
		if absf(mi.position.x) > lim: c[2].x = -c[2].x
		if absf(mi.position.z) > lim: c[2].z = -c[2].z
		var mat: ShaderMaterial = c[1]
		mat.set_shader_parameter("tint", Color(0.55, 0.58, 0.6).lerp(Color(0.25, 0.3, 0.45), night))
		mat.set_shader_parameter("opacity", 0.45 * mist)
	# aurora: nights only, a little stronger when the sky is clear
	if recolour:
		var aur: float = smoothstep(0.35, 0.9, night) * (1.0 - 0.4 * (_mix["Mist"] + _mix["Dripping rain"]))
		for i in _aurora.size():
			var mat: ShaderMaterial = _aurora[i]
			mat.set_shader_parameter("strength", aur)
		for mi in get_children():
			if mi is MeshInstance3D and (mi as MeshInstance3D).material_override in _aurora:
				mi.visible = aur > 0.01
	# rain and spores follow you around (they're only ever drawn near you)
	var rain: float = _mix["Dripping rain"]
	var below: bool = TunnelNet.current != null and TunnelNet.current.underground(center)   # no rain or spores in the tunnels
	_rain.emitting = rain > 0.3 and not below
	_rain.amount_ratio = clampf(rain, 0.05, 1.0)
	_rain.global_position = Vector3(center.x, 30.0, center.z)
	var sp: float = maxf(_mix["Spore drift"], _mix["Glowfall"])
	_spores.emitting = sp > 0.3 and not below
	_air.emitting = not below
	_air.amount_ratio = lerpf(0.65, 1.0, clampf(night, 0.0, 1.0))
	_air.global_position = Vector3(center.x, center.y + AIR_BOX.y * 0.6, center.z)
	_spores.amount_ratio = clampf(sp, 0.05, 1.0)
	_spores.global_position = Vector3(center.x, center.y + (9.0 if current == "Glowfall" else 0.2), center.z)   # (from the floor up, or drifting down)
