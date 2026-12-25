extends Control
## Your hero at the bottom of the screen (2026-12-24): level on a mushroom in the hero's colour, health with its
## number on it, and experience right under it. hud.gd builds and fills it (the bars are its own HudBars).

const UI := preload("res://mush_ui.gd")
var who := ""
var level := 1
var col := UI.MOSS
var hp := 1.0
var hp_max := 1.0
var xp := 0.0           # share of the way to the next level
var _t := 0.0
var _up := 0.0          # just levelled up
var _hit := 0.0
var _shown := []
var _was_hp := -1.0

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE

func low() -> bool:
	return hp > 0.0 and hp < hp_max * 0.3

func _process(delta: float) -> void:
	_t += delta
	if not _shown.is_empty() and _shown[0] == who and _shown[1] < level:
		_up = 1.0
	if hp < _was_hp - 0.5:
		_hit = 1.0
	_was_hp = hp
	var now := [who, level, col, ceili(hp), ceili(hp_max)]
	if _up > 0.0 or _hit > 0.0 or low() or now != _shown:
		_shown = now
		queue_redraw()
	_up = maxf(0.0, _up - delta * 1.2)
	_hit = maxf(0.0, _hit - delta * 4.0)

func _draw() -> void:
	var beat := 0.5 + 0.5 * sin(_t * 7.0) if low() else 0.0
	var edge := col.lerp(Color(1.0, 0.25, 0.22), maxf(beat, _hit))
	UI.box(self, Rect2(34, 6, size.x - 34, size.y - 6), Color(edge, 0.7 + 0.3 * maxf(beat, _hit)), 20, 2, 7 + int(8.0 * maxf(beat, _hit)))
	UI.text(self, who, Vector2(92, 21), UI.fit(who, 16, size.x - 230), col.lightened(0.45), -1, 4)
	# the level, on its mushroom
	var at := Vector2(43, 46)
	if _up > 0.0:
		draw_circle(at - Vector2(0, 14), 42.0 + 26.0 * (1.0 - _up), Color(col.lightened(0.4), 0.35 * _up), true, -1.0, true)
	var R := Vector2(42, 38)
	UI.shroom(self, at, R, col.lerp(col.darkened(0.45), 0.55), 34.0, 6, -0.05, 6, 0.3, 1.0 + 0.18 * _up)
	UI.glow_rim(self, at, R, col.lightened(0.35), 0.5 + 0.5 * _up)
	UI.text(self, str(level), at + Vector2(0, -16), UI.fit(str(level), 27, 50.0), Color.WHITE, 0, 8)

## Over the health bar (hud.gd draws the bar as a child, then this)
func number(on: CanvasItem, at: Vector2) -> void:
	UI.text(on, "%d / %d" % [ceili(maxf(0.0, hp)), int(hp_max)], at, 16, Color(1, 0.97, 0.95), 0, 5)
