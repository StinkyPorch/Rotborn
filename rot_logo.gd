extends Control
## The logo (2026-12-27): a crowned toadstool over the word, flat, in two colours. Drawn from its outlines, so it
## is sharp at any size, and every part can move by itself. Used by the loading screen (loading.gd, warmup.gd: the
## mushroom fills up as the game loads), the intro and the title (menus.gd). splash.png is its first picture.
##
## Units: a letter is 1 high, x from the middle, y up from the line the word stands on.

const BACK := Color(0.055, 0.083, 0.079)    # (also project.godot boot_splash/bg_color)
const CREAM := Color(0.916, 0.876, 0.773)
const RED := Color(0.767, 0.171, 0.143)
const DIM := Color(0.105, 0.145, 0.138)     # the mushroom before it is filled
const WIDE := 7.14
const LOW := -0.2
const HIGH := 3.02
const MID := 1.41
const FIT := 166.7                          # one unit in a 1920x1080 window
const GAP := 0.3
const LETTERS := {
	"R": [0.74, [[-.05,1],[.46,1],[.66,.86],[.66,.60],[.50,.47],[.80,-.06],[.50,0],[.32,.40],[.27,.40],[.27,.06],[.34,0],[-.06,0],[.02,.07],[.02,.92]], [[[.27,.84],[.37,.84],[.43,.78],[.43,.63],[.36,.56],[.27,.56]]]],
	"O": [0.74, [[.37,1.03],[.62,.90],[.74,.66],[.74,.34],[.62,.10],[.37,-.03],[.12,.10],[0,.34],[0,.66],[.12,.90]], [[[.37,.80],[.48,.64],[.48,.36],[.37,.20],[.26,.36],[.26,.64]]]],
	"T": [0.78, [[-.03,1.04],[.08,1.0],[.70,1.0],[.81,1.04],[.79,.68],[.70,.79],[.515,.79],[.515,.10],[.39,-.20],[.265,.10],[.265,.79],[.08,.79],[-.01,.68]], []],
	"B": [0.70, [[-.05,1],[.44,1],[.62,.88],[.62,.64],[.53,.53],[.69,.42],[.69,.14],[.50,0],[-.05,0],[.02,.07],[.02,.93]], [[[.27,.84],[.36,.84],[.41,.78],[.41,.66],[.35,.60],[.27,.60]], [[.27,.44],[.39,.44],[.46,.37],[.46,.23],[.38,.16],[.27,.16]]]],
	"N": [0.80, [[-.05,1],[.22,1],[.54,.44],[.54,.93],[.48,1],[.86,1],[.79,.93],[.79,-.16],[.54,.05],[.26,.52],[.26,.07],[.33,0],[-.06,0],[.02,.07],[.02,.93]], []]}
const SPOTS := [[0.0, 2.11, .17, .14], [-.46, 2.01, .12, .12], [.46, 2.01, .12, .12], [-.24, 1.83, .06, .05], [.24, 1.83, .06, .05], [-.70, 1.84, .06, .06], [.70, 1.84, .06, .06]]
const CAP_Y := 1.63          # the cap's flat underside, what it is squashed from
const CROWN_AT := Vector2(0, 2.59)

static var _word: Array = []     # per letter: {fill: [polygons without holes], edge: [outlines], mid: where it stands, dots}
static var _cap: PackedVector2Array
static var _stem: PackedVector2Array
static var _crown: PackedVector2Array

static func _pts(a: Array, off := Vector2.ZERO) -> PackedVector2Array:
	return PackedVector2Array(a.map(func(p): return Vector2(p[0], p[1]) + off))

static func _make() -> void:
	if not _word.is_empty():
		return
	var x := 0.05 - 3.52
	for ch in "ROTBORN":
		var L: Array = LETTERS[ch]
		var off := Vector2(x, 0)
		var outer := _pts(L[1], off)
		var holes: Array = L[2].map(func(h): return _pts(h, off))
		var fill: Array = [outer]
		if not holes.is_empty():   # cut down through the holes: two halves without any
			var cut := x + 0.34
			fill = []
			for side in [[-1.0, cut], [cut, x + 2.0]]:
				var l: float = x - 1.0 if side[0] == -1.0 else side[0]
				var bits: Array = Geometry2D.intersect_polygons(outer, PackedVector2Array([Vector2(l, -1), Vector2(side[1], -1), Vector2(side[1], 2), Vector2(l, 2)]))
				for h in holes:
					var next: Array = []
					for b in bits:
						next.append_array(Geometry2D.clip_polygons(b, h))
					bits = next
				fill.append_array(bits)
		_word.append({"fill": fill, "edge": [outer] + holes, "mid": Vector2(x + L[0] * 0.5, 0), "dots": _dots(fill)})
		x += L[0] + GAP - (0.05 if _word.size() == 1 else 0.0)
	var cap: Array = []
	for i in 49:
		cap.append([0.95 * cos(i * PI / 48.0), 1.75 + 0.72 * sin(i * PI / 48.0)])
	_cap = _pts(cap + [[-.72, CAP_Y], [.72, CAP_Y]])
	_stem = _pts([[-.20, 1.57], [.20, 1.57], [.15, 1.41], [.21, 1.25], [-.21, 1.25], [-.15, 1.41]])
	_crown = _pts([[-.42, 2.51], [-.50, 2.87], [-.24, 2.69], [0, 2.99], [.24, 2.69], [.50, 2.87], [.42, 2.51], [.20, 2.575], [0, 2.59], [-.20, 2.575]], -CROWN_AT)

## Places all over a letter, for the spores that settle into it
static func _dots(fill: Array) -> PackedVector2Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var out := PackedVector2Array()
	var y := 0.0
	while y < 1.05:
		var x := -4.0
		while x < 4.0:
			var p := Vector2(x + rng.randf() * 0.05, y - 0.15 + rng.randf() * 0.05)
			if fill.any(func(f): return Geometry2D.is_point_in_polygon(p, f)):
				out.append(p)
			x += 0.075
		y += 0.075
	return out

# ---------------- Drawing ----------------
static func _shape(ci: RID, pts: PackedVector2Array, xf: Transform2D, col: Color, edge := true) -> void:
	if col.a <= 0.003 or pts.size() < 3:
		return
	var p := xf * pts
	RenderingServer.canvas_item_add_polygon(ci, p, PackedColorArray([col]))
	if edge:
		_edge(ci, p, col)

static func _edge(ci: RID, p: PackedVector2Array, col: Color) -> void:   # (smooths the outline)
	var q := p.duplicate()
	q.append(p[0])
	RenderingServer.canvas_item_add_polyline(ci, q, PackedColorArray([col]), 1.0, true)

static func _oval(o: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in 28:
		out.append(Vector2(o[0] + o[2] * cos(i * TAU / 28.0), o[1] + o[3] * sin(i * TAU / 28.0)))
	return out

## From units to pixels: `one` = pixels per unit, `mid` = where the middle of the whole logo goes
static func place(mid: Vector2, one: float) -> Transform2D:
	return Transform2D(Vector2(one, 0), Vector2(0, -one), mid + Vector2(0, MID * one))

static func fit(size: Vector2) -> float:
	return FIT * minf(size.x / 1920.0, size.y / 1080.0)

## How it stands: what isn't there is as it is in the finished logo.
##   fill 0..1 the mushroom's colour, from the ground up     squash 1 = as it is, less = pressed down
##   crown [y above its place, turned by, alpha]             word per letter [y, scale, alpha]
##   shine where a streak of light is (x)                    spores [[place, radius, colour]...]
static func paint(ci: RID, xf: Transform2D, s: Dictionary = {}) -> void:
	_make()
	var sq: float = s.get("squash", 1.0)
	var wide := 1.0 + (1.0 - sq) * 0.6
	var foot := 1.25   # (the ground it stands on)
	var m := xf * Transform2D(Vector2(wide, 0), Vector2(0, sq), Vector2(0, foot * (1.0 - sq)))
	var parts: Array = [[_stem, CREAM], [_cap, RED]]
	for o in SPOTS:
		parts.append([_oval(o), CREAM])
	var full: float = s.get("fill", 1.0)
	if full < 1.0:
		_shape(ci, _stem, m, DIM)
		_shape(ci, _cap, m, DIM)
		var up := lerpf(1.24, 2.48, full)
		var under := PackedVector2Array([Vector2(-2, 1), Vector2(2, 1), Vector2(2, up), Vector2(-2, up)])
		for p in parts:
			for bit in Geometry2D.intersect_polygons(p[0], under):
				_shape(ci, bit, m, p[1])
	else:
		for p in parts:
			_shape(ci, p[0], m, p[1])
	var cr: Array = s.get("crown", [0.0, 0.0, 1.0])
	if cr[2] > 0.0:
		var head := m * (CROWN_AT + Vector2(0, 0))
		var turn := Transform2D(cr[1], Vector2.ZERO)
		_shape(ci, _crown, Transform2D(xf.x, xf.y, head + xf.basis_xform(Vector2(0, cr[0]))) * turn, Color(CREAM, cr[2]))
	var word: Array = s.get("word", [])
	for i in _word.size():
		var w: Array = word[i] if i < word.size() else [0.0, 1.0, 1.0]
		if w[2] <= 0.003 or w[1] <= 0.01:
			continue
		var L: Dictionary = _word[i]
		var at: Vector2 = L["mid"]
		var lx := xf * Transform2D(Vector2(w[1], 0), Vector2(0, w[1]), at * (1.0 - w[1]) + Vector2(0, w[0]))
		for f in L["fill"]:
			_shape(ci, f, lx, Color(CREAM, w[2]), false)
		for e in L["edge"]:
			_edge(ci, lx * e, Color(CREAM, w[2]))
		if s.has("shine"):
			var x: float = s["shine"]
			for f in L["fill"]:
				for band in [[0.55, 0.35], [0.22, 0.6]]:
					for bit in Geometry2D.intersect_polygons(f, PackedVector2Array([Vector2(x - band[0], -.3), Vector2(x + band[0], -.3), Vector2(x + band[0] + .5, 1.2), Vector2(x - band[0] + .5, 1.2)])):
						_shape(ci, bit, lx, Color(1, 1, 1, band[1] * w[2]), false)
	for d in s.get("spores", []):
		RenderingServer.canvas_item_add_circle(ci, xf * d[0], maxf(0.6, d[1] * xf.x.x), d[2], true)

# ---------------- The intro ----------------
# Three ways for the crown and the word to come (menus.gd plays `intro`). Each starts from the filled mushroom the
# loading screen ends on, and stands finished from READY[kind] on.
static var intro := "crowning"
const HOLD := 1.2            # and stands there this long before it goes to its place on the title
const READY := {"crowning": 1.75, "fade": 2.3, "spores": 2.7}
const LANDS := 1.3           # the crown's landing (seconds in), for the sound

static func _back(k: float) -> float:   # goes past the end a little and settles
	k = clampf(k, 0.0, 1.0) - 1.0
	return 1.0 + 2.6 * k * k * k + 1.6 * k * k

static func pose(kind: String, t: float) -> Dictionary:
	match kind:
		"crowning":   # it ducks, the letters jump up from the middle outward, the crown drops on its head
			var s := {"word": []}
			var sq := 1.0 - 0.13 * sin(clampf((t - 0.15) / 0.3, 0.0, 1.0) * PI)
			var hop := 0.0
			for i in 7:
				var k := (t - 0.32 - absi(i - 3) * 0.075) / 0.42
				s["word"].append([(1.0 - _back(k)) * -0.45, lerpf(0.55, 1.0, _back(k)), clampf(k * 3.5, 0.0, 1.0)])
			var fall := clampf((t - LANDS + 0.38) / 0.38, 0.0, 1.0)
			var y := 2.6 * (1.0 - fall * fall)
			var turn := 0.5 * (1.0 - fall)
			var after := t - LANDS
			if after > 0.0:
				var b := exp(-after * 7.0)
				sq -= 0.24 * b * cos(after * 19.0)
				hop = 0.045 * b * absf(sin(after * 14.0))
				y = 0.30 * absf(sin(clampf(after / 0.34, 0.0, 1.0) * PI)) if after < 0.34 else 0.0
				turn = -0.10 * exp(-after * 4.5) * sin(after * 13.0)
				for w in s["word"]:
					w[0] += hop
				s["spores"] = _puff(after)
			s["squash"] = sq
			s["crown"] = [y, turn, clampf(fall * 5.0, 0.0, 1.0)]
			return s
		"fade":   # everything comes out of the dark, slowly, then a streak of light runs over it
			var s := {"word": []}
			for i in 7:
				var k := smoothstep(0.3 + i * 0.07, 1.2 + i * 0.07, t)
				s["word"].append([-0.06 * (1.0 - k), 1.0, k])
			var c := smoothstep(0.9, 1.7, t)
			s["crown"] = [0.18 * (1.0 - c), 0.0, c]
			if t > 1.5 and t < 2.9:
				s["shine"] = lerpf(-4.8, 4.8, smoothstep(1.5, 2.9, t))
			return s
		"spores":   # it lets go of its spores, and they settle into the word
			var s := {"word": [], "spores": []}
			_make()
			s["squash"] = 1.0 - 0.16 * sin(clampf(t / 0.35, 0.0, 1.0) * PI) + 0.07 * sin(clampf((t - 0.35) / 0.3, 0.0, 1.0) * PI)
			for i in 7:
				s["word"].append([0.0, 1.0, smoothstep(1.55 + absi(i - 3) * 0.07, 2.0 + absi(i - 3) * 0.07, t)])
				var dots: PackedVector2Array = _word[i]["dots"]
				for j in dots.size():
					var h := _chance(j, i)
					var h2 := _chance(j, i + 9)
					var k := clampf((t - 0.3 - h * 0.45) / (0.95 + h2 * 0.35), 0.0, 1.0)
					var gone := smoothstep(1.8, 2.2, t)
					if k <= 0.0 or gone >= 1.0:
						continue
					var from := Vector2((h2 - 0.5) * 1.7, 1.66)
					var out := from + Vector2((h2 - 0.5) * 5.0, 0.3 + h * 1.5)
					var e := k * k * (3.0 - 2.0 * k)
					var at := from.lerp(out, e).lerp(out.lerp(dots[j], e), e) + Vector2(sin(t * 5.0 + h * 30.0), cos(t * 4.0 + h2 * 30.0)) * 0.07 * (1.0 - e)
					s["spores"].append([at, 0.018 + 0.012 * h, Color(CREAM, minf(1.0, k * 6.0) * (1.0 - gone))])
			var c := smoothstep(1.9, 2.45, t)
			s["crown"] = [0.5 * (1.0 - _back((t - 1.9) / 0.55)), 0.0, c]
			return s
	return {}

static func _chance(a: int, b: int) -> float:   # 0..1, always the same for the same two
	return float(rand_from_seed(a * 7919 + b * 104729 + 17)[0] % 1000) / 1000.0

static func _puff(after: float) -> Array:
	var out: Array = []
	if after < 0.9:
		for i in 14:
			var h := _chance(i, 3)
			var side := 1.0 if i % 2 else -1.0
			var k := 1.0 - exp(-after * (3.0 + h * 2.0))
			out.append([Vector2(side * (0.5 + 0.4 * _chance(i, 4) + k * (0.3 + h * 1.0)), 1.62 + k * (_chance(i, 5) - 0.2) * 0.9), 0.035 * (1.0 - after / 0.9) * (0.6 + h), Color(CREAM, 0.8 * (1.0 - after / 0.9))])
	return out

# ---------------- As a node ----------------
var state := {}              # (see paint)
var one := 0.0               # pixels per unit; 0: as the loading screen has it
var backdrop := 0.0          # the flat colour behind it, alpha
var tip := ""                # the loading screen's tip, while it goes away
var tip_font: Font
var mid := Vector2(-1, -1)   # where the middle goes; (-1, -1): the middle of this node

const ONLY_MUSHROOM := {"word": [[0, 1, 0], [0, 1, 0], [0, 1, 0], [0, 1, 0], [0, 1, 0], [0, 1, 0], [0, 1, 0]], "crown": [0.0, 0.0, 0.0]}

## The full mushroom on its flat ground, all over the screen: what the loading screen ends on
static func cover() -> Control:
	var c: Control = load("res://rot_logo.gd").new()
	c.backdrop = 1.0
	c.state = ONLY_MUSHROOM
	var loading = load("res://loading.gd")
	c.tip = loading.tip()
	c.tip_font = loading.font()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	return c

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func small(wide: float) -> void:   # the title menu's
	one = wide / WIDE
	custom_minimum_size = Vector2(wide, (HIGH - LOW) * one)

func _draw() -> void:
	if backdrop > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(BACK, backdrop))
	if tip != "" and state.get("tip", 1.0) > 0.0:
		draw_string(tip_font, Vector2(0, size.y * 0.8), tip, HORIZONTAL_ALIGNMENT_CENTER, size.x, 20, Color(0.86, 0.88, 0.82, state.get("tip", 1.0)))
	paint(get_canvas_item(), place(size * 0.5 if mid.x < 0.0 else mid, one if one > 0.0 else fit(size)), state)
