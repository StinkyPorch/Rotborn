class_name GameHud
extends CanvasLayer
## In-run HUD, built into the edges of the screen instead of a floating top bar:
## - corner brackets and dark edge bands frame the view
## - bottom left: hero plate (name, level badge, segmented health bar, buff chips)
## - bottom edge: experience bar across the full width
## - top left: round, enemies left, time.  Top right: coins and kills
## - top centre: boss bar.  Right of the hero plate: Q, Shift and Ctrl (ability_slot.gd)
## Also draws the upgrade / shop cards (show_cards).
## main.gd owns the game logic; this file only draws.

const BASE := Vector2(1280, 720)

const MOSS := Color(0.56, 0.8, 0.36)   # the HUD's accent: a cool mossy green
var accent: Color
var gold: Color
var bold: FontVariation
var root: Control

# widgets main.gd reads or writes
var center_label: Label
var prompt_label: Label
var flash: ColorRect
var menu: Control          # card overlay (visible while an upgrade/shop menu is open)

var _frame: Control
var _hp: HudBar
var _stam: HudBar   # thin stamina strip under the health bar; fades out when full
var _xp: HudBar
var _boss: HudBar
var _boss_box: Control
var _boss_name: Label
var _round: Label
var _round_sub: Label
var _coins: Label
var _kills: Label
var _hero_name: Label
var _level: Label
var _hp_text: Label
var _chips: HBoxContainer
const ABILITY_SLOT := preload("res://ability_slot.gd")
var _slots: Array = []   # Q, Shift, Ctrl (ability_slot.gd)
var _plate: Control
var _cards_row: HBoxContainer
var _cards_title: Label
var _cards_sub: Label
var _cards_extra: HBoxContainer
var _card_actions: Array = []   # callables for keys 1..4
const CROSSHAIR := preload("res://crosshair.gd")
const MINIMAP := preload("res://minimap.gd")
var minimap: Control   # top-right radar (minimap.gd)

func build() -> void:
	accent = MOSS   # (2026-12-21: every theme's HUD is mossy green now; was DungeonTheme.c("light"))
	gold = DungeonTheme.c("coin")
	bold = FontVariation.new()
	bold.base_font = ThemeDB.fallback_font
	bold.variation_embolden = 0.7
	process_mode = Node.PROCESS_MODE_ALWAYS
	var dot := CROSSHAIR.new()   # (not in root: the HUD size setting leaves it alone)
	dot.main = get_parent()
	add_child(dot)
	root = Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var vignette := ColorRect.new()
	var vmat := ShaderMaterial.new()
	vmat.shader = load("res://shaders/vignette.gdshader")
	vmat.set_shader_parameter("tint", DungeonTheme.c("bg"))
	vignette.material = vmat
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(vignette)
	vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	flash = ColorRect.new()
	flash.color = Color(1, 0, 0, 0)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(flash)
	flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_frame = HudFrame.new()
	_frame.accent = accent
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_frame)
	_frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_build_tracker()
	_build_party()
	_build_hero_plate()
	_build_boss()
	_build_ability()

	_xp = HudBar.new()
	_xp.fill = DungeonTheme.c("xp")
	_xp.segments = 0
	_xp.slant = 0.0
	_xp.ghost_enabled = false
	root.add_child(_xp)
	_xp.anchor_left = 0.0
	_xp.anchor_right = 1.0
	_xp.anchor_top = 1.0
	_xp.anchor_bottom = 1.0
	_xp.offset_left = 0
	_xp.offset_right = 0
	_xp.offset_top = -7
	_xp.offset_bottom = 0

	# Banner (round starts, boss names, night falls...): upper third of the screen so it never
	# sits on the hero. First line is the headline, the rest a smaller line under it.
	_banner_box = VBoxContainer.new()
	_banner_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_banner_box.add_theme_constant_override("separation", 2)
	_banner_box.anchor_left = 0.5
	_banner_box.anchor_right = 0.5
	_banner_box.offset_left = -560
	_banner_box.offset_right = 560
	_banner_box.offset_top = 128
	_banner_box.offset_bottom = 254
	_banner_box.modulate.a = 0.0
	root.add_child(_banner_box)
	center_label = _label(54, accent.lightened(0.55), 10, true)
	center_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_banner_box.add_child(center_label)
	_banner_sub = _label(22, Color(0.95, 0.93, 0.88), 7)
	_banner_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_banner_box.add_child(_banner_sub)

	# Interaction prompt, Call of Duty zombies style: white text on a dark strip just
	# below the middle of the screen, only while you stand somewhere you can use.
	prompt_label = _label(24, Color(0.97, 0.95, 0.9), 6)
	prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	prompt_label.grow_vertical = Control.GROW_DIRECTION_BOTH
	var strip := StyleBoxFlat.new()
	strip.bg_color = Color(0, 0, 0, 0.55)
	strip.set_corner_radius_all(4)
	strip.content_margin_left = 22
	strip.content_margin_right = 22
	strip.content_margin_top = 8
	strip.content_margin_bottom = 8
	prompt_label.add_theme_stylebox_override("normal", strip)
	prompt_label.visible = false
	root.add_child(prompt_label)
	prompt_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	prompt_label.position.y += 110

	minimap = MINIMAP.new()
	root.add_child(minimap)
	var mw: float = minimap.custom_minimum_size.x
	minimap.anchor_left = 1.0
	minimap.anchor_right = 1.0
	minimap.offset_left = -mw - 20.0
	minimap.offset_right = -20.0
	minimap.offset_top = 48.0   # (under the FPS counter)
	minimap.offset_bottom = 48.0 + mw

	_build_cards()   # (over everything above: the minimap used to shine through the cards)
	set_hud_scale(Settings.hud_scale())
	get_viewport().size_changed.connect(_fit_root)
	_build_quick()
	_build_spectate()

## Shows a banner (first line big, the rest small under it) with a quick punch-in, or fades the
## current one out when text is "". main.gd decides how long it stays.
var _banner_box: VBoxContainer
var _banner_sub: Label
var _banner_tw: Tween
func show_banner(text: String) -> void:
	if _banner_tw != null and _banner_tw.is_valid():
		_banner_tw.kill()
	_banner_tw = create_tween()
	if text == "":
		_banner_tw.tween_property(_banner_box, "modulate:a", 0.0, 0.35)
		return
	var lines := text.split("\n", true, 1)
	var head: String = lines[0]
	center_label.text = head
	# short headlines ("Round 4", boss names) get the big type; sentences stay readable
	var box_w := _banner_box.offset_right - _banner_box.offset_left
	var font_px := 54 if head.length() <= 30 else 32
	var head_w := bold.get_string_size(head, HORIZONTAL_ALIGNMENT_LEFT, -1, font_px).x + 12.0
	if head_w > box_w:   # a little smaller before it wraps
		font_px = maxi(24, int(font_px * box_w / head_w))
	center_label.add_theme_font_size_override("font_size", font_px)
	_banner_sub.text = lines[1] if lines.size() > 1 else ""
	_banner_sub.visible = _banner_sub.text != ""
	_banner_box.pivot_offset = Vector2(box_w * 0.5, 60)
	_banner_box.scale = Vector2(1.18, 1.18)
	_banner_box.modulate.a = 0.0
	_banner_tw.set_parallel(true)
	_banner_tw.tween_property(_banner_box, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_banner_tw.tween_property(_banner_box, "modulate:a", 1.0, 0.18)

func _label(size: int, col: Color, outline: int = 6, use_bold: bool = false) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	l.add_theme_constant_override("outline_size", outline)
	if use_bold:
		l.add_theme_font_override("font", bold)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

# ---------------- HUD size (Settings > Interface, 2026-12-21) ----------------
# The whole HUD is laid out in a smaller (or bigger) rectangle and scaled back up to fill the
# screen, so everything anchored to a corner or an edge stays there, only bigger or smaller.
var _hud_scale := 1.0
func set_hud_scale(s: float) -> void:
	_hud_scale = s
	_fit_root()

func _fit_root() -> void:
	if root == null:
		return
	var view := get_viewport().get_visible_rect().size
	root.set_anchors_preset(Control.PRESET_TOP_LEFT)
	root.position = Vector2.ZERO
	root.scale = Vector2(_hud_scale, _hud_scale)
	root.size = view / _hud_scale
	# The banner and the boss bar keep between the minimap and (co-op) the party list. That only
	# matters when the HUD or the interface is set big: then they get narrower.
	var room := root.size.x - 2.0 * (264.0 if not _party_rows.is_empty() else 184.0)
	_center_width(_banner_box, minf(1120.0, room))
	_center_width(_boss_box, minf(600.0, room))
	_boss.custom_minimum_size.x = minf(600.0, room)
	_fit_tracker()
	_fit_bottom()

## The strip grows with what it says (weather, an omen): shrink it rather than run off both edges
func _fit_tracker() -> void:
	var k := minf(1.0, (root.size.x - 28.0) / maxf(_tracker.size.x, 1.0))
	_tracker.pivot_offset = Vector2(_tracker.size.x * 0.5, 0)
	_tracker.scale = Vector2(k, k)

func _center_width(c: Control, w: float) -> void:
	c.offset_left = -w * 0.5
	c.offset_right = w * 0.5

## Keeps a full-screen CenterContainer's contents on screen: when they need more room than there
## is (big interface size, short window) the whole container is laid out bigger and scaled down
## to fit. At normal sizes nothing changes. (Also used by menus.gd and run_end.gd.)
static func keep_inside(c: CenterContainer) -> void:
	var fit := func() -> void:
		var view := (c.get_parent() as Control).size
		var need := c.get_combined_minimum_size()
		if view.x < 10.0 or need.x < 1.0 or need.y < 1.0:
			return
		var k := minf(1.0, minf(view.x / need.x, view.y / need.y))
		c.scale = Vector2(k, k)
		c.position = Vector2.ZERO
		c.size = view / k
	c.set_anchors_preset(Control.PRESET_TOP_LEFT)
	c.minimum_size_changed.connect(fit)
	(c.get_parent() as Control).resized.connect(fit)
	fit.call()

# ---------------- Run tracker strip (HUD G1, 2026-12-20) ----------------
# One strip across the top middle: the round, how the round stands (enemies left, or the
# countdown to the next one) with the run's time, a little arc with the sun or moon moving
# across it for how far into the day or night you are, the day/night clock and weather, then
# your coins and kills. It replaces the two top corners.
var _day: Label
var _arc: DayArc
var _tracker: PanelContainer
func _build_tracker() -> void:
	var panel := PanelContainer.new()
	_tracker = panel
	panel.resized.connect(_fit_tracker)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := _flat(Color(0.03, 0.06, 0.03, 0.78), accent.darkened(0.35), 1)
	sb.skew = Vector2.ZERO
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	sb.set_corner_radius_all(6)
	panel.add_theme_stylebox_override("panel", sb)
	root.add_child(panel)
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.offset_top = 12
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 14)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	panel.add_child(row)
	_round = _label(26, accent.lightened(0.45), 7, true)
	row.add_child(_round)
	_round_sub = _label(15, Color(0.86, 0.9, 0.8), 5)
	_round_sub.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(_round_sub)
	row.add_child(_sep())
	_arc = DayArc.new()
	_arc.custom_minimum_size = Vector2(54, 30)
	row.add_child(_arc)
	_day = _label(15, Color(0.86, 0.9, 0.8), 5)
	row.add_child(_day)
	row.add_child(_sep())
	var ci := HudIcon.new()
	ci.kind = "coin"
	ci.color = gold
	ci.custom_minimum_size = Vector2(26, 26)
	row.add_child(ci)
	_coins = _label(22, gold.lightened(0.2), 6, true)
	row.add_child(_coins)
	var ki := HudIcon.new()
	ki.kind = "skull"
	ki.color = Color(0.9, 0.88, 0.82)
	ki.custom_minimum_size = Vector2(26, 26)
	row.add_child(ki)
	_kills = _label(22, Color(0.93, 0.9, 0.85), 6, true)
	row.add_child(_kills)
	for c in [_round, _round_sub, _day, _coins, _kills]:
		(c as Label).vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		(c as Label).size_flags_vertical = Control.SIZE_SHRINK_CENTER

func _sep() -> Control:
	var r := ColorRect.new()
	r.color = Color(accent, 0.35)
	r.custom_minimum_size = Vector2(1, 26)
	r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r

# ---------------- Party list (HUD G1, co-op) ----------------
# Your teammates down the left, like an MMO party frame: a dot in their hero's colour, their
# name and hero, level, and health. Down, the row greys out with DOWN and the revive filling
# in; the one you're watching while you're down is outlined. Hidden when you're alone.
var _party: VBoxContainer
var _party_rows: Array = []   # [PanelContainer, dot ColorRect, name Label, level Label, HudBar, revive HudBar]
func _build_party() -> void:
	_party = VBoxContainer.new()
	_party.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_party.add_theme_constant_override("separation", 6)
	_party.position = Vector2(22, 96)
	root.add_child(_party)

func _party_row() -> Array:
	var pc := PanelContainer.new()
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pc.custom_minimum_size = Vector2(236, 0)
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 2)
	pc.add_child(v)
	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_theme_constant_override("separation", 7)
	v.add_child(top)
	var dot := ColorRect.new()
	dot.custom_minimum_size = Vector2(10, 10)
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(dot)
	var nm := _label(14, Color(0.95, 0.95, 0.92), 4, true)
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nm.clip_text = true
	top.add_child(nm)
	var lv := _label(13, Color(0.8, 0.86, 0.74), 4)
	top.add_child(lv)
	var hp := HudBar.new()
	hp.fill = Color(0.9, 0.16, 0.22)
	hp.fill_hi = Color(1.0, 0.45, 0.4)
	hp.segments = 0
	hp.slant = 2.0
	hp.custom_minimum_size = Vector2(214, 9)
	v.add_child(hp)
	var rv := HudBar.new()
	rv.fill = Color(0.45, 1.0, 0.55)
	rv.ghost_enabled = false
	rv.segments = 0
	rv.slant = 0.0
	rv.max_value = 1.0
	rv.custom_minimum_size = Vector2(214, 3)
	v.add_child(rv)
	_party.add_child(pc)
	return [pc, dot, nm, lv, hp, rv]

func _refresh_party(m: Node) -> void:
	var team: Array = []
	for p in m.players:
		if p != m.player and is_instance_valid(p):
			team.append(p)
	while _party_rows.size() < team.size():
		_party_rows.append(_party_row())
		_fit_root()
	for i in _party_rows.size():
		var r: Array = _party_rows[i]
		var pc: PanelContainer = r[0]
		pc.visible = i < team.size()
		if not pc.visible:
			continue
		var p: Player = team[i]
		var col: Color = p.hero.get("color", accent) if not p.hero.is_empty() else accent
		var down: bool = p.is_dead
		var watched: bool = m.spectating == p
		var key := "%s|%s|%s" % [col.to_html(), down, watched]
		if pc.get_meta("style", "") != key:   # restyle only when something changed
			pc.set_meta("style", key)
			var sb := _flat(Color(0.025, 0.05, 0.025, 0.8), accent.lightened(0.3) if watched else (Color(0.4, 0.4, 0.42) if down else col.darkened(0.3)), 2 if watched else 1)
			sb.skew = Vector2.ZERO
			sb.content_margin_left = 8
			sb.content_margin_right = 8
			sb.content_margin_top = 4
			sb.content_margin_bottom = 5
			pc.add_theme_stylebox_override("panel", sb)
			(r[1] as ColorRect).color = Color(0.45, 0.45, 0.47) if down else col
			pc.modulate = Color(0.75, 0.75, 0.78) if down else Color.WHITE
			(r[2] as Label).add_theme_color_override("font_color", Color(1.0, 0.45, 0.45) if down else Color(0.95, 0.95, 0.92))
		var name_text := "%s  (%s)" % [p.display_name(), p.hero_name] if p.display_name() != p.hero_name else p.hero_name
		(r[2] as Label).text = ("DOWN  " if down else "") + name_text
		(r[3] as Label).text = "Lv %d" % p.level
		var hp: HudBar = r[4]
		hp.max_value = p.max_hp
		hp.value = maxf(0.0, p.hp)
		var rv: HudBar = r[5]
		rv.visible = down
		if down:
			rv.value = clampf(p.revive_progress / maxf(p.revive_need(), 0.01), 0.0, 1.0)

func _build_hero_plate() -> void:
	var plate := HudPlate.new()
	plate.accent = accent
	_plate = plate
	root.add_child(plate)
	plate.anchor_top = 1.0   # bottom centre, the ability just right of it (HUD G1)
	plate.anchor_bottom = 1.0
	plate.anchor_left = 0.5
	plate.anchor_right = 0.5
	plate.offset_left = -257
	plate.offset_right = -257 + 420
	plate.offset_top = -112
	plate.offset_bottom = -18
	# level badge (diamond) on the left
	var badge := HudIcon.new()
	badge.kind = "badge"
	badge.color = accent
	badge.position = Vector2(12, 18)
	badge.size = Vector2(58, 58)
	plate.add_child(badge)
	_level = _label(24, Color.WHITE, 6, true)
	_level.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_level.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_level.position = Vector2(12, 18)
	_level.size = Vector2(58, 58)
	plate.add_child(_level)
	_hero_name = _label(18, accent.lightened(0.5), 5, true)
	_hero_name.position = Vector2(84, 8)
	_hero_name.size = Vector2(226, 26)   # (up to the health number: a long "WATCHING ..." ran under it)
	_hero_name.clip_text = true
	_hero_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	plate.add_child(_hero_name)
	_hp_text = _label(16, Color(1, 0.92, 0.92), 5, true)
	_hp_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hp_text.position = Vector2(260, 10)
	_hp_text.size = Vector2(140, 22)
	plate.add_child(_hp_text)
	_hp = HudBar.new()
	_hp.fill = Color(0.9, 0.16, 0.22)
	_hp.fill_hi = Color(1.0, 0.45, 0.4)
	_hp.segments_every = 25.0
	_hp.position = Vector2(84, 36)
	_hp.size = Vector2(318, 24)
	plate.add_child(_hp)
	_stam = HudBar.new()
	_stam.fill = Color(0.95, 0.78, 0.3)
	_stam.fill_hi = Color(1.0, 0.93, 0.6)
	_stam.ghost_enabled = false
	_stam.slant = 3.0
	_stam.position = Vector2(84, 61)
	_stam.size = Vector2(300, 4)
	_stam.max_value = Player.STAMINA_MAX
	_stam.value = Player.STAMINA_MAX
	_stam.modulate.a = 0.0
	plate.add_child(_stam)
	_chips = HBoxContainer.new()
	_chips.add_theme_constant_override("separation", 8)
	_chips.position = Vector2(84, 66)
	plate.add_child(_chips)

func _build_boss() -> void:
	_boss_box = VBoxContainer.new()
	_boss_box.visible = false
	_boss_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_boss_box.anchor_left = 0.5
	_boss_box.anchor_right = 0.5
	_boss_box.offset_left = -300
	_boss_box.offset_right = 300
	_boss_box.offset_top = 66   # (under the tracker strip)
	_boss_box.offset_bottom = 122
	root.add_child(_boss_box)
	_boss_name = _label(22, DungeonTheme.c("boss_trim").lightened(0.4), 7, true)
	_boss_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss_box.add_child(_boss_name)
	_boss = HudBar.new()
	_boss.fill = DungeonTheme.c("boss_trim")
	_boss.fill_hi = DungeonTheme.c("boss_trim").lightened(0.5)
	_boss.custom_minimum_size = Vector2(600, 18)
	_boss.segments = 10
	_boss_box.add_child(_boss)

func _build_ability() -> void:
	for i in 3:   # Q, Shift, Ctrl
		var s = ABILITY_SLOT.new()
		s.accent = accent
		root.add_child(s)
		s.anchor_left = 0.5
		s.anchor_right = 0.5
		s.anchor_top = 1.0
		s.anchor_bottom = 1.0
		s.visible = false
		_slots.append(s)

const SLOT_X := [[179.0, 257.0], [271.0, 341.0], [355.0, 425.0]]   # from the middle of the screen
const SLOT_BOTTOM := -38.0
## The hero plate and the three slots sit together at the bottom. With a big HUD on a small or
## narrow screen the row moves left as far as it must, so Ctrl stays on screen.
func _fit_bottom() -> void:
	if _slots.is_empty() or _plate == null:
		return
	var half := root.size.x * 0.5
	var shift := minf(maxf(0.0, SLOT_X[2][1] + 20.0 - half), maxf(0.0, half - 262.0))
	_plate.offset_left = -257.0 - shift
	_plate.offset_right = -257.0 + 420.0 - shift
	for i in 3:
		_slots[i].offset_left = SLOT_X[i][0] - shift
		_slots[i].offset_right = SLOT_X[i][1] - shift
		_slots[i].offset_bottom = SLOT_BOTTOM
		_slots[i].offset_top = SLOT_BOTTOM - (SLOT_X[i][1] - SLOT_X[i][0])

## Spectating (co-op, down and watching a teammate): who you watch, the keys and how you get
## back up, in a box low on the screen so it's out of the way (it used to sit under the middle)
var _spectate_box: Label
func _build_spectate() -> void:
	_spectate_box = _label(16, Color(0.95, 0.95, 0.92), 5)
	_spectate_box.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0.5)
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	_spectate_box.add_theme_stylebox_override("normal", sb)
	_spectate_box.visible = false
	root.add_child(_spectate_box)
	_spectate_box.anchor_left = 0.5
	_spectate_box.anchor_right = 0.5
	_spectate_box.anchor_top = 1.0
	_spectate_box.anchor_bottom = 1.0
	_spectate_box.offset_left = 0
	_spectate_box.offset_right = 0
	_spectate_box.offset_top = SPECTATE_Y
	_spectate_box.offset_bottom = SPECTATE_Y
	_spectate_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_spectate_box.grow_vertical = Control.GROW_DIRECTION_BEGIN

const SPECTATE_Y := -122.0   # bottom edge: just above the hero plate row
func show_spectate(text: String) -> void:
	_spectate_box.visible = text != ""
	if _spectate_box.text != text:
		_spectate_box.text = text
	var y := SPECTATE_Y - (124.0 if quick.visible else 0.0)   # (an upgrade strip open: sit above it)
	if _spectate_box.offset_bottom != y:
		_spectate_box.offset_bottom = y
		_spectate_box.offset_top = y

## Called every frame by main.gd. The hero plate, experience bar and ability slot show
## main.hud_hero(): your hero, or the teammate you're watching while you're down (their
## health, level and buffs). Coins and kills stay your own.
var _arc_drawn := Vector2(-1, -1)
var _night_shown := -1   # 0 day, 1 night, as last styled
func refresh(m: Node) -> void:
	minimap.main = m
	var me: Player = m.player
	var p: Player = m.hud_hero()
	var watching := p != me
	var t := int(m.elapsed)
	var left: int = (m.to_spawn + m.rounds.coming()) + m.get_tree().get_nodes_in_group("enemies").size()
	var wait := ceili(maxf(0.0, m.intermission))
	if m.round_num == 0 and not m.round_active:   # before the first round: no "ROUND 0"
		_round.text = "GET READY"
		_round_sub.text = "first round in %d" % wait
	else:
		_round.text = "ROUND %d" % m.round_num
		_round_sub.text = ("%d left" % left if m.round_active else "next in %d" % wait) + "   %d:%02d" % [floori(t / 60.0), t % 60]
	var dt: String = m.day_text()
	if _day.text != dt:
		_day.text = dt
	var cyc: float = m.clock
	_arc.night = m.is_night
	_arc.frac = clampf(cyc / m.DAY_LEN if not m.is_night else (cyc - m.DAY_LEN) / m.NIGHT_LEN, 0.0, 1.0)
	var arc_now := Vector2(roundf(_arc.frac * 400.0), float(m.is_night))   # (it creeps: redrawn only when it has moved)
	if arc_now != _arc_drawn:
		_arc_drawn = arc_now
		_arc.queue_redraw()
	if int(m.is_night) != _night_shown:   # theme overrides re-layout the label: only on change
		_night_shown = int(m.is_night)
		_day.add_theme_color_override("font_color", Color(0.62, 0.7, 1.0) if m.is_night else Color(0.95, 0.88, 0.62))
	_refresh_party(m)
	_coins.text = str(me.coins)
	_kills.text = str(me.kills)
	_level.text = str(p.level)
	_hero_name.text = ("WATCHING  " + p.display_name() + ("  (%s)" % p.hero_name if p.display_name() != p.hero_name else "")).to_upper() if watching else p.hero_name.to_upper()
	_hp.max_value = p.max_hp
	_hp.value = maxf(0.0, p.hp)
	_hp_text.text = "%d / %d" % [ceili(maxf(0.0, p.hp)), int(p.max_hp)]
	# stamina: shows while it's being used, fades out once full again, flashes red when it ran out
	_stam.max_value = Player.STAMINA_MAX
	_stam.value = p.stamina
	var stam_show := 0.0 if p.is_dead or p.stamina >= Player.STAMINA_MAX - 0.01 else 1.0
	_stam.modulate.a = move_toward(_stam.modulate.a, stam_show, m.get_process_delta_time() * (6.0 if stam_show > 0.0 else 2.0))
	var deny := clampf(p.stamina_denied / 0.4, 0.0, 1.0)
	_stam.modulate = Color(1.0, 1.0 - 0.7 * deny, 1.0 - 0.7 * deny, _stam.modulate.a if deny <= 0.0 else 1.0)
	_xp.max_value = p.xp_needed
	_xp.value = p.xp
	# buff chips
	var chips: Array = []
	if p.rush_time > 0.0:
		chips.append(["%s %.0fs" % [DungeonTheme.s("rush_name"), ceilf(p.rush_time)], DungeonTheme.c("rush")])
	var hp_pool = m.scenery.healing
	if hp_pool.holds(p) and hp_pool.open():
		chips.append(["HEALING +%d/s  %d LEFT" % [int(hp_pool.HEAL), ceili(hp_pool.left)], hp_pool.COL])
	for extra in p.status_chips():
		chips.append(extra)
	if watching:   # you, while you watch: down, and how far along a revive is
		var need: float = me.revive_need()
		chips.append(["YOU: DOWN" if me.revive_progress <= 0.01 else "YOU: REVIVING %d%%" % roundi(100.0 * minf(me.revive_progress / need, 1.0)),
			Color(1.0, 0.4, 0.4) if me.revive_progress <= 0.01 else Color(0.55, 1.0, 0.65)])
	_set_chips(chips)
	# boss
	var b = m.boss
	var show_boss: bool = m.round_active and b != null and is_instance_valid(b) and not b.dead   # (a mini boss off a boss round has it too)
	_boss_box.visible = show_boss
	if show_boss:
		_boss_name.text = m.boss_title.to_upper()
		_boss.max_value = b.max_hp
		_boss.value = maxf(0.0, b.hp)
	# ability
	var ab: Dictionary = p.ability_info()
	for i in 3:
		_slots[i].visible = not ab.is_empty()
		if ab.is_empty():
			continue
		_slots[i].key = (["Y", "B", "RB"] if m.using_pad else ["Q", "SHIFT", "CTRL"])[i]
		_slots[i].chime = not watching
		_slots[i].set_state(ab if i == 0 else p.moves.info(i - 1), p.hero_id + ["2", "0", "1"][i], p.get_instance_id())

func _set_chips(chips: Array) -> void:
	var kids := _chips.get_children()
	for i in maxi(kids.size(), chips.size()):
		if i >= chips.size():
			kids[i].visible = false
			continue
		var chip: Label
		if i < kids.size():
			chip = kids[i]
		else:
			chip = _label(13, Color.WHITE, 4, true)
			var sb := StyleBoxFlat.new()
			sb.set_corner_radius_all(3)
			sb.content_margin_left = 8
			sb.content_margin_right = 8
			sb.content_margin_top = 1
			sb.content_margin_bottom = 1
			sb.set_border_width_all(1)
			chip.add_theme_stylebox_override("normal", sb)
			_chips.add_child(chip)
		chip.visible = true
		chip.text = chips[i][0]
		var col: Color = chips[i][1]
		if chip.get_meta("col", Color(0, 0, 0, 0)) != col:   # restyle only when the color changes
			chip.set_meta("col", col)
			var sb2: StyleBoxFlat = chip.get_theme_stylebox("normal")
			sb2.bg_color = Color(col.darkened(0.6), 0.85)
			sb2.border_color = col

# ---------------- Upgrade / shop cards ----------------
func _build_cards() -> void:
	menu = Control.new()
	menu.visible = false
	root.add_child(menu)
	menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.03, 0.0, 0.62)
	menu.add_child(dim)
	_cards_dim = dim
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	menu.add_child(center)
	keep_inside(center)
	menu.visibility_changed.connect(func(): _banner_box.visible = not menu.visible)   # (a banner showed through behind the title)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	center.add_child(col)
	_cards_title = _label(38, accent.lightened(0.5), 10, true)
	_cards_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_cards_title)
	_cards_sub = _label(17, Color(0.82, 0.88, 0.76), 6)
	_cards_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_cards_sub)
	_cards_row = HBoxContainer.new()
	_cards_row.add_theme_constant_override("separation", 22)
	_cards_row.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_child(_cards_row)
	_cards_extra = HBoxContainer.new()
	_cards_extra.add_theme_constant_override("separation", 14)
	_cards_extra.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_child(_cards_extra)

## cards: [{name, desc, tag, icon, color, price (optional, -1 = none), disabled, action}]
## extras: [[text, callable, disabled]] small buttons under the cards (reroll, leave)
## opts: header = a control shown in place of the title (the merchant's), cancel = what E, Esc
## or B does (else they do nothing here). With a cancel, focus starts on the last extra button, so
## a jump press as the screen opens can't buy anything.
var _cards_header: Control
var _cards_dim: ColorRect
var _cards_cancel := Callable()
func show_cards(title: String, sub: String, cards: Array, extras: Array, opts: Dictionary = {}) -> void:
	var head: Control = opts.get("header")
	if _cards_header != head:
		if _cards_header != null:
			_cards_header.hide()
		_cards_header = head
		if head != null:
			if head.get_parent() == null:
				_cards_title.get_parent().add_child(head)
				_cards_title.get_parent().move_child(head, 0)
			head.show()
	_cards_title.visible = head == null
	_cards_dim.color.a = 0.62 if head == null else 0.93   # (nothing to watch behind the merchant's)
	_cards_cancel = opts.get("cancel", Callable())
	for c in _cards_row.get_children():
		_cards_row.remove_child(c)
		c.queue_free()
	for c in _cards_extra.get_children():
		_cards_extra.remove_child(c)
		c.queue_free()
	_cards_title.text = title
	_cards_sub.text = sub
	_card_actions.clear()
	var first: Control = null
	for i in cards.size():
		var d: Dictionary = cards[i]
		var card := UpgradeCard.new()
		card.setup(d, i + 1, bold)
		card.picked.connect(func():   # (not while it's still being dealt: a jump press as the cards opened picked the first one)
			if card.modulate.a > 0.95:
				d["action"].call())
		_cards_row.add_child(card)
		_card_actions.append(d["action"] if not d.get("disabled", false) else Callable())
		if first == null and not d.get("disabled", false):
			first = card
		# deal-in animation
		card.modulate.a = 0.0
		var tw := card.create_tween()
		tw.tween_interval(0.06 * i)
		tw.tween_property(card, "modulate:a", 1.0, 0.18)
	# left / right step from card to card (by distance alone, the button underneath was "nearer"
	# than the next ware, so a controller fell onto Leave halfway along the merchant's row)
	var row := _cards_row.get_children()
	for i in row.size():
		row[i].focus_neighbor_left = row[i].get_path_to(row[maxi(i - 1, 0)])
		row[i].focus_neighbor_right = row[i].get_path_to(row[mini(i + 1, row.size() - 1)])
		row[i].focus_neighbor_top = NodePath(".")
	for e in extras:
		var b := Button.new()
		b.text = e[0]
		b.disabled = e[2]
		b.custom_minimum_size = Vector2(240, 42)
		b.add_theme_font_override("font", bold)
		b.add_theme_stylebox_override("normal", _flat(Color(0.05, 0.08, 0.045, 0.92), accent.darkened(0.35), 2))
		b.add_theme_stylebox_override("hover", _flat(Color(0.08, 0.14, 0.07, 0.95), accent, 2))
		b.add_theme_stylebox_override("pressed", _flat(Color(0.1, 0.18, 0.09, 0.95), accent.lightened(0.3), 2))
		b.add_theme_stylebox_override("focus", _flat(Color(0.08, 0.14, 0.07, 0.95), accent.lightened(0.3), 2))
		b.add_theme_stylebox_override("disabled", _flat(Color(0.04, 0.05, 0.035, 0.7), Color(0.3, 0.3, 0.3, 0.6), 1))
		b.pressed.connect(e[1])
		_cards_extra.add_child(b)
	menu.show()
	if _cards_cancel.is_valid() and _cards_extra.get_child_count() > 0:
		first = _cards_extra.get_child(-1)
	_cards_first = first
	focus_cards.call_deferred()

## Puts the keys / controller on the cards (when they open, and when the pause menu closes over them)
var _cards_first: Control
func focus_cards() -> void:
	if is_instance_valid(_cards_first) and _cards_first.is_inside_tree():
		_cards_first.grab_focus()

func _flat(bg: Color, border: Color, bw: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(3)
	s.skew = Vector2(0.12, 0)
	s.content_margin_left = 14
	s.content_margin_right = 14
	return s

# ---------------- Quick picks (co-op, 2026-12-19) ----------------
# With teammates the game can't pause, and the full card overlay left you standing still
# taking hits. Upgrade picks there show as this strip along the bottom instead: you keep
# moving and fighting, and press 1, 2 or 3 (main.gd handles the keys).

var quick: Control
var _quick_title: Label
var _quick_coins: Label
var _quick_coin_icon: Control
var _quick_row: HBoxContainer
var _quick_hint: Label
var _quick_slots: Array = []   # QuickCards
func _build_quick() -> void:
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 6)
	box.alignment = BoxContainer.ALIGNMENT_END
	box.visible = false
	root.add_child(box)
	box.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	box.offset_left = -430.0
	box.offset_right = 430.0
	box.offset_top = -232.0
	box.offset_bottom = -122.0
	box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH   # (2026-12-21: four cards overflowed to the right only)
	quick = box
	# one bar over the cards: what it is, your coins (at the altar), and the keys
	var bar := PanelContainer.new()
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var pad := StyleBoxEmpty.new()
	pad.content_margin_left = 22
	pad.content_margin_right = 22
	pad.content_margin_top = 3
	pad.content_margin_bottom = 3
	bar.add_theme_stylebox_override("panel", pad)
	bar.draw.connect(func():
		var s := bar.size
		var cut := 10.0
		var pts := PackedVector2Array([Vector2(cut, 0), Vector2(s.x, 0), Vector2(s.x, s.y - cut), Vector2(s.x - cut, s.y), Vector2(0, s.y), Vector2(0, cut)])
		bar.draw_colored_polygon(pts, Color(0.025, 0.05, 0.025, 0.92))
		pts.append(pts[0])
		bar.draw_polyline(pts, Color(accent, 0.7), 1.5, true))
	box.add_child(bar)
	var line := HBoxContainer.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_theme_constant_override("separation", 10)
	bar.add_child(line)
	_quick_title = _label(20, accent.lightened(0.5), 5, true)
	line.add_child(_quick_title)
	_quick_coin_icon = Control.new()
	_quick_coin_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_quick_coin_icon.custom_minimum_size = Vector2(20, 20)
	_quick_coin_icon.draw.connect(func():
		var c := _quick_coin_icon.size * 0.5
		_quick_coin_icon.draw_circle(c + Vector2(0, 1), 9.0, gold.darkened(0.35))
		_quick_coin_icon.draw_circle(c + Vector2(0, 1), 6.5, gold))
	line.add_child(_quick_coin_icon)
	_quick_coins = _label(20, gold, 5, true)
	line.add_child(_quick_coins)
	_quick_hint = _label(15, Color(0.86, 0.9, 0.8), 4)
	_quick_hint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(_quick_hint)
	_quick_row = HBoxContainer.new()
	_quick_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_quick_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_quick_row.add_theme_constant_override("separation", 10)
	box.add_child(_quick_row)

## items: [{name, desc, color, icon}], and at the altar price, disabled, note
func show_quick(title: String, items: Array, hint: String) -> void:
	var again := quick.visible and _quick_title.text == title.to_upper() and _quick_slots.size() == items.size()   # (after buying: no new deal-in)
	for c in _quick_row.get_children():
		_quick_row.remove_child(c)
		c.queue_free()
	_quick_slots.clear()
	_quick_title.text = title.to_upper()
	var shop: bool = not items.is_empty() and items[0].has("price")
	_quick_coin_icon.visible = shop
	_quick_coins.visible = shop
	set_quick_hint(hint)
	var n := maxi(items.size(), 1)
	var wide := minf(278.0 if n < 4 else 226.0, (root.size.x - 48.0 - 10.0 * (n - 1)) / n)   # (a big HUD leaves less room)
	var tall := 0.0
	for i in items.size():
		var card := QuickCard.new()
		card.setup(items[i], i + 1, bold)
		tall = maxf(tall, card.fit(wide))
		_quick_row.add_child(card)
		_quick_slots.append(card)
		if not again:
			card.modulate.a = 0.0
			card.create_tween().tween_property(card, "modulate:a", 1.0, 0.15).set_delay(0.05 * i)
	for card in _quick_slots:
		card.custom_minimum_size.y = tall
	quick.show()

## Controller: outline the choice LT will take
func quick_highlight(idx: int) -> void:
	for i in _quick_slots.size():
		_quick_slots[i].chosen = i == idx
		_quick_slots[i].queue_redraw()

func hide_quick() -> void:
	quick.hide()

## The bar's keys (and your coins at the altar), without redrawing the choices
func set_quick_hint(hint: String) -> void:
	if _quick_hint.text != hint:
		_quick_hint.text = hint
	var p = get_parent().get("player")
	if _quick_coins.visible and p != null and _quick_coins.text != str(p.coins):
		_quick_coins.text = str(p.coins)

func _unhandled_key_input(event: InputEvent) -> void:
	if not menu.visible or not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var key: int = event.physical_keycode
	var idx: int = key - (KEY_KP_1 if key >= KEY_KP_1 and key <= KEY_KP_9 else KEY_1)
	if idx >= 0 and idx < _card_actions.size():
		get_viewport().set_input_as_handled()
		if _card_actions[idx].is_valid():
			_card_actions[idx].call()
		else:
			Sfx.play("hurt", -8.0, 1.5)   # sold, or not enough coins

## Screens you can walk away from (the merchant's): E, Esc or B leaves
func _input(event: InputEvent) -> void:
	if not menu.visible or not _cards_cancel.is_valid() or event.is_echo():
		return
	if event.is_action_pressed("interact") or event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
		var pause_menu = get_tree().current_scene.get("menus")
		if pause_menu != null and pause_menu.is_open():
			return
		get_viewport().set_input_as_handled()
		_cards_cancel.call()

# =====================================================================
# Small drawing helpers (inner classes, so the HUD stays in one file)
# =====================================================================

## Corner brackets plus dark bands along the top and bottom edges
## The tracker strip's day/night arc: a sun (or moon) moving along a little arch
class DayArc extends Control:
	var frac := 0.0
	var night := false
	func _draw() -> void:
		var c := Vector2(size.x * 0.5, size.y - 3.0)
		var r := Vector2(size.x * 0.5 - 4.0, size.y - 8.0)
		var pts := PackedVector2Array()
		for i in 25:
			var a := PI + PI * i / 24.0
			pts.append(c + Vector2(cos(a) * r.x, sin(a) * r.y))
		draw_polyline(pts, Color(0.45, 0.6, 0.38, 0.6), 1.5, true)
		var done := PackedVector2Array()
		for i in int(frac * 24.0) + 1:
			done.append(pts[i])
		var col := Color(0.7, 0.8, 1.0) if night else Color(1.0, 0.82, 0.3)
		if done.size() > 1:
			draw_polyline(done, col, 2.0, true)
		var a2 := PI + PI * frac
		var at := c + Vector2(cos(a2) * r.x, sin(a2) * r.y)
		draw_circle(at, 4.5, col)
		if night:   # a crescent: bite out of the moon
			draw_circle(at + Vector2(2.0, -1.5), 3.6, Color(0.03, 0.06, 0.03, 0.95))

class HudFrame extends Control:
	var accent: Color
	func _draw() -> void:
		var s := size
		var band := Color(0, 0, 0, 0.0)
		# soft dark bands so the HUD sits in the frame, not on top of the scene
		draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(s.x, 0), Vector2(s.x, 70), Vector2(0, 70)]),
			PackedColorArray([Color(0, 0, 0, 0.55), Color(0, 0, 0, 0.55), band, band]))
		draw_polygon(PackedVector2Array([Vector2(0, s.y - 130), Vector2(s.x, s.y - 130), Vector2(s.x, s.y), Vector2(0, s.y)]),
			PackedColorArray([band, band, Color(0, 0, 0, 0.6), Color(0, 0, 0, 0.6)]))
		var c := Color(accent, 0.75)
		var L := 46.0
		var m := 12.0
		for corner in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)]:
			var o := Vector2(m + corner.x * (s.x - 2.0 * m), m + corner.y * (s.y - 2.0 * m))
			var dx := -1.0 if corner.x > 0.5 else 1.0
			var dy := -1.0 if corner.y > 0.5 else 1.0
			draw_polyline(PackedVector2Array([o + Vector2(0, dy * L), o, o + Vector2(dx * L, 0)]), c, 2.0, true)
			draw_rect(Rect2(o + Vector2(dx * 5.0 - 2.0, dy * 5.0 - 2.0), Vector2(4, 4)), c)

## Angled backing plate for the hero panel
class HudPlate extends Control:
	var accent: Color
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var s := size
		var cut := 18.0
		var pts := PackedVector2Array([Vector2(0, 0), Vector2(s.x - cut, 0), Vector2(s.x, cut), Vector2(s.x, s.y), Vector2(cut, s.y), Vector2(0, s.y - cut)])
		draw_colored_polygon(pts, Color(0.025, 0.05, 0.025, 0.78))
		var outline := pts.duplicate()
		outline.append(pts[0])
		draw_polyline(outline, Color(accent, 0.55), 1.5, true)
		draw_line(Vector2(cut, 3), Vector2(s.x * 0.55, 3), Color(accent, 0.9), 2.0)

## Bar with a bevel, slanted ends, segment ticks and a delayed "ghost" when it drops
class HudBar extends Control:
	var fill := Color(0.9, 0.2, 0.2)
	var fill_hi := Color(-1, 0, 0)   # top highlight; default = fill lightened
	var max_value := 1.0
	var value := 1.0
	var segments := 0          # fixed number of ticks, or...
	var segments_every := 0.0  # ...one tick per this much value
	var slant := 8.0
	var ghost_enabled := true
	var _ghost := 1.0
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	var _drawn := Vector3(-1, -1, -1)   # (fill, ghost, max) last drawn
	func _process(delta: float) -> void:
		var f := clampf(value / maxf(max_value, 0.001), 0.0, 1.0)
		if f >= _ghost or not ghost_enabled:
			_ghost = f
		else:
			_ghost = move_toward(_ghost, f, delta * 0.6)
		var now := Vector3(f, _ghost, max_value)
		if not now.is_equal_approx(_drawn) or size != _drawn_size:
			_drawn = now
			_drawn_size = size
			queue_redraw()
	var _drawn_size := Vector2.ZERO
	func _shape(x0: float, x1: float) -> PackedVector2Array:
		var h := size.y
		return PackedVector2Array([Vector2(x0 + slant, 0), Vector2(x1 + slant, 0), Vector2(x1, h), Vector2(x0, h)])
	func _draw() -> void:
		var w := size.x - slant
		var h := size.y
		var f := clampf(value / maxf(max_value, 0.001), 0.0, 1.0)
		draw_colored_polygon(_shape(0, w), Color(0.0, 0.0, 0.0, 0.7))
		if ghost_enabled and _ghost > f:
			draw_colored_polygon(_shape(w * f, w * _ghost), Color(1.0, 0.95, 0.85, 0.55))
		if f > 0.0:
			draw_colored_polygon(_shape(0, w * f), fill)
			var hi := fill.lightened(0.35) if fill_hi.r < 0.0 else fill_hi
			var top := PackedVector2Array([Vector2(slant, 0), Vector2(w * f + slant, 0), Vector2(w * f + slant * 0.65, h * 0.35), Vector2(slant * 0.65, h * 0.35)])
			draw_colored_polygon(top, Color(hi, 0.55))
		var n := segments
		if segments_every > 0.0:
			# one tick per segments_every, but never more than about one per 6 px: with a big
			# health pool (or a billion in a test) it used to draw thousands of lines
			var step := segments_every
			while max_value / step > maxf(w / 6.0, 4.0):
				step *= 2.0
			n = int(max_value / step)
		if n > 1:
			for i in range(1, n):
				var x := w * float(i) / n
				draw_line(Vector2(x + slant, 0), Vector2(x, h), Color(0, 0, 0, 0.55), 2.0)
		var border := _shape(0, w)
		border.append(border[0])
		draw_polyline(border, Color(1, 1, 1, 0.35), 1.5, true)

## Little vector icons: coin, skull, level badge
class HudIcon extends Control:
	var kind := "coin"
	var color := Color.WHITE
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		if custom_minimum_size == Vector2.ZERO:
			custom_minimum_size = Vector2(30, 30)
	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.5
		match kind:
			"coin":
				draw_circle(c, r * 0.8, color.darkened(0.25))
				draw_circle(c, r * 0.62, color)
				draw_arc(c, r * 0.8, 0, TAU, 24, Color(0, 0, 0, 0.6), 2.0, true)
				draw_rect(Rect2(c - Vector2(r * 0.12, r * 0.35), Vector2(r * 0.24, r * 0.7)), color.darkened(0.4))
			"skull":
				draw_circle(c + Vector2(0, -r * 0.12), r * 0.62, color)
				draw_rect(Rect2(c + Vector2(-r * 0.35, r * 0.2), Vector2(r * 0.7, r * 0.45)), color)
				draw_circle(c + Vector2(-r * 0.25, -r * 0.1), r * 0.17, Color(0.05, 0.05, 0.08))
				draw_circle(c + Vector2(r * 0.25, -r * 0.1), r * 0.17, Color(0.05, 0.05, 0.08))
			"badge":
				var pts := PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)])
				draw_colored_polygon(pts, Color(color.darkened(0.55), 0.95))
				var o := pts.duplicate()
				o.append(pts[0])
				draw_polyline(o, color, 2.5, true)
				var inner := PackedVector2Array()
				for p in pts:
					inner.append(c + (p - c) * 0.78)
				inner.append(inner[0])
				draw_polyline(inner, Color(color, 0.45), 1.0, true)

## One upgrade / shop card. Coloured header band, vector icon, name, text, price.
## The strip's small card: the upgrade card lying down. Icon panel on the left, name and text
## beside it, the price on a tag (2026-12-23; they were plain slanted boxes). Only drawn: the keys do the picking.
class QuickCard extends UpgradeCard:
	const SIDE := 58.0
	var chosen := false
	var _lines: Array = []
	func setup(data: Dictionary, n: int, f: Font) -> void:
		d = data
		num = n
		col = data.get("color", Color(0.4, 0.9, 0.9))
		bold_font = f
		disabled = data.get("disabled", false)
		flat = true
		focus_mode = Control.FOCUS_NONE
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		for st in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
			add_theme_stylebox_override(st, StyleBoxEmpty.new())
	## Wraps the text for this width; the height it needs
	func fit(wide: float) -> float:
		_lines = _wrap(ThemeDB.fallback_font, d["desc"], wide - SIDE - 24.0, 15)
		custom_minimum_size.x = wide
		return maxf(76.0, 34.0 + _lines.size() * 18.0 + (26.0 if d.has("price") else 6.0))
	func _process(_delta: float) -> void:
		pass
	func _draw() -> void:
		var s := size
		var cut := 12.0
		var dim := 0.5 if disabled else 1.0
		var c := Color(col.r * dim, col.g * dim, col.b * dim)
		var body := PackedVector2Array([Vector2(cut, 0), Vector2(s.x, 0), Vector2(s.x, s.y - cut), Vector2(s.x - cut, s.y), Vector2(0, s.y), Vector2(0, cut)])
		if chosen:
			var glow := PackedVector2Array()
			for p in body:
				glow.append(p + (p - s * 0.5).sign() * 5.0)
			draw_colored_polygon(glow, Color(c.lightened(0.2), 0.4))
		draw_colored_polygon(body, Color(0.03, 0.055, 0.03, 0.94))
		# icon panel with the big cards' stripes
		draw_colored_polygon(PackedVector2Array([Vector2(cut, 0), Vector2(SIDE, 0), Vector2(SIDE, s.y), Vector2(0, s.y), Vector2(0, cut)]), Color(c.darkened(0.55), 0.95))
		var y := SIDE
		while y < s.y:
			draw_line(Vector2(0, y), Vector2(SIDE, y - SIDE), Color(c, 0.08), 6.0)
			y += 20.0
		draw_line(Vector2(SIDE, 0), Vector2(SIDE, s.y), Color(c, 0.9), 2.0)
		_icon(Vector2(SIDE * 0.5, (s.y - 24.0) * 0.5 + 1.0), 18.0, c.lightened(0.25))
		# its key
		var key := Rect2(SIDE * 0.5 - 11, s.y - 27, 22, 20)
		draw_rect(key, Color(0.02, 0.04, 0.02, 0.9))
		draw_rect(key, Color(c.lightened(0.2), 0.8), false, 1.5)
		draw_string(bold_font, key.position + Vector2(0, 15.5), str(num), HORIZONTAL_ALIGNMENT_CENTER, 22, 15, Color(1, 1, 1, dim + 0.2))
		var outline := body.duplicate()
		outline.append(body[0])
		draw_polyline(outline, Color(c.lightened(0.3 if chosen else 0.0), 1.0 if chosen else 0.75), 3.0 if chosen else 2.0, true)
		var x := SIDE + 12.0
		var font := ThemeDB.fallback_font
		var room := s.x - x - 8.0
		var fs := 18
		while fs > 13 and bold_font.get_string_size(d["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > room:
			fs -= 1
		draw_string(bold_font, Vector2(x, 23), d["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1) if not disabled else Color(0.72, 0.74, 0.7))
		for i in _lines.size():
			draw_string(font, Vector2(x, 43 + i * 18), _lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0.88, 0.92, 0.83) if not disabled else Color(0.66, 0.69, 0.63))
		var price: int = d.get("price", -1)
		if price < 0:
			return
		var g := Color(1.0, 0.82, 0.3) if not disabled else Color(0.62, 0.56, 0.42)
		var py := s.y - 17.0
		draw_circle(Vector2(x + 8, py), 8.0, g.darkened(0.35))
		draw_circle(Vector2(x + 8, py), 5.5, g)
		draw_string(bold_font, Vector2(x + 22, py + 6), str(price), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, g)
		var note: String = d.get("note", "")
		if note != "":
			draw_string(bold_font, Vector2(x, py + 5), note, HORIZONTAL_ALIGNMENT_RIGHT, s.x - x - 14.0, 14, Color(1.0, 0.55, 0.45))

class UpgradeCard extends Button:
	signal picked
	var d: Dictionary
	var num := 1
	var col := Color.WHITE
	var bold_font: Font
	var _hover := 0.0
	func setup(data: Dictionary, n: int, f: Font) -> void:
		d = data
		num = n
		col = data.get("color", Color(0.4, 0.9, 0.9))
		bold_font = f
		custom_minimum_size = Vector2(250, 330)
		disabled = data.get("disabled", false)
		flat = true
		focus_mode = Control.FOCUS_ALL
		var empty := StyleBoxEmpty.new()
		for st in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
			add_theme_stylebox_override(st, empty)
		pressed.connect(func(): picked.emit())
		mouse_entered.connect(grab_focus)
	func _process(delta: float) -> void:
		var target := 1.0 if (has_focus() or is_hovered()) and not disabled else 0.0
		_hover = move_toward(_hover, target, delta * 7.0)
		pivot_offset = size * 0.5
		scale = Vector2.ONE * (1.0 + 0.04 * _hover)
		queue_redraw()
	func _draw() -> void:
		var s := size
		var cut := 16.0
		var dim := 0.45 if disabled else 1.0
		var c := Color(col.r * dim, col.g * dim, col.b * dim)
		var body := PackedVector2Array([Vector2(cut, 0), Vector2(s.x, 0), Vector2(s.x, s.y - cut), Vector2(s.x - cut, s.y), Vector2(0, s.y), Vector2(0, cut)])
		# glow behind when hovered
		if _hover > 0.01:
			var glow := PackedVector2Array()
			for p in body:
				glow.append((p - s * 0.5) * (1.0 + 0.05 * _hover) + s * 0.5)
			draw_colored_polygon(glow, Color(c, 0.18 * _hover))
		draw_colored_polygon(body, Color(0.03, 0.055, 0.03, 0.96))
		# header band with diagonal stripes
		var band_h := 104.0
		var band := PackedVector2Array([Vector2(cut, 0), Vector2(s.x, 0), Vector2(s.x, band_h), Vector2(0, band_h), Vector2(0, cut)])
		draw_colored_polygon(band, Color(c.darkened(0.55), 0.95))
		var x := -band_h
		while x < s.x:
			draw_line(Vector2(maxf(x, 0.0), band_h - maxf(0.0, -x) * 0.0), Vector2(x + band_h, 0), Color(c, 0.07), 6.0)
			x += 22.0
		draw_line(Vector2(0, band_h), Vector2(s.x, band_h), Color(c, 0.9), 2.0)
		# icon
		_icon(Vector2(s.x * 0.5, band_h * 0.52), 30.0, c.lightened(0.25))
		var outline := body.duplicate()
		outline.append(body[0])
		draw_polyline(outline, Color(c, 0.55 + 0.45 * _hover), 2.0 + _hover, true)
		# corner key number
		var font := ThemeDB.fallback_font
		draw_string(bold_font, Vector2(10, s.y - 10), str(num), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(c, 0.8))
		# text
		var tag: String = d.get("tag", "")
		draw_string(bold_font, Vector2(0, band_h + 26), tag.to_upper(), HORIZONTAL_ALIGNMENT_CENTER, s.x, 12, Color(c.lightened(0.2), 0.9))
		var name_y := band_h + 58
		draw_string_outline(bold_font, Vector2(0, name_y), d["name"], HORIZONTAL_ALIGNMENT_CENTER, s.x, 22, 5, Color(0, 0, 0, 0.9))
		draw_string(bold_font, Vector2(0, name_y), d["name"], HORIZONTAL_ALIGNMENT_CENTER, s.x, 22, Color(1, 1, 1, dim + 0.3))
		draw_line(Vector2(s.x * 0.3, name_y + 14), Vector2(s.x * 0.7, name_y + 14), Color(c, 0.5), 1.0)
		var lines := _wrap(font, d["desc"], s.x - 36, 16)
		for i in lines.size():
			draw_string(font, Vector2(0, name_y + 42 + i * 22), lines[i], HORIZONTAL_ALIGNMENT_CENTER, s.x, 16, Color(0.85, 0.9, 0.8, dim + 0.2))
		var price: int = d.get("price", -1)
		if price >= 0:
			var note: String = d.get("note", "")   # "SOLD" or how many coins you're short
			var ptxt := "%d coins" % price
			var gold_c := Color(1.0, 0.82, 0.3) if not disabled else Color(0.6, 0.55, 0.45)
			if note != "SOLD":
				var w := bold_font.get_string_size(ptxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
				var y := s.y - (18 if note == "" else 40)
				draw_circle(Vector2(s.x * 0.5 - w * 0.5 - 6, y - 7), 9.0, gold_c.darkened(0.3))
				draw_circle(Vector2(s.x * 0.5 - w * 0.5 - 6, y - 7), 6.5, gold_c)
				draw_string(bold_font, Vector2(10, y), ptxt, HORIZONTAL_ALIGNMENT_CENTER, s.x, 20, gold_c)
				if note != "":
					draw_string(bold_font, Vector2(0, s.y - 16), note, HORIZONTAL_ALIGNMENT_CENTER, s.x, 15, Color(1.0, 0.5, 0.42))
			else:   # stamped across the card
				draw_set_transform(Vector2(s.x * 0.5, s.y * 0.74), -0.16)
				draw_rect(Rect2(-72, -27, 144, 48), Color(0.05, 0.02, 0.02, 0.85))
				draw_rect(Rect2(-72, -27, 144, 48), Color(1.0, 0.42, 0.34), false, 3.0)
				draw_string(bold_font, Vector2(-72, 9), "SOLD", HORIZONTAL_ALIGNMENT_CENTER, 144, 32, Color(1.0, 0.42, 0.34))
				draw_set_transform(Vector2.ZERO)
	func _wrap(font: Font, text: String, width: float, fs: int) -> Array:
		var out: Array = []
		for para in text.split("\n"):
			var line := ""
			for word in para.split(" "):
				var test := word if line == "" else line + " " + word
				if font.get_string_size(test, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > width and line != "":
					out.append(line)
					line = word
				else:
					line = test
			out.append(line)
		return out
	func _icon(c: Vector2, r: float, ic: Color) -> void:
		var k: String = d.get("icon", "star")
		match k:
			"damage":   # blade
				draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r), c + Vector2(r * 0.22, r * 0.45), c + Vector2(-r * 0.22, r * 0.45)]), ic)
				draw_line(c + Vector2(-r * 0.5, r * 0.5), c + Vector2(r * 0.5, r * 0.5), ic, 4.0)
				draw_line(c + Vector2(0, r * 0.5), c + Vector2(0, r * 0.95), ic, 5.0)
			"rate":   # stacked chevrons
				for i in 3:
					var y := -r * 0.6 + i * r * 0.5
					draw_polyline(PackedVector2Array([c + Vector2(-r * 0.6, y + r * 0.3), c + Vector2(0, y - r * 0.1), c + Vector2(r * 0.6, y + r * 0.3)]), ic, 5.0, true)
			"multi":   # three shards
				for i in 3:
					var off := Vector2((i - 1) * r * 0.55, 0)
					draw_colored_polygon(PackedVector2Array([c + off + Vector2(0, -r * 0.8), c + off + Vector2(r * 0.18, r * 0.6), c + off + Vector2(-r * 0.18, r * 0.6)]), ic)
			"speed":   # arrows
				for i in 2:
					var y := (i - 0.5) * r * 0.7
					draw_line(c + Vector2(-r * 0.8, y), c + Vector2(r * 0.6, y), ic, 4.0)
					draw_colored_polygon(PackedVector2Array([c + Vector2(r * 0.9, y), c + Vector2(r * 0.45, y - r * 0.28), c + Vector2(r * 0.45, y + r * 0.28)]), ic)
			"health":   # cross
				draw_rect(Rect2(c - Vector2(r * 0.22, r * 0.75), Vector2(r * 0.44, r * 1.5)), ic)
				draw_rect(Rect2(c - Vector2(r * 0.75, r * 0.22), Vector2(r * 1.5, r * 0.44)), ic)
			"magnet":
				draw_arc(c, r * 0.6, PI, TAU, 20, ic, 8.0, true)
				draw_line(c + Vector2(-r * 0.6, 0), c + Vector2(-r * 0.6, r * 0.6), ic, 8.0)
				draw_line(c + Vector2(r * 0.6, 0), c + Vector2(r * 0.6, r * 0.6), ic, 8.0)
			"jump":
				draw_polyline(PackedVector2Array([c + Vector2(-r * 0.7, r * 0.1), c + Vector2(0, -r * 0.6), c + Vector2(r * 0.7, r * 0.1)]), ic, 6.0, true)
				draw_polyline(PackedVector2Array([c + Vector2(-r * 0.7, r * 0.7), c + Vector2(0, 0), c + Vector2(r * 0.7, r * 0.7)]), ic, 6.0, true)
			"crit":   # four-point star
				draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r), c + Vector2(r * 0.2, -r * 0.2), c + Vector2(r, 0), c + Vector2(r * 0.2, r * 0.2),
					c + Vector2(0, r), c + Vector2(-r * 0.2, r * 0.2), c + Vector2(-r, 0), c + Vector2(-r * 0.2, -r * 0.2)]), ic)
			"coin":
				draw_circle(c, r * 0.75, ic.darkened(0.2))
				draw_circle(c, r * 0.55, ic)
			"potion":
				draw_circle(c + Vector2(0, r * 0.2), r * 0.6, ic)
				draw_rect(Rect2(c + Vector2(-r * 0.18, -r * 0.8), Vector2(r * 0.36, r * 0.6)), ic)
			"area":   # rings
				draw_arc(c, r * 0.35, 0, TAU, 20, ic, 4.0, true)
				draw_arc(c, r * 0.8, 0, TAU, 28, ic, 3.0, true)
			_:   # diamond
				draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r), c + Vector2(r * 0.7, 0), c + Vector2(0, r), c + Vector2(-r * 0.7, 0)]), ic)
