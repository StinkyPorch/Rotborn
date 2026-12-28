extends Control
## The top of the screen (2026-12-28): one plaque. Coins and kills on its left, how many are left and the clock on its
## right, and in the middle the round in a medal whose ring fills as the round gets done. hud.gd builds and fills it.

const UI := preload("res://mush_ui.gd")
const RED := Color(1.0, 0.45, 0.35)
const DARK := Color(0.03, 0.025, 0.055)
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

## The medal: a ring round the round, filling as it gets done
func _ring_bar(c: Vector2, r: float, wide: float) -> void:
	draw_circle(c, r + wide * 0.5 + 3.0, Color(DARK, 0.92), true, -1.0, true)
	draw_arc(c, r, 0, TAU, 64, Color(1, 1, 1, 0.14), wide, true)
	if _bar > 0.0:
		for z: Array in [[wide + 6.0, 0.16], [wide, 1.0]]:
			draw_arc(c, r, -PI * 0.5, -PI * 0.5 + TAU * minf(_bar, 1.0), 64, Color(UI.GLOW, z[1]), z[0], true)
	elif alarm or key != "":
		draw_arc(c, r, 0, TAU, 64, Color(RED if alarm else UI.GOLD, 0.9), wide, true)

func _draw() -> void:
	var m := size.x * 0.5
	UI.box(self, Rect2(m - 250, 18, 500, 42), Color(UI.MOSS, 0.75), 21, 2, 6, 0.86)
	UI.coin(self, Vector2(m - 226, 39), 10.0 + 2.0 * _coin_t)
	UI.text(self, str(coins), Vector2(m - 210, 39), 20, UI.GOLD, -1, 0)
	UI.skull(self, Vector2(m - 136, 39), 10.0 + 2.0 * _kill_t)
	UI.text(self, str(kills), Vector2(m - 120, 39), 20, UI.CREAM, -1, 0)
	UI.text(self, _what(), Vector2(m + 104, 39), UI.fit(_what(), 16, 104), _soft(), 0, 0)
	_sky(Vector2(m + 178, 39), _clock())
	UI.text(self, time, Vector2(m + 192, 39), 16, UI.SOFT, -1, 0)
	_ring_bar(Vector2(m, 41), 33, 6)
	UI.text(self, "ROUND" if big != "READY" else "GET", Vector2(m, 23), 10, UI.SOFT, 0, 0)
	UI.text(self, big, Vector2(m, 45), UI.fit(big, int(31 * (1.0 + 0.25 * _big_t)), 52), _ink(), 0, 0)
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
