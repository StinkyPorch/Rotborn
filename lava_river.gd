extends Node3D
## Molten Forge (map 2 in the default order, 2026-12-20): a river of lava across the ground
## floor instead of the old round lava pool. It pours down the cliff in the north-east,
## winds past the east side of spawn and the old pool spot, and runs into the cliff in the
## south-west. It has no collision: anything can wade through it, but heroes and enemies
## standing in it burn (and keep burning a moment after they get out). A running jump clears
## it, and three stone bridges cross it for free. The host (or a solo game) decides the damage;
## joined players see their health from the host as usual.
## Built by scenery.gd (preload, no class_name) with build(scenery).

# Centreline (x, z), smoothed into a curve. Both ends run under the cliffs. Clear of spawn,
# the anvil, the sealed room and the four ramps (ramps run along -14..28 on each side).
const PATH := [Vector2(42, -61), Vector2(41, -50), Vector2(34, -36), Vector2(21, -26), Vector2(13, -14),
	Vector2(12, 0), Vector2(18, 14), Vector2(22, 27), Vector2(19, 40), Vector2(5, 47.5),
	Vector2(-10, 48), Vector2(-26, 50), Vector2(-37, 54), Vector2(-40, 61)]
const HALF_W := 2.3        # half the width of the molten channel (m): a running jump (about 6 m) clears it
const BANK := 0.7          # cooled crust either side (safe to stand on)
const STEP := 1.5          # spacing of the curve's samples (m)
const TOP := 0.05          # surface height over the floor
const SAFE_Y := 0.45       # feet higher than this (mid jump, on a bridge) don't burn
const TICK := 0.3          # seconds between burns
const HERO_DPS := 15.0     # heroes in the lava (max hp is 80-170)
const HERO_BURN_DPS := 5.0 # afterburn once out
const AFTERBURN := 1.5     # seconds you keep burning after leaving it
const ENEMY_FRAC := 0.12   # enemies: share of their max hp per second in the lava
const BOSS_FRAC := 0.015   # bosses barely notice
const ENEMY_BURN_MULT := 0.4   # afterburn strength for enemies (times the in-lava rate)
const MAX_BURSTS := 6      # ember puffs per tick on enemies (they're sent to joined players)
const BRIDGES := [0.15, 0.38, 0.52]   # where the stone bridges cross (fraction of the length; clear of the hills)
const BRIDGE_H := 0.7      # deck height
const BRIDGE_FLAT := 4.2   # deck length over the channel
const BRIDGE_RUN := 3.4    # each ramp's horizontal run
const BRIDGE_W := 3.0
const LIGHT_EVERY := 13.0  # an orange light every this many metres
const LAVA_LIGHT := Color(1.0, 0.42, 0.1)
const GRID := 6.0          # cell size of the lookup grid for the burn check

var pts: PackedVector2Array = PackedVector2Array()   # centreline samples
var length := 0.0
var _grid := {}            # Vector2i -> PackedInt32Array of segment indices near that cell
var _burn := {}            # instance id -> seconds of afterburn left
var _t := 0.0
static var current: Node3D   # the river on this map (null on the other maps)

func _enter_tree() -> void:
	current = self

func _exit_tree() -> void:
	if current == self:
		current = null

func build(sc: Node3D) -> void:
	_sample()
	_build_mesh()
	_build_grid()
	# keep pillars, boulders, hills and spawns out of it (and off the banks)
	for i in range(0, pts.size(), 2):
		sc._reserve(Vector3(pts[i].x, 0, pts[i].y), HALF_W + BANK + 1.0, true)
	var accent: Color = sc.T["accent"]
	var d := LIGHT_EVERY * 0.5
	while d < length:
		var p := point_at(d)
		if absf(p.x) < Scenery.FLOOR - 1.0 and absf(p.z) < Scenery.FLOOR - 1.0:
			var l: OmniLight3D = sc._omni(self, p + Vector3(0, 1.3, 0), LAVA_LIGHT, 1.7, 9.0)
			l.shadow_enabled = false
		d += LIGHT_EVERY
	for f in BRIDGES:
		_bridge(sc, f * length)
	_lavafall(sc, 0, accent)
	_lavafall(sc, pts.size() - 1, accent)

## Places along the river (for ember plumes, weather.gd)
func vent_spots(every: float) -> Array:
	var out: Array = []
	var d := every * 0.5
	while d < length:
		var p := point_at(d)
		if absf(p.x) < Scenery.FLOOR - 2.0 and absf(p.z) < Scenery.FLOOR - 2.0:
			out.append(p)
		d += every
	return out

# ---------------- Shape ----------------
func _sample() -> void:
	pts.clear()
	var n: int = PATH.size()
	for i in n - 1:
		var p0: Vector2 = PATH[maxi(i - 1, 0)]
		var p1: Vector2 = PATH[i]
		var p2: Vector2 = PATH[i + 1]
		var p3: Vector2 = PATH[mini(i + 2, n - 1)]
		var steps := maxi(2, ceili(p1.distance_to(p2) / STEP))
		for s in steps:
			var t := float(s) / steps
			var t2 := t * t
			var t3 := t2 * t
			pts.append(0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3))
	pts.append(PATH[n - 1])
	length = 0.0
	for i in pts.size() - 1:
		length += pts[i].distance_to(pts[i + 1])

## Point on the centreline `d` metres from the start (on the floor)
func point_at(d: float) -> Vector3:
	var acc := 0.0
	for i in pts.size() - 1:
		var seg := pts[i].distance_to(pts[i + 1])
		if acc + seg >= d:
			var p := pts[i].lerp(pts[i + 1], (d - acc) / maxf(seg, 0.001))
			return Vector3(p.x, 0, p.y)
		acc += seg
	return Vector3(pts[-1].x, 0, pts[-1].y)

func _dir_at(i: int) -> Vector2:
	var a := pts[maxi(i - 1, 0)]
	var b := pts[mini(i + 1, pts.size() - 1)]
	return (b - a).normalized()

func _build_mesh() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hw := HALF_W + BANK
	var s := 0.0
	var left: Array = []
	var right: Array = []
	var along: Array = []
	for i in pts.size():
		if i > 0:
			s += pts[i - 1].distance_to(pts[i])
		var t := _dir_at(i)
		var nrm := Vector2(-t.y, t.x)
		left.append(pts[i] + nrm * hw)
		right.append(pts[i] - nrm * hw)
		along.append(s)
	for i in pts.size() - 1:
		var quad := [[left[i], along[i], 0.0], [right[i], along[i], 1.0], [right[i + 1], along[i + 1], 1.0],
			[left[i], along[i], 0.0], [right[i + 1], along[i + 1], 1.0], [left[i + 1], along[i + 1], 0.0]]
		for v in quad:
			var p: Vector2 = v[0]
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(v[1], v[2]))
			st.add_vertex(Vector3(p.x, TOP, p.y))
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/lava.gdshader")
	mat.set_shader_parameter("core", HALF_W / hw)
	mat.set_shader_parameter("width", hw * 2.0)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

# ---------------- Crossings and dressing ----------------
## A humped stone bridge across the channel: a flat deck and a gentle ramp at each end
func _bridge(sc: Node3D, d: float) -> void:
	var c := point_at(d)
	var i := 0
	var best := INF
	for k in pts.size():
		var dd := pts[k].distance_squared_to(Vector2(c.x, c.z))
		if dd < best:
			best = dd
			i = k
	var t := _dir_at(i)
	var across := Vector3(-t.y, 0, t.x)
	var body := StaticBody3D.new()
	body.transform = Transform3D(Basis(across, Vector3.UP, across.cross(Vector3.UP)), c)
	add_child(body)
	var stone: Color = sc.T["wall"].lightened(0.08)
	var th := 0.4
	_bridge_piece(body, Vector3(BRIDGE_FLAT, th, BRIDGE_W), Vector3(0, BRIDGE_H - th * 0.5, 0), 0.0, stone)
	var ang := atan2(BRIDGE_H, BRIDGE_RUN)
	var ln := sqrt(BRIDGE_RUN * BRIDGE_RUN + BRIDGE_H * BRIDGE_H) + 0.5   # (the extra sinks into the floor)
	for sgn in [-1.0, 1.0]:
		var top := Vector3(sgn * (BRIDGE_FLAT * 0.5 + BRIDGE_RUN * 0.5), BRIDGE_H * 0.5, 0)
		var axis := Vector3(sgn * cos(ang), -sin(ang), 0)       # down the ramp
		var up := Vector3(sgn * sin(ang), cos(ang), 0)
		_bridge_piece(body, Vector3(ln, th, BRIDGE_W), top - up * th * 0.5 + axis * 0.25, -sgn * ang, stone)
	# low curbs along the deck with glowing studs (looks only)
	for side in [-1.0, 1.0]:
		body.add_child(Gfx.part(Gfx.box(Vector3(BRIDGE_FLAT, 0.3, 0.25)), stone.darkened(0.25), Vector3(0, BRIDGE_H + 0.15, side * (BRIDGE_W * 0.5 - 0.12))))
		for e in [-1.0, 1.0]:
			body.add_child(Gfx.part(Gfx.box(Vector3(0.35, 0.7, 0.35)), stone.darkened(0.3), Vector3(e * BRIDGE_FLAT * 0.5, BRIDGE_H + 0.35, side * (BRIDGE_W * 0.5 - 0.12))))
			body.add_child(Gfx.part(Gfx.sphere(0.12), sc.T["accent"], Vector3(e * BRIDGE_FLAT * 0.5, BRIDGE_H + 0.8, side * (BRIDGE_W * 0.5 - 0.12)), true))
	# room at both ends so nothing blocks the way on
	for sgn in [-1.0, 1.0]:
		sc._reserve(c + across * sgn * (BRIDGE_FLAT * 0.5 + BRIDGE_RUN), 2.5, true)

func _bridge_piece(body: StaticBody3D, size: Vector3, pos: Vector3, rot_z: float, col: Color) -> void:
	var mi := Gfx.part(Gfx.box(size), col, pos)
	mi.rotation.z = rot_z
	body.add_child(mi)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.position = pos
	cs.rotation.z = rot_z
	body.add_child(cs)

## Where the river meets a cliff, a fall of lava pours down the rock face
func _lavafall(sc: Node3D, i: int, accent: Color) -> void:
	var p := pts[i]
	var x_side := absf(p.x) > absf(p.y)
	var face := Vector3(signf(p.x) * (Scenery.FLOOR - 1.65), 0, p.y) if x_side else Vector3(p.x, 0, signf(p.y) * (Scenery.FLOOR - 1.65))
	var size := Vector3(0.12, Scenery.RING_H, HALF_W * 1.6) if x_side else Vector3(HALF_W * 1.6, Scenery.RING_H, 0.12)
	add_child(Gfx.part(Gfx.box(size), accent, face + Vector3(0, Scenery.RING_H * 0.5, 0), true))
	var l: OmniLight3D = sc._omni(self, face * 0.97 + Vector3(0, 3.0, 0), LAVA_LIGHT, 2.4, 12.0)
	l.shadow_enabled = false

# ---------------- Burning ----------------
func _build_grid() -> void:
	_grid.clear()
	var r := HALF_W + 0.5
	for i in pts.size() - 1:
		var a := pts[i]
		var b := pts[i + 1]
		var lo := Vector2(minf(a.x, b.x) - r, minf(a.y, b.y) - r)
		var hi := Vector2(maxf(a.x, b.x) + r, maxf(a.y, b.y) + r)
		for gx in range(floori(lo.x / GRID), floori(hi.x / GRID) + 1):
			for gz in range(floori(lo.y / GRID), floori(hi.y / GRID) + 1):
				var key := Vector2i(gx, gz)
				if not _grid.has(key):
					_grid[key] = PackedInt32Array()
				var arr: PackedInt32Array = _grid[key]
				arr.append(i)
				_grid[key] = arr

## Is this spot in the molten channel (feet low enough to touch it)?
func in_lava(pos: Vector3) -> bool:
	if pos.y > SAFE_Y or pos.y < -1.0:
		return false
	var key := Vector2i(floori(pos.x / GRID), floori(pos.z / GRID))
	if not _grid.has(key):
		return false
	var q := Vector2(pos.x, pos.z)
	for i in _grid[key]:
		var a := pts[i]
		var ab := pts[i + 1] - a
		var t := clampf((q - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
		if q.distance_squared_to(a + ab * t) < HALF_W * HALF_W:
			return true
	return false

## How hot it is for this body this tick: 1 in the lava, 0..1 afterburn, 0 not burning
func _heat(n: Node3D) -> float:
	var id := n.get_instance_id()
	if in_lava(n.global_position):
		_burn[id] = AFTERBURN
		return 1.0
	if _burn.has(id):
		_burn[id] -= TICK
		if _burn[id] <= 0.0:
			_burn.erase(id)
		return -1.0   # afterburn
	return 0.0

func _physics_process(delta: float) -> void:
	if Net.is_client():   # the host decides who burns
		return
	_t -= delta
	if _t > 0.0:
		return
	_t = TICK
	var tree := get_tree()
	for p in Player.all_heroes(tree):
		if p.is_dead:
			_burn.erase(p.get_instance_id())
			continue
		var h := _heat(p)
		if h == 0.0:
			continue
		p.hurt((HERO_DPS if h > 0.0 else HERO_BURN_DPS) * TICK)
		if h > 0.0:
			Fx.burst(get_parent(), p.global_position + Vector3(0, 0.4, 0), LAVA_LIGHT, 5, 3.0, 0.07)
	var bursts := 0
	for e in tree.get_nodes_in_group("enemies"):
		if e.dead or e.net_puppet or e.kind == "bug":
			continue
		var h := _heat(e)
		if h == 0.0:
			continue
		var frac := BOSS_FRAC if e.is_boss() else ENEMY_FRAC
		e.hp -= e.max_hp * frac * TICK * (1.0 if h > 0.0 else ENEMY_BURN_MULT)
		if h > 0.0 and bursts < MAX_BURSTS:
			bursts += 1
			Fx.burst(get_parent(), e.global_position + Vector3(0, 0.4, 0), LAVA_LIGHT, 4, 3.0, 0.07)
		if e.hp <= 0.0:
			_burn.erase(e.get_instance_id())
			e.die()
	if _burn.size() > 200:   # forget bodies that are gone
		for id in _burn.keys():
			if not is_instance_id_valid(id):
				_burn.erase(id)
