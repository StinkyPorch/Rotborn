extends Node3D
## The Watcher (2027-01-01): what the altar shop is now. It came up through the floor, took the old watchtower with it
## and has kept everybody in here ever since. A burning eye between two horns looks at whoever is worth looking at: you,
## the crowd, a boss. It blinks, narrows, dozes between rounds, wakes when one starts, and is pleased with coins. Small
## eyes on stalks round its foot open when you come near.
## Only for the eye: nothing here changes the game, so every screen runs its own. Built by scenery.gd after the map is
## merged; never calls randf() or randi() (the map's dice). Model: tools/blender/eye_tower.py.

const MODEL := "res://models/altar/EyeTower.glb"
const EYE := Vector3(0, 16.2, 0)
const R := 1.9
const FIRE := Color(1.0, 0.50, 0.14)
const ANGRY := Color(1.0, 0.16, 0.06)
const NEAR := 7.0            # somebody in the ring (main.gd ALTAR_RANGE)
const SEES := 62.0
## Where the little eyes sit: the tip of the stalk, and the way it looks when nobody is there
const STALKS := [[Vector3(3.495, 1.250, 3.985), Vector3(0.746, 0.213, 0.631)], [Vector3(5.650, 0.950, -0.052), Vector3(0.968, 0.213, 0.136)], [Vector3(1.220, 1.600, -4.952), Vector3(0.090, 0.213, -0.973)],
	[Vector3(-4.967, 1.100, -2.476), Vector3(-0.800, 0.213, -0.561)], [Vector3(-3.491, 1.450, 3.649), Vector3(-0.773, 0.213, 0.598)]]

var main: Node
var ball: MeshInstance3D
var head: Node3D
var up_lid: MeshInstance3D
var low_lid: MeshInstance3D
var flames: MeshInstance3D
var lamp: OmniLight3D
var gaze: SpotLight3D
var ray: MeshInstance3D
var can_buy := false         # (coin_marker.gd)
var _mats: Array = []        # the tower's own
var _ball: ShaderMaterial
var _lid: ShaderMaterial
var _fire: ShaderMaterial
var _ring: ShaderMaterial
var _ray: ShaderMaterial
var _small: Array = []       # [node, material, how far open, seconds to its next blink]
var _dice := RandomNumberGenerator.new()
var _t := 0.0
var _at := Vector3(0, 1.0, 20)   # what it looks at, in the world...
var _yaw := 0.0                  # ...where the eye points now...
var _pitch := -0.3
var _lid_yaw := 0.0              # ...and the lids, a little behind
var _lid_pitch := -0.1
var _roll := 0.0
var _next := 0.0                 # seconds to the next thing to look at
var _blink := 9.0                # seconds since this blink began
var _to_blink := 3.0
var _again := false
var _open := 0.0
var _pupil := 0.35
var _mood := 0.0
var _power := 1.0
var _flare := 0.0                # wide awake, all at once
var _happy := 0.0                # somebody paid
var _spent := -1
var _was_on := false
var _pulse := -1.0
var _out := false                # the light runs out from the eye, not up to it
var _still := 0.0                # how long you have stared back
var _spot := Vector3.ZERO
var _dance := 9.0
var _rise := 0.0                 # how far it cranes up out of its cup to look down

func build(scene: Node3D, at: Vector3) -> void:
	_dice.seed = 77
	position = at
	rotation.y = atan2(-at.x, -at.z)   # its door faces the middle
	scene.add_child(self)
	_tower(scene)
	_ground()
	_eye()
	for s in STALKS:
		_stalk_eye(s[0], s[1])

func _mat(path: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/%s.gdshader" % path)
	return m

func _mesh(mesh: Mesh, m: Material, into: Node3D, shadow := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	into.add_child(mi)
	return mi

func _tower(scene: Node3D) -> void:
	if not ResourceLoader.exists(MODEL):
		return
	var g: Node3D = (load(MODEL) as PackedScene).instantiate()
	add_child(g)
	var m := _mat("eye_tower")
	m.set_shader_parameter("bark", load("res://models/nature/Bark_TwistedTree.png"))
	m.set_shader_parameter("detail", load("res://models/nature/Rocks_Diffuse.png"))
	_mats.append(m)
	var body: StaticBody3D = scene.hero_body(self)   # (heroes meet it as you see it, enemies its plain cylinder: scenery.gd)
	for mi: MeshInstance3D in g.find_children("*", "MeshInstance3D", true, false):
		mi.material_override = m
		if String(mi.name) in ["trunk", "slabs"]:
			scene.fit(mi, body)

func _ground() -> void:
	_ring = _mat("eye_ring")
	var pm := PlaneMesh.new()
	pm.size = Vector2(16, 16)
	var mi := _mesh(pm, _ring, self)
	mi.position.y = 0.07

func _eye() -> void:
	_ball = _mat("eye_ball")
	var sm := SphereMesh.new()
	sm.radius = R
	sm.height = R * 2.0
	sm.radial_segments = 48
	sm.rings = 24
	ball = _mesh(sm, _ball, self)
	ball.position = EYE
	head = Node3D.new()
	head.position = EYE
	add_child(head)
	_lid = _mat("eye_lid")
	up_lid = _mesh(_dome(R + 0.10, 0.20, true), _lid, head, true)
	low_lid = _mesh(_dome(R + 0.06, 0.16, false), _lid, head, true)
	low_lid.basis = Basis(Vector3.BACK, PI)
	_fire = _mat("eye_fire")
	var q := QuadMesh.new()
	q.size = Vector2(R * 4.0, R * 4.0)   # (the shader turns it to you)
	flames = _mesh(q, _fire, self)
	flames.position = EYE
	flames.custom_aabb = AABB(Vector3.ONE * -R * 2.0, Vector3.ONE * R * 4.0)
	var ash := CPUParticles3D.new()   # embers off the top of it
	ash.amount = 18
	ash.lifetime = 3.2
	ash.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE_SURFACE
	ash.emission_sphere_radius = R + 0.3
	ash.direction = Vector3.UP
	ash.spread = 25.0
	ash.gravity = Vector3(0.25, 0.7, 0.1)
	ash.initial_velocity_min = 0.3
	ash.initial_velocity_max = 1.1
	ash.scale_amount_min = 0.4
	var bit := SphereMesh.new()
	bit.radius = 0.05
	bit.height = 0.1
	bit.radial_segments = 5
	bit.rings = 2
	bit.material = Gfx.material(FIRE, true)
	ash.mesh = bit
	ash.position = EYE
	add_child(ash)
	lamp = OmniLight3D.new()
	lamp.light_color = FIRE
	lamp.omni_range = 26.0
	lamp.position = EYE + Vector3(0, 0.4, 3.2)
	add_child(lamp)
	var foot := OmniLight3D.new()   # the way in
	foot.light_color = FIRE
	foot.light_energy = 0.9
	foot.omni_range = 9.0
	foot.position = Vector3(0, 2.8, 4.2)
	add_child(foot)
	gaze = SpotLight3D.new()   # what it looks at is a little brighter
	gaze.light_color = FIRE.lerp(Color.WHITE, 0.25)
	gaze.spot_range = SEES
	gaze.spot_angle = 6.5
	gaze.spot_attenuation = 0.4
	gaze.light_specular = 0.2
	add_child(gaze)
	var cone := CylinderMesh.new()
	cone.top_radius = 1.0
	cone.bottom_radius = 0.22
	cone.height = 1.0
	cone.radial_segments = 20
	cone.cap_top = false
	cone.cap_bottom = false
	_ray = _mat("light_beam")
	ray = _mesh(cone, _ray, self)

## Half a hollow ball with a thick, rounded edge; the upper one has thorns along it like lashes
func _dome(r: float, thick: float, lashes: bool) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var line: Array = []   # [out from the middle, up, how far along]
	for i in 15:
		var a := i / 14.0 * PI * 0.5
		line.append([sin(a) * (r + thick * (0.45 + 0.35 * sin(a))), cos(a) * (r + thick * 0.45), i / 14.0 * 0.94])
	for i in range(1, 6):   # round the edge and back inside
		var a := i / 5.0 * PI
		line.append([r + thick * 0.4 + cos(a) * thick * 0.4, -sin(a) * thick * 0.35, 0.95 + 0.05 * sin(a)])
	var n := 56
	for p in line:
		for k in n + 1:
			var a := k * TAU / n
			st.set_uv(Vector2(float(k) / n, p[2]))
			st.set_smooth_group(0)
			st.add_vertex(Vector3(cos(a) * p[0], p[1], sin(a) * p[0]))
	for i in line.size() - 1:
		for k in n:
			var a := i * (n + 1) + k
			var b := a + n + 1
			for v in [a, a + 1, b, a + 1, b + 1, b]:
				st.add_index(v)
	if lashes:
		var from := line.size() * (n + 1)
		for k in 13:
			var a := PI * (0.14 + 0.72 * k / 12.0)
			var big := 0.34 + 0.30 * sin(a) * (1.0 if k % 2 == 0 else 0.62)
			var out := Vector3(cos(a), 0, sin(a))
			var foot := out * (r + thick * 0.62)
			var tip := out * (r + thick + big) + Vector3(0, big * 0.75, 0)
			var side := out.cross(Vector3.UP) * 0.085
			for v in [foot + side + Vector3(0, -0.02, 0), foot - side + Vector3(0, -0.02, 0), foot + Vector3(0, 0.17, 0), tip]:
				st.set_uv(Vector2(0.0, 0.5))
				st.add_vertex(v)
			for f in [[0, 1, 3], [1, 2, 3], [2, 0, 3]]:
				for v in f:
					st.add_index(from + v)
			from += 4
	st.generate_normals()
	return st.commit()

func _stalk_eye(at: Vector3, way: Vector3) -> void:
	var m := _mat("eye_ball")
	m.set_shader_parameter("lid", 0.0)
	var sm := SphereMesh.new()
	sm.radius = 0.19
	sm.height = 0.38
	sm.radial_segments = 20
	sm.rings = 10
	var mi := _mesh(sm, m, self)
	mi.position = at
	mi.basis = Basis.looking_at(way, Vector3.UP, true)
	mi.visibility_range_end = 45.0
	_small.append([mi, m, 0.0, _dice.randf_range(1.0, 5.0), way])

# ---------------- What it does ----------------
func _main() -> Node:
	if main == null:
		var s := get_tree().current_scene
		main = s if s != null and s.get("players") != null else null
	return main

## Something it can't miss (skull_lair.gd's roar): it stares there, wide open
func startle(at: Vector3, secs := 3.0) -> void:
	_at = at
	_next = secs
	_flare = 1.0

func _process(delta: float) -> void:
	_t += delta
	var m := _main()
	var you: Node3D = m.player if m != null else null
	var close := _closest(m)
	var at_foot: bool = close != null and _flat(close.global_position) < NEAR
	_next -= delta
	_flare = maxf(0.0, _flare - delta * 0.55)
	_happy = maxf(0.0, _happy - delta * 0.45)
	_dance += delta
	_watch(m, you, close if at_foot else null)
	var awake := _moods(m, you, at_foot, delta)
	_look(delta)
	_lids(awake, at_foot, delta)
	_lights(at_foot, delta)
	_stalks(close, delta)

func _flat(p: Vector3) -> float:
	return Vector2(p.x - global_position.x, p.z - global_position.z).length()

func _closest(m: Node) -> Node3D:
	var best: Node3D = null
	if m != null:
		for p in m.players:
			if is_instance_valid(p) and not p.is_dead and (best == null or _flat(p.global_position) < _flat(best.global_position)):
				best = p
	return best

## Chooses what to look at
func _watch(m: Node, you: Node3D, guest: Node3D) -> void:
	if m == null:
		if _next <= 0.0:
			_sweep()
		return
	if m.entrance != null and m.entrance.active and is_instance_valid(m.boss):
		_at = m.boss.global_position + Vector3(0, 2, 0)
		_next = 1.0
		return
	if guest != null and _flare < 0.5:   # somebody at its foot: it bends down to them
		_at = guest.global_position + Vector3(0, 1.3, 0)
		_next = 0.6
		return
	if is_instance_valid(you) and you.is_dead and _next <= 0.0:   # it watches you lie there
		_at = you.global_position
		_next = 2.0
		return
	if _next > 0.0:
		if is_instance_valid(_who):
			_at = _who.global_position + Vector3(0, 1.0, 0)
		return
	_who = null
	_next = _dice.randf_range(1.6, 4.2)
	var roll := _dice.randf()
	if is_instance_valid(m.boss) and roll < 0.6:
		_who = m.boss
	elif roll < 0.62 and not m.players.is_empty():
		_who = m.players[_dice.randi() % m.players.size()]
	elif roll < 0.85:
		var foes := get_tree().get_nodes_in_group("enemies")
		if not foes.is_empty():
			_who = foes[_dice.randi() % foes.size()]
	if not is_instance_valid(_who) or _flat(_who.global_position) > SEES:
		_who = null
		_sweep()
	if _dice.randf() < 0.3:   # it blinks as it turns away
		_to_blink = 0.0
var _who: Node3D = null

func _sweep() -> void:
	var a := _dice.randf() * TAU
	_at = global_position + Vector3(cos(a), 0, sin(a)) * _dice.randf_range(14.0, 42.0) + Vector3(0, 1, 0)
	_next = _dice.randf_range(1.6, 3.6)

## How awake, how angry, how pleased. Returns how far the lids want to be open
func _moods(m: Node, you: Node3D, at_foot: bool, delta: float) -> float:
	var want := 0.0
	var awake := 0.72
	if m != null:
		if m.round_active and not _was_on:   # a round starts: it snaps open and light runs out through its roots
			_flare = 1.0
			_send(true)
			if is_instance_valid(you):   # the first thing it sees is you
				_who = you
				_at = you.global_position + Vector3(0, 1, 0)
				_next = 3.0
		_was_on = m.round_active
		if m.round_active:
			want = 0.12
			awake = 0.86
		elif m.round_num == 0:   # the run hasn't begun: it has not woken yet, it only peeps at whoever comes near
			awake = 0.16 if at_foot and sin(_t * 0.8) > 0.2 else 0.0
		elif not at_foot:   # the quiet between rounds: it nods off, starts, and nods off again
			awake = 0.30 + 0.34 * pow(0.5 + 0.5 * sin(_t * 0.7), 2.0)
		if is_instance_valid(m.boss):
			want = 0.75
		if is_instance_valid(you) and you.is_dead:
			want = 1.0
			awake = 0.6
		var paid := 0
		for p in m.players:
			if is_instance_valid(p):
				paid += p.vials + p.draughts + p.blessings
		if _spent >= 0 and paid > _spent:
			_happy = 1.0
			_dance = 0.0
			_send(false)
		_spent = paid
		# stare back at it from the ring and it narrows, narrows... and blinks first
		if at_foot and is_instance_valid(you) and you.velocity.length() < 0.3 and _flat(you.global_position) < NEAR:
			_still += delta
			if _still > 9.0:
				_still = -6.0
				_to_blink = 0.0
				_again = true
				_sweep()
				_flare = 0.55
		else:
			_still = 0.0
	if at_foot and not (m.round_num == 0 and not m.round_active):
		awake = 0.92 - 0.55 * smoothstep(3.0, 9.0, _still)
	_mood = lerpf(_mood, want, 1.0 - exp(-1.5 * delta))
	return lerpf(awake, 1.25, smoothstep(0.0, 0.5, _flare)) * (1.0 - 0.35 * smoothstep(0.0, 0.4, _happy))

func _send(out: bool) -> void:
	_out = out
	_pulse = 0.0

## The eye jumps to what it wants to see and the lids come after
func _look(delta: float) -> void:
	var to := to_local(_at) - EYE
	var yaw := atan2(to.x, to.z)
	var pitch := clampf(atan2(to.y, Vector2(to.x, to.z).length()), -1.0, 0.6)
	var k := 1.0 - exp(-9.0 * delta)
	_yaw = lerp_angle(_yaw, yaw, k)
	_pitch = lerpf(_pitch, pitch, k)
	var s := 1.0 - exp(-4.0 * delta)
	_lid_yaw = lerp_angle(_lid_yaw, _yaw, s)
	_lid_pitch = lerpf(_lid_pitch, _pitch * 0.62, s)
	_roll = TAU * smoothstep(0.1, 1.1, _dance) if _dance < 1.1 else 0.0   # coins! it rolls right round
	var shake := Vector2(sin(_t * 31.0), sin(_t * 27.0)) * 0.012 * (0.3 + _flare)
	ball.basis = Basis(Vector3.UP, _yaw + shake.x) * Basis(Vector3.RIGHT, -_pitch + shake.y) * Basis(Vector3.BACK, _roll)
	head.basis = Basis(Vector3.UP, _lid_yaw) * Basis(Vector3.RIGHT, -_lid_pitch)
	_rise = lerpf(_rise, 1.0 - smoothstep(-0.95, -0.45, _pitch), s)
	var seat := _seat()
	ball.position = seat
	head.position = seat
	flames.position = seat

func _seat() -> Vector3:
	return EYE + Vector3(0, 0.95 * _rise, 0) + Basis(Vector3.UP, _lid_yaw) * Vector3(0, 0, 0.35 * _rise)

func _lids(awake: float, at_foot: bool, delta: float) -> void:
	_to_blink -= delta
	_blink += delta
	if _to_blink <= 0.0 and _blink > 0.3:
		_blink = 0.0
		_to_blink = 0.34 if _again else _dice.randf_range(2.6, 7.0)
		_again = not _again and _dice.randf() < 0.25
	_open = lerpf(_open, awake, 1.0 - exp(-(14.0 if awake > _open + 0.3 else 3.0) * delta))
	var shut := 1.0 - smoothstep(0.0, 0.07, _blink) * (1.0 - smoothstep(0.07, 0.11, _blink)) if _blink < 0.11 else smoothstep(0.11, 0.28, _blink)
	var o := _open * shut
	up_lid.basis = Basis(Vector3.RIGHT, -o * 0.84)
	low_lid.basis = Basis(Vector3.RIGHT, o * (0.58 - 0.38 * smoothstep(0.0, 0.3, _happy))) * Basis(Vector3.BACK, PI)
	var wide := 0.28 + 0.10 * sin(_t * 0.9)
	if at_foot:
		wide = 0.72
	wide = lerpf(wide, 0.06, smoothstep(0.2, 0.8, _flare))
	wide = lerpf(wide, 1.0, smoothstep(0.0, 0.5, _happy))
	_pupil = lerpf(_pupil, wide, 1.0 - exp(-5.0 * delta))
	_ball.set_shader_parameter("pupil", _pupil)
	_ball.set_shader_parameter("mood", _mood)
	_lid.set_shader_parameter("mood", _mood)
	_power = lerpf(_power, clampf(o, 0.0, 1.2), 1.0 - exp(-20.0 * delta))

func _lights(at_foot: bool, delta: float) -> void:
	var burn := _power * (1.0 + _flare * 0.9 + _happy * 0.5) * (0.94 + 0.06 * sin(_t * 7.3) * sin(_t * 3.1))
	var c := FIRE.lerp(ANGRY, _mood)
	_ball.set_shader_parameter("power", 0.75 + 0.55 * burn)
	_lid.set_shader_parameter("power", burn)
	_fire.set_shader_parameter("power", burn)
	_fire.set_shader_parameter("mood", _mood)
	lamp.light_color = c
	lamp.light_energy = 1.2 + 3.0 * burn
	var way := ball.basis.z
	lamp.position = _seat() + way * 3.2
	if _pulse >= 0.0:
		_pulse += delta * 0.75
		if _pulse > 1.25:
			_pulse = -1.0
	elif can_buy and at_foot and fmod(_t, 2.4) < delta:
		_send(false)
	var p := -1.0 if _pulse < 0.0 else (1.0 - _pulse if _out else _pulse)
	for m: ShaderMaterial in _mats:
		m.set_shader_parameter("pulse", p)
		m.set_shader_parameter("pulse_power", 1.0 + _happy * 1.5 + _flare)
		m.set_shader_parameter("mood", _mood)
		m.set_shader_parameter("power", 0.55 + 0.6 * burn)
	_ring.set_shader_parameter("pulse", -1.0 if p < 0.0 else p * 3.0)   # (the ground is the first third of the way)
	_ring.set_shader_parameter("mood", _mood)
	_ring.set_shader_parameter("glow", 1.0 if can_buy else 0.12)
	# the look itself: a soft patch of light that wanders over the floor
	var from := _seat() + way * (R + 0.2)
	var far := minf(SEES, (EYE.y - 0.2) / maxf(0.05, -way.y))
	gaze.position = from
	gaze.basis = Basis.looking_at(way, Vector3.UP if absf(way.y) < 0.98 else Vector3.BACK)
	gaze.light_color = c.lerp(Color.WHITE, 0.25)
	gaze.light_energy = 2.2 * burn * (0.35 if at_foot else 1.0)
	ray.visible = burn > 0.05
	var wide := 0.10 * far
	ray.transform = Transform3D(Basis(Quaternion(Vector3.DOWN, way)) * Basis.from_scale(Vector3(wide, far, wide)), from + way * far * 0.5)
	_ray.set_shader_parameter("tint", Color(c, (0.028 if at_foot else 0.05) * burn))

## The little ones peep when you are near, each in its own time, and look where they like
func _stalks(close: Node3D, delta: float) -> void:
	for i in _small.size():
		var s: Array = _small[i]
		var mi: MeshInstance3D = s[0]
		var d := 99.0 if close == null else close.global_position.distance_to(mi.global_position)
		s[3] -= delta
		if s[3] < -0.16:
			s[3] = _dice.randf_range(1.2, 5.5)
		var want := 0.0 if s[3] < 0.0 else (smoothstep(13.0 - i, 9.0 - i, d) * (0.45 if d < 1.6 else 0.9))   # (right up close they squint)
		s[2] = lerpf(s[2], want, 1.0 - exp(-(22.0 if s[3] < 0.0 else 6.0) * delta))
		s[1].set_shader_parameter("lid", s[2])
		s[1].set_shader_parameter("mood", _mood)
		var way: Vector3 = s[4]
		if d < 14.0:
			way = (to_local(close.global_position + Vector3(0, 1.3, 0)) - mi.position).normalized()
		way = mi.basis.z.slerp(way.normalized(), 1.0 - exp(-7.0 * delta)) if mi.basis.z.dot(way.normalized()) > -0.98 else way
		mi.basis = Basis.looking_at(way, Vector3.UP if absf(way.normalized().y) < 0.98 else Vector3.BACK, true)
