extends Control
## One hero on the Tab scoreboard (tab_board.gd, 2026-12-24): the hero on a toadstool in their colour, their place
## and grade, titles they've earned, health, what they deal and take next to the rest of the team, and their
## upgrades. Everything but the model and the coin buttons is drawn here. Numbers: player.gd "How they're doing".

const UI := preload("res://mush_ui.gd")
const INFO := preload("res://upgrade_info.gd")
const TOP := 160.0       # the picture
const TALL := 622.0
const RED := Color(1.0, 0.42, 0.38)
const PLACES := ["1ST", "2ND", "3RD", "4TH"]
const MEDALS := [Color(1.0, 0.82, 0.32), Color(0.80, 0.86, 0.94), Color(0.90, 0.58, 0.34), Color(0.62, 0.66, 0.62)]
const GRADES := {"S": Color(1.0, 0.80, 0.25), "A": Color(0.60, 1.0, 0.45), "B": Color(0.42, 0.88, 1.0), "C": Color(0.80, 0.70, 1.0), "D": Color(1.0, 0.45, 0.40)}

var p: Player
var col := UI.MOSS
var mine := false
var alone := true
var picked := false      # the keys give coins to this one
var place := 0
var grade := "B"
var titles: Array = []   # [[text, colour], ...]
var most := {}           # the team's best of each number, for the bars
var total := {}
var tops: Array = []     # the team's best of each of numbers()
var picks: Array = []    # [[name, times, colour], ...], the rare ones first
var buttons := HBoxContainer.new()
var _view: ModelPreview
var _shown := {}         # numbers run up to what they are
var _spots: Array = []   # [where on the card, name, colour, times] of every upgrade listed
var _tip: Control        # what the one under the mouse does (upgrade_info.gd), over everything
var _tip_of: Array = []
var main: Node
var model := ""

func setup(hero: Player, wide: float, you: bool) -> void:
	p = hero
	mine = you
	col = p.hero.get("color", UI.MOSS)
	custom_minimum_size = Vector2(wide, TALL)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view = ModelPreview.new()
	_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_view)
	_view.position = Vector2(3, 3)
	_view.size = Vector2(wide - 6, TOP - 6)
	_view.on_toadstool(Color(0.42, 0.05, 0.07).lerp(col.darkened(0.6), 0.45))
	var eye := Vector3(0, 1.5, 5.4)
	_view.cam.transform = Transform3D(Basis.looking_at(Vector3(0, 1.08, 0) - eye, Vector3.UP), eye)
	_view.cam.fov = 24.0
	_view.show_hero(Heroes.look(p.hero_id), p.hero["weapon"], p.hero.get("hat", Color(0, 0, 0, 0)), p.hero.get("gear", {}), false)
	_view.turntable.rotation.y = 0.25
	var front := Control.new()   # what's written over the picture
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
	buttons.position = Vector2(12, TOP + 308.0)
	buttons.size = Vector2(wide - 24, 28)
	buttons.add_theme_constant_override("separation", 5)

func cheer() -> void:
	_view.cheer()

func _num(k: String, to: float) -> float:
	var v: float = _shown.get(k, 0.0)
	v = to if absf(to - v) < 0.6 else lerpf(v, to, 0.3)
	_shown[k] = v
	return v

static func short(v: float) -> String:
	if v >= 999500.0:
		return "%.1fM" % (v / 1000000.0)
	if v >= 9950.0:
		return "%.0fK" % (v / 1000.0)
	if v >= 1000.0:
		return "%.1fK" % (v / 1000.0)
	return str(roundi(v))

func refresh() -> void:
	if is_instance_valid(p):
		_point()
		_view.modulate = Color(0.42, 0.36, 0.42) if p.is_dead else Color.WHITE
		queue_redraw()

## Six numbers to compare: [name, text, how much better than this hero starts with, the number (more is better)]
static func numbers(p: Player) -> Array:
	var h: Dictionary = p.hero
	var hit := p.damage * p.dmg_mult
	var rate := 1.0 / maxf(p.fire_delay, 0.01)
	var taken := p.dmg_taken / (0.85 if p.hero_id == "sellsword" else 1.0)
	return [["DAMAGE", short(hit) if hit >= 1000.0 else "%.1f" % hit, p.damage / float(h["damage"]) - 1.0, hit],
		["HITS / SEC", "%.1f" % rate, rate * float(h["delay"]) - 1.0, rate],
		["CRIT", "%d%%" % roundi(p.crit_chance * 100.0), 0.0, p.crit_chance],
		["HEALTH", str(ceili(p.max_hp - 0.01)), p.max_hp / float(h["hp"]) - 1.0, p.max_hp],
		["DMG TAKEN", "%d%%" % roundi(p.dmg_taken * 100.0), 1.0 - taken, -p.dmg_taken],
		["SPEED", "%.1f" % p.speed, p.speed / float(h["speed"]) - 1.0, p.speed]]

static func build_word(r: float) -> Array:
	return ["BROKEN", UI.GLOW] if r >= 3.0 else ["STRONG", UI.GOLD] if r >= 1.5 else ["ON TRACK", UI.SPORE] if r >= 0.8 else ["BEHIND", Color(1.0, 0.66, 0.35)] if r >= 0.5 else ["WEAK", RED]

func _draw() -> void:
	if not is_instance_valid(p):
		return
	var w := size.x
	var edge := UI.GOLD if picked else col
	UI.box(self, Rect2(0, 0, w, TALL), Color(edge, 0.95 if place == 0 and not alone else 0.6), 16, 3 if place == 0 and not alone else 2, 14 if place == 0 and not alone else 6, 0.94, UI.PANEL.lerp(col.darkened(0.7), 0.35))
	# behind the hero: their colour, stronger towards the floor
	var c0 := Color(col.darkened(0.82), 0.95)
	var c1 := Color(col.darkened(0.45), 0.95)
	draw_polygon(PackedVector2Array([Vector2(4, 14), Vector2(14, 4), Vector2(w - 14, 4), Vector2(w - 4, 14), Vector2(w - 4, TOP), Vector2(4, TOP)]), PackedColorArray([c0, c0, c0, c0, c1, c1]))
	for i in 7:
		var x := w * (0.08 + 0.14 * i)
		UI.spore(self, Vector2(x, 34.0 + 90.0 * fposmod(sin(i * 12.9 + p.net_peer) * 43.7, 1.0)), 2.0 + i % 3, Color(col.lightened(0.3), 0.5))
	draw_rect(Rect2(4, TOP, w - 8, 2), Color(col, 0.8))

	# who
	var y := TOP + 20.0
	var nm: String = p.display_name() + ("  (you)" if mine else "")
	UI.text(self, nm, Vector2(14, y), UI.fit(nm, 21, w - 28), UI.CREAM)
	y += 21.0
	UI.text(self, p.hero_name.to_upper(), Vector2(14, y), 13, col.lightened(0.25), -1, 4)
	UI.text(self, "LEVEL %d" % p.level, Vector2(w - 14, y), 13, UI.SOFT, 1, 4)
	y += 21.0
	var hp := clampf(p.hp / maxf(1.0, p.max_hp), 0.0, 1.0)
	UI.bar(self, Rect2(12, y - 9, w - 24, 18), hp, 0.0, Color(0.93, 0.24, 0.30) if hp > 0.3 else Color(1.0, 0.45, 0.2))
	UI.text(self, "DOWN" if p.is_dead else "%d / %d" % [ceili(maxf(0.0, p.hp - 0.01)), ceili(p.max_hp - 0.01)], Vector2(w * 0.5, y), 12, Color.WHITE, 0, 4)

	# next to the rest of the team
	y += 25.0
	for r: Array in [["DAMAGE", "dealt", p.dealt, Color(1.0, 0.56, 0.25)], ["KILLS", "kills", float(p.kills), Color(0.62, 0.92, 0.42)], ["TAKEN", "hurt", p.hurt_sum, Color(0.95, 0.36, 0.46)]]:
		var v := _num(r[1], r[2])
		var top: bool = not alone and r[2] > 0.0 and r[2] >= most.get(r[1], 0.0)
		UI.text(self, r[0], Vector2(14, y), 12, UI.DIM.lightened(0.15), -1, 3)
		var share := " %d%%" % roundi(100.0 * r[2] / total[r[1]]) if not alone and total.get(r[1], 0.0) > 0.0 and r[1] != "hurt" else ""
		UI.text(self, short(v) + share, Vector2(w - 14, y), 14, UI.GOLD if top and r[1] != "hurt" else UI.CREAM, 1, 4)
		UI.bar(self, Rect2(78, y - 5, w - 78 - 100, 10), v / maxf(1.0, most.get(r[1], v)), 0.0, r[3])
		y += 21.0
	# small ones
	var tw := (w - 24.0 - 15.0) / 4.0
	y += 5.0
	for i in 4:
		var t: Array = [["DOWNS", str(p.downs), RED if p.downs > 0 else UI.CREAM], ["REVIVES", str(p.saves), UI.SPORE if p.saves > 0 else UI.CREAM],
			["BEST HIT", short(p.best_hit), UI.CREAM], ["COINS", short(p.coins), UI.GOLD]][i]
		var r := Rect2(12 + i * (tw + 5.0), y - 8, tw, 38)
		UI.box(self, r, Color(col, 0.28), 8, 1, 0, 0.6, Color(0.0, 0.0, 0.02))
		UI.text(self, t[1], r.position + Vector2(tw * 0.5, 14), 16, t[2], 0, 4)
		UI.text(self, t[0], r.position + Vector2(tw * 0.5, 29), 9, UI.DIM, 0, 0)
	y += 45.0
	var b := build_word(p.rating)
	UI.text(self, "BUILD", Vector2(14, y), 12, UI.DIM.lightened(0.15), -1, 3)
	UI.text(self, b[0], Vector2(66, y), 13, b[1], -1, 4)
	UI.text(self, "%.1fx normal damage" % p.rating, Vector2(w - 14, y), 11, UI.SOFT.darkened(0.1), 1, 3)

	# their numbers, next to what the hero starts with (the small figure) and, with friends, gold for the team's best
	y += 14.0
	var n := numbers(p)
	var sw := (w - 24.0 - 10.0) / 3.0
	for i in n.size():
		var r := Rect2(12 + (i % 3) * (sw + 5.0), y + (i / 3) * 37.0, sw, 34)
		var up: float = n[i][2]
		UI.box(self, r, Color(col, 0.22), 7, 1, 0, 0.55, Color(0.0, 0.0, 0.02))
		UI.text(self, n[i][0], r.position + Vector2(7, 9), 9, UI.DIM, -1, 0)
		var best: bool = not alone and i < tops.size() and n[i][3] >= tops[i] - 0.001
		UI.text(self, n[i][1], r.position + Vector2(7, 23), 14, UI.GOLD if best else UI.CREAM, -1, 3)
		if absf(up) >= 0.01:
			UI.text(self, "%+d%%" % roundi(up * 100.0), r.position + Vector2(sw - 6, 23), 11, UI.SPORE if up > 0.0 else RED, 1, 3)

	# what they took
	_spots.clear()
	y = buttons.position.y + (16.0 if not buttons.visible else 44.0)
	draw_line(Vector2(14, y - 11), Vector2(w - 14, y - 11), Color(col, 0.3), 1.0)
	var cols := 2 if w < 400.0 else 3
	var each := (w - 24.0) / cols
	var rows := int((TALL - y) / 16.0)
	var room := rows * cols
	if picks.is_empty():
		UI.text(self, "No upgrades yet", Vector2(w * 0.5, y + 12), 13, Color(UI.DIM, 0.8), 0, 3)
	var f := ThemeDB.fallback_font
	for i in mini(picks.size(), room):
		var at := Vector2(14 + (i % cols) * each, y + (i / cols) * 16.0 + 4.0)
		if i == room - 1 and picks.size() > room:
			UI.text(self, "+%d more" % (picks.size() - room + 1), at, 11, UI.SOFT, -1, 3)
			break
		_spots.append([Rect2(at + Vector2(-5, -8), Vector2(each - 6.0, 16)), picks[i][0], picks[i][2], int(picks[i][1])])
		if not _tip_of.is_empty() and _tip_of[1] == picks[i][0]:
			UI.box(self, _spots[-1][0], Color(picks[i][2], 0.8), 5, 1, 0, 0.5, (picks[i][2] as Color).darkened(0.7))
		var many := " x%d" % picks[i][1] if int(picks[i][1]) > 1 else ""
		var mw := UI.wide(many, 11) if many != "" else 0.0
		draw_circle(at + Vector2(3, 0), 2.5, picks[i][2])
		var nw := minf(f.get_string_size(picks[i][0], HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 1.0, each - 18.0 - mw)
		var line := TextLine.new()
		line.add_string(picks[i][0], f, 12)
		line.width = nw
		line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		line.draw(get_canvas_item(), at + Vector2(10, -line.get_size().y * 0.5), (picks[i][2] as Color).lerp(UI.CREAM, 0.55))
		if many != "":
			UI.text(self, many, at + Vector2(10 + nw, 0), 11, UI.GOLD, -1, 3)

## The upgrade under the mouse
func _point() -> void:
	var at := get_local_mouse_position()
	var now: Array = []
	if Input.mouse_mode == Input.MOUSE_MODE_VISIBLE:
		for s in _spots:
			if (s[0] as Rect2).has_point(at):
				now = s
				break
	if now != _tip_of:
		_tip_of = now
		_tip.queue_redraw()

func _draw_tip() -> void:
	if _tip_of.is_empty() or not is_instance_valid(p):
		return
	var said: String = INFO.of(main, p, _tip_of[1])
	if said == "":
		return
	var lines := said.split("\n")
	var c: Color = _tip_of[2]
	var head: String = _tip_of[1] + ("  x%d" % _tip_of[3] if _tip_of[3] > 1 else "")
	var w := UI.wide(head, 16)
	for l in lines:
		w = maxf(w, UI.wide(l, 14))
	var box := Vector2(w + 28.0, 38.0 + 19.0 * lines.size())
	var r: Rect2 = _tip_of[0]
	var at := Vector2(clampf(r.position.x, 6.0, maxf(6.0, size.x - box.x - 6.0)), r.position.y - box.y - 6.0)
	UI.box(_tip, Rect2(at, box), c, 10, 2, 8, 1.0, Color(0.035, 0.03, 0.05))
	UI.text(_tip, head, at + Vector2(14, 18), 16, c.lightened(0.25), -1, 4)
	for i in lines.size():
		UI.text(_tip, lines[i], at + Vector2(14, 40 + 19 * i), 14, UI.CREAM, -1, 3)

func _draw_front(on: Control) -> void:
	if not is_instance_valid(p):
		return
	var w := size.x
	if not alone:   # their place, on a little cap
		var m: Color = MEDALS[mini(place, 3)]
		UI.shroom(on, Vector2(40, 38), Vector2(32, 26), m.darkened(0.25), 0.0, 5)
		if place == 0:
			UI.glow_rim(on, Vector2(40, 38), Vector2(32, 26), m)
		UI.text(on, PLACES[mini(place, 3)], Vector2(40, 28), 17, Color.WHITE, 0, 6)
	var g: Color = GRADES[grade]
	on.draw_circle(Vector2(w - 34, 34), 24, Color(0.02, 0.015, 0.04, 0.85), true, -1.0, true)
	on.draw_circle(Vector2(w - 34, 34), 24, g, false, 2.5, true)
	UI.text(on, grade, Vector2(w - 34, 34), 30, g, 0, 5)
	if p.is_dead:
		UI.skull(on, Vector2(w * 0.5, 82), 30)
		UI.text(on, "DOWN", Vector2(w * 0.5, 126), 20, RED, 0, 6)
	var y := TOP - 14.0
	for t: Array in titles:
		UI.pill(on, Vector2(w * 0.5, y), t[0], 11, t[1])
		y -= 21.0
