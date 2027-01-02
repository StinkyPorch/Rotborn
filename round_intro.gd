extends Control
## Between rounds and at their start (2026-12-23): neon mushrooms. Opened by round_warn.gd.
##   "clear"  a round was cleared: its number on a big cap, a glowing sign for everything the next
##            round brings (green + BONUS, red skull DANGER, violet eye CURSE), and its boss or mini boss, alive
##   "start"  the round begins: its number on a small cap at the top, then the signs with their countdowns
## The mushrooms are built once each and only moved after that; it draws at most DRAW_HZ times a second.

const CLEAR_SECS := 9.5      # how long it stays with something to read...
const CLEAR_MORE := 0.7      # ...longer for each sign after the third
const CLEAR_BARE := 4.5      # ...and with nothing to read
const CAP_SECS := 2.6        # "start": the small cap
const DRAW_HZ := 60.0
const LOOK := {
	"good": {"col": Color(0.30, 0.86, 0.42), "cap": Color(0.16, 0.66, 0.36), "ink": Color(0.76, 1.0, 0.78), "back": Color(0.02, 0.085, 0.045), "tag": "BONUS"},
	"bad": {"col": Color(1.0, 0.33, 0.27), "cap": Color(0.80, 0.13, 0.12), "ink": Color(1.0, 0.75, 0.70), "back": Color(0.10, 0.022, 0.022), "tag": "DANGER"},
	"curse": {"col": Color(0.74, 0.42, 1.0), "cap": Color(0.46, 0.2, 0.74), "ink": Color(0.91, 0.80, 1.0), "back": Color(0.065, 0.025, 0.10), "tag": "CURSE"},
}
const CAP := Color(0.62, 0.12, 0.70)
const GLOW := Color(1.0, 0.45, 1.0)
const CYAN := Color(0.30, 0.95, 0.95)
const CREAM := Color(1.0, 0.965, 0.86)
const SOFT := Color(0.90, 0.91, 0.86)
const DARK := Color(0.04, 0.03, 0.02)
const PANEL := Color(0.03, 0.02, 0.06)

# The bosses on their toadstool: kind of body, height (m), how big and how high up it is shown,
# and for mini_moves.gd dress() where its middle is and how wide it is
const FOES := {
	"boss": {"kind": "boss", "tall": 6.5}, "boss2": {"kind": "boss2", "tall": 5.6},
	"boss3": {"kind": "boss3", "tall": 5.2}, "king": {"kind": "king", "tall": 7.4},
	"alpha": {"kind": "hound", "tall": 1.75, "size": 1.1, "mid": 0.6, "wide": 0.9},
	"brute": {"kind": "grunt", "tall": 1.95}, "thorn": {"kind": "grunt", "tall": 2.2},
	"matron": {"kind": "spitter", "tall": 1.5, "size": 0.85},
	"bile": {"kind": "bloater", "tall": 1.8, "size": 0.95, "mid": 0.9, "wide": 1.3},
	"maw": {"kind": "burrower", "tall": 1.5, "size": 0.72, "mid": 0.8, "wide": 1.15},
	"prophet": {"kind": "shaman", "tall": 2.0, "size": 0.95},
	"moth": {"kind": "bug", "tall": 1.2, "size": 0.62, "lift": 75.0, "mid": 0.0, "wide": 0.85},
}

var mode := "clear"
var title := ""
var sub := ""
var mods: Array = []        # [{id, name, line, how, from (when it comes in), left, secs (countdown)}]
var foe := {}               # {id, count} or empty
var secs := CLEAR_SECS
var t := 0.0
var cap := true             # "start": with the small cap (a round begins), or only signs (something new mid-round)
var top := 0.0              # "start": the signs begin below this (the team's bars), in this control's pixels
var hold: Callable          # while this says true the time to read stands still (cards are open on top)
var party: Control          # the team's bars: they make room while the big cap is there

var _ink: Control
var _ink_mat: ShaderMaterial
var _view: ModelPreview
var _body: Node3D
var _dressed: Stand
var _roared := false
var _next_draw := 0.0
var _letters: Array = []    # [char, transform, place, alpha]

static var _font: Font
static func font() -> Font:
	if _font == null:
		var v := FontVariation.new()
		v.base_font = load("res://fonts/TitanOne-Regular.ttf")
		v.fallbacks = [ThemeDB.fallback_font]   # (names in other alphabets)
		_font = v
	return _font

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ink = Control.new()
	_ink.mouse_filter = MOUSE_FILTER_IGNORE
	_ink_mat = ShaderMaterial.new()
	_ink_mat.shader = load("res://shaders/sign_text.gdshader")
	_ink.material = _ink_mat
	add_child(_ink)
	_ink.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ink.draw.connect(_draw_ink)
	for i in mods.size():
		if not mods[i].has("from"):
			mods[i]["from"] = 0.5 + 0.17 * i
	if mode == "clear":
		if mods.is_empty() and foe.is_empty():
			secs = CLEAR_BARE
		else:
			secs = CLEAR_SECS + CLEAR_MORE * maxi(0, mods.size() - 3)
		if not foe.is_empty():
			_make_foe()
	_step(0.0)

func _exit_tree() -> void:
	if is_instance_valid(party) and mode == "clear":
		party.modulate.a = 1.0

## Goes now (the round begins)
func leave() -> void:
	secs = minf(secs, t + 0.32)

func leaving() -> bool:
	return t > secs - 0.32

func _process(delta: float) -> void:
	t += delta
	if hold.is_valid() and t > 1.8 and not leaving() and hold.call():
		secs += delta
	if t >= secs:
		queue_free()
		return
	_step(delta)

func _step(delta: float) -> void:
	if is_instance_valid(party) and mode == "clear":
		party.modulate.a = 1.0 - _in(0.0, 0.3) * (1.0 - _out())
	if _view != null:
		_live(delta)
	if t >= _next_draw or t < _next_draw - 1.0:
		_next_draw = t + 1.0 / DRAW_HZ - 0.001
		queue_redraw()
		_ink.queue_redraw()

func _in(from: float, dur: float) -> float:   # fast, then settling
	return 1.0 - pow(1.0 - clampf((t - from) / dur, 0.0, 1.0), 4.0)
func _pop(from: float, dur: float) -> float:   # goes past 1 and springs back
	var x := clampf((t - from) / dur, 0.0, 1.0) - 1.0
	return 1.0 + 2.7 * x * x * x + 1.7 * x * x
func _out() -> float:
	return pow(clampf((t - (secs - 0.32)) / 0.32, 0.0, 1.0), 2.5)

func _draw() -> void:
	_letters.clear()
	if mode == "clear":
		_draw_clear(size.x, size.y, size.y / 720.0)
	else:
		_draw_start(size.x, size.y, size.y / 720.0)
	draw_set_transform_matrix(Transform2D.IDENTITY)

# ---------------- A round was cleared ----------------
const SMALL := 0.70   # (2026-12-26: all of it, so the caverns stay in view)
func _draw_clear(w: float, h: float, full: float) -> void:
	var u := full * SMALL
	var o := _out()
	_flash(0.0, CAP.lightened(0.75), 0.4, 0.2)
	var y0 := (106 + 150 * SMALL) * full   # (under your coins, kills and the clock)
	_cap_with_title(Vector2(258 * u, y0), u, o)
	var n := mods.size()
	if n > 0:
		_txt("NEXT ROUND", Vector2(24 * u, y0 + 46 * u), 20 * u, CYAN, _in(0.45, 0.25) * (1.0 - o), -1, 6)
	var big := maxf(1.0, get_global_transform().get_scale().x)   # (a big HUD: its bar and minimap need more room)
	var row := minf(97.2 * u, ((292.0 if n < 4 else 330.0) / SMALL - (big - 1.0) * 110.0) * u / maxi(n, 1))   # (more than three: smaller, so they stay clear of the health bar)
	var s := u * row / (97.2 * u)
	for i in n:
		_sign(mods[i], i, y0 + 64 * u + row * (i + 0.5), s, o)
	_seat(Vector2(w - (205 + (big - 1.0) * 330.0) * u, h * (0.60 - 0.08 * (big - 1.0))), 265 * u, 0.95, o, u, 350 * u)
	_spores(Vector2(258 * u, y0 - 40 * u), 0.05, 40, w * 0.16, CAP.lightened(0.35))

## The cap with its glow, the number and what's under it. s: size (1 = 720 lines high)
func _cap_with_title(at: Vector2, s: float, o: float) -> void:
	var k := _pop(0.0, 0.36) * (1.0 - o)
	var c := at + Vector2(0, sin(t * 2.2) * 2.5 * s)
	for i in 8:
		draw_circle(at - Vector2(0, 55 * s), (300 - i * 26) * s * k, Color(0.9, 0.25, 1.0, 0.030 + 0.010 * sin(t * 3.0)))
	_shroom(c, Vector2(238, 148), CAP, s * k, 0.0, 9, 0.012 * sin(t * 1.7), 2)
	if k > 0.1:
		var arc: PackedVector2Array = _rim(Vector2(238, 148))
		draw_set_transform(c, 0.012 * sin(t * 1.7), Vector2.ONE * s * k)
		for z: Array in [[14.0, 0.10], [8.0, 0.22], [3.0, 0.95]]:
			draw_polyline(arc, Color(GLOW, z[1] * (1.0 - o)), z[0], true)
		draw_set_transform_matrix(Transform2D.IDENTITY)
	var y := c.y - 69.0 * s
	var px := 70.0 * s
	px = minf(px, px * 385.0 * s / maxf(1.0, font().get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, int(px)).x + title.length() * 2.0))
	_ink_mat.set_shader_parameter("span", Vector2(y - px * 0.4, y + px * 0.4) / size.y)
	_word(title, Vector2(c.x, y), px * maxf(0.01, 1.0 - o), 0.12, 1.0 - o)
	_txt(sub, c + Vector2(0, -17 * s), _fit(sub, 24 * s, 350 * s), CREAM, _in(0.5, 0.2) * (1.0 - o), 0, 6)

# ---------------- A round begins ----------------
func _draw_start(w: float, h: float, full: float) -> void:
	var u := full * 0.66   # (2026-12-30: was 0.8. The break has shown them big)
	var o := _out()
	if cap and t < CAP_SECS:
		var was := secs   # (the cap goes before the signs do)
		secs = minf(secs, CAP_SECS)
		_cap_with_title(Vector2(w * 0.5, h * 0.315), u * 0.66, _out())
		secs = was
	var n := mods.size()
	if n == 0:
		return
	var y0 := maxf(h * 0.17, top)
	var row := minf(80.0 * u, (h * 0.80 - y0) / n)
	for i in n:
		_sign(mods[i], i, y0 + row * (i + 0.5), row / 97.2, o)

## One more sign, now
func add(m: Dictionary) -> void:
	m["from"] = maxf(t, 0.15) + 0.12 * mods.filter(func(q): return float(q["from"]) > t).size()
	mods.append(m)

# ---------------- A sign: its mushroom, name, BONUS / DANGER / CURSE, what it does ----------------
func _sign(m: Dictionary, i: int, y: float, u: float, o: float) -> void:
	var how: String = m["how"]
	var L: Dictionary = LOOK[how]
	var from: float = m["from"]
	var k := _pop(from, 0.36) * (1.0 - o)
	var a := _in(from + 0.10, 0.28) * (1.0 - o)
	var word := _in(from + 0.24, 0.2) * clampf(1.0 - o * 2.5, 0.0, 1.0)   # (gone before its box closes)
	var col: Color = L["col"]
	var tall := 82.0 * u
	var x0 := 60.0 * u
	var nm: String = m["name"]
	var npx := _fit(nm, 24.0 * u, 250 * u)
	var lpx := _fit(m["line"], 17.5 * u, 330 * u)
	var timed := m.has("secs")
	var nw := _wide(nm, npx)
	var need := maxf(maxf(nw, _wide(m["line"], lpx)) + 80.0 * u + (52.0 * u if timed else 0.0), 230.0 * u)   # (no DANGER tag: its colour and its badge say so)
	var x1 := x0 + need * a
	if a > 0.05 and x1 - x0 > 60.0 * u:
		var box := Rect2(x0, y - tall * 0.5, x1 - x0, tall)
		var loop := _loop(box, 18.0 * u)
		draw_colored_polygon(loop.slice(0, loop.size() - 1), Color(PANEL, 0.90 * a))
		var puls := 0.85 + 0.15 * sin(t * 4.0 + i)
		for z: Array in [[16.0, 0.09], [9.0, 0.20], [3.0, 1.0]]:
			draw_polyline(loop, Color(col, z[1] * a * puls), z[0] * u, true)
		_spark(loop, i, u, a)
	var tx := x0 + 56.0 * u
	_txt(nm, Vector2(tx, y - (15.0 if m["line"] != "" else 2.0) * u), npx, L["ink"], word, -1, 3)   # (no line: the break has said what it does)
	_txt(m["line"], Vector2(tx, y + 16.0 * u), lpx, SOFT, word, -1, 3)
	if timed:   # its countdown, and a line running out along the foot
		var left: float = m["left"]
		var cx := x0 + need - 36.0 * u
		if left > 0.0:
			var beat := 1.0 + (0.22 * pow(fposmod(left, 1.0), 3.0) if left <= 3.0 else 0.0)
			_txt(str(ceili(left)), Vector2(cx, y), 32.0 * u * beat, Color.WHITE, word, 0, 5)
			var f := clampf(left / maxf(0.1, m["secs"]), 0.0, 1.0)
			draw_line(Vector2(tx, y + tall * 0.5 - 9.0 * u), Vector2(lerpf(tx, cx - 26.0 * u, f), y + tall * 0.5 - 9.0 * u), Color(col, word), 3.0 * u, true)
		else:
			_txt("NOW", Vector2(cx, y), 18.0 * u, Color.WHITE, word * (0.7 + 0.3 * sin(t * 12.0)), 0, 5)
	# its mushroom, alive: the good ones bounce, the others shiver
	var good := how == "good"
	var at := Vector2(34.0 * u, y + 20.0 * u)
	at += Vector2(0, -absf(sin(t * 3.0 + i)) * 4.0 * u) if good else Vector2(sin(t * 23.0) * 1.1 * u * float(fposmod(t + i * 0.4, 1.5) < 0.3), 0)
	_shroom(at, Vector2(62, 54), L["cap"], u * k, 70.0, 5, 0.5, 10 + i % 4, 0.24)
	_badge(at + Vector2(13.0, -24.0) * u, 19.5 * u * (1.0 + 0.06 * sin(t * 5.0 + i)), how, k)
	if t > from:
		for j in 5:   # bright motes rise from the good ones, the bad ones drip
			var f := fposmod(t * 0.55 + j * 0.23, 1.0)
			if good:
				draw_circle(Vector2((20.0 + j * 17.0) * u, y - (30.0 + 40.0 * f) * u), 2.8 * u * (1.0 - f), Color(L["ink"], (1.0 - f) * a))
			elif j < 3:
				draw_circle(Vector2((26.0 + j * 22.0) * u, y + (36.0 + 30.0 * f * f) * u), 3.0 * u * (1.0 - f * 0.6), Color(col, (1.0 - f) * a))

## A spark with a tail, running round the sign's edge
func _spark(loop: PackedVector2Array, i: int, u: float, a: float) -> void:
	var total := 0.0
	var ends := PackedFloat32Array()
	for j in loop.size() - 1:
		total += loop[j].distance_to(loop[j + 1])
		ends.append(total)
	for z in 6:
		var d := fposmod(t * 330.0 * u - z * 8.0 * u + i * 130.0 * u, total)
		var j := mini(ends.bsearch(d), ends.size() - 1)
		var seg := loop[j].distance_to(loop[j + 1])
		draw_circle(loop[j + 1].lerp(loop[j], (ends[j] - d) / maxf(seg, 0.01)), (4.5 - z * 0.6) * u, Color(1, 1, 1, (1.0 - z / 6.0) * a))

func _loop(r: Rect2, rad: float) -> PackedVector2Array:
	var p := PackedVector2Array()
	for q: Array in [[r.position + Vector2(rad, rad), PI], [Vector2(r.end.x - rad, r.position.y + rad), PI * 1.5], [r.end - Vector2(rad, rad), 0.0], [Vector2(r.position.x + rad, r.end.y - rad), PI * 0.5]]:
		for i in 7:
			p.append(q[0] + Vector2.from_angle(q[1] + PI * 0.5 * i / 6.0) * rad)
	p.append(p[0])
	return p

func _badge(at: Vector2, r: float, how: String, k: float) -> void:
	if k > 0.03:
		badge(self, at, r * k, how)

## The round badge: plus, skull or eye (also in round_warn.gd's list)
static func badge(on: CanvasItem, at: Vector2, r: float, how: String) -> void:
	var L: Dictionary = LOOK[how]
	var dark: Color = L["back"]
	var c: Color = (L["ink"] as Color).lightened(0.1)
	on.draw_circle(at + Vector2(0, r * 0.1), r * 1.12, Color(0, 0, 0, 0.4), true, -1.0, true)
	on.draw_circle(at, r * 1.08, CREAM, true, -1.0, true)
	on.draw_circle(at, r * 0.92, dark.lerp(L["cap"], 0.25), true, -1.0, true)
	match how:
		"good":
			on.draw_rect(Rect2(at - Vector2(r * 0.16, r * 0.56), Vector2(r * 0.32, r * 1.12)), c)
			on.draw_rect(Rect2(at - Vector2(r * 0.56, r * 0.16), Vector2(r * 1.12, r * 0.32)), c)
		"bad":
			on.draw_circle(at + Vector2(0, -r * 0.12), r * 0.52, c, true, -1.0, true)
			on.draw_rect(Rect2(at + Vector2(-r * 0.28, r * 0.18), Vector2(r * 0.56, r * 0.4)), c)
			for s in [-1.0, 1.0]:
				on.draw_circle(at + Vector2(s * r * 0.21, -r * 0.08), r * 0.15, dark)
				on.draw_line(at + Vector2(s * r * 0.11, r * 0.36), at + Vector2(s * r * 0.11, r * 0.58), dark, maxf(1.0, r * 0.07))
		_:
			var eye := PackedVector2Array()
			for i in 24:
				var a := TAU * i / 24.0
				eye.append(at + Vector2(cos(a) * r * 0.62, sin(a) * r * 0.36 * (1.0 - 0.35 * absf(cos(a)))))
			on.draw_colored_polygon(eye, c)
			on.draw_circle(at, r * 0.2, dark)

# ---------------- The boss on its toadstool ----------------
class Stand extends Node3D:   # what mini_moves.gd dress() needs to know of an enemy
	var variant := ""
	var visual: Node3D
	var center_y := 1.0
	var hit_r := 1.0
	var base_scale := Vector3.ONE

func _make_foe() -> void:
	var id: String = foe["id"]
	var F: Dictionary = FOES.get(id, {})
	if F.is_empty():
		foe = {}
		return
	var big: bool = Enemy.BOSSES.has(id)
	var M: Dictionary = Enemy.Moves.MINIS.get(id, {})
	foe["name"] = M["name"] if not big else Enemy.boss_name(id)
	foe["col"] = Enemy.BOSSES[id]["col"] if big else (M["color"] as Color).lightened(0.12)
	var count: int = foe.get("count", 1)
	foe["tag"] = "BOSS" if big else ("MINI BOSS" if count < 2 else "%d MINI BOSSES" % count)
	_body = EnemySkins.build(F["kind"]) if big else EnemySkins.take(id if EnemySkins.OPTIONS.has(id) else F["kind"])
	if _body == null:   # (its model is missing: the sign alone)
		return
	_dressed = Stand.new()
	_dressed.variant = id
	_dressed.center_y = F.get("mid", 1.0)
	_dressed.hit_r = F.get("wide", 1.0)
	_dressed.visual = Node3D.new()
	_dressed.add_child(_dressed.visual)
	_dressed.visual.add_child(_body)
	Enemy.Moves.dress(_dressed)
	for p in _dressed.visual.get_children():   # (its glowing parts burn white in this small light)
		if p is MeshInstance3D and p.get_active_material(0) is BaseMaterial3D and p.get_active_material(0).emission_enabled:
			var m: BaseMaterial3D = p.get_active_material(0).duplicate()
			m.emission_energy_multiplier = 0.45
			p.material_override = m
	for tag in _dressed.find_children("*", "Label3D", true, false):   # (its name is on the sign)
		tag.free()
	_view = ModelPreview.new()
	_view.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_view)
	move_child(_view, 0)
	_view.floor_disc.hide()
	_view.floor_ring.hide()
	_view.spin = false
	_view.demo = false
	for we in _view.viewport.get_children():   # (glowing parts keep their colour)
		if we is WorldEnvironment:
			we.environment.glow_enabled = false
	_view.show_node(_dressed, F["tall"])
	_view.visible = false
	var rig = (_body.get_meta("hero") if _body.has_meta("hero") else null)
	if rig != null:
		rig.set_state("idle")
	var ap = (_body.get_meta("anim") if _body.has_meta("anim") else null)
	if ap != null and str(_body.get_meta("idle", "")) != "":
		ap.play(_body.get_meta("idle"))

## The ones without clips are moved here, as enemy.gd _animate does
func _live(_delta: float) -> void:
	var v := _dressed.visual
	match FOES[foe["id"]]["kind"]:
		"bug":
			for w in v.find_children("wing_*", "", true, false):
				w.rotation.z = (1.0 if w.name.begins_with("wing_l") else -1.0) * sin(t * 26.0 + (0.6 if w.name.ends_with("1") else 0.0)) * 0.7
		"burrower":
			v.position.y = absf(sin(t * 2.2)) * 0.10
			v.rotation = Vector3(sin(t * 2.2) * 0.09, sin(t * 1.1) * 0.10, 0)
		"shaman":
			v.position.y = absf(sin(t * 1.8)) * 0.07
			v.rotation.z = sin(t * 1.8) * 0.07
	if t > 1.8 and not _roared:
		_roared = true
		var rig = (_body.get_meta("hero") if _body.has_meta("hero") else null)
		if rig != null and rig.has_method("attack"):
			rig.attack(1.1)

func _seat(at: Vector2, tall: float, from: float, o: float, u: float, wide: float) -> void:
	if foe.is_empty():
		return
	var F: Dictionary = FOES[foe["id"]]
	var fc: Color = foe["col"]
	var k := _pop(from, 0.38) * (1.0 - o)
	var g := _in(from + 0.1, 0.5) * (1.0 - o)
	var mid := at - Vector2(0, tall * 0.55)
	if g > 0.01:
		for i in 14:   # slow rays behind it
			var q := TAU * i / 14.0 + t * 0.3
			draw_polygon(PackedVector2Array([mid, mid + Vector2.from_angle(q) * tall * 0.95 * g, mid + Vector2.from_angle(q + 0.2) * tall * 0.95 * g]), PackedColorArray([Color(fc, 0.34 * g), Color(fc, 0.0), Color(fc, 0.0)]))
	_shroom(at, Vector2(164, 56), fc.darkened(0.25), u * k, 90.0, 9, 0.0, 6)
	if _view != null:
		var a := clampf(_in(from + 0.1, 0.2) * (1.0 - o * 1.6), 0.0, 1.0)
		_view.visible = a > 0.01
		if _view.visible:
			var m: float = F["tall"]   # (ModelPreview.frame: how much of its view the model fills, and where its feet are)
			var show := tall * float(F.get("size", 1.0))
			var half := tan(deg_to_rad(16.0)) * (2.2 * m + 1.2)
			var box := Vector2(show * 2.4, show * 2.0 * half / m)
			var feet := at - Vector2(0, (44.0 + float(F.get("lift", 0.0)) * (1.0 + 0.10 * sin(t * 2.6))) * u)
			var big := maxf(1.0, get_global_transform().get_scale().x)   # (a big HUD must not blur it)
			_view.size = box * big
			_view.scale = Vector2.ONE / big
			_view.position = feet - Vector2(box.x * 0.5, box.y * (0.5 + 0.25 * m / half))
			_view.turntable.rotation.y = -0.5 + 0.22 * sin(t * 1.1)
			_view.modulate.a = a
	var b := _in(from + 0.4, 0.25) * (1.0 - o)
	var y := at.y + 56 * u
	if b > 0.1:
		var loop := _loop(Rect2(at.x - wide * 0.5 * b, y - 39 * u, wide * b, 78 * u), 16.0 * u)
		draw_colored_polygon(loop.slice(0, loop.size() - 1), Color(PANEL, 0.94 * b))
		for z: Array in [[14.0, 0.09], [8.0, 0.20], [3.0, 1.0]]:
			draw_polyline(loop, Color(fc, z[1] * b), z[0] * u, true)
	var tw := _wide("COMING UP", 14 * u)
	var pw := _wide(foe["tag"], 12 * u) + 14.4 * u
	var x := at.x - (tw + pw + 10 * u) * 0.5
	_txt("COMING UP", Vector2(x, y - 18 * u), 14 * u, SOFT, b, -1, 3)
	_pill(Vector2(x + tw + 10 * u, y - 18 * u), foe["tag"], 12 * u, fc, b)
	_txt(foe["name"], Vector2(at.x, y + 13 * u), _fit(foe["name"], 29 * u, wide - 28 * u), Color.WHITE, b, 0, 3)
	_flash(from + 0.06, fc.lightened(0.6), 0.2, 0.25)
	_spores(at - Vector2(0, 40 * u), from + 0.05, 40, size.x * 0.18, fc)

# ---------------- Lettering ----------------
var _widths := {}
func _wide(text: String, px: float) -> float:
	var key := [text, int(px)]
	if not _widths.has(key):
		_widths[key] = font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, int(px)).x
	return _widths[key]

func _fit(text: String, px: float, wide: float) -> float:
	var w := _wide(text, px)
	return px if w <= wide else maxf(9.0, floorf(px * wide / w))

func _txt(text: String, at: Vector2, px: float, c: Color, a: float, align := 0, edge := 3) -> void:   # align -1: from at.x on, 0: round it
	if a <= 0.01 or text == "":
		return
	var p := maxi(1, int(px))
	var q := Vector2(at.x - (_wide(text, px) * 0.5 if align == 0 else 0.0), at.y + p * 0.36)
	if edge > 0:
		draw_string_outline(font(), q, text, HORIZONTAL_ALIGNMENT_LEFT, -1, p, edge, Color(0, 0.01, 0, 0.75 * a))
	draw_string(font(), q, text, HORIZONTAL_ALIGNMENT_LEFT, -1, p, Color(c, a))

func _pill(at: Vector2, text: String, px: float, c: Color, a: float) -> void:
	if a <= 0.02:
		return
	var w := _wide(text, px) + px * 1.2
	var loop := _loop(Rect2(at.x, at.y - px * 0.8, w, px * 1.6), px * 0.79)
	draw_colored_polygon(loop.slice(0, loop.size() - 1), Color(c, a))
	draw_polyline(loop, Color(c, a), 1.0, true)
	_txt(text, Vector2(at.x + w * 0.5, at.y), px, DARK, a, 0, 0)

## The big number: every letter lands by itself. Shadow and outline here, the faces in _draw_ink.
const FS := 96
func _word(text: String, at: Vector2, px: float, from: float, a: float) -> void:
	var k := px / FS
	var gap := 3.0
	var wide := 0.0
	for c in text:
		wide += font().get_string_size(c, HORIZONTAL_ALIGNMENT_LEFT, -1, FS).x + gap
	var x := -wide * 0.5
	for i in text.length():
		var w := font().get_string_size(text[i], HORIZONTAL_ALIGNMENT_LEFT, -1, FS).x
		var land := _in(from + i * 0.035, 0.16)
		if land > 0.0 and text[i] != " ":
			var wob := Vector2(0, sin(t * 3.0 + i * 0.7) * 2.0)
			var tr := Transform2D(0.03 * (1.0 if i % 2 == 0 else -1.0), Vector2.ONE * k * lerpf(2.6, 1.0, land), -0.10, at + (Vector2(x + w * 0.5, 0) + wob) * k)
			_letters.append([text[i], tr, Vector2(-w * 0.5, FS * 0.36), a * land])
		x += w + gap
	for j in _letters:
		draw_set_transform_matrix(Transform2D(0.0, Vector2(5, 7) * k * 1.4) * j[1])
		draw_string_outline(font(), j[2], j[0], HORIZONTAL_ALIGNMENT_LEFT, -1, FS, 26, Color(0, 0.02, 0.0, 0.85 * j[3]))
	for j in _letters:
		draw_set_transform_matrix(j[1])
		draw_string_outline(font(), j[2], j[0], HORIZONTAL_ALIGNMENT_LEFT, -1, FS, 20, Color(0.03, 0.02, 0.05, j[3]))
	draw_set_transform_matrix(Transform2D.IDENTITY)

func _draw_ink() -> void:
	for j in _letters:
		_ink.draw_set_transform_matrix(j[1])
		_ink.draw_string(font(), j[2], j[0], HORIZONTAL_ALIGNMENT_LEFT, -1, FS, Color(1, 1, 1, j[3]))

func _flash(from: float, c: Color, most: float, dur: float) -> void:
	if t >= from and t < from + dur:
		draw_rect(Rect2(Vector2.ZERO, size), Color(c, Settings.flash * most * pow(1.0 - (t - from) / dur, 1.6)))

func _spores(at: Vector2, from: float, n: int, reach: float, c: Color) -> void:
	var u := t - from
	if u <= 0.0 or u > 1.9:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 38
	for i in n:
		var a := rng.randf() * TAU
		var far := reach * rng.randf_range(0.35, 1.0) * (1.0 - exp(-u * rng.randf_range(3.0, 6.0)))
		var p := at + Vector2(cos(a), sin(a) * 0.7) * far + Vector2(0, 26.0 * u * u)
		var fade := clampf(1.0 - u / rng.randf_range(0.8, 1.9), 0.0, 1.0)
		var r := rng.randf_range(2.0, 7.0) * fade
		if fade > 0.0:
			draw_circle(p, r * 2.4, Color(c, 0.14 * fade))
			draw_circle(p, r, Color(c.lightened(0.35), 0.9 * fade))

# ---------------- Mushrooms ----------------
static var _meshes := {}
static var _rims := {}

static func _rim(R: Vector2) -> PackedVector2Array:
	if not _rims.has(R):
		var p := PackedVector2Array()
		for j in 49:
			var g := PI + PI * j / 48.0
			p.append(Vector2(cos(g) * R.x, sin(g) * R.y))
		_rims[R] = p
	return _rims[R]

## at: middle of the cap's underside; R: half its width, and its height; the stalk runs down from there
func _shroom(at: Vector2, R: Vector2, c: Color, s: float, stalk: float, warts: int, tilt: float, look: int, thick := 0.17) -> void:
	if s < 0.01:
		return
	var key := [R, c, stalk, warts, look]
	if not _meshes.has(key):
		_meshes[key] = _build(R, c, stalk, warts, look, thick)
	draw_set_transform(at, tilt, Vector2(s, s))
	draw_mesh(_meshes[key], null)
	draw_polyline(_rim(R), c.darkened(0.82), 2.5, true)
	draw_line(Vector2(-R.x, 0), Vector2(R.x, 0), c.darkened(0.55), 2.5, true)
	draw_set_transform_matrix(Transform2D.IDENTITY)

class Shape extends RefCounted:   # triangles with colours, piled up into one mesh
	var pts := PackedVector3Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	func put(p: Vector2, c: Color) -> void:
		pts.append(Vector3(p.x, p.y, 0))
		cols.append(c)
	func grid(from: int, rows: int, across: int) -> void:   # (rows + 1) x (across + 1) points put before
		for r in rows:
			for i in across:
				var o := from + r * (across + 1) + i
				idx.append_array([o, o + 1, o + across + 1, o + 1, o + across + 2, o + across + 1])
	func dome(at: Transform2D, R: Vector2, c: Color, full: bool) -> void:   # lit from the upper left
		var from := pts.size()
		var na := 40 if not full else 14
		var nr := 9 if not full else 4
		var light := Vector3(-0.42, -0.62, 0.66).normalized()
		var shine := (light + Vector3(0, 0, 1)).normalized()
		for r in nr + 1:
			var v := sin(float(r) / nr * PI * 0.5)
			for i in na + 1:
				var g := (TAU if full else PI) * i / na + PI
				var n := Vector3(cos(g) * v, sin(g) * v, 0.0)
				n.z = sqrt(maxf(0.0, 1.0 - n.x * n.x - n.y * n.y))
				var k := c.darkened(0.62).lerp(c.lightened(0.10), smoothstep(0.0, 1.0, maxf(0.0, n.dot(light))))
				k = k.lerp(c.lightened(0.45), 0.22 * pow(1.0 - n.z, 3.0) * clampf(-n.y + 0.2, 0.0, 1.0))
				put(at * Vector2(n.x * R.x, n.y * R.y), k.lerp(Color(1, 1, 0.95), pow(maxf(0.0, n.dot(shine)), 26.0) * 0.4))
		grid(from, nr, na)
	func mesh() -> ArrayMesh:
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = pts
		arr[Mesh.ARRAY_COLOR] = cols
		arr[Mesh.ARRAY_INDEX] = idx
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		return m

static func _build(R: Vector2, c: Color, stalk: float, warts: int, look: int, thick: float) -> ArrayMesh:
	var S := Shape.new()
	if stalk > 1.0:
		for i in 13:
			var f := i / 12.0
			var half := R.x * thick * (1.0 - 0.28 * sin(f * PI) + 0.25 * f * f)
			for j in 5:
				var q := j / 4.0 * 2.0 - 1.0
				S.put(Vector2(q * half, f * stalk), Color(0.52, 0.45, 0.32).lerp(Color(1.0, 0.95, 0.80), clampf(0.80 - 0.45 * absf(q + 0.35), 0.0, 1.0)).darkened(0.55 * exp(-f * stalk / (R.y * 0.45))))
		S.grid(0, 12, 4)
	var from := S.pts.size()   # gills: dark in the middle, light at the lip
	for row in 2:
		for i in 33:
			var a := PI * i / 32.0
			S.put(Vector2(cos(a) * R.x * 0.985, sin(a) * R.y * 0.17 * row), Color(0.95, 0.87, 0.68).darkened(0.35 * sin(a)))
	S.grid(from, 1, 32)
	var lines := int(clampf(R.x / 8.0, 9.0, 44.0))
	for i in lines:
		var x := lerpf(-0.95, 0.95, float(i) / (lines - 1))
		var foot := Vector2(x * R.x * 0.55, R.y * 0.155 * sqrt(1.0 - x * x))
		from = S.pts.size()
		for p in [Vector2(x * R.x - 0.9, 0), Vector2(x * R.x + 0.9, 0), foot - Vector2(0.6, 0), foot + Vector2(0.6, 0)]:
			S.put(p, Color(0.42, 0.32, 0.2, 0.55))
		S.grid(from, 1, 1)
	S.dome(Transform2D.IDENTITY, R, c, false)
	var rng := RandomNumberGenerator.new()
	rng.seed = look * 77 + 5
	for i in warts:   # round the edge, so they leave the words alone
		var a := PI + PI * lerpf(0.09, 0.91, (i + 0.5) / warts) + rng.randf_range(-0.03, 0.03)
		var at := Vector2(cos(a) * R.x * 0.85, sin(a) * R.y * 0.84)
		var r := R.y * rng.randf_range(0.05, 0.095)
		S.dome(Transform2D(a + PI * 0.5, Vector2(1.15, 0.8), 0.0, at), Vector2(r, r), Color(0.93, 0.89, 0.78), true)
	return S.mesh()
