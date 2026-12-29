extends Control
## Your hero at the bottom of the screen (2026-12-27, "slim"): the level in a ring of the hero's colour next to a thin
## health bar with its number, experience under it. No panel. hud.gd builds and fills it (the bars are its HudBars).

const UI := preload("res://mush_ui.gd")
const RED := Color(1.0, 0.25, 0.22)
const AT := Vector2(22, 24)    # the middle of the level's ring
const R := 19.0
var level := 1
var who := 0             # which hero: a new one is no level up
var col := UI.MOSS
var hp := 1.0
var hp_max := 1.0
var bar := Rect2()       # where the health bar is
var _t := 0.0
var _up := 0.0           # just levelled up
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
	var now := [who, level, col, ceili(hp - 0.01), ceili(hp_max - 0.01)]
	if _up > 0.0 or _hit > 0.0 or low() or now != _shown:
		_shown = now
		queue_redraw()
	_up = maxf(0.0, _up - delta * 1.2)
	_hit = maxf(0.0, _hit - delta * 4.0)

func _draw() -> void:
	var hot := maxf(0.5 + 0.5 * sin(_t * 7.0) if low() else 0.0, _hit)
	if hot > 0.0:   # hit, or nearly dead: the bar glows red
		UI.box(self, bar.grow(2), Color(RED, hot), 11, 2, 6 + int(10.0 * hot), 0.0)
	if _up > 0.0:
		draw_circle(AT, R + 26.0 * (1.0 - _up), Color(col.lightened(0.4), 0.4 * _up), true, -1.0, true)
	draw_circle(AT, R, Color(0.012, 0.025, 0.028, 0.92), true, -1.0, true)
	draw_arc(AT, R - 1.0, 0, TAU, 40, col.lerp(Color.WHITE, _up), 2.5 + 1.5 * _up, true)
	UI.text(self, str(level), AT, int(UI.fit(str(level), 18, 28.0) * (1.0 + 0.3 * _up)), Color.WHITE, 0, 5)

## Over the health bar (hud.gd draws the bar as a child, then this)
func number(on: CanvasItem, at: Vector2) -> void:
	UI.text(on, "%d / %d" % [ceili(maxf(0.0, hp - 0.01)), ceili(hp_max - 0.01)], at, 13, Color(1, 0.97, 0.95), 0, 5)
