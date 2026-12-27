extends Button
## A menu button in the look of the game's signs (2026-12-27, title and pause menu): a dark panel with a round edge
## in its own colour, chunky lettering and, with `cap`, a little mushroom and a second line. The picked one lights
## up and reaches a bit further. Loaded by path.

const UI := preload("res://mush_ui.gd")
var say := ""
var sub := ""
var col := UI.MOSS        # its edge...
var lit_col := UI.GLOW    # ...and when picked
var px := 21
var cap := false
var middle := false       # lettering in the middle, not from the left
var _on := 0.0

static func make(p_say: String, wide: float, tall: float, p_px: int, p_col: Color, p_lit := UI.GLOW) -> Button:
	var b = load("res://mush_button.gd").new()
	b.say = p_say
	b.px = p_px
	b.col = p_col
	b.lit_col = p_lit
	b.custom_minimum_size = Vector2(wide, tall)
	for s in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
		b.add_theme_stylebox_override(s, StyleBoxEmpty.new())
	return b

func tell(p_sub: String) -> void:
	sub = p_sub
	queue_redraw()

func _ready() -> void:
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)
	button_down.connect(queue_redraw)
	button_up.connect(queue_redraw)
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)

func _process(delta: float) -> void:
	var to := 1.0 if has_focus() else 0.0
	if _on != to:
		_on = move_toward(_on, to, delta * 8.0)
		queue_redraw()

func _draw() -> void:
	var c := col.lerp(lit_col, _on)
	var r := Rect2(Vector2.ZERO, size + Vector2(0.0 if middle else 14.0 * _on, 0))
	var down := button_pressed or get_draw_mode() == DRAW_PRESSED
	var back := UI.PANEL.lerp(c.darkened(0.68 if down else 0.8), maxf(_on, 0.6 if cap else 0.0))
	UI.box(self, r, Color(c, lerpf(0.45, 1.0, _on)), int(minf(16.0, size.y * 0.29)), 2 + roundi(_on), roundi(12.0 * _on), lerpf(0.72, 0.93, _on), back)
	var ink := UI.CREAM.lerp(Color.WHITE, _on)
	var mid := size.y * 0.5
	if middle:
		UI.text(self, say, Vector2(size.x * 0.5, mid), UI.fit(say, px, size.x - 10.0), ink, 0, 4)
		return
	var x := 24.0
	if cap:
		UI.shroom(self, Vector2(32, mid + 4), Vector2(23, 18.4), c.darkened(0.25), 20.0, 5, 0.0, 4, 0.24, 1.0 + 0.08 * _on)
		x = 72.0
	UI.text(self, say, Vector2(x, mid - (8.0 if sub != "" else 0.0)), px, ink, -1, 5)
	if sub != "":
		UI.text(self, sub, Vector2(x, mid + 14), 13, c.lightened(0.5), -1, 3)
