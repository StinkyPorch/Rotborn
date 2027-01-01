extends Control
## Hold Tab (controller: Back) to see everyone in the run (2026-12-22): hero, level, kills,
## coins, the numbers that decide a fight, and every upgrade they've taken. Works alone too.
## Nothing pauses: you can keep walking, the mouse is free while it's up, and letting go puts the
## camera back. Give a teammate coins by clicking, or R picks who and 1 / 2 / 3 gives (controller:
## RB picks, A / X / Y gives); main.gd give_for checks it on the host.
## Upgrades come from prototypes.gd board_state (the host sends changes), the rest from snapshots.
## Loaded by path from main.gd (no class_name).

const LOBBY_UI := preload("res://lobby_ui.gd")
const CARD := preload("res://hero_card.gd")
const UI := preload("res://mush_ui.gd")
const GIFTS := [10, 50, -1]   # coins a click gives (-1 = all of them)
const TEXT := Color(0.9, 0.94, 0.85)
const DIM := Color(0.68, 0.74, 0.62)

var main: Node
var _open := false
var _had_mouse := false       # the camera had the mouse when it opened
var _pick: Player             # who the keys give to
var _center: CenterContainer
var _row: HBoxContainer
var _hint: Label
var _grown: Label
var _boss: Label              # who big comes next, and when
var _cards: Array = []        # hero_card.gd, one per hero
var _pinned := false          # up until a key is pressed (from the end screen)
var _sig := ""
var _due := 0.0

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	var shade := ColorRect.new()
	shade.color = Color(0, 0.02, 0, 0.35)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_center = CenterContainer.new()
	_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_center)
	GameHud.keep_inside(_center)
	var pad := MarginContainer.new()   # (room for the vines at the edge)
	for side in ["left", "right", "top", "bottom"]:
		pad.add_theme_constant_override("margin_" + side, 8)
	_center.add_child(pad)
	var panel := PanelContainer.new()
	pad.add_child(panel)
	var skin := _flat(Color(0.03, 0.05, 0.028, 0.95), Color(0.3, 0.46, 0.2), 2, 18)
	skin.shadow_color = Color(0, 0, 0, 0.6)
	skin.shadow_size = 24
	panel.add_theme_stylebox_override("panel", skin)
	var frame: Control = LOBBY_UI.new()
	frame.mode = "frame"
	frame._t = 2.0   # (its vines are already grown: you only look for a moment)
	panel.add_child(frame)
	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 14 if side in ["left", "right"] else 10)
	panel.add_child(margin)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	margin.add_child(v)
	_row = HBoxContainer.new()
	_row.add_theme_constant_override("separation", 10)
	_row.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(_row)
	_boss = _text("", 18, Color(1.0, 0.62, 0.45), true)
	_boss.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_boss)
	_grown = _text("", 15, Color(1.0, 0.62, 0.5), true)   # (threat.gd: the cavern's answer to your builds)
	_grown.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_grown)
	_hint = _text("", 14, DIM)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_hint)

var _held_open := false
func is_open() -> bool:
	return _open

func _allowed() -> bool:
	return not main.game_over and not main.menu.visible and not main.menus.is_open() and main.hud.visible and not get_tree().paused

func _process(delta: float) -> void:
	var want: bool = _pinned or ((_held_open if Settings.board_toggle else Input.is_action_pressed("board")) and _allowed())
	if want != _open:
		_set_open(want)
	if not _open:
		_due -= delta
		if _due <= 0.0 and not main.round_active and main.round_num > 0 and not main.game_over:   # between rounds: have the cards ready (a new model takes a moment)
			_due = 1.0
			_refresh()
		return
	if Input.mouse_mode != Input.MOUSE_MODE_VISIBLE:   # (an upgrade picked meanwhile takes the mouse back)
		_had_mouse = true
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	main.player.board_pad = main.using_pad and not _pinned
	_due -= delta
	if _due <= 0.0:
		_due = 0.05
		_refresh()

func _set_open(on: bool) -> void:
	_held_open = on
	_open = on
	visible = on
	if on:
		_had_mouse = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
		_due = 0.0
		for c in _cards:   # (the numbers run up each time you look)
			if is_instance_valid(c):
				c._shown.clear()
				if c.place == 0 and not c.alone:
					c.cheer()
		move_to_front()   # (over the pick strip and the prompts)
	else:
		main.player.board_pad = false
		if _had_mouse and _free_of_menus():
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _free_of_menus() -> bool:
	return not main.game_over and not main.menu.visible and not main.menus.is_open()

# ---------------- Keys ----------------
func _input(event: InputEvent) -> void:
	if Settings.board_toggle and _allowed() and main.BINDS.hit(event, "board"):   # (Settings > Comfort: press once)
		_held_open = not _held_open
	if event is InputEventKey and event.is_action("board") and _allowed():
		get_viewport().set_input_as_handled()   # (Tab would also step through buttons)
		return
	if not _open or not event.is_pressed() or event.is_echo():
		return
	if _pinned:
		if event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton:
			_pinned = false
			_set_open(false)
			get_viewport().set_input_as_handled()
		return
	var gift := -1
	var next := false
	if event is InputEventKey:
		var k: int = event.physical_keycode
		if k >= KEY_1 and k <= KEY_4:
			gift = k - KEY_1
		elif k >= KEY_KP_1 and k <= KEY_KP_4:
			gift = k - KEY_KP_1
		next = k == KEY_R
	elif event is InputEventJoypadButton:
		gift = [JOY_BUTTON_A, JOY_BUTTON_X, JOY_BUTTON_Y].find(event.button_index)
		next = event.button_index == JOY_BUTTON_RIGHT_SHOULDER
	if gift < 0 and not next:
		return
	get_viewport().set_input_as_handled()   # (so 1-3 don't take an upgrade behind the board)
	if next:
		_next()
	elif gift < GIFTS.size() and _pick != null and is_instance_valid(_pick):
		main.give_coins(_pick, GIFTS[gift])
		_due = 0.0

func _mates() -> Array:
	return main.players.filter(func(p): return is_instance_valid(p) and p != main.player)

func _next() -> void:
	var m := _mates()
	_pick = null if m.is_empty() else m[(m.find(_pick) + 1) % m.size()]
	_due = 0.0

# ---------------- Drawing it ----------------
func _refresh() -> void:
	var m := _mates()
	if not is_instance_valid(_pick) or not _pick in m:
		_pick = null if m.is_empty() else m[0]
	var heroes: Array = [main.player] + m
	# the columns are only rebuilt when someone's upgrades change (a rebuild would eat a click)
	var sig := ""
	for p in heroes:
		var s: Dictionary = main.proto.board_state(p)
		sig += "%d %s %s %s %s|" % [p.get_instance_id(), p.display_name(), s["picked"], s["evolved"].keys(), p.trades]
	if sig != _sig:
		_sig = sig
		_build(heroes)
	_judge()
	var more := roundi((Player.THREAT.hp_now - 1.0) * 100.0)
	var harder := roundi((Player.THREAT.hit(main.player) - 1.0) * 100.0)
	var faster := roundi((1.0 / Player.THREAT.pace_scale() - 1.0) * 100.0)
	var said: Array = []
	for part in [["health", more], ["damage to you", harder], ["spawn speed", faster]]:
		if absi(part[1]) >= 5:
			said.append("%+d%% %s" % [part[1], part[0]])
	_grown.visible = not said.is_empty()
	var b: Array = main.next_big()
	var off: int = b[1] - main.round_num
	_boss.text = "%s: %s%s" % ["BOSS NOW" if off == 0 else "NEXT BOSS", main.big_name(b[0]), "" if off == 0 else ", round %d (%s)" % [b[1], "next round" if off == 1 else "in %d rounds" % off]]
	_grown.text = "%s:  enemies have %s" % ["The cavern goes easy on you" if more < 5 and harder <= 0 and faster <= 0 else "The cavern grows with you", ",  ".join(said)]
	_hint.add_theme_color_override("font_color", Color(1.0, 0.86, 0.45) if main._banner_on else DIM)
	if main._banner_on:   # (news, like "You gave Ana 50 coins": the banner itself is behind the board)
		_hint.text = main.hud.center_label.text
	elif _pinned:
		_hint.text = "Press anything to go back"
	elif m.is_empty():
		_hint.text = ("Press %s to close" if Settings.board_toggle else "Let go of %s to close") % main.BINDS.label("board")
	elif main.using_pad:
		_hint.text = "Give coins to %s:   %s  10     %s  50     %s  all        %s: next teammate" % ([_pick.display_name()] + [JOY_BUTTON_A, JOY_BUTTON_X, JOY_BUTTON_Y, JOY_BUTTON_RIGHT_SHOULDER].map(main.BINDS.pad_name))
	else:
		_hint.text = "Give coins: click, or for %s press  1 (10)   2 (50)   3 (all)        R: next teammate" % _pick.display_name()

func _build(heroes: Array) -> void:
	var old := {}   # (a hero's card stays: its model is the slow part)
	for c in _cards:
		if is_instance_valid(c.p) and c.p in heroes and c.custom_minimum_size.x == _wide(heroes) and c.model == c.p.hero_id:
			old[c.p] = c
		else:
			c.queue_free()
		_row.remove_child(c)
	_cards.clear()
	for p in heroes:
		var c = old.get(p)
		if c == null:
			c = CARD.new()
			c.setup(p, _wide(heroes), p == main.player)
			c.main = main
			c.model = p.hero_id
			if p != main.player:
				_gift_buttons(c)
		c.alone = heroes.size() < 2
		c.picks = picks_of(main, p)
		_row.add_child(c)
		_cards.append(c)

## What hero p took this run: upgrades and the merchant's wares (the pause menu's card has it too)
static func picks_of(m: Node, p) -> Array:
	var out: Array = m.proto.picks_list(p)
	for id in p.trades:
		if m.WARES.WARES.has(id) and id != "w_hire":   # (he is on the list as a card)
			out.append([m.WARES.WARES[id]["name"], int(p.trades[id]), Color(0.55, 0.85, 1.0)])
	return out

static func grade_of(m: float) -> String:
	return "S" if m >= 1.5 else "A" if m >= 1.1 else "B" if m >= 0.75 else "C" if m >= 0.45 else "D"

func _wide(heroes: Array) -> float:
	return [440.0, 330.0, 300.0, 284.0][clampi(heroes.size(), 1, 4) - 1]

func _gift_buttons(c) -> void:
	for g: int in GIFTS:
		var b := Button.new()
		b.text = "Give all" if g < 0 else "Give %d" % g
		b.focus_mode = Control.FOCUS_NONE   # (so Space and A stay with your hero)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.y = 26
		b.add_theme_font_override("font", UI.font())
		b.add_theme_font_size_override("font_size", 12)
		b.add_theme_stylebox_override("normal", UI.skin(Color(UI.GOLD, 0.55), 9, 1, 0, 0.95, Color(0.12, 0.09, 0.03)))
		b.add_theme_stylebox_override("hover", UI.skin(UI.GOLD, 9, 2, 5, 0.98, Color(0.28, 0.2, 0.05)))
		b.add_theme_stylebox_override("pressed", UI.skin(UI.GOLD.lightened(0.3), 9, 2, 8, 1.0, Color(0.42, 0.3, 0.08)))
		b.add_theme_stylebox_override("disabled", UI.skin(Color(UI.DIM, 0.25), 9, 1, 0, 0.7))
		b.add_theme_color_override("font_color", UI.GOLD)
		b.set_meta("gives", g)
		b.pressed.connect(func():
			_pick = c.p
			main.give_coins(c.p, g)
			_due = 0.0)
		c.buttons.add_child(b)

## Places, grades and titles, from what everyone has done so far. A place is mostly damage and kills; bringing
## friends back helps, going down costs. A grade is that next to a fair share of the team's work (alone: your
## build next to what's normal by this round)
func _judge() -> void:
	var ps: Array = _cards.map(func(c): return c.p)
	var n := ps.size()
	var total := {"dealt": 0.0, "kills": 0.0, "hurt": 0.0}
	var most := {"dealt": 0.0, "kills": 0.0, "hurt": 0.0}
	for p in ps:
		for k: Array in [["dealt", p.dealt], ["kills", float(p.kills)], ["hurt", p.hurt_sum]]:
			total[k[0]] += k[1]
			most[k[0]] = maxf(most[k[0]], k[1])
	var tops: Array = []
	for p in ps:
		var v: Array = CARD.numbers(p).map(func(q): return q[3])
		for i in v.size():
			if i >= tops.size():
				tops.append(v[i])
			tops[i] = maxf(tops[i], v[i])
	var marks := {}
	for p in ps:
		var s: float = 0.65 * p.dealt / maxf(1.0, total["dealt"]) + 0.35 * p.kills / maxf(1.0, total["kills"])
		marks[p] = s * n + 0.08 * mini(p.saves, 5) - 0.06 * mini(p.downs, 5)
	var order: Array = ps.duplicate()
	order.sort_custom(func(a, b): return marks[a] > marks[b] or (marks[a] == marks[b] and ps.find(a) < ps.find(b)))
	for c in _cards:
		var p: Player = c.p
		c.total = total
		c.tops = tops
		c.most = most
		c.place = order.find(p)
		c.picked = p == _pick and n > 2
		var m: float = marks[p] if n > 1 else p.rating * 0.75
		c.grade = "B" if n > 1 and total["dealt"] < 1.0 else grade_of(m)
		c.titles = _titles(p, ps) if n > 1 else []
		c.buttons.visible = p != main.player and not main.game_over
		for b in c.buttons.get_children():
			b.disabled = main.player.coins < maxi(int(b.get_meta("gives")), 1)
		c.refresh()

## At most two each; every title goes to one hero only
func _titles(p: Player, ps: Array) -> Array:
	var out: Array = []
	var only := func(what: Callable, least: float) -> bool:
		var v: float = what.call(p)
		return v >= least and ps.all(func(o): return o == p or what.call(o) < v)
	if only.call(func(o): return o.dealt, 50.0):
		out.append(["HEAVY HITTER", Color(1.0, 0.62, 0.3)])
	if only.call(func(o): return float(o.kills), 10.0):
		out.append(["EXTERMINATOR", Color(0.66, 0.95, 0.45)])
	if only.call(func(o): return float(o.saves), 1.0):
		out.append(["GUARDIAN", UI.SPORE])
	if only.call(func(o): return float(o.downs), 2.0):
		out.append(["FLOOR INSPECTOR", Color(1.0, 0.5, 0.45)])
	if only.call(func(o): return o.hurt_sum, 100.0):
		out.append(["MEAT SHIELD", Color(1.0, 0.55, 0.7)])
	if only.call(func(o): return -o.hurt_sum, -INF) and p.downs == 0 and main.round_num >= 3:
		out.append(["SLIPPERY", UI.CYAN])
	if only.call(func(o): return float(o.coins), 80.0):
		out.append(["COIN GOBLIN", UI.GOLD])
	return out.slice(0, 2)

## Over the end screen: stays until something is pressed
func pin() -> void:
	_pinned = true
	_set_open(true)

func _text(t: String, px: int, col: Color, strong := false) -> Label:
	var l := Label.new()
	l.text = t
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("outline_size", 4)
	if strong:
		l.add_theme_font_override("font", main.hud.bold)
	return l


func _flat(bg: Color, border: Color, bw: int, r: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(r)
	return s
