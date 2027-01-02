extends RefCounted
## Eight more openings (2027-01-01) besides the crowning (rot_logo.gd): every start plays another one. Each begins with the
## full mushroom the loading screen ends on, stands as the plain logo from "ready" on, and opens into the cavern in its own way.
##   hop      an arcade game: it jumps along and a letter punches up wherever it lands
##   maw      something under it wakes up and eats it, and regrets it
##   cut      one blade, no hurry
##   giant    into the cap, where it is a sky, and out again
##   eyes     you are not alone in the dark
##   spores   it breathes in
##   thieves  seven little ones bring the letters; the eighth has the crown, and trips
##   roots    the word grows out of it
##   heart    roots all over the dark, and a heart that beats through them
##   haul     the dig: what roots find down there. The one that plays (PLAYS); the others are kept for looking at
##   line     one root signs its name
## The sound of each is one piece, sounds/open_<name>.ogg: tools/blender/make_openings.py reads the times from T below.

const LOGO := preload("res://rot_logo.gd")
const T := {
	"hop": {"jumps": [0.75, 0.95, 1.15, 1.35, 1.55, 1.75, 1.95], "catch": 2.52, "lands": 3.05, "ready": 3.75},
	"maw": {"rumble": 0.25, "snap": 1.3, "dark": 1.8, "blinks": [2.3, 2.62], "burp": 2.95, "lands": 3.75, "ready": 4.4},
	"cut": {"cuts": [0.95, 1.13, 1.31], "split": 1.85, "click": 2.7, "lands": 3.2, "ready": 3.8},
	"giant": {"in": 0.3, "space": 1.3, "out": 3.2, "home": 3.9, "lands": 4.3, "ready": 4.9},
	"eyes": {"first": 0.4, "last": 1.7, "look": 2.1, "lands": 2.65, "word": 3.1, "ready": 4.1},
	"spores": {"in": 0.2, "poof": 1.05, "pull": 2.2, "word": 3.0, "lands": 3.4, "ready": 4.0},
	"thieves": {"drops": [0.95, 1.13, 1.31, 1.49, 1.67, 1.85, 2.03], "trip": 2.65, "lands": 3.15, "ready": 4.0},
	"roots": {"grow": 0.3, "drawn": 2.0, "filled": 2.6, "prongs": [2.75, 2.87, 2.99], "lands": 3.15, "ready": 3.8},
	"heart": {"grow": 0.25, "beats": [0.3, 0.58, 1.15, 1.43, 2.0, 2.28], "prongs": [2.6, 2.72, 2.84], "lands": 3.0, "glint": 3.35, "ready": 3.95},
	"haul": {"reach": [0.25, 0.95], "pulls": [1.25, 1.42, 1.59, 1.76, 1.93, 2.10, 2.27], "order": [3, 1, 5, 0, 6, 2, 4], "tugs": [2.75, 3.0, 3.25], "burst": 3.5, "lands": 4.08, "glint": 4.45, "ready": 5.05},
	"line": {"marks": [0.3, 0.68, 0.96, 1.22, 1.47, 1.71, 1.94, 2.16], "drawn": 2.85, "lands": 2.95, "glint": 3.3, "ready": 3.9}}
const PLAYS := ["haul"]   # with more than one of them every start plays another
const DOORS := {"crowning": "cap", "hop": "tiles", "maw": "jaws", "cut": "cut", "giant": "rings", "eyes": "lids", "spores": "puff", "thieves": "curtain", "roots": "sheet", "heart": "net", "haul": "sheet", "line": "loop"}
const BACK := LOGO.BACK
const CREAM := LOGO.CREAM
const RED := LOGO.RED
const FOOT := 1.25

static func _chance(a: int, b: int) -> float:   # 0..1, always the same for the same two
	return fposmod(sin(a * 12.9898 + b * 78.233) * 43758.5453, 1.0)

static func x_of(i: int) -> float:
	return LOGO._word[i]["mid"].x

static func _in(a: float, b: float, t: float) -> float:
	return clampf((t - a) / (b - a), 0.0, 1.0)

static func _eyes(look: Vector2, open := 1.0, l := 1.0, r := 1.0) -> Dictionary:
	return {"look": look, "open": open, "lids": [maxf(0.05, l), maxf(0.05, r)]}

static func _blink(t: float, at: float, long := 0.1) -> float:   # 1 = wide open
	return 1.0 - clampf(1.3 - absf(t - at) / long, 0.0, 1.0)

static func _hidden() -> Array:
	var w := []
	for i in 7:
		w.append([0.0, 1.0, 0.0, 0.0, 0.0])
	return w

## The crown is on: the mushroom gives, the knock runs out through the word
static func _landed(s: Dictionary, after: float, hard := 1.0) -> void:
	if after < 0.0:
		return
	s["crown"] = [0.2 * hard * sin(_in(0.0, 0.28, after) * PI), -0.12 * hard * exp(-after * 4.0) * sin(after * 13.0), 1.0]
	s["squash"] = s.get("squash", 1.0) - 0.28 * hard * exp(-after * 6.0) * cos(after * 18.0)
	for i in 7:
		var u := after - absi(i - 3) * 0.045
		if u > 0.0 and s["word"][i][2] > 0.5:
			s["word"][i][0] += 0.12 * hard * exp(-u * 6.0) * absf(sin(u * 11.0))
	s["spores"].append_array(LOGO._puff(after))

## What takes a moment to work out, before anyone is looking
static func prepare(kind: String) -> void:
	LOGO._make()
	match kind:
		"heart":
			_net()
			_ways()
		"roots": _ways()
		"line": _signature()
		"spores": LOGO.crown_dots()

static func pose(kind: String, t: float) -> Dictionary:
	LOGO._make()
	var s := {"word": _hidden(), "spores": [], "crown": [0.0, 0.0, 0.0], "under": [], "over": []}
	if t >= float(T[kind]["ready"]):
		if kind == "heart" and t < float(T[kind]["ready"]) + 0.15:
			var still := []
			net(still, 99.0, -99.0, 0.0)
			return {"under": still}
		if kind != "thieves" or t >= float(T[kind]["ready"]) + 0.15:
			return {}
		var rest := []   # (they wait for the curtain: ground() goes on with them)
		for i in range(6, -1, -1):
			little(rest, Vector2(x_of(i), FLOOR), 0.95, 0.0, 1.0 if i < 4 else -1.0)
		little(rest, Vector2(1.37, FLOOR - 0.34), 0.72, 0.0)
		return {"under": rest}
	match kind:
		"hop": _hop(s, t, T[kind])
		"maw": _maw(s, t, T[kind])
		"cut": _cut(s, t, T[kind])
		"giant": _giant(s, t, T[kind])
		"eyes": _watched(s, t, T[kind])
		"spores": _spores(s, t, T[kind])
		"thieves": _thieves(s, t, T[kind])
		"roots": _roots(s, t, T[kind])
		"heart": _heart(s, t, T[kind])
		"haul": _haul(s, t, T[kind])
		"line": _one_line(s, t, T[kind])
	return s

# ---------------- hop ----------------
static func _hop_at(t: float, c: Dictionary) -> Array:   # [foot, size, turned by, how far through this jump]
	var j: Array = c["jumps"]
	if t < 0.32:
		return [Vector2(0, FOOT), 1.0, 0.0, -1.0]
	if t < j[0]:
		var k := _in(0.32, j[0], t)
		return [Vector2(0, FOOT).lerp(Vector2(x_of(0), 0), k) + Vector2(0, 5.2 * k * (1.0 - k)), lerpf(1.0, 0.62, k), 0.35 * sin(k * PI), k]
	for i in 6:
		if t < j[i + 1]:
			var k := _in(j[i], j[i + 1], t)
			return [Vector2(lerpf(x_of(i), x_of(i + 1), k), 7.4 * k * (1.0 - k)), 0.62, -0.22 * sin(k * TAU), k]
	var k := _in(j[6], c["lands"], t)
	return [Vector2(x_of(6), 0).lerp(Vector2(0, FOOT), k) + Vector2(0, 7.6 * k * (1.0 - k)), lerpf(0.62, 1.0, smoothstep(0.1, 0.8, k)), TAU * smoothstep(0.0, 0.48, k), k]

static func _hop(s: Dictionary, t: float, c: Dictionary) -> void:
	var at := _hop_at(t, c)
	var flying: float = at[3]
	s["body"] = [at[0] - Vector2(0, FOOT), at[2], Vector2.ONE * at[1]]
	s["squash"] = 1.0 - 0.24 * sin(_in(0.08, 0.32, t) * PI)
	if flying >= 0.0 and t < c["lands"]:
		s["squash"] = 1.0 + 0.16 * absf(1.0 - 2.0 * flying) - (0.5 * exp(-flying * 12.0) if t > c["jumps"][0] else 0.0)
		s["feet"] = [0.5 + 0.5 * sin(t * 30.0), sin(flying * PI)]
	for i in 7:
		var u: float = t - c["jumps"][i]
		if u > 0.0:
			var k: float = LOGO._back(u / 0.2)
			s["word"][i] = [(1.0 - k) * -0.5, lerpf(0.3, 1.0, k), clampf(u * 30.0, 0.0, 1.0), 0.0, 0.0]
			LOGO._puff_at(s["spores"], Vector2(x_of(i), 0.1), u, i, 0.9)
	# the crown hangs in the air like a coin, just where it will come by
	var meet := _hop_at(c["catch"], c)
	var spot: Vector2 = meet[0] + Vector2(0, (LOGO.CROWN_AT.y - FOOT) * float(meet[1]))
	if t < c["catch"]:
		var in_ := _in(1.2, 1.6, t)
		if in_ > 0.0:
			s["crown_at"] = [spot + Vector2(0, 0.10 * sin(t * 7.0) * (1.0 - _in(2.3, 2.5, t))), 0.0, 1.0, maxf(0.08, absf(cos((t - c["catch"]) * 7.0))) * LOGO._back(in_)]
			s["crown_size"] = meet[1]
	else:
		s["crown"] = [0.0, 0.0, 1.0]
		var u: float = t - c["catch"]
		for i in 10:
			var a := i * TAU / 10.0
			if u < 0.3:
				s["spores"].append([spot + Vector2(cos(a), sin(a)) * (0.5 + 2.2 * u), 0.05 * (1.0 - u / 0.3), CREAM])
	_landed(s, t - c["lands"])
	var look := Vector2(0.9, 0.2) if t < c["jumps"][6] else Vector2(-0.6, 0.9)
	s["eyes"] = _eyes(look.lerp(Vector2.ZERO, _in(c["lands"], c["lands"] + 0.1, t)), _in(0.1, 0.2, t) * (1.0 - _in(c["ready"] - 0.12, c["ready"], t)), _blink(t, c["lands"] + 0.05), _blink(t, c["lands"] + 0.05))

# ---------------- maw ----------------
## Both rows of teeth, `gap` apart (units); a row reaches far past the screen
static func jaws(out: Array, gap: float, y: float, wide: float, a := 1.0) -> void:
	for side in [1.0, -1.0]:
		var edge: float = y + side * gap * 0.5
		var body := PackedVector2Array([Vector2(-wide, edge + side * 20.0), Vector2(-wide, edge + side * 0.55), Vector2(wide, edge + side * 0.55), Vector2(wide, edge + side * 20.0)])
		out.append([body, Color(BACK, a)])
		var gum := PackedVector2Array()
		var n := ceili(wide / 1.1)
		gum.append(Vector2(-wide, edge + side * 1.0))
		for i in range(-n * 2, n * 2 + 1):
			gum.append(Vector2(i * 0.55, edge + side * (0.42 if i % 2 else 0.66)))
		gum.append(Vector2(wide, edge + side * 1.0))
		for i in range(-n, n + 1):   # each tooth: a little crooked
			var x: float = i * 1.1 + (0.55 if side < 0.0 else 0.0)
			var h := _chance(i + 50, 3 if side > 0.0 else 4)
			var tall := 0.62 + 0.30 * h
			out.append([PackedVector2Array([Vector2(x - 0.50, edge + side * 0.7), Vector2(x - 0.36, edge + side * 0.1), Vector2(x + 0.1 * (h - 0.5), edge - side * (tall - 0.4)), Vector2(x + 0.38, edge + side * 0.12), Vector2(x + 0.50, edge + side * 0.7)]), Color(CREAM, a)])
		out.append([gum, Color(RED, a)])

static func _maw(s: Dictionary, t: float, c: Dictionary) -> void:
	var fear := _in(c["rumble"], c["snap"], t)
	if t < c["snap"]:
		var shake := fear * 0.05
		s["body"] = [Vector2(sin(t * 71.0), absf(sin(t * 53.0))) * shake, 0.05 * fear * sin(t * 61.0), Vector2.ONE]
		var look := Vector2(0, 0)
		look = look.lerp(Vector2(-0.9, -0.4), smoothstep(0.45, 0.52, t)).lerp(Vector2(0.9, -0.4), smoothstep(0.68, 0.75, t)).lerp(Vector2(0, -1.0), smoothstep(0.9, 0.97, t))
		s["eyes"] = _eyes(look, _in(0.3, 0.42, t), _blink(t, 0.6, 0.06), _blink(t, 0.6, 0.06))
		for i in 16:   # crumbs hop on the ground that isn't there
			var h := _chance(i, 60)
			s["spores"].append([Vector2((h - 0.5) * 9.0, -0.7 + 0.25 * fear * absf(sin(t * (17.0 + 9.0 * h) + i))), 0.03 * fear * (0.5 + h), CREAM])
	var close := _in(0.92, c["snap"], t)
	if close > 0.0 and t < c["dark"]:
		var gap := 9.0 * (1.0 - close * close)
		var after: float = t - c["snap"]
		if after > 0.0:
			gap = 0.35 * exp(-after * 16.0) * absf(sin(after * 30.0))
			s["hide"] = true
		jaws(s["over"], gap, 1.6 + (0.10 * exp(-after * 9.0) * sin(after * 60.0) if after > 0.0 else 0.0), 11.0, 1.0)
		var dim := _in(c["snap"] + 0.22, c["dark"], t)   # and the light goes
		if dim > 0.0:
			s["over"].append([PackedVector2Array([Vector2(-20, -20), Vector2(20, -20), Vector2(20, 20), Vector2(-20, 20)]), Color(BACK, dim)])
	if t >= c["dark"] and t < c["burp"]:   # two eyes in there
		s["hide"] = true
		var lid := minf(_blink(t, c["blinks"][0], 0.07), _blink(t, c["blinks"][1], 0.07)) * LOGO._back(_in(c["dark"] + 0.08, c["dark"] + 0.25, t))
		var look := Vector2(-0.8, 0.0).lerp(Vector2(0.8, 0.0), smoothstep(c["blinks"][0], c["blinks"][0] + 0.06, t)).lerp(Vector2(0.0, 0.0), smoothstep(c["blinks"][1], c["blinks"][1] + 0.06, t))
		for side in [-1.0, 1.0]:
			s["over"].append([LOGO._oval([side * 0.46, 2.01, 0.13, 0.13 * maxf(0.06, lid)]), CREAM])
			if lid > 0.3:
				s["over"].append([LOGO._oval([side * 0.46 + look.x * 0.05, 2.01, 0.062, 0.062 * lid]), BACK])
	var b: float = t - c["burp"]
	if b >= 0.0:
		var k: float = LOGO._back(b / 0.45)
		s["body"] = [Vector2(0, 0.5 * sin(_in(0.0, 0.4, b) * PI)), 0.5 * exp(-b * 4.0) * sin(b * 16.0), Vector2.ONE * lerpf(0.25, 1.0, k)]
		for i in 7:   # out it all comes, tumbling
			var w := clampf(b / (0.38 + 0.05 * absi(i - 3)), 0.0, 1.0)
			var e := 1.0 - pow(1.0 - w, 3.0)
			s["word"][i] = [(1.0 - e) * 1.2 + 1.1 * sin(w * PI) * (1.0 - w * 0.6), lerpf(0.15, 1.0, LOGO._back(w)), 1.0, -x_of(i) * (1.0 - e), (1.0 - e) * (4.0 if i % 2 else -4.5)]
		for i in 40:
			var h := _chance(i, 71)
			var a := i * 2.4
			if b < 0.8:
				s["spores"].append([Vector2(0, 1.6) + Vector2(cos(a) * 1.5, sin(a)) * (1.0 - exp(-b * 5.0)) * (1.0 + 3.0 * h), 0.06 * (0.4 + h) * (1.0 - b / 0.8), CREAM if i % 3 else RED])
		var fall := _in(c["burp"], c["lands"], t)
		if fall < 1.0:   # the crown comes up last
			s["crown_at"] = [Vector2(lerpf(0.0, 0.0, fall) + 1.3 * sin(fall * PI), lerpf(1.8, LOGO.CROWN_AT.y, fall) + 7.6 * fall * (1.0 - fall)), TAU * 2.0 * (1.0 - fall), 1.0]
		var dizzy := b * 11.0
		var calm := _in(c["lands"] - 0.15, c["lands"] + 0.1, t)
		s["eyes"] = _eyes(Vector2(cos(dizzy), sin(dizzy)).lerp(Vector2.ZERO, calm), 1.0 - _in(c["ready"] - 0.12, c["ready"], t), _blink(t, c["lands"] + 0.05), _blink(t, c["lands"] + 0.05))
	_landed(s, t - c["lands"])

# ---------------- cut ----------------
const BLADE := 0.36   # which way the big one goes (radians)
static func _slash(s: Dictionary, mid: Vector2, way: float, long: float, u: float, thick := 0.055) -> void:
	if u < 0.0 or u > 0.30:
		return
	var d := Vector2(cos(way), sin(way))
	var head := -long + 2.0 * long * clampf(u / 0.07, 0.0, 1.0)
	var tail := -long + 2.0 * long * pow(clampf((u - 0.05) / 0.25, 0.0, 1.0), 2.0)
	var n := d.orthogonal() * thick * (1.0 - u / 0.30)
	s["over"].append([PackedVector2Array([mid + d * tail, mid + d * (tail + head) * 0.5 + n, mid + d * head, mid + d * (tail + head) * 0.5 - n]), Color(1, 1, 1)])

static func _cut(s: Dictionary, t: float, c: Dictionary) -> void:
	# it waits with its eyes shut; one leaf of a spore comes down past it
	var fall := _in(0.1, 0.95, t)
	if fall < 1.0:
		s["spores"].append([Vector2(-1.9 + 0.5 * sin(fall * 7.0), lerpf(4.9, 0.4, fall)), 0.05, CREAM])
	var groups := [[0, 1], [2, 3, 4], [5, 6]]
	var ways := [0.55, -0.35, 0.75]
	for g in 3:
		var u: float = t - c["cuts"][g]
		var mid := Vector2(x_of(groups[g][groups[g].size() / 2]) - (0.5 if g != 1 else 0.0), 0.5)
		_slash(s, mid, ways[g], 3.4, u)
		for i in groups[g]:
			if u > 0.03:   # the two halves of each letter meet
				s["word"][i] = [0.0, 1.0, 1.0, 0.0, 0.0]
				var away := exp(-(u - 0.03) * 13.0)
				if away > 0.01:
					s.get_or_add("halves", {})[i] = [mid, ways[g], 0.55 * away]
	# the last one goes through the mushroom; it takes a moment to notice
	var u: float = t - c["split"]
	_slash(s, Vector2(0, 1.98), BLADE, 9.0, u, 0.09)
	var open: float = 0.0
	if u > 0.0:
		var gone := smoothstep(0.18, 0.62, u) * 0.34
		var back := _in(c["click"] - 0.10, c["click"], t)
		s["slide"] = [Vector2(0, 1.98), BLADE, gone * (1.0 - back * back)]
		if u > 0.18:
			open = _in(0.5, 0.6, u)
	var look := Vector2(0.9, 0.0) if t < c["split"] + 0.72 else Vector2(0.0, -0.2)
	look = look.lerp(Vector2(0, 1.0), smoothstep(c["click"] + 0.08, c["click"] + 0.18, t)).lerp(Vector2.ZERO, _in(c["lands"] + 0.1, c["lands"] + 0.2, t))
	var lid := open
	var shut := 1.0 - _in(c["ready"] - 0.35, c["ready"] - 0.25, t)   # and it closes them again, as if nothing had been
	lid *= lerpf(0.05, 1.0, shut)
	if t > c["ready"] - 0.14:
		lid = _in(c["ready"] - 0.14, c["ready"], t)
	s["eyes"] = {"look": look, "open": open if t < c["ready"] - 0.3 else 0.0, "lids": [lerpf(1.0, maxf(0.05, lid), _in(0.05, 0.25, t)), lerpf(1.0, maxf(0.05, lid), _in(0.05, 0.25, t))]}
	var k := _in(c["click"] + 0.12, c["lands"], t)
	if k > 0.0 and k < 1.0:   # the crown comes like a thrown star
		s["crown_at"] = [Vector2(-7.5, 4.9).lerp(LOGO.CROWN_AT, k) + Vector2(0, 2.2 * k * (1.0 - k)), -TAU * 3.0 * (1.0 - k), 1.0]
	_landed(s, t - c["lands"], 0.7)

# ---------------- giant ----------------
static func _giant(s: Dictionary, t: float, c: Dictionary) -> void:
	var into := _in(c["in"], c["space"], t)
	var out := _in(c["out"], c["home"], t)
	var near := pow(into, 2.6) if t < c["out"] else 1.0 - LOGO._back(out) if out < 1.0 else 0.0
	var size := exp(near * log(17.0))
	# the cap is drawn about a place in it that wanders past its spots
	var through := _in(c["space"] - 0.5, c["out"] + 0.3, t)
	var heart := Vector2(lerpf(-0.20, 0.17, through) * clampf(near * 1.5, 0.0, 1.0), 2.08)
	var on := Vector2(0, lerpf(heart.y, 1.45, clampf(near, 0.0, 1.0)))
	var foot := Vector2(0, FOOT)
	s["body"] = [on - heart * size - foot * (1.0 - size), 0.0, Vector2.ONE * size]
	s["squash"] = 1.0 - 0.14 * sin(_in(0.05, c["in"] + 0.05, t) * PI) + (0.13 * exp(-(t - c["home"]) * 7.0) * sin((t - c["home"]) * 22.0) if t > c["home"] else 0.0)
	# the biggest spot is a moon, and the crown goes round it, red where it passes in front
	if near > 0.9:
		var moon: Vector2 = on + (Vector2(0.0, 2.11) - heart) * size
		var r := 0.17 * size
		for i in 26:   # far spores drift the other way
			var h := _chance(i, 81)
			var x := fposmod(h * 17.0 - t * (0.35 + h * 0.5) + 8.5, 17.0) - 8.5
			s["over"].append([LOGO._oval([x, lerpf(-1.9, 4.8, _chance(i, 82)), 0.02 + 0.05 * h * h, 0.02 + 0.05 * h * h]), CREAM])
		var a := lerpf(3.9, -2.4, _in(c["space"] - 0.1, c["out"] + 0.05, t))
		for j in range(9, -1, -1):   # with a tail of spores
			var b := a + j * 0.13
			var p := moon + Vector2(cos(b) * r * 1.65, sin(b) * r * 0.62)
			var front := sin(b) < 0.0
			var inside := p.distance_to(moon) < r
			if inside and not front:
				continue
			if j > 0:
				s["over"].append([LOGO._oval([p.x, p.y, 0.09 * (1.0 - j / 10.0), 0.09 * (1.0 - j / 10.0)]), RED if inside else CREAM])
				continue
			var xf := Transform2D(0.0, p) * Transform2D(0.35 * sin(t * 3.0), Vector2.ZERO) * Transform2D(0.0, Vector2.ONE * (1.25 if front else 0.95), 0.0, Vector2.ZERO)
			var shape: PackedVector2Array = xf * LOGO._crown
			var disc := LOGO._oval([moon.x, moon.y, r, 0.14 * size], 120)
			if front:
				s["over"].append([shape, LOGO.GOLD])
				for bit in Geometry2D.intersect_polygons(shape, disc):
					s["over"].append([bit, RED])
			else:
				for bit in Geometry2D.clip_polygons(shape, disc):
					s["over"].append([bit, LOGO.GOLD])
	if out > 0.0:   # the word is pulled along on the way out
		for i in 7:
			var k := _in(c["out"] + 0.30 + absi(i - 3) * 0.05, c["home"] + 0.12 + absi(i - 3) * 0.05, t)
			var e: float = LOGO._back(k)
			if k > 0.0:
				s["word"][i] = [-3.4 * (1.0 - e), lerpf(3.2, 1.0, e), clampf(k * 5.0, 0.0, 1.0), x_of(i) * 1.6 * (1.0 - e), 0.0]
	var fly := _in(c["home"] - 0.35, c["lands"], t)
	if fly > 0.0 and fly < 1.0:
		s["crown_at"] = [Vector2(6.8 * (1.0 - fly) * cos(fly * 3.0), LOGO.CROWN_AT.y + 1.9 * sin(fly * PI) + 0.5 * (1.0 - fly)), -TAU * (1.0 - fly), 1.0]
	_landed(s, t - c["lands"])

# ---------------- eyes ----------------
static func _watched(s: Dictionary, t: float, c: Dictionary) -> void:
	var crown := Vector2(0, lerpf(8.5, LOGO.CROWN_AT.y, pow(_in(c["look"] + 0.12, c["lands"], t), 1.7)))
	var after: float = t - c["lands"]
	var n := 0
	for gy in 6:   # pairs all over the dark, nowhere near the logo
		for gx in 11:
			var i := gy * 11 + gx
			var at := Vector2((gx - 5) * 1.25 + (_chance(i, 91) - 0.5) * 0.7 + (0.6 if gy % 2 else 0.0), -1.55 + gy * 1.14 + (_chance(i, 92) - 0.5) * 0.5)
			if absf(at.x) < 4.3 and at.y > -0.65 and at.y < 1.55 or absf(at.x) < 1.6 and at.y > 0.0:
				continue
			n += 1
			var h := _chance(i, 93)
			var opens: float = lerpf(c["first"], c["last"], pow(h, 0.55))
			var shuts: float = c["word"] - 0.05 + 0.06 * absf(at.x)
			var lid := smoothstep(opens, opens + 0.12, t) * (1.0 - smoothstep(shuts, shuts + 0.14, t)) * _blink(t, opens + 0.45 + h * 0.6, 0.06)
			if lid <= 0.02:
				continue
			var r := 0.075 + 0.075 * _chance(i, 94)
			var to := Vector2(0, 1.95)
			if t > c["look"]:
				to = to.lerp(crown, smoothstep(c["look"], c["look"] + 0.07, t))
			var look := (to - at).normalized()
			var wow := 1.0 + 0.45 * exp(-maxf(0.0, after) * 3.0) if after > 0.0 else 1.0
			var glad := smoothstep(0.28, 0.36, after)   # (they narrow: they like what they see)
			for side in [-1.0, 1.0]:
				var p: Vector2 = at + Vector2(side * r * 1.35, 0.0)
				s["under"].append([LOGO._oval([p.x, p.y, r * wow, r * wow * lid * (1.0 - 0.45 * glad)]), CREAM if i % 5 else RED])
				if lid > 0.35:
					s["under"].append([LOGO._oval([p.x + look.x * r * 0.42, p.y + look.y * r * 0.42 * (1.0 - 0.5 * glad), r * 0.48, r * 0.48 * lid * (1.0 - 0.4 * glad)]), BACK])
	var look := Vector2.ZERO
	for stop in [[0.95, Vector2(-0.9, 0.0)], [1.25, Vector2(0.9, 0.2)], [1.5, Vector2(-0.7, -0.6)], [1.68, Vector2(0.7, -0.5)], [1.86, Vector2(0, 0)], [c["look"] + 0.10, Vector2(0, 1.0)], [c["lands"] + 0.2, Vector2(0, 0)]]:
		look = look.lerp(stop[1], smoothstep(stop[0], stop[0] + 0.06, t))
	var wink := _blink(t, c["word"] + 0.55, 0.15)
	s["eyes"] = _eyes(look, _in(0.75, 0.9, t) * (1.0 - _in(c["ready"] - 0.12, c["ready"], t)), minf(_blink(t, 1.4, 0.06), _blink(t, c["lands"] + 0.05)), minf(minf(_blink(t, 1.4, 0.06), _blink(t, c["lands"] + 0.05)), wink))
	if t > 0.9 and t < c["look"]:
		s["body"] = [Vector2(0.018 * sin(t * 66.0), 0), 0.0, Vector2.ONE]   # (it shivers)
		s["squash"] = 1.0 - 0.07 * _in(0.9, 1.3, t)
	if t > c["look"] + 0.12 and after < 0.0:
		s["crown_at"] = [crown, 0.5 * (crown.y - LOGO.CROWN_AT.y) * 0.3, 1.12]
	for i in 7:
		var k := _in(c["word"] + absi(i - 3) * 0.06, c["word"] + 0.28 + absi(i - 3) * 0.06, t)
		if k > 0.0:
			var e: float = LOGO._back(k)
			s["word"][i] = [(1.0 - e) * -0.3, lerpf(0.6, 1.0, e), clampf(k * 4.0, 0.0, 1.0), 0.0, 0.0]
	_landed(s, after)

# ---------------- spores ----------------
static func _spores(s: Dictionary, t: float, c: Dictionary) -> void:
	var breath := smoothstep(c["in"], c["poof"] - 0.10, t)
	var b: float = t - c["poof"]
	if b < 0.0:
		var shake := 0.03 * pow(breath, 3.0)
		s["body"] = [Vector2(sin(t * 83.0), 0) * shake, 0.0, Vector2.ONE * (1.0 + 0.42 * breath * breath)]
		s["squash"] = 1.0 + 0.10 * breath - 0.20 * sin(_in(c["poof"] - 0.12, c["poof"] + 0.12, t) * PI)
		s["eyes"] = _eyes(Vector2(0, 0.3 * breath), 1.0, lerpf(1.0, 1.25, breath), lerpf(1.0, 1.25, breath))
		s["eyes"]["open"] = _in(0.2, 0.3, t)
		for i in 40:   # it draws the air in
			var h := _chance(i, 11)
			var k := fposmod(t * (1.1 + h * 0.5) + h * 5.0, 1.0)
			var a := i * 2.4
			s["spores"].append([Vector2(0, 1.9) + Vector2(cos(a), sin(a) * 0.7) * lerpf(4.2, 0.7, k * k), 0.022 * (0.5 + h) * sin(k * PI), Color(CREAM, 0.7 * _in(c["in"], 0.5, t))])
	else:
		s["body"] = [Vector2.ZERO, 0.0, Vector2.ONE * (1.0 + 0.42 * exp(-b * 22.0))]
		s["squash"] = 1.0 - 0.42 * exp(-b * 4.5) * cos(b * 15.0)
		var tired := _in(0.5, 0.6, b) * (1.0 - _in(c["pull"], c["pull"] + 0.1, t))
		var look := Vector2(0.8 * sin(b * 4.0), 0.5).lerp(Vector2(0, -1), smoothstep(c["pull"], c["pull"] + 0.2, t)).lerp(Vector2(0, 1), smoothstep(c["word"], c["word"] + 0.1, t)).lerp(Vector2.ZERO, _in(c["lands"] + 0.1, c["lands"] + 0.2, t))
		s["eyes"] = _eyes(look, 1.0 - _in(c["ready"] - 0.12, c["ready"], t), minf(_blink(t, c["poof"], 0.12), 1.0 - 0.4 * tired), minf(_blink(t, c["poof"], 0.12), 1.0 - 0.4 * tired))
		var places := PackedVector2Array()
		var sizes := PackedFloat32Array()
		for i in 8:   # the eighth heap makes the crown
			var dots: PackedVector2Array = LOGO._word[i]["dots"] if i < 7 else LOGO.crown_dots()
			var from: float = t - c["pull"] - (0.06 * i if i < 7 else 0.55)
			for j in dots.size():
				var h := _chance(j, i)
				var h2 := _chance(j, i + 9)
				var a := TAU * h
				var far := (1.0 - exp(-b * (3.2 + 2.0 * h2))) * (1.2 + 6.2 * sqrt(h2))
				var p := Vector2(0, 1.9) + Vector2(cos(a) * 1.25, sin(a) * 0.72) * far
				p += Vector2(sin(b * 1.7 + h * 20.0), cos(b * 1.3 + h2 * 20.0)) * 0.28 * minf(1.0, b * 2.0) + Vector2(0, -0.10 * b * b)
				var k := _in(h2 * 0.18, 0.42 + h * 0.22, from)
				var e := k * k * (3.0 - 2.0 * k)
				var swirl := (p - dots[j]).rotated(e * 1.5) * (1.0 - e)
				places.append(dots[j] + swirl)
				sizes.append((0.022 + 0.026 * h2 * (1.0 - e) + 0.014 * e) * (1.0 - (_in(0.62, 0.86, from) if i < 7 else _in(0.54, 0.64, from))))
		s["dust"] = [places, sizes, CREAM]
		for i in 7:
			var k: float = _in(c["pull"] + 0.06 * i + 0.52, c["pull"] + 0.06 * i + 0.70, t)
			s["word"][i] = [0.0, 1.0 + 0.10 * sin(k * PI), k, 0.0, 0.0]
		var solid := _in(c["pull"] + 1.07, c["lands"] - 0.04, t)
		if t < c["lands"] and solid > 0.0:
			s["crown"] = [LOGO.CROWN_LIFT * (1.0 - _in(c["lands"] - 0.1, c["lands"], t)), 0.0, solid]
	_landed(s, t - c["lands"])

# ---------------- thieves ----------------
## A little one: [foot, size, step (its legs), face -1/1, arms up 0..1, cap colour, blink]
static func little(out: Array, at: Vector2, size: float, step: float, way := 1.0, up := 0.0, lid := 1.0, turn := 0.0) -> void:
	var xf := Transform2D(turn, at) * Transform2D(0.0, Vector2(way, 1.0) * size, 0.0, Vector2(0, 0.05 * absf(sin(step)) * size))
	for i in 2:
		var k := sin(step + i * PI)
		out.append([xf * LOGO._oval([(-0.11 if i else 0.11) + 0.13 * k, 0.05 + 0.10 * maxf(0.0, cos(step + i * PI)), 0.10, 0.06]), CREAM.darkened(0.25)])
	out.append([xf * PackedVector2Array([Vector2(-0.20, 0.10), Vector2(0.20, 0.10), Vector2(0.17, 0.48), Vector2(-0.17, 0.48)]), CREAM])
	for i in 2:
		var side := -1.0 if i else 1.0
		var hand := Vector2(side * 0.33, 0.30).lerp(Vector2(side * 0.36, 0.88), up)
		out.append([xf * PackedVector2Array([Vector2(side * 0.16, 0.34), Vector2(side * 0.16, 0.25), hand + Vector2(side * 0.05, -0.03), hand + Vector2(-side * 0.02, 0.05)]), CREAM.darkened(0.12)])
	var cap := PackedVector2Array()
	for i in 17:
		cap.append(Vector2(0.44 * cos(i * PI / 16.0), 0.46 + 0.36 * sin(i * PI / 16.0)))
	out.append([xf * cap, RED])
	for o in [[0.03, 0.68, 0.075, 0.055], [-0.22, 0.60, 0.05, 0.045], [0.25, 0.59, 0.05, 0.04]]:
		out.append([xf * LOGO._oval(o), CREAM])
	for x in [0.02, 0.13]:
		out.append([xf * LOGO._oval([x, 0.34, 0.028, 0.045 * maxf(0.15, lid)]), BACK])

const FLOOR := -1.30
static func _thieves(s: Dictionary, t: float, c: Dictionary) -> void:
	var cheer: float = t - c["lands"]
	for i in range(6, -1, -1):   # the one for the N runs in front
		var drop: float = c["drops"][6 - i]
		var x := x_of(i) - 8.6 * (1.0 - _in(drop - 0.95, drop - 0.10, t))
		var carrying := t < drop
		var u := t - drop
		var still := t > drop - 0.10
		var hop := 0.0
		if not carrying:
			hop = 0.32 * sin(_in(0.0, 0.25, u) * PI)
		if cheer > 0.0:
			hop = 0.42 * absf(sin(cheer * 9.0 + i * 0.5)) * (1.0 - _in(0.7, 0.85, cheer))
		var arms := 1.0 if carrying or cheer > 0.0 else 1.0 - _in(0.2, 0.35, u)
		var scare: bool = t > c["trip"] and cheer < 0.0
		if t > drop - 1.0:
			little(s["under"], Vector2(x, FLOOR + hop), 0.95, 0.0 if still else t * 26.0 + i, 1.0 if t < c["trip"] - 0.3 or i < 4 else -1.0, arms, 1.5 if scare else _blink(t, drop + 0.5 + 0.2 * (i % 3), 0.06), 0.0)
			var heave := _in(drop - 0.02, drop + 0.20, t)
			var e: float = LOGO._back(heave)
			s["word"][i] = [lerpf(FLOOR + 0.80 + 0.05 * absf(sin(t * 26.0 + i)) * (0.0 if still else 1.0), 0.0, e) + 0.25 * sin(heave * PI), lerpf(0.82, 1.0, e), 1.0, x - x_of(i), 0.07 * sin(t * 26.0 + i) * (0.0 if still else 1.0)]
			if u > 0.16:
				LOGO._puff_at(s["spores"], Vector2(x_of(i), 0.05), u - 0.16, i, 0.5)
	# the eighth: the smallest, with the crown
	var late := _in(c["trip"] - 1.15, c["trip"], t)
	var run := Vector2(lerpf(-7.8, 0.62, late), FLOOR - 0.34)
	var u: float = t - c["trip"]
	if t < c["trip"]:
		var sway := sin(t * 9.0)
		little(s["over"], run, 0.72, t * 34.0, 1.0, 1.0, 1.0, 0.10 * sway)
		s["crown_at"] = [run + Vector2(-0.10 * sway, 0.98), -0.16 * sway, 1.0]
	else:   # falls on its face, slides, gets up
		var slid := 0.75 * (1.0 - exp(-u * 7.0))
		var flat := (1.0 - smoothstep(0.45, 0.62, u)) * smoothstep(0.0, 0.07, u)
		little(s["over"], run + Vector2(slid, 0.14 * flat + (0.40 * absf(sin(cheer * 11.0)) * (1.0 - _in(0.7, 0.85, cheer)) if cheer > 0.15 else 0.0)), 0.72, 0.0, 1.0, 1.0 if u < 0.45 or cheer > 0.15 else 0.0, 0.1 if flat > 0.5 else 1.0, -1.45 * flat)
		LOGO._puff_at(s["spores"], run + Vector2(0.5, 0), u, 77, 0.9)
		var fly := _in(0.0, c["lands"] - c["trip"], u)
		if fly < 1.0:
			var from := run + Vector2(0.0, 0.98)
			s["crown_at"] = [from.lerp(LOGO.CROWN_AT, fly) + Vector2(0.55 * sin(fly * PI), 5.6 * fly * (1.0 - fly)), TAU * 2.0 * (1.0 - fly), 1.0]
	var at: Vector2 = s["crown_at"][0] if s.has("crown_at") else Vector2(0, 2.6)
	var look := ((at if t > c["trip"] - 1.0 else Vector2(x_of(6 - clampi(int((t - 0.75) / 0.18), 0, 6)), 0.0)) - Vector2(0, 2.0)).limit_length(1.0)
	s["eyes"] = _eyes(look.lerp(Vector2.ZERO, _in(0.2, 0.3, cheer)), _in(0.25, 0.4, t) * (1.0 - _in(c["ready"] - 0.12, c["ready"], t)), _blink(t, c["lands"] + 0.05), _blink(t, c["lands"] + 0.05))
	_landed(s, cheer)

# ---------------- roots ----------------
static var _way: Array = []   # per letter: the root's way down to it, then once round its edge, in even steps
static func _ways() -> Array:
	if _way.is_empty():
		for i in 7:
			var outline: PackedVector2Array = LOGO._word[i]["edge"][0]
			var start := 0   # the corner nearest to the stem
			for j in outline.size():
				if outline[j].distance_to(Vector2(x_of(i) * 0.9, 1.3)) < outline[start].distance_to(Vector2(x_of(i) * 0.9, 1.3)):
					start = j
			var a := Vector2((i - 3) * 0.045, 1.27)
			var b := outline[start]
			var line := PackedVector2Array()
			for k in 25:
				var u := k / 24.0
				line.append(a.bezier_interpolate(Vector2(a.x + (i - 3) * 0.10, 1.10), Vector2(b.x * 0.75, b.y + 0.34 + 0.05 * absi(i - 3)), b, u) + Vector2(0, 0.022 * sin(u * 19.0 + i) * sin(u * PI)))
			for j in outline.size():
				line.append(outline[(start + (j + 1) * (1 if i >= 3 else -1) + outline.size() * 2) % outline.size()])
			_way.append(line)
	return _way

static func _part(line: PackedVector2Array, a: float, b: float) -> PackedVector2Array:   # from a to b (0..1 of its length)
	var long := 0.0
	for i in line.size() - 1:
		long += line[i].distance_to(line[i + 1])
	var out := PackedVector2Array()
	var at := 0.0
	for i in line.size() - 1:
		var d := line[i].distance_to(line[i + 1])
		if d > 0.0 and at + d >= a * long and at <= b * long:
			if out.is_empty():
				out.append(line[i].lerp(line[i + 1], clampf((a * long - at) / d, 0.0, 1.0)))
			out.append(line[i].lerp(line[i + 1], clampf((b * long - at) / d, 0.0, 1.0)))
		at += d
	return out

static func _roots(s: Dictionary, t: float, c: Dictionary) -> void:
	var beat := 0.0
	for at in [0.3, 0.55, 1.1, 1.35, 1.9, 2.15]:   # a heart
		if t > at:
			beat += exp(-(t - at) * 12.0)
	s["squash"] = 1.0 - 0.07 * beat
	var ways := _ways()
	for i in 7:
		var begin: float = c["grow"] + 0.06 * absi(i - 3)
		var k := _in(begin, c["drawn"] - 0.05 * (3 - absi(i - 3)), t)
		var grown := k * k * (3.0 - 2.0 * k)
		var gone := smoothstep(c["drawn"] + 0.1, c["filled"] + 0.1, t)
		if grown > 0.0 and gone < 1.0:
			var line := _part(ways[i], gone * 0.35, grown)
			if line.size() > 1:
				s["under"].append([line, CREAM, 0.045 * (1.0 + 0.5 * beat) * (1.0 - 0.6 * gone)])
				if k < 1.0:   # its tip, and hairs that come and go behind it
					s["spores"].append([line[-1], 0.055, CREAM])
					for h in 3:
						var p: Vector2 = line[maxi(0, line.size() - 2 - h)]
						var a := _chance(i * 9 + h, line.size()) * TAU
						s["under"].append([PackedVector2Array([p, p + Vector2(cos(a), sin(a)) * 0.16]), Color(CREAM, 0.6), 0.02])
		var fill := _in(c["drawn"] + 0.03 * absi(i - 3), c["filled"], t)
		s["word"][i] = [0.0, 1.0, 1.0 if fill > 0.0 else 0.0, 0.0, 0.0]
		s.get_or_add("full", []).append(fill)
	# the crown comes up out of the cap, a point at a time
	if t < c["lands"]:
		var up := 0.0
		for p in c["prongs"]:
			up += LOGO._back(_in(p, p + 0.14, t)) / 3.0
		if t > c["prongs"][0]:
			s["crown"] = [0.0, 0.0, 1.0]
			s["sprout"] = c["prongs"].map(func(p): return LOGO._back(_in(p, p + 0.14, t)))
	var open := _in(1.0, 1.1, t) * (1.0 - _in(c["ready"] - 0.12, c["ready"], t))
	var look := Vector2(0, -1).lerp(Vector2(-0.9, -0.5), smoothstep(1.3, 1.38, t)).lerp(Vector2(0.9, -0.5), smoothstep(1.65, 1.73, t)).lerp(Vector2(0, 1), smoothstep(c["filled"] + 0.05, c["filled"] + 0.15, t)).lerp(Vector2.ZERO, _in(c["lands"] + 0.15, c["lands"] + 0.25, t))
	s["eyes"] = _eyes(look, open, minf(_blink(t, 1.5, 0.06), _blink(t, c["lands"] + 0.05)), minf(_blink(t, 1.5, 0.06), _blink(t, c["lands"] + 0.05)))
	_landed(s, t - c["lands"], 0.8)

# ---------------- heart ----------------
# The net: a honeycomb pulled out of shape. Cells for the ground between, edges for the roots, each corner's way from the stem
static var _cells: Array = []    # [corners, its middle]
static var _veins: Array = []    # [the line, how far from the stem it begins, how far it ends]
const HEX := 1.02
static func _net() -> void:
	if not _cells.is_empty():
		return
	var at := {}
	var ways := {}
	for gy in range(-4, 5):
		for gx in range(-8, 9):
			var mid := Vector2((gx + (0.5 if gy % 2 else 0.0)) * HEX * 1.732, 1.25 + gy * HEX * 1.5)
			var keys := []
			for i in 6:
				var c := mid + Vector2(sin(i * TAU / 6.0), cos(i * TAU / 6.0)) * HEX
				var key := Vector2i(roundi(c.x * 20.0 / HEX), roundi(c.y * 20.0 / HEX))
				for dx in [-1, 0, 1]:   # (the same corner from another cell, a hair off)
					for dy in [-1, 0, 1]:
						if at.has(key + Vector2i(dx, dy)):
							key += Vector2i(dx, dy)
							dx = 0
							dy = 0
				if not at.has(key):
					at[key] = c + Vector2(_chance(key.x, key.y + 7) - 0.5, _chance(key.x + 3, key.y) - 0.5) * 0.62
				keys.append(key)
			_cells.append([keys, mid])
			for i in 6:
				ways.get_or_add(keys[i], {})[keys[(i + 1) % 6]] = true
				ways.get_or_add(keys[(i + 1) % 6], {})[keys[i]] = true
	# how far it is to each corner along the roots
	var stem := Vector2(0, 1.27)
	var far := {}
	for k in at:
		far[k] = stem.distance_to(at[k]) * 1.1 if stem.distance_to(at[k]) < HEX * 1.25 else 999.0
		if far[k] < 99.0:
			_veins.append([_wander(stem, at[k]), 0.0, far[k]])
	for _round in 24:
		var better := false
		for k in ways:
			for o in ways[k]:
				var d: float = far[k] + (at[k] as Vector2).distance_to(at[o])
				if d < far[o] - 0.001:
					far[o] = d
					better = true
		if not better:
			break
	var done := {}
	for k in ways:
		for o in ways[k]:
			if not done.has([o, k]):
				done[[k, o]] = true
				var from = k if far[k] <= far[o] else o
				var to = o if from == k else k
				_veins.append([_wander(at[from], at[to]), far[from], far[from] + (at[from] as Vector2).distance_to(at[to])])
	for c in _cells:
		c[0] = PackedVector2Array(c[0].map(func(k): return at[k]))

static func _wander(a: Vector2, b: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	var n := (b - a).orthogonal()
	var h := _chance(int(a.x * 31.0), int(b.y * 29.0)) - 0.5
	for i in 9:
		var u := i / 8.0
		out.append(a.lerp(b, u) + n * (h * 0.34 * sin(u * PI) + 0.045 * sin(u * 13.0 + h * 9.0) * sin(u * PI)))
	return out

## The roots as far as `front` (the way along them), and brighter where a beat is passing. `gone`: let go as far as this
static func net(out: Array, front: float, pulse: float, lit: float, gone := -1.0) -> void:
	_net()
	for v in _veins:
		var a: float = v[1]
		var b: float = v[2]
		if a >= front or b <= gone:
			continue
		var line: PackedVector2Array = v[0]
		if b > front or a < gone:
			line = _part(line, clampf((gone - a) / (b - a), 0.0, 1.0), clampf((front - a) / (b - a), 0.0, 1.0))
			if line.size() < 2:
				continue
		var near := exp(-pow((a + b) * 0.5 - pulse, 2.0) * 0.55) * lit
		var m: Vector2 = v[0][4]
		if gone < 0.0 and absf(m.x) < 3.9 and m.y > -0.35 and m.y < 1.2:   # (behind the word: quieter)
			near *= 0.25
		out.append([line, BACK.lerp(CREAM, clampf(0.20 + 0.72 * near, 0.0, 1.0)), (0.030 + 0.070 * exp(-a * 0.34)) * (1.0 + 0.7 * near)])

static func _heart(s: Dictionary, t: float, c: Dictionary) -> void:
	var beat := 0.0
	var last := -9.0
	for i in c["beats"].size():
		var u: float = t - c["beats"][i]
		if u > 0.0:
			beat += exp(-u * 11.0) * (1.0 if i % 2 == 0 else 0.65)
			last = c["beats"][i]
	if t > c["lands"]:
		last = c["lands"]
	s["squash"] = 1.0 - 0.10 * beat
	s["body"] = [Vector2.ZERO, 0.0, Vector2.ONE * (1.0 + 0.045 * beat)]
	var grown := _in(c["grow"], 2.1, t)
	net(s["under"], 13.5 * pow(grown, 1.25), (t - last) * 15.0, clampf(1.15 - (t - last) * 0.9, 0.0, 1.0))
	# the word: drawn by the first beats, filled by the rest
	var ways := _ways()
	var full := 0.0
	for f in [[1.15, 0.36], [2.0, 0.36], [2.28, 0.28]]:
		full += f[1] * LOGO._back(_in(f[0], f[0] + 0.26, t))
	for i in 7:
		var k := _in(0.55 + 0.05 * absi(i - 3), 1.35 + 0.05 * absi(i - 3), t)
		var e := k * k * (3.0 - 2.0 * k)
		var bye := smoothstep(2.25, 2.7, t)
		if e > 0.0 and bye < 1.0:
			var line := _part(ways[i], bye * 0.35, e)
			if line.size() > 1:
				s["under"].append([line, CREAM, 0.045 * (1.0 + 0.6 * beat) * (1.0 - 0.6 * bye)])
				if k < 1.0:
					s["spores"].append([line[-1], 0.055, CREAM])
		s["word"][i] = [0.05 * beat * _in(2.28, 2.3, t), 1.0 + 0.03 * beat, 1.0 if full > 0.0 else 0.0, 0.0, 0.0]
		s.get_or_add("full", []).append(clampf(full, 0.0, 1.0))
	_sprouting(s, t, c)
	s["gild"] = _in(c["lands"] - 0.05, c["lands"] + 0.16, t)
	var look := Vector2(0, -0.9).lerp(Vector2(-0.9, -0.2), smoothstep(0.95, 1.03, t)).lerp(Vector2(0.9, -0.2), smoothstep(1.55, 1.63, t)).lerp(Vector2(0, 1), smoothstep(2.5, 2.6, t)).lerp(Vector2.ZERO, _in(c["lands"] + 0.2, c["lands"] + 0.3, t))
	var lid := minf(_blink(t, 1.3, 0.06), _blink(t, c["lands"] + 0.05))
	s["eyes"] = _eyes(look, _in(0.7, 0.8, t) * (1.0 - _in(c["ready"] - 0.12, c["ready"], t)), lid, lid)
	_landed(s, t - c["lands"], 0.8)

static func _sprouting(s: Dictionary, t: float, c: Dictionary) -> void:
	if t < c["lands"] and t > c["prongs"][0]:
		s["crown"] = [0.0, 0.0, 1.0]
		s["sprout"] = c["prongs"].map(func(p): return LOGO._back(_in(p, p + 0.14, t)))

# ---------------- haul ----------------
# The dig: a hill of soil, seven roots that stand in it, and what they pull out
const ROOT := Color(0.66, 0.57, 0.43)        # darker than the letters, so that the word stays the word
const SOIL := Color(0.098, 0.130, 0.122)
const SOIL_EDGE := Color(0.200, 0.232, 0.205)
const CRUMB := Color(0.375, 0.345, 0.275)
const HILL := -1.14
const HOLD := -1.60                          # where a root has hold of its letter
const CROWN_X := 0.56

static func _bump(x: float, at: float, wide: float) -> float:
	return exp(-pow((x - at) / wide, 2.0))

static func _tug(t: float, c: Dictionary, i: int) -> float:   # one heave: up fast, and it gives back; the last one is held
	var u: float = t - c["tugs"][i]
	if i == 2:
		return _in(-0.02, 0.10, u) * (1.0 - _in(c["burst"] - 0.01, c["burst"] + 0.02, t))
	return smoothstep(-0.02, 0.08, u) * (1.0 - 0.72 * smoothstep(0.09, 0.22, u))

static func _hill(x: float, t: float, c: Dictionary) -> float:
	var y: float = HILL + 0.07 * sin(x * 0.9 + 0.6) + 0.035 * sin(x * 2.3) - 0.014 * x * x
	y -= 3.2 * (1.0 - LOGO._back(_in(0.02, 0.55, t))) + 1.9 * pow(_in(c["lands"] + 0.12, c["ready"] - 0.12, t), 2.0)
	for n in 7:
		var u: float = t - c["pulls"][n]
		if u > -0.14 and u < 0.9:   # it swells, it opens, it closes again
			var w: float = 0.20 * smoothstep(-0.14, 0.02, u) * (1.0 - smoothstep(0.03, 0.14, u)) - 0.10 * smoothstep(0.06, 0.16, u) * (1.0 - smoothstep(0.3, 0.9, u))
			y += w * _bump(x, x_of(c["order"][n]), 0.42)
	var b: float = t - c["burst"]
	if b < 0.0:
		y += (0.15 * _tug(t, c, 0) + 0.24 * _tug(t, c, 1) * _in(0.0, 0.01, t - c["tugs"][1] + 0.02) + 0.36 * _tug(t, c, 2)) * _bump(x, CROWN_X, 0.72)
	elif b < 1.3:
		y += (0.42 * (1.0 - smoothstep(0.0, 0.10, b)) - 0.26 * smoothstep(0.03, 0.12, b) * (1.0 - smoothstep(0.35, 1.2, b))) * _bump(x, CROWN_X, 0.66)
		y += 0.10 * sin((absf(x - CROWN_X) - b * 7.0) * 3.0) * exp(-b * 5.0) * smoothstep(0.0, 0.05, b)   # (the knock runs out through it)
	return y

static func _leg(from: Vector2, to: Vector2, t: float, i: int, loose: float) -> PackedVector2Array:   # out, over and down, like a spider's
	var out := PackedVector2Array()
	var wide := absf(to.x - from.x)
	var side := signf(to.x - from.x)
	for k in 33:
		var u := k / 32.0
		var p := from.bezier_interpolate(from + Vector2(side * wide * 0.42, -0.12 + 0.17 * wide), Vector2(to.x + side * 0.10 * wide, lerpf(to.y, from.y, 0.62) + 0.06 * wide), to, u)
		p.x += sin(u * 7.0 + i * 1.7 - t * 4.0) * 0.045 * loose * sin(u * PI)
		out.append(p)
	return out

static func _root(s: Dictionary, line: PackedVector2Array, a: float, b: float, thick: float, i: int) -> void:
	var l := _part(line, a, b)
	if l.size() < 3:
		return
	s["under"].append([l, CREAM.lerp(ROOT, 0.35), ROOT, thick * lerpf(1.0, 0.62, a), 0.016])
	for h in 3:   # its own little roots
		var at := 0.34 + 0.19 * h + 0.05 * _chance(i, h)
		var grown := clampf((b - at - 0.07) * 5.0, 0.0, 1.0)
		if grown > 0.05 and at > a:
			var q := line[int(at * (line.size() - 1))]
			var d := (line[mini(int(at * 32.0) + 1, 32)] - q).normalized()
			var n := d.orthogonal() * (1.0 if (h + i) % 2 else -1.0)
			var hair := PackedVector2Array()
			for k in 7:
				var u := k / 6.0
				hair.append(q + (d * 0.20 * u + n * 0.15 * sin(u * 1.5)) * grown)
			s["under"].append([hair, ROOT, ROOT, thick * 0.42, 0.010])

static func _crumbs(s: Dictionary, at: Vector2, u: float, seed: int, count: int, hard: float, t: float, c: Dictionary) -> void:   # up, over, and back into the soil
	if u <= 0.0 or u > 1.1:
		return
	for i in count:
		var h := _chance(i, seed)
		var w := _chance(i, seed + 40) * 2.0 - 1.0
		var p := at + Vector2(w * (0.16 + 0.18 * hard + 1.7 * hard * u), 0.10 * h * hard + (1.1 + 2.7 * h) * hard * u - 5.6 * u * u)
		if p.y > _hill(p.x, t, c) - 0.02:
			s["spores"].append([p, 0.022 + 0.032 * _chance(i, seed + 9), CRUMB.lerp(CREAM, 0.35 * h)])

static func _haul(s: Dictionary, t: float, c: Dictionary) -> void:
	var order: Array = c["order"]
	var b: float = t - c["burst"]
	# the mushroom: a small dip for each letter; it crouches and heaves for the heavy one
	var sq := 1.0 + 0.02 * sin(t * 5.0) * _in(0.9, 1.1, t) * (1.0 - _in(c["tugs"][0] - 0.3, c["tugs"][0], t))
	var lift := 0.0
	var lean := 0.0
	for n in 7:
		var u: float = t - c["pulls"][n]
		var k := smoothstep(-0.12, 0.0, u) * (1.0 - smoothstep(0.0, 0.16, u))
		sq += -0.10 * k + 0.07 * sin(_in(0.06, 0.30, u) * PI)
		lean += 0.045 * (order[n] - 3) / 3.0 * sin(_in(-0.10, 0.28, u) * PI)
	for i in 3:
		var u: float = t - c["tugs"][i]
		sq -= (0.14 + 0.05 * i) * sin(_in(-0.12, 0.02, u) * PI)
		if b < 0.0 and (i == 2 or t < c["tugs"][i + 1] - 0.02):
			var g := _tug(t, c, i)
			sq += (0.07 + 0.04 * i) * g
			lift = (0.07 + 0.045 * i) * g
			lean = -(0.03 + 0.03 * i) * g
	var shake := _tug(t, c, 2) * _in(c["tugs"][2] + 0.06, c["burst"], t) if b < 0.0 else 0.0
	if b > 0.0:   # let go all at once: it sits down hard, and comes up again
		lift = 0.16 * (1.0 - _in(0.0, 0.06, b))
		sq -= 0.34 * exp(-b * 7.0) * cos(b * 19.0) * _in(0.0, 0.05, b)
		lean = 0.10 * exp(-b * 6.0) * sin(b * 15.0)
	s["squash"] = sq
	s["body"] = [Vector2(0.022 * shake * sin(t * 118.0), lift), lean, Vector2.ONE]
	var stem := Vector2(0, 1.29 + lift)
	# seven letters
	for n in 7:
		var i: int = order[n]
		var x := x_of(i)
		var u: float = t - c["pulls"][n]
		var go := 0.03 * absi(i - 3)
		var down := _in(c["reach"][0] + go, c["reach"][1] - 0.09 + go, t)
		var up := _in(0.0, 0.36, u)
		var y: float = lerpf(-2.55, 0.0, LOGO._back(up)) if up > 0.0 else -2.55
		var off := _in(0.34, 0.58, u)
		if down > 0.0 and off < 1.0:
			var end := Vector2(x, maxf(HOLD, y + 0.95) + 0.05 * smoothstep(-0.12, 0.0, u) * (1.0 - up))
			var line := _leg(stem + Vector2((i - 3) * 0.035, 0), end, t, i, (1.0 - smoothstep(-0.2, -0.05, u)) * down)
			_root(s, line, 0.0, (1.0 - pow(1.0 - down, 2.6)) * (1.0 - off * off * (3.0 - 2.0 * off)), 0.105 * (1.0 - 0.25 * sin(up * PI)), i)
			_crumbs(s, Vector2(x, HILL - 0.05), t - (c["reach"][1] - 0.16 + go), 70 + i, 3, 0.55, t, c)
		if up > 0.0:
			var stretch := 0.20 * (1.0 - smoothstep(0.15, 0.55, up)) - 0.15 * sin(_in(0.27, 0.45, u) * PI) + 0.05 * sin(_in(0.45, 0.62, u) * PI)
			s["word"][i] = [y, 1.0, 1.0, 0.0, 0.13 * (1.0 if n % 2 else -1.0) * exp(-u * 6.0) * cos(u * 16.0)]
			s.get_or_add("dip", [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0])[i] = -stretch
			_crumbs(s, Vector2(x, HILL + 0.05), u - 0.04, n, 8, 1.0, t, c)
			_crumbs(s, Vector2(x, 0.0), u - 0.20, 20 + n, 3, 0.35, t, c)   # (and some that had come along)
		if b > 0.0:
			var w := b - 0.05 - absf(x - CROWN_X) * 0.045
			if w > 0.0:
				s["word"][i][0] += 0.17 * exp(-w * 7.0) * absf(sin(w * 12.0))
	# and then something heavy. It shows a little more each time
	var reach := _in(2.46, 2.70, t)
	var hold := 0.0
	var seen := 0.0
	if b < 0.0:
		for i in 3:
			if t > c["tugs"][i] - 0.02:
				hold = _tug(t, c, i)
				seen = [0.02, 0.20, 0.36][i] * hold
	if reach > 0.0 and b < 0.30:
		var crown_y := _hill(CROWN_X, t, c) - 0.48 + seen
		var line := _leg(stem + Vector2(0.03, 0), Vector2(CROWN_X, crown_y + 0.34 if b < 0.0 else -0.8), t, 9, (1.0 - _in(2.62, 2.74, t)) * 0.8)
		_root(s, line, 0.0, (1.0 - pow(1.0 - reach, 2.4)) * (1.0 - _in(0.0, 0.24, b)), 0.15 - 0.025 * hold, 9)
		if b < 0.0 and t > c["tugs"][0] - 0.02:
			s["crown_at"] = [Vector2(CROWN_X + 0.014 * shake * sin(t * 104.0), crown_y), 0.10 * hold * sin(t * 31.0) * (1.0 - shake), 1.0]
	for i in 3:
		_crumbs(s, Vector2(CROWN_X, HILL + 0.12 + 0.1 * i), t - c["tugs"][i] - 0.02, 30 + i, 5 + 2 * i, 0.55 + 0.12 * i, t, c)
	if b > 0.0:
		_crumbs(s, Vector2(CROWN_X, HILL + 0.2), b, 50, 20, 1.35, t, c)
		var k := _in(c["burst"], c["lands"], t)
		if k < 1.0:
			for j in range(5, -1, -1):   # where it was a moment ago: gold dust
				var q := k - 0.055 * j
				if q > 0.0 and j > 0:
					var h := _chance(j, int(k * 40.0)) - 0.5
					s["spores"].append([_flight(q) + Vector2(h * 0.3, 0.1 + h * 0.2), 0.040 * (1.0 - j / 6.0), LOGO.GOLD])
			s["crown_at"] = [_flight(k), -TAU * (1.0 - k) * (1.0 - 0.25 * k), 1.0 + 0.22 * (1.0 - smoothstep(0.0, 0.35, k))]
	# what it looks at
	var look := Vector2(0, -1)
	if t < c["tugs"][0]:
		for n in 7:
			look = look.lerp((Vector2(x_of(order[n]), -0.6) - Vector2(0, 2)).normalized(), smoothstep(c["pulls"][n] - 0.15, c["pulls"][n] - 0.06, t))
		look = look.lerp(Vector2(0.3, -0.95), smoothstep(2.46, 2.56, t))
	elif b > 0.0 and t < c["lands"]:
		look = ((_flight(_in(c["burst"], c["lands"], t)) - Vector2(0, 2.0)) * 0.9).limit_length(1.0)
	elif b > 0.0:
		look = Vector2(0, 1)
	look = look.lerp(Vector2.ZERO, _in(c["lands"] + 0.18, c["lands"] + 0.28, t))
	var strain := 1.0   # it shuts its eyes for the heavy one
	if b < 0.06:
		for i in 3:
			strain = minf(strain, 1.0 - 0.95 * minf(1.0, 1.4 * _tug(t, c, i)) * (1.0 - _in(0.02, 0.06, b)))
		if t > c["tugs"][2] - 0.02 and b < 0.0:
			strain = 0.05
	var lid := minf(strain, _blink(t, c["lands"] + 0.04)) * (1.0 + 0.28 * sin(_in(0.03, 0.55, b) * PI))
	s["eyes"] = _eyes(look, _in(0.22, 0.36, t) * (1.0 - _in(c["ready"] - 0.12, c["ready"], t)), lid, lid)
	# the soil, in front of everything that is in it
	if t < c["ready"] - 0.12:
		var hill := PackedVector2Array()
		for k in 181:
			var x := -9.0 + k * 0.1
			hill.append(Vector2(x, _hill(x, t, c)))
		var ground_ := hill.duplicate()
		ground_.append(Vector2(9.0, -14.0))
		ground_.append(Vector2(-9.0, -14.0))
		s["over"].append([ground_, SOIL])
		s["over"].append([hill, SOIL_EDGE, 0.034])
		for k in 15:   # stones in it
			var x := -5.4 + k * 0.77 + 0.4 * _chance(k, 3)
			var w := 0.05 + 0.07 * _chance(k, 5)
			s["over"].append([Transform2D(0.0, Vector2(x, _hill(x, t, c) - 0.22 - 0.34 * _chance(k, 8))) * LOGO._oval([0.0, 0.0, w, w * 0.62]), SOIL_EDGE.lerp(SOIL, 0.45)])
	_landed(s, t - c["lands"], 1.1)
	var a: float = t - c["lands"]
	if a > 0.0 and a < 0.6:
		for i in 9:
			var h := _chance(i, 77)
			var way := lerpf(0.25, PI - 0.25, (i + 0.5 * h) / 9.0)
			s["spores"].append([LOGO.CROWN_AT + Vector2(cos(way), sin(way) * 0.8) * (0.45 + (0.6 + 0.5 * h) * (1.0 - exp(-a * 6.0))) + Vector2(0, -0.9 * a * a), 0.044 * (1.0 - a / 0.6), LOGO.GOLD])

static func _flight(k: float) -> Vector2:
	return Vector2(lerpf(CROWN_X, 0.0, smoothstep(0.25, 1.0, k)) + 0.82 * sin(PI * pow(k, 0.85)) * (1.0 - 0.5 * k), lerpf(HILL - 0.1, LOGO.CROWN_AT.y, k) + 10.6 * k * (1.0 - k))

# ---------------- line ----------------
static var _strokes: Array = []   # letter by letter: how it gets there and once round it; the last one is the way to the crown, and round that
static func _signature() -> Array:
	if _strokes.is_empty():
		var at := Vector2(-0.03, 1.27)
		var way := Vector2(-0.6, -0.9)
		for i in 7:
			var outline: PackedVector2Array = LOGO._word[i]["edge"][0]
			var foot := Vector2(x_of(i) - 0.5, 0.0)
			var start := 0
			for j in outline.size():
				if outline[j].distance_to(foot) < outline[start].distance_to(foot):
					start = j
			var b := outline[start]
			var line := PackedVector2Array()
			var long := at.distance_to(b)
			for k in 25:
				if i == 0:   # out of the stem and round to the left in one swing
					line.append(at.bezier_interpolate(at + Vector2(-0.4, -0.35), b + Vector2(-1.5, 1.9), b, k / 24.0))
				else:
					line.append(at.bezier_interpolate(at + Vector2(0.15, -0.55), b + Vector2(-0.45, -0.42), b, k / 24.0))
			var turn := 1 if _clockwise(outline) else -1
			for j in outline.size():
				line.append(outline[(start + (j + 1) * turn + outline.size() * 2) % outline.size()])
			_strokes.append(line)
			at = b
		var gold := PackedVector2Array()
		for p in LOGO._crown:
			gold.append(p + LOGO.CROWN_AT)
		var line := PackedVector2Array()
		for k in 41:   # under the last letter, up past it, and round over the cap
			var u := k / 40.0
			line.append(at.bezier_interpolate(Vector2(4.1, -1.3), Vector2(4.9, 1.6), Vector2(2.7, 2.9), minf(1.0, u * 2.0)) if u < 0.5 else Vector2(2.7, 2.9).bezier_interpolate(Vector2(1.1, 3.9), Vector2(-1.7, 4.0), gold[0], u * 2.0 - 1.0))
		for j in gold.size():
			line.append(gold[(j + 1) % gold.size()])
		_strokes.append(line)
	return _strokes

static func _clockwise(p: PackedVector2Array) -> bool:
	var sum := 0.0
	for i in p.size():
		sum += p[i].cross(p[(i + 1) % p.size()])
	return sum < 0.0

static func _one_line(s: Dictionary, t: float, c: Dictionary) -> void:
	var strokes := _signature()
	var marks: Array = c["marks"]
	var tip := Vector2(0, 1.2)
	for i in 8:
		var from: float = marks[i]
		var to: float = marks[i + 1] if i < 7 else c["drawn"]
		var k := _in(from, to, t)
		if k > 0.0:
			if i == 7:
				k = k * k * (3.0 - 2.0 * k) * 0.5 + k * 0.5
			var gone := _in(to + 0.15, to + 0.75, t) if i < 7 else _in(c["lands"], c["lands"] + 0.45, t)   # the ink between the letters dries away
			if gone < 1.0:
				var line := _part(strokes[i], gone * (0.62 if i == 7 else 0.5), k)
				if line.size() > 1:
					tip = line[-1]
					s["under" if i < 7 else "over"].append([line, CREAM if i < 7 else CREAM.lerp(LOGO.GOLD, smoothstep(0.45, 0.75, k)), 0.062 * (1.0 - 0.75 * gone)])
		if i < 7:
			var full := _in(to - 0.03, to + 0.34, t)
			s["word"][i] = [0.10 * sin(_in(to, to + 0.3, t) * PI), 1.0, 1.0 if full > 0.0 else 0.0, 0.0, 0.0]
			s.get_or_add("full", []).append(full * full * (3.0 - 2.0 * full))
	if t > marks[0] and t < c["drawn"] + 0.02:
		s["spores"].append([tip, 0.085, CREAM if t < 2.5 else LOGO.GOLD])
		for j in 7:   # a little of it comes off behind the tip
			var h := _chance(j, int(t * 30.0))
			s["spores"].append([tip + Vector2(h - 0.5, _chance(j + 9, int(t * 30.0)) - 0.5) * 0.34, 0.016, CREAM])
	if t >= c["lands"]:
		s["gild"] = 1.0
	elif t > c["drawn"] - 0.06:
		s["crown"] = [0.0, 0.0, _in(c["drawn"] - 0.06, c["lands"], t)]
	var look := ((tip - Vector2(0, 2.0)) * 0.7).limit_length(1.0).lerp(Vector2.ZERO, _in(c["lands"] + 0.15, c["lands"] + 0.25, t))
	var lid := _blink(t, c["lands"] + 0.05)
	s["eyes"] = _eyes(look, _in(0.25, 0.37, t) * (1.0 - _in(c["ready"] - 0.12, c["ready"], t)), lid, lid)
	_landed(s, t - c["lands"], 0.7)

# ---------------- The ways into the cavern ----------------
static func _flat(ci: RID, pts: PackedVector2Array, col: Color) -> void:
	RenderingServer.canvas_item_add_polygon(ci, pts, PackedColorArray([col]))

## Draws what is left of the flat ground. k: 0 all of it .. 1 none
static func ground(ci: RID, size: Vector2, door: String, k: float, at: Vector2, one: float) -> void:
	var far := size.length()
	var go := k * k * (1.6 - 0.6 * k)
	match door:
		"cap", "puff":
			ring(ci, size, at, maxf(0.5, far * 0.74 * go), door, k)
		"rings":   # one world inside the next
			var r := far * 0.60
			var stops := [[0.0, 0.62, BACK], [0.10, 0.72, RED.darkened(0.30)], [0.20, 0.82, RED.darkened(0.66)], [0.28, 0.90, RED.darkened(0.30)], [0.36, 1.0, BACK]]   # (none as bright as the word and the cap in front)   # [when it opens, when it is off the screen, what is outside it]
			for i in range(stops.size() - 1, 0, -1):
				var inner := clampf((k - stops[i][0]) / (stops[i][1] - stops[i][0]), 0.0, 1.0)
				var outer := clampf((k - stops[i - 1][0]) / (stops[i - 1][1] - stops[i - 1][0]), 0.0, 1.0)
				_band(ci, at, r * inner * inner, r * outer * outer if outer < 1.0 else far * 1.6, stops[i][2] if i < stops.size() - 1 else RED.darkened(0.66))
			var first := clampf(k / 0.62, 0.0, 1.0)
			if first < 1.0:
				_band(ci, at, r * first * first, far * 1.6, BACK)
		"cut":
			var d := Vector2(cos(BLADE), -sin(BLADE))
			var n := d.orthogonal()
			for side in [1.0, -1.0]:
				var edge: Vector2 = at + n * side * far * 0.72 * go + d * side * far * 0.25 * go
				var w := 9.0 * minf(1.0, k * 30.0)
				_flat(ci, PackedVector2Array([edge - d * far * 2.0, edge + d * far * 2.0, edge + d * far * 2.0 + n * side * far * 2.0, edge - d * far * 2.0 + n * side * far * 2.0]), BACK)
				_flat(ci, PackedVector2Array([edge - d * far * 2.0, edge + d * far * 2.0, edge + d * far * 2.0 + n * side * w, edge - d * far * 2.0 + n * side * w]), RED if k > 0.10 else Color.WHITE)
		"jaws":
			var items := []
			var wide := size.x / one * 0.5 + 1.0
			var bite := k if k > 0.16 else 0.02 * sin(k / 0.16 * PI)
			jaws(items, (size.y / one + 2.4) * clampf((bite - 0.16) / 0.84, 0.0, 1.0) ** 1.6, 0.0, wide, 1.0)
			var xf := Transform2D(Vector2(one, 0), Vector2(0, -one), at)
			var a := smoothstep(0.0, 0.10, k)
			if a < 1.0:
				_flat(ci, PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)]), BACK)
			for it in items:   # (its teeth a shade darker than the word in front of them)
				_flat(ci, xf * (it[0] as PackedVector2Array), Color((it[1] as Color).darkened(0.42) if it[1] == CREAM else it[1], a))
		"lids":
			var w := size.x * lerpf(0.10, 1.7, smoothstep(0.0, 0.7, k))
			var h := size.y * (0.03 * smoothstep(0.0, 0.15, k) + 1.35 * go)
			var n := 72
			for side in [-1.0, 1.0]:
				for lay in [[0.0, RED], [0.085 * one, BACK]]:
					var pts := PackedVector2Array()
					var ids := PackedInt32Array()
					for i in n + 1:
						var x := size.x * i / float(n)
						var u := (x - at.x) / w
						var open := maxf(0.0, 1.0 - u * u) * h
						var y: float = at.y + side * (open + lay[0] * minf(1.0, open / 14.0))
						pts.append(Vector2(x, y))
						pts.append(Vector2(x, at.y + side * far * 2.0))
						if i < n:
							ids.append_array([i * 2, i * 2 + 1, i * 2 + 3, i * 2, i * 2 + 3, i * 2 + 2])
					RenderingServer.canvas_item_add_triangle_array(ci, ids, pts, PackedColorArray([lay[1]]))
		"tiles":
			var side := size.y / 9.0
			var nx := ceili(size.x / side * 0.5) + 1
			for gy in range(-5, 6):
				for gx in range(-nx, nx + 1):
					var mid := size * 0.5 + Vector2(gx, gy) * side
					var late := 0.55 * mid.distance_to(at) / (far * 0.6) + 0.10 * _chance(gx + 40, gy + 40)
					var u := clampf((k - late) / 0.30, 0.0, 1.0)
					if u >= 1.0:
						continue
					var turn := Transform2D(u * 1.2, mid)
					for lay in [[1.0 - u * u, RED], [1.0 - u, BACK]]:
						if u > 0.0 or lay[1] == BACK:
							var r: float = side * 0.5 * lay[0] + (0.6 if u == 0.0 else 0.0)
							_flat(ci, turn * PackedVector2Array([Vector2(-r, -r), Vector2(r, -r), Vector2(r, r), Vector2(-r, r)]), lay[1])
		"curtain":
			var x := lerpf(-60.0, size.x + 90.0, k * k * (3.0 - 2.0 * k))
			var n := 40
			for lay in [[0.0, RED], [16.0, BACK]]:
				var pts := PackedVector2Array()
				var ids := PackedInt32Array()
				for i in n + 1:
					var v := i / float(n)
					var edge: float = x + lay[0] - 90.0 * minf(1.0, k * 6.0) * sin(v * PI * 0.62) * (1.0 - v * 0.5) + 10.0 * sin(v * 14.0 - k * 22.0)
					pts.append(Vector2(edge, size.y * v))
					pts.append(Vector2(size.x + 400.0, size.y * v))
					if i < n:
						ids.append_array([i * 2, i * 2 + 1, i * 2 + 3, i * 2, i * 2 + 3, i * 2 + 2])
				RenderingServer.canvas_item_add_triangle_array(ci, ids, pts, PackedColorArray([lay[1]]))
			# off they go with it
			var items := []
			var xf := LOGO.place(size * 0.5, one)
			var away: float = (x + 60.0) / one
			for i in 8:
				var from: float = x_of(i) if i < 7 else 1.37
				var run: float = maxf(from, -size.x / one * 0.5 + away + 0.45 * (i % 3) - 0.3) if i < 7 else from + 0.0
				if i == 7:
					run = maxf(from, -size.x / one * 0.5 + away - 0.9)
				var moving := run > from + 0.01
				little(items, Vector2(run, FLOOR if i < 7 else FLOOR - 0.34), 0.95 if i < 7 else 0.72, k * 46.0 + i if moving else 0.0, 1.0 if moving or i < 4 or i == 7 else -1.0, 0.45 if moving else 0.0)
			for it in items:
				_flat(ci, xf * (it[0] as PackedVector2Array), it[1])
		"net":   # the dark between the roots thins out, then they let go
			_net()
			var xf := LOGO.place(size * 0.5, one)
			for c in _cells:
				var late: float = 0.34 * clampf((c[1] as Vector2).distance_to(Vector2(0, 1.6)) / 8.0, 0.0, 1.0) + 0.07 * _chance(int(c[1].x * 7.0), int(c[1].y * 5.0))
				var thin := smoothstep(late, late + 0.38, k)
				if thin < 1.0:
					_flat(ci, xf * (c[0] as PackedVector2Array), Color(BACK, 1.0 - thin))
			var items := []
			net(items, 99.0, k * 20.0, 0.55 * (1.0 - smoothstep(0.5, 1.0, k)), 17.0 * pow(smoothstep(0.30, 1.0, k), 1.5))
			LOGO._items(ci, xf, items)
		"sheet":   # roots have it by the hem: one small tug, then down it comes
			var give := 0.05 * sin(clampf(k / 0.20, 0.0, 1.0) * PI) if k < 0.20 else 0.0
			var drop := pow(clampf((k - 0.16) / 0.84, 0.0, 1.0), 2.1)
			var hang := minf(1.0, k * 7.0) * (0.05 + 0.13 * drop) * size.y
			var y := lerpf(-0.035, 1.22, drop + give) * size.y
			var grips := 6
			var n := 96
			for lay in [[0.0, RED], [0.085 * one, BACK]]:
				var pts := PackedVector2Array()
				var ids := PackedInt32Array()
				for i in n + 1:
					var u := i / float(n)
					var g := u * grips
					var up := absf(sin(g * PI))   # (between two hands the cloth stays behind)
					var late := 0.5 + 0.5 * sin(floorf(g) * 2.3)
					pts.append(Vector2(u * size.x, y + lay[0] - hang * pow(up, 0.8) * (0.7 + 0.5 * late)))
					pts.append(Vector2(u * size.x, size.y * 1.6 + y))
					if i < n:
						ids.append_array([i * 2, i * 2 + 1, i * 2 + 3, i * 2, i * 2 + 3, i * 2 + 2])
				RenderingServer.canvas_item_add_triangle_array(ci, ids, pts, PackedColorArray([lay[1]]))
			for i in grips + 1:   # the roots that have hold of it: up out of the dark, and over the hem
				var x := size.x * i / float(grips)
				var bend := 0.13 * one * (1.0 if i % 2 else -1.0)
				var line := PackedVector2Array()
				for j in 17:
					var u := j / 16.0
					line.append(Vector2(x + bend * sin(u * PI * 1.25), y + lerpf(0.95, -0.10, sin(u * PI * 0.56)) * one * smoothstep(0.0, 0.10, k + 0.02) + (1.0 - smoothstep(0.0, 0.10, k)) * 0.3 * one))
				LOGO._strip(ci, line, BACK, ROOT, 0.03 * one, 0.085 * one)
				_flat(ci, Transform2D(0.0, line[-1]) * LOGO._oval([0.0, 0.0, 0.0425 * one, 0.0425 * one]), ROOT)
		"loop":   # the same root goes once round it, and the ring opens
			var turn := smoothstep(0.0, 0.34, k)
			var grow := clampf((k - 0.34) / 0.66, 0.0, 1.0)
			var r := size.y * 0.405 * (1.0 - 0.05 * sin(clampf((k - 0.27) / 0.16, 0.0, 1.0) * PI)) + far * 0.60 * grow * grow * (1.5 - 0.5 * grow)
			var mid := size * 0.5
			var clear := smoothstep(0.22, 0.50, k)
			var ring_ := PackedVector2Array()
			for i in 121:
				var a := -PI * 0.5 + i * TAU / 120.0
				ring_.append(mid + Vector2(cos(a), sin(a)) * r * (1.0 + 0.012 * sin(a * 3.0 + 0.6) + 0.006 * sin(a * 5.0 - 1.0)))
			if clear < 1.0:
				_flat(ci, ring_.slice(0, 120), Color(BACK, 1.0 - clear))
			var pts := PackedVector2Array()
			var ids := PackedInt32Array()
			for i in 121:
				pts.append(ring_[i])
				pts.append(mid + (ring_[i] - mid).normalized() * far * 2.0)
				if i < 120:
					ids.append_array([i * 2, i * 2 + 1, i * 2 + 3, i * 2, i * 2 + 3, i * 2 + 2])
			RenderingServer.canvas_item_add_triangle_array(ci, ids, pts, PackedColorArray([BACK]))
			if turn > 0.01:
				var drawn := ring_.slice(0, maxi(2, ceili(turn * 120.0) + 1))
				RenderingServer.canvas_item_add_polyline(ci, drawn, PackedColorArray([CREAM]), 0.062 * one * (1.0 + 0.8 * grow), true)
				if turn < 1.0:
					_flat(ci, Transform2D(0.0, drawn[-1]) * LOGO._oval([0.0, 0.0, 0.085 * one, 0.085 * one]), CREAM)

static func _band(ci: RID, at: Vector2, from: float, to: float, col: Color) -> void:
	if to <= from + 0.5:
		return
	var n := 120
	var pts := PackedVector2Array()
	var ids := PackedInt32Array()
	for i in n + 1:
		var d := Vector2(cos(i * TAU / n), sin(i * TAU / n))
		pts.append(at + d * from)
		pts.append(at + d * to)
		if i < n:
			ids.append_array([i * 2, i * 2 + 1, i * 2 + 3, i * 2, i * 2 + 3, i * 2 + 2])
	RenderingServer.canvas_item_add_triangle_array(ci, ids, pts, PackedColorArray([col]))

const FRILLS := 22
static func ring(ci: RID, size: Vector2, at: Vector2, hole: float, door: String, k: float) -> void:
	var n := FRILLS * 10
	var far := size.length() * 1.3 + hole * 1.3
	for lay in [[hole, hole * 1.05 + 14.0, RED if door == "cap" else CREAM], [hole * 1.05 + 13.0, far, BACK]]:
		var pts := PackedVector2Array()
		var ids := PackedInt32Array()
		for i in n + 1:
			var a := i * TAU / n
			var wave := 1.0 + 0.045 * absf(sin(a * FRILLS * 0.5 + hole * 0.0016))   # (a cap's scalloped edge, turning a little)
			if door == "puff":   # (a cloud's)
				wave = 0.92 + 0.12 * absf(sin(a * 4.0 + k * 1.5)) + 0.07 * absf(sin(a * 6.5 - k * 2.0 + 1.0))
			var d := Vector2(cos(a), sin(a))
			pts.append(at + d * float(lay[0]) * wave)
			pts.append(at + d * float(lay[1]) * (wave if lay[1] != far else 1.0))
			if i < n:
				ids.append_array([i * 2, i * 2 + 1, i * 2 + 3, i * 2, i * 2 + 3, i * 2 + 2])
		RenderingServer.canvas_item_add_triangle_array(ci, ids, pts, PackedColorArray([lay[2]]))
