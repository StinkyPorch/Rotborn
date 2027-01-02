class_name RunEnd
extends Control
## The end of a run (2026-12-24, made new in the mushroom look): the round you reached on a big cap, your hero
## on a toadstool and what got them, the run's numbers, the spores you earned with how far they are from the next
## upgrade, what you picked up on the way, and the high scores with this run marked.
## main.gd builds it in _on_died with show_run(data). R, Start or Back also restart (main.gd).

signal play_again
signal to_title
signal to_upgrades
signal to_heroes       # alone: straight to the hero screen
signal to_board      # co-op: the scoreboard (tab_board.gd)
var team := false

const UI := preload("res://mush_ui.gd")
const FEATS := preload("res://feats.gd")
const W := 1120.0
const H := 660.0
const CAP := Vector2(560, 116)    # the big cap: the middle of its underside...
const CAP_R := Vector2(176, 106)  # ...half its width, and its height
const TOP := 186.0                # where the three columns start
const TALL := 390.0

var accent := Color(0.4, 1.0, 0.8)
var gold := Color(1.0, 0.8, 0.3)
var bold: Font
var _play: Button
var _d := {}
var _page: Control
var _k := 0.0        # the numbers count up with this, 0 to 1
var _t := 0.0

func show_run(d: Dictionary) -> void:
	_d = d
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()   # darkens the scene behind
	dim.color = Color(0.015, 0.01, 0.03, 0.84)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	add_child(center)
	_page = Control.new()
	_page.custom_minimum_size = Vector2(W, H)
	_page.draw.connect(_draw_page)
	center.add_child(_page)
	GameHud.keep_inside(center)

	# your hero, on a toadstool in their colour
	var hero: Dictionary = d.get("look", {})
	if not hero.is_empty():
		var view := ModelPreview.new()
		_page.add_child(view)
		view.position = Vector2(12, TOP + 12)
		view.size = Vector2(236, 296)
		view.on_toadstool((d.get("col", accent) as Color).lerp(Color(0.5, 0.05, 0.08), 0.35))
		view.show_hero(hero["look"], hero["weapon"], hero.get("hat", Color(0, 0, 0, 0)), hero.get("gear", {}), false)

	# buttons
	var joined: bool = Net.is_client()   # (the host starts the next run: R / Start do nothing here)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	_page.add_child(row)
	row.position = Vector2(0, H - 58)
	row.size = Vector2(W, 54)
	_play = _button("PLAY AGAIN" + ("" if joined else "   (%s)" % Settings.BINDS.names("pause" if Settings.BINDS.pad else "restart", Settings.BINDS.pad)[0].to_upper()), UI.MOSS)
	# (not before the screen has faded in: jumping as you fell pressed Play again unseen)
	_play.pressed.connect(func(): if modulate.a > 0.6: play_again.emit())
	row.add_child(_play)
	if not Net.online():   # (online it would leave the lobby)
		if not team:
			var who := _button("CHANGE HERO", UI.CYAN)
			who.pressed.connect(func(): if modulate.a > 0.6: to_heroes.emit())
			row.add_child(who)
		var up := _button("UPGRADES", UI.SPORE)
		up.pressed.connect(func(): if modulate.a > 0.6: to_upgrades.emit())
		row.add_child(up)
	if team:
		var tb := _button("SCOREBOARD", UI.GOLD)
		tb.pressed.connect(func(): if modulate.a > 0.6: to_board.emit())
		row.add_child(tb)
	var title := _button("TITLE SCREEN", UI.SOFT.darkened(0.15))
	title.pressed.connect(func(): if modulate.a > 0.6: to_title.emit())
	row.add_child(title)
	if joined:   # say so on the button: main.gd's "Waiting for the host" banner is hidden behind this screen
		_play.pressed.connect(func():
			if modulate.a > 0.6:
				_play.text = "WAITING FOR HOST"
				_play.disabled = true
				title.grab_focus())
	_play.grab_focus.call_deferred()

	# fade in, then the numbers run up
	modulate.a = 0.0
	var tw := create_tween().set_parallel(true)
	tw.tween_property(self, "modulate:a", 1.0, 0.45).set_delay(0.6)   # a beat to see the fall first
	tw.tween_property(self, "_k", 1.0, 1.1).set_delay(0.8).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)

func _process(delta: float) -> void:
	_t += delta
	if _page != null and _t < 3.0:   # (still after that)
		_page.queue_redraw()

func _button(label: String, c: Color) -> Button:
	var b := Button.new()
	b.text = label
	b.custom_minimum_size = Vector2(250, 52)
	b.add_theme_font_override("font", UI.font())
	b.add_theme_font_size_override("font_size", 19)
	b.add_theme_stylebox_override("normal", UI.skin(Color(c, 0.6), 18, 2, 5, 0.94))
	b.add_theme_stylebox_override("disabled", UI.skin(Color(c, 0.3), 18, 2, 0, 0.8))
	for s in ["hover", "focus", "pressed"]:
		b.add_theme_stylebox_override(s, UI.skin(c.lightened(0.2), 18, 3, 16, 0.96, UI.PANEL.lerp(c.darkened(0.6), 0.8)))
	b.add_theme_color_override("font_color", c.lightened(0.35))
	for s in ["font_hover_color", "font_focus_color", "font_pressed_color"]:
		b.add_theme_color_override(s, Color.WHITE)
	b.mouse_entered.connect(b.grab_focus)
	Sfx.wire(b)
	return b

# ---------------- what is drawn ----------------
func _draw_page() -> void:
	var p := _page
	var place: int = _d.get("place", -1)
	# the round, on the cap
	var pop := 1.0 + 0.12 * sin(PI * clampf((_t - 0.8) / 0.5, 0.0, 1.0))
	for i in 5:
		p.draw_circle(CAP - Vector2(0, 40), 250.0 - i * 34.0, Color(UI.GLOW, 0.022), true, -1.0, true)
	UI.shroom(p, CAP, CAP_R, UI.PURPLE, 0.0, 9, 0.0, 4)
	UI.glow_rim(p, CAP, CAP_R, UI.GLOW)
	UI.text(p, "YOU REACHED", CAP + Vector2(0, -84), 14, UI.CREAM, 0, 5)
	var r := "ROUND %d" % int(_d.get("round", 0))
	UI.text(p, r, CAP + Vector2(0, -42), int(UI.fit(r, 54, 290.0) * pop), Color(0.72, 1.0, 1.0), 0, 14)
	if place >= 0:
		UI.pill(p, CAP + Vector2(0, 1), "NEW BEST RUN!" if place == 0 else "#%d ON THE BOARD" % (place + 1), 15, gold if place == 0 else UI.CYAN)
	UI.text(p, str(_d.get("lose", "You fell.")), CAP + Vector2(0, 38), 23, UI.CREAM, 0, 6)

	# left: who you were, and what got you
	var col: Color = _d.get("col", accent)
	var l := Rect2(0, TOP, 260, TALL)
	UI.box(p, l, Color(col, 0.7), 20, 2, 8, 0.9)
	var who := str(_d.get("hero", "")).to_upper()
	UI.text(p, who, Vector2(130, TOP + TALL - 62), UI.fit(who, 23, 230), col.lightened(0.45), 0, 6)
	var by := str(_d.get("slain", ""))
	if by != "":
		UI.skull(p, Vector2(130 - UI.wide(by, UI.fit(by, 15, 190)) * 0.5 - 8, TOP + TALL - 24), 8.0, Color(1.0, 0.6, 0.5))
		UI.text(p, "FELLED BY", Vector2(130, TOP + TALL - 41), 10, UI.DIM, 0, 3)
		UI.text(p, by, Vector2(136, TOP + TALL - 24), UI.fit(by, 15, 190), Color(1.0, 0.66, 0.55), 0, 4)

	# middle: the numbers
	var x := 276.0
	var mw := 472.0
	var secs := roundi(float(_d.get("time", 0)) * _k)
	var stats := [["KILLS", str(roundi(float(_d.get("kills", 0)) * _k)), UI.CREAM], ["LEVEL", str(roundi(lerpf(1.0, float(_d.get("level", 1)), _k))), UI.CYAN],
		["TIME", "%d:%02d" % [secs / 60, secs % 60], UI.CREAM], ["BOSSES", str(roundi(float(_d.get("bosses", 0)) * _k)), Color(1.0, 0.62, 0.45)]]
	var tw := (mw - 30.0) / 4.0
	for i in 4:
		var b := Rect2(x + i * (tw + 10.0), TOP, tw, 78)
		UI.box(p, b, Color(UI.MOSS, 0.5), 16, 2, 5, 0.9)
		UI.text(p, stats[i][0], b.position + Vector2(tw * 0.5, 17), 12, UI.DIM, 0, 3)
		UI.text(p, stats[i][1], b.position + Vector2(tw * 0.5, 47), UI.fit(stats[i][1], 32, tw - 14.0), stats[i][2], 0, 6)

	# spores earned, and the next upgrade they go to
	var s := Rect2(x, TOP + 90, mw, 96)
	UI.box(p, s, Color(UI.SPORE, 0.75), 18, 2, 8, 0.9)
	var got := int(_d.get("spores", 0))
	var total := int(_d.get("spores_total", 0))
	UI.spore(p, s.position + Vector2(36, 32), 14.0)
	var plus := "+%d" % roundi(got * _k)
	UI.text(p, plus, s.position + Vector2(62, 32), 32, UI.SPORE.lightened(0.35), -1, 6)
	UI.text(p, "SPORES", s.position + Vector2(74 + UI.wide(plus, 32), 35), 16, UI.SPORE, -1, 4)
	UI.text(p, "%d saved up" % total, s.position + Vector2(mw - 20, 34), 16, UI.SOFT, 1, 4)
	var next: Array = _d.get("next", [])   # [name, price]
	if next.is_empty():
		UI.text(p, "You own every upgrade", s.position + Vector2(mw * 0.5, 72), 15, UI.GOLD, 0, 4)
	else:
		var price := float(next[1])
		var f := clampf((total - got + got * _k) / price, 0.0, 1.0)
		var bar := Rect2(s.position + Vector2(18, 60), Vector2(mw - 36, 22))
		UI.bar(p, bar, f, 0.0, UI.SPORE.darkened(0.35))
		UI.text(p, "You can buy %s!" % next[0] if total >= price else "%s   %d / %d" % [next[0], total, int(price)], bar.get_center(), 14, UI.GOLD if total >= price else Color.WHITE, 0, 5)

	# what you picked up on the way
	var u := Rect2(x, TOP + 198, mw, TALL - 198)
	UI.box(p, u, Color(UI.GLOW, 0.4), 18, 2, 5, 0.9)
	var picks: Array = _d.get("picks", [])   # [name, times, colour], the rare ones first
	UI.text(p, "YOUR UPGRADES", u.position + Vector2(18, 20), 13, UI.DIM, -1, 3)
	if picks.is_empty():
		UI.text(p, "None this time", u.get_center(), 16, UI.DIM, 0, 4)
	var at := Vector2(16, 48)
	var last := 4   # rows of them
	var near: Array = _d.get("near", [])   # feats.gd nearest
	var feats: Array = _d.get("feats", [])
	if not near.is_empty() or not feats.is_empty():   # along the foot of it: feats you did this run, and the next one in reach
		last = 2 if not near.is_empty() and not feats.is_empty() else 3
		_draw_feats(p, u, near, feats)
	var rows := 0
	for i in picks.size():
		var line := str(picks[i][0]) + ("  x%d" % picks[i][1] if picks[i][1] > 1 else "")
		var w := UI.wide(line, 13) + 20.0
		var rest := "+%d more" % (picks.size() - i)
		var room := mw - 16.0 - (UI.wide(rest, 13) + 30.0 if rows == last and i < picks.size() - 1 else 0.0)
		if at.x + w > room:
			if rows == last:
				UI.text(p, rest, u.position + Vector2(at.x + 6, at.y), 13, UI.DIM, -1, 3)
				break
			rows += 1
			at = Vector2(16, at.y + 28.0)
		var c: Color = picks[i][2]
		UI.box(p, Rect2(u.position + at - Vector2(0, 12), Vector2(w, 24)), Color(c, 0.6), 12, 1, 0, 0.9, UI.PANEL.lerp(c.darkened(0.6), 0.45))
		UI.text(p, line, u.position + at + Vector2(10, 0), 13, c.lightened(0.45), -1, 0)
		at.x += w + 7.0

	# right: high scores
	var h := Rect2(764, TOP, W - 764, TALL)
	UI.box(p, h, Color(gold, 0.55), 20, 2, 6, 0.9)
	UI.text(p, "HIGH SCORES", Vector2(h.get_center().x, TOP + 24), 20, gold.lightened(0.2), 0, 5)
	var board: Array = _d.get("scores", [])
	var shown := range(mini(board.size(), 6))
	if place >= 6 and place < board.size():   # on the board but further down: in the last line
		shown[5] = place
	var y := TOP + 52.0
	for i in shown:
		var e: Dictionary = board[i]
		var mine: bool = i == place
		var line := Rect2(h.position.x + 12, y, h.size.x - 24, 48)
		if mine:
			UI.box(p, line, UI.CYAN, 12, 2, 8, 0.9, Color(0.03, 0.12, 0.14))
		elif i % 2 == 0:
			UI.box(p, line, Color(0, 0, 0, 0), 12, 0, 0, 0.05, Color.WHITE)
		var medal: Color = [gold, Color(0.82, 0.87, 0.95), Color(0.9, 0.58, 0.34)][i] if i < 3 else Color(0.4, 0.42, 0.42)
		p.draw_circle(line.position + Vector2(25, 24), 14.0, medal, true, -1.0, true)
		UI.text(p, str(i + 1), line.position + Vector2(25, 24), 15, Color(0.05, 0.04, 0.03), 0, 0)
		var secs2 := int(e.get("time", 0))
		UI.text(p, "Round %d" % int(e.get("round", 0)), line.position + Vector2(50, 16), 18, Color.WHITE if mine else UI.CREAM.darkened(0.08), -1, 4)
		if e.get("won", false):
			UI.pill(p, line.position + Vector2(58 + UI.wide("Round %d" % int(e.get("round", 0)), 18), 16), "KING SLAIN", 9, gold, -1)
		p.draw_string(ThemeDB.fallback_font, line.position + Vector2(50, 40), "%d kill%s, level %d, %d:%02d" % [int(e.get("kills", 0)), "" if int(e.get("kills", 0)) == 1 else "s", int(e.get("level", 1)), secs2 / 60, secs2 % 60],
			HORIZONTAL_ALIGNMENT_LEFT, -1, 14, UI.SOFT)
		if mine:
			UI.text(p, "THIS RUN", line.position + Vector2(line.size.x - 12, 16), 12, UI.CYAN, 1, 3)
		else:
			p.draw_string(ThemeDB.fallback_font, line.position + Vector2(line.size.x - 132, 20), str(e.get("date", "")), HORIZONTAL_ALIGNMENT_RIGHT, 120, 12, UI.DIM)
		y += 54.0

## Feats at the foot of the upgrades box: what you did this run, and the one you are closest to
func _draw_feats(p: Control, u: Rect2, near: Array, feats: Array) -> void:
	var y := u.end.y - 20.0
	p.draw_rect(Rect2(u.position.x + 16, y - (46.0 if not near.is_empty() and not feats.is_empty() else 18.0), u.size.x - 32, 1), Color(UI.GOLD, 0.25))
	if not near.is_empty():
		UI.text(p, "NEXT FEAT", Vector2(u.position.x + 18, y), 11, UI.DIM, -1, 3)
		var s := str(near[1]) + ("   (%d / %d)" % [near[2], near[3]] if int(near[3]) > 1 else "")
		UI.text(p, s, Vector2(u.position.x + 92, y), UI.fit(s, 14, u.size.x - 160.0), UI.CREAM, -1, 4)
		UI.spore(p, Vector2(u.end.x - 48, y), 6.0)
		UI.text(p, str(near[4]), Vector2(u.end.x - 18, y), 14, UI.SPORE.lightened(0.3), 1, 4)
		y -= 28.0
	if not feats.is_empty():
		var names := feats.map(func(id): return FEATS.LIST[id][0])
		var s := ", ".join(names.slice(0, 3)) + ("  +%d more" % (names.size() - 3) if names.size() > 3 else "")
		UI.text(p, "NEW FEAT" + ("S" if feats.size() > 1 else ""), Vector2(u.position.x + 18, y), 11, UI.GOLD, -1, 3)
		UI.text(p, s, Vector2(u.position.x + 92, y), UI.fit(s, 14, u.size.x - 110.0), UI.GOLD.lightened(0.3), -1, 4)
