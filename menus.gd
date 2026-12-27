class_name GameMenus
extends CanvasLayer
## Title screen, pause menu (Esc), settings (with the keys and buttons, binds.gd) and credits screens.
## main.gd creates this and calls setup(self). Everything here keeps running while
## the game is paused. Settings are stored by settings.gd.

const TITLE := "ROTBORN"

var main: Node   # main.gd (needs: hud, menu, player, scenery, game_over, round_num)
var root: Control
var dim: ColorRect
var title_panel: Control
var pause_panel: Control
var settings_panel: Control
var credits_panel: Control
var upgrades_panel: Control
var upgrades_list: VBoxContainer
var upgrades_back: Button
var upgrades_title_btn: Button
var heroes_panel: Control
var coop_panel: Control      # Play together: host or join an online game (net.gd)
var coop_status: Label
var coop_address: LineEdit
var coop_name: LineEdit
var hero_preview: ModelPreview
var hero_list: VBoxContainer
var hero_info: RichTextLabel
var hero_look_label: Label
var hero_action: Button
var hero_purse: Label
var hero_sel := "delver"
var stack: Array = []        # open screens, top one is shown
var first_focus := {}        # screen -> control that gets keyboard focus
var on_title := false
var pause_stats: Label
var fps_label: Label
var show_fps := false

# settings widgets that need refreshing when the screen opens
var w := {}

const META_CARD := preload("res://meta_card.gd")
const UI := preload("res://mush_ui.gd")
const BINDS := preload("res://binds.gd")
const SAFE_CFG := preload("res://safe_cfg.gd")
const CREDITS := preload("res://credits.gd")
const OSK := preload("res://osk.gd")
var screens: Array = []      # every panel (_screen adds itself)
func setup(m: Node) -> void:
	main = m
	layer = 10   # above the HUD and the upgrade menu
	process_mode = Node.PROCESS_MODE_ALWAYS
	root = Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = _make_theme()
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	dim = ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.visible = false
	root.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_build_settings()
	_build_credits()
	_build_osk()
	_build_upgrades()
	_build_heroes()
	_build_coop()
	_build_lobby()
	_build_title()
	_build_pause()
	for b in root.find_children("*", "BaseButton", true, false):   # (lists made later wire their own)
		Sfx.wire(b)

	fps_label = Label.new()
	fps_label.add_theme_font_size_override("font_size", 18)
	fps_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	fps_label.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	root.add_child(fps_label)
	fps_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	fps_label.position += Vector2(-12, 8)
	show_fps = Settings.get_value("show_fps")

func is_open() -> bool:
	return not stack.is_empty()

# ---------------- Opening and closing ----------------
func show_title() -> void:
	on_title = true
	main.hud.visible = false
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	dim.hide()
	stack = [title_panel]
	_show(title_panel)
	_start_title_scene()
	Sfx.set_mood("title")
	if Engine.has_meta("open_upgrades"):   # from the end screen's Upgrades button
		Engine.remove_meta("open_upgrades")
		_skip_intro()
		_refresh_upgrades()
		_push(upgrades_panel)

func open_pause() -> void:
	if on_title or is_open() or main.game_over:
		return
	var p = main.player
	pause_stats.text = "Round %d    Level %d    Kills %d    Coins %d" % [main.round_num, p.level, p.kills, p.coins]
	if Net.is_host():   # where friends connect (net.gd, with the UPnP result)
		pause_stats.text += "\n\n" + Net.status
	if main.can_pause():   # alone: the game stops. With teammates it goes on (your hero stands still).
		get_tree().paused = true
	else:
		pause_stats.text += "\nThe game keeps going while this menu is open."
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	dim.color = Color(0, 0, 0, 0.6)
	dim.show()
	pause_again.visible = not Net.online()   # (with friends the host starts the next one, after this one)
	stack = [pause_panel]
	_show(pause_panel)

func resume() -> void:
	stack.clear()
	_hide_all()
	dim.hide()
	if main.menu.visible:
		main.hud.focus_cards()   # (the pause menu had the keys / controller)
		return   # an upgrade menu is still waiting, leave the game paused
	get_tree().paused = false
	main.player.hush = 2   # (B closes the menu, and it's a move too)
	if not main.game_over:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

var _left_at := {}   # screen -> the button a deeper screen was opened from (2026-12-23: B back put you on the first one again)
func _push(screen: Control) -> void:
	if not stack.is_empty():
		_left_at[stack.back()] = get_viewport().gui_get_focus_owner()
	stack.append(screen)
	_left_at.erase(screen)
	_show(screen)

func _back() -> void:
	var leaving_lobby: bool = not stack.is_empty() and stack.back() == lobby_panel and Net.in_lobby
	if not stack.is_empty() and stack.back() == coop_panel and Net.online():   # still trying to join: stop (a solo run would wait for that host)
		leaving_lobby = true
	stack.pop_back()
	if leaving_lobby:   # leaving the lobby: stop hosting, or leave the host's lobby
		Net.leave()
	if stack.is_empty():
		resume()
	else:
		_show(stack.back())
	Sfx.ui("back")

func _show(screen: Control) -> void:
	_hide_all()
	_listen_stop()
	if screen == settings_panel:
		_sync_settings()
	if screen == lobby_panel:
		Net.lobby_update_me()   # (back from Heroes: tell the others the new pick)
		_refresh_lobby()
	screen.show()
	_arrive(screen)
	Sfx.ui("open")
	var was = _left_at.get(screen)
	if is_instance_valid(was) and was.is_visible_in_tree() and not (was is BaseButton and was.disabled):
		was.grab_focus.call_deferred()
	elif first_focus.has(screen):
		first_focus[screen].grab_focus.call_deferred()

## A panel grows the last bit into place
var _arrive_tw: Tween
func _arrive(screen: Control) -> void:
	if screen == title_panel:
		return
	if _arrive_tw != null:
		_arrive_tw.custom_step(1.0)   # (to its end)
	var inner: Control = screen.get_child(0)
	inner.pivot_offset = inner.size * 0.5
	_arrive_tw = create_tween().set_parallel(true).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_arrive_tw.tween_property(screen, "modulate:a", 1.0, 0.12).from(0.0)
	_arrive_tw.tween_property(inner, "scale", Vector2.ONE, 0.16).from(Vector2(0.96, 0.96))

func _hide_all() -> void:
	for s in screens:
		s.hide()

## Intro: any key, button or click skips to the glide into the menu (and is used up, so Enter
## can't press a hidden button)
func _input(event: InputEvent) -> void:
	if BINDS.see(event):
		_device_changed()
	if _listen_hears(event):
		get_viewport().set_input_as_handled()
		return
	if _pad_helpers(event):
		get_viewport().set_input_as_handled()
		return
	if _intro < 0.0 or _intro >= _intro_hold():
		return
	if (event is InputEventKey or event is InputEventJoypadButton) and event.pressed:
		get_viewport().set_input_as_handled()
		_skip_intro()

## From keyboard and mouse to a controller or back: everything that names a button says the other one
func _device_changed() -> void:
	_sync_binds()
	if heroes_panel != null and heroes_panel.visible:
		_hero_text()

## The mouse arrow is only there while the mouse is what you use
func _mouse_arrow() -> void:
	if not (is_open() or main.menu.visible or main.game_over) or main.board.is_open():
		return
	var want := Input.MOUSE_MODE_HIDDEN if BINDS.pad else Input.MOUSE_MODE_VISIBLE
	if Input.mouse_mode != want and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = want

## Controller: LB / RB turn the settings pages, A on a text box opens the keyboard on screen, and if nothing is
## picked (a click beside the buttons) the first move picks something again
func _pad_helpers(event: InputEvent) -> bool:
	if not is_open() or not get_viewport().get_embedded_subwindows().is_empty():   # (an open drop-down has the keys)
		return false
	var owner := get_viewport().gui_get_focus_owner()
	if event is InputEventJoypadButton and event.pressed:
		if osk_panel.visible and osk.pad(event):
			return true
		if settings_panel.visible and event.button_index in [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER]:
			_turn_page(1 if event.button_index == JOY_BUTTON_RIGHT_SHOULDER else -1)
			return true
		if event.button_index == JOY_BUTTON_A and owner is LineEdit:
			osk.open(owner)
			_push(osk_panel)
			return true
	if credits_panel.visible and (event.is_action_pressed("ui_up", true) or event.is_action_pressed("ui_down", true)):
		var bar := credits_text.get_v_scroll_bar()
		bar.value += 60.0 if event.is_action("ui_down") else -60.0
		return true
	if owner == null and first_focus.has(stack.back()):
		for a in ["ui_up", "ui_down", "ui_left", "ui_right", "ui_accept"]:
			if event.is_action_pressed(a):
				first_focus[stack.back()].grab_focus()
				return true
	return false

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_F11:   # (here too: main.gd's F11 sleeps while the game is paused, so it did nothing in menus)
			Settings.toggle_fullscreen()
			get_viewport().set_input_as_handled()
		if (event.physical_keycode == KEY_F11 or event.is_action("music")) and settings_panel.visible:   # (M: sfx.gd switches the music)
			_sync_settings.call_deferred()
	# In a run only "pause" (Esc / Start) opens the pause menu: the controller's B button is
	# ui_cancel too, and it's also a move in the game. In menus, B / Esc / Start all go back.
	var pause: bool = event.is_action_pressed("pause")
	if stack.is_empty():
		if pause and not main.game_over:   # (run over: Start is Play again, main.gd; it was swallowed here)
			get_viewport().set_input_as_handled()
			if not main.entrance.active:   # (it came up afterwards, over the fight)
				open_pause()
		return
	if not (pause or event.is_action_pressed("ui_cancel")):
		return
	get_viewport().set_input_as_handled()
	if stack.size() > 1:
		_back()
	elif not on_title:
		resume()

func _notification(what: int) -> void:
	# Pause automatically when the window loses focus mid-run. Not with teammates (online, or
	# test bots): nothing pauses for anyone there, so alt-tabbing (say while you're down and
	# spectating) leaves the game as it is instead of opening the pause menu over it.
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and main != null and not main.game_over:
		if main.can_pause():
			open_pause()
	elif what == NOTIFICATION_WM_CLOSE_REQUEST and main != null:   # the window's X or Alt+F4 in the middle of a run pays out like Quit does
		main.quit_payout()

func _process(_delta: float) -> void:
	if on_title:
		_title_tick(_delta)
	_mouse_arrow()
	fps_label.visible = show_fps
	if show_fps:
		fps_label.text = "%d FPS" % Engine.get_frames_per_second()

# ---------------- Actions ----------------
func _on_play() -> void:
	on_title = false
	_end_title_scene()
	Sfx.set_mood("run")
	stack.clear()
	_hide_all()
	dim.hide()
	main.hud.visible = true
	Engine.set_meta("skip_title", true)   # restarts (R, T) go straight into a run
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	Sfx.play("round_start")

func _reload(to_title: bool) -> void:
	if to_title and Net.online():   # back to the title: stop hosting, or leave the host's game
		Net.leave()
	Engine.set_meta("skip_title", not to_title)
	get_tree().paused = false
	Engine.time_scale = 1.0
	get_tree().reload_current_scene()

# ---------------- Screens ----------------
## A centered panel with a heading. Returns [screen, column] so buttons can be added.
func _screen(heading: String, with_panel: bool = true, pad: int = 28) -> Array:
	var center := CenterContainer.new()
	center.visible = false
	root.add_child(center)
	screens.append(center)
	GameHud.keep_inside(center)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	if with_panel:
		var panel := PanelContainer.new()
		center.add_child(panel)
		var margin := MarginContainer.new()
		for side in ["left", "right", "top", "bottom"]:
			margin.add_theme_constant_override("margin_" + side, pad if side in ["top", "bottom"] else 28)
		panel.add_child(margin)
		margin.add_child(col)
		_vines(panel)
	else:
		center.add_child(col)
	if heading != "":
		var h := Label.new()
		h.text = heading
		h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		h.add_theme_font_override("font", UI.font())
		h.add_theme_font_size_override("font_size", 34)
		h.add_theme_color_override("font_color", Color(0.56, 0.8, 0.36).lightened(0.3))
		col.add_child(h)
	return [center, col]

## The mossy panel with vines growing over its edge (every menu, 2026-12-22)
func _vines(panel: PanelContainer) -> void:
	var skin := _box(Color(0.03, 0.05, 0.028, 0.93), Color(0.3, 0.46, 0.2), 2, 0)
	skin.set_corner_radius_all(18)
	skin.shadow_color = Color(0, 0, 0, 0.6)
	skin.shadow_size = 24
	panel.add_theme_stylebox_override("panel", skin)
	var frame: Control = LOBBY_UI.new()
	frame.mode = "frame"
	panel.add_child(frame)   # (over the panel edge)

func _button(col: Container, text: String, action: Callable, screen: Control = null) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(320, 48)
	b.add_theme_font_override("font", UI.font())
	b.pressed.connect(action)
	col.add_child(b)
	if screen != null and not first_focus.has(screen):
		first_focus[screen] = b
	_one_pick.call_deferred(b)   # (deferred: once its styles are set)
	return b

## One highlighted button at a time (2026-12-22): the mouse and the keys / controller used to
## light up a button each. Moving the mouse onto a button now picks it (gives it focus), and
## only the picked one wears the hover look, wherever the mouse is resting.
func _one_pick(b) -> void:
	if not is_instance_valid(b) or b.has_meta("one_pick"):
		return
	b.set_meta("one_pick", true)
	var plain: StyleBox = b.get_theme_stylebox("normal")
	var lit: StyleBox = b.get_theme_stylebox("hover")
	var plain_font: Color = b.get_theme_color("font_color")
	var lit_font: Color = b.get_theme_color("font_focus_color")
	var dress := func(on: bool):
		b.add_theme_stylebox_override("normal", lit if on else plain)
		b.add_theme_stylebox_override("hover", lit if on else plain)
		b.add_theme_color_override("font_color", lit_font if on else plain_font)
		b.add_theme_color_override("font_hover_color", lit_font if on else plain_font)
	b.focus_entered.connect(dress.bind(true))
	b.focus_exited.connect(dress.bind(false))
	b.gui_input.connect(func(ev: InputEvent):   # (real mouse movement only, so a resting mouse never steals the pick from the keys)
		if ev is InputEventMouseMotion and ev.relative != Vector2.ZERO and not b.disabled and not b.has_focus():
			if not (get_viewport().gui_get_focus_owner() is LineEdit):   # (not while typing a name or address)
				b.grab_focus())
	dress.call(b.has_focus())

func _build_title() -> void:
	# Left-aligned menu over a slow cinematic camera (see _title_tick), with a dark
	# gradient on the left for the text, letterbox bars, drifting spores and a
	# breathing glow on the logo.
	title_panel = Control.new()
	title_panel.visible = false
	screens.append(title_panel)
	title_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(title_panel)
	title_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var ver := Label.new()   # build version (set by the release workflow from the git tag)
	var vs := str(ProjectSettings.get_setting("application/config/version", "dev"))
	ver.text = "dev build" if vs == "dev" else "v" + vs
	ver.z_index = 10   # (over the letterbox bars added below)
	ver.add_theme_font_size_override("font_size", 14)
	ver.modulate = Color(1, 1, 1, 0.45)
	ver.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_panel.add_child(ver)
	ver.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 14)
	ver.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	ver.grow_vertical = Control.GROW_DIRECTION_BEGIN

	var shade := TextureRect.new()   # black on the left fading out by the middle of the screen
	var g := Gradient.new()
	g.set_color(0, Color(0, 0, 0, 0.85))
	g.set_color(1, Color(0, 0, 0, 0.0))
	g.add_point(0.45, Color(0, 0, 0, 0.55))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill_to = Vector2(0.75, 0.0)
	gt.width = 256
	gt.height = 4
	shade.texture = gt
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_panel.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for top in [true, false]:   # letterbox bars
		var bar := ColorRect.new()
		bar.color = Color(0, 0, 0, 0.92)
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		title_panel.add_child(bar)
		bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE if top else Control.PRESET_BOTTOM_WIDE)
		bar.custom_minimum_size = Vector2(0, 54)
		if not top:
			bar.offset_top = -54
	var hang: Control = FUNGAL_UI.new()   # vines hanging from the top bar (fungal_ui.gd)
	hang.mode = "hang"
	_title_hang = hang
	title_panel.add_child(hang)
	hang.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	hang.offset_top = 52
	hang.offset_bottom = 160

	var spores := CPUParticles2D.new()   # slow glowing motes drifting up the screen
	spores.amount = 60
	spores.lifetime = 9.0
	spores.preprocess = 9.0
	spores.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	spores.emission_rect_extents = Vector2(1100, 20)
	spores.position = Vector2(960, 1120)
	spores.direction = Vector2(0, -1)
	spores.spread = 25.0
	spores.gravity = Vector2(6, -4)
	spores.initial_velocity_min = 40.0
	spores.initial_velocity_max = 110.0
	spores.texture = Gfx.dot_texture()   # 32 px soft dot (was a hard 1 px square scaled up)
	spores.scale_amount_min = 0.15
	spores.scale_amount_max = 0.45
	var sg := Gradient.new()
	sg.set_color(0, Color(1, 1, 1, 0))
	sg.set_color(1, Color(1, 1, 1, 0))
	sg.add_point(0.2, Color(1, 1, 1, 0.8))
	sg.add_point(0.8, Color(1, 1, 1, 0.5))
	spores.color_ramp = sg
	spores.color = DungeonTheme.c("motes").lightened(0.2)
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	spores.material = mat
	title_panel.add_child(spores)
	title_panel.resized.connect(func():
		spores.position = Vector2(title_panel.size.x * 0.5, title_panel.size.y + 20)
		spores.emission_rect_extents = Vector2(title_panel.size.x * 0.6, 20))

	# The column is placed by hand (_fit_title) and scaled down when the window is too
	# short for it, so the menu always fits whatever the window size.
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	title_panel.add_child(col)
	_title_col = col
	title_panel.resized.connect(_fit_title)
	col.minimum_size_changed.connect(_fit_title)

	var accent: Color = Color(0.56, 0.8, 0.36).lightened(0.25)   # mossy green (2026-12-21)
	_title_logo = ROT_LOGO.new()
	_title_logo.small(400.0)
	_title_logo.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	col.add_child(_title_logo)
	var sub := Label.new()
	sub.text = "How many rounds can you last?"
	sub.add_theme_font_size_override("font_size", 22)
	sub.add_theme_color_override("font_color", Color(0.85, 0.82, 0.78))
	sub.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	sub.add_theme_constant_override("outline_size", 8)
	col.add_child(sub)
	var best := HighScores.best()
	var best_label := Label.new()
	best_label.text = ("Best run:  " + HighScores.format(best)) if not best.is_empty() else "No runs yet"
	best_label.add_theme_font_size_override("font_size", 18)
	best_label.add_theme_color_override("font_color", DungeonTheme.c("coin"))
	best_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	best_label.add_theme_constant_override("outline_size", 6)
	col.add_child(best_label)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 16)
	col.add_child(gap)
	var row := HBoxContainer.new()   # a vine runs down beside the buttons (fungal_ui.gd "rail")
	row.add_theme_constant_override("separation", 6)
	row.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	col.add_child(row)
	var rail: Control = FUNGAL_UI.new()
	rail.mode = "rail"
	rail.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_child(rail)
	var buttons := VBoxContainer.new()
	buttons.add_theme_constant_override("separation", 8)
	buttons.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	row.add_child(buttons)
	# Play solo opens the hero screen (2026-12-20: it was a separate "Heroes" button): read about
	# each hero, change their look, see your best with them, then start the run from there
	_button(buttons, "Play solo", _open_heroes, title_panel)
	_button(buttons, "Play together (online)", func(): _push(coop_panel))
	upgrades_title_btn = _button(buttons, "Upgrades (%d spores)" % Meta.spores(), func():
		_refresh_upgrades()
		_push(upgrades_panel))
	# (2026-12-21: no Dungeon picker any more: every run starts in the Fungal Caverns and stays there)
	_button(buttons, "Settings", func(): _push(settings_panel))
	_button(buttons, "Controls", _open_controls)
	_button(buttons, "Credits", _open_credits)
	if main.DEV_TOOLS.enabled():   # (not in release exports)
		_button(buttons, "Testing tools", func(): main.dev.open(true))   # dev_tools.gd (F1 or ` in a run)
	_button(buttons, "Quit", get_tree().quit)
	_trouble = Label.new()   # a damaged save: say so, once (safe_cfg.gd)
	_trouble.add_theme_font_size_override("font_size", 15)
	_trouble.add_theme_color_override("font_color", Color(1.0, 0.78, 0.5))
	_trouble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_trouble.z_index = 10
	title_panel.add_child(_trouble)
	_trouble.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, 16)
	_trouble.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_trouble.text = _trouble_text()
	rail.buttons = buttons.get_children()
	for b in buttons.get_children():   # mossy panels, and the picked one nudges right (_one_pick)
		var btn: Button = b
		_moss_button(btn)
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.focus_entered.connect(func(): _nudge(btn, true))
		btn.focus_exited.connect(func(): _nudge(btn, false))

var _trouble: Label
const SAVE_NAMES := {"settings.cfg": "settings", "highscores.cfg": "high scores", "heroes.cfg": "heroes", "meta.cfg": "spores and upgrades", "player.cfg": "player name"}
func _trouble_text() -> String:
	var out: Array = []
	for t in SAFE_CFG.trouble:
		var what: String = SAVE_NAMES.get(t[0], t[0])
		out.append(("Your saved %s were damaged. The last good copy is back in place." if t[1] else "Your saved %s could not be read, so they start fresh. The old file is kept.") % what)
	return "\n".join(out)

var _title_col: VBoxContainer
var _title_hang: Control
var _title_logo: Control
var _title_cam: Camera3D
var _title_t := 0.0

## Keep the title menu inside the window: centered vertically between the letterbox
## bars, shrunk to fit when the window is short (it never grows past full size).
func _fit_title() -> void:
	if _title_col == null or title_panel == null:
		return
	var view := title_panel.size
	if view.y < 10.0:
		return
	var need := _title_col.get_combined_minimum_size()
	var bars := 54.0
	var room := view.y - bars * 2.0 - 24.0
	var k := clampf(room / maxf(need.y, 1.0), 0.4, 1.0)
	_title_col.size = need
	_title_col.scale = Vector2(k, k)
	var left := clampf(view.x * 0.08, 24.0, 110.0)
	_title_col.position = Vector2(left, maxf(bars + 12.0, (view.y - need.y * k) * 0.5))
	_title_hang.clear = Vector2(left - 30.0, left + _title_logo.custom_minimum_size.x * k + 30.0)   # (none in front of the logo)

const FUNGAL_UI := preload("res://fungal_ui.gd")
const ROT_LOGO := preload("res://rot_logo.gd")

## Title buttons: dark bark-green panels with a moss edge on the left that brightens and
## thickens when hovered or focused
func _moss_button(b: Button) -> void:
	var moss := Color(0.56, 0.8, 0.36)
	var mk := func(bg: Color, edge: Color, left: int) -> StyleBoxFlat:
		var sb := StyleBoxFlat.new()
		sb.bg_color = bg
		sb.border_color = edge
		sb.border_width_left = left
		sb.border_width_bottom = 1
		sb.set_corner_radius_all(3)
		sb.corner_radius_top_left = 0
		sb.corner_radius_bottom_left = 0
		sb.content_margin_left = 14 + left
		sb.content_margin_right = 14
		return sb
	b.add_theme_stylebox_override("normal", mk.call(Color(0.04, 0.07, 0.035, 0.78), Color(moss, 0.45), 3))
	b.add_theme_stylebox_override("hover", mk.call(Color(0.08, 0.15, 0.06, 0.92), moss, 6))
	b.add_theme_stylebox_override("focus", mk.call(Color(0.08, 0.15, 0.06, 0.92), moss.lightened(0.25), 6))
	b.add_theme_stylebox_override("pressed", mk.call(Color(0.12, 0.22, 0.08, 0.95), moss.lightened(0.4), 6))
	b.add_theme_color_override("font_color", Color(0.88, 0.92, 0.82))
	b.add_theme_color_override("font_hover_color", moss.lightened(0.5))
	b.add_theme_color_override("font_focus_color", moss.lightened(0.5))

func _nudge(b: Button, on: bool) -> void:
	var tw := b.create_tween()
	tw.tween_property(b, "position:x", 14.0 if on else 0.0, 0.12).set_trans(Tween.TRANS_QUAD)

## Title background: a camera that circles the hero slowly with a little drift, while
## the hero idles (its animation keeps running although the game is paused).
func _start_title_scene() -> void:
	var p = main.player
	if p == null:
		return
	if _title_cam == null:
		_title_cam = Camera3D.new()
		CharLight.follow(_title_cam)
		_title_cam.fov = 50.0
		_title_cam.process_mode = Node.PROCESS_MODE_ALWAYS
		main.add_child(_title_cam)
	_title_cam.current = true
	if p.model != null:
		p.model.process_mode = Node.PROCESS_MODE_ALWAYS
	_bare.call_deferred(p)
	_build_title_stage(p)
	_title_t = 0.0
	_title_tick(0.0)
	_fit_title.call_deferred()
	title_panel.modulate.a = 0.0   # fade the menu in
	if not Engine.has_meta("intro_seen"):   # first title of this launch: the intro (below) first
		Engine.set_meta("intro_seen", true)
		_begin_intro()
		return
	var tw := title_panel.create_tween()
	tw.tween_interval(0.3)
	tw.tween_property(title_panel, "modulate:a", 1.0, 1.2)

## The hero without the outline of the game: this close it is a thick glowing edge. (Late: player.gd puts it on late too)
func _bare(p) -> void:
	if on_title and is_instance_valid(p):
		for c in p.body.find_children("*", "MeshInstance3D", true, false):
			c.material_overlay = null

func _end_title_scene() -> void:
	if _intro_layer != null:   # (play pressed mid-intro)
		_intro_layer.queue_free()
		_intro_layer = null
		_intro_logo = null
		_title_logo.modulate.a = 1.0
	_intro = -1.0
	var p = main.player
	if p != null:
		p.cam.current = true
		p.apply_outline(float(Settings.get_value("outline_strength")) > 0.0)
		if p.model != null:
			p.model.process_mode = Node.PROCESS_MODE_INHERIT
	if _title_cam != null:
		_title_cam.queue_free()
		_title_cam = null
	if _stage != null:
		_stage.queue_free()
		_stage = null
		_stage_heroes.clear()
		if p != null:
			p.body.rotation.y = _stage_old_yaw

func _title_tick(delta: float) -> void:
	if _title_cam == null or not is_instance_valid(main.player):
		return
	_title_t += delta
	var focus: Vector3 = main.player.global_position + Vector3(0, 1.35, 0)
	# (2026-12-21) a slow cinematic drift in front of the stage, never round the back of it:
	# swings ±20 degrees, pushes in and out, rises and falls
	var a := _stage_yaw + 0.35 * sin(_title_t * 0.06)
	var r := 6.4 + 0.9 * sin(_title_t * 0.09 + 0.6)
	var h := 0.9 + 0.5 * sin(_title_t * 0.071 + 1.0)
	var fwd := Vector3(sin(a), 0, cos(a))
	_title_cam.global_position = focus + fwd * r + Vector3(0, h, 0)
	# frame the hero right of center so the menu on the left has room
	var left := fwd.cross(Vector3.UP).normalized()
	_title_cam.look_at(focus + left * 1.7 + Vector3(0, 0.6, 0), Vector3.UP)
	_title_cam.fov = 46.0 + 2.0 * sin(_title_t * 0.17)
	if _intro >= 0.0:
		_intro_tick(delta)
	_stage_tick(delta)

# ---------------- Intro (2026-12-21) ----------------
# The first time the title comes up in a launch: the loading screen's mushroom gets its crown and its word
# (rot_logo.gd pose), stands a moment, then the flat ground behind it clears onto the cover shot (the heroes
# under the archway), and the logo goes to its place on the menu while the camera glides to the usual drift.
# Any key or click hurries it along.
const INTRO_BLEND := 2.0
const INTRO_RUSH := 5.0     # times as fast once a key is pressed
var _intro_rush := false
var _intro_landed := false
func _intro_hold() -> float:
	return ROT_LOGO.READY[ROT_LOGO.intro] + ROT_LOGO.HOLD
var _intro := -1.0
var _intro_layer: Control
var _intro_logo: Control

func _begin_intro() -> void:
	_intro = 0.0
	_intro_rush = false
	_intro_landed = false
	_intro_layer = Control.new()
	_intro_layer.mouse_filter = Control.MOUSE_FILTER_STOP   # (clicks skip instead of pressing hidden buttons)
	root.add_child(_intro_layer)
	_intro_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_intro_layer.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed:
			_skip_intro())
	_intro_logo = ROT_LOGO.cover()
	_intro_layer.add_child(_intro_logo)
	_title_logo.modulate.a = 0.0   # (this one lands on it)

## k: how far it has gone from the middle of the screen (0) to its place on the menu (1)
func _place_intro_logo(k: float) -> void:
	var from: float = ROT_LOGO.fit(_intro_logo.size) * (1.0 + 0.03 * clampf(_intro / _intro_hold(), 0.0, 1.0))   # (it comes a little closer all the while)
	var there := _title_logo.get_global_transform()
	_intro_logo.one = lerpf(from, _title_logo.one * there.get_scale().x, k)
	_intro_logo.mid = (_intro_logo.size * 0.5).lerp(_intro_logo.get_global_transform().affine_inverse() * (there * (_title_logo.size * 0.5)), k)

func _skip_intro() -> void:
	if _intro >= 0.0 and _intro < _intro_hold():
		_intro_rush = true

## Runs after _title_tick has put the camera on its usual drift: blends from the cover shot to it
func _intro_tick(delta: float) -> void:
	if is_instance_valid(main.WARMUP.covering):   # (nobody can see it yet)
		delta = 0.0
	var hold := _intro_hold()
	_intro += minf(delta, 0.05) * (INTRO_RUSH if _intro_rush and _intro < hold else 1.0)
	var p = main.player
	var fwd := Vector3(sin(_stage_yaw), 0, cos(_stage_yaw))
	var hp: Vector3 = p.global_position
	var push := clampf(_intro / (hold + INTRO_BLEND), 0.0, 1.0)
	var cover := Transform3D(Basis(), hp + fwd * lerpf(6.3, 5.4, push) + Vector3(0, 1.1, 0))
	cover = cover.looking_at(hp + Vector3(0, 2.3, 0), Vector3.UP)
	var k := smoothstep(hold + 0.15, hold + INTRO_BLEND, _intro)
	var drift_xf := _title_cam.global_transform
	_title_cam.global_transform = cover.interpolate_with(drift_xf, k)
	_title_cam.fov = lerpf(48.0, _title_cam.fov, k)
	_intro_logo.state = ROT_LOGO.pose(ROT_LOGO.intro, _intro)
	_intro_logo.state["tip"] = 1.0 - smoothstep(0.0, 0.3, _intro)
	_intro_logo.backdrop = 1.0 - smoothstep(hold, hold + INTRO_BLEND * 0.7, _intro)
	_place_intro_logo(smoothstep(hold + 0.1, hold + INTRO_BLEND * 0.75, _intro))
	_intro_logo.queue_redraw()
	if ROT_LOGO.intro == "crowning" and not _intro_landed and _intro >= ROT_LOGO.LANDS:
		_intro_landed = true
		Sfx.play("hit", -9.0, 0.55)
		Sfx.play("coin", -13.0, 0.7)
	title_panel.modulate.a = smoothstep(hold + INTRO_BLEND * 0.65, hold + INTRO_BLEND, _intro)
	if _intro >= hold:
		_intro_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _intro >= hold + INTRO_BLEND:
		_intro = -1.0
		title_panel.modulate.a = 1.0
		_title_logo.modulate.a = 1.0
		_intro_layer.queue_free()
		_intro_layer = null
		_intro_logo = null

# ---------------- Title stage (2026-12-21) ----------------
# A first impression: the hero stands in a glowing rune circle at the foot of a pillared hall,
# a grand archway behind them with banners and braziers, three more heroes posed round them
# (they swing their weapons now and then), spores drifting through a shaft of light, and the
# beacon tower glowing far off through the arch. Built round the hero; gone when play starts.
var _stage: Node3D
var _stage_heroes: Array = []
var _stage_yaw := 0.0       # the direction the camera looks from (hero -> camera)
var _stage_old_yaw := 0.0
var _stage_swing := 2.5
var _flames: Array = []
const STAGE_STONE := Color(0.5, 0.47, 0.42)
const STAGE_TRIM := Color(0.95, 0.72, 0.32)

func _build_title_stage(p) -> void:
	if _stage != null:
		_stage.queue_free()
	_stage_heroes.clear()
	_flames.clear()
	var at: Vector3 = p.global_position
	var back: Vector3 = Vector3(0, 0, -20) - at   # behind the hero: toward the beacon tower
	back.y = 0.0
	if back.length() < 6.0:
		back = Vector3(0, 0, -1)
	back = back.normalized()
	_stage_yaw = atan2(-back.x, -back.z)
	_stage = Node3D.new()
	_stage.process_mode = Node.PROCESS_MODE_ALWAYS
	main.add_child(_stage)
	_stage.global_position = Vector3(at.x, at.y, at.z)
	_stage.rotation.y = _stage_yaw   # local +Z points at the camera, -Z into the hall
	_stage_old_yaw = p.body.rotation.y
	p.body.rotation.y = _stage_yaw   # the hero faces the camera
	var glow := Color(0.56, 0.8, 0.36)
	# a rune circle round the hero
	for k in 3:
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 1.25 + k * 0.45
		tm.outer_radius = tm.inner_radius + (0.06 if k != 1 else 0.03)
		tm.rings = 48
		ring.mesh = tm
		ring.position.y = 0.03
		ring.scale.y = 0.15
		ring.material_override = _glow_mat(glow if k != 1 else STAGE_TRIM, 1.1)
		_stage.add_child(ring)
	for k in 12:   # rune marks between the rings
		var a := k * TAU / 12.0
		var mk := _sbox(Vector3(0.08, 0.02, 0.28), Vector3(cos(a) * 1.92, 0.035, sin(a) * 1.92), _glow_mat(glow, 1.0))
		mk.rotation.y = -a
		_stage.add_child(mk)
	# the hall: flagstone floor, three pairs of pillars, the archway at the back
	# (no floor slab of its own: it stood 6 cm proud and swallowed the hero's feet; the hall
	# stands on the map's cobbles)
	for z: float in [-1.5, -5.0, -8.5]:
		for sx: float in [-1.0, 1.0]:
			_pillar(Vector3(sx * 4.2, 0, z), 6.2)
	var arch_z := -6.0
	for sx: float in [-1.0, 1.0]:   # the archway's own piers
		_stage.add_child(_sbox(Vector3(1.3, 5.4, 1.3), Vector3(sx * 2.7, 2.7, arch_z), _stone()))
		_stage.add_child(_sbox(Vector3(1.6, 0.35, 1.6), Vector3(sx * 2.7, 5.55, arch_z), _stone()))
		_stage.add_child(_sbox(Vector3(1.6, 0.5, 1.6), Vector3(sx * 2.7, 0.25, arch_z), _stone()))
		var banner := _sbox(Vector3(1.0, 3.2, 0.06), Vector3(sx * 2.7, 3.4, arch_z + 0.7), Gfx.material(Color(0.16, 0.3, 0.12), false))
		_stage.add_child(banner)   # mossy banners with a gold border and a cap sigil
		_stage.add_child(_sbox(Vector3(1.08, 0.1, 0.07), Vector3(sx * 2.7, 4.98, arch_z + 0.7), _glow_mat(STAGE_TRIM, 0.6)))
		_stage.add_child(_sbox(Vector3(0.1, 3.2, 0.07), Vector3(sx * 2.7 - 0.5, 3.4, arch_z + 0.71), _glow_mat(STAGE_TRIM, 0.4)))
		_stage.add_child(_sbox(Vector3(0.1, 3.2, 0.07), Vector3(sx * 2.7 + 0.5, 3.4, arch_z + 0.71), _glow_mat(STAGE_TRIM, 0.4)))
		var sig := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.32
		sm.height = 0.32
		sm.is_hemisphere = true
		sig.mesh = sm
		sig.material_override = _glow_mat(STAGE_TRIM, 1.2)
		sig.position = Vector3(sx * 2.7, 3.9, arch_z + 0.74)
		sig.rotation.x = PI * 0.5
		sig.scale = Vector3(1.0, 0.3, 0.7)
		_stage.add_child(sig)
		_stage.add_child(_sbox(Vector3(0.12, 0.4, 0.07), Vector3(sx * 2.7, 3.55, arch_z + 0.74), _glow_mat(STAGE_TRIM, 1.0)))
	var n := 13
	for i in n:   # the arch: wedge stones on a half circle, a glowing keystone
		var a := PI * (i + 0.5) / n
		var w := _sbox(Vector3(0.75, 0.55, 1.3), Vector3(cos(a) * 2.7, 5.7 + sin(a) * 2.2, arch_z), _stone() if i != n / 2 else _glow_mat(glow, 1.4))
		w.rotation.z = a - PI * 0.5
		_stage.add_child(w)
	_brazier(Vector3(-2.7, 5.9, arch_z + 0.2))
	_brazier(Vector3(2.7, 5.9, arch_z + 0.2))
	# spores drifting through the hall (the old cone of light drew a hard wedge on the floor)
	var motes := CPUParticles3D.new()
	motes.amount = 90
	motes.lifetime = 7.0
	motes.preprocess = 7.0
	motes.position = Vector3(0, 2.5, -2.5)
	motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	motes.emission_box_extents = Vector3(4.5, 2.5, 4.0)
	motes.gravity = Vector3(0.05, 0.08, 0)
	motes.initial_velocity_min = 0.05
	motes.initial_velocity_max = 0.2
	motes.direction = Vector3(0, 1, 0)
	motes.spread = 180.0
	var mm := SphereMesh.new()
	mm.radius = 0.025
	mm.height = 0.05
	mm.radial_segments = 4
	mm.rings = 2
	mm.material = _glow_mat(Color(0.8, 1.0, 0.6), 2.5)
	motes.mesh = mm
	_stage.add_child(motes)
	# lights (2026-12-21 redo): a warm key from the front, a pool of light from above on the
	# hero, a pale backlight for a bright edge round them, a cool fill from the far side, and a
	# soft green glow deep in the hall. (A strong green rim tinted everything muddy before.)
	var key := SpotLight3D.new()
	key.light_color = Color(1.0, 0.86, 0.68)
	key.light_energy = 4.0
	key.spot_range = 16.0
	key.spot_angle = 24.0
	key.spot_angle_attenuation = 1.8
	key.shadow_enabled = true
	key.shadow_blur = 2.0
	key.position = Vector3(2.5, 4.5, 6.0)
	_stage.add_child(key)
	key.look_at(_stage.to_global(Vector3(0, 1.1, 0)), Vector3.UP)
	var top := SpotLight3D.new()
	top.light_color = Color(1.0, 0.95, 0.82)
	top.light_energy = 3.0
	top.spot_range = 10.0
	top.spot_angle = 16.0
	top.spot_angle_attenuation = 2.5
	top.shadow_enabled = true
	top.position = Vector3(0.3, 7.5, 0.6)
	_stage.add_child(top)
	top.look_at(_stage.to_global(Vector3(0, 0, 0)), Vector3.FORWARD)
	var backlight := SpotLight3D.new()
	backlight.light_color = Color(0.85, 1.0, 0.85)
	backlight.light_energy = 3.5
	backlight.spot_range = 8.0
	backlight.spot_angle = 22.0
	backlight.position = Vector3(-0.5, 3.2, -3.0)
	_stage.add_child(backlight)
	backlight.look_at(_stage.to_global(Vector3(0, 1.3, 0)), Vector3.UP)
	var fill := OmniLight3D.new()
	fill.light_color = Color(0.6, 0.7, 1.0)
	fill.light_energy = 0.6
	fill.omni_range = 9.0
	fill.position = Vector3(-4.0, 2.0, 3.5)
	_stage.add_child(fill)
	var deep := OmniLight3D.new()
	deep.light_color = glow
	deep.light_energy = 1.2
	deep.omni_range = 7.0
	deep.position = Vector3(0, 2.5, -8.0)
	_stage.add_child(deep)
	# glowing mushrooms at the pillar feet and along the hall
	var pal := [glow, Color(0.4, 0.85, 1.0), Color(0.85, 0.5, 1.0)]
	for k in 14:
		var sx := -1.0 if k % 2 == 0 else 1.0
		var pos := Vector3(sx * randf_range(3.3, 3.8), 0, randf_range(-9.0, -5.0))   # (behind the heroes at the sides, not on them)
		var mu := CavernFlora.placed(["Mushroom_Common", "Mushroom_RedCap", "Mushroom_Oyster"][k % 3], randf_range(0.4, 0.9), pos, randf() * TAU)
		if mu != null:
			CavernFlora.glow_model(mu, pal[k % 3], 0.8)
			_stage.add_child(mu)
	# the other heroes, posed round the hall
	var others: Array = Heroes.ids().filter(func(id): return id != p.hero_id)
	others.shuffle()
	var spots := [[Vector3(-3.1, 0, -2.6), 0.55], [Vector3(3.2, 0, -3.1), -0.5], [Vector3(-0.9, 0, -8.2), 0.15]]
	for i in mini(3, others.size()):
		var d: Dictionary = Heroes.data(others[i])
		var hm := HeroModel.new()
		hm.process_mode = Node.PROCESS_MODE_ALWAYS
		hm.hat_color = d.get("hat", Color(0, 0, 0, 0))
		hm.gear = d.get("gear", {})
		var holder := Node3D.new()
		holder.position = spots[i][0]
		holder.rotation.y = spots[i][1]
		_stage.add_child(holder)
		holder.add_child(hm)
		if not hm.setup(Heroes.look(others[i]), d.get("weapon", "")):
			holder.queue_free()
			continue
		_stage_heroes.append(hm)

func _stone() -> Material:
	return Gfx.material(STAGE_STONE, false)

func _glow_mat(c: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = energy
	return m

func _sbox(size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	return mi

## A fluted column: base, shaft of rings, capital, a little moss and a hanging vine
func _pillar(pos: Vector3, h: float) -> void:
	_stage.add_child(_sbox(Vector3(1.4, 0.45, 1.4), pos + Vector3(0, 0.22, 0), _stone()))
	var shaft := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.48
	cm.bottom_radius = 0.55
	cm.height = h - 1.0
	cm.radial_segments = 12
	shaft.mesh = cm
	shaft.material_override = _stone()
	shaft.position = pos + Vector3(0, 0.45 + cm.height * 0.5, 0)
	_stage.add_child(shaft)
	for y: float in [1.2, h - 1.3]:
		var band := MeshInstance3D.new()
		var bc := CylinderMesh.new()
		bc.top_radius = 0.6
		bc.bottom_radius = 0.6
		bc.height = 0.16
		bc.radial_segments = 12
		band.mesh = bc
		band.material_override = _glow_mat(STAGE_TRIM, 0.35) if y < 2.0 else _stone()
		band.position = pos + Vector3(0, y, 0)
		_stage.add_child(band)
	_stage.add_child(_sbox(Vector3(1.45, 0.4, 1.45), pos + Vector3(0, h - 0.35, 0), _stone()))
	var moss := _sbox(Vector3(1.5, 0.08, 1.5), pos + Vector3(0, h - 0.1, 0), Gfx.material(Color(0.2, 0.34, 0.12), false))
	_stage.add_child(moss)
	for k in 2:
		var v := _sbox(Vector3(0.05, randf_range(1.0, 2.4), 0.05), Vector3.ZERO, Gfx.material(Color(0.15, 0.3, 0.1), false))
		var bm := v.mesh as BoxMesh
		v.position = pos + Vector3(randf_range(-0.6, 0.6), h - 0.2 - bm.size.y * 0.5, 0.72 * (1 if k == 0 else -1))
		_stage.add_child(v)

func _brazier(pos: Vector3) -> void:
	var bowl := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.42
	cm.bottom_radius = 0.22
	cm.height = 0.35
	bowl.mesh = cm
	bowl.material_override = Gfx.material(Color(0.2, 0.17, 0.15), false)
	bowl.position = pos
	_stage.add_child(bowl)
	var fire := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.3
	sm.height = 0.75
	fire.mesh = sm
	fire.material_override = _glow_mat(Color(1.0, 0.6, 0.2), 4.0)
	fire.position = pos + Vector3(0, 0.4, 0)
	_stage.add_child(fire)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.65, 0.3)
	l.light_energy = 2.0
	l.omni_range = 7.0
	l.position = pos + Vector3(0, 0.6, 0)
	_stage.add_child(l)
	_flames.append([fire, l, randf() * 10.0])

## Flicker the braziers; now and then one of the posed heroes swings its weapon
func _stage_tick(delta: float) -> void:
	for f in _flames:
		f[2] += delta
		var k: float = 0.5 + 0.25 * sin(f[2] * 9.0) + 0.25 * sin(f[2] * 13.7 + 1.0)
		(f[1] as OmniLight3D).light_energy = 1.6 + 0.8 * k
		(f[0] as Node3D).scale = Vector3(1.0 - 0.1 * k, 0.9 + 0.25 * k, 1.0 - 0.1 * k)
	_stage_swing -= delta
	if _stage_swing <= 0.0 and not _stage_heroes.is_empty():
		_stage_swing = randf_range(2.5, 4.5)
		var hm = _stage_heroes.pick_random()
		if is_instance_valid(hm):
			hm.attack(0.8)

func _build_pause() -> void:
	var s := _screen("Paused")
	pause_panel = s[0]
	var col: VBoxContainer = s[1]
	pause_stats = Label.new()
	pause_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pause_stats.add_theme_color_override("font_color", Color(0.8, 0.78, 0.72))
	col.add_child(pause_stats)
	_button(col, "Resume", resume, pause_panel)
	_button(col, "Settings", func(): _push(settings_panel))
	_button(col, "Controls", _open_controls)
	pause_again = _button(col, "Restart run", _ask_quit.bind("again"))
	_button(col, "Quit to title", _ask_quit.bind("title"))
	_button(col, "Quit game", _ask_quit.bind("game"))
	s = _screen("Quit this run?")
	quit_panel = s[0]
	col = s[1]
	quit_text = Label.new()
	quit_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(quit_text)
	_button(col, "Keep playing", _back, quit_panel)
	quit_yes = _button(col, "Quit", func():
		main.quit_payout()
		if _quit_to == "game":
			get_tree().quit()
		else:
			_reload(_quit_to == "title"))
	quit_head = s[1].get_child(0)

var quit_panel: Control
var quit_text: Label
var quit_yes: Button
var quit_head: Label
var pause_again: Button
var _quit_to := "title"      # title, game, again (a new run at once)
func _ask_quit(to: String) -> void:
	_quit_to = to
	quit_yes.text = {"title": "Quit to title", "game": "Quit game", "again": "Restart run"}[to]
	quit_head.text = "Restart this run?" if to == "again" else "Quit this run?"
	quit_text.text = "You keep %d spores and %d coins.\nThe run itself ends here." % [main.quit_reward(), main.player.coins if main.quit_reward() > 0 else 0]
	if Net.is_host():
		quit_text.text += "\nIt ends for your friends too."
	_push(quit_panel)

# Upgrades kept between runs (meta.gd)
func _build_upgrades() -> void:
	var s := _screen("Upgrades")
	upgrades_panel = s[0]
	var col: VBoxContainer = s[1]
	upgrades_list = VBoxContainer.new()
	upgrades_list.add_theme_constant_override("separation", 18)
	col.add_child(upgrades_list)
	upgrades_back = _button(col, "Back", _back, upgrades_panel)

func _refresh_upgrades() -> void:
	for c in upgrades_list.get_children():
		upgrades_list.remove_child(c)
		c.queue_free()
	var have := Control.new()   # your spores, on a plate
	have.custom_minimum_size = Vector2(860, 74)
	have.draw.connect(func():
		var n := str(Meta.spores())
		var w := UI.wide(n, 30) + 84.0
		var r := Rect2(430.0 - w * 0.5, 0, w, 42)
		UI.box(have, r, UI.SPORE, 21, 2, 10, 0.92)
		UI.spore(have, Vector2(r.position.x + 30, 21), 12.0)
		UI.text(have, n, Vector2(r.position.x + 54, 21), 30, UI.SPORE.lightened(0.4), -1, 6)
		have.draw_string(ThemeDB.fallback_font, Vector2(0, 66), "Pick one of three. After that, or after a run, you get three new ones.", HORIZONTAL_ALIGNMENT_CENTER, 860, 16, UI.SOFT))
	upgrades_list.add_child(have)
	var cards := HBoxContainer.new()
	cards.alignment = BoxContainer.ALIGNMENT_CENTER
	cards.add_theme_constant_override("separation", 18)
	upgrades_list.add_child(cards)
	for id in Meta.offer():
		var b = META_CARD.new()
		b.setup_meta(id, main.hud.bold)
		Sfx.wire(b, "")
		b.picked.connect(func():
			if Meta.buy(id):
				Sfx.play("powerup")
				var at: int = b.get_index()   # (stay on this upgrade)
				_refresh_upgrades()
				(upgrades_list.get_child(1).get_child(at) if at < upgrades_list.get_child(1).get_child_count() else first_focus[upgrades_panel]).grab_focus())
		cards.add_child(b)
	var owned: Array = Meta.UPGRADES.keys().filter(func(id): return Meta.level(id) > 0).map(func(id): return Meta.UPGRADES[id][0] + (" %d" % Meta.level(id) if int(Meta.UPGRADES[id][2]) > 1 else ""))
	var mine := Label.new()
	mine.text = ("You have them all." if cards.get_child_count() == 0 else "") if owned.is_empty() or cards.get_child_count() == 0 else "Yours:  " + ",  ".join(owned)
	mine.text += "\nThey count in solo runs only: in co-op every hero starts equal."
	mine.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mine.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mine.custom_minimum_size.x = 860
	mine.add_theme_font_size_override("font_size", 15)
	mine.add_theme_color_override("font_color", Color(0.78, 0.84, 0.74))
	upgrades_list.add_child(mine)
	if upgrades_title_btn != null:
		upgrades_title_btn.text = "Upgrades (%d spores)" % Meta.spores()
	first_focus[upgrades_panel] = cards.get_child(0) if cards.get_child_count() > 0 else upgrades_back

# ---------------- Credits ----------------
var credits_text: RichTextLabel
var credits_btn: Button
var _licenses := false
func _build_credits() -> void:
	var s := _screen("Credits", true, 16)
	credits_panel = s[0]
	var col: VBoxContainer = s[1]
	credits_text = RichTextLabel.new()
	credits_text.bbcode_enabled = true
	credits_text.custom_minimum_size = Vector2(760, 470)
	credits_text.focus_mode = Control.FOCUS_NONE
	for z in ["normal_font_size", "bold_font_size"]:
		credits_text.add_theme_font_size_override(z, 17)
	col.add_child(credits_text)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	col.add_child(row)
	credits_btn = _button(row, "Licenses", func(): _credits_page(not _licenses))
	_button(row, "Open save folder", func(): OS.shell_open(OS.get_user_data_dir()))   # (saves, and logs/rotborn.log)
	first_focus[credits_panel] = _button(row, "Back", _back)
	for b in row.get_children():
		b.custom_minimum_size = Vector2(246, 48)

func _open_credits() -> void:
	_credits_page(false)
	_push(credits_panel)

func _credits_page(full: bool) -> void:
	_licenses = full
	credits_btn.text = "Credits" if full else "Licenses"
	credits_text.clear()
	if full:
		credits_text.add_text(CREDITS.licenses())
	else:
		credits_text.append_text(CREDITS.text())
	credits_text.scroll_to_line(0)

# ---------------- The keyboard on screen (osk.gd) ----------------
var osk: Control
var osk_panel: Control
func _build_osk() -> void:
	var s := _screen("", true, 16)
	osk_panel = s[0]
	osk = OSK.new()
	s[1].add_child(osk)
	osk.setup(func(row, text, action): return _button(row, text, action))
	osk.done.connect(func():
		if osk_panel.visible:
			_back())
	first_focus[osk_panel] = osk.first

# ---------------- Keys and buttons (binds.gd): the list in Settings > Controls ----------------
const KEY_MOSS := Color(0.56, 0.8, 0.36)
var _bind_btns: Array = []   # [Button or Label, action, for the controller?]
var _bind_note: Label
const BIND_NOTE := "Pick a key or button to change it. Start and Esc always pause; 1, 2, 3 always pick upgrades."

func _open_controls() -> void:
	_push(settings_panel)
	_show_settings_tab("Controls")
	first_focus[settings_panel].grab_focus.call_deferred()

func _build_binds() -> Control:
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 4)
	for g in BINDS.LIST:
		var head := HBoxContainer.new()
		head.add_child(_ctrl_cell(g[0].to_upper(), 290, Color(0.95, 0.8, 0.45), 14))
		if g == BINDS.LIST[0]:
			head.add_child(_ctrl_cell("KEYBOARD", 226, KEY_MOSS.lightened(0.2), 14))
			head.add_child(_ctrl_cell("CONTROLLER", 200, KEY_MOSS.lightened(0.2), 14))
		head.custom_minimum_size.y = 28
		box.add_child(head)
		for r in g[1]:
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 8)
			row.add_child(_ctrl_cell(r[1], 282, Color(0.9, 0.92, 0.86), 17))
			for for_pad in [false, true]:
				var c: Control
				if r[3 if for_pad else 2]:
					c = Button.new()
					c.add_theme_font_size_override("font_size", 16)
					c.pressed.connect(_listen.bind(c, r[0], for_pad))
				else:
					c = _ctrl_cell("", 218, Color(0.66, 0.7, 0.62), 16)
					(c as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				c.custom_minimum_size = Vector2(218, 34)
				row.add_child(c)
				_bind_btns.append([c, r[0], for_pad])
			box.add_child(row)
	_sync_binds()
	return box

func _ctrl_cell(text: String, w: float, col: Color, size: int = 16) -> Label:
	var l := Label.new()
	l.text = text
	l.custom_minimum_size = Vector2(w, 0)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return l

func _sync_binds() -> void:
	for b in _bind_btns:
		var n: Array = BINDS.names(b[1], b[2])
		b[0].text = "-" if n.is_empty() else (" or ".join(n) + ("  (hold)" if b[1] == "start_now" and b[2] else ""))

var _listening := {}   # {btn, action, pad, until}: the next press is what it becomes
func _listen(btn: Button, action: String, for_pad: bool) -> void:
	_listen_stop()
	_listening = {"btn": btn, "action": action, "pad": for_pad, "until": Time.get_ticks_msec() + 6000}
	btn.text = "Press a button..." if for_pad else "Press a key..."
	_bind_note.text = "Esc or Start leaves it as it is."

func _listen_stop() -> void:
	if _listening.is_empty():
		return
	_listening = {}
	_sync_binds()
	_bind_note.text = BIND_NOTE

func _listen_hears(event: InputEvent) -> bool:
	if _listening.is_empty():
		return false
	if event.is_action_pressed("pause"):
		_listen_stop()
		Sfx.ui("back")
		return true
	var code = BINDS.code_of(event, _listening["pad"])
	if code == null:
		if event.is_pressed() and not event.is_echo() and not event is InputEventJoypadMotion:
			Sfx.ui("no")   # (one of the fixed ones, or the wrong device)
		return not event is InputEventMouseMotion
	var action: String = _listening["action"]
	var other: String = BINDS.change(action, code, _listening["pad"])
	_listen_stop()
	Sfx.ui("press")
	if other != "":
		for g in BINDS.LIST:
			for r in g[1]:
				if r[0] == other:
					_bind_note.text = "\"%s\" had that one. It is now on %s." % [r[1], BINDS.names(other, event is InputEventJoypadButton or event is InputEventJoypadMotion)[0]]
	return true

func _build_settings() -> void:
	var s := _screen("Settings", true, 16)
	settings_panel = s[0]
	var col: VBoxContainer = s[1]
	# Tabs (2026-12-21): one group at a time instead of one long scrolling list
	var tabs := HBoxContainer.new()
	tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	tabs.add_theme_constant_override("separation", 6)
	col.add_child(tabs)
	var holder := VBoxContainer.new()
	holder.custom_minimum_size = Vector2(770, 410)
	col.add_child(holder)

	var sizes := Settings.resolutions()
	var res_names := sizes.map(func(i): return "%d x %d" % [Settings.RESOLUTIONS[i].x, Settings.RESOLUTIONS[i].y])
	var hz_names := []
	for f in Settings.REFRESH_RATES:
		hz_names.append("Match monitor (%d Hz)" % Settings.monitor_hz() if f < 0 else ("No limit" if f == 0 else "%d Hz" % f))
	var scale_names := []
	for sc in Settings.RENDER_SCALES:
		scale_names.append("%d%%" % roundi(sc * 100.0))
	var ui_names := []
	for k in Settings.UI_SCALES:
		ui_names.append("%d%%" % roundi(k * 100.0))
	var hud_names := []
	for k in Settings.HUD_SCALES:
		hud_names.append("%d%%" % roundi(k * 100.0))

	var grid := _settings_page(holder, tabs, "Display")
	_option(grid, "Window mode", "window_mode", Settings.WINDOW_MODES, func(_i): _sync_settings())
	_option(grid, "Window size", "resolution", res_names, Callable(), sizes)
	_check(grid, "VSync", "vsync")
	_option(grid, "Frame cap", "refresh", hz_names)
	_slider(grid, "Field of view", "fov", Settings.FOV_MIN, Settings.FOV_MAX, 1.0,
		func(v: float) -> String: return "%d" % roundi(v))
	_check(grid, "Show FPS", "show_fps", func(on): show_fps = on)

	grid = _settings_page(holder, tabs, "Graphics")
	_quality_row(grid)
	_option(grid, "3D render scale", "render_scale", scale_names, func(_i): _sync_quality())
	_check(grid, "Heavy effects (glow, fog, AO)", "fancy_fx", func(on):
		main.scenery.fx_on = on
		main.scenery._apply_fx()
		_sync_quality())
	_option(grid, "Shadows", "shadows", Settings.SHADOW_LEVELS, func(i):
		main.scenery.apply_shadows(i)
		_sync_quality())
	_option(grid, "Anti-aliasing", "antialias", Settings.AA_MODES, func(_i): _sync_quality())
	_check(grid, "Separate drawing thread\n(experimental: more FPS, restart to apply)", "draw_thread")

	grid = _settings_page(holder, tabs, "Interface")
	_option(grid, "HUD size (in game)", "hud_size", hud_names)
	_option(grid, "Menu and text size", "ui_scale", ui_names)
	_slider(grid, "Outline strength (0% = off)", "outline_strength")
	_color(grid, "Enemy outline color", "outline_enemy")
	_color(grid, "Hero outline color", "outline_hero")

	grid = _settings_page(holder, tabs, "Comfort")
	_slider(grid, "Screen shake", "shake")
	_slider(grid, "Screen flashes", "flash")
	_slider(grid, "Controller vibration", "rumble")
	_option(grid, "Warning color on the ground", "warn_color", Settings.WARN_NAMES)
	_check(grid, "Team board: press once, not hold", "board_toggle")
	_check(grid, "Hints for a first run", "tips", func(on):
		if on:   # (all of them again, from the next run)
			Settings.set_value("tips_seen", []))

	grid = _settings_page(holder, tabs, "Crosshair")
	_check(grid, "Show the dot", "crosshair")
	_color(grid, "Color", "crosshair_color", CROSSHAIR_PRESETS)
	_slider(grid, "Size", "crosshair_size", 2.0, 24.0, 1.0,
		func(v: float) -> String: return "%d px" % roundi(v))
	_row_label(grid, "Preview")
	var sample := preload("res://crosshair.gd").new()
	sample.preview = true
	grid.add_child(sample)

	grid = _settings_page(holder, tabs, "Audio")
	_slider(grid, "Master volume", "master_volume")
	_check(grid, "Music", "music_on")
	_slider(grid, "Music volume", "music_volume")
	_slider(grid, "Effects volume", "sfx_volume")
	_check(grid, "Silent in the background", "mute_away")

	grid = _settings_page(holder, tabs, "Controls")
	_slider(grid, "Mouse sensitivity", "mouse_sens", Settings.MOUSE_SENS_MIN, Settings.MOUSE_SENS_MAX, 0.05,
		func(v: float) -> String: return "%.2fx" % v)
	_slider(grid, "Controller look speed", "pad_sens", 0.3, 3.0, 0.05,
		func(v: float) -> String: return "%.2fx" % v)
	_check(grid, "Invert look up / down", "invert_y")
	var ref := ScrollContainer.new()   # every key and button, to change
	ref.custom_minimum_size = Vector2(770, 296)
	ref.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	ref.follow_focus = true
	ref.add_child(_build_binds())
	ref.visible = false
	holder.add_child(ref)
	_settings_extra["Controls"] = ref
	_page_keys["Controls"].append("binds")
	_show_settings_tab("Display")
	var row := tabs.get_children()   # left / right go round the tabs (right on the last one fell onto Back)
	for i in row.size():
		row[i].focus_neighbor_left = row[i].get_path_to(row[i - 1])
		row[i].focus_neighbor_right = row[i].get_path_to(row[(i + 1) % row.size()])

	_bind_note = Label.new()
	_bind_note.text = BIND_NOTE
	_bind_note.add_theme_font_size_override("font_size", 16)
	_bind_note.add_theme_color_override("font_color", Color(0.72, 0.72, 0.66))
	_bind_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_bind_note)
	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	foot.add_theme_constant_override("separation", 10)
	col.add_child(foot)
	_button(foot, "Reset this page", _reset_page).custom_minimum_size = Vector2(300, 48)
	_button(foot, "Back", _back).custom_minimum_size = Vector2(300, 48)

## This page as the game came
func _reset_page() -> void:
	Settings.reset(_page_keys[_page])
	if _page == "Graphics":
		main.scenery.fx_on = Settings.get_value("fancy_fx")
		main.scenery._apply_fx()
		main.scenery.apply_shadows(Settings.get_value("shadows"))
	show_fps = Settings.get_value("show_fps")
	_sync_settings()
	_bind_note.text = "This page is back to standard."

var _page := "Display"
var _page_keys := {}   # page -> its settings
func _turn_page(by: int) -> void:
	var names := _settings_tabs.keys()
	_show_settings_tab(names[posmod(names.find(_page) + by, names.size())])
	first_focus[settings_panel].grab_focus()
	Sfx.ui("press")

## One settings tab: a button in the row and a two-column grid of options under it
var _settings_tabs := {}   # name -> [Button, GridContainer]
func _settings_page(holder: Container, tabs: HBoxContainer, name: String) -> GridContainer:
	var b := Button.new()
	b.text = name
	b.toggle_mode = true
	b.custom_minimum_size = Vector2(104, 40)
	_page_keys[name] = []
	_page = name   # (the rows that follow belong to it)
	b.pressed.connect(_show_settings_tab.bind(name))
	tabs.add_child(b)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 28)
	grid.add_theme_constant_override("v_separation", 10)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	holder.add_child(grid)
	_settings_tabs[name] = [b, grid]
	return grid

var _settings_extra := {}   # name -> another Control shown with that tab
func _show_settings_tab(name: String) -> void:
	_listen_stop()
	_page = name
	if _bind_note != null:
		_bind_note.text = BIND_NOTE if name == "Controls" else "Changes apply and save straight away."
	for n in _settings_tabs:
		var on: bool = n == name
		(_settings_tabs[n][0] as Button).set_pressed_no_signal(on)
		(_settings_tabs[n][1] as GridContainer).visible = on
		if _settings_extra.has(n):
			(_settings_extra[n] as Control).visible = on
	# the tab stays as you left it, so the screen's first pick is this tab's first option
	# (it was always Window mode: hidden behind another tab, keys and controllers got stuck)
	for c in (_settings_tabs[name][1] as GridContainer).find_children("*", "Control", true, false):
		if (c as Control).focus_mode == Control.FOCUS_ALL:
			first_focus[settings_panel] = c
			break

func _section(grid: GridContainer, text: String) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 22)
	l.add_theme_color_override("font_color", Color(0.56, 0.8, 0.36).lightened(0.3))
	grid.add_child(l)
	grid.add_child(Control.new())

func _row_label(grid: GridContainer, text: String) -> void:
	var l := Label.new()
	l.text = text
	l.custom_minimum_size.x = 330   # (the same place on every page)
	grid.add_child(l)

## Quality preset: picking one sets the four heavy options; changing any of those by hand
## shows "Custom"
var _quality: OptionButton
func _quality_row(grid: GridContainer) -> void:
	_row_label(grid, "Quality")
	_quality = OptionButton.new()
	_quality.custom_minimum_size = Vector2(240, 38)
	for n in Settings.QUALITY_NAMES:
		_quality.add_item(n)
	_quality.set_item_disabled(4, true)   # "Custom" is shown, not picked
	_quality.item_selected.connect(func(i):
		Settings.apply_quality(i)
		main.scenery.fx_on = Settings.get_value("fancy_fx")
		main.scenery._apply_fx()
		main.scenery.apply_shadows(Settings.get_value("shadows"))
		_sync_settings())
	grid.add_child(_quality)

func _sync_quality() -> void:
	if _quality != null:
		_quality.select(Settings.quality_now())

func _option(grid: GridContainer, text: String, key: String, items: Array, after: Callable = Callable(), ids: Array = []) -> void:   # ids: what each item is saved as, if not its place
	_page_keys[_page].append(key)
	_row_label(grid, text)
	var o := OptionButton.new()
	o.custom_minimum_size = Vector2(240, 38)
	for k in items.size():
		o.add_item(items[k], ids[k] if not ids.is_empty() else k)
	o.item_selected.connect(func(i):
		i = o.get_item_id(i)
		Settings.set_value(key, i)
		if after.is_valid():
			after.call(i))
	grid.add_child(o)
	w[key] = o

func _check(grid: GridContainer, text: String, key: String, after: Callable = Callable()) -> void:
	_page_keys[_page].append(key)
	_row_label(grid, text)
	var c := CheckButton.new()
	c.toggled.connect(func(on):
		Settings.set_value(key, on)
		if after.is_valid():
			after.call(on))
	grid.add_child(c)
	w[key] = c

## Slider row. By default 0..1 shown as a percentage; fmt turns the value into the label text.
static func _pct_text(v: float) -> String:
	return "%d%%" % roundi(v * 100.0)

func _slider(grid: GridContainer, text: String, key: String, lo: float = 0.0, hi: float = 1.0,
		step: float = 0.05, fmt: Callable = _pct_text) -> void:
	_page_keys[_page].append(key)
	_row_label(grid, text)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var sl := HSlider.new()
	sl.min_value = lo
	sl.max_value = hi
	sl.step = step
	sl.custom_minimum_size = Vector2(300, 30)
	sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sl.set_meta("fmt", fmt)
	var pct := Label.new()   # the value as text, next to the slider
	pct.custom_minimum_size.x = 54
	sl.value_changed.connect(func(v):
		pct.text = fmt.call(v)
		Settings.set_value(key, v))
	row.add_child(sl)
	row.add_child(pct)
	grid.add_child(row)
	w[key] = sl

## Outline colors: a swatch button that opens a picker with a row of ready-made colors
const OUTLINE_PRESETS := [Color(1.0, 0.55, 0.2), Color(1.0, 0.2, 0.15), Color(1.0, 0.9, 0.25), Color(0.4, 1.0, 0.35),
	Color(0.55, 0.95, 1.0), Color(0.35, 0.55, 1.0), Color(0.75, 0.4, 1.0), Color(1.0, 0.45, 0.8), Color(1, 1, 1)]
const CROSSHAIR_PRESETS := [Color(0, 0, 0), Color(1, 1, 1), Color(1.0, 0.2, 0.15), Color(1.0, 0.9, 0.25), Color(0.4, 1.0, 0.35), Color(0.3, 0.95, 1.0), Color(1.0, 0.45, 0.8)]
func _color(grid: GridContainer, text: String, key: String, presets: Array = OUTLINE_PRESETS) -> void:
	_page_keys[_page].append(key)
	_row_label(grid, text)
	var row := HBoxContainer.new()   # ready-made ones to pick from, and any other with the mouse
	row.add_theme_constant_override("separation", 5)
	grid.add_child(row)
	var ones: Array = []
	for c: Color in presets:
		var o := Button.new()
		o.custom_minimum_size = Vector2(34, 34)
		o.set_meta("c", c)
		row.add_child(o)
		ones.append(o)
		o.pressed.connect(func():
			Settings.set_value(key, c)
			_sync_settings())
	var b := ColorPickerButton.new()
	b.edit_alpha = false
	b.set_meta("ones", ones)
	b.tooltip_text = "Any color"
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(64, 34)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var picker := b.get_picker()
	picker.presets_visible = true
	for c in presets:
		picker.add_preset(c)
	picker.sampler_visible = false
	picker.color_modes_visible = false
	b.color_changed.connect(func(c):
		Settings.set_value(key, Color(c.r, c.g, c.b))
		_dress_swatches(b, c))
	row.add_child(b)
	w[key] = b

## The one in use has a white edge
func _dress_swatches(b: ColorPickerButton, now: Color) -> void:
	for o: Button in b.get_meta("ones"):
		var c: Color = o.get_meta("c")
		var on := c.is_equal_approx(now)
		var sb := _box(c, Color.WHITE if on else Color(0.3, 0.36, 0.26), 3 if on else 1, 0)
		for z in ["normal", "hover", "pressed"]:
			o.add_theme_stylebox_override(z, sb)
		var f := _box(c, KEY_MOSS.lightened(0.4), 4, 0)
		f.expand_margin_left = 3
		f.expand_margin_right = 3
		f.expand_margin_top = 3
		f.expand_margin_bottom = 3
		o.add_theme_stylebox_override("focus", f)

## Puts the saved values into the widgets (M and F can change them in game).
func _sync_settings() -> void:
	for key in w:
		var v = Settings.get_value(key)
		var ctl: Control = w[key]
		if ctl is OptionButton:
			ctl.select(ctl.get_item_index(int(v)))
		elif ctl is CheckButton:
			ctl.set_pressed_no_signal(bool(v))
		elif ctl is HSlider:
			ctl.set_value_no_signal(float(v))
			var pct = ctl.get_parent().get_child(1) if ctl.get_parent() is HBoxContainer else null
			if pct is Label:
				pct.text = (ctl.get_meta("fmt", _pct_text) as Callable).call(float(v))
		elif ctl is ColorPickerButton:
			ctl.color = v
			_dress_swatches(ctl, v)
	_sync_quality()
	_sync_binds()
	# resolution only matters in windowed mode
	w["resolution"].disabled = int(Settings.get_value("window_mode")) != 0

# ---------------- Heroes: pick, unlock, choose a model ----------------
func _build_heroes() -> void:
	var s := _screen("Play solo: choose your hero", true, 16)
	heroes_panel = s[0]
	var col: VBoxContainer = s[1]
	hero_purse = Label.new()
	hero_purse.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hero_purse.add_theme_color_override("font_color", DungeonTheme.c("coin"))
	col.add_child(hero_purse)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	col.add_child(row)
	hero_list = VBoxContainer.new()
	hero_list.add_theme_constant_override("separation", 6)
	row.add_child(hero_list)
	var mid := VBoxContainer.new()
	mid.add_theme_constant_override("separation", 6)
	row.add_child(mid)
	hero_preview = ModelPreview.new()
	hero_preview.custom_minimum_size = Vector2(300, 380)
	mid.add_child(hero_preview)
	var look_row := HBoxContainer.new()
	look_row.alignment = BoxContainer.ALIGNMENT_CENTER
	mid.add_child(look_row)
	var prev := Button.new()
	prev.text = "<"
	prev.custom_minimum_size = Vector2(44, 38)
	prev.pressed.connect(_cycle_look.bind(-1))
	look_row.add_child(prev)
	hero_look_label = Label.new()
	hero_look_label.custom_minimum_size = Vector2(200, 0)
	hero_look_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hero_look_label.add_theme_font_size_override("font_size", 16)
	look_row.add_child(hero_look_label)
	var nxt := Button.new()
	nxt.text = ">"
	nxt.custom_minimum_size = Vector2(44, 38)
	nxt.pressed.connect(_cycle_look.bind(1))
	look_row.add_child(nxt)
	look_row.visible = false   # (2026-12-21: one look per hero, no switcher)
	var look_hint := Label.new()
	look_hint.visible = false
	look_hint.text = "Model option (saved per hero)"
	look_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	look_hint.add_theme_font_size_override("font_size", 13)
	look_hint.add_theme_color_override("font_color", Color(0.6, 0.62, 0.66))
	mid.add_child(look_hint)
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 10)
	row.add_child(right)
	hero_info = RichTextLabel.new()
	hero_info.bbcode_enabled = true
	hero_info.fit_content = false   # fixed height, scrolls for the wordier heroes (fits 720p)
	hero_info.scroll_active = true
	hero_info.custom_minimum_size = Vector2(380, 392)   # (Emily has the most to read: 388)
	hero_info.add_theme_font_size_override("normal_font_size", 15)
	hero_info.add_theme_font_size_override("bold_font_size", 16)
	right.add_child(hero_info)
	hero_action = Button.new()
	hero_action.custom_minimum_size = Vector2(360, 48)
	hero_action.pressed.connect(_hero_action)
	right.add_child(hero_action)
	_one_pick.call_deferred(hero_action)
	_button(right, "Back", _back)

func _open_heroes() -> void:
	for l in heroes_panel.find_children("*", "Label", true, false):   # (the co-op lobby opens it too)
		if l.text.ends_with("choose your hero"):
			l.text = "Co-op: choose your hero" if Net.in_lobby else "Play solo: choose your hero"
	hero_sel = Heroes.current()
	_refresh_heroes()
	_push(heroes_panel)
	first_focus[heroes_panel] = hero_action
	hero_action.grab_focus.call_deferred()

func _refresh_heroes() -> void:
	for c in hero_list.get_children():
		hero_list.remove_child(c)
		c.queue_free()
	for id in Heroes.ids():
		var d: Dictionary = Heroes.data(id)
		var b := Button.new()
		var open := Heroes.is_unlocked(id)
		b.text = ("%s" if open else "%s  (locked)") % d["name"]
		b.custom_minimum_size = Vector2(210, 44)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		if id == hero_sel:
			b.add_theme_color_override("font_color", d["color"])
			b.add_theme_color_override("font_focus_color", d["color"])
		elif not open:
			b.add_theme_color_override("font_color", Color(0.55, 0.55, 0.58))
		Sfx.wire(b)
		b.pressed.connect(func():
			hero_sel = id
			_refresh_heroes()
			hero_list.get_child(Heroes.ids().find(id)).grab_focus())   # (the list was rebuilt: keep the keys / controller on it)
		hero_list.add_child(b)
		_one_pick(b)
	var them := hero_list.get_children()   # left from Start is the hero you have, right from any of them is Start
	for i in them.size():
		them[i].focus_neighbor_right = them[i].get_path_to(hero_action)
		them[i].focus_neighbor_top = them[i].get_path_to(them[i - 1])
		them[i].focus_neighbor_bottom = them[i].get_path_to(them[(i + 1) % them.size()])
	hero_action.focus_neighbor_left = hero_action.get_path_to(them[maxi(0, Heroes.ids().find(hero_sel))])
	_hero_text()
	hero_purse.text = "Coin purse: %d   (coins you still carry when a run ends are saved here)" % Heroes.coin_purse()
	hero_purse.visible = not Heroes.ALL_FREE   # (only buys heroes, and they're all free)
	var d: Dictionary = Heroes.data(hero_sel)
	if Heroes.is_unlocked(hero_sel):
		hero_action.text = ("Play %s in the lobby" if Net.in_lobby else "Start run as %s") % d["name"]
		hero_action.disabled = false
	elif d["unlock"]["type"] == "coins":
		hero_action.text = "Unlock for %d coins" % d["unlock"]["amount"]
		hero_action.disabled = not Heroes.can_buy(hero_sel)
	else:
		hero_action.text = "Locked"
		hero_action.disabled = true
	var look := Heroes.look(hero_sel)
	hero_look_label.text = HeroModel.look_name(look)
	hero_preview.show_hero(look, d["weapon"], d.get("hat", Color(0, 0, 0, 0)), d.get("gear", {}))

## What the hero can do, with the buttons as they are now
func _hero_text() -> void:
	var d: Dictionary = Heroes.data(hero_sel)
	var c: String = d["color"].to_html(false)
	var t := "[font_size=26][color=#%s][b]%s[/b][/color][/font_size]   [color=#9aa]%s[/color]\n" % [c, d["name"], d["role"]]
	var best := Heroes.best_run(hero_sel)   # your best with this hero, right under the name
	t += ("[color=#%s]Your best:  %s[/color]\n\n" % [DungeonTheme.c("coin").to_html(false), HighScores.format(best)]) if not best.is_empty() \
		else "[color=#9aa]No runs yet with %s[/color]\n\n" % d["name"]
	t += "[b]Weapon: %s[/b]\n%s\n" % [d["weapon_name"], d["weapon_desc"]]
	t += "[color=#aab]Range %d m   Damage %s   Every %.2f s[/color]\n\n" % [d["range"], Fx.dmg_text(d["damage"]), d["delay"]]
	t += "[b]Health[/b] %d     [b]Speed[/b] %.1f\n\n" % [d["hp"], d["speed"]]
	t += "[b]Passive[/b]  %s\n\n" % d["passive"]
	t += "[b]%s: %s[/b]  (%d s cooldown)\n%s\n" % [BINDS.label("ability"), d["ability"], d["cooldown"], d["ability_desc"]]
	for k in [["slide", d["shift"]], ["move2", d["ctrl"]]]:   # the two movement moves (hero_moves.gd)
		t += "\n[b]%s: %s[/b]  (%d s cooldown)\n%s\n" % [BINDS.label(k[0]), k[1]["name"], k[1]["cd"], k[1]["desc"]]
	if not Heroes.is_unlocked(hero_sel):
		t += "\n[color=#f9a]Locked. %s[/color]" % Heroes.requirement(hero_sel)
	hero_info.text = t

func _cycle_look(dir: int) -> void:
	var order: Array = HeroModel.LOOK_ORDER
	var i := order.find(Heroes.look(hero_sel))
	var nxt: String = order[(i + dir + order.size()) % order.size()]
	Heroes.set_look(hero_sel, nxt)
	_refresh_heroes()

func _hero_action() -> void:
	if Heroes.is_unlocked(hero_sel):
		Heroes.set_current(hero_sel)
		if Net.in_lobby:   # picking from the co-op lobby: back to it (it sends the new hero)
			_back()
			return
		if on_title:   # the map is already built: swap the hero and go (no reload, no stutter)
			main.swap_local_hero(hero_sel)
			_on_play()
			return
		_reload(false)   # straight into a run with the new hero
	elif Heroes.buy(hero_sel):
		Sfx.play("mega")
		_refresh_heroes()

# ---------------- Look ----------------
func _make_theme() -> Theme:
	var accent := Color(0.56, 0.8, 0.36)   # mossy green
	var t := Theme.new()
	t.default_font_size = 20
	var base := DungeonTheme.c("bg").lerp(Color(0.1, 0.09, 0.08), 0.6)

	var normal := _box(Color(base, 0.92), accent.darkened(0.45), 2)
	var hover := _box(base.lerp(accent, 0.18), accent, 2)
	var pressed := _box(base.lerp(accent, 0.35), accent.lightened(0.2), 2)
	var disabled := _box(Color(base, 0.6), Color(0.3, 0.3, 0.3, 0.6), 1)
	var focus := _box(Color(0, 0, 0, 0), accent.lightened(0.3), 2)
	focus.draw_center = false
	for type in ["Button", "OptionButton", "CheckButton"]:
		t.set_stylebox("normal", type, normal)
		t.set_stylebox("hover", type, hover)
		t.set_stylebox("pressed", type, pressed)
		t.set_stylebox("hover_pressed", type, pressed)
		t.set_stylebox("disabled", type, disabled)
		t.set_stylebox("focus", type, focus)
		t.set_color("font_hover_color", type, accent.lightened(0.5))
		t.set_color("font_focus_color", type, accent.lightened(0.5))
	for type in ["LineEdit"]:   # (text boxes: the same frame, and you can see which one is picked)
		t.set_stylebox("normal", type, _box(Color(base, 0.92), accent.darkened(0.55), 2))
		t.set_stylebox("focus", type, focus)
		t.set_color("font_placeholder_color", type, Color(0.62, 0.66, 0.58))
	t.set_font("font", "Button", UI.font())
	t.set_font("font", "OptionButton", ThemeDB.fallback_font)
	# CheckButton looks better without a box behind it
	var clear := StyleBoxEmpty.new()
	for st in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		t.set_stylebox(st, "CheckButton", clear)

	var panel := _box(Color(DungeonTheme.c("bg"), 0.94), accent.darkened(0.3), 2)
	panel.shadow_color = Color(0, 0, 0, 0.6)
	panel.shadow_size = 18
	t.set_stylebox("panel", "PanelContainer", panel)
	t.set_stylebox("panel", "PopupMenu", _box(Color(base, 0.98), accent.darkened(0.3), 2))
	t.set_stylebox("hover", "PopupMenu", _box(base.lerp(accent, 0.3), Color(0, 0, 0, 0), 0))
	t.set_stylebox("slider", "HSlider", _box(Color(0.15, 0.14, 0.13), Color(0, 0, 0, 0), 0, 3))
	t.set_stylebox("grabber_area", "HSlider", _box(accent.darkened(0.2), Color(0, 0, 0, 0), 0, 3))
	t.set_stylebox("grabber_area_highlight", "HSlider", _box(accent, Color(0, 0, 0, 0), 0, 3))
	t.set_color("font_color", "Label", Color(0.93, 0.9, 0.84))
	return t

func _box(bg: Color, border: Color, bw: int, margin: int = -1) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = bg
	b.border_color = border
	b.set_border_width_all(bw)
	b.set_corner_radius_all(4)
	if margin < 0:
		b.content_margin_left = 16
		b.content_margin_right = 16
		b.content_margin_top = 8
		b.content_margin_bottom = 8
	else:
		b.content_margin_top = margin
		b.content_margin_bottom = margin
	return b

# ---------------- Play together (online co-op, net.gd) ----------------
# Host: your run starts and friends can join it at any time. Join: type the host's address
# (on the same network, the one the host's screen shows; over the internet their public
# address, with port 7000 UDP open on their router: UPnP opens it by itself, see net.gd).
func _build_coop() -> void:
	var s := _screen("Play together")
	coop_panel = s[0]
	var col: VBoxContainer = s[1]
	var info := Label.new()
	info.text = "Up to 4 players. One hosts and gets a lobby; the others join with the host's address.\nThe run starts when the host presses Start. Joining a run already going drops you straight in."
	info.add_theme_font_size_override("font_size", 18)
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(info)
	var name_row := HBoxContainer.new()   # the name your friends see over your hero
	name_row.add_theme_constant_override("separation", 8)
	col.add_child(name_row)
	var name_label := Label.new()
	name_label.text = "Your name"
	name_label.custom_minimum_size = Vector2(100, 0)
	name_row.add_child(name_label)
	coop_name = LineEdit.new()
	coop_name.max_length = 16
	coop_name.placeholder_text = "Type your name"
	coop_name.text = "" if Net.my_name() == "Player" else Net.my_name()
	coop_name.custom_minimum_size = Vector2(220, 48)
	coop_name.text_changed.connect(func(t): Net.set_my_name(t))
	name_row.add_child(coop_name)
	var host_btn := _button(col, "Host a game", func():
		if Net.host():   # into the lobby: friends join, then you press Start
			Net.open_lobby()
			_push(lobby_panel))
	first_focus[coop_panel] = host_btn
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	col.add_child(row)
	coop_address = LineEdit.new()
	coop_address.text = str(Engine.get_meta("join_address", "127.0.0.1"))
	coop_address.placeholder_text = "Host's address"
	coop_address.custom_minimum_size = Vector2(220, 48)
	row.add_child(coop_address)
	var join_btn := Button.new()
	join_btn.text = "Join"
	join_btn.custom_minimum_size = Vector2(92, 48)
	join_btn.pressed.connect(_on_join)
	coop_address.text_submitted.connect(func(_t): _on_join())
	row.add_child(join_btn)
	_one_pick.call_deferred(join_btn)
	coop_status = Label.new()
	coop_status.text = Net.status
	coop_status.add_theme_font_size_override("font_size", 16)
	coop_status.add_theme_color_override("font_color", DungeonTheme.c("coin"))
	coop_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	coop_status.custom_minimum_size = Vector2(420, 0)
	col.add_child(coop_status)
	Net.status_changed.connect(_on_net_status)
	var back := _button(col, "Back", _back)
	# down goes address, Join, Back (left / right move the cursor in a text box: a controller never got to Join)
	for pair in [[coop_address, join_btn], [join_btn, back]]:
		pair[0].focus_neighbor_bottom = pair[0].get_path_to(pair[1])
		pair[1].focus_neighbor_top = pair[1].get_path_to(pair[0])
	if Net.news:   # (the host left mid-run: you used to land on the title with no word why)
		Net.news = false
		(func():
			if on_title:
				_push(coop_panel)).call_deferred()

func _on_net_status(text: String) -> void:
	if is_instance_valid(coop_status):
		coop_status.text = text
	if lobby_panel != null and lobby_panel.visible:
		_refresh_lobby()   # (the host's address, once UPnP answers)

# ---------------- Co-op lobby (2026-12-20, net.gd) ----------------
# Host: "Host a game" opens this. Friends who join appear in the list; they pick a hero and
# press Ready; the host presses Start and everyone loads into the host's run together.
var lobby_panel: Control
const LOBBY_UI := preload("res://lobby_ui.gd")
var lobby_info: Label        # dungeon and how many players
var lobby_cards: Array = []  # four spots (lobby_ui.gd), filled in the order people joined
var lobby_name: LineEdit
var lobby_address: Label     # host: what friends type in; joined players: whose lobby it is
var lobby_note: Label        # a line under the players when something needs saying
var lobby_copy_btn: Button
var lobby_ready_btn: Button  # joined players
var lobby_start_btn: Button  # host
var lobby_hero_btn: Button

func _build_lobby() -> void:
	var s := _screen("", true, 16)
	lobby_panel = s[0]
	var col: VBoxContainer = s[1]
	col.add_theme_constant_override("separation", 8)

	var logo: Control = FUNGAL_UI.new()   # the title's toadstool lettering, with mushroom caps for the O's
	logo.logo_style = "toadstool"
	logo.toad_variant = "b"
	logo.text = "CO-OP LOBBY"
	logo.redraw_hz = 30.0
	var logo_box := Control.new()
	logo_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	logo_box.custom_minimum_size = Vector2(0, 64)
	col.add_child(logo_box)
	logo_box.add_child(logo)
	logo.scale = Vector2(0.5, 0.5)
	logo_box.resized.connect(func():
		logo.size = logo.get_combined_minimum_size()
		logo.position = Vector2((logo_box.size.x - logo.size.x * 0.5) * 0.5, -20))
	lobby_info = Label.new()
	lobby_info.add_theme_font_size_override("font_size", 16)
	lobby_info.add_theme_color_override("font_color", Color(0.78, 0.86, 0.68))
	lobby_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(lobby_info)

	var top := HBoxContainer.new()   # your name on the left, the address for friends on the right
	top.add_theme_constant_override("separation", 10)
	col.add_child(top)
	var name_label := Label.new()
	name_label.text = "Your name"
	name_label.add_theme_font_size_override("font_size", 17)
	top.add_child(name_label)
	lobby_name = LineEdit.new()
	lobby_name.max_length = 16
	lobby_name.placeholder_text = "Type your name"
	lobby_name.custom_minimum_size = Vector2(210, 40)
	lobby_name.text_submitted.connect(func(t): Net.set_my_name(t))
	lobby_name.focus_exited.connect(func(): Net.set_my_name(lobby_name.text))
	top.add_child(lobby_name)
	lobby_address = Label.new()
	lobby_address.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lobby_address.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	lobby_address.add_theme_font_size_override("font_size", 18)
	lobby_address.add_theme_color_override("font_color", DungeonTheme.c("coin"))
	top.add_child(lobby_address)
	lobby_copy_btn = _button(top, "Copy", func():
		DisplayServer.clipboard_set(Net.share_address())
		lobby_copy_btn.text = "Copied"
		get_tree().create_timer(1.5).timeout.connect(func(): lobby_copy_btn.text = "Copy"))
	lobby_copy_btn.custom_minimum_size = Vector2(96, 40)

	var gap := Control.new()   # (room for the mushrooms on top of the cards)
	gap.custom_minimum_size = Vector2(0, 6)
	col.add_child(gap)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	col.add_child(row)
	for i in Net.MAX_PLAYERS:
		var card: Control = LOBBY_UI.new()
		card.mode = "card"
		row.add_child(card)
		lobby_cards.append(card)
	var roots: Control = LOBBY_UI.new()
	roots.mode = "roots"
	roots.cards = lobby_cards
	col.add_child(roots)

	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	actions.add_theme_constant_override("separation", 14)
	col.add_child(actions)
	lobby_hero_btn = _button(actions, "Change hero", _open_heroes)
	lobby_ready_btn = _button(actions, "Ready", func():
		var me: Dictionary = Net.lobby.get(Net.my_id(), {})
		Net.lobby_set_ready(not bool(me.get("ready", false))))
	lobby_start_btn = _button(actions, "Start run", _on_lobby_start)
	var leave := _button(actions, "Leave lobby", _back)
	for b in [lobby_hero_btn, lobby_ready_btn, lobby_start_btn, leave, lobby_copy_btn]:
		_moss_button(b)
	lobby_hero_btn.custom_minimum_size = Vector2(200, 48)
	lobby_ready_btn.custom_minimum_size = Vector2(340, 48)
	lobby_start_btn.custom_minimum_size = Vector2(340, 48)
	leave.custom_minimum_size = Vector2(200, 48)
	lobby_note = Label.new()
	lobby_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lobby_note.add_theme_font_size_override("font_size", 15)
	lobby_note.add_theme_color_override("font_color", Color(0.75, 0.8, 0.7, 0.8))
	col.add_child(lobby_note)
	Net.lobby_changed.connect(_on_lobby_changed)

func _on_lobby_changed() -> void:
	# a joined player: the host's lobby answered, so open it (from the Play together screen)
	if Net.is_client() and Net.in_lobby and on_title and not stack.has(lobby_panel):
		_push(lobby_panel)
		return
	if not Net.in_lobby and stack.has(lobby_panel):
		# the lobby closed under us (the host left or started without us): back to Play together
		while not stack.is_empty() and stack.back() != lobby_panel:
			stack.pop_back()
		stack.pop_back()
		if not stack.is_empty():
			_show(stack.back())
		return
	if lobby_panel.visible:
		_refresh_lobby()

func _refresh_lobby() -> void:
	if lobby_panel == null:
		return
	if not lobby_name.has_focus():
		lobby_name.text = "" if Net.my_name() == "Player" else Net.my_name()
	var host := Net.is_host()
	lobby_info.text = "%d of %d players" % [Net.lobby.size(), Net.MAX_PLAYERS]
	var ids := Net.lobby.keys()
	ids.erase(1)   # the host first, then the others in the order they joined
	if Net.lobby.has(1):
		ids.push_front(1)
	for i in lobby_cards.size():
		var id: int = ids[i] if i < ids.size() else 0
		lobby_cards[i].set_player(id, Net.lobby.get(id, {}))
	lobby_copy_btn.visible = host
	lobby_copy_btn.disabled = Net.finding_address
	if host:
		lobby_address.text = "Finding your address..." if Net.finding_address else "Friends join with   " + Net.share_address()
		lobby_note.text = Net.online_note
		if Net.public_address != "":
			lobby_note.text = "On the same Wi-Fi? They can use " + ", ".join(Net.local_addresses())
	else:
		lobby_address.text = "%s's lobby" % str(Net.lobby.get(1, {}).get("name", "Host"))
		lobby_note.text = "The run starts when everyone is ready and the host presses Start run."
	var me: Dictionary = Net.lobby.get(Net.my_id(), {})
	var me_ready := bool(me.get("ready", false))
	lobby_ready_btn.visible = not host
	lobby_ready_btn.text = "Cancel ready" if me_ready else "Ready up"
	lobby_hero_btn.disabled = me_ready and not host   # (un-ready to change hero)
	lobby_start_btn.visible = host
	var all_ready := Net.lobby_all_ready()
	lobby_start_btn.disabled = not all_ready
	if Net.lobby.size() <= 1:
		lobby_start_btn.text = "Start run (alone so far)"
	elif all_ready:
		lobby_start_btn.text = "Start run (%d players)" % Net.lobby.size()
	else:
		lobby_start_btn.text = "Waiting for everyone to be ready"
	var main_btn := lobby_start_btn if host else lobby_ready_btn
	first_focus[lobby_panel] = lobby_hero_btn if main_btn.disabled else main_btn
	if lobby_start_btn.has_focus() and lobby_start_btn.disabled:   # (someone joined: a greyed-out button can't stay picked)
		lobby_hero_btn.grab_focus()

func _on_lobby_start() -> void:
	if not Net.is_host() or not Net.lobby_all_ready():
		return
	main.swap_local_hero(Heroes.current())   # (your hero is made with the title screen: you may have picked another since)
	main.start_net()          # (first, so joined players' heroes have somewhere to arrive)
	Net.start_lobby_game()    # everyone in the lobby loads this run's map
	_on_play()

func _on_join() -> void:
	var addr := coop_address.text.strip_edges()
	if addr == "":
		return
	Engine.set_meta("join_address", addr)
	Net.join(addr)   # once connected, the host's map loads by itself (net.gd)
