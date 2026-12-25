extends Control
## Hold Tab (controller: Back) to see everyone in the run (2026-12-22): hero, level, kills,
## coins, the numbers that decide a fight, and every upgrade they've taken. Works alone too.
## Nothing pauses: you can keep walking, the mouse is free while it's up, and letting go puts the
## camera back. Give a teammate coins by clicking, or R picks who and 1 / 2 / 3 gives (controller:
## RB picks, A / X / Y gives); main.gd give_for checks it on the host.
## Upgrades come from prototypes.gd board_state (the host sends changes), the rest from snapshots.
## Loaded by path from main.gd (no class_name).

const LOBBY_UI := preload("res://lobby_ui.gd")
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
var _cols: Array = []         # one per hero: {"p", "box", "color", labels...}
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
		pad.add_theme_constant_override("margin_" + side, 12)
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
		margin.add_theme_constant_override("margin_" + side, 20 if side in ["left", "right"] else 14)
	panel.add_child(margin)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	margin.add_child(v)
	_row = HBoxContainer.new()
	_row.add_theme_constant_override("separation", 10)
	_row.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(_row)
	_grown = _text("", 15, Color(1.0, 0.62, 0.5), true)   # (threat.gd: the cavern's answer to your builds)
	_grown.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_grown)
	_hint = _text("", 14, DIM)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_hint)

func is_open() -> bool:
	return _open

func _allowed() -> bool:
	return not main.game_over and not main.menu.visible and not main.menus.is_open() and main.hud.visible and not get_tree().paused

func _process(delta: float) -> void:
	var want: bool = Input.is_action_pressed("board") and _allowed()
	if want != _open:
		_set_open(want)
	if not _open:
		return
	if Input.mouse_mode != Input.MOUSE_MODE_VISIBLE:   # (an upgrade picked meanwhile takes the mouse back)
		_had_mouse = true
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	main.player.board_pad = main.using_pad
	_due -= delta
	if _due <= 0.0:
		_due = 0.15
		_refresh()

func _set_open(on: bool) -> void:
	_open = on
	visible = on
	if on:
		_had_mouse = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
		_due = 0.0
		move_to_front()   # (over the pick strip and the prompts)
	else:
		main.player.board_pad = false
		if _had_mouse and _free_of_menus():
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _free_of_menus() -> bool:
	return not main.game_over and not main.menu.visible and not main.menus.is_open()

# ---------------- Keys ----------------
func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.physical_keycode == KEY_TAB and _allowed():
		get_viewport().set_input_as_handled()   # (Tab would also step through buttons)
		return
	if not _open or not event.is_pressed() or event.is_echo():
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
	for c in _cols:
		_update(c)
	var more := roundi((Player.THREAT.hp_now - 1.0) * 100.0)
	_grown.visible = more >= 5
	_grown.text = "The cavern grows with you:  enemies have %d%% more health" % more
	_hint.add_theme_color_override("font_color", Color(1.0, 0.86, 0.45) if main._banner_on else DIM)
	if main._banner_on:   # (news, like "You gave Ana 50 coins": the banner itself is behind the board)
		_hint.text = main.hud.center_label.text
	elif m.is_empty():
		_hint.text = "Let go of %s to close" % ("Back" if main.using_pad else "Tab")
	elif main.using_pad:
		_hint.text = "Give coins to %s:   A  10     X  50     Y  all        RB: next teammate" % _pick.display_name()
	else:
		_hint.text = "Give coins: click, or for %s press  1 (10)   2 (50)   3 (all)        R: next teammate" % _pick.display_name()

func _build(heroes: Array) -> void:
	for c in _row.get_children():
		_row.remove_child(c)
		c.queue_free()
	_cols.clear()
	var per: int = [4, 3, 2, 2][clampi(heroes.size(), 1, 4) - 1]   # upgrade columns in each hero's part
	for p in heroes:
		_row.add_child(_hero_box(p, per))

func _hero_box(p: Player, per: int) -> Control:
	var col: Color = p.hero.get("color", Color(0.56, 0.8, 0.36))
	var wide := per * 138.0
	var box := PanelContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.size_flags_vertical = Control.SIZE_FILL
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.custom_minimum_size.x = wide
	v.add_theme_constant_override("separation", 3)
	box.add_child(v)
	var c := {"p": p, "box": box, "color": col, "gives": []}
	var who := _text(p.display_name() + ("  (you)" if p == main.player else ""), 20, TEXT, true)
	_clip(who, wide)
	v.add_child(who)
	c["hero"] = _text("", 15, col.lightened(0.2), true)
	_clip(c["hero"], wide)
	v.add_child(c["hero"])
	c["purse"] = _text("", 17, Color(1.0, 0.84, 0.4), true)
	v.add_child(c["purse"])
	c["stats"] = _text("", 13, DIM)
	v.add_child(c["stats"])
	if p != main.player:
		var gives := HBoxContainer.new()
		gives.add_theme_constant_override("separation", 5)
		for g: int in GIFTS:
			var b := Button.new()
			b.text = "Give all" if g < 0 else "Give %d" % g
			b.focus_mode = Control.FOCUS_NONE   # (so Space and A stay with your hero)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.custom_minimum_size.y = 28
			b.add_theme_font_size_override("font_size", 14)
			b.add_theme_stylebox_override("normal", _flat(Color(0.12, 0.1, 0.03, 0.95), Color(0.7, 0.55, 0.2), 1, 5))
			b.add_theme_stylebox_override("hover", _flat(Color(0.26, 0.2, 0.05, 0.98), Color(1.0, 0.82, 0.3), 2, 5))
			b.add_theme_stylebox_override("pressed", _flat(Color(0.4, 0.3, 0.08, 1.0), Color(1.0, 0.9, 0.5), 2, 5))
			b.add_theme_stylebox_override("disabled", _flat(Color(0.05, 0.055, 0.04, 0.8), Color(0.25, 0.27, 0.22), 1, 5))
			b.pressed.connect(func():
				_pick = p
				main.give_coins(p, g)
				_due = 0.0)
			gives.add_child(b)
			c["gives"].append([b, g])
		v.add_child(gives)
	# upgrades, the rare kinds first
	var s: Dictionary = main.proto.board_state(p)
	var kinds: Dictionary = s.get("kinds", {})
	var lists := {"relic": {}, "milestone": {}, "": {}}
	for n in s["picked"]:
		lists[kinds.get(n, "")][n] = s["picked"][n]
	var evos := {}
	for e in s["evolved"]:
		evos[e] = 1
	var deals := {}
	for id in p.trades:
		if main.WARES.WARES.has(id):
			deals[main.WARES.WARES[id]["name"]] = p.trades[id]
	_list(v, "Evolutions", evos, Color(1.0, 0.62, 0.3), per)
	_list(v, "Relics", lists["relic"], Color(1.0, 0.8, 0.35), per)
	_list(v, "Milestones", lists["milestone"], Color(0.8, 0.58, 1.0), per)
	_list(v, "From the merchant", deals, Color(0.55, 0.85, 1.0), per)
	_list(v, "Upgrades", lists[""], Color(0.66, 0.88, 0.5), per)
	if s["picked"].is_empty() and deals.is_empty():
		v.add_child(_text("No upgrades yet", 14, Color(DIM, 0.7)))
	_cols.append(c)
	return box

func _list(v: Container, title: String, names: Dictionary, col: Color, per: int) -> void:
	if names.is_empty():
		return
	var n := 0
	for k in names:
		n += int(names[k])
	v.add_child(_text("%s  %d" % [title.to_upper(), n], 12, col, true))
	var grid := GridContainer.new()
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grid.columns = per
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 0)
	v.add_child(grid)
	var order: Array = names.keys()
	order.sort_custom(func(a, b): return names[a] > names[b] or (names[a] == names[b] and str(a) < str(b)))
	for k in order:
		var cell := HBoxContainer.new()
		cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell.add_theme_constant_override("separation", 4)
		var l := _text(str(k), 13, TEXT if title == "Upgrades" else col.lightened(0.35))
		cell.add_child(l)
		var room := 132.0
		if int(names[k]) > 1:   # (the count is never cut off, a long name is)
			var x := _text("x%d" % names[k], 13, Color(1.0, 0.84, 0.4), true)
			room -= x.get_minimum_size().x + 4.0
			cell.add_child(x)
		_clip(l, minf(room, l.get_minimum_size().x))
		cell.custom_minimum_size.x = 132.0
		grid.add_child(cell)

func _update(c: Dictionary) -> void:
	var p: Player = c["p"]
	if not is_instance_valid(p):
		return
	c["hero"].text = "%s   level %d%s" % [p.hero_name, p.level, "   DOWN" if p.is_dead else ""]
	c["purse"].text = "%d kills    %d coins" % [p.kills, p.coins]
	c["stats"].text = "Health %d / %d    Damage taken %d%%\nDamage %.1f    Attacks %.1f a second\nCrit %d%%    Speed %.1f" % [
		ceili(maxf(0.0, p.hp)), roundi(p.max_hp), roundi(p.dmg_taken * 100.0), p.damage,
		1.0 / maxf(p.fire_delay, 0.01), roundi(p.crit_chance * 100.0), p.speed]
	for g in c["gives"]:
		g[0].disabled = main.player.coins < maxi(int(g[1]), 1)
	var picked: bool = p == _pick
	var skin := _flat(Color(0.05, 0.085, 0.045, 0.92), Color(1.0, 0.82, 0.3, 0.8) if picked else Color(c["color"], 0.45), 2, 10)
	for side in [SIDE_LEFT, SIDE_RIGHT]:
		skin.set_content_margin(side, 10)
	for side in [SIDE_TOP, SIDE_BOTTOM]:
		skin.set_content_margin(side, 8)
	c["box"].add_theme_stylebox_override("panel", skin)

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

func _clip(l: Label, w: float) -> void:
	l.custom_minimum_size.x = w
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS

func _flat(bg: Color, border: Color, bw: int, r: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(r)
	return s
