extends Control
## The top of the screen (2026-12-28): the round on a plate in the middle with a bar for how much of it is done, and in
## the left corner your coins, kills and the clock with the weather, each on its own dark pill. hud.gd builds and fills it.

const UI := preload("res://mush_ui.gd")
const RED := Color(1.0, 0.45, 0.35)
var small := "ROUND"           # what comes before...
var big := "1"                 # ...the round
var under := ""
var frac := -1.0               # how much of the round is done (<= 0: no line)
var alarm := false             # few seconds left before the next round
var time := ""
var sky := ""                  # weather
var night := false
var arc := 0.0
var coins := 0
var kills := 0
var key := ""                  # between rounds: the ready button ("" = none)...
var set_go := false             # ...pressed...
var ready_n := Vector2i(0, 1)  # ...by how many of how many
var _coin_t := 0.0             # pops when they change
var _kill_t := 0.0
var _big_t := 0.0
var _shown := []
var _bar := 0.0

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE

func _process(delta: float) -> void:
	if not _shown.is_empty():
		if _shown[1] != big:
			_big_t = 1.0
		if _shown[7] != coins:
			_coin_t = 1.0
		if _shown[8] != kills:
			_kill_t = 1.0
	var moving := _coin_t > 0.0 or _kill_t > 0.0 or _big_t > 0.0
	_coin_t = maxf(0.0, _coin_t - delta * 4.0)
	_kill_t = maxf(0.0, _kill_t - delta * 5.0)
	_big_t = maxf(0.0, _big_t - delta * 2.0)
	if absf(_bar - frac) > 0.002:
		_bar = lerpf(_bar, frac, minf(1.0, delta * 8.0)) if frac > 0.02 and _bar >= 0.0 else frac
		moving = true
	var now := [small, big, under, time, sky, night, roundf(arc * 60.0), coins, kills, alarm, key, set_go, ready_n]
	if moving or now != _shown:
		_shown = now
		queue_redraw()

func _ink() -> Color:
	return (RED if alarm else UI.CREAM).lerp(Color(0.72, 1.0, 1.0), _big_t)
func _what() -> String:
	return under.to_upper()
func _soft() -> Color:
	return RED.lightened(0.3) if alarm else UI.CREAM.darkened(0.08)
func _clock() -> Color:
	return Color(0.62, 0.72, 1.0) if night else UI.GOLD

## A dark pill with an icon and a number; gives back where it ends
func _chip(at: Vector2, icon: String, s: String, px: int, col: Color, edge: Color, pop := 0.0) -> float:
	var tall := px * 1.7
	var w := tall + UI.wide(s, px) + px * 0.65
	UI.box(self, Rect2(at, Vector2(w, tall)), Color(edge, 0.55), int(tall * 0.5), 2, 0, 0.82)
	var c := at + Vector2(tall * 0.55, tall * 0.5)
	var r := px * (0.52 + 0.14 * pop)
	match icon:
		"coin": UI.coin(self, c, r)
		"skull": UI.skull(self, c, r)
		"sky": _sky(c, _clock())
	UI.text(self, s, at + Vector2(tall * 1.02, tall * 0.5), px, col.lerp(Color.WHITE, pop * 0.6), -1, 0)
	return at.x + w

func _draw() -> void:
	var m := size.x * 0.5
	var x := _chip(Vector2(20, 18), "coin", str(coins), 21, UI.GOLD, UI.GOLD, _coin_t)
	_chip(Vector2(x + 8, 18), "skull", str(kills), 21, UI.CREAM, UI.SOFT, _kill_t)
	_chip(Vector2(20, 61), "sky", time + ("   " + sky if sky != "" else ""), 13, UI.SOFT, UI.DIM)
	var s := (small + " " + big).strip_edges()
	UI.box(self, Rect2(m - 118, 14, 236, 62), Color(RED if alarm else UI.GLOW, 0.8), 16, 2, 8, 0.86)
	UI.text(self, s, Vector2(m, 34), int(25 * (1.0 + 0.2 * _big_t)), _ink(), 0, 0)
	if _bar > 0.0:
		UI.bar(self, Rect2(m - 102, 53, 204, 14), minf(_bar, 1.0), 0.0, UI.GLOW.darkened(0.15), 0, Color(1, 1, 1, 0.18))
		UI.text(self, _what(), Vector2(m, 60), 12, Color.WHITE, 0, 4)
	else:
		UI.text(self, _what(), Vector2(m, 60), 14, _soft(), 0, 0)
	if key != "":
		_ready_line(Vector2(m, 98))

## Between rounds: the button that starts the next one, and with friends a mushroom for everyone who's ready
func _ready_line(c: Vector2) -> void:
	var team := ready_n.y > 1
	var say := ("READY!" if set_go else "READY UP") if team else "START NOW"
	var col := UI.SPORE if set_go else UI.GOLD
	var kw := maxf(22.0, UI.wide(key, 14) + 12.0)
	var w := kw + 9.0 + UI.wide(say, 15) + (12.0 + ready_n.y * 21.0 if team else 0.0)
	var x := c.x - w * 0.5
	UI.key(self, Vector2(x + kw * 0.5, c.y), key, 14, col)
	x += kw + 9.0
	UI.text(self, say, Vector2(x, c.y), 15, UI.SPORE if set_go else UI.CREAM, -1, 5)
	x += UI.wide(say, 15) + 12.0
	for i in ready_n.y if team else 0:
		UI.shroom(self, Vector2(x + 10.0, c.y + 5.0), Vector2(9, 11), Color(0.2, 0.75, 0.3) if i < ready_n.x else Color(0.22, 0.22, 0.25), 7.0, 3)
		x += 21.0

## The sun or the moon, and round it how much of the day or night has gone by
func _sky(at: Vector2, col: Color) -> void:
	draw_circle(at, 9.0, Color(0.02, 0.015, 0.03, 0.7), true, -1.0, true)
	draw_circle(at, 4.5, col, true, -1.0, true)
	if night:
		draw_circle(at + Vector2(2.0, -1.4), 3.7, Color(0.03, 0.03, 0.06), true, -1.0, true)
	if arc > 0.02:
		draw_arc(at, 8.0, -PI * 0.5, -PI * 0.5 + TAU * arc, 24, Color(col, 0.85), 2.0, true)
