extends Node3D
## Three ways to get about that carry you (2026-12-28):
##   slide roots     from two of the ledges down to the floor. Slippery: step in anywhere and it takes you along.
##                   Jump to hop off, or ride it out: you're shot out of the end and what's there is knocked about
##   updraft vents   step in and it blows for a few seconds: up you go, and then you float. It rests after that,
##                   so nobody can hang up there out of reach
##   spinning caps   stand on one, it winds up and flings you the way you're heading. You land with a slam
## Being carried happens on the screen that moves the hero (as in playthings.gd); the vents' breath and all
## damage are the host's. Floor ones sleep under the risen rot; a slide still slides, down into it.
## Placed with the map's dice. Models: models/caverns/moves.glb (tools/blender/cavern_moves.py).

const CavernKit := preload("res://cavern_kit.gd")
const Models := preload("res://ring_models.gd")
const Regions := preload("res://cavern_regions.gd")

const SLIDE_SIDES := [1, 2]            # which ledges have one (0: straight into the watchtower; 3: the waterfall is in the way)
const TURN := 5.0                      # the coil: how wide, and where its middle is (out, along)
const MID := Vector2(10.5, 5.0)
const SLIDE_FAST := 21.0
const SLIDE_COL := Color(0.4, 1.0, 0.85)
const SLIDE_IN := 3.0                  # metres of the mouth where you can still stand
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
var slides: Array = []     # {pts (floor of the trough), len (metres to each), mid, out}
var vents: Array = []      # {pos, node, air, puffs, blow, rest, power}
var spins: Array = []      # {pos, node, turn, r (playthings.gd _slams)}
var _ride := {}            # hero -> [slide, metres, speed, where it was put]
var _push := {}            # hero -> [sideways speed, seconds]: thrown along
var _air := {}             # hero -> seconds of floating left
var _on := {}              # hero -> seconds on a spinning cap
var _rest := {}
var _slid := {}            # host: hero -> seconds since it was seen up on a slide
var _said := {}
var _plate: Control        # what this is, the first time

static func has_models() -> bool:
	return CavernKit.has("Slide") and CavernKit.has("Spin")

# ---------------- Placing ----------------
## The same curve as slide() in cavern_moves.py: x out from the cliff, y up, z along it (the floor of the trough)
static func path() -> PackedVector3Array:
	var P: Array = [Vector3(-1.6, 13.12, 0), Vector3(1.4, 13.10, 0), Vector3(4.4, 12.9, 0), Vector3(7.4, 12.0, 0)]
	for i in 12:
		var a := -PI / 2.0 + i / 12.0 * TAU
		P.append(Vector3(MID.x + cos(a) * TURN, 10.9 - 9.6 * i / 12.0, MID.y + sin(a) * TURN))
	P.append_array([Vector3(10.8, 1.25, 0), Vector3(14.0, 0.55, 0), Vector3(17.5, 0.3, 0), Vector3(20.0, 0.55, 0), Vector3(21.4, 1.0, 0)])
	var out := PackedVector3Array()
	for i in P.size() - 1:
		for k in 6:
			out.append((P[i] as Vector3).cubic_interpolate(P[i + 1], P[maxi(0, i - 1)], P[mini(P.size() - 1, i + 2)], k / 6.0))
	out.append(P[-1])
	return out

## Called by ledge.gd before the floor fills up
func build_slides(ledge: Node3D) -> void:
	sc = ledge.sc
	if not has_models():
		return
	var line := path()
	for side: int in SLIDE_SIDES:
		var pts := PackedVector3Array()
		var far := PackedFloat32Array()
		for p in line:
			pts.append(Ledge.side_point(side, p.z, -p.x, p.y))
			far.append(0.0 if pts.size() == 1 else far[-1] + pts[-1].distance_to(pts[-2]))
		var inn := -Ledge.normal(side)
		var mi := CavernKit.node("Slide", CavernKit.fungus(Models.TINT[side].lerp(SLIDE_COL, 0.6)), Ledge.side_point(side, 0.0, 0.0), Vector3.ONE, atan2(-inn.z, inn.x))
		add_child(mi)
		sc.fit(mi, Scenery.hero_body(self))
		var mid := Ledge.side_point(side, MID.y, -MID.x)
		sc._reserve(mid, TURN + 2.3, true)
		for d: float in [6.5, 15.0, 18.0, 21.5]:
			sc._reserve(Ledge.side_point(side, 0.0, -d), 2.2, true)
		for i in range(0, pts.size(), 5):   # enemies walk round where it's low
			if pts[i].y > 0.7 and pts[i].y < 2.6:
				ledge.solid_cyl(pts[i] * Vector3(1, 0.5, 1), 1.3, pts[i].y)
		slides.append({"pts": pts, "len": far, "mid": mid, "out": inn})

## Called by ledge.gd once the slides and the healing pool stand
func build() -> void:
	if not has_models():
		return
	for p in _spots(VENTS, 2.9, 14.0, 38.0, 24.0):
		_vent(p)
	for p in _spots(SPINS, 3.7, 13.0, 45.0, 17.0):
		_spin(p)
	for g in find_children("*", "GeometryInstance3D", true, false):
		if g.get_parent() != self:   # (the slides are landmarks: seen from everywhere)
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
	var mi := CavernKit.node("Geyser", CavernKit.fungus(VENT_COL), Vector3.ZERO, Vector3(0.9, 0.7, 0.9))
	n.add_child(mi)
	var col := CylinderMesh.new()
	col.bottom_radius = 1.0
	col.top_radius = 1.9
	col.height = VENT_TOP + 3.0
	col.radial_segments = 32
	col.rings = 1
	col.cap_top = false
	col.cap_bottom = false
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/updraft.gdshader")
	mat.set_shader_parameter("tint", VENT_COL)
	var air := MeshInstance3D.new()
	air.mesh = col
	air.material_override = mat
	air.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	air.position.y = 0.5 + col.height * 0.5
	n.add_child(air)
	var puffs := CPUParticles3D.new()
	puffs.amount = 26
	puffs.lifetime = 1.3
	puffs.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	puffs.emission_sphere_radius = 0.7
	puffs.direction = Vector3.UP
	puffs.spread = 7.0
	puffs.gravity = Vector3.ZERO
	puffs.initial_velocity_min = 5.0
	puffs.initial_velocity_max = 8.0
	puffs.scale_amount_min = 0.5
	puffs.mesh = Gfx.shared_sphere(0.07)
	puffs.material_override = Gfx.material(VENT_COL.lightened(0.3), true)
	puffs.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	puffs.position.y = 0.7
	n.add_child(puffs)
	vents.append({"pos": p, "node": n, "air": mat, "puffs": puffs, "blow": 0.0, "rest": 0.0, "power": 0.3})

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
		_host(main, rot, delta)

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
		for d: Dictionary in [_ride, _push, _air, _on]:
			d.erase(id)
		return
	if _ride.has(id):
		_riding(main, p, id, rot, delta)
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
	if _rest[id] <= 0.0 and p.velocity.y < 1.5 and _step_in(main, p, id, at):
		return
	if rot > 0.0:
		_on.erase(id)
		_air.erase(id)
		return
	_lift(main, p, id, at, delta)
	_whirl(main, p, id, at, delta)

# ---------------- Slide roots ----------------
func _step_in(main, p, id: int, at: Vector3) -> bool:
	for i in slides.size():
		var s: Dictionary = slides[i]
		if _flat(at - s["mid"]).length_squared() > 18.0 * 18.0:
			continue
		var pts: PackedVector3Array = s["pts"]
		var best := 9.0
		var k := -1
		for j in range(0, pts.size() - 6):
			var d := at - pts[j]
			if d.y > -0.35 and d.y < 0.8:
				var w := d.x * d.x + d.z * d.z
				if w < best:
					best = w
					k = j
		if k < 0 or best > 1.25 * 1.25 or s["len"][k] < SLIDE_IN:
			continue
		_ride[id] = [i, s["len"][k], maxf(7.0, _flat(p.velocity).length()), at]
		_push.erase(id)
		p._sfx("slide", -2.0, 0.8)
		_hint(main, p, "slide", "{key} Hop off the slide", Settings.BINDS.label("jump"))
		return true
	return false

func _riding(main, p, id: int, rot: float, delta: float) -> void:
	var r: Array = _ride[id]
	var s: Dictionary = slides[r[0]]
	var pts: PackedVector3Array = s["pts"]
	var far: PackedFloat32Array = s["len"]
	var k := maxi(1, far.bsearch(r[1]))
	k = mini(k, pts.size() - 1)
	var way := (pts[k] - pts[k - 1]).normalized()
	var level := _flat(way).normalized()
	if r.size() > 4 and (not p.sliding or p.moves.busy()):   # jumped, or used a move: off you go
		_ride.erase(id)
		_rest[id] = 0.5
		_push[id] = [level * r[2] * 0.6, 0.35]
		return
	if p.global_position.distance_to(r[3]) > 4.0 or rot > p.global_position.y + 0.2:   # put somewhere else, or into the rot
		_ride.erase(id)
		_rest[id] = 1.0
		p.sliding = false
		return
	r[2] = move_toward(r[2], maxf(SLIDE_FAST, p.speed * 1.5), 15.0 * delta)
	r[1] += r[2] * delta
	p._fall_top = p.global_position.y
	p.soft_land = true
	p.jumps_left = p.max_jumps
	if r[1] >= far[-1] - 0.5:
		_ride.erase(id)
		_rest[id] = 1.0
		p.sliding = false
		_throw(p, s["out"] * r[2] * 0.85, 9.0, 0.7)
		p._sfx("jump", 0.0, 0.8)
		return
	while k < pts.size() - 1 and far[k] < r[1]:
		k += 1
	var to := pts[k - 1].lerp(pts[k], clampf((r[1] - far[k - 1]) / maxf(far[k] - far[k - 1], 0.001), 0.0, 1.0)) + Vector3(0, 0.05, 0)
	if r.size() == 4:
		r.append(p.global_position - to)   # stepped in off the middle: eases into it
	r[4] = (r[4] as Vector3).lerp(Vector3.ZERO, minf(1.0, delta * 6.0))
	p.global_position = to + r[4]
	r[3] = p.global_position
	p.velocity = way * 4.0   # (only so it looks the right way)
	p.sliding = true
	p.slide_time = 0.3
	p.slide_dir = level
	if Engine.get_physics_frames() % 7 == 0:
		Fx.burst(main, to + Vector3(0, 0.2, 0), SLIDE_COL, 4, 3.0, 0.08)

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
func _host(main, rot: float, delta: float) -> void:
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
	for p in main.players:   # shot out of a slide: knocks about what stands there
		var id: int = p.get_instance_id()
		for s in slides:
			var pts: PackedVector3Array = s["pts"]
			var at: Vector3 = p.global_position
			if _flat(at - s["mid"]).length() < TURN + 2.0 and at.y > 2.5 and at.y < 12.5 and not p.is_dead:
				_slid[id] = 0.0
			elif _slid.has(id) and _flat(at - pts[-1]).length() < 2.2 and at.y < 3.5:
				_slid.erase(id)
				Fx.shockwave(main, _flat(pts[-1]) + s["out"] + Vector3(0, 0.15, 0), sc.toys.SLAM_R, SLIDE_COL)
				sc.toys._sound(main, at, "hit", -3.0, 0.6)
				sc.toys._blast(_flat(pts[-1]) + s["out"], sc.toys.SLAM_R, sc.toys.SLAM)
		if _slid.has(id):
			_slid[id] += delta
			if _slid[id] > 2.5:
				_slid.erase(id)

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
