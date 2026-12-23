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

## The edge of a ledge: rounded stones with moss and roots over the drop, brackets and roots under it
static func ledge_edge(into: Node, side: int, half: float) -> void:
	if not ok():
		return
	var mat := CavernKit.fungus(TINT[side])
	var n := int(half * 2.0 / 2.4)
	for k in n:
		var a := -half + (k + 0.5) * half * 2.0 / n
		_put(into, "Lip", mat, Ledge.side_point(side, a, -0.75, Ledge.H + 0.02), Vector3.ONE, _facing(side))
	for a: float in [-9.6, -3.4, 3.2, 9.4]:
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

static func vine(into: Node, a: Vector3, b: Vector3, col: Color) -> bool:
	if not ok():
		return false
	var up := Vector3(0, 2.3, 0)
	var n := 28
	var prev := a + up
	var mat := CavernKit.fungus(col)
	for k in range(1, n + 1):
		var f := float(k) / n
		var p := (a + up).lerp(b + up, f) - Vector3(0, sin(f * PI) * a.distance_to(b) * 0.03, 0)
		var y := (p - prev).normalized()
		var x := y.cross(Vector3.UP).normalized()
		var seg := _put(into, "VineRope", mat, prev)
		seg.basis = Basis(x * 0.1, y * prev.distance_to(p), x.cross(y) * 0.1)
		if k % 2 == 0 and k < n:
			_put(into, "VineTuft", mat, p, Vector3.ONE * 1.15, _spin(p))
		prev = p
	var go := atan2(b.x - a.x, b.z - a.z)
	_put(into, "VinePost", mat, a, Vector3.ONE, go)
	_put(into, "VinePost", mat, b, Vector3.ONE, go + PI)
	return true

static func puff(into: Node3D) -> bool:
	var m := _put(into, "PuffCap", CavernKit.fungus(), Vector3.ZERO)
	if m == null:
		return false
	m.material_override = _lit(Color(1.0, 0.72, 0.2), 0.75)
	return true

## The model's own colours, but glowing more than still props do
static var _lits := {}
static func _lit(key: Color, glow: float) -> Material:
	var id := "%s%s" % [key.to_html(), glow]
	if not _lits.has(id):
		var m: ShaderMaterial = CavernKit.fungus().duplicate()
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
			for q: Array in [[0.0, 10.2, 1.15], [-4.2, 9.6, 0.85], [4.0, 9.8, 0.9]]:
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
		lamp.light_energy = lerpf(lamp.light_energy, (1.2 + 2.2 * full) * (1.0 + 0.12 * sin(_t * 2.0)) if on else 0.0, minf(1.0, delta * 4.0))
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
