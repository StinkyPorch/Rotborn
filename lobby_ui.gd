extends "res://fungal_ui.gd"
## The co-op lobby's look (2026-12-22), drawn in code. Loaded by path from menus.gd. Modes:
##   "card"  - one player's spot: a mossy panel with their hero on a toadstool. Vines climb its
##             sides and mushrooms sprout on top once they're ready. Empty spots show a sprout.
##   "roots" - glowing mycelium under the cards: a root from each spot to one shared thread that
##             runs to the middle. A player's root lights up and pulses when they're ready.
##   "frame" - vines and mushrooms growing over the edge of the whole panel

var cards: Array = []          # "roots": the cards it hangs from
var taken := false
var ready_on := false
var accent := Color(0.56, 0.8, 0.36)
var _lit := 0.0                # eases to 1 while ready
var _grown := 0.0              # eases to 1 while someone stands here
var _hero_id := ""
var _peer := 0
var _view_due := 0.0
var _preview: ModelPreview
var _name: Label
var _hero_name: Label
var _state: Label

const CARD := Vector2(226, 330)
const BARK := Color(0.035, 0.06, 0.03, 0.9)

func _ready() -> void:
	super()
	redraw_hz = 30.0
	_due = get_index() * 0.008   # (the four spots take turns)
	if mode == "card":
		custom_minimum_size = CARD
		_preview = ModelPreview.new()
		_preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_preview)
		_preview.position = Vector2(8, 10)
		_preview.size = Vector2(CARD.x - 16, 228)
		_preview.on_toadstool(Color(0.55, 0.07, 0.05))
		_name = _line(240, 20, Color(0.93, 0.96, 0.88))
		_hero_name = _line(267, 16, MOSS)
		_state = _line(294, 15, MOSS)
		set_player(0, {})
	elif mode == "roots":
		custom_minimum_size = Vector2(0, 38)

func _line(y: float, size_px: int, col: Color) -> Label:
	var l := Label.new()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.add_theme_font_size_override("font_size", size_px)
	l.add_theme_color_override("font_color", col)
	l.position = Vector2(10, y)
	l.size = Vector2(CARD.x - 20, 26)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	return l

## Who stands here: peer id 0 for nobody. e is their entry in Net.lobby.
func set_player(peer: int, e: Dictionary) -> void:
	var was_ready := ready_on and _peer == peer
	if peer != _peer:
		_grown = 0.0
		_lit = 0.0
	_peer = peer
	taken = peer != 0
	_preview.visible = taken
	_name.visible = taken
	if not taken:
		ready_on = false
		_hero_id = ""
		_hero_name.text = "Open spot"
		_hero_name.add_theme_color_override("font_color", Color(MOSS, 0.55))
		_state.text = "Waiting for a friend"
		_state.add_theme_color_override("font_color", Color(0.75, 0.8, 0.7, 0.5))
		return
	var id := str(e.get("hero", ""))
	var hd: Dictionary = Heroes.data(id) if Heroes.ids().has(id) else {}
	accent = hd.get("color", MOSS)
	_name.text = str(e.get("name", "Player")) + ("  (you)" if peer == Net.my_id() else "")
	_hero_name.text = str(hd.get("name", "Choosing a hero"))
	_hero_name.add_theme_color_override("font_color", accent)
	if id != _hero_id:   # (only when it changes: building a hero takes a moment)
		_hero_id = id
		if hd.is_empty():
			_preview.clear()
		else:
			_preview.show_hero(Heroes.look(id), hd["weapon"], hd.get("hat", Color(0, 0, 0, 0)), hd.get("gear", {}), false)
	ready_on = bool(e.get("ready", false))
	_state.text = "Host" if peer == 1 else ("Ready" if ready_on else "Not ready yet")
	_state.add_theme_color_override("font_color", MOSS.lightened(0.45) if ready_on else Color(0.75, 0.78, 0.7, 0.75))
	if ready_on and not was_ready:
		_preview.cheer()

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_lit = move_toward(_lit, 1.0 if ready_on else 0.0, delta * 1.4)
	_grown = move_toward(_grown, 1.0 if taken else 0.0, delta * 1.1)
	super(delta)
	if mode == "card" and taken:   # the hero is redrawn 30 times a second too
		_view_due -= delta
		if _view_due <= 0.0:
			_view_due = maxf(_view_due + 1.0 / 30.0, 0.0)
			_preview.viewport.render_target_update_mode = SubViewport.UPDATE_ONCE

func _draw() -> void:
	match mode:
		"card": _draw_card()
		"roots": _draw_roots()
		"frame": _draw_frame()

func _draw_card() -> void:
	var breathe := 0.5 + 0.5 * sin(_t * 1.6 + get_index())
	var k := 1.0 - pow(1.0 - _lit, 3.0)
	var sb := StyleBoxFlat.new()
	sb.bg_color = BARK.lerp(Color(0.07, 0.13, 0.05, 0.94), k) if taken else Color(BARK, 0.55)
	sb.border_color = Color(MOSS, 0.2).lerp(MOSS.lightened(0.15), k)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(14)
	sb.shadow_color = Color(MOSS, 0.22 * k * (0.6 + 0.4 * breathe))
	sb.shadow_size = 14
	draw_style_box(sb, Rect2(Vector2.ZERO, size))
	if not taken:   # a little sprout in a ring of spores
		var c := Vector2(size.x * 0.5, 150)
		for i in 14:
			var a := i * TAU / 14.0 + _t * 0.15
			draw_circle(c + Vector2(cos(a) * 52.0, sin(a) * 52.0), 2.2, Color(MOSS, 0.18 + 0.3 * (0.5 + 0.5 * sin(_t * 2.0 + i))))
		_mushroom(c + Vector2(0, 24), 1.7 + 0.08 * breathe, Color(0.3, 0.42, 0.26), 0.4)
		return
	draw_circle(Vector2(size.x * 0.5, 130), 80.0, Color(accent, 0.05 + 0.05 * k))   # a soft light behind the hero
	draw_circle(Vector2(size.x * 0.5, 130), 58.0, Color(accent, 0.05 + 0.05 * k))
	draw_line(Vector2(28, 237), Vector2(size.x - 28, 237), Color(MOSS, 0.25), 1.0)
	for side in 2:   # vines up both edges
		var pts := PackedVector2Array()
		for i in 34:
			var u := float(i) / 33.0
			var x := 3.0 + sin(u * 9.0 + side * 2.0 + _t * 0.4) * 3.0
			pts.append(Vector2(x if side == 0 else size.x - x, lerpf(size.y - 12.0, 26.0 + 36.0 * side, u)))
		_vine(pts, _grown * (0.45 + 0.55 * k), 2.2, 6, side)
	var spots := [[24.0, 0.85, 0], [46.0, 0.55, 1], [size.x - 30.0, 0.75, 2]]
	for i in spots.size():   # mushrooms pop up along the top when they're ready
		var g := clampf(k * 1.8 - i * 0.3, 0.0, 1.0)
		_mushroom(Vector2(spots[i][0], 3), spots[i][1] * g * (1.0 + 0.25 * sin(g * PI)), CAPS[spots[i][2]], 0.6 + 0.6 * breathe)

func _draw_roots() -> void:
	var y := size.y - 10.0
	var mid := size.x * 0.5
	for i in cards.size():
		var card: Control = cards[i]
		var x := card.position.x + card.size.x * 0.5
		var pts := PackedVector2Array()
		for j in 40:   # down from the card, then along to the middle
			var u := float(j) / 39.0
			var px := lerpf(x, mid, smoothstep(0.12, 1.0, u))
			pts.append(Vector2(px + sin(u * 11.0 + i) * 2.0, lerpf(0.0, y, smoothstep(0.0, 0.4, u)) + sin(u * 17.0 + i * 2.0) * 2.5 * u * (1.0 - u) * 4.0))
		var lit: float = card._lit
		if lit > 0.0:
			draw_polyline(pts, Color(MOSS, 0.16 * lit), 9.0, true)
		draw_polyline(pts, Color(0.2, 0.3, 0.14, 0.7).lerp(MOSS.lightened(0.25), lit), 2.0, true)
		if lit > 0.5:
			for p in 3:   # pulses of light running to the middle
				var at := fmod(_t * 0.45 + p / 3.0 + i * 0.13, 1.0) * 38.0
				var q := pts[int(at)].lerp(pts[int(at) + 1], fmod(at, 1.0))
				draw_circle(q, 6.0, Color(MOSS.lightened(0.5), 0.2))
				draw_circle(q, 2.6, Color(0.93, 1.0, 0.82))

## (a mushroom only just sprouting is too small to fill in: it printed an error every frame)
func _mushroom(base: Vector2, s: float, cap: Color, glow: float) -> void:
	if s > 0.06:
		super(base, s, cap, glow)

func _draw_frame() -> void:
	var grow := clampf(_t / 2.0, 0.0, 1.0)
	var breathe := 0.5 + 0.5 * sin(_t * 1.4)
	for side in 2:   # from each top corner: one vine along the top, one down the side
		var top := PackedVector2Array()
		var down := PackedVector2Array()
		for i in 44:
			var u := float(i) / 43.0
			var tx := u * size.x * 0.27
			top.append(Vector2(tx if side == 0 else size.x - tx, 2.0 + sin(u * 12.0 + _t * 0.4 + side) * 4.0))
			var dx := 2.0 + sin(u * 10.0 + _t * 0.5 + side * 2.0) * 4.0
			down.append(Vector2(dx if side == 0 else size.x - dx, u * size.y * (0.5 if side == 0 else 0.68)))
		_vine(top, grow, 3.0, 5, side)
		_vine(down, grow, 3.0, 5, side + 1)
		var s := -1.0 if side == 1 else 1.0
		var x0 := size.x if side == 1 else 0.0
		_mushroom(Vector2(x0 + s * 16.0, 14), 1.9 * grow, CAPS[0], 0.6 + 0.4 * breathe)
		_mushroom(Vector2(x0 + s * 46.0, 8), 1.2 * grow, CAPS[1 + side], 0.6 + 0.4 * breathe)
		_mushroom(Vector2(x0 + s * 20.0, size.y + 2.0), 1.3 * grow, CAPS[2 - side], 0.6 + 0.4 * breathe)
