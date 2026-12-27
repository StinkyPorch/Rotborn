extends Control
## Fungal decorations for the title screen (2026-12-21), drawn in code. Loaded by path
## (preload("res://fungal_ui.gd")) and set up with one of three modes:
##   "logo" - the word, in moss green with a glow, vines growing across it as the menu fades in,
##            glowing mushrooms sprouting from three letters, spores dripping off the bottom
##   "rail" - a vine down the left of the menu buttons: a bulb beside each button, which lights
##            up and sprouts a little mushroom while that button is hovered or focused
##   "hang" - vines hanging from the top letterbox bar, swaying

var mode := "logo"
var clear := Vector2.ZERO   # "hang": no vines from here to there
var text := "ROTBORN"
var font_size := 92
var buttons: Array = []        # "rail": the buttons it runs beside
var _t := 0.0
var redraw_hz := 0.0           # 0 = every frame; the co-op lobby uses 30 (it has a lot to draw)
var _due := 0.0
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
		custom_minimum_size = sz + PAD * 2.0 + Vector2(40, 0)   # (room for the chunkier, wobbly letters)
		size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	elif mode == "rail":
		custom_minimum_size = Vector2(30, 0)

func _process(delta: float) -> void:
	_t += delta
	if redraw_hz > 0.0:
		_due -= delta
		if _due > 0.0:
			return
		_due = maxf(_due + 1.0 / redraw_hz, 0.0)
	if mode != "amanita_dots" and mode != "amanita_face":   # (still pieces)
		queue_redraw()

func _draw() -> void:
	match mode:
		"logo": _draw_logo()
		"toad_face": _toad_letters(true)
		"toad_dots": _toad_dots()
		"amanita_face": _draw_amanita_face()
		"amanita_dots": _draw_amanita_dots()
		"rail": _draw_rail()
		"hang": _draw_hang()

# ---------------- pieces ----------------
func _leaf(at: Vector2, ang: float, s: float, col: Color) -> void:
	if s <= 0.06:   # (under a pixel or two: too thin to triangulate, an error each time one sprouted)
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
	if s <= 0.06:   # (under a pixel or two: too thin to triangulate, an error each time one sprouted)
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
# Styles (2026-12-21 prototypes; the vines across the word are gone):
#   "sprout"   - moss-green word, glowing mushrooms sprouting from three letters, spores dripping
#   "mycelium" - moss-green word, glowing root threads branching down from the letters, pulses of
#                light running along them
#   "plaque"   - the word on a weathered dark plank, moss along its top, shelf fungus at its ends,
#                little glowing mushrooms growing on it
#   "amanita"  - fly agaric: red letters with cream spots and a cream underside
var logo_style := "sprout"

func _word_base() -> Array:
	var f := get_theme_default_font()
	var asc := f.get_ascent(font_size)
	return [f, asc, Vector2(PAD.x, PAD.y + asc), f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)]

func _letter_x(f: Font, i: int) -> Vector2:   # [left, width] of letter i
	var x0 := f.get_string_size(text.substr(0, i), HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var cw := f.get_string_size(text.substr(i, 1), HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	return Vector2(x0, cw)

func _draw_logo() -> void:
	if logo_style == "toadstool":
		_draw_toadstool()
		return
	var wb := _word_base()
	var f: Font = wb[0]
	var asc: float = wb[1]
	var base: Vector2 = wb[2]
	var wsz: Vector2 = wb[3]
	var breathe := 0.5 + 0.5 * sin(_t * 1.6)
	var grow := clampf((_t - 0.3) / 2.2, 0.0, 1.0)
	grow = 1.0 - pow(1.0 - grow, 3.0)   # eases out
	if logo_style == "plaque":
		_plaque(base, asc, wsz, breathe)
	var face := MOSS.lightened(0.25)
	var under := MOSS.darkened(0.45)
	var glow := MOSS
	if logo_style == "amanita":
		face = Color(0.86, 0.16, 0.12)
		under = Color(0.96, 0.9, 0.78)
		glow = Color(1.0, 0.4, 0.3)
	draw_string_outline(f, base, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 30, Color(glow, 0.12 + 0.12 * breathe))
	draw_string_outline(f, base, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 14, Color(0.02, 0.04, 0.02, 0.95))
	draw_string(f, base + Vector2(0, 4 if logo_style == "amanita" else 3), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, under)
	if logo_style != "amanita":
		draw_string(f, base, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, face)
	# (amanita: the red face and its spots are drawn by the clipped child, _ensure_spots)
	_ensure_spots(logo_style == "amanita", base, wsz, asc)
	match logo_style:
		"sprout":
			var idx := [0, 3, 6]
			for k in idx.size():
				var i: int = idx[k]
				if i >= text.length():
					continue
				var lx := _letter_x(f, i)
				var at := Vector2(PAD.x + lx.x + lx.y * (0.3 + 0.2 * k), base.y - asc * 0.78)
				var sg := clampf((grow - 0.2 - k * 0.15) / 0.3, 0.0, 1.0)
				_mushroom(at, (0.9 + 0.25 * (k % 2)) * (1.0 - pow(1.0 - sg, 2.0)), CAPS[k], 0.6 + 0.4 * breathe)
			_drips(base, wsz, grow, MOSS.lightened(0.4))
		"mycelium":
			_mycelium(f, base, wsz, grow)
		"plaque":
			pass
		"amanita":
			_drips(base, wsz, grow, Color(1.0, 0.9, 0.8))

func _drips(base: Vector2, wsz: Vector2, grow: float, col: Color) -> void:
	for k in 7:
		var ph := fmod(_t * 0.35 + k * 0.37, 1.0)
		var x := PAD.x + wsz.x * fmod(k * 0.27 + 0.1, 1.0)
		var y := base.y + 4.0 + ph * 34.0
		draw_circle(Vector2(x, y), 2.2 * (1.0 - ph), Color(col, 0.7 * (1.0 - ph) * grow))

## Root-like threads branching down from under each letter, a pulse of light running along each
func _mycelium(f: Font, base: Vector2, wsz: Vector2, grow: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var thread := Color(0.75, 1.0, 0.6)
	for i in text.length():
		var lx := _letter_x(f, i)
		for k in 2:
			var start := Vector2(PAD.x + lx.x + lx.y * rng.randf_range(0.25, 0.75), base.y + 2.0)
			var pts := PackedVector2Array([start])
			var dir := Vector2(rng.randf_range(-0.5, 0.5), 1.0).normalized()
			var p := start
			var n := rng.randi_range(6, 10)
			for j in n:
				dir = dir.rotated(rng.randf_range(-0.5, 0.5))
				dir.y = maxf(dir.y, 0.25)
				p += dir.normalized() * rng.randf_range(4.0, 7.0)
				pts.append(p)
			var m := int(grow * (pts.size() - 1)) + 1
			if m < 2:
				continue
			var part := pts.slice(0, m)
			draw_polyline(part, Color(thread, 0.18), 3.0, true)
			draw_polyline(part, Color(thread, 0.6), 1.0, true)
			if rng.randf() < 0.6 and m > 4:   # a side branch
				var bp := part[m / 2]
				var bd := (part[m / 2] - part[m / 2 - 1]).normalized().rotated(rng.randf_range(0.6, 1.0) * (1 if rng.randf() < 0.5 else -1))
				draw_line(bp, bp + bd * rng.randf_range(8.0, 14.0), Color(thread, 0.45), 1.0, true)
			var ph := fmod(_t * 0.5 + i * 0.13 + k * 0.4, 1.0)   # the pulse
			var at := part[int(ph * (part.size() - 1))]
			draw_circle(at, 4.0, Color(thread, 0.18))
			draw_circle(at, 1.8, Color(1, 1, 1, 0.85))
			draw_circle(part[part.size() - 1], 1.6, Color(thread, 0.8))

## A weathered dark plank behind the word: grain lines, moss along the top, shelf fungus on its ends
func _plaque(base: Vector2, asc: float, wsz: Vector2, breathe: float) -> void:
	var r := Rect2(PAD.x - 22.0, base.y - asc * 0.95, wsz.x + 44.0, asc * 1.25)
	var wood := Color(0.16, 0.11, 0.07, 0.92)
	draw_rect(Rect2(r.position + Vector2(0, 5), r.size), Color(0, 0, 0, 0.5))   # shadow
	draw_rect(r, wood)
	draw_rect(r, Color(0.3, 0.2, 0.12), false, 2.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for k in 6:   # grain
		var y := r.position.y + r.size.y * (k + 0.5) / 6.0
		var pts := PackedVector2Array()
		for i in 20:
			var u := float(i) / 19.0
			pts.append(Vector2(r.position.x + 6.0 + u * (r.size.x - 12.0), y + sin(u * 9.0 + k) * 1.5))
		draw_polyline(pts, Color(0.24, 0.16, 0.1, 0.8), 1.0, true)
	for k in 2:   # nails
		draw_circle(Vector2(r.position.x + 10.0 + k * (r.size.x - 20.0), r.position.y + 10.0), 2.5, Color(0.45, 0.42, 0.38))
	for i in 46:   # moss lumps along the top edge, some hanging over
		var u := float(i) / 45.0
		var x := r.position.x + u * r.size.x
		var h := rng.randf_range(3.0, 9.0)
		draw_circle(Vector2(x, r.position.y + 1.0), h, Color(0.2, 0.36, 0.12).lerp(MOSS, rng.randf() * 0.3))
		if rng.randf() < 0.18:
			draw_line(Vector2(x, r.position.y), Vector2(x + rng.randf_range(-2, 2), r.position.y + rng.randf_range(10, 26)), Color(0.22, 0.4, 0.14), 2.0, true)
	for side in [0, 1]:   # shelf fungus stacked on each end
		for k in 3:
			var cx := r.position.x + (r.size.x if side == 1 else 0.0) + (8.0 if side == 1 else -8.0)
			var cy := r.position.y + r.size.y * (0.3 + k * 0.25)
			var w := 18.0 - k * 3.0
			var pts := PackedVector2Array()
			for j in 11:
				var a := PI * float(j) / 10.0
				pts.append(Vector2(cx + cos(a) * w * (1 if side == 1 else -1) * 0.0 + (cos(a) * w), cy - sin(a) * w * 0.45))
			draw_colored_polygon(pts, Color(0.85, 0.55, 0.28).lerp(Color(0.95, 0.8, 0.5), k * 0.3))
			draw_line(Vector2(cx - w, cy), Vector2(cx + w, cy), Color(0.5, 0.3, 0.15), 1.5, true)
	for k in 3:   # little glowing mushrooms growing on top
		_mushroom(Vector2(r.position.x + r.size.x * (0.2 + 0.33 * k), r.position.y - 2.0), 0.7, CAPS[k], 0.6 + 0.4 * breathe)

## Amanita: a child that draws the red face with clip-children on, and spots inside it
var _spots: Control
func _ensure_spots(on: bool, base: Vector2, wsz: Vector2, asc: float) -> void:
	if not on:
		if _spots != null:
			_spots.queue_free()
			_spots = null
		return
	if _spots != null:
		return
	_spots = load("res://fungal_ui.gd").new()
	_spots.mode = "amanita_face"
	_spots.text = text
	_spots.font_size = font_size
	_spots.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	add_child(_spots)
	_spots.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dots: Control = load("res://fungal_ui.gd").new()
	dots.mode = "amanita_dots"
	dots.text = text
	dots.font_size = font_size
	_spots.add_child(dots)
	dots.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _draw_amanita_face() -> void:
	var wb := _word_base()
	draw_string(wb[0], wb[2], text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(0.86, 0.16, 0.12))

func _draw_amanita_dots() -> void:
	var wb := _word_base()
	var base: Vector2 = wb[2]
	var asc: float = wb[1]
	var wsz: Vector2 = wb[3]
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for k in 70:
		var p := Vector2(PAD.x + rng.randf() * wsz.x, base.y - asc * rng.randf_range(0.1, 0.95))
		var rr := rng.randf_range(2.5, 6.5)
		draw_circle(p, rr, Color(0.98, 0.94, 0.84))
	var hl := PackedVector2Array()   # a soft highlight band across the top of the letters
	draw_rect(Rect2(PAD.x, base.y - asc * 0.95, wsz.x, asc * 0.18), Color(1, 1, 1, 0.12))

# ---------------- "toadstool": the fly-agaric logo, funkier (2026-12-21) ----------------
# Red letters with cream spots and a cream underside, in a chunkier (emboldened) cut of the font,
# each letter tilted, sized and bobbing a little on its own. Variants:
#   "a" - the T is a whole fly-agaric mushroom (its cap is the crossbar, its stem the upright)
#   "b" - as "a", and both O's are mushroom caps seen from below: a spotted red rim round cream gills
#   "c" - as "a", with cream goo dripping off the bottoms of the letters
var toad_variant := "a"
const TOAD_RED := Color(0.86, 0.16, 0.12)
const TOAD_CREAM := Color(0.97, 0.91, 0.78)
var _fv: FontVariation

func _toad_font() -> Font:
	if _fv == null:
		_fv = FontVariation.new()
		_fv.base_font = get_theme_default_font()
		_fv.variation_embolden = 0.9   # chunky
		_fv.spacing_glyph = 4
	return _fv

## Each letter: [char, kind ("letter" / "t" / "o"), left x, width, transform]
func _toad_layout() -> Array:
	var f := _toad_font()
	var asc := f.get_ascent(font_size)
	var base_y := PAD.y + asc
	var now := Time.get_ticks_msec() / 1000.0
	var out := []
	var x := PAD.x
	for i in text.length():
		var ch := text.substr(i, 1)
		var w := f.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		var kind := "letter"
		if ch == "T":
			kind = "t"
			w *= 1.25
		elif ch == "O" and toad_variant == "b":
			kind = "o"
		var rot := sin(i * 1.7 + 0.4) * 0.08 + sin(now * 1.3 + i * 0.9) * 0.025
		var sc := 1.0 + 0.07 * sin(i * 2.3 + 1.0)
		var bob := sin(i * 1.3) * 5.0 + sin(now * 1.8 + i * 1.1) * 1.5
		var center := Vector2(x + w * 0.5, base_y - asc * 0.36 + bob)
		var xf := Transform2D(rot, Vector2(sc, sc), 0.0, center) * Transform2D(0.0, Vector2(-w * 0.5, asc * 0.36))
		out.append([ch, kind, x, w, xf])
		x += w + 2.0
	return out

func _draw_toadstool() -> void:
	var f := _toad_font()
	var asc := f.get_ascent(font_size)
	var breathe := 0.5 + 0.5 * sin(_t * 1.6)
	var lay := _toad_layout()
	for L in lay:   # glow and dark outline behind everything
		draw_set_transform_matrix(L[4])
		if L[1] == "letter":
			draw_string_outline(f, Vector2.ZERO, L[0], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 30, Color(1.0, 0.4, 0.3, 0.1 + 0.1 * breathe))
			draw_string_outline(f, Vector2.ZERO, L[0], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 14, Color(0.03, 0.02, 0.02, 0.95))
			draw_string(f, Vector2(0, 5), L[0], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, TOAD_CREAM)
		elif L[1] == "t":
			_mushroom_t(L[3], asc, breathe)
		elif L[1] == "o":
			_mushroom_o(L[3], asc, breathe)
	draw_set_transform_matrix(Transform2D())
	_ensure_toad_spots()
	var grow := clampf((_t - 0.3) / 2.2, 0.0, 1.0)
	if toad_variant == "c":
		_goo(lay, asc)
	else:
		var wsz := Vector2(lay[-1][2] + lay[-1][3] - PAD.x, asc)
		_drips(Vector2(PAD.x, PAD.y + asc), wsz, grow, TOAD_CREAM)

## The red faces of the plain letters (drawn by a clip-children child, so its dots stay inside)
func _toad_letters(_face: bool) -> void:
	var f := _toad_font()
	for L in _toad_layout():
		if L[1] != "letter":
			continue
		draw_set_transform_matrix(L[4])
		draw_string(f, Vector2.ZERO, L[0], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, TOAD_RED)
	draw_set_transform_matrix(Transform2D())

func _toad_dots() -> void:
	var f := _toad_font()
	var asc := f.get_ascent(font_size)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for L in _toad_layout():
		if L[1] != "letter":
			continue
		draw_set_transform_matrix(L[4])
		for k in 9:
			draw_circle(Vector2(rng.randf() * L[3], -asc * rng.randf_range(0.08, 0.8)), rng.randf_range(2.5, 6.0), TOAD_CREAM)
		draw_rect(Rect2(0, -asc * 0.8, L[3], asc * 0.12), Color(1, 1, 1, 0.13))   # a soft shine across the top
	draw_set_transform_matrix(Transform2D())

func _ensure_toad_spots() -> void:
	if _spots != null:
		return
	_spots = load("res://fungal_ui.gd").new()
	_spots.mode = "toad_face"
	_spots.redraw_hz = redraw_hz
	_spots.text = text
	_spots.font_size = font_size
	_spots.toad_variant = toad_variant
	_spots.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	add_child(_spots)
	_spots.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dots: Control = load("res://fungal_ui.gd").new()
	dots.mode = "toad_dots"
	dots.redraw_hz = redraw_hz
	dots.text = text
	dots.font_size = font_size
	dots.toad_variant = toad_variant
	_spots.add_child(dots)
	dots.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

## Spots on a dome: positions inside the half ellipse (c = centre of its flat bottom)
func _cap_spots(c: Vector2, rx: float, ry: float, n: int, seed_n: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_n
	for k in n:
		var a := rng.randf_range(PI * 1.12, PI * 1.88)
		var r := rng.randf_range(0.25, 0.8)
		var p := c + Vector2(cos(a) * rx * r, sin(a) * ry * r)
		draw_circle(p, rng.randf_range(2.5, 5.5), TOAD_CREAM)

## T as a fly agaric, in the letter's own space (baseline at y 0, x from 0 to w)
func _mushroom_t(w: float, asc: float, breathe: float) -> void:
	var cap_h := asc * 0.74
	var stem_w := w * 0.3
	var mid := w * 0.5
	var stem := PackedVector2Array([Vector2(mid - stem_w * 0.62, 0), Vector2(mid + stem_w * 0.62, 0),
		Vector2(mid + stem_w * 0.45, -cap_h * 0.55), Vector2(mid - stem_w * 0.45, -cap_h * 0.55)])
	var outline := PackedVector2Array(stem)
	draw_colored_polygon(_grow_poly(stem, 6.0), Color(0.03, 0.02, 0.02, 0.95))
	draw_colored_polygon(stem, TOAD_CREAM)
	draw_line(Vector2(mid - stem_w * 0.55, -cap_h * 0.3), Vector2(mid + stem_w * 0.55, -cap_h * 0.3), Color(0.85, 0.78, 0.62), 4.0, true)   # the ring on its stem
	var c := Vector2(mid, -cap_h * 0.55)
	var rx := w * 0.62
	var ry := cap_h * 0.5
	var dome := PackedVector2Array()
	for i in 25:
		var a := PI + PI * float(i) / 24.0
		dome.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	draw_circle(c + Vector2(0, -ry * 0.4), rx * 1.1, Color(1.0, 0.4, 0.3, 0.08 + 0.08 * breathe))
	draw_colored_polygon(_grow_poly(dome, 7.0), Color(0.03, 0.02, 0.02, 0.95))
	var gills := PackedVector2Array([c + Vector2(-rx, 0), c + Vector2(rx, 0), c + Vector2(rx * 0.8, 6), c + Vector2(-rx * 0.8, 6)])
	draw_colored_polygon(gills, TOAD_CREAM.darkened(0.12))
	draw_colored_polygon(dome, TOAD_RED)
	_cap_spots(c, rx, ry, 9, 5)
	draw_line(c + Vector2(-rx * 0.6, -ry * 0.75), c + Vector2(rx * 0.1, -ry * 0.95), Color(1, 1, 1, 0.22), 4.0, true)   # shine

## O as a cap seen from below: a spotted red rim round cream gills radiating from the stem
func _mushroom_o(w: float, asc: float, breathe: float) -> void:
	var cap_h := asc * 0.74
	var c := Vector2(w * 0.5, -cap_h * 0.5)
	var r := minf(w * 0.5, cap_h * 0.52)
	draw_circle(c, r + 7.0, Color(0.03, 0.02, 0.02, 0.95))
	draw_circle(c, r + 14.0, Color(1.0, 0.4, 0.3, 0.06 + 0.06 * breathe))
	draw_circle(c, r, TOAD_RED)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(w * 10)
	for k in 9:   # spots round the rim
		var a := k * TAU / 9.0 + rng.randf() * 0.3
		draw_circle(c + Vector2(cos(a), sin(a)) * r * 0.8, rng.randf_range(2.5, 4.5), TOAD_CREAM)
	draw_circle(c, r * 0.58, TOAD_CREAM)   # the gills
	for k in 22:
		var a := k * TAU / 22.0
		draw_line(c + Vector2(cos(a), sin(a)) * r * 0.16, c + Vector2(cos(a), sin(a)) * r * 0.56, Color(0.78, 0.66, 0.5), 1.5, true)
	draw_circle(c, r * 0.15, Color(0.9, 0.84, 0.7))   # where the stem would be

## Cream goo hanging from the bottoms of the letters, stretching and dropping
func _goo(lay: Array, asc: float) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	for L in lay:
		for k in 2:
			var xf: Transform2D = L[4]
			var root: Vector2 = xf * Vector2(L[3] * rng.randf_range(0.2, 0.8), 2.0)
			var speed := rng.randf_range(0.25, 0.45)
			var ph := fmod(now * speed + rng.randf(), 1.0)
			var len := 6.0 + ph * rng.randf_range(16.0, 30.0)
			draw_line(root, root + Vector2(0, len), TOAD_CREAM, 4.0 * (1.0 - ph * 0.4), true)
			draw_circle(root + Vector2(0, len), 4.0 * (1.0 - ph * 0.3), TOAD_CREAM)
			if ph > 0.75:   # the drop falls away
				var fall := (ph - 0.75) / 0.25
				draw_circle(root + Vector2(0, len + 6.0 + fall * 30.0), 3.0 * (1.0 - fall), Color(TOAD_CREAM, 1.0 - fall))

## A polygon pushed out from its centre by d (for outlines)
func _grow_poly(pts: PackedVector2Array, d: float) -> PackedVector2Array:
	var c := Vector2.ZERO
	for p in pts:
		c += p
	c /= pts.size()
	var out := PackedVector2Array()
	for p in pts:
		out.append(p + (p - c).normalized() * d)
	return out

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
		var on: bool = c.has_focus()   # (the mouse moves the focus too: menus.gd _one_pick)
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
		if x > clear.x and x < clear.y:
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
