extends Node3D
## Burrow tunnels (2026-12-20): a few long earthen mounds on the ground floor with a walkable
## tunnel through each, dark inside and lit by clusters of glowing mushrooms, hanging spore
## sacs and a couple of coloured lights, in the map's spore colours (dungeon_theme.gd "spores").
## A good place for the heroes' lights. Open at both ends, so enemies follow you in.
##
## Placed with the map's dice (so joined players get the same ones), after the landmarks, hills
## and mountains and before the pillars and props, which then keep out of them (scenery.gd).
## Loaded by path from scenery.gd (no class_name, like lava_river.gd).

const COUNT := 3            # tunnels per map (fewer if there isn't room)
const W := 5.0              # inner width (m)
const HC := 3.6             # inner height
const WALL := 2.5           # side wall thickness
const LEN_MIN := 14.0
const LEN_MAX := 24.0
const TRIES := 400
const EDGE := 8.0           # least distance from the cliffs at the edge of the ground floor
const LIGHTS := 2           # coloured lights in each tunnel
const SHROOM_EVERY := 2.6   # a mushroom cluster this often along each wall (staggered)

var sc: Node3D              # scenery.gd
var tunnels: Array = []     # [center, yaw, length]
var _cols: Array = []
var _stem_mat: StandardMaterial3D

func build(scenery: Node3D) -> void:
	sc = scenery
	var T: Dictionary = sc.T
	_cols = T.get("spores", [T["accent"]])
	_stem_mat = Gfx.material(Color(0.82, 0.78, 0.68), false, 0.0, 0.9)
	var half: float = sc.FLOOR - EDGE
	for i in TRIES:
		if tunnels.size() >= COUNT:
			break
		var L := randf_range(LEN_MIN, LEN_MAX)
		var c := Vector3(randf_range(-half, half), 0, randf_range(-half, half))
		var yaw := randf() * PI
		if not _fits(c, yaw, L):
			continue
		_tunnel(c, yaw, L)
		tunnels.append([c, yaw, L])
		var ax := Vector3(cos(yaw), 0, -sin(yaw))
		var k := -L * 0.5
		while k <= L * 0.5 + 0.01:   # keep pillars, props and enemy spawns off it
			sc._reserve(c + ax * k, W * 0.5 + WALL + 1.5, true)
			k += 3.0

## The tunnel's whole footprint (and a walking lane round its mouths) is clear
func _fits(c: Vector3, yaw: float, L: float) -> bool:
	var ax := Vector3(cos(yaw), 0, -sin(yaw))
	var half: float = sc.FLOOR - EDGE
	var k := -L * 0.5 - 2.0
	while k <= L * 0.5 + 2.01:
		var p := c + ax * k
		if absf(p.x) > half or absf(p.z) > half or not sc._is_free(p, W * 0.5 + WALL + 0.3):
			return false
		k += 3.0
	return true

## Spore plumes for weather.gd: along the inside of every tunnel
func vent_spots() -> Array:
	var out := []
	for t in tunnels:
		var c: Vector3 = t[0]
		var ax := Vector3(cos(t[1]), 0, -sin(t[1]))
		for f in [-0.3, 0.0, 0.3]:
			out.append(c + ax * (t[2] * f))
	return out

func _tunnel(c: Vector3, yaw: float, L: float) -> void:
	var body := StaticBody3D.new()
	body.position = c
	body.rotation.y = yaw   # the tunnel runs along its local X
	add_child(body)
	var wall: Color = sc.T["wall"]
	var earth: Color = wall.lerp(sc.T.get("floor", wall), 0.35)
	var boxes := [   # [center, size]: two side walls and the roof
		[Vector3(0, (HC + 1.0) * 0.5, W * 0.5 + WALL * 0.5), Vector3(L, HC + 1.0, WALL)],
		[Vector3(0, (HC + 1.0) * 0.5, -W * 0.5 - WALL * 0.5), Vector3(L, HC + 1.0, WALL)],
		[Vector3(0, HC + 0.5, 0), Vector3(L, 1.0, W + WALL * 2.0)],
	]
	for b in boxes:
		_box_solid(body, b[0], b[1])
		body.add_child(Gfx.part(Gfx.box(b[1]), wall, b[0]))
	# the mound: a long hump over the roof and two banks sloping down to the floor outside
	_mound(body, Vector3(0, HC + 1.0, 0), Vector3(L * 0.5 + 0.8, 1.9, W * 0.5 + WALL + 0.6), earth)
	for s in [-1.0, 1.0]:
		_mound(body, Vector3(0, 0, s * (W * 0.5 + WALL)), Vector3(L * 0.5, HC + 0.6, 2.4), earth)
	# rough rocks framing both mouths, and a beam over each
	for e in [-1.0, 1.0]:
		for s in [-1.0, 1.0]:
			var chunk := Gfx.part(Gfx.box(Vector3(1.6, randf_range(3.2, 5.0), 1.9)), wall,
				Vector3(e * (L * 0.5 - 0.3), 1.8, s * (W * 0.5 + 0.9)))
			chunk.rotation = Vector3(randf_range(-0.12, 0.12), randf_range(-0.4, 0.4), s * randf_range(0.05, 0.18))
			body.add_child(chunk)
		var lintel := Gfx.part(Gfx.box(Vector3(1.5, 1.1, W + 2.4)), wall, Vector3(e * (L * 0.5 - 0.2), HC + 0.2, 0))
		lintel.rotation.x = randf_range(-0.06, 0.06)
		body.add_child(lintel)
		# a big glowing mushroom outside each mouth, so you can spot the way in
		_shroom(body, Vector3(e * (L * 0.5 + 1.2), 0, randf_range(-1.0, 1.0) * (W * 0.5 + 1.5)), randf_range(1.4, 2.0), _col())
	# inside: mushroom clusters along the foot of both walls, spore sacs on the roof, lights
	var k := -L * 0.5 + 1.4
	var side := 1.0
	while k < L * 0.5 - 1.0:
		var z := side * (W * 0.5 - 0.35)
		var col := _col()
		for n in randi_range(2, 4):
			_shroom(body, Vector3(k + randf_range(-0.6, 0.6), 0, z - side * randf_range(0.0, 0.5)), randf_range(0.3, 0.75), col)
		if randf() < 0.6:
			_sac(body, Vector3(k + randf_range(-1.0, 1.0), HC - 0.05, randf_range(-W * 0.3, W * 0.3)), col)
		k += SHROOM_EVERY
		side = -side
	for i in LIGHTS:
		var lx := L * ((i + 1.0) / (LIGHTS + 1.0) - 0.5)
		var l: OmniLight3D = sc._omni(body, Vector3(lx, HC - 0.7, 0), _col(), 1.5, 7.5)
		l.shadow_enabled = false
	if OS.is_debug_build() and OS.has_environment("ROTBORN_DEBUG_MAP"):
		print("map: tunnel at ", c, " length ", L)

func _col() -> Color:
	return _cols[randi() % _cols.size()]

func _box_solid(body: StaticBody3D, pos: Vector3, size: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.position = pos
	body.add_child(cs)

## A squashed sphere of earth, solid (you can walk over the tunnels)
func _mound(body: StaticBody3D, pos: Vector3, r: Vector3, col: Color) -> void:
	var m := Gfx.part(Gfx.sphere(1.0), col, pos)
	m.scale = r
	body.add_child(m)
	var cs := CollisionShape3D.new()
	cs.shape = sc._ellipsoid_shape(r)
	cs.position = pos
	body.add_child(cs)

## A glowing mushroom: pale stem, cap lit from within (no collision: you walk through the small ones)
func _shroom(body: Node3D, pos: Vector3, h: float, col: Color) -> void:
	var stem := CylinderMesh.new()
	stem.top_radius = h * 0.07
	stem.bottom_radius = h * 0.1
	stem.height = h
	var s := MeshInstance3D.new()
	s.mesh = stem
	s.material_override = _stem_mat
	s.position = pos + Vector3(0, h * 0.5, 0)
	s.rotation = Vector3(randf_range(-0.15, 0.15), 0, randf_range(-0.15, 0.15))
	body.add_child(s)
	var cap := SphereMesh.new()
	cap.radius = h * 0.42
	cap.height = h * 0.36
	cap.is_hemisphere = true
	var c := MeshInstance3D.new()
	c.mesh = cap
	c.material_override = Gfx.material(col, true)
	c.position = pos + Vector3(0, h * 0.95, 0)
	body.add_child(c)

## A glowing spore sac hanging from the roof
func _sac(body: Node3D, pos: Vector3, col: Color) -> void:
	var cord := CylinderMesh.new()
	cord.top_radius = 0.02
	cord.bottom_radius = 0.02
	cord.height = 0.5
	var cm := MeshInstance3D.new()
	cm.mesh = cord
	cm.material_override = _stem_mat
	cm.position = pos - Vector3(0, 0.25, 0)
	body.add_child(cm)
	var ball := SphereMesh.new()
	ball.radius = 0.16
	ball.height = 0.36
	var b := MeshInstance3D.new()
	b.mesh = ball
	b.material_override = Gfx.material(col.lightened(0.2), true)
	b.position = pos - Vector3(0, 0.6, 0)
	body.add_child(b)
