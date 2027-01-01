extends Control
## One hero on the Tab board (tab_board.gd, 2027-01-01: tighter, the user's wish). The picture, their name, three
## numbers, and every upgrade as its own little sign. All the rest is there when you point: an upgrade says what it
## does (upgrade_info.gd), the picture shows the build and its six numbers. The pause menu keeps hero_card.gd.

const UI := preload("res://mush_ui.gd")
const CARD := preload("res://hero_card.gd")
const INFO := preload("res://upgrade_info.gd")
const LOOK := preload("res://combo_look.gd")
const CHIP := 30.0
const ICONS := {"Whetstone": "damage", "Quick hands": "rate", "Swift boots": "speed", "Stout heart": "health", "Lodestone": "magnet", "Feather cloak": "jump",
	"Lucky charm": "crit", "Long reach": "area", "Leech moss": "health", "Thick hide": "jump", "Focus": "rate", "Barbed tips": "multi", "Executioner": "damage",
	"Giant slayer": "damage", "Frost rime": "frost", "Bloodrush": "rate", "Second wind": "potion", "Scavenger": "potion", "Static field": "bolt", "Hired sporeling": "star",
	"Spore nova": "area", "Death blossom": "multi", "Glass cannon": "damage", "Second heart": "health", "Overcharge": "rate", "Gilded touch": "coin",
	"Chain spark": "bolt", "Thornhide": "jump", "Berserker's rhythm": "rate", "Troll blood": "health", "Boots of the gale": "speed", "Dragon's hoard": "coin",
	"Assassin's eye": "crit", "Hydra fangs": "multi", "Heart of the mountain": "health", "Blood relic": "crit", "Pact of rage": "damage", "Pact of stone": "jump",
	"Pact of the mind": "rate", "Echo spore": "multi", "Black page": "area", "Rot dice": "star", "War drum": "area", "Cursed purse": "coin"}
static var style := 1

var p: Player
var col := UI.MOSS
var mine := false
var alone := true
var picked := false      # the keys give coins to this one
var place := 0
var grade := "B"
var titles: Array = []
var most := {}
var total := {}
var tops: Array = []
var picks: Array = []
var buttons := HBoxContainer.new()
var main: Node
var model := ""
var _view: ModelPreview
var _shown := {}
var _spots: Array = []   # [where, name, colour, times] of every upgrade shown
var _face := Rect2()     # the picture
var _tip: Control
var _tip_of: Array = []

static func measure(n: int) -> Vector2:
	match style:
		1: return Vector2(880, 92)
		2: return Vector2(252, 346) if n > 1 else Vector2(300, 318)
		3: return Vector2(330, 128 if n < 2 else 152)
		_: return Vector2(250, 428) if n > 1 else Vector2(340, 400)

func setup(hero: Player, n: int, you: bool) -> void:
	p = hero
	mine = you
	col = p.hero.get("color", UI.MOSS)
	custom_minimum_size = measure(n)
	var w := custom_minimum_size.x
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face = [Rect2(), Rect2(4, 4, 96, 84), Rect2(3, 3, w - 6, 142), Rect2(4, 4, 78, 76), Rect2(0, 0, w, 236)][style]
	_view = ModelPreview.new()
	_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_view)
	_view.position = _face.position
	_view.size = _face.size
	_view.on_toadstool(Color(0.42, 0.05, 0.07).lerp(col.darkened(0.6), 0.45))
	var near: bool = style == 1 or style == 3   # head and shoulders
	var eye := Vector3(0, 1.72, 3.4) if near else Vector3(0, 1.5, 5.4)
	_view.cam.transform = Transform3D(Basis.looking_at(Vector3(0, 1.48 if near else 1.05, 0) - eye, Vector3.UP), eye)
	_view.cam.fov = 19.0 if near else 24.0
	_view.show_hero(Heroes.look(p.hero_id), p.hero["weapon"], p.hero.get("hat", Color(0, 0, 0, 0)), p.hero.get("gear", {}), false)
	_view.turntable.rotation.y = 0.25
	var front := Control.new()
	front.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(front)
	front.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	front.draw.connect(func(): _draw_front(front))
	draw.connect(front.queue_redraw)
	_tip = Control.new()
	_tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tip.z_index = 60
	add_child(_tip)
	_tip.draw.connect(_draw_tip)
	add_child(buttons)
	buttons.add_theme_constant_override("separation", 4)
	buttons.position = [Vector2.ZERO, Vector2(282, 63), Vector2(12, 314), Vector2(6, 125), Vector2(20, 400)][style]
	buttons.size = Vector2([0.0, 222.0, w - 24, w - 12, w - 40][style], 21)

func cheer() -> void:
	_view.cheer()

func refresh() -> void:
	if is_instance_valid(p):
		_point()
		_view.modulate = Color(0.42, 0.36, 0.42) if p.is_dead else Color.WHITE
		queue_redraw()

func _num(k: String, to: float) -> float:
	var v: float = _shown.get(k, 0.0)
	v = to if absf(to - v) < 0.6 else lerpf(v, to, 0.3)
	_shown[k] = v
	return v

func _facts() -> Array:   # [name, number, colour]
	var gold := func(k: String, v: float) -> Color: return UI.GOLD if not alone and v > 0.0 and v >= most.get(k, 0.0) else UI.CREAM
	return [["DAMAGE", CARD.short(_num("dealt", p.dealt)), gold.call("dealt", p.dealt)], ["KILLS", CARD.short(_num("kills", p.kills)), gold.call("kills", float(p.kills))],
		["COINS", CARD.short(_num("coins", p.coins)), UI.GOLD]]

func _health(r: Rect2) -> void:
	var hp := clampf(p.hp / maxf(1.0, p.max_hp), 0.0, 1.0)
	UI.bar(self, r, hp, 0.0, Color(0.93, 0.24, 0.30) if hp > 0.3 else Color(1.0, 0.45, 0.2))

func _draw() -> void:
	if not is_instance_valid(p):
		return
	_spots.clear()
	var w := size.x
	var nm: String = p.display_name()
	var edge := UI.GOLD if picked else col
	var small := "LV %d" % p.level
	match style:
		1:   # one line each
			UI.box(self, Rect2(0, 0, w, 90), Color(edge, 0.85 if mine or picked else 0.4), 14, 2, 4, 0.94, UI.PANEL.lerp(col.darkened(0.7), 0.35))
			UI.box(self, _face.grow(-1), Color(col, 0.0), 12, 0, 0, 0.95, col.darkened(0.6))
			UI.text(self, nm, Vector2(112, 23), UI.fit(nm, 21, 158), UI.CREAM)
			UI.text(self, small + "   " + CARD.build_word(p.rating)[0], Vector2(112, 46), 12, CARD.build_word(p.rating)[1], -1, 3)
			_health(Rect2(112, 60, 158, 12))
			var i := 0
			var low := 0.0 if buttons.visible else 9.0
			for f: Array in _facts():
				UI.text(self, f[1], Vector2(318 + i * 74, 26 + low), 22, f[2], 0, 4)
				UI.text(self, f[0], Vector2(318 + i * 74, 48 + low * 1.3), 10, UI.DIM, 0, 0)
				i += 1
			_chips(Rect2(516, 9, w - 524, 74), true)
		2:   # a small card
			UI.box(self, Rect2(0, 0, w, size.y), Color(edge, 0.85 if mine or picked else 0.45), 16, 2, 5, 0.94, UI.PANEL.lerp(col.darkened(0.7), 0.35))
			var c0 := Color(col.darkened(0.82), 0.95)
			var c1 := Color(col.darkened(0.45), 0.95)
			draw_polygon(PackedVector2Array([Vector2(4, 14), Vector2(14, 4), Vector2(w - 14, 4), Vector2(w - 4, 14), Vector2(w - 4, 145), Vector2(4, 145)]), PackedColorArray([c0, c0, c0, c0, c1, c1]))
			UI.text(self, nm, Vector2(12, 162), UI.fit(nm, 19, w - 74), UI.CREAM)
			UI.text(self, small, Vector2(w - 12, 162), 13, UI.SOFT, 1, 3)
			_health(Rect2(10, 176, w - 20, 10))
			var i := 0
			for f: Array in _facts():
				var x := w * (1 + 2 * i) / 6.0
				UI.text(self, f[1], Vector2(x, 204), 20, f[2], 0, 4)
				UI.text(self, f[0], Vector2(x, 221), 9, UI.DIM, 0, 0)
				i += 1
			_chips(Rect2(8, 236, w - 16, 74), true)
		3:   # the side strip
			UI.box(self, Rect2(0, 0, w, size.y), Color(edge, 0.7 if mine or picked else 0.3), 14, 2, 3, 0.86, UI.PANEL.lerp(col.darkened(0.7), 0.3))
			UI.box(self, _face.grow(-1), Color(col, 0.0), 11, 0, 0, 0.95, col.darkened(0.6))
			UI.text(self, nm, Vector2(90, 17), UI.fit(nm, 17, 158), UI.CREAM)
			UI.text(self, small, Vector2(w - 10, 17), 12, UI.SOFT, 1, 3)
			_health(Rect2(90, 29, w - 100, 9))
			var i := 0
			for f: Array in _facts():
				UI.text(self, f[1], Vector2(126 + i * 78, 54), 17, f[2], 0, 4)
				UI.text(self, f[0], Vector2(126 + i * 78, 70), 9, UI.DIM, 0, 0)
				i += 1
			_chips(Rect2(6, 86, w - 12, 38), false)
		4:   # the line-up: no boxes, they stand there
			UI.text(self, nm, Vector2(w * 0.5, 250), UI.fit(nm, 24, w - 20), col.lightened(0.45), 0, 6)
			_health(Rect2(w * 0.5 - 75, 268, 150, 10))
			var i := 0
			for f: Array in _facts():
				var x := w * 0.5 + (i - 1) * 76.0
				UI.text(self, f[1], Vector2(x, 298), 20, f[2], 0, 5)
				UI.text(self, f[0], Vector2(x, 315), 9, UI.SOFT, 0, 3)
				i += 1
			_chips(Rect2(4, 328, w - 8, 70), true)

## Every upgrade a round sign in the colour of what it's for; rare ones have a gold or purple edge
func _chips(r: Rect2, two: bool) -> void:
	var step := CHIP + 5.0
	var cols := int((r.size.x + 5.0) / step)
	var room := cols * (2 if two else 1)
	var n := mini(picks.size(), room)
	if n == 0:
		UI.text(self, "No upgrades yet", r.get_center(), 13, Color(UI.DIM, 0.8), 0, 3)
		return
	var rows := ceili(float(n) / cols)
	var wide_ := minf(n, cols) * step - 5.0
	var x0 := r.position.x + (0.0 if style == 1 or style == 3 else (r.size.x - wide_) * 0.5)
	var y0 := r.position.y + (r.size.y - rows * step + 5.0) * 0.5
	for i in n:
		var c := Vector2(x0 + (i % cols) * step + CHIP * 0.5, y0 + (i / cols) * step + CHIP * 0.5)
		if i == room - 1 and picks.size() > room:
			UI.text(self, "+%d" % (picks.size() - room + 1), c, 14, UI.SOFT, 0, 3)
			break
		var ic: String = ICONS.get(picks[i][0], "multi")
		if main != null and main.proto.EVOS.has(picks[i][0]):
			ic = main.proto.EVOS[picks[i][0]]["icons"][0]
		var tint: Color = UI.ICON_COLS.get(ic, UI.SPORE)
		var rare: bool = (picks[i][2] as Color).r > 0.7
		var on: bool = not _tip_of.is_empty() and _tip_of[1] == picks[i][0]
		draw_circle(c, CHIP * 0.5, picks[i][2] if rare or on else Color(tint, 0.35), true, -1.0, true)
		draw_circle(c, CHIP * 0.5 - (2.2 if rare or on else 1.2), tint.darkened(0.82), true, -1.0, true)
		LOOK.dot(self, ic, c, 11.0, tint, false)
		if int(picks[i][1]) > 1:
			UI.text(self, str(picks[i][1]), c + Vector2(11, 10), 13, UI.CREAM, 0, 5)
		_spots.append([Rect2(c - Vector2(CHIP, CHIP) * 0.5, Vector2(CHIP, CHIP)).grow(2.0), picks[i][0], tint, int(picks[i][1])])

func _point() -> void:
	var at := get_local_mouse_position()
	var now: Array = []
	if Input.mouse_mode == Input.MOUSE_MODE_VISIBLE:
		for s in _spots:
			if (s[0] as Rect2).has_point(at):
				now = s
				break
		if now.is_empty() and _face.has_point(at):
			now = [_face, "", col, 1]
	if now != _tip_of:
		_tip_of = now
		z_index = 0 if now.is_empty() else 20
	_tip.queue_redraw()

func _draw_tip() -> void:
	if _tip_of.is_empty() or not is_instance_valid(p):
		return
	var rows: Array = []   # [left, right, its colour]
	var head: String = _tip_of[1]
	if head == "":
		var b := CARD.build_word(p.rating)
		head = "%s, %s" % [p.hero_name, (b[0] as String).to_lower()]
		for n: Array in CARD.numbers(p):
			rows.append([(n[0] as String).capitalize(), n[1] + ("  (%+d%%)" % roundi(n[2] * 100.0) if absf(n[2]) >= 0.01 else ""), UI.CREAM])
		rows.append(["Best hit", CARD.short(p.best_hit), UI.CREAM])
		if not alone:
			rows.append(["Downs / revives", "%d / %d" % [p.downs, p.saves], UI.CREAM])
	else:
		var said: String = INFO.of(main, p, head)
		for l in said.split("\n"):
			rows.append([l, "", UI.CREAM])
		if _tip_of[3] > 1:
			head += "  x%d" % _tip_of[3]
	var w := UI.wide(head, 16)
	for l: Array in rows:
		w = maxf(w, UI.wide(l[0], 14) + (UI.wide(l[1], 14) + 24.0 if l[1] != "" else 0.0))
	var box := Vector2(w + 28.0, 40.0 + 19.0 * rows.size())
	var r: Rect2 = _tip_of[0]
	var at := Vector2(r.position.x, r.position.y - box.y - 6.0)
	if _tip_of[1] == "" or (get_global_transform_with_canvas() * at).y < 8.0:   # no room above: beside it
		at = Vector2(r.end.x + 8.0, r.position.y)
	var end := get_global_transform_with_canvas().affine_inverse() * get_viewport_rect().size
	at = at.min(end - box - Vector2(8, 8))
	UI.box(_tip, Rect2(at, box), _tip_of[2], 10, 2, 8, 1.0, Color(0.035, 0.03, 0.05))
	UI.text(_tip, head, at + Vector2(14, 18), 16, (_tip_of[2] as Color).lightened(0.25), -1, 4)
	for i in rows.size():
		UI.text(_tip, rows[i][0], at + Vector2(14, 42 + 19 * i), 14, UI.CREAM if rows[i][1] == "" else UI.DIM.lightened(0.15), -1, 3)
		if rows[i][1] != "":
			UI.text(_tip, rows[i][1], at + Vector2(box.x - 14, 42 + 19 * i), 14, rows[i][2], 1, 3)

func _draw_front(on: Control) -> void:
	if not is_instance_valid(p):
		return
	if p.is_dead:
		UI.skull(on, _face.get_center(), 20)
	if not titles.is_empty() and (style == 2 or style == 4):
		UI.pill(on, Vector2(_face.get_center().x, _face.end.y - 12.0), titles[0][0], 11, titles[0][1])
