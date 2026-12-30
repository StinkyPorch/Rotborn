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
var prompt_label: Control   # hud_prompt.gd
var flash: ColorRect
var _edge: ShaderMaterial   # shaders/hurt_edge.gdshader on it
var _hit_edge := 0.0        # just hit: 1, fading
var _throb := 0.0           # badly hurt: it beats with the heart
var menu: Control          # card overlay (visible while an upgrade/shop menu is open)

var _frame: Control
var _hp: HudBar
var _stam: HudBar   # thin stamina strip under the health bar; fades out when full
var _xp: HudBar
var _boss_box: Control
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
const COMBO := preload("res://combo_look.gd")   # what upgrade cards say about combos and repeats
const MINIMAP := preload("res://minimap.gd")
const UI := preload("res://mush_ui.gd")
const HUD_TOP := preload("res://hud_top.gd")
const HUD_PLATE := preload("res://hud_plate.gd")
const HUD_BOSS := preload("res://hud_boss.gd")
var minimap: Control   # top-right radar (minimap.gd)

func build() -> void:
	accent = MOSS   # (2026-12-21: every theme's HUD is mossy green now; was DungeonTheme.c("light"))
	gold = DungeonTheme.c("coin")
	bold = UI.font()   # (2026-12-24: the chunky letters of the signs, everywhere)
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
	_edge = ShaderMaterial.new()
	_edge.shader = load("res://shaders/hurt_edge.gdshader")
	flash.material = _edge
	flash.visible = false
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(flash)
	flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_frame = HudFrame.new()
	_frame.accent = accent
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_frame)
	_frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_signs = preload("res://sign_layer.gd").new()   # names over things in the world: under everything else
	root.add_child(_signs)
	_signs.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_tracker()
	_build_party()
	_build_hero_plate()
	_build_boss()
	_build_ability()

	# Banner (round starts, boss names, night falls...): upper third of the screen so it never
	# sits on the hero. First line is the headline, the rest a smaller line under it.
	_banner_box = VBoxContainer.new()
	_banner_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_banner_box.add_theme_constant_override("separation", 0)
	_banner_box.anchor_left = 0.5
	_banner_box.anchor_right = 0.5
	_banner_box.offset_left = -560
	_banner_box.offset_right = 560
	_banner_box.offset_top = 128
	_banner_box.offset_bottom = 254
	_banner_box.modulate.a = 0.0
	_banner_box.draw.connect(_draw_banner)
	_banner_box.sort_children.connect(_banner_box.queue_redraw)   # (the plate is drawn from where the words ended up)
	root.add_child(_banner_box)
	center_label = _label(34, UI.CREAM, 7, true)
	center_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_banner_box.add_child(center_label)
	_banner_sub = _label(17, UI.MOSS.lerp(Color.WHITE, 0.55), 5, true)
	_banner_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_banner_box.add_child(_banner_sub)

	# What you can do here (hud_prompt.gd), just
	# below the middle of the screen, only while you stand somewhere you can use.
	prompt_label = preload("res://hud_prompt.gd").new()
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
	minimap.offset_top = 40.0   # (under the FPS counter)
	minimap.offset_bottom = 40.0 + mw

	_build_cards()   # (over everything above: the minimap used to shine through the cards)
	set_hud_scale(Settings.hud_scale())
	get_viewport().size_changed.connect(_fit_root)
	_build_quick()
	_build_spectate()

## You were hit: the edge of the screen goes red for a moment, strongest on the side it came from
func struck() -> void:
	_hit_edge = 1.0

func _draw_edge(m: Node, p) -> void:
	var d := m.get_process_delta_time()
	_hit_edge = maxf(0.0, _hit_edge - d / 0.4)
	_throb = maxf(0.0, _throb - d / 0.6)
	var a := maxf(0.65 * _hit_edge, 0.3 * _throb * _throb) * Settings.flash
	if a <= 0.003:
		if flash.visible:
			flash.visible = false
		return
	flash.visible = true
	flash.color.a = a
	var way := Vector3.ZERO
	if _hit_edge > 0.0 and p.struck_from.is_finite():
		way = Basis(Vector3.UP, -p.yaw) * (p.struck_from - p.global_position)
	var flat := Vector2(way.x, way.z)   # (ahead is up on the screen)
	_edge.set_shader_parameter("way", flat.normalized() if flat.length() > 0.3 else Vector2.ZERO)

## The pause menu has the screen to itself
func hush(on: bool) -> void:
	root.modulate.a = 0.0 if on else 1.0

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
	var font_px := 34 if head.length() <= 30 else 24
	var head_w := bold.get_string_size(head, HORIZONTAL_ALIGNMENT_LEFT, -1, font_px).x + 12.0
	if head_w > box_w:   # a little smaller before it wraps
		font_px = maxi(20, int(font_px * box_w / head_w))
	center_label.add_theme_font_size_override("font_size", font_px)
	_banner_sub.text = lines[1] if lines.size() > 1 else ""
	_banner_sub.visible = _banner_sub.text != ""
	_banner_box.pivot_offset = Vector2(box_w * 0.5, 60)
	_banner_box.queue_redraw()
	_banner_box.scale = Vector2(1.18, 1.18)
	_banner_box.modulate.a = 0.0
	_banner_tw.set_parallel(true)
	_banner_tw.tween_property(_banner_box, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_banner_tw.tween_property(_banner_box, "modulate:a", 1.0, 0.18)

## Where on the screen a banner ends, 0 when none is up (round_events.gd puts its countdown under it)
func banner_foot() -> float:
	if _banner_box.modulate.a < 0.02:
		return 0.0
	var last := _banner_sub if _banner_sub.visible else center_label
	return (_banner_box.offset_top + last.position.y + last.size.y + 10.0) * _hud_scale

## Behind a banner: a dark rounded plate round the words, like the rest of the game's signs
func _draw_banner() -> void:
	var b := _banner_box
	var px := center_label.get_theme_font_size("font_size")
	var w := UI.wide(center_label.text, px)
	for l in _banner_sub.text.split("\n"):
		w = maxf(w, UI.wide(l, 17))
	w = minf(w, b.size.x) + 52.0
	var top := center_label.position.y - 8.0
	var foot := (_banner_sub.position.y + _banner_sub.size.y if _banner_sub.visible else center_label.position.y + center_label.size.y) + 10.0
	UI.box(b, Rect2(b.size.x * 0.5 - w * 0.5, top, w, foot - top), accent, 16, 2, 8, 0.84)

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

# ---------------- The top of the screen (hud_top.gd) ----------------
var _signs: Control
var _tracker: Control
func _build_tracker() -> void:
	_tracker = HUD_TOP.new()
	root.add_child(_tracker)
	_tracker.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_tracker.offset_bottom = 104.0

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
	_party.position = Vector2(22, 24)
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
	var lv := _label(12, Color(0.8, 0.86, 0.74), 4, true)
	top.add_child(lv)
	var hp := HudBar.new()
	hp.fill = Color(0.9, 0.16, 0.22)
	hp.segments = 0
	hp.custom_minimum_size = Vector2(214, 9)
	v.add_child(hp)
	var rv := HudBar.new()
	rv.fill = Color(0.45, 1.0, 0.55)
	rv.ghost_enabled = false
	rv.segments = 0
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
			var sb := UI.skin(accent.lightened(0.3) if watched else (Color(0.4, 0.4, 0.42) if down else col.darkened(0.3)), 12, 2, 5).duplicate()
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
		(r[3] as Label).text = "READY" if p.ready_up and not m.round_active else "Lv %d" % p.level
		var hp: HudBar = r[4]
		hp.max_value = p.max_hp
		hp.value = maxf(0.0, p.hp)
		var rv: HudBar = r[5]
		rv.visible = down
		if down:
			rv.value = clampf(p.revive_progress / maxf(p.revive_need(), 0.01), 0.0, 1.0)

const PLATE_W := 372.0
func _build_hero_plate() -> void:
	_plate = HUD_PLATE.new()   # bottom centre, the abilities over it
	root.add_child(_plate)
	_plate.anchor_top = 1.0
	_plate.anchor_bottom = 1.0
	_plate.anchor_left = 0.5
	_plate.anchor_right = 0.5
	_plate.offset_left = -PLATE_W * 0.5 - 16.0   # (the bar in the middle, the level left of it)
	_plate.offset_right = PLATE_W * 0.5 - 16.0
	_plate.offset_top = -62
	_plate.offset_bottom = -14
	_hp = HudBar.new()
	_hp.fill = Color(0.93, 0.17, 0.24)
	_hp.segments = 0
	_hp.position = Vector2(42, 14)
	_hp.size = Vector2(320, 17)
	_plate.bar = Rect2(_hp.position, _hp.size)
	_plate.add_child(_hp)
	var num := Control.new()   # (the number, over the bar)
	num.mouse_filter = Control.MOUSE_FILTER_IGNORE
	num.position = _hp.position
	num.size = _hp.size
	_plate.add_child(num)
	num.draw.connect(func(): _plate.number(num, num.size * 0.5))
	_plate.draw.connect(num.queue_redraw)
	_xp = HudBar.new()
	_xp.fill = DungeonTheme.c("xp")
	_xp.ghost_enabled = false
	_xp.position = Vector2(46, 33)
	_xp.size = Vector2(312, 6)
	_plate.add_child(_xp)
	_stam = HudBar.new()
	_stam.fill = Color(1.0, 0.8, 0.3)
	_stam.ghost_enabled = false
	_stam.position = Vector2(52, 42)
	_stam.size = Vector2(300, 5)
	_stam.max_value = Player.STAMINA_MAX
	_stam.value = Player.STAMINA_MAX
	_stam.modulate.a = 0.0
	_plate.add_child(_stam)
	_chips = HBoxContainer.new()   # buffs, over the abilities
	_chips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chips.add_theme_constant_override("separation", 6)
	root.add_child(_chips)
	_chips.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_chips.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_chips.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_chips.offset_left = 0.0
	_chips.offset_right = 0.0
	_chips.offset_top = -118.0
	_chips.offset_bottom = -118.0

func _build_boss() -> void:
	_boss_box = HUD_BOSS.new()
	_boss_box.visible = false
	_boss_box.anchor_left = 0.5
	_boss_box.anchor_right = 0.5
	_boss_box.offset_left = -300
	_boss_box.offset_right = 300
	_boss_box.offset_top = 92   # (under the round)
	_boss_box.offset_bottom = 136
	root.add_child(_boss_box)

func _build_ability() -> void:
	for i in 3:   # Q, Shift, Ctrl, in a row over the health bar
		var s = ABILITY_SLOT.new()
		s.accent = accent
		s.name_size = 0   # (just the icon and its key)
		root.add_child(s)
		s.anchor_left = 0.5
		s.anchor_right = 0.5
		s.anchor_top = 1.0
		s.anchor_bottom = 1.0
		s.offset_left = (i - 1) * 66.0 - 22.0
		s.offset_right = s.offset_left + 44.0
		s.offset_top = -112.0
		s.offset_bottom = -68.0
		s.visible = false
		_slots.append(s)

## Spectating (co-op, down and watching a teammate): who you watch, the keys and how you get
## back up, in a box low on the screen so it's out of the way (it used to sit under the middle)
var _spectate_box: Label
func _build_spectate() -> void:
	_spectate_box = _label(14, UI.CREAM, 0, true)
	_spectate_box.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var sb: StyleBoxFlat = UI.skin(Color(UI.MOSS, 0.7), 14, 2, 6, 0.88)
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

const SPECTATE_Y := -144.0   # bottom edge: just above the buffs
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
var _round_most := 1   # the most enemies this round had at once, waiting ones included: the bar under the round
var _round_was := -1
var _tick_was := -1
var _beat := 0.0   # until the next heartbeat (under a quarter of your health)
func refresh(m: Node) -> void:
	minimap.main = m
	_signs.main = m
	var me: Player = m.player
	var p: Player = m.hud_hero()
	var watching := p != me
	var t := int(m.elapsed)
	var left: int = (m.to_spawn + m.rounds.coming()) + m.get_tree().get_nodes_in_group("enemies").size()
	var wait := ceili(maxf(0.0, m.intermission))
	_tracker.small = "GET" if m.round_num == 0 and not m.round_active else "ROUND"
	_tracker.big = "READY" if m.round_num == 0 and not m.round_active else str(m.round_num)
	if m.round_active:
		_round_most = maxi(_round_most, left) if _round_was == m.round_num else left
		_round_was = m.round_num
		_tracker.under = "%d left" % left
		_tracker.frac = 1.0 - float(left) / maxf(1.0, _round_most)
		_tracker.alarm = false
	else:
		_tracker.under = "next in %d" % wait if m.round_num > 0 else "starts in %d" % wait
		_tracker.frac = 0.0
		_tracker.alarm = wait <= 3 and wait > 0
		if wait != _tick_was and _tracker.alarm and not m.get_tree().paused:   # 3, 2, 1
			Sfx.play("tick", -6.0, 1.0 + 0.12 * (3 - wait))
		_tick_was = wait
	var c: Array = m.ready_count()
	_tracker.key = "" if m.round_active or m.game_over or m.intermission <= 0.6 else _ready_key(m)
	_tracker.set_go = me.ready_up
	_tracker.ready_n = Vector2i(c[0], c[1])
	_tracker.time = "%d:%02d" % [t / 60, t % 60]
	_tracker.sky = m.sky_text()
	_tracker.night = m.is_night
	_tracker.arc = clampf(m.clock / m.DAY_LEN if not m.is_night else (m.clock - m.DAY_LEN) / m.NIGHT_LEN, 0.0, 1.0)
	_tracker.coins = me.coins
	_tracker.kills = me.kills
	_refresh_party(m)
	_plate.who = p.get_instance_id()
	_plate.level = p.level
	_plate.col = p.hero.get("color", accent) if not p.hero.is_empty() else accent
	_plate.hp = maxf(0.0, p.hp)
	_plate.hp_max = p.max_hp
	_hp.max_value = p.max_hp
	_hp.value = maxf(0.0, p.hp)
	if not watching and not p.is_dead and p.hp < p.max_hp * 0.25 and not m.game_over and not m.get_tree().paused:
		_beat -= m.get_process_delta_time()
		if _beat <= 0.0:
			_beat = lerpf(0.65, 1.1, p.hp / maxf(p.max_hp * 0.25, 1.0))
			Sfx.play("heart", -5.0)
			_throb = 1.0
	_draw_edge(m, p)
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
		_boss_box.follow(b, m.boss_title)
	# ability
	var ab: Dictionary = p.ability_info()
	for i in 3:
		_slots[i].visible = not ab.is_empty()
		if ab.is_empty():
			continue
		_slots[i].key = _slot_key(m, i)
		_slots[i].chime = not watching
		_slots[i].set_state(ab if i == 0 else p.moves.info(i - 1), p.hero_id + ["2", "0", "1"][i], p.get_instance_id())

## What is on a slot's keycap (kept: this is asked every frame)
var _caps := {}
func _ready_key(m: Node) -> String:
	var l: String = m.BINDS.label("start_now")
	var k := "hold" + l if m.using_pad else l
	if not _caps.has(k):
		_caps[k] = ("HOLD " if m.using_pad else "") + l.to_upper()
	return _caps[k]
func _slot_key(m: Node, i: int) -> String:
	var l: String = m.BINDS.label(SLOT_ACTIONS[i])
	if not _caps.has(l):
		_caps[l] = l.to_upper()
	return _caps[l]
const SLOT_ACTIONS := ["ability", "slide", "move2"]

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
			sb.set_corner_radius_all(10)
			sb.content_margin_left = 9
			sb.content_margin_right = 9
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
	_cards_combos = COMBO.new()
	col.add_child(_cards_combos)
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
var _cards_combos: Control   # combo_look.gd: the halves you have
## Your half combos, when the choices are upgrades (they carry a "mark")
func _halves_for(items: Array) -> Array:
	var m = get_parent()
	if m.get("proto") == null or items.is_empty() or items[0].get("mark", {}).is_empty() or m.pending.is_empty() or m.pending[0] in ["relic", "milestone"]:   # (no halves among those)
		return []
	return m.proto.halves()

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
	_cards_combos.tell(_halves_for(cards), 8.0 if cards.any(func(c): return c.get("mark", {}).get("ready", false)) else 0.0)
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
		Sfx.wire(card, "")   # (picking an upgrade has its own sound)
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
		Sfx.wire(b)
	if not menu.visible:
		Sfx.ui("open")
		_cards_at = Time.get_ticks_msec()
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
	s.set_corner_radius_all(14)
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
var _quick_combos: Control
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
	box.offset_top = -252.0
	box.offset_bottom = -142.0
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
	bar.draw.connect(func(): UI.box(bar, Rect2(Vector2.ZERO, bar.size), Color(accent, 0.7), 14, 2, 6, 0.92))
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
	_quick_coin_icon.draw.connect(func(): UI.coin(_quick_coin_icon, _quick_coin_icon.size * 0.5 + Vector2(0, 1), 9.0))
	line.add_child(_quick_coin_icon)
	_quick_coins = _label(20, gold, 5, true)
	line.add_child(_quick_coins)
	_quick_hint = _label(13, Color(0.86, 0.9, 0.8), 4, true)
	_quick_hint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(_quick_hint)
	_quick_combos = COMBO.new()
	box.add_child(_quick_combos)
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
	_quick_combos.tell(_halves_for(items), 13.0 if items.any(func(it): return it.get("mark", {}).get("ready", false)) else 0.0)
	var n := maxi(items.size(), 1)
	var wide := minf(290.0 if n < 4 else 226.0, (root.size.x - 48.0 - 10.0 * (n - 1)) / n)   # (a big HUD leaves less room)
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
			Sfx.ui("no")   # sold, or not enough coins

## A jump is not a choice (2026-12-30): Space never presses a card or a button beside them (1-3, Enter or a click do),
## and a controller's A, which is also the jump, only once the cards have been there for PAD_WAIT s
const PAD_WAIT := 700
var _cards_at := 0
func _slip(event: InputEvent) -> bool:
	if not menu.visible or not event.is_pressed():
		return false
	var over = get_parent().get("menus")
	if over != null and over.is_open():   # (the pause menu over them: Space is fine there)
		return false
	if event is InputEventKey:
		return event.physical_keycode == KEY_SPACE or event.keycode == KEY_SPACE or event.is_action("jump")
	return event is InputEventJoypadButton and event.is_action("ui_accept") and Time.get_ticks_msec() - _cards_at < PAD_WAIT

## Screens you can walk away from (the merchant's): E, Esc or B leaves
func _input(event: InputEvent) -> void:
	if _slip(event):
		get_viewport().set_input_as_handled()
		return
	if not menu.visible or not _cards_cancel.is_valid() or event.is_echo():
		return
	if Settings.BINDS.hit(event, "interact") or event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
		var pause_menu = get_tree().current_scene.get("menus")
		if pause_menu != null and pause_menu.is_open():
			return
		get_viewport().set_input_as_handled()
		_cards_cancel.call()

# =====================================================================
# Small drawing helpers (inner classes, so the HUD stays in one file)
# =====================================================================

## Soft dark bands along the top and bottom edges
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

## A round bar with ticks and a "ghost" that follows when it drops
class HudBar extends Control:
	var fill := Color(0.9, 0.2, 0.2)
	var max_value := 1.0
	var value := 1.0
	var segments := 0          # fixed number of ticks, or...
	var segments_every := 0.0  # ...one tick per this much value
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
	func _draw() -> void:
		var f := clampf(value / maxf(max_value, 0.001), 0.0, 1.0)
		var n := segments
		if segments_every > 0.0:
			# one tick per segments_every, but never more than about one per 12 px (a billion health in a test)
			var step := segments_every
			while max_value / step > maxf(size.x / 12.0, 4.0):
				step *= 2.0
			n = int(max_value / step)
		UI.bar(self, Rect2(Vector2.ZERO, size), f, _ghost if ghost_enabled else 0.0, fill, n)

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
		_lines = COMBO.body(d["desc"], wide - SIDE - 24.0, 21, 14)
		custom_minimum_size.x = wide
		var foot := COMBO.foot_tall(d.get("mark", {}), wide - 24.0, false)
		return maxf(78.0, 32.0 + COMBO.body_tall(_lines) + (26.0 if d.has("price") else 6.0)) + (foot + 8.0 if foot > 0.0 else 0.0)
	func _process(delta: float) -> void:
		if ready_combo():   # (the ribbon breathes)
			_t += delta
			queue_redraw()
	func _draw() -> void:
		var s := size
		var c := col.lerp(Color(0.35, 0.36, 0.38), 0.65) if disabled else col
		var m: Dictionary = d.get("mark", {})
		if ready_combo():   # (gold all round; the one under the controller's highlight is white)
			UI.box(self, Rect2(Vector2.ZERO, s), Color.WHITE if chosen else UI.GOLD, 14, 3, 14 + int(5.0 * sin(_t * 6.0)), 0.95, UI.PANEL.lerp(m["color"].darkened(0.7), 0.6))
		else:
			UI.box(self, Rect2(Vector2.ZERO, s), Color(c.lightened(0.3 if chosen else 0.0), 1.0 if chosen else 0.7), 14, 3 if chosen else 2, 14 if chosen else 6, 0.93)
		# its mushroom, the icon on the cap, its key under it
		var at := Vector2(SIDE * 0.5 + 3, 43)
		UI.shroom(self, at, Vector2(27, 29), c.lerp(c.darkened(0.4), 0.55), 0.0, 4, 0.0, 9)
		draw_polyline(_rim_at(at, Vector2(27, 29)), Color(c.lightened(0.25), 0.9), 2.0, true)
		_icon(at - Vector2(0, 13), 11.0, UI.CREAM if not disabled else Color(0.7, 0.7, 0.68))
		if not Settings.BINDS.pad or chosen:
			UI.key(self, Vector2(at.x, minf(s.y - 14.0, 62.0)), Settings.BINDS.label("strip_take") if Settings.BINDS.pad else str(num), 14, c.lightened(0.2))
		var x := SIDE + 12.0
		var nm: String = d["name"]
		var room := s.x - x - 12.0
		if have() > 0:
			room -= UI.pill(self, Vector2(s.x - 10.0, 17), "%d > %d" % [have(), have() + 1], 13, UI.CYAN, 1) + 6.0
		UI.text(self, nm, Vector2(x, 18), UI.fit(nm, 14, room), c.lightened(0.35) if not disabled else Color(0.72, 0.74, 0.7), -1, 4)
		_body(_lines, x, 31.0, -1, 0.6 if disabled else 1.0)
		if m.has("evo"):
			var foot := COMBO.foot_tall(m, s.x - 24.0, false)
			COMBO.foot(self, m, Rect2(12, s.y - foot - 7.0, s.x - 24.0, foot), false)
			if m["ready"]:
				COMBO.dot(self, m["icon"], at + Vector2(20, -2), 11.0, m["color"], true)
				COMBO.ribbon(self, Vector2(s.x * 0.5, -5), 16, _t)
		var price: int = d.get("price", -1)
		if price < 0:
			return
		var g := UI.GOLD if not disabled else Color(0.62, 0.56, 0.42)
		var py := s.y - 16.0
		UI.coin(self, Vector2(x + 8, py), 8.0, g)
		UI.text(self, str(price), Vector2(x + 22, py), 18, g, -1, 4)
		var note: String = d.get("note", "")
		if note != "":
			UI.text(self, note, Vector2(s.x - 14.0, py), 13, Color(1.0, 0.55, 0.45), 1, 4)
	func _rim_at(at: Vector2, r: Vector2) -> PackedVector2Array:
		var p := PackedVector2Array()
		for i in 25:
			p.append(at + Vector2(cos(PI + PI * i / 24.0) * r.x, sin(PI + PI * i / 24.0) * r.y))
		return p

class UpgradeCard extends Button:
	signal picked
	var d: Dictionary
	var num := 1
	var col := Color.WHITE
	var bold_font: Font
	var _hover := 0.0
	var _t := 0.0
	func have() -> int:   # how many of it you own (prototypes.gd mark_cards)
		return int(d.get("mark", {}).get("have", 0))
	func ready_combo() -> bool:
		return d.get("mark", {}).get("ready", false)
	## What it does (combo_look.gd body), from y down. align as in UI.text
	func _body(list: Array, x: float, y: float, align: int, a := 1.0) -> void:
		for l in list:
			UI.text(self, l[0], Vector2(x, y + l[1] * 0.64), l[1], Color(l[2], a), align, 4)
			y += l[1] * 1.28
	func setup(data: Dictionary, n: int, f: Font) -> void:
		d = data
		num = n
		col = data.get("color", Color(0.4, 0.9, 0.9))
		bold_font = f
		custom_minimum_size = Vector2(250, 350 if data.has("mark") else 330)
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
		_t += delta
		pivot_offset = size * 0.5
		scale = Vector2.ONE * (1.0 + 0.04 * _hover)
		queue_redraw()
	func _draw() -> void:
		var s := size
		var dim := 0.5 if disabled else 1.0
		var c := col.lerp(Color(0.35, 0.36, 0.38), 0.65) if disabled else col
		var mid := s.x * 0.5
		var m: Dictionary = d.get("mark", {})
		var duo := ready_combo()
		if duo:   # gold all round, and glowing
			UI.box(self, Rect2(Vector2.ZERO, s), UI.GOLD.lightened(0.35 * _hover), 20, 3 + int(_hover > 0.5), 18 + int(6.0 * sin(_t * 6.0) + 10.0 * _hover), 0.97, UI.PANEL.lerp(m["color"].darkened(0.7), 0.6))
		else:
			UI.box(self, Rect2(Vector2.ZERO, s), Color(c, 0.6 + 0.4 * _hover), 20, 2 + int(_hover > 0.5), 6 + int(16.0 * _hover), 0.96, UI.PANEL.lerp(c.darkened(0.78), 0.35 + 0.5 * _hover))
		# its mushroom, the icon on the cap
		var bob := -3.0 * _hover
		var at := Vector2(mid, 98 + bob)
		for i in 4:
			draw_circle(at - Vector2(0, 26), 92.0 - i * 16.0, Color(c, (0.025 + 0.035 * _hover) * dim), true, -1.0, true)
		if duo:   # two halves: this one and the one you have
			for z: Array in [[-56.0, c, d.get("icon", "star")], [56.0, m["color"], m["icon"]]]:
				var here := at + Vector2(z[0], -4)
				UI.shroom(self, here, Vector2(48, 52), (z[1] as Color).lerp((z[1] as Color).darkened(0.4), 0.55), 0.0, 4, 0.0, 9)
				UI.glow_rim(self, here, Vector2(48, 52), (z[1] as Color).lightened(0.25), 0.8)
				COMBO.icon(self, z[2], here - Vector2(0, 25), 16.0, UI.CREAM, 0.8)
			UI.text(self, "+", at - Vector2(0, 24), 30, UI.GOLD, 0, 7)
			UI.text(self, "+ your %s" % m["with"], Vector2(mid, 114), UI.fit("+ your %s" % m["with"], 14, s.x - 24), m["color"].lightened(0.35), 0, 4)
			COMBO.ribbon(self, Vector2(mid, 1), 22, _t)
		else:
			UI.shroom(self, at, Vector2(80, 70), c.lerp(c.darkened(0.4), 0.55), 0.0, 6, 0.0, 9)
			UI.glow_rim(self, at, Vector2(80, 70), c.lightened(0.25), 0.45 + 0.55 * _hover)
			_icon(at - Vector2(0, 33), 22.0, Color(0, 0, 0, 0.35))
			_icon(at - Vector2(0, 35), 21.0, UI.CREAM if not disabled else Color(0.7, 0.7, 0.68))
		var tag: String = d.get("tag", "")
		if have() > 0:   # one more of what you own
			UI.pill(self, Vector2(mid, 122), "YOU HAVE %d > %d" % [have(), have() + 1], 13, UI.CYAN, 0)
		elif tag != "" and not duo:
			UI.pill(self, Vector2(mid, 126), tag.to_upper(), 11, c.lightened(0.15), 0)
		var nm: String = d["name"]
		var by := 134.0 if duo else 150.0
		UI.text(self, nm, Vector2(mid, by), UI.fit(nm, 18, s.x - 28), Color(c.lightened(0.35), 0.55 + 0.45 * dim), 0, 5)
		_body(COMBO.body(d["desc"], s.x - 26.0, 27, 17), mid, by + 16.0, 0, 0.45 + 0.55 * dim)
		if m.has("evo"):
			var foot := COMBO.foot_tall(m, s.x - 24.0, true)
			COMBO.foot(self, m, Rect2(12, s.y - 46.0 - foot, s.x - 24.0, foot), true)
		var price: int = d.get("price", -1)
		if price < 0:
			_key_cap(Vector2(mid, s.y - 24), 16, c)
			return
		var note: String = d.get("note", "")   # "SOLD" or how many coins you're short
		if note != "SOLD":
			_key_cap(Vector2(26, s.y - 26), 14, c)
			var g := UI.GOLD if not disabled else Color(0.62, 0.57, 0.46)
			var y := s.y - (26 if note == "" else 42)
			var w := UI.wide(str(price), 23)
			UI.coin(self, Vector2(mid - w * 0.5 - 6, y), 10.0, g)
			UI.text(self, str(price), Vector2(mid + 10, y), 23, g, 0, 5)
			if note != "":
				UI.text(self, note, Vector2(mid, s.y - 18), 13, Color(1.0, 0.5, 0.42), 0, 4)
		else:   # stamped across the card
			draw_set_transform(Vector2(mid, s.y * 0.74), -0.16)
			UI.box(self, Rect2(-76, -27, 152, 52), Color(1.0, 0.42, 0.34), 10, 3, 0, 0.92, Color(0.08, 0.02, 0.03))
			UI.text(self, "SOLD", Vector2.ZERO, 32, Color(1.0, 0.42, 0.34), 0, 0)
			draw_set_transform(Vector2.ZERO)
	## The key that takes it; with a controller A on the one that is picked
	func _key_cap(at: Vector2, px: int, c: Color) -> void:
		if not Settings.BINDS.pad:
			UI.key(self, at, str(num), px, c.lightened(0.2))
		elif has_focus():
			UI.key(self, at, Settings.BINDS.pad_name(JOY_BUTTON_A), px, c.lightened(0.2))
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
		COMBO.icon(self, d.get("icon", "star"), c, r, ic, clampf(r / 20.0, 0.5, 1.0))
