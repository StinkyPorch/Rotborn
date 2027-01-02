extends Control
## The pause menu (2026-12-27): the menu on the left, your hero's card in the middle (hero_card.gd, as on the Tab
## board) and on the right how far along each combo is, the next boss and what's left of this round.
## menus.gd builds it and adds the buttons; loaded by path.

const UI := preload("res://mush_ui.gd")
const CARD := preload("res://hero_card.gd")
const BOARD := preload("res://tab_board.gd")
const COMBO := preload("res://combo_look.gd")
const SIZE := Vector2(1062, 624)
const SIDE := Rect2(734, 1, 328, 622)
var main: Node
var inner := Control.new()     # everything, SIZE big, fitted into the window
var buttons := VBoxContainer.new()
var note := Label.new()        # with friends: where they connect, and that the game goes on
var _card                      # your hero's card
var _due := 0.0

func _ready() -> void:
	add_child(inner)
	inner.size = SIZE
	inner.draw.connect(_draw_it)
	buttons.add_theme_constant_override("separation", 10)
	buttons.position = Vector2(0, 112)
	buttons.size = Vector2(290, 0)
	inner.add_child(buttons)
	note.position = Vector2(2, 470)
	note.size = Vector2(300, 150)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.add_theme_font_size_override("font_size", 14)
	note.add_theme_color_override("font_color", UI.SOFT)
	inner.add_child(note)
	resized.connect(_fit)
	visibility_changed.connect(func():
		if visible:
			_fit()
			fill())

func _fit() -> void:
	var k := minf(1.0, minf((size.x - 24.0) / SIZE.x, (size.y - 24.0) / SIZE.y))
	inner.scale = Vector2.ONE * maxf(k, 0.2)
	inner.pivot_offset = SIZE * 0.5   # (menus.gd grows it from there)
	inner.position = (size - SIZE) * 0.5

func _process(delta: float) -> void:
	_due -= delta
	if is_visible_in_tree() and _due <= 0.0:
		_due = 0.05
		fill()

## Your card and the numbers, as they are now
func fill() -> void:
	var p: Player = main.player
	if p == null or not is_instance_valid(p):
		return
	if _card == null or _card.p != p:
		if _card != null:
			_card.queue_free()
		_card = CARD.new()
		_card.setup(p, 372, true)
		_card.buttons.visible = false
		_card.main = main
		inner.add_child(_card)
		_card.position = Vector2(336, 1)
	_card.picks = BOARD.picks_of(main, p)
	_card.most = {"dealt": p.dealt, "kills": float(p.kills), "hurt": p.hurt_sum}
	_card.grade = BOARD.grade_of(p.rating * 0.75)
	_card.refresh()
	inner.queue_redraw()

func _draw_it() -> void:
	var on := inner
	UI.text(on, "PAUSED", Vector2(0, 34), 40, UI.CREAM, -1, 8)
	var t := int(main.elapsed)
	UI.text(on, "%s   %d:%02d" % ["Round %d" % main.round_num if main.round_num > 0 else "Not started", t / 60, t % 60], Vector2(2, 72), 16, UI.GLOW.lightened(0.3), -1, 4)
	UI.box(on, SIDE, Color(UI.GOLD, 0.45), 16, 2, 4, 0.93)
	var x := SIDE.position.x + 18.0
	var y := 30.0
	if main.proto.on("evolve"):
		UI.text(on, "COMBOS", Vector2(x, y), 20, UI.GOLD, -1, 5)
		y += 22.0
		var s: Dictionary = main.proto.state(main.player)
		var evos: Array = _combos(s)   # (there are more than fit: the ones you are on to come first)
		for evo in evos.slice(0, COMBOS_SHOWN):
			_combo(evo, main.proto.EVOS[evo], s, Rect2(x - 4, y, SIDE.size.x - 28, 72))
			y += 78.0
		if evos.size() > COMBOS_SHOWN:
			UI.text(on, "%d more to find on the cards" % (evos.size() - COMBOS_SHOWN), Vector2(x, y + 10), 13, UI.DIM.lightened(0.2), -1, 3)
	y = SIDE.end.y - 140.0
	var k: Array = next_boss()
	UI.text(on, "BOSS NOW" if k[1] == main.round_num and main.round_active else "NEXT BOSS", Vector2(x, y + 22), 12, UI.DIM.lightened(0.2), -1, 3)
	var line := "%s, round %d" % k
	UI.text(on, line, Vector2(x, y + 44), UI.fit(line, 18, SIDE.size.x - 36), Color(1.0, 0.55, 0.45), -1, 4)
	UI.text(on, "THIS ROUND" if main.round_active else "NEXT ROUND", Vector2(x, y + 82), 12, UI.DIM.lightened(0.2), -1, 3)
	var left: int = main.to_spawn + main.rounds.coming() + get_tree().get_nodes_in_group("enemies").size()
	line = "%d %s left" % [left, "enemy" if left == 1 else "enemies"] if main.round_active else "in %d s" % ceili(maxf(0.0, main.intermission))
	UI.text(on, line, Vector2(x, y + 104), 18, UI.CREAM, -1, 4)

const COMBOS_SHOWN := 5
## The combos in the order that matters to you: made, half made, the rest
func _combos(s: Dictionary) -> Array:
	var rank := func(evo) -> int:
		return 0 if s["evolved"].has(evo) else 1 if main.proto.EVOS[evo]["needs"].any(func(n): return s["picked"].has(n)) else 2
	var out: Array = []
	for r in 3:
		out.append_array(main.proto.EVOS.keys().filter(func(evo): return rank.call(evo) == r))
	return out

## One combo: its two upgrades (lit: you have it) and what they do together
func _combo(evo: String, e: Dictionary, s: Dictionary, r: Rect2) -> void:
	var have: Array = e["needs"].map(func(n): return s["picked"].has(n))
	var done: bool = s["evolved"].has(evo)
	var gone: bool = not done and [0, 1].any(func(i): return not have[i] and e["needs"][i] in s.get("banished", []))
	var c: Color = UI.GOLD if done else e["color"]
	var any: bool = done or have[0] or have[1]
	UI.box(inner, r, Color(c, 0.95 if done else 0.5 if any else 0.2), 12, 2 if done else 1, 6 if done else 0, 0.6, c.darkened(0.8) if done else Color(0, 0, 0.02))
	var x := r.position.x + 13.0
	var dim := 1.0 if any and not gone else 0.7
	UI.text(inner, evo, Vector2(x, r.position.y + 16), 16, Color(c.lightened(0.2) if any else UI.CREAM, dim), -1, 3)
	UI.text(inner, e["desc"], Vector2(x, r.position.y + 37), UI.fit(e["desc"], 12, r.size.x - 26), Color(UI.SOFT, dim), -1, 2)
	if gone:
		UI.text(inner, "Not in this run", Vector2(x, r.position.y + 57), 12, UI.DIM, -1, 2)
		return
	for i in 2:
		COMBO.dot(inner, e["icons"][i], Vector2(r.end.x - 42.0 + i * 24.0, r.position.y + 16), 9.0, e["color"], have[i] or done)
		var n: String = e["needs"][i]
		UI.text(inner, n, Vector2(x, r.position.y + 57), 12, UI.SPORE if have[i] or done else UI.DIM, -1, 2)
		x += UI.wide(n, 12)
		if i == 0:
			UI.text(inner, " + ", Vector2(x, r.position.y + 57), 12, UI.DIM, -1, 2)
			x += UI.wide(" + ", 12)

## [name, round] of the boss that is here or comes next
func next_boss() -> Array:
	var b: Array = main.next_big()
	return [main.big_name(b[0]), b[1]]
