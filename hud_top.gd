extends Control
## The top of the screen (2026-12-24): the round on a mushroom cap with how much of it is left on a bar under
## it, day or night and the weather on its left, your coins and kills on its right. hud.gd builds and fills it.

const UI := preload("res://mush_ui.gd")
const R := Vector2(74, 47)     # the cap: half its width, and its height
const CAP_Y := 57.0            # its underside
const H := 34.0                # the two panels beside it
var small := "ROUND"           # what the cap says
var big := "1"
var under := ""
var frac := -1.0               # how much of the round is done (< 0: no bar)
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
var _t := 0.0

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE

func _process(delta: float) -> void:
	_t += delta
	if not _shown.is_empty():
		if _shown[1] != big:
			_big_t = 1.0
		if _shown[7] != coins:
			_coin_t = 1.0
		if _shown[8] != kills:
			_kill_t = 1.0
	var moving := _coin_t > 0.0 or _kill_t > 0.0 or _big_t > 0.0 or alarm
	_coin_t = maxf(0.0, _coin_t - delta * 4.0)
	_kill_t = maxf(0.0, _kill_t - delta * 5.0)
	_big_t = maxf(0.0, _big_t - delta * 2.0)
	if absf(_bar - frac) > 0.002:
		_bar = lerpf(_bar, frac, minf(1.0, delta * 8.0)) if frac > 0.02 and _bar >= 0.0 else frac
		moving = true
	var now := [small, big, under, time, sky, night, roundf(arc * 200.0), coins, kills, alarm, key, set_go, ready_n]
	if moving or now != _shown:
		_shown = now
		queue_redraw()

func half_width() -> float:
	return R.x + 26.0 + maxf(_left_w(), _right_w())

func _left_w() -> float:
	return 62.0 + maxf(UI.wide(time, 17), UI.wide(sky, 11)) + 10.0
func _right_w() -> float:
	return 48.0 + UI.wide(str(coins), 20) + 34.0 + UI.wide(str(kills), 20) + 16.0

func _draw() -> void:
	var mid := size.x * 0.5
	var y := 34.0
	# left: the sky
	var lw := _left_w()
	var tint := Color(0.62, 0.72, 1.0) if night else UI.GOLD
	var l := Rect2(mid - R.x + 12.0 - lw, y - H * 0.5, lw, H)
	UI.box(self, l, Color(UI.MOSS, 0.55), 17, 2, 6)
	_sky(Vector2(l.position.x + 29, y + 9), tint)
	if sky != "":
		UI.text(self, time, Vector2(l.position.x + 56, y - 6), 17, tint.lightened(0.25), -1, 4)
		UI.text(self, sky, Vector2(l.position.x + 56, y + 9), 11, UI.SOFT, -1, 3)
	else:
		UI.text(self, time, Vector2(l.position.x + 56, y), 19, tint.lightened(0.25), -1, 4)
	# right: coins, kills
	var rw := _right_w()
	var r := Rect2(mid + R.x - 12.0, y - H * 0.5, rw, H)
	UI.box(self, r, Color(UI.MOSS, 0.55), 17, 2, 6)
	var x := r.position.x + 28.0
	UI.coin(self, Vector2(x, y), 9.5 + 2.5 * _coin_t)
	UI.text(self, str(coins), Vector2(x + 15, y), 20, UI.GOLD.lerp(Color.WHITE, _coin_t * 0.7), -1, 5)
	x += 15.0 + UI.wide(str(coins), 20) + 22.0
	UI.skull(self, Vector2(x, y), 9.5 + 2.0 * _kill_t)
	UI.text(self, str(kills), Vector2(x + 15, y), 20, UI.CREAM, -1, 5)
	# the round
	var c := Vector2(mid, CAP_Y)
	var cap: Color = Color(0.72, 0.12, 0.13) if alarm else UI.PURPLE
	UI.shroom(self, c, R, cap, 0.0, 7, 0.0, 4)
	UI.glow_rim(self, c, R, Color(1.0, 0.45, 0.35) if alarm else UI.GLOW, 0.75 + 0.25 * _big_t)
	var px := UI.fit(big, 31, 104.0)
	UI.text(self, small, c + Vector2(0, -36), 10, UI.CREAM, 0, 4)
	UI.text(self, big, c + Vector2(0, -17), int(px * (1.0 + 0.35 * _big_t)), Color(0.72, 1.0, 1.0), 0, 8)
	# what's left of it
	var ww := maxf(118.0, UI.wide(under, 13) + 26.0)
	var b := Rect2(mid - ww * 0.5, CAP_Y - 1.0, ww, 19.0)
	UI.box(self, b, Color(cap.lightened(0.35), 0.9), 9, 1, 0, 0.95)
	if _bar > 0.0:
		var f := b.grow(-2.0)
		UI.box(self, Rect2(f.position, Vector2(maxf(f.size.y, f.size.x * minf(_bar, 1.0)), f.size.y)), Color(0, 0, 0, 0), 8, 0, 0, 0.85, cap.lightened(0.08))
	UI.text(self, under, b.get_center(), 13, Color.WHITE, 0, 4)
	if key != "":
		_ready_line(Vector2(mid, CAP_Y + 39.0))

## Between rounds: the button that starts the next one, and with friends a mushroom for everyone who's ready
func _ready_line(c: Vector2) -> void:
	var team := ready_n.y > 1
	var say := ("READY!" if set_go else "READY UP") if team else "START NOW"
	var kw := maxf(24.0, UI.wide(key, 15) + 12.0)
	var w := 14.0 + kw + 9.0 + UI.wide(say, 16) + (12.0 + ready_n.y * 21.0 if team else 0.0) + 14.0
	var r := Rect2(c.x - w * 0.5, c.y - 16.0, w, 32.0)
	UI.box(self, r, Color(UI.SPORE if set_go else UI.GOLD, 0.9), 16, 2, 6, 0.95)
	var x := r.position.x + 14.0
	UI.key(self, Vector2(x + kw * 0.5, c.y), key, 15, UI.SPORE if set_go else UI.GOLD)
	x += kw + 9.0
	UI.text(self, say, Vector2(x, c.y), 16, UI.SPORE if set_go else UI.CREAM, -1, 4)
	x += UI.wide(say, 16) + 12.0
	for i in ready_n.y if team else 0:
		var on := i < ready_n.x
		UI.shroom(self, Vector2(x + 10.0, c.y + 5.0), Vector2(9, 11), Color(0.2, 0.75, 0.3) if on else Color(0.22, 0.22, 0.25), 7.0, 3)
		x += 21.0

## The sun or the moon on its way over
func _sky(c: Vector2, col: Color) -> void:
	var r := Vector2(19, 19)
	var pts := PackedVector2Array()
	for i in 21:
		var a := PI + PI * i / 20.0
		pts.append(c + Vector2(cos(a) * r.x, sin(a) * r.y))
	draw_polyline(pts, Color(UI.MOSS, 0.4), 2.0, true)
	var n := int(arc * 20.0)
	if n > 0:
		draw_polyline(pts.slice(0, n + 1), Color(col, 0.9), 2.5, true)
	var g := PI + PI * arc
	var at := c + Vector2(cos(g) * r.x, sin(g) * r.y)
	draw_circle(at, 9.0, Color(col, 0.2), true, -1.0, true)
	draw_circle(at, 5.5, col, true, -1.0, true)
	if night:
		draw_circle(at + Vector2(2.4, -1.6), 4.4, UI.PANEL, true, -1.0, true)
