extends Node3D
## A boss's beam, or several turning together (boss_arts.gd): a warning line on the ground, then light that burns
## whoever it touches and stops at rocks and walls. Every screen draws its own from the same numbers; only the
## host's hurts. A roll goes through it, cover stops it, and close to the boss it moves slowest.
##
## o: at (where the boss stands), y (height it leaves from), yaw, sweep (radians it turns, all in all), n (beams
## round the circle), delay, secs, len, w (half its width), col, back (true: sweeps back again), flip (turns
## back at this share of the way), from (starts this far from the middle), post (true: out of a crystal),
## who (net id of a boss that aims it itself: its light leaves his lance or lantern, and he turns with it)

const CrystalFx := preload("res://crystal_fx.gd")
var _from := 1.7         # starts this far from the middle
const AGAIN := 0.7       # hits the same hero no more often than this (s)
const TALL := 2.4        # reaches this high over the ground

var o: Dictionary
var main: Node
var by = null            # the boss, where it hurts (the host)
var dmg := 0.0
var _t := 0.0
var _arms: Array = []    # [pivot, tube, floor, curtain, warning, length]
var _hit := {}
var _lamp: OmniLight3D
var _ball: MeshInstance3D
var _snd := 0.0
var _post: MeshInstance3D
var _rig = null          # the boss who aims it (boss_motion.gd), on this screen
var _fired := false
static var _tube: CylinderMesh
static var _flat: PlaneMesh
static var _wall: QuadMesh
static var _shader: Shader

static func _mat(kind: int, col: Color, len: float) -> ShaderMaterial:
	if _shader == null:
		_shader = load("res://shaders/boss_beam.gdshader")
	var m := ShaderMaterial.new()
	m.shader = _shader
	m.set_shader_parameter("kind", kind)
	m.set_shader_parameter("col", col)
	m.set_shader_parameter("len", len)
	return m

func _part(mesh: Mesh, mat: Material, to: Node3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	to.add_child(mi)
	return mi

func _ready() -> void:
	if _tube == null:
		_tube = CylinderMesh.new()   # 1 m along Y, radius 1
		_tube.top_radius = 1.0
		_tube.bottom_radius = 1.0
		_tube.height = 1.0
		_tube.radial_segments = 14
		_tube.rings = 1
		_tube.cap_top = false
		_tube.cap_bottom = false
		_flat = PlaneMesh.new()
		_flat.size = Vector2.ONE
		_wall = QuadMesh.new()
	global_position = o["at"]
	_from = o.get("from", 1.7)
	var col: Color = o["col"]
	var tube := _mat(0, col, o["len"])
	var burn := _mat(1, col, o["len"])
	var veil := _mat(2, col, o["len"])
	for i in int(o["n"]):
		var piv := Node3D.new()
		add_child(piv)
		var a := [piv, _part(_tube, tube, piv), _part(_flat, burn, piv), _part(_wall, veil, piv), _part(_flat, _mat(3, col, o["len"]), piv), float(o["len"])]
		a[3].rotation.y = PI * 0.5
		for k in [1, 2, 3]:
			a[k].visible = false
		_arms.append(a)
	_ball = _part(Gfx.sphere(1.0), tube, self)
	_ball.position.y = o["y"]
	_lamp = OmniLight3D.new()
	_lamp.light_color = col
	_lamp.omni_range = 14.0
	_lamp.light_energy = 0.0
	_lamp.position.y = o["y"]
	add_child(_lamp)
	if o.get("post", false):   # the crystal it comes out of
		_post = _part(CrystalFx.mesh("post"), CrystalFx.mat(true), self)
		_post.rotation.y = randf() * TAU
		CrystalFx.dust(global_position + Vector3(0, 0.2, 0), 7, 3.0)
	if o.has("who"):
		for en in get_tree().get_nodes_in_group("enemies"):
			if en.net_id == int(o["who"]) and en._own():
				_rig = en._hero_skin
	_place(0.0)

func _yaw(u: float) -> float:
	if o.get("back", false):
		u = 1.0 - absf(u * 2.0 - 1.0)
	elif o.has("flip"):   # slows, stops and turns round
		var f: float = o["flip"]
		u = sqrt(f * f + 0.004) - sqrt((u - f) * (u - f) + 0.004)
	return float(o["yaw"]) + float(o["sweep"]) * (u if int(o["n"]) > 1 else smoothstep(0.0, 1.0, u) * 0.6 + u * 0.4)

func _place(u: float) -> void:
	var space := get_world_3d().direct_space_state
	var yaw := _yaw(u)
	for i in _arms.size():
		var a: Array = _arms[i]
		a[0].rotation.y = yaw + i * TAU / _arms.size()
		var dir: Vector3 = a[0].global_basis.z
		var from: Vector3 = global_position + Vector3(0, 1.5, 0) + dir * _from
		var far: float = o["len"]
		var q := PhysicsRayQueryParameters3D.create(from, global_position + Vector3(0, 1.5, 0) + dir * far, 1)
		var hit := space.intersect_ray(q)
		if not hit.is_empty():
			far = maxf(from.distance_to(hit["position"]) + _from, _from + 0.5)
		a[5] = far

func _process(delta: float) -> void:
	_t += delta
	var delay: float = o["delay"]
	var secs: float = o["secs"]
	if by != null and (not is_instance_valid(by) or by.dead):
		queue_free()
		return
	var u := clampf((_t - delay) / secs, 0.0, 1.0)
	var live := _t >= delay and _t < delay + secs
	var end := clampf((_t - delay - secs) / 0.18, 0.0, 1.0)
	if end >= 1.0:
		queue_free()
		return
	_place(u)
	if _post != null:
		var up := 1.0 - pow(1.0 - minf(1.0, _t / 0.22), 3.0)
		_post.scale = Vector3.ONE * (0.4 + 0.6 * up) * (1.0 + 0.10 * clampf(_t / delay, 0.0, 1.0) * absf(sin(_t * 26.0)))
		_post.position.y = lerpf(-2.4, 0.0, up)
		_post.visible = end <= 0.0
		if end > 0.0 and not _fired:   # spent: it bursts
			_fired = true
			CrystalFx.shards(global_position + Vector3(0, 1.1, 0), 12, 6.0, 0.8)
	var w: float = o["w"]
	var col_k := 1.0 - end
	var out := Vector3(0, o["y"], 0)
	if is_instance_valid(_rig):
		var dir := Vector3(sin(_yaw(u)), 0, cos(_yaw(u)))
		if o.get("aim", true):
			_rig.follow(_yaw(u))
		out = to_local(_rig.beam_from(not o.get("aim", true)))
		if int(o["n"]) == 1:   # (never far beside the line that burns)
			var side := dir.cross(Vector3.UP)
			out = dir * clampf(out.dot(dir), 0.4, 4.2) + side * clampf(out.dot(side), -0.5, 0.5) + Vector3(0, clampf(out.y, 1.0, 5.5), 0)
	_ball.position = out
	_lamp.position = out
	_ball.scale = Vector3.ONE * (0.5 if _post != null else (0.36 if _rig != null and int(o["n"]) == 1 else 1.0)) * maxf(0.02, (0.25 + 0.55 * clampf(_t / delay, 0.0, 1.0) + (0.25 if live else 0.0)) * col_k)
	_lamp.light_energy = (3.5 if live else 1.2 * clampf(_t / delay, 0.0, 1.0)) * col_k
	for a: Array in _arms:
		var far: float = a[5]
		var mid := (_from + far) * 0.5
		a[4].visible = _t < delay
		if _t < delay:
			a[4].position = Vector3(0, 0.07, mid)
			a[4].scale = Vector3(w * 2.0, 1.0, far - _from)
			a[4].material_override.set_shader_parameter("fill", _t / delay)
			continue
		for k in [1, 2, 3]:
			a[k].visible = true
		var fat := w * 0.62 * (0.92 + 0.08 * sin(_t * 47.0)) * col_k * minf(1.0, (_t - delay) / 0.07 + 0.2)
		var p0: Vector3 = a[0].transform.affine_inverse() * out
		if p0.z < 0.4:
			p0 = Vector3(p0.x, p0.y, 0.4)
		var p1 := Vector3(0, 0.45, far)
		var d := p1 - p0
		var side := d.cross(Vector3.UP).normalized()
		a[1].transform = Transform3D(Basis(side * fat, d, side.cross(d.normalized()) * fat), (p0 + p1) * 0.5)
		a[2].position = Vector3(0, 0.08, mid)
		a[2].scale = Vector3(w * 2.2 * col_k, 1.0, far - _from)
		a[3].position = Vector3(0, 0.8, mid)
		a[3].scale = Vector3(far - _from, 1.6, 1.0)
	if live:
		_snd -= delta
		if _snd <= 0.0:
			_snd = 0.11
			var q: bool = Net.quiet   # (each screen makes its own sparks and hum)
			Net.quiet = true
			Sfx.play("beam", -6.0, 1.0, global_position)
			for a: Array in _arms:
				Fx.burst(main, a[0].to_global(Vector3(0, 0.6, a[5] - 0.2)), o["col"], 7, 6.0, 0.13)
			Net.quiet = q
		if by != null:
			_burn(delta)

func _burn(delta: float) -> void:
	for p in _hit:
		_hit[p] -= delta
	for p in Player.living(get_tree()):
		if _hit.get(p, 0.0) > 0.0:
			continue
		var off: Vector3 = p.global_position - global_position
		if off.y > TALL or off.y < -1.5:
			continue
		for a: Array in _arms:
			var dir: Vector3 = a[0].global_basis.z
			var along := off.x * dir.x + off.z * dir.z
			if along > _from and along < float(a[5]) + 0.3 and absf(off.x * dir.z - off.z * dir.x) < float(o["w"]) + 0.3:
				_hit[p] = AGAIN
				p.add_trauma(0.4)
				p.hurt(dmg, by)
				break
