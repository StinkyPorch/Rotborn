extends RefCounted
## The game's own look for everything on screen, in one place (2026-12-24): dark panels with a glowing round
## edge, chunky lettering, little mushrooms. Taken from the neon mushrooms between rounds (round_intro.gd);
## the HUD, the cards, the upgrades screen and the end of a run all draw with these. Loaded by path.

const INTRO := preload("res://round_intro.gd")
const PANEL := Color(0.03, 0.025, 0.055)
const MOSS := Color(0.56, 0.8, 0.36)
const CREAM := Color(1.0, 0.965, 0.86)
const SOFT := Color(0.86, 0.88, 0.82)
const DIM := Color(0.62, 0.66, 0.62)
const PURPLE := Color(0.62, 0.12, 0.70)
const GLOW := Color(1.0, 0.45, 1.0)
const CYAN := Color(0.45, 0.96, 0.95)
const GOLD := Color(1.0, 0.82, 0.32)
const SPORE := Color(0.55, 1.0, 0.6)

static func font() -> Font:
	return INTRO.font()

static var _boxes := {}
## A panel's look: dark, a round edge in `col`, and that colour glowing round it
static func skin(col: Color, rad := 14, width := 2, glow := 8, fill := 0.86, bg := PANEL) -> StyleBoxFlat:
	var key := [col, rad, width, glow, fill, bg]
	if not _boxes.has(key):
		if _boxes.size() > 400:   # (cards that light up make a new one each frame)
			_boxes.clear()
		var s := StyleBoxFlat.new()
		s.bg_color = Color(bg, fill)
		s.border_color = col
		s.set_border_width_all(width)
		s.set_corner_radius_all(rad)
		s.corner_detail = 8
		s.shadow_color = Color(col, 0.22 * col.a)
		s.shadow_size = glow
		s.content_margin_left = 14
		s.content_margin_right = 14
		s.content_margin_top = 6
		s.content_margin_bottom = 6
		_boxes[key] = s
	return _boxes[key]

static func box(on: CanvasItem, r: Rect2, col: Color, rad := 14, width := 2, glow := 8, fill := 0.86, bg := PANEL) -> void:
	skin(col, rad, width, glow, fill, bg).draw(on.get_canvas_item(), r)

static func wide(s: String, px: int) -> float:
	return font().get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x

## The size at which s fits into w
static func fit(s: String, px: int, w: float) -> int:
	var n := wide(s, px)
	return px if n <= w else maxi(9, int(px * w / n))

## at: the middle of the line; align -1 from there on, 0 centred, 1 up to there
static func text(on: CanvasItem, s: String, at: Vector2, px: int, col: Color, align := -1, edge := 5) -> void:
	var f := font()
	var p := Vector2(at.x - (wide(s, px) * (0.5 if align == 0 else 1.0) if align >= 0 else 0.0), at.y + px * 0.355)
	if edge > 0:
		on.draw_string_outline(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, edge, Color(0.02, 0.015, 0.03, 0.9 * col.a))
	on.draw_string(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)

static var _caps := {}
## A mushroom. at: the middle of the cap's underside, R: half its width and its height
static func shroom(on: CanvasItem, at: Vector2, R: Vector2, c: Color, stalk := 0.0, warts := 7, tilt := 0.0, look := 2, thick := 0.2, s := 1.0) -> void:
	var key := [R, c, stalk, warts, look]
	if not _caps.has(key):
		_caps[key] = INTRO._build(R, c, stalk, warts, look, thick)
	on.draw_set_transform(at, tilt, Vector2(s, s))
	on.draw_mesh(_caps[key], null)
	var rim: PackedVector2Array = INTRO._rim(R)
	on.draw_polyline(rim, c.darkened(0.8), 2.0, true)
	on.draw_line(Vector2(-R.x, 0), Vector2(R.x, 0), c.darkened(0.55), 2.0, true)
	on.draw_set_transform_matrix(Transform2D.IDENTITY)

## Its glowing edge
static func glow_rim(on: CanvasItem, at: Vector2, R: Vector2, col: Color, a := 1.0) -> void:
	on.draw_set_transform(at, 0.0, Vector2.ONE)
	var rim: PackedVector2Array = INTRO._rim(R)
	for z: Array in [[9.0, 0.10], [5.0, 0.22], [2.0, 0.95]]:
		on.draw_polyline(rim, Color(col, z[1] * a), z[0], true)
	on.draw_set_transform_matrix(Transform2D.IDENTITY)

static func pill(on: CanvasItem, at: Vector2, s: String, px: int, col: Color, align := 0) -> float:
	var w := wide(s, px) + px * 1.3
	var x := at.x - w * (0.5 if align == 0 else (1.0 if align > 0 else 0.0))
	box(on, Rect2(x, at.y - px * 0.85, w, px * 1.7), col, int(px * 0.85), 0, 0, 1.0, col)
	text(on, s, Vector2(x + w * 0.5, at.y), px, Color(0.04, 0.03, 0.02), 0, 0)
	return w

## A key on a cap
static func key(on: CanvasItem, at: Vector2, s: String, px: int, col: Color) -> void:
	var w := maxf(px * 1.6, wide(s, px) + px * 0.8)
	var r := Rect2(at.x - w * 0.5, at.y - px * 0.8, w, px * 1.6)
	box(on, Rect2(r.position + Vector2(0, 2), r.size), Color(col.darkened(0.45), 1.0), 5, 1, 0, 1.0, col.darkened(0.6))
	box(on, r, Color(col, 0.9), 5, 1, 0, 1.0, Color(0.07, 0.07, 0.09))
	text(on, s, at, px, col.lightened(0.5), 0, 0)

static func coin(on: CanvasItem, c: Vector2, r: float, col := GOLD) -> void:
	on.draw_circle(c, r, col.darkened(0.45), true, -1.0, true)
	on.draw_circle(c, r * 0.8, col, true, -1.0, true)
	on.draw_circle(c, r * 0.56, col.darkened(0.16), true, -1.0, true)
	on.draw_rect(Rect2(c - Vector2(r * 0.11, r * 0.34), Vector2(r * 0.22, r * 0.68)), col.lightened(0.35))

## A spore: a soft ball of light
static func spore(on: CanvasItem, c: Vector2, r: float, col := SPORE) -> void:
	on.draw_circle(c, r * 1.35, Color(col, 0.18), true, -1.0, true)
	on.draw_circle(c, r, col.darkened(0.35), true, -1.0, true)
	on.draw_circle(c, r * 0.78, col, true, -1.0, true)
	on.draw_circle(c - Vector2(r, r) * 0.28, r * 0.24, Color(1, 1, 1, 0.85), true, -1.0, true)

static func skull(on: CanvasItem, c: Vector2, r: float, col := CREAM, dark := Color(0.05, 0.04, 0.07)) -> void:
	on.draw_circle(c + Vector2(0, -r * 0.14), r * 0.78, col, true, -1.0, true)
	on.draw_rect(Rect2(c + Vector2(-r * 0.42, r * 0.3), Vector2(r * 0.84, r * 0.56)), col)
	for s in [-1.0, 1.0]:
		on.draw_circle(c + Vector2(s * r * 0.31, -r * 0.08), r * 0.22, dark, true, -1.0, true)
		on.draw_line(c + Vector2(s * r * 0.16, r * 0.56), c + Vector2(s * r * 0.16, r * 0.86), dark, maxf(1.0, r * 0.1))

## A round bar. ghost: what it was a moment ago
static func bar(on: CanvasItem, r: Rect2, f: float, ghost: float, col: Color, ticks := 0, rim := Color(1, 1, 1, 0.28)) -> void:
	var rad := int(r.size.y * 0.5)
	box(on, r, Color(0, 0, 0, 0.0), rad, 0, 0, 0.78, Color(0.01, 0.01, 0.02))
	var inner := r.grow(-minf(2.0, r.size.y * 0.15))
	var least := inner.size.y
	if ghost > f and ghost > 0.0:
		box(on, Rect2(inner.position, Vector2(maxf(least, inner.size.x * ghost), inner.size.y)), Color(0, 0, 0, 0), rad, 0, 0, 0.7, Color(1.0, 0.95, 0.85))
	if f > 0.0:
		var w := maxf(least, inner.size.x * f)
		box(on, Rect2(inner.position, Vector2(w, inner.size.y)), Color(0, 0, 0, 0), rad, 0, 0, 1.0, col)
		if inner.size.y >= 7.0 and w > least:   # a shine along the top
			box(on, Rect2(inner.position + Vector2(rad * 0.5, inner.size.y * 0.14), Vector2(maxf(1.0, w - rad), inner.size.y * 0.28)), Color(0, 0, 0, 0), rad, 0, 0, 0.32, Color(1, 1, 1))
	for i in range(1, ticks):
		var x := inner.position.x + inner.size.x * i / ticks
		on.draw_line(Vector2(x, inner.position.y + 1), Vector2(x, inner.end.y - 1), Color(0, 0, 0, 0.4), 1.5)
	if rim.a > 0.0:
		box(on, r, rim, rad, 1, 0, 0.0)

## A colour for each kind of upgrade (by its icon), so three cards never look like the same one
const ICON_COLS := {"damage": Color(1.0, 0.5, 0.24), "rate": Color(1.0, 0.74, 0.3), "health": Color(0.95, 0.32, 0.4), "potion": Color(0.45, 0.92, 0.85),
	"speed": Color(0.35, 0.8, 1.0), "jump": Color(0.42, 0.72, 1.0), "coin": Color(1.0, 0.8, 0.3), "magnet": Color(0.72, 0.5, 1.0),
	"crit": Color(0.92, 0.42, 0.9), "multi": Color(0.5, 0.88, 0.42), "area": Color(0.4, 0.88, 0.72), "frost": Color(0.55, 0.85, 1.0), "bolt": Color(1.0, 0.92, 0.4),
	"boom": Color(1.0, 0.72, 0.28), "jaw": Color(0.75, 0.95, 0.25), "bounce": Color(0.35, 0.95, 0.85), "slam": Color(1.0, 0.45, 0.75), "bloom": Color(1.0, 0.45, 0.65),
	"ling": Color(1.0, 0.75, 0.25), "puff": Color(0.8, 0.85, 1.0), "shy": Color(0.62, 0.7, 1.0), "wind": Color(0.45, 0.9, 1.0)}
