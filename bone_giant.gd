extends Node3D
## The dragon (2026-12-31, picked by the user as the second level): its bones lie right across the cavern, from the
## lookout of one corner to the lookout of the one across. You run along its back, over the fight, and through its
## skull. Enemies follow from both ends, and climb the legs it stands on (ring_caves.gd asks here for the way).
## Model: models/caverns/giant.glb (tools/blender/bone_giant.py, which prints PTS, along its back, and LEGS).

const CavernKit := preload("res://cavern_kit.gd")
const WIDE := Vector3(Scenery.WIDER, 1.0, Scenery.WIDER)
const PTS := [Vector3(29.6, 14.02, -32.3), Vector3(27.8, 14.12, -31.4), Vector3(26.5, 14.25, -29.9), Vector3(25.6, 14.59, -28.1), Vector3(24.9, 14.9, -26.3), Vector3(24.3, 15.17, -24.4), Vector3(23.7, 15.51, -22.5), Vector3(23.1, 15.86, -20.5), Vector3(22.6, 16.2, -18.6), Vector3(22.0, 16.47, -16.7), Vector3(21.5, 16.78, -14.8), Vector3(21.0, 17.01, -12.8), Vector3(20.5, 17.17, -10.9), Vector3(20.0, 17.37, -9.0), Vector3(19.5, 17.53, -7.0), Vector3(19.0, 17.64, -5.1), Vector3(18.5, 17.76, -3.1), Vector3(17.9, 17.84, -1.2), Vector3(17.3, 17.88, 0.7), Vector3(16.6, 17.95, 2.5), Vector3(15.8, 17.98, 4.4), Vector3(15.1, 17.96, 6.2), Vector3(14.2, 17.98, 8.1), Vector3(13.3, 17.97, 9.8), Vector3(12.3, 17.93, 11.5), Vector3(11.1, 17.86, 13.1), Vector3(9.7, 17.79, 14.6), Vector3(8.2, 17.69, 15.9), Vector3(6.6, 17.55, 17.1), Vector3(5.0, 17.45, 18.3), Vector3(3.3, 17.34, 19.3), Vector3(1.5, 17.18, 20.3), Vector3(-0.3, 17.05, 21.2), Vector3(-2.2, 16.86, 21.8), Vector3(-4.1, 16.69, 22.4), Vector3(-6.0, 16.53, 22.9), Vector3(-7.9, 16.37, 23.4), Vector3(-9.9, 16.23, 24.0), Vector3(-11.8, 16.19, 24.6), Vector3(-13.7, 16.14, 25.2), Vector3(-15.6, 16.02, 25.9), Vector3(-17.5, 15.88, 26.5), Vector3(-19.3, 15.74, 27.2), Vector3(-21.2, 15.54, 27.9), Vector3(-23.0, 15.31, 28.7), Vector3(-24.8, 14.92, 29.6), Vector3(-26.6, 14.48, 30.6), Vector3(-28.3, 14.21, 31.5)]
const CHAMBER := Vector3(-16.05, 15.99, 26.02)
const LEGS := [[Vector3(26.65, 0.05, -1.61), Vector3(26.04, 1.03, -1.82), Vector3(25.87, 2.04, -2.23), Vector3(26.02, 3.08, -2.76), Vector3(26.28, 4.13, -3.21), Vector3(26.61, 5.19, -3.58), Vector3(26.57, 6.35, -3.75), Vector3(26.41, 7.42, -3.28), Vector3(26.28, 8.49, -2.82), Vector3(26.24, 9.57, -2.36), Vector3(26.28, 10.66, -1.91), Vector3(26.36, 11.75, -1.47), Vector3(26.19, 12.73, -1.54), Vector3(25.73, 13.59, -2.19), Vector3(25.42, 14.11, -3.19), Vector3(25.12, 14.59, -4.22), Vector3(24.85, 15.09, -5.25), Vector3(24.65, 15.66, -6.25), Vector3(24.62, 16.36, -7.20), Vector3(24.14, 16.64, -8.22), Vector3(23.68, 17.39, -8.45), Vector3(22.86, 17.36, -8.54), Vector3(21.77, 17.40, -8.79), Vector3(20.63, 17.47, -9.06)],
	[Vector3(-6.80, 0.05, 12.50), Vector3(-6.48, 0.98, 13.17), Vector3(-6.05, 2.04, 13.21), Vector3(-5.83, 3.14, 12.87), Vector3(-5.45, 4.21, 12.76), Vector3(-4.83, 5.20, 12.98), Vector3(-4.25, 6.20, 13.27), Vector3(-3.67, 7.20, 13.54), Vector3(-3.17, 8.26, 13.72), Vector3(-2.67, 9.32, 13.88), Vector3(-2.26, 10.43, 13.92), Vector3(-1.84, 11.43, 14.34), Vector3(-1.45, 12.36, 14.96), Vector3(-1.11, 13.30, 15.60), Vector3(-0.77, 14.25, 16.23), Vector3(-0.45, 15.22, 16.83), Vector3(-0.26, 16.32, 17.18), Vector3(-0.46, 16.49, 17.79), Vector3(-0.80, 16.12, 18.67), Vector3(-0.50, 17.06, 19.34), Vector3(-0.03, 17.21, 20.39)]]   # each: points from the floor up the bone and onto the back
const FOOT := Vector3(12.6, 0, -9.0)   # the other hind leg (2027-01-01: it used to hang in the air, far too short)
const EYES := [[Vector3(-18.52, 19.71, 30.64), Vector3(0.03, 0.0, 1.06)], [Vector3(-20.96, 19.71, 24.19), Vector3(-0.68, 0.0, -0.81)]]   # where they sit, and which way the socket faces (bone_giant.py prints them)
var pts: Array = PTS.map(func(p): return p * WIDE)
var legs: Array = LEGS.map(func(l): return l.map(func(p): return p * WIDE))
var _at: Array = []           # per leg: the place along pts it comes up at
const TAIL := 0               # the corner its tail lies in (ring_caves.gd)...
const JAW := 2                # ...and the one its jaws hold
const NEAR := 3.2             # this near the middle of the back counts as on it
var _balls: Array = []     # [the ball, where it looks when nobody is there, its material]

static func ok() -> bool:
	return CavernKit.has("GiantBone")

func build(caves: Node3D) -> void:
	var sc: Node3D = caves.sc
	var bone: Material = caves._bark()   # (the same shader: colours in the corners)
	var old := ShaderMaterial.new()
	old.shader = preload("res://shaders/bone.gdshader")
	old.set_shader_parameter("skin", preload("res://textures/caverns/bone.png"))
	var skin := _put("GiantBone", old)
	_put("GiantGrow", bone).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_eyes()
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(Transform3D(Basis.from_scale(WIDE), Vector3.ZERO) * Gfx.STORE.faces(skin.mesh))
	cs.shape = shape
	body.add_child(cs)
	add_child(body)
	for w: Array in LEGS:
		sc._reserve(Vector3(w[0].x, 0, w[0].z) * WIDE, 3.6, true)
		_at.append(nearest((w[-1] as Vector3) * WIDE)[0])
	sc._reserve(FOOT * WIDE, 3.4, true)

## Burning eyes like the altar's (watcher.gd), deep in its sockets. They follow whoever is nearest, slowly, and blink
const EYE_R := 0.95
func _eyes() -> void:
	var b := Basis.from_scale(WIDE)
	for e: Array in EYES:
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/eye_ball.gdshader")
		m.set_shader_parameter("lid", 0.8)
		m.set_shader_parameter("skin", Color(0.17, 0.14, 0.10))
		m.set_shader_parameter("power", 0.9)
		var ball := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = EYE_R
		sm.height = EYE_R * 2.0
		sm.radial_segments = 32
		sm.rings = 16
		ball.mesh = sm
		ball.material_override = m
		ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ball.position = b * (e[0] as Vector3)
		add_child(ball)
		_balls.append([ball, (e[1] as Vector3).normalized(), m])
		ball.basis = Basis.looking_at(-(e[1] as Vector3).normalized(), Vector3.UP)   # (it looks along its +Z)

var _t := 0.0
func _process(delta: float) -> void:
	_t += delta
	var near: Node3D = null
	for p in Player.all_heroes(get_tree()):
		if not p.is_dead and (near == null or p.global_position.distance_squared_to(_balls[0][0].global_position) < near.global_position.distance_squared_to(_balls[0][0].global_position)):
			near = p
	var blink := clampf(absf(fposmod(_t, 7.3) - 0.16) / 0.16, 0.0, 1.0)
	for q: Array in _balls:
		var way: Vector3 = q[1]
		if near != null:
			var to: Vector3 = (near.global_position + Vector3(0, 1, 0) - q[0].global_position).normalized()
			way = way.slerp(to, minf(1.0, 0.75 / maxf(way.angle_to(to), 0.01))) if way.dot(to) > -0.9 else way
		q[0].basis = q[0].basis.orthonormalized().slerp(Basis.looking_at(-way, Vector3.UP), 1.0 - exp(-delta * 2.5))
		q[2].set_shader_parameter("lid", 0.8 * blink)

func _put(what: String, mat: Material) -> MeshInstance3D:
	var mi := CavernKit.node(what, mat, Vector3.ZERO)
	mi.scale = WIDE
	mi.set_meta("fits", true)
	add_child(mi)
	return mi

## [the place along its back nearest to p, how far that is], as seen from above
func nearest(p: Vector3) -> Array:
	var best := INF
	var at := 0
	for k in pts.size():
		var q: Vector3 = pts[k]
		var d := (q.x - p.x) * (q.x - p.x) + (q.z - p.z) * (q.z - p.z)
		if d < best:
			best = d
			at = k
	return [at, sqrt(best)]

## Where p is on its back, -1: not on it
func spot(p: Vector3) -> int:
	if p.y < 12.8 or p.y > 22.0:
		return -1
	var n := nearest(p)
	return n[0] if n[1] < NEAR and absf(p.y - pts[n[0]].y - 0.8) < 2.6 else -1

## The next place along its back on the way to place k
func step(at: int, k: int) -> Vector3:
	return pts[clampi(at + signi(k - at), 0, pts.size() - 1)]

## Up one of its legs to a hero at place k: [how far that is in all, the points]
func way_up(from: Vector3, k: int) -> Array:
	var best := INF
	var out := PackedVector3Array()
	for i in LEGS.size():
		var line: Array = legs[i]
		var d := Vector2(from.x - line[0].x, from.z - line[0].z).length() + absf(_at[i] - k) * 2.0 + 14.0
		if d < best:
			best = d
			out = PackedVector3Array(line)
	return [best, out]
