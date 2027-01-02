extends Control
## Minimap (2026-12-21): a round radar in the HUD's top-right corner. It turns with the camera,
## so up is always the way you're looking. Shows:
## - you (arrow in the middle) and your teammates (dots in their hero colour)
## - the ground: rocks, logs, ruins and the edge of the floor
## - enemies (red dots, fainter when over or under you; elites orange; mini bosses and bosses a skull)
## - the healing pool (a green cross, grey when it's dry)
## - the altar (gold eye) and the travelling merchant (coin), pinned to the rim when
##   they're out of range so you can always find them
## hud.gd builds it; main is set by hud.refresh().

const RANGE := 38.0          # metres from the middle to the rim
const LANTERN := Color(0.45, 1.0, 0.72)
const R := 84.0              # radius in pixels (at HUD scale 1)
const MOSS := Color(0.56, 0.8, 0.36)
const ENEMY := Color(1.0, 0.32, 0.28)
const ELITE := Color(1.0, 0.62, 0.2)
const BOSS := Color(0.85, 0.35, 1.0)
const ALTAR := Color(1.0, 0.8, 0.3)
const MERCHANT := Color(1.0, 0.9, 0.35)
const LAST_FEW := 5           # this many enemies left or fewer: arrows on the rim show where
const UI := preload("res://mush_ui.gd")
const NAV := preload("res://nav_grid.gd")

var main: Node = null
var _fwd := Vector2(0, -1)   # camera forward on the ground (x, z)

var _ground: Ground
var _grid = null             # the walking grid its picture was made from
func _ready() -> void:
	custom_minimum_size = Vector2(R * 2.0 + 8.0, R * 2.0 + 8.0)
	size = custom_minimum_size
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ground = Ground.new()   # rocks, logs and walls from above; its rim is drawn once
	_ground.show_behind_parent = true
	_ground.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/minimap.gdshader")
	m.set_shader_parameter("range", RANGE)
	m.set_shader_parameter("half_floor", Scenery.FLOOR)
	m.set_shader_parameter("half_map", Scenery.ARENA)
	_ground.material = m
	add_child(_ground)
	_ground.position = Vector2.ONE * 4.0
	_ground.size = Vector2.ONE * R * 2.0
	var rim := Rim.new()   # (never changes: drawn once)
	rim.show_behind_parent = true
	rim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rim.size = size
	add_child(rim)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

## Marks and ground move 60 times a second, like what they stand for
var _due := 0.0
var _t := 0.0
func _process(delta: float) -> void:
	_ground.visible = main != null
	_t += delta
	_due -= delta
	if _due <= 0.0 and is_visible_in_tree():
		_due = maxf(_due + 1.0 / 60.0, 0.0)
		if (NAV.current if NAV.current != null else NAV.seen) != _grid:
			_picture()
		queue_redraw()

## The map as the enemies know it: one dot a metre, light where nobody can walk
func _picture() -> void:
	_grid = NAV.current if NAV.current != null else NAV.seen
	if _grid == null or _grid.solid.is_empty():
		return
	var data := PackedByteArray()
	data.resize(_grid.solid.size())
	for i in data.size():
		data[i] = 255 if _grid.solid[i] == 1 else 0
	var img := Image.create_from_data(_grid.size, _grid.size, false, Image.FORMAT_L8, data)
	_ground.material.set_shader_parameter("map", ImageTexture.create_from_image(img))

class Ground extends Control:
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color.WHITE)

class Rim extends Control:
	func _draw() -> void:
		for z: Array in [[9.0, 0.10], [5.5, 0.2], [2.5, 0.95]]:
			draw_arc(size * 0.5, R + 1.0, 0, TAU, 72, Color(MOSS, z[1]), z[0], true)

## A round dot as a picture (2026-12-27): 70 enemies drawn as real circles cost 3 ms a frame, more than
## the enemies themselves
const DOT := 32
static var _dot_tex: ImageTexture
static func dot() -> ImageTexture:
	if _dot_tex == null:
		var img := Image.create_empty(DOT, DOT, false, Image.FORMAT_RGBA8)
		for y in DOT:
			for x in DOT:
				var d := Vector2(x + 0.5 - DOT * 0.5, y + 0.5 - DOT * 0.5).length()
				img.set_pixel(x, y, Color(1, 1, 1, clampf((DOT * 0.5 - 2.0) - d + 0.5, 0.0, 1.0)))
		img.generate_mipmaps()
		_dot_tex = ImageTexture.create_from_image(img)
	return _dot_tex

func _dot(at: Vector2, r: float, col: Color) -> void:
	var s := r * DOT / (DOT * 0.5 - 2.0)   # (the picture has a clear edge round it)
	draw_texture_rect(_dot_tex, Rect2(at.x - s * 0.5, at.y - s * 0.5, s, s), false, col)

## World point -> radar point (centre is `me`, up is the camera's forward)
func _to_map(me: Vector3, p: Vector3) -> Vector2:
	var d := Vector2(p.x - me.x, p.z - me.z)
	var right := Vector2(-_fwd.y, _fwd.x)   # (fwd rotated 90 degrees)
	var v := Vector2(d.dot(right), -d.dot(_fwd))
	return v * (R / RANGE)

func _draw() -> void:
	if main == null or not is_instance_valid(main) or main.player == null:
		return
	var c := size * 0.5
	var me_p: Player = main.hud_hero() if main.has_method("hud_hero") else main.player
	var me: Vector3 = main.lings.eye_at() if main.get("lings") != null else me_p.global_position
	var cam := get_viewport().get_camera_3d()
	if cam != null:
		var f := -cam.global_basis.z
		if Vector2(f.x, f.z).length() > 0.01:
			_fwd = Vector2(f.x, f.z).normalized()
	var g: ShaderMaterial = _ground.material
	g.set_shader_parameter("me", Vector2(me.x, me.z))
	g.set_shader_parameter("fwd", _fwd)
	var mine: Color = me_p.hero.get("color", MOSS) if not me_p.hero.is_empty() else MOSS
	draw_polygon(PackedVector2Array([c, c + Vector2(-26, -46), c + Vector2(0, -53), c + Vector2(26, -46)]), PackedColorArray([Color(mine, 0.34), Color(mine, 0.0), Color(mine, 0.0), Color(mine, 0.0)]))   # what you see
	var caves = preload("res://ring_caves.gd").current
	if caves != null and caves.giant != null:   # the dragon overhead
		var way := PackedVector2Array()
		for k in range(0, caves.giant.pts.size(), 3):
			var m := _to_map(me, caves.giant.pts[k])
			if m.length() < R - 2.0:
				way.append(c + m)
			else:
				if way.size() > 1:
					draw_polyline(way, Color(0.85, 0.80, 0.66, 0.28), 5.0, true)
				way.clear()
		if way.size() > 1:
			draw_polyline(way, Color(0.85, 0.80, 0.66, 0.28), 5.0, true)
	# enemies: fainter when they are over or under you. The last few point the way from the rim
	var foes := get_tree().get_nodes_in_group("enemies")
	var few: bool = foes.size() <= LAST_FEW and main.round_active and main.to_spawn <= 0
	var bosses: Array = []
	dot()
	for e in foes:
		if not is_instance_valid(e) or e.dead or e.burrowed:
			continue
		var v := _to_map(me, e.global_position)
		var big: bool = e.is_boss() or e.rank == 2 or e.kind == "lantern" or e.variant == "thief"
		if big:
			bosses.append(e)
			continue
		var col := ELITE if e.rank == 1 else ENEMY
		if v.length() > R - 4.0:
			if few:
				_arrow(c, v.normalized(), 5.5, col)
			continue
		var near := absf(e.global_position.y - me.y) < 3.5
		var r := 3.4 if e.rank == 1 else 2.6
		if near:
			_dot(c + v, r + 1.0, Color(0, 0, 0, 0.55))
		_dot(c + v, r, col if near else Color(col, 0.45))
	# landmarks (pinned to the rim when out of range)
	_mark_eye(c + _pin(_to_map(me, main.ALTAR_POS)), 7.5, ALTAR)
	if main.merchant != null and is_instance_valid(main.merchant):
		var mp := c + _pin(_to_map(me, main.merchant.global_position))
		UI.coin(self, mp, 7.0, MERCHANT)
	for n in get_tree().get_nodes_in_group("proto_marks"):   # (prototypes.gd)
		_mark_diamond(c + _pin(_to_map(me, n.global_position)), 6.0, n.get_meta("map_mark"))
	var hp_pool = main.scenery.healing   # the healing pool: a cross, grey when it's dry
	var hc: Color = hp_pool.COL if hp_pool.open() else Color(0.5, 0.55, 0.52)
	var hp := c + _pin(_to_map(me, hp_pool.global_position))
	draw_circle(hp, 8.5, Color(hc, 0.9), true, -1.0, true)
	draw_circle(hp, 7.3, Color(0.02, 0.08, 0.06), true, -1.0, true)
	draw_rect(Rect2(hp - Vector2(4.8, 1.5), Vector2(9.6, 3.0)), hc)
	draw_rect(Rect2(hp - Vector2(1.5, 4.8), Vector2(3.0, 9.6)), hc)
	for e in bosses:   # on the rim when they're far, so you know where
		var v := _pin(_to_map(me, e.global_position))
		if e.variant == "thief":
			_mark_diamond(c + v, 6.5, Color(1.0, 0.8, 0.3))
			continue
		if e.kind == "lantern":
			UI.spore(self, c + v, 4.5, LANTERN)
			continue
		var main_one: bool = e.is_boss()
		var r := (8.5 if main_one else 6.5) * (1.0 + 0.07 * sin(_t * 6.0))
		draw_circle(c + v, r + 1.5, Color(BOSS.lightened(0.3), 0.9), true, -1.0, true)
		draw_circle(c + v, r, BOSS.darkened(0.55), true, -1.0, true)
		UI.skull(self, c + v, r * 0.72)
	# teammates, then you on top
	for p in Player.all_heroes(get_tree()):
		if p == me_p or not is_instance_valid(p):
			continue
		var v := _pin(_to_map(me, p.global_position))
		var col: Color = p.hero.get("color", Color.WHITE) if not p.hero.is_empty() else Color.WHITE
		draw_circle(c + v, 5.0, Color(0, 0, 0, 0.8))
		draw_circle(c + v, 3.8, col if not p.is_dead else Color(col, 0.35))
	var arrow := PackedVector2Array([c + Vector2(0, -8), c + Vector2(6, 6), c + Vector2(0, 3), c + Vector2(-6, 6)])
	draw_colored_polygon(arrow, Color(0, 0, 0, 0.85))
	var inner := PackedVector2Array([c + Vector2(0, -6), c + Vector2(4.4, 4.4), c + Vector2(0, 2), c + Vector2(-4.4, 4.4)])
	draw_colored_polygon(inner, mine)

func _pin(v: Vector2) -> Vector2:
	return v.normalized() * (R - 4.0) if v.length() > R - 4.0 else v

## The Watcher (the altar): an eye
func _mark_eye(at: Vector2, s: float, col: Color) -> void:
	for k: Array in [[s + 1.6, Color(0, 0, 0, 0.8)], [s, col]]:
		var line := PackedVector2Array()
		for i in 16:
			var a := i * TAU / 16.0
			line.append(at + Vector2(cos(a) * k[0], sin(a) * absf(sin(a)) * k[0] * 0.66))
		draw_colored_polygon(line, k[1])
	draw_colored_polygon(PackedVector2Array([at + Vector2(0, -s * 0.55), at + Vector2(s * 0.24, 0), at + Vector2(0, s * 0.55), at + Vector2(-s * 0.24, 0)]), Color(0.1, 0.03, 0.0))

func _mark_diamond(at: Vector2, s: float, col: Color) -> void:
	draw_colored_polygon(PackedVector2Array([at + Vector2(0, -s - 1.5), at + Vector2(s + 1.5, 0), at + Vector2(0, s + 1.5), at + Vector2(-s - 1.5, 0)]), Color(0, 0, 0, 0.8))
	draw_colored_polygon(PackedVector2Array([at + Vector2(0, -s), at + Vector2(s, 0), at + Vector2(0, s), at + Vector2(-s, 0)]), col)

## On the rim, pointing out
func _arrow(c: Vector2, way: Vector2, s: float, col: Color) -> void:
	var at := c + way * (R - 6.0)
	var side := Vector2(-way.y, way.x)
	draw_colored_polygon(PackedVector2Array([at + way * (s + 2.0), at - way * s * 0.7 + side * (s + 1.0), at - way * s * 0.7 - side * (s + 1.0)]), Color(0, 0, 0, 0.7))
	draw_colored_polygon(PackedVector2Array([at + way * s, at - way * s * 0.5 + side * s * 0.8, at - way * s * 0.5 - side * s * 0.8]), col)
