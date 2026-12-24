extends Control
## The dot in the middle of the screen: where the camera looks, and so which way your moves go
## (attacks pick the nearest enemy themselves). Colour, size and on / off are in Settings > Interface.
## preview = true: the sample shown in Settings, on a strip of dark to light.

var preview := false
var main: Node

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_to_group("crosshair")
	if preview:
		custom_minimum_size = Vector2(240, 40)
	else:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	set_process(not preview)
	resized.connect(queue_redraw)

func _process(_delta: float) -> void:   # only while you're playing: not over cards, menus or the end screen
	visible = not get_tree().paused and main != null and not main.game_over and not (main.menu != null and main.menu.visible)

func _draw() -> void:
	if preview:
		for i in 24:
			var k := i / 23.0
			draw_rect(Rect2(size.x * i / 24.0, 0, size.x / 24.0 + 1.0, size.y), Color(0.05, 0.08, 0.08).lerp(Color(0.75, 0.78, 0.7), k))
	if not Settings.get_value("crosshair"):
		return
	var c: Color = Settings.get_value("crosshair_color")
	var r := clampf(float(Settings.get_value("crosshair_size")), 2.0, 24.0) * 0.5
	var at := size * 0.5
	# a faint rim in the opposite shade, so a black dot still shows in the dark
	var rim := Color(1, 1, 1, 0.55) if c.get_luminance() < 0.45 else Color(0, 0, 0, 0.55)
	draw_circle(at, r + 1.0, rim, true, -1.0, true)
	draw_circle(at, r, c, true, -1.0, true)
