extends Control
## Draws the signs of world_sign.gd over the game (hud.gd builds it, under the rest of the HUD)

const UI := preload("res://mush_ui.gd")
const SIGN := preload("res://world_sign.gd")
const TOP := 108.0      # signs right overhead stay under the round...
const READ := 9.0       # what to do there shows from this near: further off its name is enough
const SIDE := 12.0      # ...and inside the edges
var main: Node
var _had := false

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE

func _process(_delta: float) -> void:
	var any := get_tree().get_node_count_in_group(SIGN.GROUP) > 0
	if any or _had:
		queue_redraw()
	_had = any

func _draw() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or main == null or main.player == null:
		return
	var me: Vector3 = main.hud_hero().global_position
	var back := get_global_transform().affine_inverse()
	var list := []
	for s in get_tree().get_nodes_in_group(SIGN.GROUP):
		if s.title == "" or not s.is_visible_in_tree() or cam.is_position_behind(s.global_position):
			continue
		var d := me.distance_to(s.global_position)
		if d < s.far:
			list.append([d, s])
	list.sort_custom(func(a, b): return a[0] > b[0])   # (the nearest last, on top)
	for e in list:
		var at: Vector2 = back * cam.unproject_position(e[1].global_position)
		if at.x < -60.0 or at.x > size.x + 60.0 or at.y > size.y + 40.0:
			continue
		var fade := clampf((e[1].far - e[0]) / 3.0, 0.0, 1.0)
		if e[1].bare:
			_name(e[1], at, fade)
		elif e[0] <= e[1].near:
			_plate(e[1], at, fade, e[0] < READ or e[1].k >= 0.0)
		else:
			_tag(e[1], at, e[0], fade)

## Friends: a name in their colour, what they play under it, their health if asked
func _name(s, at: Vector2, a: float) -> void:
	at.y = maxf(at.y, TOP)
	UI.text(self, s.title, at - Vector2(0, 20.0 if s.line != "" else 8.0), 16, Color(s.col.lerp(Color.WHITE, 0.45), a), 0, 6)
	if s.line != "":
		UI.text(self, s.line, at - Vector2(0, 4), 11, Color(UI.SOFT, a), 0, 5)
	if s.k >= 0.0:
		UI.bar(self, Rect2(at.x - 36.0, at.y + 7.0, 72.0, 6.0), s.k, 0.0, Color(0.9, 0.2, 0.26), 0, Color(1, 1, 1, 0.25))

## Far off: its badge and how far it is
func _tag(s, at: Vector2, d: float, a: float) -> void:
	var far := "%d m" % roundi(d)
	var w := UI.wide(far, 12) + (32.0 if s.icon != "" else 16.0)
	at.x = clampf(at.x, w * 0.5 + SIDE, size.x - w * 0.5 - SIDE)
	at.y = maxf(at.y, TOP)
	var r := Rect2(at.x - w * 0.5, at.y - 24.0, w, 20.0)
	UI.box(self, r, Color(s.col, 0.8 * a), 10, 1, 0, 0.8 * a)
	if s.icon != "":
		_icon(s.icon, r.position + Vector2(13, 10), 6.5, s.col.lightened(0.3), a)
	UI.text(self, far, Vector2(r.end.x - 8.0, r.get_center().y), 12, Color(UI.CREAM, a), 1, 0)

func _plate(s, at: Vector2, a: float, all: bool) -> void:
	var line: String = s.line if all else ""
	var head: String = s.title.to_upper()
	var ink: Color = s.col.lerp(Color.WHITE, 0.5)
	var badge: float = 32.0 if s.icon != "" else 0.0
	var tall := 27.0 + (15.0 if line != "" else 0.0) + (11.0 if s.k >= 0.0 else 0.0)
	var w := maxf(UI.wide(head, 15), UI.wide(line, 12)) + 24.0 + badge
	at.x = clampf(at.x, w * 0.5 + SIDE, size.x - w * 0.5 - SIDE)
	at.y = maxf(at.y, TOP + tall)
	var r := Rect2(roundf(at.x - w * 0.5), roundf(at.y - tall - 10.0), w, tall)
	# the little point under it
	draw_colored_polygon(PackedVector2Array([Vector2(at.x - 8, r.end.y - 1), Vector2(at.x + 8, r.end.y - 1), Vector2(at.x, r.end.y + 8)]), Color(s.col, 0.9 * a))
	UI.box(self, r, Color(s.col, 0.95 * a), 13, 2, 7, 0.88 * a)
	var x := r.position.x + 12.0 + badge
	if s.icon != "":
		var c := Vector2(r.position.x + 22.0, r.position.y + (tall - (9.0 if s.k >= 0.0 else 0.0)) * 0.5)
		draw_circle(c, 11.5, Color(s.col.darkened(0.55), a), true, -1.0, true)
		draw_arc(c, 11.5, 0, TAU, 32, Color(s.col, a), 1.5, true)
		_icon(s.icon, c, 7.5, ink, a)
	UI.text(self, head, Vector2(x, r.position.y + 14.0), 15, Color(ink, a), -1, 0)
	if line != "":
		UI.text(self, line, Vector2(x, r.position.y + 30.0), 12, Color(UI.CREAM, a), -1, 0)
	if s.k >= 0.0:
		UI.bar(self, Rect2(r.position.x + 13.0, r.end.y - 13.0, w - 26.0, 6.0), s.k, 0.0, Color(s.col.lightened(0.15), a), 0, Color(1, 1, 1, 0.16 * a))

func _icon(what: String, c: Vector2, r: float, ink: Color, a: float) -> void:
	ink.a = a
	match what:
		"skull":
			UI.skull(self, c, r, ink)
		"coin":
			UI.coin(self, c, r)
		"plus":
			draw_rect(Rect2(c - Vector2(r * 0.28, r * 0.85), Vector2(r * 0.56, r * 1.7)), ink)
			draw_rect(Rect2(c - Vector2(r * 0.85, r * 0.28), Vector2(r * 1.7, r * 0.56)), ink)
		"heart":
			var p := PackedVector2Array()
			for i in 28:
				var t := i * TAU / 28.0
				p.append(c + Vector2(16.0 * pow(sin(t), 3.0), -(13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t))) * r / 16.0)
			draw_colored_polygon(p, ink)
		"star":
			var p := PackedVector2Array()
			for i in 8:
				p.append(c + Vector2.from_angle(i * TAU / 8.0 - PI * 0.5) * r * (1.05 if i % 2 == 0 else 0.42))
			draw_colored_polygon(p, ink)
		"flag":
			draw_line(c + Vector2(-r * 0.5, -r * 0.9), c + Vector2(-r * 0.5, r * 0.9), ink, maxf(1.5, r * 0.2), true)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.45, -r * 0.9), c + Vector2(r * 0.8, -r * 0.4), c + Vector2(-r * 0.45, r * 0.15)]), ink)
