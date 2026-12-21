extends Control
## Fungal decorations for the title screen (2026-12-21), drawn in code. Loaded by path
## (preload("res://fungal_ui.gd")) and set up with one of three modes:
##   "logo" - the word, in moss green with a glow, vines growing across it as the menu fades in,
##            glowing mushrooms sprouting from three letters, spores dripping off the bottom
##   "rail" - a vine down the left of the menu buttons: a bulb beside each button, which lights
##            up and sprouts a little mushroom while that button is hovered or focused
##   "hang" - vines hanging from the top letterbox bar, swaying

var mode := "logo"
var text := "ROTBORN"
var font_size := 92
var buttons: Array = []        # "rail": the buttons it runs beside
var _t := 0.0
var _seed := 0

const MOSS := Color(0.56, 0.8, 0.36)
const VINE_DARK := Color(0.1, 0.2, 0.07)
const VINE := Color(0.22, 0.42, 0.14)
const LEAF := Color(0.3, 0.55, 0.18)
const CAPS := [Color(0.95, 0.35, 0.3), Color(0.35, 0.9, 0.95), Color(0.85, 0.5, 1.0)]
const PAD := Vector2(26, 46)   # logo: room round the word for the vines and mushrooms

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	_seed = randi()
	if mode == "logo":
		var f := get_theme_default_font()
		var sz := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
		custom_minimum_size = sz + PAD * 2.0
		size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	elif mode == "rail":
		custom_minimum_size = Vector2(30, 0)

func _process(delta: float) -> void:
	_t += delta
	queue_redraw()

func _draw() -> void:
	match mode:
		"logo": _draw_logo()
		"rail": _draw_rail()
		"hang": _draw_hang()

# ---------------- pieces ----------------
func _leaf(at: Vector2, ang: float, s: float, col: Color) -> void:
	if s <= 0.01:
		return
	var pts := PackedVector2Array()
	for i in 9:
		var u := float(i) / 8.0
		var w := sin(u * PI) * 5.0 * s
		pts.append(at + Vector2(u * 14.0 * s, 0).rotated(ang) + Vector2(0, w).rotated(ang))
	for i in range(7, 0, -1):
		var u := float(i) / 8.0
		var w := sin(u * PI) * 5.0 * s
		pts.append(at + Vector2(u * 14.0 * s, 0).rotated(ang) - Vector2(0, w).rotated(ang))
	draw_colored_polygon(pts, col)
	draw_line(at, at + Vector2(12.0 * s, 0).rotated(ang), col.darkened(0.35), 1.0, true)

func _mushroom(base: Vector2, s: float, cap: Color, glow: float) -> void:
	if s <= 0.01:
		return
	var h := 18.0 * s
	var stem := PackedVector2Array([base + Vector2(-2.5 * s, 0), base + Vector2(2.5 * s, 0), base + Vector2(1.8 * s, -h), base + Vector2(-1.8 * s, -h)])
	draw_colored_polygon(stem, Color(0.93, 0.88, 0.76))
	var top := base + Vector2(0, -h)
	draw_circle(top + Vector2(0, -2.0 * s), 13.0 * s, Color(cap, 0.18 * glow))   # glow
	var pts := PackedVector2Array()
	for i in 13:
		var a := PI + PI * float(i) / 12.0
		pts.append(top + Vector2(cos(a) * 10.0 * s, sin(a) * 7.5 * s))
	draw_colored_polygon(pts, cap)
	draw_line(top + Vector2(-10.0 * s, 0), top + Vector2(10.0 * s, 0), cap.darkened(0.4), 1.5 * s, true)
	for k in 3:
		draw_circle(top + Vector2((k - 1) * 4.5 * s, -4.0 * s - (1 - absi(k - 1)) * 1.5 * s), 1.4 * s, Color(1, 0.97, 0.9, 0.9))

## A vine along pts, drawn up to `grow` (0..1) of its length, with leaves along it
func _vine(pts: PackedVector2Array, grow: float, width: float, leaf_every: int, seed_off: int) -> void:
	var n := int(clampf(grow, 0.0, 1.0) * (pts.size() - 1)) + 1
	if n < 2:
		return
	var part := pts.slice(0, n)
	draw_polyline(part, VINE_DARK, width + 2.0, true)
	draw_polyline(part, VINE, width, true)
	for i in range(leaf_every, n - 1, leaf_every):
		var d := (pts[i + 1] - pts[i]).normalized()
		var side := 1.0 if ((i / leaf_every + seed_off) % 2 == 0) else -1.0
		var age := clampf((grow * (pts.size() - 1) - i) / 6.0, 0.0, 1.0)
		_leaf(pts[i], d.angle() + side * 0.9 + sin(_t * 1.3 + i) * 0.08, 0.9 * age, LEAF.lerp(MOSS, 0.25 * float(i % 3)))

# ---------------- logo ----------------
func _draw_logo() -> void:
	var f := get_theme_default_font()
	var asc := f.get_ascent(font_size)
	var base := Vector2(PAD.x, PAD.y + asc)
	var wsz := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	var breathe := 0.5 + 0.5 * sin(_t * 1.6)
	# glow, outline, a darker moss "underside", then the face
	draw_string_outline(f, base, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 30, Color(MOSS, 0.12 + 0.12 * breathe))
	draw_string_outline(f, base, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 14, Color(0.02, 0.04, 0.02, 0.95))
	draw_string(f, base + Vector2(0, 3), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, MOSS.darkened(0.45))
	draw_string(f, base, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, MOSS.lightened(0.25))
	var grow := clampf((_t - 0.3) / 2.2, 0.0, 1.0)
	grow = 1.0 - pow(1.0 - grow, 3.0)   # eases out
	# vine 1: in from the left, weaving through the lower half of the letters, off the right end
	var p1 := PackedVector2Array()
	for i in 60:
		var u := float(i) / 59.0
		var x := PAD.x - 14.0 + u * (wsz.x + 30.0)
		var y := base.y - asc * 0.28 + sin(u * TAU * 2.2 + 0.6) * asc * 0.22
		p1.append(Vector2(x, y))
	_vine(p1, grow, 3.0, 4, 0)
	# vine 2: over the top of the first letters, then hanging down past the word's end
	var p2 := PackedVector2Array()
	for i in 40:
		var u := float(i) / 39.0
		var x := PAD.x + u * wsz.x * 0.55
		var y := base.y - asc * 0.95 + sin(u * TAU * 1.4) * 8.0
		p2.append(Vector2(x, y))
	_vine(p2, clampf(grow * 1.2 - 0.1, 0.0, 1.0), 2.0, 5, 1)
	var end := Vector2(PAD.x + wsz.x + 8.0, base.y - asc * 0.4)
	var p3 := PackedVector2Array()   # a tendril dangling off the end, swaying
	for i in 16:
		var u := float(i) / 15.0
		p3.append(end + Vector2(sin(u * 3.0 + _t * 1.1) * 6.0 * u, u * 60.0))
	_vine(p3, clampf(grow * 1.5 - 0.5, 0.0, 1.0), 1.6, 4, 0)
	# mushrooms sprouting from the tops of three letters
	var idx := [0, 3, 6]
	for k in idx.size():
		var i: int = idx[k]
		if i >= text.length():
			continue
		var x0 := f.get_string_size(text.substr(0, i), HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		var cw := f.get_string_size(text.substr(i, 1), HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		var at := Vector2(PAD.x + x0 + cw * (0.3 + 0.2 * k), base.y - asc * 0.78)
		var s := clampf((grow - 0.4 - k * 0.15) / 0.3, 0.0, 1.0)
		_mushroom(at, (0.9 + 0.25 * (k % 2)) * (1.0 - pow(1.0 - s, 2.0)), CAPS[k], 0.6 + 0.4 * breathe)
	# spores dripping from under the word
	for k in 7:
		var ph := fmod(_t * 0.35 + k * 0.37, 1.0)
		var x := PAD.x + wsz.x * fmod(k * 0.27 + 0.1, 1.0)
		var y := base.y + 4.0 + ph * 34.0
		draw_circle(Vector2(x, y), 2.2 * (1.0 - ph), Color(MOSS.lightened(0.4), 0.7 * (1.0 - ph) * grow))

# ---------------- rail beside the buttons ----------------
func _draw_rail() -> void:
	if buttons.is_empty():
		return
	var top := 4.0
	var bottom := size.y - 4.0
	var pts := PackedVector2Array()
	for i in 50:
		var u := float(i) / 49.0
		pts.append(Vector2(14.0 + sin(u * TAU * 3.0 + _t * 0.5) * 4.0, lerpf(top, bottom, u)))
	_vine(pts, clampf(_t / 2.5, 0.0, 1.0), 2.5, 5, 1)
	for b in buttons:
		if not is_instance_valid(b) or not b.visible:
			continue
		var c: Control = b
		var y := c.global_position.y - global_position.y + c.size.y * 0.5
		y /= maxf(get_global_transform().get_scale().y, 0.001)
		var on: bool = c.has_focus() or (c is BaseButton and (c as BaseButton).is_hovered())
		var col: Color = MOSS.lightened(0.45) if on else Color(0.35, 0.55, 0.25)
		if on:
			draw_circle(Vector2(14, y), 11.0, Color(MOSS, 0.25))
			_mushroom(Vector2(14, y - 5), 0.8, CAPS[0], 1.0)
		else:
			draw_circle(Vector2(14, y), 4.5, col)
			draw_circle(Vector2(14, y), 7.0, Color(col, 0.2))

# ---------------- vines hanging from the top bar ----------------
func _draw_hang() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = _seed
	var w := size.x
	var n := int(w / 70.0)
	for k in n:
		var x := (k + rng.randf_range(0.1, 0.9)) * (w / n)
		var len := rng.randf_range(18.0, 95.0)
		if rng.randf() < 0.35:
			continue
		var pts := PackedVector2Array()
		var ph := rng.randf() * TAU
		for i in 12:
			var u := float(i) / 11.0
			pts.append(Vector2(x + sin(u * 2.5 + _t * 0.9 + ph) * 5.0 * u, u * len))
		_vine(pts, 1.0, 1.6, 3, k)
		if rng.randf() < 0.3:   # a glowing bulb at the tip
			draw_circle(pts[pts.size() - 1], 3.0, Color(CAPS[k % 3], 0.9))
			draw_circle(pts[pts.size() - 1], 7.0, Color(CAPS[k % 3], 0.18))
