extends Control
## Combos on the upgrade cards (2026-12-26). Two certain upgrades make a new power (prototypes.gd EVOS):
## a card that completes one says COMBO! in gold with both icons, one that starts one says quietly what
## it needs, and this row over the cards lists the halves you have. Also the icons of all upgrades.
## Loaded by path from hud.gd.

const UI := preload("res://mush_ui.gd")
var halves: Array = []   # prototypes.gd halves()

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func tell(list: Array, below := 0.0) -> void:   # (below: room for a COMBO! ribbon)
	halves = list
	visible = not list.is_empty()
	custom_minimum_size.y = 34.0 * (2 if halves.size() > 3 else 1) + below   # (more than three: two rows)
	queue_redraw()

func _draw() -> void:
	var per := halves.size() if halves.size() <= 3 else ceili(halves.size() * 0.5)
	for i in range(0, halves.size(), maxi(per, 1)):
		_row(halves.slice(i, i + per), 34.0 * (i / per), i == 0)

func _row(some: Array, y: float, first: bool) -> void:
	var px := 14
	var wides: Array = some.map(func(h): return 62.0 + UI.wide("%s = %s" % [h["need"], h["evo"]], px) + 14.0)
	var head := UI.wide("YOU NEED", 13) + 12.0 if first else 0.0
	var all := head + 8.0 * (some.size() - 1)
	for w in wides:
		all += w
	var k := minf(1.0, size.x / maxf(all, 1.0))
	draw_set_transform(Vector2((size.x - all * k) * 0.5, y + 17.0 * (1.0 - k)), 0.0, Vector2(k, k))
	var x := 0.0
	if first:
		UI.text(self, "YOU NEED", Vector2(x, 17), 13, UI.GOLD, -1, 4)
		x += head
	for i in some.size():
		var h: Dictionary = some[i]
		UI.box(self, Rect2(x, 2, wides[i], 30), Color(h["color"], 0.6), 15, 1, 0, 0.9)
		dot(self, h["icon"], Vector2(x + 17, 17), 11.0, h["color"], true)
		UI.text(self, "+", Vector2(x + 32, 17), 13, UI.CREAM, 0, 3)
		dot(self, h["need_icon"], Vector2(x + 47, 17), 11.0, h["color"], false)
		var w := UI.wide(h["need"], px)
		UI.text(self, h["need"], Vector2(x + 62, 17), px, UI.CREAM, -1, 3)
		UI.text(self, " = " + h["evo"], Vector2(x + 62 + w, 17), px, h["color"], -1, 3)
		x += wides[i] + 8.0
	draw_set_transform(Vector2.ZERO)

## One upgrade as a round badge: filled = you have it, an empty ring = still missing
static func dot(on: CanvasItem, k: String, at: Vector2, r: float, col: Color, have: bool) -> void:
	on.draw_circle(at, r, col if have else Color(0.05, 0.05, 0.08), true, -1.0, true)
	on.draw_arc(at, r, 0, TAU, 24, col.lightened(0.3) if have else Color(col, 0.7), 1.5, true)
	icon(on, k, at, r * 0.62, Color(0.05, 0.04, 0.06) if have else Color(col, 0.75), 0.4)

## The mark of a card (prototypes.gd mark_cards) along the bottom of it. Returns nothing drawn for a card with no combo.
static func foot(on: CanvasItem, m: Dictionary, r: Rect2, big: bool) -> void:
	var c: Color = m["color"]
	if m["ready"]:
		var px := 20 if big else 16
		UI.box(on, r, UI.GOLD, 10, 2, 0, 1.0, c.darkened(0.72))
		var nm: String = "= " + str(m["evo"]).to_upper()
		UI.text(on, nm, Vector2(r.get_center().x, r.position.y + px * 0.85), UI.fit(nm, px, r.size.x - 12), c.lightened(0.25), 0, 4)
		var y := r.position.y + px * 1.9
		var fs := 15 if big else 13
		for l in lines(m["desc"], r.size.x - 14, fs):
			UI.text(on, l, Vector2(r.get_center().x, y), fs, UI.CREAM, 0, 3)
			y += fs * 1.25
		return
	var px := 13 if big else 12
	var s := "+ %s = %s" % [m["with"], m["evo"]]
	px = UI.fit(s, px, r.size.x - 26)
	var w := UI.wide(s, px) + 24.0
	var x := r.get_center().x - w * 0.5 if big else r.position.x
	dot(on, m["icon"], Vector2(x + 9, r.get_center().y), 9.0, c, false)
	UI.text(on, s, Vector2(x + 24, r.get_center().y), px, c.lerp(UI.SOFT, 0.5), -1, 3)

static func foot_tall(m: Dictionary, w: float, big: bool) -> float:
	if m.is_empty() or not m.has("evo"):
		return 0.0
	if not m["ready"]:
		return 22.0
	var fs := 15 if big else 13
	return (20 if big else 16) * 1.9 + lines(m["desc"], w - 14, fs).size() * fs * 1.25 + (2.0 if big else 0.0)

## Text in the chunky letters, broken to fit
static func lines(s: String, w: float, px: int) -> Array:
	var out: Array = []
	for para in s.split("\n"):
		var line := ""
		for word in para.split(" "):
			var test: String = word if line == "" else line + " " + word
			if line != "" and UI.wide(test, px) > w:
				out.append(line)
				line = word
			else:
				line = test
		out.append(line)
	return out

## A card's text: [[line, size, colour], ...]. The first line of it is what it does, big; the rest is small
static func body(desc: String, w: float, px: int, small: int) -> Array:
	var out: Array = []
	var cut := desc.find("\n")
	var top := desc if cut < 0 else desc.substr(0, cut)
	var fit := UI.fit(top, px, w)
	if fit < px * 0.78:
		fit = int(px * 0.85)
	for l in lines(top, w, fit) if UI.wide(top, fit) > w else [top]:
		out.append([l, fit, UI.CREAM])
	if cut >= 0:
		for l in lines(desc.substr(cut + 1), w, small):
			out.append([l, small, UI.SOFT])
	return out

static func body_tall(b: Array) -> float:
	var t := 0.0
	for l in b:
		t += l[1] * 1.28
	return t

## COMBO! on a gold ribbon (t: seconds, it breathes)
static func ribbon(on: CanvasItem, at: Vector2, px: int, t: float) -> void:
	var k := 1.0 + 0.05 * sin(t * 6.0)
	var w := (UI.wide("COMBO!", px) + px * 1.6) * k
	var h := px * 1.7 * k
	for s in [-1.0, 1.0]:   # its tails
		on.draw_colored_polygon(PackedVector2Array([at + Vector2(s * w * 0.42, -h * 0.22), at + Vector2(s * (w * 0.5 + px), -h * 0.22), at + Vector2(s * (w * 0.5 + px * 0.55), h * 0.2), at + Vector2(s * (w * 0.5 + px), h * 0.62), at + Vector2(s * w * 0.42, h * 0.62)]), UI.GOLD.darkened(0.45))
	UI.box(on, Rect2(at - Vector2(w, h) * 0.5, Vector2(w, h)), UI.GOLD.lightened(0.4), 7, 2, 10, 1.0, UI.GOLD)
	UI.text(on, "COMBO!", at, int(px * k), Color(0.22, 0.08, 0.02), 0, 0)

## An upgrade's icon. w: line widths x this (small ones)
static func icon(on: CanvasItem, k: String, c: Vector2, r: float, ic: Color, w := 1.0) -> void:
	match k:
		"frost":   # a snowflake
			for i in 3:
				var a := Vector2.from_angle(PI / 6.0 + i * PI / 3.0) * r * 0.9
				on.draw_line(c - a, c + a, ic, maxf(1.5, r * 0.17), true)
				for s in [-1.0, 1.0]:
					for z in [-1.0, 1.0]:
						on.draw_line(c + a * s * 0.55, c + a * s * 0.55 + (a * s).rotated(z * 0.9) * 0.36, ic, maxf(1.2, r * 0.13), true)
		"bolt":
			on.draw_colored_polygon(PackedVector2Array([c + Vector2(r * 0.25, -r), c + Vector2(-r * 0.6, r * 0.15), c + Vector2(-r * 0.05, r * 0.15), c + Vector2(-r * 0.25, r), c + Vector2(r * 0.6, -r * 0.2), c + Vector2(r * 0.05, -r * 0.2)]), ic)
		"damage":   # blade
			on.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r), c + Vector2(r * 0.22, r * 0.45), c + Vector2(-r * 0.22, r * 0.45)]), ic)
			on.draw_line(c + Vector2(-r * 0.5, r * 0.5), c + Vector2(r * 0.5, r * 0.5), ic, 4.0 * w)
			on.draw_line(c + Vector2(0, r * 0.5), c + Vector2(0, r * 0.95), ic, 5.0 * w)
		"rate":   # stacked chevrons
			for i in 3:
				var y := -r * 0.6 + i * r * 0.5
				on.draw_polyline(PackedVector2Array([c + Vector2(-r * 0.6, y + r * 0.3), c + Vector2(0, y - r * 0.1), c + Vector2(r * 0.6, y + r * 0.3)]), ic, 5.0 * w, true)
		"multi":   # three shards
			for i in 3:
				var off := Vector2((i - 1) * r * 0.55, 0)
				on.draw_colored_polygon(PackedVector2Array([c + off + Vector2(0, -r * 0.8), c + off + Vector2(r * 0.18, r * 0.6), c + off + Vector2(-r * 0.18, r * 0.6)]), ic)
		"speed":   # arrows
			for i in 2:
				var y := (i - 0.5) * r * 0.7
				on.draw_line(c + Vector2(-r * 0.8, y), c + Vector2(r * 0.6, y), ic, 4.0 * w)
				on.draw_colored_polygon(PackedVector2Array([c + Vector2(r * 0.9, y), c + Vector2(r * 0.45, y - r * 0.28), c + Vector2(r * 0.45, y + r * 0.28)]), ic)
		"health":   # cross
			on.draw_rect(Rect2(c - Vector2(r * 0.22, r * 0.75), Vector2(r * 0.44, r * 1.5)), ic)
			on.draw_rect(Rect2(c - Vector2(r * 0.75, r * 0.22), Vector2(r * 1.5, r * 0.44)), ic)
		"magnet":
			on.draw_arc(c, r * 0.6, PI, TAU, 20, ic, 8.0 * w, true)
			on.draw_line(c + Vector2(-r * 0.6, 0), c + Vector2(-r * 0.6, r * 0.6), ic, 8.0 * w)
			on.draw_line(c + Vector2(r * 0.6, 0), c + Vector2(r * 0.6, r * 0.6), ic, 8.0 * w)
		"jump":
			on.draw_polyline(PackedVector2Array([c + Vector2(-r * 0.7, r * 0.1), c + Vector2(0, -r * 0.6), c + Vector2(r * 0.7, r * 0.1)]), ic, 6.0 * w, true)
			on.draw_polyline(PackedVector2Array([c + Vector2(-r * 0.7, r * 0.7), c + Vector2(0, 0), c + Vector2(r * 0.7, r * 0.7)]), ic, 6.0 * w, true)
		"crit":   # four-point star
			on.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r), c + Vector2(r * 0.2, -r * 0.2), c + Vector2(r, 0), c + Vector2(r * 0.2, r * 0.2),
				c + Vector2(0, r), c + Vector2(-r * 0.2, r * 0.2), c + Vector2(-r, 0), c + Vector2(-r * 0.2, -r * 0.2)]), ic)
		"coin":
			on.draw_circle(c, r * 0.75, ic.darkened(0.2))
			on.draw_circle(c, r * 0.55, ic)
		"potion":
			on.draw_circle(c + Vector2(0, r * 0.2), r * 0.6, ic)
			on.draw_rect(Rect2(c + Vector2(-r * 0.18, -r * 0.8), Vector2(r * 0.36, r * 0.6)), ic)
		"area":   # rings
			on.draw_arc(c, r * 0.35, 0, TAU, 20, ic, 4.0 * w, true)
			on.draw_arc(c, r * 0.8, 0, TAU, 28, ic, 3.0 * w, true)
		"boom":   # a shroom about to go off
			_cap(on, c + Vector2(0, r * 0.15), r * 0.72, ic)
			for i in 3:
				var a := Vector2.from_angle(-PI * 0.5 + (i - 1) * 0.75)
				on.draw_line(c + Vector2(0, r * 0.1) + a * r * 0.82, c + Vector2(0, r * 0.1) + a * r * 1.12, ic, maxf(1.5, 3.5 * w), true)
		"jaw":   # teeth, above and below
			for s in [-1.0, 1.0]:
				var t := PackedVector2Array([c + Vector2(-r * 0.85, s * r * 0.75), c + Vector2(r * 0.85, s * r * 0.75)])
				for i in 7:
					t.append(c + Vector2(r * (0.85 - i * 0.2833), s * r * (0.42 if i % 2 == 0 else 0.0)))
				on.draw_colored_polygon(t, ic)
		"bounce":   # a cap, and up
			_cap(on, c + Vector2(0, r * 0.5), r * 0.6, ic)
			on.draw_polyline(PackedVector2Array([c + Vector2(-r * 0.45, -r * 0.35), c + Vector2(0, -r * 0.85), c + Vector2(r * 0.45, -r * 0.35)]), ic, maxf(1.5, 5.0 * w), true)
		"slam":   # down, and a ring
			on.draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.22, -r * 0.95), c + Vector2(r * 0.22, -r * 0.95), c + Vector2(r * 0.22, -r * 0.2), c + Vector2(r * 0.6, -r * 0.2), c + Vector2(0, r * 0.45), c + Vector2(-r * 0.6, -r * 0.2), c + Vector2(-r * 0.22, -r * 0.2)]), ic)
			on.draw_polyline(PackedVector2Array([c + Vector2(-r * 0.95, r * 0.4), c + Vector2(-r * 0.5, r * 0.8), c + Vector2(r * 0.5, r * 0.8), c + Vector2(r * 0.95, r * 0.4)]), ic, maxf(1.5, 4.0 * w), true)
		"bloom":   # five petals
			for i in 5:
				on.draw_circle(c + Vector2.from_angle(-PI * 0.5 + i * TAU / 5.0) * r * 0.55, r * 0.32, ic, true, -1.0, true)
			on.draw_circle(c, r * 0.2, ic.darkened(0.55), true, -1.0, true)
		"ling":   # a little one with eyes and feet
			_cap(on, c - Vector2(0, r * 0.05), r * 0.8, ic)
			for s in [-1.0, 1.0]:
				on.draw_circle(c + Vector2(s * r * 0.2, r * 0.3), r * 0.09, ic.darkened(0.8), true, -1.0, true)
				on.draw_line(c + Vector2(s * r * 0.2, r * 0.6), c + Vector2(s * r * 0.3, r * 0.95), ic, maxf(1.5, 4.0 * w), true)
		"puff":   # a seed on its tuft
			on.draw_arc(c - Vector2(0, r * 0.15), r * 0.75, PI, TAU, 20, ic, maxf(1.5, 4.0 * w), true)
			for i in 3:
				on.draw_line(c + Vector2((i - 1) * r * 0.72, -r * 0.15), c + Vector2(0, r * 0.7), ic, maxf(1.2, 3.0 * w), true)
			on.draw_circle(c + Vector2(0, r * 0.75), r * 0.2, ic, true, -1.0, true)
		"shy":   # a shield
			on.draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.7, -r * 0.75), c + Vector2(0, -r * 0.95), c + Vector2(r * 0.7, -r * 0.75), c + Vector2(r * 0.6, r * 0.2), c + Vector2(0, r * 0.95), c + Vector2(-r * 0.6, r * 0.2)]), ic)
		"wind":   # two gusts
			for s in [-1.0, 1.0]:
				on.draw_line(c + Vector2(-r * 0.9, s * r * 0.22), c + Vector2(r * 0.35, s * r * 0.22), ic, maxf(1.5, 4.0 * w), true)
				on.draw_arc(c + Vector2(r * 0.35, s * r * 0.52), r * 0.3, -PI * 0.5, PI * 0.5, 12, ic, maxf(1.5, 4.0 * w), true)
		_:   # diamond
			on.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r), c + Vector2(r * 0.7, 0), c + Vector2(0, r), c + Vector2(-r * 0.7, 0)]), ic)

## A mushroom: half a cap on a stem
static func _cap(on: CanvasItem, c: Vector2, r: float, ic: Color) -> void:
	var pts := PackedVector2Array()
	for i in 13:
		pts.append(c + Vector2(-cos(i * PI / 12.0) * r, -sin(i * PI / 12.0) * r * 0.85))
	on.draw_colored_polygon(pts, ic)
	on.draw_rect(Rect2(c + Vector2(-r * 0.3, 0), Vector2(r * 0.6, r * 0.75)), ic)
