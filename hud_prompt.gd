extends Control
## What you can do right here (2026-12-28): one or two short lines on a small plate under the middle of the screen.
## {key} in the text is drawn as the button to press. main.gd fills it.

const UI := preload("res://mush_ui.gd")
var key := "E"
var text := "":
	set(v):
		if v != text:
			text = v
			queue_redraw()
var _was := ""

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE

func _process(_delta: float) -> void:
	if key != _was:
		_was = key
		queue_redraw()

func _draw() -> void:
	if text == "":
		return
	var rows := text.split("\n")
	var w := 0.0
	for r in rows:
		w = maxf(w, _wide(r))
	var tall := 12.0 + 28.0 * rows.size()
	UI.box(self, Rect2(-w * 0.5 - 20.0, 0, w + 40.0, tall), Color(UI.GOLD, 0.75), 16, 2, 6, 0.88)
	for i in rows.size():
		var y := 20.0 + 28.0 * i
		var x := -_wide(rows[i]) * 0.5
		var bits := rows[i].split("{key}")
		for j in bits.size():
			if j > 0:
				var kw := _key_wide()
				UI.key(self, Vector2(x + kw * 0.5, y), key, 15, UI.GOLD)
				x += kw + 9.0
			var s := bits[j].strip_edges()
			if s != "":
				UI.text(self, s, Vector2(x, y), 17, UI.CREAM, -1, 0)
				x += UI.wide(s, 17) + 9.0

func _key_wide() -> float:
	return maxf(24.0, UI.wide(key, 15) + 12.0)

func _wide(row: String) -> float:
	var w := -9.0
	var bits := row.split("{key}")
	for j in bits.size():
		w += _key_wide() + 9.0 if j > 0 else 0.0
		var s := bits[j].strip_edges()
		w += UI.wide(s, 17) + 9.0 if s != "" else 0.0
	return w
