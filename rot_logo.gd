extends Control
## The logo (2026-12-27): a crowned toadstool over the word, flat, in two colours. Drawn from its outlines, so it
## is sharp at any size, and every part can move by itself. Used by the loading screen (loading.gd, warmup.gd: the
## mushroom fills up as the game loads), the intro and the title (menus.gd). splash.png is its first picture.
##
## Units: a letter is 1 high, x from the middle, y up from the line the word stands on.

const BACK := Color(0.055, 0.083, 0.079)    # (also project.godot boot_splash/bg_color)
const CREAM := Color(0.916, 0.876, 0.773)
const GOLD := Color(0.945, 0.700, 0.235)   # the crown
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
const EYES := [1, 2]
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
	if not _slice.is_empty():
		for bit: PackedVector2Array in Geometry2D.intersect_polygons(p, _slice[0]):
			var q := Transform2D(0.0, _slice[1]) * bit
			RenderingServer.canvas_item_add_polygon(ci, q, PackedColorArray([col]))
			_edge(ci, q, col)
		return
	RenderingServer.canvas_item_add_polygon(ci, p, PackedColorArray([col]))
	if edge:
		_edge(ci, p, col)

## A root: wide at one end, a point at the other, and its colour runs along it
static func _strip(ci: RID, p: PackedVector2Array, c0: Color, c1: Color, w0: float, w1: float) -> void:
	var n := p.size()
	if n < 2:
		return
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	var ids := PackedInt32Array()
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	var line := PackedColorArray()
	for i in n:
		var u := i / float(n - 1)
		var d := (p[mini(i + 1, n - 1)] - p[maxi(i - 1, 0)]).normalized().orthogonal() * lerpf(w0, w1, u) * 0.5
		var c := c0.lerp(c1, u)
		left.append(p[i] + d)
		right.append(p[i] - d)
		pts.append(p[i] + d)
		pts.append(p[i] - d)
		cols.append(c)
		cols.append(c)
		line.append(c)
		if i < n - 1:
			ids.append_array([i * 2, i * 2 + 1, i * 2 + 3, i * 2, i * 2 + 3, i * 2 + 2])
	RenderingServer.canvas_item_add_triangle_array(ci, ids, pts, cols)
	RenderingServer.canvas_item_add_polyline(ci, left, line, 1.2, true)
	RenderingServer.canvas_item_add_polyline(ci, right, line, 1.2, true)

static func _items(ci: RID, xf: Transform2D, items: Array) -> void:
	for it: Array in items:
		if it.size() > 4:
			_strip(ci, xf * (it[0] as PackedVector2Array), it[1], it[2], it[3] * xf.x.x, it[4] * xf.x.x)
		elif it.size() > 2:
			RenderingServer.canvas_item_add_polyline(ci, xf * (it[0] as PackedVector2Array), PackedColorArray([it[1]]), maxf(1.0, it[2] * xf.x.x), true)
		else:
			_shape(ci, it[0], xf, it[1])

## Everything after this is drawn only on one side of a cut, and moved along it
static var _slice: Array = []   # [the side (pixels), moved by]
static func _cut(xf: Transform2D, c: Array, side: float) -> void:
	var d := Vector2(cos(c[1]), sin(c[1]))
	var n := d.orthogonal() * side
	var at: Vector2 = c[0]
	_slice = [xf * PackedVector2Array([at - d * 30.0, at + d * 30.0, at + d * 30.0 + n * 30.0, at - d * 30.0 + n * 30.0]), xf.basis_xform((d * side + n * 0.12) * float(c[2]))]

static func _dust(ci: RID, xf: Transform2D, d: Array) -> void:   # hundreds of them: six-sided, all in one go
	var places: PackedVector2Array = xf * (d[0] as PackedVector2Array)
	var pts := PackedVector2Array()
	var ids := PackedInt32Array()
	var six := PackedVector2Array()
	for i in 6:
		six.append(Vector2(cos(i * TAU / 6.0), sin(i * TAU / 6.0)) * xf.x.x)
	for i in places.size():
		var r: float = d[1][i]
		if r <= 0.0015:
			continue
		var at := pts.size()
		for c in six:
			pts.append(places[i] + c * r)
		ids.append_array([at, at + 1, at + 2, at, at + 2, at + 3, at, at + 3, at + 4, at, at + 4, at + 5])
	if not ids.is_empty():
		RenderingServer.canvas_item_add_triangle_array(ci, ids, pts, PackedColorArray([d[2]]))

static func _put_crown(ci: RID, shape: PackedVector2Array, xf: Transform2D, a: float, s: Dictionary) -> void:
	_shape(ci, shape, xf, Color(CREAM.lerp(GOLD, s.get("gild", 1.0)), a))
	var g: float = s.get("glint", 0.0)
	if g <= 0.0 or g >= 1.0:
		return
	var x := lerpf(-0.95, 0.95, smoothstep(0.0, 0.62, g))
	for band in [[0.0, 0.13, 0.95], [0.20, 0.045, 0.7]]:
		var l: float = x - band[0]
		for bit in Geometry2D.intersect_polygons(shape, PackedVector2Array([Vector2(l - band[1] - 0.12, -0.3), Vector2(l + band[1] - 0.12, -0.3), Vector2(l + band[1] + 0.12, 0.6), Vector2(l - band[1] + 0.12, 0.6)])):
			_shape(ci, bit, xf, Color(1.0, 0.97, 0.86, band[2] * a), false)
	var u := clampf((g - 0.45) / 0.55, 0.0, 1.0)
	if u > 0.0 and u < 1.0:
		var r := 0.34 * sin(u * PI)
		var star := PackedVector2Array()
		for i in 16:
			var k: float = r * ([1.0, 0.20, 0.36, 0.20][i % 4] if i % 4 else 1.0)
			star.append(Vector2(cos(i * TAU / 16.0), sin(i * TAU / 16.0)) * k)
		_shape(ci, star, xf * Transform2D(0.5 * u, shape[5] if shape.size() > 5 else Vector2.ZERO), Color(1.0, 0.98, 0.9, a))

const CROWN_LIFT := 0.35     # the crown of spores comes together this high over its place
static var _gold := PackedVector2Array()
static func crown_dots() -> PackedVector2Array:
	if _gold.is_empty():
		_make()
		for iy in 12:
			for ix in 22:
				var p := Vector2(-0.52 + ix * 0.05, -0.1 + iy * 0.05)
				if Geometry2D.is_point_in_polygon(p, _crown):
					_gold.append(p + CROWN_AT + Vector2(0, CROWN_LIFT))
	return _gold

static func _edge(ci: RID, p: PackedVector2Array, col: Color) -> void:   # (smooths the outline)
	var q := p.duplicate()
	q.append(p[0])
	RenderingServer.canvas_item_add_polyline(ci, q, PackedColorArray([col]), 1.0, true)

static func _oval(o: Array, n := 28) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in n:
		out.append(Vector2(o[0] + o[2] * cos(i * TAU / n), o[1] + o[3] * sin(i * TAU / n)))
	return out

## From units to pixels: `one` = pixels per unit, `mid` = where the middle of the whole logo goes
static func place(mid: Vector2, one: float) -> Transform2D:
	return Transform2D(Vector2(one, 0), Vector2(0, -one), mid + Vector2(0, MID * one))

static func fit(size: Vector2) -> float:
	return FIT * minf(size.x / 1920.0, size.y / 1080.0)

## How it stands: what isn't there is as it is in the finished logo.
##   fill 0..1 the mushroom's colour, from the ground up     squash 1 = as it is, less = pressed down
##   crown [y above its place, turned by, alpha]             word per letter [y, scale, alpha]
##   crown_at [place, turned by, squash]: the crown somewhere else (it bounces over the letters)
##   dip per letter: pressed down, 0..1     eyes {look: where to, each -1..1, open: 0..1, lids: [left, right] 1 = wide}
##   body [moved by, turned by, size]: the whole mushroom, from its foot     feet [step, spread]     hide: no mushroom
##   word may go on with [.., moved by x, turned by]     full per letter: filled from below, 0..1
##   under, over: more shapes, [points, colour] or [points, colour, width] for a line     dust [places, sizes, colour]
##   slide, halves: cut in two along [place, angle, how far apart]     sprout: how far each point of the crown is out
##   gild how golden the crown is (1)     glint 0..1: a light runs over it and ends as a star on its tip
##   shine where a streak of light is (x)                    spores [[place, radius, colour]...]
static func paint(ci: RID, xf: Transform2D, s: Dictionary = {}) -> void:
	_make()
	var sq: float = s.get("squash", 1.0)
	var wide := 1.0 + (1.0 - sq) * 0.6
	var foot := 1.25   # (the ground it stands on)
	var bd: Array = s.get("body", [Vector2.ZERO, 0.0, Vector2.ONE])
	var size: Vector2 = bd[2]
	var heart := Vector2(0, 0.65 * size.y)   # (what it turns about)
	var b := Transform2D(0.0, bd[0] + Vector2(0, foot)) * Transform2D(0.0, heart) * Transform2D(bd[1], Vector2.ZERO) * Transform2D(0.0, -heart) * Transform2D(0.0, size, 0.0, Vector2.ZERO) * Transform2D(0.0, Vector2(0, -foot))
	_items(ci, xf, s.get("under", []))
	var m := xf * b * Transform2D(Vector2(wide, 0), Vector2(0, sq), Vector2(0, foot * (1.0 - sq)))
	if s.has("slide"):
		var c: Array = s["slide"]
		var rest := s.duplicate()
		rest.erase("slide")
		for k in ["under", "over", "spores", "crown_at"]:
			rest.erase(k)
		rest["word"] = ONLY_MUSHROOM["word"]
		for side in [1.0, -1.0]:
			_cut(xf, c, side)
			paint(ci, xf, rest)
			_slice = []
		s = s.duplicate()
		s["hide"] = true
	if s.has("feet"):
		for side in [-1.0, 1.0]:
			_shape(ci, _oval([side * (0.13 + 0.07 * s["feet"][1]), 1.24 + 0.10 * (s["feet"][0] if side > 0.0 else 1.0 - s["feet"][0]), 0.13, 0.085]), m, CREAM)
	var there: bool = not s.get("hide", false)
	var parts: Array = [[_stem, CREAM], [_cap, RED]]
	var eyes: Dictionary = s.get("eyes", {})
	for i in SPOTS.size():
		var o: Array = SPOTS[i]
		if i in EYES and not eyes.is_empty():
			var lid: float = eyes["lids"][i - 1]
			o = [o[0], o[1], o[2] * (1.0 + 0.18 * (1.0 - lid)), maxf(0.016, o[3] * lid)]
		parts.append([_oval(o, 28 if size.x < 3.0 else 120), CREAM])
	var full: float = s.get("fill", 1.0)
	if not there:
		pass
	elif full < 1.0:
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
	if there and eyes.get("open", 0.0) > 0.01:   # two of its spots are eyes
		for i in EYES:
			var lid: float = eyes["lids"][i - 1]
			if lid > 0.3:
				var big: float = 0.062 * minf(1.0, _back(eyes["open"]))
				var look: Vector2 = eyes["look"]
				_shape(ci, _oval([SPOTS[i][0] + look.x * 0.05, SPOTS[i][1] + look.y * 0.05, big, minf(big, SPOTS[i][3] * lid * 0.8)]), m, BACK)
	var cr: Array = s.get("crown", [0.0, 0.0, 1.0])
	if s.has("crown_at"):
		var c: Array = s["crown_at"]
		var cs: float = s.get("crown_size", 1.0)
		_put_crown(ci, _crown, xf * Transform2D(0.0, c[0]) * Transform2D(c[1], Vector2.ZERO) * Transform2D(Vector2((1.0 + (1.0 - c[2]) * 0.5) * cs * (c[3] if c.size() > 3 else 1.0), 0), Vector2(0, c[2] * cs), Vector2.ZERO), 1.0, s)
	elif cr[2] > 0.0 and there:
		var head := m * (CROWN_AT + Vector2(0, 0))
		var turn := Transform2D(cr[1], Vector2.ZERO)
		var shape := _crown
		if s.has("sprout"):   # (points 0..4 are its tips and dips, from left to right)
			shape = _crown.duplicate()
			var up: Array = s["sprout"]
			for i in [0, 1, 2, 3, 4, 5, 6]:
				shape[i].y = lerpf(-0.16, shape[i].y, up[0] if i < 2 else up[1] if i < 5 else up[2])
		var bx := xf * b
		_put_crown(ci, shape, Transform2D(bx.x, bx.y, head + bx.basis_xform(Vector2(0, cr[0]))) * turn, cr[2], s)
	var word: Array = s.get("word", [])
	for i in _word.size():
		var w: Array = word[i] if i < word.size() else [0.0, 1.0, 1.0]
		if w[2] <= 0.003 or w[1] <= 0.01:
			continue
		var L: Dictionary = _word[i]
		var at: Vector2 = L["mid"]
		var dip: float = s["dip"][i] if s.has("dip") else 0.0
		var lx := xf * Transform2D(Vector2(w[1] * (1.0 + dip * 0.35), 0), Vector2(0, w[1] * (1.0 - dip)), Vector2(at.x * (1.0 - w[1] * (1.0 + dip * 0.35)), w[0]))
		if w.size() > 3:
			var c := Vector2(at.x, 0.5 * w[1] + w[0])
			lx = xf * Transform2D(0.0, Vector2(w[3], 0) + c) * Transform2D(w[4], Vector2.ZERO) * Transform2D(0.0, -c) * xf.affine_inverse() * lx
		var fills: Array = L["fill"]
		if s.has("full") and s["full"][i] < 1.0:
			var top: float = -0.22 + 1.28 * s["full"][i]
			fills = []
			for f in L["fill"]:
				fills.append_array(Geometry2D.intersect_polygons(f, PackedVector2Array([Vector2(-9, -1), Vector2(9, -1), Vector2(9, top), Vector2(-9, top)])))
		var halved: Array = s["halves"].get(i, []) if s.has("halves") else []
		for side in ([1.0, -1.0] if not halved.is_empty() else [0.0]):
			if side != 0.0:
				_cut(xf, halved, side)
			for f in fills:
				_shape(ci, f, lx, Color(CREAM, w[2]), side != 0.0)
			_slice = []
		if halved.is_empty() and fills == L["fill"]:
			for e in L["edge"]:
				_edge(ci, lx * e, Color(CREAM, w[2]))
		if s.has("shine"):
			var x: float = s["shine"]
			for f in L["fill"]:
				for band in [[0.55, 0.35], [0.22, 0.6]]:
					for bit in Geometry2D.intersect_polygons(f, PackedVector2Array([Vector2(x - band[0], -.3), Vector2(x + band[0], -.3), Vector2(x + band[0] + .5, 1.2), Vector2(x - band[0] + .5, 1.2)])):
						_shape(ci, bit, lx, Color(1, 1, 1, band[1] * w[2]), false)
	_items(ci, xf, s.get("over", []))
	if s.has("dust"):
		_dust(ci, xf, s["dust"])
	for d in s.get("spores", []):
		RenderingServer.canvas_item_add_circle(ci, xf * d[0], maxf(0.6, d[1] * xf.x.x), d[2], true)

# ---------------- The intro ----------------
# "crowning" (2027-01-01): the crown picks its king. The letters sprout one by one, each on its own note; the crown drops in
# and bounces over them as over bounce caps, is flung off, and for a moment nothing happens: two of the mushroom's spots
# are eyes, and they look up. It lands, a chord, a wink. The sound is one piece, sounds/intro_crown.ogg
# (tools/blender/make_intro.py has the same times): menus.gd keeps the picture with it.
# Three ways for the crown and the word to come (menus.gd plays `intro`). Each starts from the filled mushroom the
# loading screen ends on, and stands finished from READY[kind] on.
static var intro := "crowning"
const GLINT := 0.75          # how long the light takes over the crown
const STORIES := ["hop", "maw", "cut", "giant", "eyes", "spores", "thieves", "roots", "heart", "haul", "line"]   # (openings.gd)
static func ready(kind: String) -> float:   # when it stands finished, and has stood a moment
	return load("res://openings.gd").T[kind]["ready"] + 0.15 if kind in STORIES else READY[kind] + HOLD[kind]
const HOLD := {"crowning": 0.15, "fade": 1.2}   # and stands there this long before it goes to its place on the title
const READY := {"crowning": 4.6, "fade": 2.3}
const SPROUT := 0.45         # the first letter, and from one to the next
const SPROUT_STEP := 0.12
const BOUNCE := [[1.50, 0], [1.73, 1], [1.96, 2], [2.42, 4], [2.65, 5], [2.88, 6]]   # [when, on which letter]
const LANDS := 3.75          # the crown's landing (seconds in)
const WINK := 4.25
const ON_LETTER := 1.09      # the middle of a crown that stands on one

static func _back(k: float) -> float:   # goes past the end a little and settles
	k = clampf(k, 0.0, 1.0) - 1.0
	return 1.0 + 2.6 * k * k * k + 1.6 * k * k

static func pose(kind: String, t: float) -> Dictionary:
	if kind in STORIES:
		var O = load("res://openings.gd")
		var s: Dictionary = O.pose(kind, t)
		s["glint"] = clampf((t - float(O.T[kind].get("glint", O.T[kind]["lands"] + 0.3))) / GLINT, 0.0, 1.0)
		return s
	match kind:
		"crowning":
			_make()
			var s := {"word": [], "dip": [], "spores": []}
			var sq := 1.0 - 0.13 * sin(clampf((t - 0.15) / 0.3, 0.0, 1.0) * PI)
			for i in 7:
				var k := (t - SPROUT - i * SPROUT_STEP) / 0.34
				s["word"].append([(1.0 - _back(k)) * -0.55, lerpf(0.2, 1.0, _back(k)), clampf(k * 6.0, 0.0, 1.0)])
				s["dip"].append(0.0)
				_puff_at(s["spores"], Vector2(_word[i]["mid"].x, 0.02), t - SPROUT - i * SPROUT_STEP, i, 0.6)
			for h in BOUNCE:   # a letter gives way under it and springs back
				var u: float = t - h[0]
				if u > 0.0:
					s["dip"][h[1]] += 0.30 * exp(-u * 8.0) * cos(u * 24.0)
					_puff_at(s["spores"], Vector2(_word[h[1]]["mid"].x, 1.0), u, h[1] + 20, 0.9)
			var after := t - LANDS
			if t < LANDS:
				s["crown"] = [0.0, 0.0, 0.0]
				if t > 1.14:
					s["crown_at"] = _flight(t)
				var near: Vector2 = s["crown_at"][0] if s.has("crown_at") else Vector2(0, 9)
				sq -= 0.10 * clampf(1.0 - near.distance_to(Vector2(0, 2.9)) / 1.3, 0.0, 1.0)   # (it ducks as it goes over)
			else:
				var b := exp(-after * 6.0)
				sq -= 0.30 * b * cos(after * 18.0)
				s["crown"] = [0.24 * absf(sin(clampf(after / 0.3, 0.0, 1.0) * PI)) if after < 0.3 else 0.0, -0.12 * exp(-after * 4.0) * sin(after * 13.0), 1.0]
				for i in 7:   # the knock runs out through the word
					var u := after - absi(i - 3) * 0.045
					if u > 0.0:
						s["word"][i][0] += 0.13 * exp(-u * 6.0) * absf(sin(u * 11.0))
				s["spores"].append_array(_puff(after))
			s["squash"] = sq
			s["glint"] = clampf((after - 0.45) / GLINT, 0.0, 1.0)
			# its eyes: open in the quiet, go up, follow the crown down (crossing a little), a blink as it hits, and a wink
			var open := smoothstep(3.02, 3.16, t) * (1.0 - smoothstep(WINK + 0.30, WINK + 0.42, t))
			if open > 0.0:
				var look := Vector2(lerpf(0.9, 0.0, smoothstep(3.22, 3.42, t)), smoothstep(3.02, 3.3, t))
				look = look.lerp(Vector2(0.0, -0.1), smoothstep(LANDS + 0.18, LANDS + 0.36, t))
				var shut := clampf(1.0 - absf(after - 0.06) / 0.12, 0.0, 1.0)
				var wink := clampf(1.0 - absf(t - WINK - 0.10) / 0.15, 0.0, 1.0)
				s["eyes"] = {"look": look, "open": open, "lids": [1.0 - 0.95 * shut, 1.0 - 0.95 * maxf(shut, smoothstep(0.0, 0.6, wink))]}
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
	return {}

## Where the crown is before it lands: [place, turned by, squash]
static func _flight(t: float) -> Array:
	var stops: Array = [[1.14, Vector2(-4.5, 2.7)]]
	for h in BOUNCE:
		var x: float = _word[h[1]]["mid"].x
		stops.append([h[0], Vector2(signf(x) * maxf(absf(x), 1.72), ON_LETTER)])   # (beside the cap, not in it)
	for i in stops.size() - 1:
		if t < stops[i + 1][0]:
			var long: float = stops[i + 1][0] - stops[i][0]
			var k: float = (t - stops[i][0]) / long
			var up: float = [0.35, 0.55, 0.5, 2.75, 0.5, 0.55][i]   # (the fourth goes over the cap)
			var at: Vector2 = (stops[i][1] as Vector2).lerp(stops[i + 1][1], k) + Vector2(0, 4.0 * up * k * (1.0 - k))
			var turn: float = (k * TAU * (-1.0 if i == 3 else 0.0)) + 0.28 * sin(k * PI) * (-1.0 if i % 2 else 1.0)
			var flat := 1.0 - 0.28 * exp(-(t - stops[i][0]) * 22.0) if i > 0 else 1.0
			return [at, turn, flat]
	var u: float = t - BOUNCE[-1][0]
	var from: Vector2 = stops[-1][1]
	var fall := LANDS - 0.34
	if t < fall:   # flung off the last letter, up and out
		return [from + Vector2(-2.6 * u, 15.0 * u - 6.0 * u * u), -11.0 * u, 1.0 + 0.25 * exp(-u * 5.0)]
	var k := (t - fall) / 0.34
	return [Vector2(0, CROWN_AT.y + 3.4 * (1.0 - k * k)), 0.9 * (1.0 - k), 1.0 + 0.15 * k]

## A few spores knocked loose at a place
static func _puff_at(out: Array, at: Vector2, after: float, seed: int, much: float) -> void:
	if after <= 0.0 or after > 0.5:
		return
	for i in 6:
		var h := _chance(i, seed)
		var k := 1.0 - exp(-after * 7.0)
		out.append([at + Vector2((_chance(i, seed + 40) - 0.5) * 1.1 * k, 0.05 + k * h * 0.5), 0.026 * (1.0 - after / 0.5) * (0.6 + h), Color(CREAM, much * (1.0 - after / 0.5))])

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
var door := ""               # how the cavern comes out of it (openings.gd ground)...
var door_k := 0.0            # ...and how far, 0..1
var hole_at := Vector2.ZERO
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
		if door_k > 0.0:
			load("res://openings.gd").ground(get_canvas_item(), size, door, door_k, hole_at, fit(size) * 1.03)
		else:
			draw_rect(Rect2(Vector2.ZERO, size), Color(BACK, backdrop))
	if tip != "" and state.get("tip", 1.0) > 0.0:
		draw_string(tip_font, Vector2(0, size.y * 0.8), tip, HORIZONTAL_ALIGNMENT_CENTER, size.x, 20, Color(0.86, 0.88, 0.82, state.get("tip", 1.0)))
	paint(get_canvas_item(), place(size * 0.5 if mid.x < 0.0 else mid, one if one > 0.0 else fit(size)), state)
