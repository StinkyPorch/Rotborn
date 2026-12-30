extends Node3D
## Two things on the floor that carry you (2026-12-28; a slide from the ledges was tried and taken out again):
##   updraft vents   step in and it blows for a few seconds: up you go, and then you float. It rests after that,
##                   so nobody can hang up there out of reach
##   spinning caps   stand on one, it winds up and flings you the way you're heading. You land with a slam
## Being carried happens on the screen that moves the hero (as in playthings.gd); the vents' breath and all
## damage are the host's. They sleep under the risen rot.
## Placed with the map's dice. Models: models/caverns/moves.glb and sculpt.glb (tools/blender/cavern_moves.py, cavern_sculpt.py).

const CavernKit := preload("res://cavern_kit.gd")
const Models := preload("res://ring_models.gd")
const Regions := preload("res://cavern_regions.gd")

const VENTS := 4
const VENT_R := 1.9
const VENT_TOP := 7.5                  # (ledges are at 13: this doesn't get you onto one)
const VENT_BLOW := 2.6
const VENT_REST := 5.0
const VENT_FLOAT := 2.2
const VENT_COL := Color(0.45, 0.9, 1.0)
const SPINS := 5
const SPIN_R := 2.95
const SPIN_WAIT := 1.1
const SPIN_COL := Color(1.0, 0.8, 0.45)

var sc: Node3D
var vents: Array = []      # {pos, node, air, puffs, blow, rest, power}
var spins: Array = []      # {pos, node, turn, r (playthings.gd _slams)}
var _push := {}            # hero -> [sideways speed, seconds]: thrown along
var _air := {}             # hero -> seconds of floating left
var _on := {}              # hero -> seconds on a spinning cap
var _rest := {}
var _said := {}
var _plate: Control        # what this is, the first time

static func has_models() -> bool:
	return CavernKit.has("Geyser") and CavernKit.has("Spin")

# ---------------- Placing ----------------
## Called by ledge.gd before the floor fills up
func build(scenery: Node3D) -> void:
	sc = scenery
	if not has_models():
		return
	for p in _spots(VENTS, 2.9, 14.0, 38.0, 24.0):
		_vent(p)
	for p in _spots(SPINS, 3.7, 13.0, 45.0, 17.0):
		_spin(p)
	for g in find_children("*", "GeometryInstance3D", true, false):
		g.visibility_range_end = 60.0

func _spots(count: int, room: float, from: float, to: float, apart: float) -> Array:
	var out: Array = []
	for tries in count * 80:
		if out.size() >= count:
			break
		var a := randf() * TAU
		var r := sqrt(randf()) * (to * 1.2 - from) + from
		var p := Vector3(cos(a) * r, 0, sin(a) * r)
		if maxf(absf(p.x), absf(p.z)) > to or not sc._is_free(p, room) or out.any(func(o): return o.distance_to(p) < apart) \
				or range(8).any(func(k): return sc.ground_y(p.x + cos(k * PI / 4.0) * room, p.z + sin(k * PI / 4.0) * room) > 0.05):
			continue
		out.append(p)
		sc._reserve(p, room, true)
	return out

func _vent(p: Vector3) -> void:
	var n := Node3D.new()
	n.position = p
	n.rotation.y = randf() * TAU
	add_child(n)
	var finer := CavernKit.has("Updraft")   # (2026-12-29: tools/blender/cavern_sculpt.py)
	n.add_child(CavernKit.node("Updraft" if finer else "Geyser", CavernKit.fungus(VENT_COL), Vector3.ZERO, Vector3.ONE if finer else Vector3(0.9, 0.7, 0.9)))
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/updraft.gdshader")
	mat.set_shader_parameter("tint", VENT_COL)
	mat.set_shader_parameter("noises", load("res://textures/caverns/noises.png"))
	var air := MeshInstance3D.new()
	air.mesh = _air_mesh()
	air.material_override = mat
	air.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	air.position.y = 0.3
	n.add_child(air)
	var puffs := CPUParticles3D.new()   # soft spores carried up and round
	puffs.amount = 44
	puffs.lifetime = 1.7
	puffs.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	puffs.emission_sphere_radius = 0.75
	puffs.direction = Vector3.UP
	puffs.spread = 9.0
	puffs.gravity = Vector3.ZERO
	puffs.initial_velocity_min = 3.6
	puffs.initial_velocity_max = 7.0
	puffs.tangential_accel_min = 1.0
	puffs.tangential_accel_max = 3.5
	puffs.scale_amount_min = 0.35
	puffs.scale_amount_max = 1.25
	puffs.scale_amount_curve = _swell()
	puffs.mesh = _spore_mesh()
	var cols := Gradient.new()
	cols.colors = PackedColorArray([VENT_COL.lightened(0.3), Color(1.0, 0.70, 0.88), VENT_COL])
	cols.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	puffs.color_initial_ramp = cols
	puffs.color = Color(0.75, 0.75, 0.75)
	puffs.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	puffs.position.y = 0.5
	n.add_child(puffs)
	vents.append({"pos": p, "node": n, "air": mat, "puffs": puffs, "blow": 0.0, "rest": 0.0, "power": 0.3})

static var _air_shape: ArrayMesh
## The column (vertex red 0) and three bands winding up through it (red 1, green: where each one starts), in one mesh
static func _air_mesh() -> ArrayMesh:
	if _air_shape != null:
		return _air_shape
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var high := VENT_TOP + 3.0
	var at := 0
	var sheet := func(rows: int, cols: int, put: Callable) -> void:
		for i in rows + 1:
			for k in cols + 1:
				put.call(float(i) / rows, float(k) / cols)
		for i in rows:
			for k in cols:
				var q: int = at + i * (cols + 1) + k
				for o: int in [0, 1, cols + 1, 1, cols + 2, cols + 1]:
					st.add_index(q + o)
		at += (rows + 1) * (cols + 1)
	var wide := func(t: float) -> float: return 0.85 + 1.1 * pow(t, 0.7)
	st.set_color(Color(0, 0, 0))
	sheet.call(6, 40, func(t: float, u: float) -> void:
		var d := Vector3(cos(u * TAU), 0, sin(u * TAU))
		st.set_uv(Vector2(u, 1.0 - t))
		st.set_normal(d)
		st.add_vertex(d * wide.call(t) + Vector3(0, t * high, 0)))
	for b in 3:
		st.set_color(Color(1, b * 0.37, 0))
		sheet.call(64, 2, func(t: float, u: float) -> void:
			var a := b * TAU / 3.0 + t * TAU * (2.4 + 0.3 * b)
			var d := Vector3(cos(a), 0, sin(a))
			st.set_uv(Vector2(u, 1.0 - t))
			st.set_normal(d)
			st.add_vertex(d * wide.call(t) * (0.62 + 0.12 * b) + Vector3(0, t * high + (u - 0.5) * (0.30 + 0.45 * t), 0)))
	_air_shape = st.commit()
	return _air_shape

static var _spore_shape: QuadMesh
static func _spore_mesh() -> QuadMesh:
	if _spore_shape == null:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		m.vertex_color_use_as_albedo = true
		m.albedo_texture = Gfx.dot_texture()
		_spore_shape = QuadMesh.new()
		_spore_shape.size = Vector2(0.26, 0.26)
		_spore_shape.material = m
	return _spore_shape

static func _swell() -> Curve:   # (grows out of the throat, shrinks away at the top)
	var c := Curve.new()
	for p: Array in [[0.0, 0.2], [0.25, 1.0], [0.7, 0.8], [1.0, 0.0]]:
		c.add_point(Vector2(p[0], p[1]))
	return c

func _spin(p: Vector3) -> void:
	var n := Node3D.new()
	n.position = p
	add_child(n)
	var area: int = Regions.at(p)
	var mat := CavernKit.fungus((Models.TINT[area] as Color).lerp(SPIN_COL, 0.35) if area >= 0 else SPIN_COL)
	var yaw := randf() * TAU
	add_foot(n, mat, yaw)
	var cap := CavernKit.node("Spin", mat, Vector3.ZERO)
	n.add_child(cap)
	var solid := Scenery.hero_body(self)
	for z: Array in [[SPIN_R, 0.42], [SPIN_R - 0.35, 0.66]]:
		var cs := CollisionShape3D.new()
		var cy := CylinderShape3D.new()
		cy.radius = z[0]
		cy.height = z[1]
		cs.shape = cy
		cs.position = p + Vector3(0, z[1] * 0.5, 0)
		solid.add_child(cs)
	spins.append({"pos": p, "node": cap, "turn": 0.4, "r": SPIN_R})

func add_foot(n: Node3D, mat: Material, yaw: float) -> void:
	var foot := CavernKit.node("SpinFoot", mat, Vector3.ZERO, Vector3.ONE, yaw)
	if foot != null:
		n.add_child(foot)

# ---------------- Every tick ----------------
func _main():
	var m = sc.get_parent() if sc != null else null
	return m if m != null and m.get("player") != null and m.get("round_ev") != null else null

func _physics_process(delta: float) -> void:
	var main = _main()
	if main == null:
		return
	var rot: float = main.round_ev.level
	for p in Player.all_heroes(get_tree()):
		if not p.net_puppet:
			_move(main, p, rot, delta)
	if not Net.is_client():
		_host(main, rot)

func _hint(main, p, what: String, text: String, key := "") -> void:   # once a run, only on this screen
	if not p.is_local or _said.has(what):
		return
	_said[what] = true
	if is_instance_valid(_plate):
		_plate.queue_free()
	_plate = load("res://hud_prompt.gd").new()
	main.hud.root.add_child(_plate)
	main.hud.root.move_child(_plate, main.hud.menu.get_index())   # (under the cards)
	_plate.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_plate.offset_left = 0.0
	_plate.offset_right = 0.0
	_plate.offset_top = -226.0   # (over where first_tips.gd has its line)
	_plate.offset_bottom = -188.0
	_plate.key = key
	_plate.text = text
	var tw := _plate.create_tween()
	tw.tween_interval(2.6)
	tw.tween_property(_plate, "modulate:a", 0.0, 0.3)
	tw.tween_callback(_plate.queue_free)

static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z)

## Thrown: up, and along for a while however hard you steer
func _throw(p, along: Vector3, up: float, secs: float) -> void:
	var id: int = p.get_instance_id()
	Ledge.throw(p, up)
	_push[id] = [along, secs]
	p.velocity.x = along.x
	p.velocity.z = along.z

func _move(main, p, rot: float, delta: float) -> void:
	var id: int = p.get_instance_id()
	_rest[id] = float(_rest.get(id, 0.0)) - delta
	if p.is_dead:
		for d: Dictionary in [_push, _air, _on]:
			d.erase(id)
		return
	if _push.has(id):
		var z: Array = _push[id]
		z[1] -= delta
		if z[1] <= 0.0 or p.moves.busy() or p.is_on_wall() or (p.is_on_floor() and p.moves._up <= 0.0):
			_push.erase(id)
		else:
			p.velocity.x = z[0].x
			p.velocity.z = z[0].z
	var at: Vector3 = p.global_position
	if rot > 0.0:
		_on.erase(id)
		_air.erase(id)
		return
	_lift(main, p, id, at, delta)
	_whirl(main, p, id, at, delta)

# ---------------- Updraft vents ----------------
func _lift(main, p, id: int, at: Vector3, delta: float) -> void:
	for v in vents:
		var d: Vector3 = at - v["pos"]
		if v["blow"] <= 0.0 or d.y < -0.5 or d.y > VENT_TOP + 1.5 or _flat(d).length() > VENT_R:
			continue
		if not _air.has(id):
			_hint(main, p, "vent", "Ride it up, then float")
			p._sfx("jump", -2.0, 0.7)
		_air[id] = VENT_FLOAT
		p.jumps_left = p.max_jumps
		p.soft_land = true
		p._fall_top = at.y
		if p.is_on_floor():
			p.moves._up = 8.0   # (off the ground: hero_moves.gd launch)
		elif not p.moves.busy():
			p.velocity.y = move_toward(p.velocity.y, 11.0 * clampf((VENT_TOP - d.y) / 2.5, -0.2, 1.0) + 0.4, 70.0 * delta)
		return
	if not _air.has(id):
		return
	_air[id] -= delta
	if _air[id] <= 0.0 or p.is_on_floor():
		_air.erase(id)
		return
	p.soft_land = true
	p._fall_top = at.y
	if p.velocity.y < -2.5 and not p.moves.busy():
		p.velocity.y = -2.5

# ---------------- Spinning caps ----------------
static func turning(t: float) -> float:   # radians a second after standing on it for t
	return lerpf(0.8, 9.0, pow(clampf(t / SPIN_WAIT, 0.0, 1.0), 1.6))

func _whirl(main, p, id: int, at: Vector3, delta: float) -> void:
	for s in spins:
		var d: Vector3 = at - s["pos"]
		if d.y < 0.2 or d.y > 1.0 or not p.is_on_floor() or _flat(d).length() > SPIN_R + 0.1 or _rest[id] > 0.0:
			continue
		var t: float = float(_on.get(id, 0.0)) + delta
		_on[id] = t
		_hint(main, p, "spin", "Head the way you want to fly")
		var w := _flat(d)
		if t < SPIN_WAIT:
			p.global_position += w.rotated(Vector3.UP, turning(t) * delta) - w
			return
		_on.erase(id)
		_rest[id] = 0.8
		var v: Vector2 = p.move_input
		var dir: Vector3 = Basis(Vector3.UP, p.yaw) * (Vector3(v.x, 0, v.y) if v.length() > 0.2 else Vector3(0, 0, -1))
		_throw(p, dir.normalized() * maxf(19.0, p.speed * 1.5), 13.0, 0.9)
		p._sfx("mega", -9.0, 1.7)
		Fx.burst(main, at + Vector3(0, 0.3, 0), SPIN_COL, 22, 8.0, 0.12)
		return
	if _on.has(id):
		_on[id] -= delta * 2.0   # (a hop doesn't stop it at once)
		if _on[id] <= 0.0:
			_on.erase(id)

# ---------------- Host ----------------
func _host(main, rot: float) -> void:
	for i in vents.size():
		var v: Dictionary = vents[i]
		if rot > 0.0 or v["blow"] > 0.0 or v["rest"] > 0.0 or main.game_over:
			continue
		for p in main.players:
			var d: Vector3 = p.global_position - v["pos"]
			if not p.is_dead and d.y > -0.5 and d.y < 2.2 and _flat(d).length() < VENT_R - 0.2:
				on_net(["vent", i, VENT_BLOW, 0.0])
				Net.event_all("toy", ["vent", i, VENT_BLOW, 0.0])
				break

# ---------------- Co-op ----------------
func on_net(a: Array) -> void:
	if a[1] < vents.size():
		vents[a[1]]["blow"] = a[2]
		vents[a[1]]["rest"] = a[3]

func catch_up(id: int) -> void:
	for i in vents.size():
		if vents[i]["blow"] > 0.0 or vents[i]["rest"] > 0.0:
			Net.event_to(id, "toy", ["vent", i, vents[i]["blow"], vents[i]["rest"]])

# ---------------- Moving parts, on every screen ----------------
func _process(delta: float) -> void:
	var main = _main()
	if main == null:
		return
	var under: bool = main.round_ev.level > 0.0
	for v in vents:
		if v["blow"] > 0.0:
			v["blow"] -= delta
			if v["blow"] <= 0.0:
				v["rest"] = VENT_REST
		elif v["rest"] > 0.0:
			v["rest"] -= delta
		var to := 0.0 if under else 1.0 if v["blow"] > 0.0 else 0.0 if v["rest"] > 0.0 else 0.32
		var now := move_toward(v["power"], to, delta * (5.0 if to > v["power"] else 1.5))
		if now != v["power"]:
			v["power"] = now
			(v["air"] as ShaderMaterial).set_shader_parameter("power", now)
		var out := now > 0.05
		if v["puffs"].emitting != out:
			v["puffs"].emitting = out
	for s in spins:
		var on := false
		if not under:
			for p in main.players:
				var d: Vector3 = p.global_position - s["pos"]
				on = on or (not p.is_dead and d.y > 0.2 and d.y < 1.0 and _flat(d).length() < SPIN_R + 0.1)
		s["turn"] = lerpf(s["turn"], 9.0 if on else 0.4, minf(1.0, delta * (2.2 if on else 1.0)))
		s["node"].rotation.y = fposmod(s["node"].rotation.y + s["turn"] * delta, TAU)
