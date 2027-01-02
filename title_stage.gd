extends Node3D
## What your hero stands on and in on the title screen (2026-12-27): a mossy stone with glowing runes, a fairy ring
## of glowing mushrooms that bob, spores drifting up, and lights. The mushrooms hop when you move through the menu
## (hop), and when you click the hero, who then shows off (cheer). Gone when play starts (menus.gd).
## +Z is towards the camera, -Z towards the tower.

const HIGH := 0.10          # the stone's top: the hero is lifted this much while on it
const WIDE := 1.32
const RING := 15
const COLS := [Color(0.35, 1.0, 0.92), Color(1.0, 0.45, 0.95), Color(0.65, 0.5, 1.0), Color(0.55, 1.0, 0.45)]
const KINDS := ["Mushroom_Common", "Mushroom_RedCap", "Mushroom_Oyster"]

var tint := Color(0.4, 1.0, 0.9)   # the hero's colour
var who = null                      # the hero: the stone is dark under their boots
var _shrooms: Array = []   # [node, scale, angle, hop]
var _rune: ShaderMaterial
var _t := 0.0
var _pulse := 0.0
var _lights: Array = []
# (2027-01-01) The ring hops to the tune, a few at a time, and is a thumb piano: click a mushroom for its note.
# A rotling lives behind it: it peeps out, looks at the mouse, and runs round the back when you poke it.
const BEAT := 60.0 / 92.0        # (tools/blender/make_tunes.py title_glowcap_lullaby)
var mouse := Vector2.ZERO        # all set by menus.gd every frame
var in_reach := false
var cam: Camera3D
var _beat := -1
var _notes: Array = []           # which step of the scale each has, by where it stands from left to right
var _ling: Node3D
var _ling_at := Vector3.ZERO
var _ling_i := 1
var _ling_wait := 4.0
var _ling_hop := 9.0
const LING_SPOTS := [Vector3(-0.95, 0.0, -1.35), Vector3(0.35, 0.0, -2.1), Vector3(1.30, 0.0, -1.75)]   # left of the hero, hidden behind them, right

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# the front light warm and soft (pale skin and bone burnt out under the old one), a coloured edge from either side
	_spot(Vector3(2.5, 3.6, 5.0), Color(1.0, 0.87, 0.72), 2.0, 26.0, true)
	_spot(Vector3(-2.8, 3.2, -2.6), Color(0.85, 0.5, 1.0), 4.6, 32.0, false)
	_spot(Vector3(2.8, 2.6, -2.6), Color(0.35, 1.0, 0.92), 5.0, 32.0, false)
	var stone := CylinderMesh.new()
	stone.top_radius = WIDE
	stone.bottom_radius = WIDE + 0.09
	stone.height = HIGH + 0.2
	stone.radial_segments = 56
	stone.rings = 1
	_rune = ShaderMaterial.new()
	_rune.shader = load("res://shaders/title_stone.gdshader")
	_rune.set_shader_parameter("tint", tint)
	_rune.set_shader_parameter("wide", WIDE)
	var mi := MeshInstance3D.new()   # (with its own layer: no light meant for heroes)
	mi.mesh = stone
	mi.material_override = _rune
	mi.position.y = HIGH - stone.height * 0.5
	add_child(mi)
	var rng := RandomNumberGenerator.new()   # (its own dice: the same ring every time)
	rng.seed = 11
	for i in RING:
		var a := TAU * (i + rng.randf_range(-0.25, 0.25)) / RING
		var front := clampf(cos(a), 0.0, 1.0)      # (low ones in front, so the boots stay in view)
		var tall := lerpf(rng.randf_range(0.34, 0.62), rng.randf_range(0.14, 0.2), front)
		var m := CavernFlora.placed(KINDS[i % 3], tall, Vector3(sin(a), 0, cos(a)) * (WIDE + 0.2 + tall * 0.35), rng.randf() * TAU)
		if m == null:
			continue
		var c: Color = COLS[i % COLS.size()]
		CavernFlora.glow_model(m, c)
		var g := ShaderMaterial.new()   # light on their edges, brighter when they hop
		g.shader = load("res://shaders/title_glow.gdshader")
		g.set_shader_parameter("col", c)
		g.set_shader_parameter("at", a)
		for part: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
			part.material_overlay = g
		add_child(m)
		m.set_meta("tall", tall)
		_shrooms.append([m, m.scale, a, 0.0, g])
		if i % 4 == 1:
			var o := OmniLight3D.new()
			o.light_color = c
			o.light_energy = 0.8
			o.omni_range = 2.6
			o.light_volumetric_fog_energy = 0.0
			o.shadow_enabled = false
			o.position = Vector3(sin(a), 0, cos(a)) * (WIDE + 0.35) + Vector3(0, tall + 0.25, 0)
			add_child(o)
			_lights.append(o)
	var order: Array = range(_shrooms.size())
	order.sort_custom(func(a, b): return sin(_shrooms[a][2]) < sin(_shrooms[b][2]))
	_notes.resize(order.size())
	for i in order.size():
		_notes[order[i]] = i - 4
	_motes(44, 0.018, 0.045, 1.9, 0.32)     # spores going up all round
	_motes(12, 0.05, 0.10, 2.6, 0.14)       # and a few big soft ones

func _spot(at: Vector3, c: Color, e: float, wide: float, shade: bool) -> void:
	var s := SpotLight3D.new()
	s.light_color = c
	s.light_energy = e
	s.spot_range = 22.0
	s.spot_angle = wide
	s.light_volumetric_fog_energy = 0.0   # (it lit up the mist: everything went grey)
	s.shadow_enabled = shade
	if not shade:
		s.light_cull_mask = CharLight.LAYER   # (the hero only: they painted the whole floor pink)
	add_child(s)
	s.position = at
	s.look_at_from_position(global_transform * at, global_transform * Vector3(0, 1.3, 0), Vector3.UP)

func _motes(n: int, small: float, big: float, wide: float, up: float) -> void:
	var p := CPUParticles3D.new()
	p.amount = n
	p.lifetime = 7.0
	p.preprocess = 7.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	p.emission_ring_axis = Vector3.UP
	p.emission_ring_radius = wide
	p.emission_ring_inner_radius = 0.9   # (not through the hero)
	p.emission_ring_height = 0.5
	p.direction = Vector3.UP
	p.spread = 18.0
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = up * 0.6
	p.initial_velocity_max = up * 1.3
	p.scale_amount_min = small
	p.scale_amount_max = big
	var come := Gradient.new()
	come.offsets = PackedFloat32Array([0.0, 0.2, 0.7, 1.0])
	come.colors = PackedColorArray([Color(1, 1, 1, 0), Color.WHITE, Color(1, 1, 1, 0.8), Color(1, 1, 1, 0)])
	p.color_ramp = come
	var mix_ := Gradient.new()
	mix_.offsets = PackedFloat32Array([0.0, 0.33, 0.66, 1.0])
	mix_.colors = PackedColorArray(COLS)
	p.color_initial_ramp = mix_
	var q := QuadMesh.new()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true   # (or every one is a metre wide)
	m.vertex_color_use_as_albedo = true
	m.albedo_color = Color(1.2, 1.2, 1.2)
	m.albedo_texture = Gfx.dot_texture()
	q.material = m
	p.mesh = q
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.position.y = 0.3
	add_child(p)

## A wave of hops round the ring. big: when you click the hero
func hop(big := 0.45) -> void:
	_pulse = maxf(_pulse, big)
	for s in _shrooms:
		s[3] = maxf(s[3], big)

## A click: on a mushroom of the ring, or the rotling? It answers
func poke() -> bool:
	if cam == null or not is_instance_valid(cam):
		return false
	if _ling != null and _near(_ling_at + Vector3(0, 0.4, 0), 0.42):
		_ling.burst = 0.0
		_ling_hop = 0.0
		_ling_wait = 0.45   # (and off it goes)
		Sfx.play("mush_note", -10.0, 3.0)   # (a squeak)
		return true
	var best := -1
	for i in _shrooms.size():
		var tall: float = 0.12 + _shrooms[i][0].get_meta("tall", 0.3) * 0.5
		if _near(_shrooms[i][0].position + Vector3(0, tall, 0), 0.24) and (best < 0 or _shrooms[i][0].position.z > _shrooms[best][0].position.z):
			best = i
	if best < 0:
		return false
	_shrooms[best][3] = 1.0
	Sfx.tone(_notes[best], -8.0)
	Fx.burst(self, to_global(_shrooms[best][0].position + Vector3(0, 0.35, 0)), COLS[best % COLS.size()], 8, 1.8, 0.05)
	return true

func _near(at: Vector3, r: float) -> bool:   # is the mouse on a ball there
	var g := to_global(at)
	return cam.unproject_position(g).distance_to(mouse) < absf(cam.unproject_position(g + cam.global_basis.x * r).x - cam.unproject_position(g).x)

func _rotling(delta: float) -> void:
	if _ling == null:
		if _t < 2.5 or not in_reach or not is_instance_valid(who):
			return
		_ling = load("res://rotling.gd").Look.new()
		add_child(_ling)
		_ling.setup(who)
		_ling.process_mode = Node.PROCESS_MODE_ALWAYS
		_ling_at = LING_SPOTS[1]
	_ling_wait -= delta
	_ling_hop += delta
	if _ling_wait <= 0.0:
		_ling_i = [0, 2][randi() % 2] if _ling_i == 1 else 1
		_ling_wait = randf_range(6.0, 11.0) if _ling_i != 1 else randf_range(5.0, 12.0)
	var to: Vector3 = LING_SPOTS[_ling_i] - _ling_at
	var yaw := 0.0
	var far := to.length()
	if far > 0.05 and _ling_hop > 0.4:
		_ling_at += to.normalized() * minf(far, 2.1 * delta)
		yaw = atan2(to.x, to.z)
	elif cam != null and is_instance_valid(cam):   # it looks at the mouse
		yaw = clampf((mouse.x - cam.unproject_position(to_global(_ling_at)).x) * 0.0022, -0.9, 0.9)
	var hop := 0.34 * sin(clampf(_ling_hop / 0.4, 0.0, 1.0) * PI)
	_ling.go(to_global(_ling_at + Vector3(0, hop, 0)), global_rotation.y + yaw, true, delta)

## The hero does their own little habit, with a puff of spores
func cheer(p) -> void:
	hop(1.0)
	Fx.burst(self, to_global(Vector3(0, 0.25, 0.2)), tint.lightened(0.2), 22, 3.4, 0.08)
	if p != null and p.model != null and p.model.life != null and p.model.life._habit < 0.0:
		p.model.life._habit = 0.0

func _process(delta: float) -> void:
	_t += delta
	if Sfx.mood == "title" and Sfx.music.playing:
		var b := int(Sfx.music.get_playback_position() / BEAT)
		if b != _beat:
			_beat = b
			for i in _shrooms.size():
				if (i + b) % 4 == 0:
					_shrooms[i][3] = maxf(_shrooms[i][3], 0.34)
	_rotling(delta)
	_pulse = move_toward(_pulse, 0.0, delta * 1.1)
	_rune.set_shader_parameter("pulse", _pulse)
	if is_instance_valid(who) and who.is_inside_tree() and who.model != null and who.model.skeleton != null:
		var sk: Skeleton3D = who.model.skeleton
		var pts := PackedVector3Array()
		for n in ["foot_l", "ball_l", "foot_r", "ball_r"]:
			var i := sk.find_bone(n)
			pts.append(to_local(sk.global_transform * sk.get_bone_global_pose(i).origin) if i >= 0 else Vector3(9, 0, 9))
		_rune.set_shader_parameter("feet", pts)
	for s in _shrooms:
		s[3] = move_toward(s[3], 0.0, delta * 0.9)
		var k: float = sin(_t * 1.7 + s[2] * 2.0) * 0.035 + sin(_t * 13.0 - s[2] * 2.0) * 0.16 * s[3]   # up tall, down flat
		s[4].set_shader_parameter("pulse", s[3])
		s[0].scale = s[1] * Vector3(1.0 - k * 0.6, 1.0 + k, 1.0 - k * 0.6)
	for i in _lights.size():
		_lights[i].light_energy = 0.8 + 0.2 * sin(_t * 1.3 + i * 2.1) + _pulse * 1.6
