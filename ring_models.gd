extends RefCounted
## The Blender models (models/caverns/ring.glb, made by tools/blender/cavern_ring.py) behind ring_looks.gd,
## 2026-12-23. Every function returns false when the models are missing: then ring_looks.gd builds its plain
## shapes. Looks only: no collision, and none of the map's dice (turns come from where a thing stands).

const CavernKit := preload("res://cavern_kit.gd")
const TINT := [Color(0.50, 0.80, 0.25), Color(1.0, 0.46, 0.16), Color(0.66, 0.36, 1.0), Color(0.20, 0.68, 0.92)]

static func ok() -> bool:
	return CavernKit.has("WalkCap_a")

static func _spin(p: Vector3) -> float:
	return (hash(Vector3i((p * 10.0).round())) % 628) * 0.01

static func _put(into: Node, name: String, mat: Material, pos: Vector3, size := Vector3.ONE, yaw := 0.0) -> MeshInstance3D:
	var mi := CavernKit.node(name, mat, pos, size, yaw)
	if mi != null:
		into.add_child(mi)
	return mi

static func _facing(side: int) -> float:   # models look out along +Z
	var out := -Ledge.normal(side)
	return atan2(out.x, out.z)

static func cap(into: Node, at: Vector3, r: float, area: int, stem: bool) -> bool:
	if not ok():
		return false
	var turn := _spin(at)
	_put(into, "WalkCap", CavernKit.fungus(TINT[area]), at, Vector3.ONE * r, turn)
	if stem:
		var sr := clampf(r * 0.2, 0.45, 1.1)
		_put(into, "WalkStem", CavernKit.fungus(TINT[area]), Vector3(at.x, 0, at.z), Vector3(sr, at.y - r * 0.24, sr), turn)
	return true

# ---------------- The four high places (models/caverns/ledges.glb, tools/blender/cavern_ledges.py) ----------------
const BASINS := [[0.0, 11.2, 2.5, 1.5], [-3.2, 9.4, 1.7, 0.75], [2.9, 9.3, 1.5, 0.55]]   # (as in cavern_ledges.py)

static func has_places() -> bool:
	return CavernKit.has("PlaceRock_3")

## The ground up there and what stands on it
static func place(into: Ledge, side: int, floor_mat: Material) -> void:
	var at := Ledge.side_point(side, 0.0, 0.0, Ledge.H)
	var ground := _put(into, "PlaceFloor_%d" % side, floor_mat, at, Vector3.ONE, _facing(side))
	ground.layers = 1 | Scenery.FLOOR_DECAL_LAYER
	_put(into.fixed, "Place_%d" % side, CavernKit.fungus(TINT[side]), at, Vector3.ONE, _facing(side))
	if side == 3:
		_brook(into, at)

## The cliff they are cut out of. Added when the rest of the rock is up: heroes and the camera meet its real shape
static func place_rock(sc: Node3D, mat: Material, face: StaticBody3D) -> void:
	for side in 4:
		var mi := _put(sc, "PlaceRock_%d" % side, mat, Ledge.side_point(side, 0.0, 0.0, Ledge.H), Vector3.ONE, _facing(side))
		if mi != null:
			sc.fit(mi, face)

static func _stream(t: float) -> Vector2:
	return Vector2(-1.9 + 1.7 * sin(t * 2.6) - 0.1 * t, lerpf(8.6, -3.45, t))

## Glow Marsh: water from basin to basin, across the terrace and over the rim down to the marsh
static func _brook(into: Ledge, at: Vector3) -> void:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/cavern_water.gdshader")
	mat.set_shader_parameter("noises", load("res://textures/caverns/noises.png"))
	var turn := Basis(Vector3.UP, _facing(3))
	var still := ShaderMaterial.new()
	still.shader = load("res://shaders/water.gdshader")
	still.set_shader_parameter("water_color", Color(0.12, 0.72, 0.80))
	still.set_shader_parameter("glow", 1.3)
	for b: Array in BASINS:
		var w := MeshInstance3D.new()
		w.mesh = Gfx.cyl(b[2] * 0.98, 0.05)
		var m: ShaderMaterial = still.duplicate()
		m.set_shader_parameter("edge_radius", b[2] * 0.98)
		w.material_override = m
		w.position = at + turn * Vector3(b[0], b[3] - 0.12, -b[1])
		w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		into.add_child(w)
	var paths: Array = [[Vector3(-1.5, 1.42, -9.6), Vector3(-1.75, 1.2, -9.25), Vector3(-1.9, 0.75, -9.1)], [Vector3(1.4, 1.42, -9.6), Vector3(1.6, 1.2, -9.3), Vector3(1.75, 0.5, -9.15)],
		[Vector3(-2.2, 0.68, -8.4), Vector3(-2.1, 0.5, -8.0), Vector3(-1.9, 0.09, -7.8)]]
	var run: Array = []
	for k in 25:
		var q := _stream(k / 24.0)
		run.append(Vector3(q.x, 0.085, -q.y))
	for k in range(1, 13):
		var t := k / 12.0
		run.append(Vector3(run[24].x, 0.085 - 12.9 * t * t * 0.55 - 12.9 * t * 0.45, 3.45 + 1.9 * sqrt(t)))
	paths.append(run)
	for i in paths.size():
		var p: Array = paths[i]
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		var far := 0.0
		for k in p.size():
			if k > 0:
				far += (p[k] as Vector3).distance_to(p[k - 1])
			var d: Vector3 = p[mini(k + 1, p.size() - 1)] - p[maxi(k - 1, 0)]
			var across := Vector3(d.z, 0, -d.x).normalized() if Vector2(d.x, d.z).length() > 0.2 and i < 3 or k < 24 and i == 3 else Vector3(1, 0, 0)
			if across.x < 0.0:
				across = -across
			var w := 0.55 if i < 3 else (1.05 if k < 24 else 1.05 + 0.5 * (k - 24) / 12.0)
			for s: float in [-1.0, 1.0]:
				st.set_uv(Vector2(s * w + i * 5.0, far))
				st.set_color(Color((s + 1.0) * 0.5, (k - 24) / 12.0 if i == 3 and k > 24 else 0.0, 0))
				st.set_normal(Vector3.UP if i == 3 and k < 24 else Vector3(0, 0, 1))
				st.add_vertex(p[k] + across * (s * w))
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = mat
		mi.transform = Transform3D(turn, at)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		into.add_child(mi)

## The edge of a ledge: rounded stones with moss and roots over the drop, brackets and roots under it
static func ledge_edge(into: Node, side: int, half: float) -> void:
	if not ok():
		return
	var mat := CavernKit.fungus(TINT[side])
	var n := 0 if has_places() else int(half * 2.0 / 2.4)
	for k in n:
		var a := -half + (k + 0.5) * half * 2.0 / n
		_put(into, "Lip", mat, Ledge.side_point(side, a, -0.75, Ledge.H + 0.02), Vector3.ONE, _facing(side))
	for a: float in ([] if has_places() else [-9.6, -3.4, 3.2, 9.4]):
		_put(into, "Corbel", mat, Ledge.side_point(side, a, -0.85, Ledge.H - 0.05), Vector3.ONE, _facing(side))
	# growth on the bare cliff either side of it, where the ring used to run
	var rng := RandomNumberGenerator.new()
	rng.seed = 900 + side
	for s: float in [-1.0, 1.0]:
		for k in 4:
			var at := Ledge.side_point(side, s * (19.5 + k * 9.6 + rng.randf_range(-2.5, 2.5)), -0.7, rng.randf_range(15.0, 29.0))
			_put(into, "WallGrowth", mat, at, Vector3.ONE * rng.randf_range(0.8, 1.35), _facing(side))

## Squashes when someone lands on it, breathes a little while it waits
class Spring extends Node3D:
	var _hit := 9.0
	var _t := 0.0
	func _process(delta: float) -> void:
		_t += delta
		_hit += delta
		if _hit > 0.35:
			for p in Player.all_heroes(get_tree()):
				var d: Vector3 = p.global_position - global_position
				if d.y > -0.4 and d.y < 0.9 and Vector2(d.x, d.z).length() < 1.5:
					_hit = 0.0
					break
		var y := 1.0 + 0.05 * sin(_t * 3.2)
		if _hit < 0.9:   # down at once, up past its height, then still
			y = 1.0 - 0.62 * exp(-_hit * 5.0) * cos(_hit * 17.0)
		scale = Vector3(1.0 + (1.0 - y) * 0.28, y, 1.0 + (1.0 - y) * 0.28)

static func spring(into: Node, at: Vector3, col: Color) -> bool:
	if not ok():
		return false
	var s := Spring.new()
	s.position = at
	into.add_child(s)
	_put(s, "Bounce", CavernKit.fungus(col, true), Vector3.ZERO)
	return true

static func puff(into: Node3D) -> bool:
	var m := _put(into, "PuffCap", CavernKit.fungus(), Vector3.ZERO)
	if m == null:
		return false
	m.material_override = _lit(Color(1.0, 0.72, 0.2), 0.75)
	return true

const PAD_TINT := Color(0.1, 0.8, 0.85)
static func pad(into: Node3D, size: float) -> bool:
	var m := _put(into, "WalkCap", CavernKit.fungus(PAD_TINT), Vector3(0, 0.42, 0), Vector3.ONE * size)
	if m == null:
		return false
	m.material_override = _lit(PAD_TINT, 0.6, PAD_TINT)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return true

## The model's own colours, but glowing more than still props do
static var _lits := {}
static func _lit(key: Color, glow: float, tint := Color(0, 0, 0, 0)) -> Material:
	var id := "%s%s" % [key.to_html(), glow]
	if not _lits.has(id):
		var m: ShaderMaterial = (CavernKit.fungus() if tint.a == 0.0 else CavernKit.fungus(tint)).duplicate()
		m.set_shader_parameter("glow", glow)
		_lits[id] = m
	return _lits[id]

static func ore(into: Node3D) -> bool:
	return _put(into, "Ore", _lit(Color.GOLD, 1.3), Vector3.ZERO, Vector3.ONE * 1.05, _spin(into.position)) != null

static func bloom(into: Node3D, col: Color) -> bool:
	return _put(into, "Bloom", CavernKit.fungus(col, true), Vector3.ZERO, Vector3.ONE, _spin(into.position)) != null

static func chime(into: Node3D, col: Color) -> bool:
	return _put(into, "Chime", CavernKit.fungus(col, true), Vector3.ZERO, Vector3.ONE, _spin(into.position)) != null

static func stalactite(into: Node3D) -> bool:
	var m := _put(into, "Stalactite", CavernKit.fungus(), Vector3.ZERO, Vector3.ONE, randf() * TAU)   # (not while the map is built)
	return m != null

static func vent(into: Node, at: Vector3) -> bool:
	return _put(into, "Vent", _lit(Color.ORANGE, 1.6), at, Vector3.ONE, _spin(at)) != null

## What a ledge's job is about, next to its circle. Nobody bumps into these, so they stand at the back.
static func job(into: Node3D, kind: String, at: Vector3, side: int, col: Color) -> void:
	if not ok():
		return
	match kind:
		"ambush":
			for q: Array in [[-6.4, 8.4, 1.1], [6.3, 8.2, 0.95], [-7.8, 6.2, 0.85]]:
				_put(into, "Grave", CavernKit.fungus(col), Ledge.side_point(side, q[0], q[1], at.y), Vector3.ONE * q[2], _facing(side) + q[0] * 0.05)
		"run":
			_put(into, "RunArch", CavernKit.fungus(col), Ledge.side_point(side, 6.0, 4.6, at.y), Vector3.ONE, _facing(side) + PI * 0.5)

# ---------------- Healing pool ----------------
## Three bells bend over the pool and shine as long as there's health in it. Dry: they go grey and hang.
class Bells extends Node3D:
	var water: Node3D
	var lamp: OmniLight3D
	var lit: Material
	var dull: Material
	var mesh: MeshInstance3D
	var _wet := true
	var _t := 0.0
	func _process(delta: float) -> void:
		_t += delta
		var on := water.visible
		if on != _wet:
			_wet = on
			mesh.material_override = lit if on else dull
		var full := clampf((water.scale.x - 0.25) / 0.75, 0.0, 1.0) if on else 0.0
		lamp.light_energy = lerpf(lamp.light_energy, (0.8 + 1.3 * full) * (1.0 + 0.12 * sin(_t * 2.0)) if on else 0.0, minf(1.0, delta * 4.0))
		var y := 1.0 if on else 0.82
		mesh.scale.y = move_toward(mesh.scale.y, y * SIZE, delta)
const SIZE := 2.0

static func healing_pool(into: Node3D, r: float, col: Color, water: Node3D, lamp: OmniLight3D) -> bool:
	if not ok():
		return false
	_put(into, "PoolRim", CavernKit.fungus(), Vector3.ZERO, Vector3(r, r * 0.6, r))
	var b := Bells.new()
	b.water = water
	b.lamp = lamp
	b.lit = CavernKit.fungus(col, true)
	var d: ShaderMaterial = CavernKit.fungus().duplicate()
	d.set_shader_parameter("glow", 0.0)
	d.set_shader_parameter("tint", Color(0.35, 0.34, 0.3))
	d.set_shader_parameter("tint_amount", 0.9)
	b.dull = d
	into.add_child(b)
	b.mesh = _put(b, "PoolBells", b.lit, Vector3.ZERO, Vector3(r * 0.9, SIZE, r * 0.9))
	return true
