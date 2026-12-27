extends Control
## A round ability slot by the hero plate: Q, Shift or Ctrl (2026-12-22). The move's own icon, a
## keycap with its button, its name below. While it recharges: dimmed, a dark wedge that shrinks
## clockwise and the seconds left. Ready again: a flash, a ring that bursts out and a soft chime.
## Pressed too early: it shakes its head in red with a dull click.

const UI := preload("res://mush_ui.gd")
var accent := Color.WHITE
var icon := ""            # hero id + slot: "delver0" (Shift), "delver1" (Ctrl), "delver2" (Q)
var key := "Q"            # (the controller's button after controller input, like the prompts)
var name_size := 12      # 0: no name
var name_width := 78.0    # room for the name (long ones are set smaller)
var chime := true
var _name := ""
var _secs := 0.0
var _full := 1.0
var _active := false
var _t := 0.0
var _flash := 0.0
var _deny := 0.0
var _was := ""            # whose slot it showed: a change of hero is no "ready" flash

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

## info: name, secs (left), full (whole cooldown), active, denied (seconds since pressed too early, < 0: no)
func set_state(info: Dictionary, icon_id: String, who: int) -> void:
	var tag := "%s|%d" % [icon_id, who]
	var secs: float = info["secs"]
	if tag == _was:
		if _secs > 0.0 and secs <= 0.0:
			_flash = 1.0
			if chime:
				_sound("powerup", -17.0, 1.9)
		if info["denied"] and _deny <= 0.0 and secs > 0.0:
			_deny = 1.0
			if chime:
				_sound("hit", -14.0, 0.45)
	else:
		_flash = 0.0
		_deny = 0.0
	_was = tag
	icon = icon_id
	_name = info["name"]
	_secs = secs
	_full = maxf(info["full"], 0.01)
	_active = info["active"]

func _sound(s: String, db: float, pitch: float) -> void:
	var q: bool = Net.quiet   # (yours alone)
	Net.quiet = true
	Sfx.play(s, db, pitch)
	Net.quiet = q

func _process(delta: float) -> void:
	_t += delta
	_flash = maxf(0.0, _flash - delta * 1.8)
	_deny = maxf(0.0, _deny - delta * 3.0)
	# 30 times a second is plenty for its slow pulse and the recharge wedge, a flash or a head-shake gets 60;
	# anything that changes what it says shows at once (240 fps: drawing three of these took 0.3 ms a frame)
	_due -= delta
	var now := [icon, key, _name, _active, _secs <= 0.0, ceili(_secs)]
	if _due <= 0.0 or now != _shown:
		_due = 1.0 / (60.0 if _flash > 0.0 or _deny > 0.0 else 30.0)
		_shown = now
		queue_redraw()

var _due := 0.0
var _shown := []

func _draw() -> void:
	var c := size * 0.5 + Vector2(sin(_deny * 22.0) * 5.0 * _deny, 0)
	var r := minf(size.x, size.y) * 0.5
	var ready := _secs <= 0.0
	var red := Color(1.0, 0.35, 0.3)
	draw_circle(c, r, Color(0.025, 0.05, 0.025, 0.88))
	var col := accent if ready or _active else Color(0.42, 0.48, 0.38)
	if _active:
		col = accent.lightened(0.4)
	draw_circle(c, r - 4.0, Color(col, 0.16 if ready else 0.05))
	_icon(c, r * 0.56, Color(col.lightened(0.35), 1.0 if ready else 0.75))
	if not ready:
		var k := clampf(_secs / _full, 0.0, 1.0)
		var pts := PackedVector2Array([c])
		for i in 41:
			var a := -PI * 0.5 + TAU * (1.0 - k) + TAU * k * i / 40.0
			pts.append(c + Vector2(cos(a), sin(a)) * (r - 3.0))
		if k > 0.01:
			draw_colored_polygon(pts, Color(0, 0, 0, 0.6))
		draw_arc(c, r - 2.0, 0, TAU, 48, Color(col, 0.5), 3.0, true)
		draw_arc(c, r - 2.0, -PI * 0.5, -PI * 0.5 + TAU * (1.0 - k), 48, Color(accent, 0.95), 3.5, true)
		var txt := str(ceili(_secs)) if _secs >= 1.0 else "%.1f" % _secs
		_text(c + Vector2(0, r * 0.3), txt, int(r * 0.86), Color(1, 1, 1).lerp(red, _deny), 8)
	else:
		var pulse := 0.5 + 0.5 * sin(_t * 4.0)
		draw_arc(c, r - 2.0, 0, TAU, 48, Color(col, 0.7 + 0.3 * pulse), 3.5, true)
	if _flash > 0.0:
		draw_circle(c, r, Color(1, 1, 1, 0.75 * _flash * _flash))
		draw_arc(c, r + (1.0 - _flash) * 14.0, 0, TAU, 48, Color(accent.lightened(0.5), _flash), 4.0, true)
	if _deny > 0.0:
		draw_arc(c, r - 2.0, 0, TAU, 48, Color(red, _deny), 4.0, true)
	# the key, on a cap over the bottom edge
	var font := UI.font()
	var kw := maxf(20.0, font.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 10.0)
	var cap := Rect2(Vector2(c.x - kw * 0.5, c.y + r - 12.0), Vector2(kw, 18.0))
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.1, 0.05, 1.0)
	sb.border_color = Color(col, 0.9)
	sb.set_border_width_all(1)
	sb.border_width_bottom = 3
	sb.set_corner_radius_all(4)
	draw_style_box(sb, cap)
	_text(Vector2(c.x, cap.position.y + 13.0), key, 13, col.lightened(0.45), 2)
	if name_size <= 0:
		return
	var fs := name_size
	var lines := [_name.to_upper()]
	if _name.contains(" ") and font.get_string_size(lines[0], HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > name_width:   # (two lines rather than tiny letters)
		var cut := _name.find(" ", _name.length() / 2 - 2)
		cut = cut if cut > 0 else _name.rfind(" ")
		lines = [_name.left(cut).to_upper(), _name.substr(cut + 1).to_upper()]
	for l in lines:
		while fs > 8 and font.get_string_size(l, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > name_width:
			fs -= 1
	for i in lines.size():
		_text(Vector2(size.x * 0.5, size.y + 20.0 + i * (fs + 0.5)), lines[i], fs, Color(0.9, 0.94, 0.84, 1.0 if ready else 0.7), 4)

func _text(at: Vector2, s: String, fs: int, col: Color, outline: int) -> void:
	var font := UI.font()
	var p := at - Vector2(100, 0)
	draw_string_outline(font, p, s, HORIZONTAL_ALIGNMENT_CENTER, 200, fs, outline, Color(0, 0, 0, 0.9 * col.a))
	draw_string(font, p, s, HORIZONTAL_ALIGNMENT_CENTER, 200, fs, col)

# ---------------- Icons: a few strokes each, in -1..1 ----------------
var _c := Vector2.ZERO
var _r := 1.0
var _ic := Color.WHITE

func _line(pts: Array, w := 0.16) -> void:
	var out := PackedVector2Array()
	for p in pts:
		out.append(_c + p * _r)
	draw_polyline(out, _ic, maxf(1.5, w * _r), true)

func _fill(pts: Array) -> void:
	var out := PackedVector2Array()
	for p in pts:
		out.append(_c + p * _r)
	draw_colored_polygon(out, _ic)

func _arc(at: Vector2, rad: float, from: float, to: float, w := 0.16) -> void:
	draw_arc(_c + at * _r, rad * _r, deg_to_rad(from), deg_to_rad(to), 24, _ic, maxf(1.5, w * _r), true)

func _dot(at: Vector2, rad: float) -> void:
	draw_circle(_c + at * _r, rad * _r, _ic)

func _star(at: Vector2, rad: float, points := 4, inner := 0.35) -> void:
	var pts := []
	for k in points * 2:
		var a := -PI * 0.5 + k * PI / points
		pts.append(at + Vector2(cos(a), sin(a)) * (rad if k % 2 == 0 else rad * inner))
	_fill(pts)

func _tip(at: Vector2, dir: Vector2, s := 0.34) -> void:   # arrow head
	var d := dir.normalized()
	var n := Vector2(-d.y, d.x)
	_fill([at + d * s, at - d * s * 0.5 + n * s * 0.75, at - d * s * 0.5 - n * s * 0.75])

func _shield(at: Vector2, s: float) -> void:
	_fill([at + Vector2(-0.6, -0.7) * s, at + Vector2(0, -0.95) * s, at + Vector2(0.6, -0.7) * s,
		at + Vector2(0.55, 0.2) * s, at + Vector2(0, 0.95) * s, at + Vector2(-0.55, 0.2) * s])

func _icon(c: Vector2, r: float, col: Color) -> void:
	_c = c
	_r = r
	_ic = col
	match icon:
		"delver0":   # a tumble
			_arc(Vector2.ZERO, 0.72, -200, 70)
			_tip(Vector2(0.2, 0.7), Vector2(-1, 0.25))
			_dot(Vector2.ZERO, 0.24)
		"delver1":   # a hook on its rope
			_line([Vector2(-0.9, 0.9), Vector2(0.1, -0.1)], 0.1)
			_arc(Vector2(0.35, -0.35), 0.45, -150, 60)
			_tip(Vector2(0.55, 0.1), Vector2(-1, 0.5), 0.26)
			_line([Vector2(0.1, -0.1), Vector2(0.75, -0.8)])
		"delver2":   # arrows all round
			for k in 8:
				var d := Vector2.from_angle(k * TAU / 8.0)
				_line([d * 0.3, d * 0.7], 0.1)
				_tip(d * 0.75, d, 0.22)
		"huntress0":   # speed lines and a chevron
			for y in [-0.5, 0.0, 0.5]:
				_line([Vector2(-0.95, y), Vector2(-0.3 + 0.2 * (1.0 - absf(y) * 2.0), y)], 0.1)
			_line([Vector2(0.05, -0.75), Vector2(0.8, 0), Vector2(0.05, 0.75)], 0.24)
		"huntress1":   # off a wall and up
			_line([Vector2(-0.8, -0.9), Vector2(-0.8, 0.9)], 0.24)
			_line([Vector2(0.5, 0.85), Vector2(-0.55, 0.3), Vector2(0.45, -0.45)])
			_tip(Vector2(0.6, -0.58), Vector2(1, -0.8))
		"huntress2":   # a shade behind a runner
			_arc(Vector2(-0.25, 0), 0.6, 90, 270, 0.12)
			_arc(Vector2(0.1, 0), 0.6, 90, 270, 0.12)
			_fill([Vector2(0.2, -0.75), Vector2(0.95, 0), Vector2(0.2, 0.75)])
		"sellsword0":   # a bull rush
			_arc(Vector2(-0.35, -0.55), 0.45, 80, 200)
			_arc(Vector2(0.35, -0.55), 0.45, -20, 100)
			_fill([Vector2(-0.45, -0.1), Vector2(0.45, -0.1), Vector2(0.25, 0.75), Vector2(-0.25, 0.75)])
		"sellsword1":   # a sword coming down
			_fill([Vector2(-0.13, -0.5), Vector2(0.13, -0.5), Vector2(0.13, 0.4), Vector2(0, 0.7), Vector2(-0.13, 0.4)])
			_line([Vector2(-0.38, -0.5), Vector2(0.38, -0.5)])
			_line([Vector2(0, -0.5), Vector2(0, -0.95)])
			_line([Vector2(-0.95, 0.45), Vector2(-0.45, 0.85), Vector2(0.45, 0.85), Vector2(0.95, 0.45)], 0.12)
		"sellsword2":   # a whirl of blades
			for k in 3:
				_arc(Vector2.ZERO, 0.75, k * 120, k * 120 + 75)
				var a := deg_to_rad(k * 120 + 82)
				_tip(Vector2.from_angle(a) * 0.75, Vector2.from_angle(a + PI * 0.5), 0.28)
		"witch0":   # drifting mist
			for y in 3:
				var pts := []
				for x in 13:
					pts.append(Vector2(-0.9 + x * 0.15, (y - 1) * 0.5 + 0.13 * sin(x * 0.9 + y)))
				_line(pts, 0.15)
		"witch1":   # a cap to glide under
			_fill([Vector2(-0.9, -0.05), Vector2(-0.7, -0.5), Vector2(-0.3, -0.8), Vector2(0.3, -0.8), Vector2(0.7, -0.5), Vector2(0.9, -0.05)])
			_line([Vector2(0, -0.1), Vector2(0, 0.35)])
			for x in [-0.5, 0.0, 0.5]:
				_dot(Vector2(x, 0.65 + 0.12 * absf(x)), 0.1)
		"witch2":   # a bloom
			for k in 6:
				_dot(Vector2.from_angle(k * TAU / 6.0) * 0.55, 0.26)
			_dot(Vector2.ZERO, 0.2)
		"bulwark0":   # a shield on the move
			_shield(Vector2(0.25, 0), 0.9)
			for y in [-0.4, 0.05, 0.5]:
				_line([Vector2(-0.95, y), Vector2(-0.5, y)], 0.12)
		"bulwark1":   # a landing that shakes the ground
			_line([Vector2(0, -0.95), Vector2(0, -0.1)], 0.22)
			_tip(Vector2(0, 0.05), Vector2(0, 1), 0.42)
			_arc(Vector2(0, 0.4), 0.5, 20, 160, 0.13)
			_arc(Vector2(0, 0.25), 0.85, 25, 155, 0.13)
		"bulwark2":
			_shield(Vector2.ZERO, 1.0)
		"emily0":   # from star to star
			_star(Vector2(0.45, -0.4), 0.55)
			_star(Vector2(-0.6, 0.6), 0.3)
			_line([Vector2(-0.4, 0.4), Vector2(0.1, -0.05)], 0.08)
		"emily1":   # held up by starlight
			_star(Vector2(0, -0.35), 0.6, 5, 0.45)
			for x in [-0.5, 0.0, 0.5]:
				_line([Vector2(x, 0.4), Vector2(x, 0.9 - 0.25 * absf(x))], 0.11)
		"emily2":   # falling stars
			for d in [Vector2(0.4, 0.45), Vector2(-0.45, 0.1), Vector2(0.35, -0.45)]:
				_star(d, 0.36, 5, 0.45)
				_line([d + Vector2(0.12, -0.22), d + Vector2(0.38, -0.55)], 0.08)
		"reaper0":   # a step out of the shadow
			_arc(Vector2(-0.15, 0), 0.75, 50, 310, 0.3)
			_dot(Vector2(0.5, 0), 0.26)
		"reaper1":   # the scythe, over the top
			_line([Vector2(-0.6, 0.9), Vector2(0.3, -0.55)], 0.12)
			_fill([Vector2(0.35, -0.75), Vector2(-0.2, -0.85), Vector2(-0.75, -0.5), Vector2(-0.95, 0.05), Vector2(-0.5, -0.3), Vector2(0.2, -0.42)])
			_arc(Vector2(0.35, 0.45), 0.45, -100, 60, 0.12)
			_tip(Vector2(0.55, 0.85), Vector2(-1, 0.5), 0.24)
		_:   # Death mark
			_dot(Vector2(0, -0.2), 0.62)
			_fill([Vector2(-0.35, 0.2), Vector2(0.35, 0.2), Vector2(0.3, 0.8), Vector2(-0.3, 0.8)])
			var keep := _ic
			_ic = Color(0.03, 0.05, 0.03)
			_dot(Vector2(-0.25, -0.18), 0.17)
			_dot(Vector2(0.25, -0.18), 0.17)
			_line([Vector2(0, 0.45), Vector2(0, 0.8)], 0.08)
			_ic = keep
