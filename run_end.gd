class_name RunEnd
extends Control
## The end-of-run screen: a dark panel over the frozen scene with the run's numbers as
## big tiles, what you keep (spores, banked coins), the high score board with your run
## marked, and Play again / Title buttons. Replaces the old block of centred text.
## main.gd builds it in _on_died with show_run(data). R, Start or Back also restart (main.gd).

signal play_again
signal to_title

var accent := Color(0.4, 1.0, 0.8)
var gold := Color(1.0, 0.8, 0.3)
var bold: Font
var _play: Button

const PANEL_W := 760.0

func show_run(d: Dictionary) -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# backdrop: darkens and tints the scene behind
	var dim := ColorRect.new()
	dim.color = Color(0.01, 0.015, 0.03, 0.78)
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	add_child(center)
	GameHud.keep_inside(center)
	var col := VBoxContainer.new()
	col.custom_minimum_size.x = PANEL_W
	col.add_theme_constant_override("separation", 18)
	center.add_child(col)

	# heading
	var head := VBoxContainer.new()
	head.add_theme_constant_override("separation", 2)
	col.add_child(head)
	var won: bool = d.get("won", false)   # the King just fell: this run can go on
	head.add_child(_text("VICTORY" if won else ("RUN OVER" if not d.get("won_before", false) else "RUN OVER   ·   THE KING FELL"), 15, accent, true, 6))
	head.add_child(_text(d.get("lose", "You fell."), 40, Color(0.96, 0.95, 0.92), true, 2))
	head.add_child(_text("%s   ·   %s" % [str(d.get("hero", "")).to_upper(), str(d.get("map", "")).to_upper()], 14, Color(0.62, 0.66, 0.72), false, 3))
	var place: int = d.get("place", -1)
	if place >= 0:
		var pill := _pill("NEW BEST RUN" if place == 0 else "#%d ON THE BOARD" % (place + 1), gold if place == 0 else accent)
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_child(pill)
		head.add_child(row)

	# the numbers
	var tiles := HBoxContainer.new()
	tiles.add_theme_constant_override("separation", 10)
	col.add_child(tiles)
	var t: int = d.get("time", 0)
	var stats := [["ROUND", d.get("round", 0), ""], ["KILLS", d.get("kills", 0), ""], ["LEVEL", d.get("level", 1), ""],
		["TIME", t, "time"]]
	if int(d.get("bosses", 0)) > 0:
		stats.append(["BOSSES", d.get("bosses", 0), ""])
	if won:
		var n: int = d.get("wins", 1)
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_child(_pill("YOUR FIRST WIN" if n <= 1 else "WIN NUMBER %d" % n, gold))
		head.add_child(row)
	for s in stats:
		tiles.add_child(_tile(s[0], int(s[1]), s[2] == "time"))

	# what you keep
	var keep := HBoxContainer.new()
	keep.alignment = BoxContainer.ALIGNMENT_CENTER
	keep.add_theme_constant_override("separation", 12)
	col.add_child(keep)
	keep.add_child(_reward("+%d SPORES" % int(d.get("spores", 0)), "%d saved for upgrades" % int(d.get("spores_total", 0)), Color(0.55, 1.0, 0.6)))
	if not Heroes.ALL_FREE:   # (the purse only buys heroes, and they're all free: see menus.gd hero_purse)
		keep.add_child(_reward("%d COINS BANKED" % int(d.get("banked", 0)), "Coin purse %d for heroes" % int(d.get("purse", 0)), gold))

	# high scores
	var board: Array = d.get("scores", [])
	if not board.is_empty():
		col.add_child(_board(board, place))

	if won:
		col.add_child(_text("The cave does not stop. Go on for as long as you can last, or take your win home.", 15, Color(0.8, 0.82, 0.86), false))
		if Net.is_host():
			col.add_child(_text("The next round waits for you. Ending the run ends it for your friends too.", 13, Color(0.62, 0.66, 0.72), false))
	# buttons
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 14)
	col.add_child(buttons)
	var joined: bool = Net.is_client() and not won   # (the host starts the next run: R / Start do nothing here)
	_play = _button("KEEP GOING", "", true) if won else _button("PLAY AGAIN", "" if joined else ("START" if get_tree().current_scene.get("using_pad") else "R"), true)
	# (not before the screen has faded in: jumping as you fell pressed Play again unseen)
	_play.pressed.connect(func(): if modulate.a > 0.6: play_again.emit())
	buttons.add_child(_play)
	var title := _button("END THE RUN" if won else "TITLE SCREEN", "", false)
	title.pressed.connect(func(): if modulate.a > 0.6: to_title.emit())
	buttons.add_child(title)
	if joined:   # say so on the button: main.gd's "Waiting for the host" banner is hidden behind this screen
		_play.pressed.connect(func():
			if modulate.a > 0.6:
				_play.text = "WAITING FOR HOST"
				_play.disabled = true
				title.grab_focus())
	_play.grab_focus.call_deferred()

	# fade and slide in
	modulate.a = 0.0
	var tw := create_tween().set_parallel(true)
	tw.tween_property(self, "modulate:a", 1.0, 0.45).set_delay(0.6)   # a beat to see the fall first

# ---------------- pieces ----------------
func _text(s: String, size: int, c: Color, use_bold: bool, spacing: int = 0) -> Label:
	var l := Label.new()
	l.text = s
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", c)
	if use_bold and bold != null:
		var f := FontVariation.new()
		f.base_font = bold
		f.spacing_glyph = spacing
		l.add_theme_font_override("font", f)
	elif spacing > 0:
		var f2 := FontVariation.new()
		f2.base_font = ThemeDB.fallback_font
		f2.spacing_glyph = spacing
		l.add_theme_font_override("font", f2)
	return l

func _box(bg: Color, border: Color, radius: int = 6) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(1)
	s.set_corner_radius_all(radius)
	s.content_margin_left = 16
	s.content_margin_right = 16
	s.content_margin_top = 10
	s.content_margin_bottom = 10
	return s

func _pill(s: String, c: Color) -> Control:
	var p := PanelContainer.new()
	var sb := _box(Color(c.darkened(0.75), 0.9), c, 12)
	sb.content_margin_top = 3
	sb.content_margin_bottom = 3
	p.add_theme_stylebox_override("panel", sb)
	p.add_child(_text(s, 13, c, true, 3))
	return p

## A stat: small label on top, big number that counts up
func _tile(label: String, value: int, is_time: bool) -> Control:
	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.add_theme_stylebox_override("panel", _box(Color(0.06, 0.075, 0.1, 0.92), Color(accent, 0.22)))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	p.add_child(v)
	v.add_child(_text(label, 12, Color(0.58, 0.62, 0.68), true, 3))
	var num := _text("0", 40, Color(0.97, 0.96, 0.93), true)
	v.add_child(num)
	var fmt := func(x: float) -> void:
		var n := roundi(x)
		num.text = "%d:%02d" % [n / 60, n % 60] if is_time else str(n)
	fmt.call(0.0)
	create_tween().tween_method(fmt, 0.0, float(value), 0.9).set_delay(0.7).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	return p

func _reward(big: String, small: String, c: Color) -> Control:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _box(Color(c.darkened(0.82), 0.85), Color(c, 0.4)))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	p.add_child(v)
	v.add_child(_text(big, 18, c, true, 1))
	v.add_child(_text(small, 12, Color(0.72, 0.75, 0.8), false))
	return p

func _board(list: Array, place: int) -> Control:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _box(Color(0.04, 0.05, 0.07, 0.9), Color(1, 1, 1, 0.08)))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	p.add_child(v)
	var cap := _text("HIGH SCORES", 12, Color(0.58, 0.62, 0.68), true, 3)
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	v.add_child(cap)
	var shown := mini(list.size(), 5)
	if place >= 5:   # your run made the board but not the top 5: show it as a 6th line
		shown = 5
	var rows := []
	for i in shown:
		rows.append(i)
	if place >= 5:
		rows.append(place)
	for i in rows:
		var e: Dictionary = list[i]
		var mine: bool = i == place
		var row := PanelContainer.new()
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(accent, 0.16) if mine else Color(0, 0, 0, 0)
		sb.border_color = accent
		sb.border_width_left = 3 if mine else 0
		sb.set_corner_radius_all(3)
		sb.content_margin_left = 10
		sb.content_margin_right = 10
		sb.content_margin_top = 2
		sb.content_margin_bottom = 2
		row.add_theme_stylebox_override("panel", sb)
		var h := HBoxContainer.new()
		row.add_child(h)
		var t := int(e.get("time", 0))
		var cells := ["%d" % (i + 1), "Round %d" % int(e.get("round", 0)), "%d kills" % int(e.get("kills", 0)),
			"Lv %d" % int(e.get("level", 1)) + ("   WON" if e.get("won", false) else ""), "%d:%02d" % [t / 60, t % 60], str(e.get("date", ""))]   # (was the map's name: there is one map now)
		var widths := [36, 110, 110, 118, 70, 0]
		for c in cells.size():
			var l := _text(cells[c], 15, (Color(0.97, 0.96, 0.92) if mine else Color(0.8, 0.82, 0.86)) if c > 0 else Color(0.5, 0.54, 0.6), mine)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
			if widths[c] > 0:
				l.custom_minimum_size.x = widths[c]
			else:
				l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
				l.add_theme_color_override("font_color", Color(0.5, 0.54, 0.6))
			h.add_child(l)
		v.add_child(row)
	return p

func _button(label: String, key: String, primary: bool) -> Button:
	var b := Button.new()
	b.text = label + ("    " + key if key != "" else "")
	b.custom_minimum_size = Vector2(220, 46)
	b.focus_mode = Control.FOCUS_ALL
	if bold != null:
		var f := FontVariation.new()
		f.base_font = bold
		f.spacing_glyph = 2
		b.add_theme_font_override("font", f)
	b.add_theme_font_size_override("font_size", 16)
	var c := accent if primary else Color(0.7, 0.74, 0.8)
	var normal := _box(Color(c.darkened(0.7), 0.9) if primary else Color(0.08, 0.09, 0.12, 0.9), Color(c, 0.6))
	var hover := _box(Color(c.darkened(0.5), 0.95), c)
	hover.set_border_width_all(2)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("focus", hover)
	b.add_theme_stylebox_override("pressed", hover)
	b.add_theme_color_override("font_color", c.lightened(0.3))
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_focus_color", Color.WHITE)
	b.mouse_entered.connect(b.grab_focus)
	return b
