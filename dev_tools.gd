extends CanvasLayer
## Testing tools: jump to a state instead of replaying a run.
##
## F1 or ` (the key left of 1) opens the panel during a run; the title screen has a
## "Testing tools" button too. Nothing shows unless you open it.
##
## Live (this run): jump to round N, skip the round, kill everything, force the next round's
## kind, spawn any enemy or boss, set your level, add coins and spores, full heal, god mode,
## switch map, day or night, add a test bot.
## Test run setup: the same main settings saved for every run start (restarts with R too),
## until you press "Clear setup". Launch arguments fill it in (after Godot's own arguments
## and a "--"), for example:
##   Godot --path . -- --round=20 --level=10 --map=caverns --god --night
## --round=N --level=N --map=crypt|caverns|forge --night --day --god --coins=N --spores=N
## --next=normal|hounds|swarm|boss|boss2 (first round's kind) --dev (open the panel at start)
## --title (show the title screen anyway). --bots=N is still read by main.gd.
##
## Online co-op: only the host can use it. Joined players get a "host only" note. Switching
## map, adding bots and restarting into a test run are offline only (they would put the
## joined players' maps or heroes out of step).
##
## main.gd creates this (by path, no class_name) and calls before_build() before the map is
## built and after_build() once the run is set up. The only other hook is main.dev_force_kind.

var main: Node   # main.gd

const KINDS := ["normal", "hounds", "swarm", "boss", "boss2"]
const SPAWNS := ["grunt", "spitter", "bloater", "bug", "hound", "boss", "boss2"]
const IDS := ["crypt", "caverns", "forge"]   # DungeonTheme.IDS

var god := false
var _open := false
var _title_mode := false
var _paused_by_me := false
var _panel: PanelContainer
var _live: VBoxContainer          # hidden on the title screen
var _status: Label
var _offline_only: Array = []     # controls turned off while online
var _w := {}                      # widgets by name

# ---------------- Test run setup (Engine meta "dev_opts", kept across reloads) ----------------
static func opts() -> Dictionary:
	return Engine.get_meta("dev_opts", {})

static func set_opts(o: Dictionary) -> void:
	if o.is_empty():
		if Engine.has_meta("dev_opts"):
			Engine.remove_meta("dev_opts")
	else:
		Engine.set_meta("dev_opts", o)

static func _map_id(v: String) -> String:
	v = v.to_lower()
	if v.is_valid_int() and v.to_int() >= 0 and v.to_int() < IDS.size():
		return IDS[v.to_int()]
	for id in IDS:
		if v != "" and id.begins_with(v):
			return id
	return ""

## Testing tools only exist in debug builds (running from the editor or `godot --path .`).
## Release exports (what players get from itch.io) have no panel, no F1 / ` key and ignore the
## launch arguments, so nobody can give themselves spores or god mode. (2026-12-21)
static func enabled() -> bool:
	return OS.is_debug_build()

## Launch arguments, read once per game start (restarts keep them through dev_opts)
static func _read_args() -> void:
	if Engine.has_meta("dev_args_read"):
		return
	Engine.set_meta("dev_args_read", true)
	if not enabled():
		return
	var o := {}
	var any := false
	var title := false
	for a in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.split("=", true, 1)
		var v: String = kv[1] if kv.size() > 1 else ""
		match kv[0]:
			"--round":
				o["round"] = clampi(v.to_int(), 1, 999)
			"--level":
				o["level"] = clampi(v.to_int(), 1, 200)
			"--map":
				if _map_id(v) != "":
					o["map"] = _map_id(v)
				else:
					push_warning("dev_tools: unknown --map=%s (crypt, caverns or forge)" % v)
			"--night":
				o["time"] = "night"
			"--day":
				o["time"] = "day"
			"--god":
				o["god"] = true
			"--coins":
				o["coins"] = maxi(0, v.to_int())
			"--next":
				if v in KINDS:
					o["next"] = v
			"--dev":
				o["panel"] = true
			"--spores":   # once per launch, not every restart
				Meta.add_spores(maxi(0, v.to_int()))
				any = true
			"--title":
				title = true
	if not o.is_empty():
		set_opts(o)
		any = true
	if any and not title:
		Engine.set_meta("skip_title", true)   # straight into the test run

## Before the map is built (not when joining someone's game): round and map
func before_build() -> void:
	_read_args()
	var o := opts()
	var r := int(o.get("round", 0))
	if r > 1:   # the next round started is r, scaled as if you got there (map tier included)
		main.round_num = r - 1
		main.map_tier = _tier_for(r)
		Engine.set_meta("map_offset", main.map_tier)
	var mp := str(o.get("map", ""))
	if mp in IDS:   # the look you asked for, whatever map tier the round puts you on
		Engine.set_meta("dungeon_theme", posmod(IDS.find(mp) - main.map_tier, IDS.size()))

func _tier_for(r: int) -> int:
	return maxi(0, r - 1) / int(main.MAP_EVERY)

## Once the heroes, HUD and menus exist
func after_build() -> void:
	layer = 20   # above the menus (10)
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	if Net.is_client():
		return
	var o := opts()
	if o.is_empty():
		return
	if int(o.get("level", 0)) > 1:
		set_level(int(o["level"]), true)
	main.player.coins += int(o.get("coins", 0))
	if o.get("time", "") != "":
		set_night(o["time"] == "night")
	god = bool(o.get("god", false))
	for i in maxi(0, int(o.get("bots", 0)) - (main.players.size() - 1)):
		add_bot()
	if str(o.get("next", "")) != "":
		main.dev_force_kind = str(o["next"])
	_sync_setup()
	if o.get("panel", false):
		open.call_deferred(false)

# ---------------- Every frame ----------------
func _physics_process(_delta: float) -> void:
	if not god or main == null or main.player == null:
		return
	var p = main.player
	if p.is_dead:
		p.revive(1.0)
	p.invuln = maxf(p.invuln, 0.3)   # (hurt() ignores hits while this is up)
	p.hp = p.max_hp                  # (fall damage clears invuln first)

func _input(event: InputEvent) -> void:
	if not enabled():
		return
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	var k: int = event.physical_keycode
	if k == KEY_F1 or k == KEY_QUOTELEFT:
		get_viewport().set_input_as_handled()
		if _open:
			close()
		else:
			open(main.menus != null and main.menus.on_title)
	elif _open and k == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		close()

# ---------------- Opening and closing ----------------
func open(title_mode: bool = false) -> void:
	if not enabled():
		return
	if Net.is_client():
		main._banner_local("Testing tools: only the host can use them online.", 2.5)
		return
	_open = true
	_title_mode = title_mode
	_live.visible = not title_mode
	for c in _offline_only:
		c.disabled = Net.online()
	_w["start"].text = "Start test run" if title_mode else "Restart with this setup"
	_w["round"].value = maxi(1, main.round_num + 1)
	_w["level"].value = main.player.level
	_w["god"].set_pressed_no_signal(god)
	_sync_setup()
	_say("")
	_panel.show()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_paused_by_me = false
	if not title_mode and main.can_pause() and not get_tree().paused and _w["pause"].button_pressed:
		get_tree().paused = true
		_paused_by_me = true

func close() -> void:
	_open = false
	_panel.hide()
	if _paused_by_me and not main.menu.visible and not main.menus.is_open():
		get_tree().paused = false
	_paused_by_me = false
	if not main.game_over and not main.menu.visible and not main.menus.is_open():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _say(text: String) -> void:
	if _status != null:
		_status.text = text

# ---------------- Live actions ----------------
func _clear_enemies() -> void:
	for e in get_tree().get_nodes_in_group("enemies"):
		e.remove_from_group("enemies")
		e.queue_free()
	main.boss = null

## The next round started is n (the current one is dropped), on the map tier round n is on
func jump_to_round(n: int) -> void:
	if main.game_over:
		return
	n = maxi(1, n)
	_clear_enemies()
	main.to_spawn = 0
	main.round_active = false
	main.scenery.sanctum.lock_for_boss(false)
	Sfx.set_mood("run")
	var tier := _tier_for(n)
	if tier != main.map_tier:
		main.map_tier = tier - 1   # _teleport adds one and builds that map
		main._teleport()
	main.round_num = n - 1
	main.intermission = 2.0
	main._banner_local("Test: next round is %d" % n, 2.0)
	_say("Next round: %d (map %d)" % [n, main.map_tier + 1])

## Drop the current round's enemies (no loot) and count it as cleared
func skip_round() -> void:
	if main.game_over:
		return
	_clear_enemies()
	main.to_spawn = 0
	if main.round_active:
		main._round_clear()
		_say("Round %d skipped" % main.round_num)
	else:
		main.intermission = 0.0
		_say("Starting the next round")

## Kill every enemy as if you had (kills, xp and loot are yours)
func kill_all() -> void:
	var n := 0
	for e in get_tree().get_nodes_in_group("enemies"):
		if not e.dead:
			e.last_hit_by = main.player
			e.take_damage(e.hp + 1.0)
			n += 1
	_say("Killed %d" % n)

func start_next(kind: String) -> void:
	if main.game_over:
		return
	main.dev_force_kind = kind
	if main.round_active:
		_say("Round %d will be %s" % [main.round_num + 1, kind])
	else:
		main.intermission = 0.0
		_say("Starting a %s round" % kind)

func spawn(kind: String, count: int) -> void:
	if main.game_over:
		return
	var made := 0
	for i in count:
		var e = main._spawn_enemy(kind)
		if e == null:
			continue
		made += 1
		if kind == "boss" or kind == "boss2":   # the boss bar follows it
			main.boss = e
			main.boss_title = Enemy.boss2_name() if kind == "boss2" else DungeonTheme.s("boss")
	_say("Spawned %d %s" % [made, kind])

## Level your hero up to lv. random: each level takes one of its three picks at random
## (milestones every 5th level too); otherwise every pick opens for you to choose.
func set_level(lv: int, random: bool) -> void:
	var p = main.player
	var from: int = p.level
	if lv <= from:
		_say("Already level %d (levels only go up)" % from)
		return
	if random:
		p.is_local = false   # main._offer then auto-picks, as it does for a test bot
	for i in lv - from:
		p.add_xp(p.xp_needed - p.xp)
	p.is_local = true
	_say("Level %d%s" % [p.level, " (random upgrades)" if random else ""])

func set_night(night: bool) -> void:
	main.clock = (main.DAY_LEN + 1.0) if night else 20.0   # _update_day does the rest next frame
	_say("Night" if night else "Day")

func full_heal() -> void:
	var p = main.player
	if p.is_dead:
		p.revive(1.0)
	p.hp = p.max_hp
	_say("Healed")

## Offline only: a bot teammate (player_bot.gd), up to 4 heroes
func add_bot() -> void:
	if Net.online() or main.players.size() >= 4:
		_say("Bots: offline only, 4 heroes at most")
		return
	var ids := Heroes.ids().filter(func(id): return id != main.player.hero_id)
	var i: int = main.players.size() - 1
	var bot = main._add_hero(false, ids[i % ids.size()] if not ids.is_empty() else "")
	bot.global_position = main.player.global_position + Vector3(2.5 * (i + 1), 0.5, 1.5)
	_say("Bot added (%d heroes)" % main.players.size())

## Offline only: rebuild the map in another look, keeping the run (rounds, hero, coins)
func switch_map(id: String) -> void:
	if Net.online() or main.game_over or not id in IDS:
		return
	Engine.set_meta("dungeon_theme", posmod(IDS.find(id) - main.map_tier, IDS.size()))
	main.map_tier -= 1   # _teleport adds it back and builds the map in the new look
	main._teleport()
	_say("Map: %s" % DungeonTheme.s("title"))

# ---------------- Setup ----------------
func _setup_from_widgets() -> Dictionary:
	var o := {}
	if int(_w["s_round"].value) > 1:
		o["round"] = int(_w["s_round"].value)
	if int(_w["s_level"].value) > 1:
		o["level"] = int(_w["s_level"].value)
	if _w["s_map"].selected > 0:
		o["map"] = IDS[_w["s_map"].selected - 1]
	if _w["s_time"].selected > 0:
		o["time"] = ["", "day", "night"][_w["s_time"].selected]
	if _w["s_god"].button_pressed:
		o["god"] = true
	if int(_w["s_coins"].value) > 0:
		o["coins"] = int(_w["s_coins"].value)
	if int(_w["s_bots"].value) > 0:
		o["bots"] = int(_w["s_bots"].value)
	if _w["s_next"].selected > 0:
		o["next"] = KINDS[_w["s_next"].selected - 1]
	return o

func _sync_setup() -> void:
	if _w.is_empty():
		return
	var o := opts()
	_w["s_round"].value = int(o.get("round", 1))
	_w["s_level"].value = int(o.get("level", 1))
	_w["s_map"].selected = IDS.find(str(o.get("map", ""))) + 1
	_w["s_time"].selected = ["", "day", "night"].find(str(o.get("time", "")))
	_w["s_god"].set_pressed_no_signal(bool(o.get("god", false)))
	_w["s_coins"].value = int(o.get("coins", 0))
	_w["s_bots"].value = int(o.get("bots", 0))
	_w["s_next"].selected = KINDS.find(str(o.get("next", ""))) + 1

func _start_test_run() -> void:
	if Net.online():
		return
	set_opts(_setup_from_widgets())
	main.menus._reload(false)   # reload straight into a run; before_build / after_build apply it

# ---------------- The panel ----------------
func _build() -> void:
	var th := Theme.new()
	th.default_font_size = 14
	_panel = PanelContainer.new()
	th.set_icon("unchecked", "CheckBox", _empty_box())   # (the stock one is invisible on the dark panel)
	_panel.theme = th
	_panel.visible = false
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.05, 0.06, 0.07, 0.94)
	box.border_color = Color(1.0, 0.75, 0.25, 0.9)
	box.set_border_width_all(2)
	box.set_corner_radius_all(6)
	box.set_content_margin_all(10)
	_panel.add_theme_stylebox_override("panel", box)
	add_child(_panel)
	_panel.anchor_left = 1.0
	_panel.anchor_right = 1.0
	_panel.anchor_top = 0.0
	_panel.anchor_bottom = 1.0
	_panel.offset_left = -430
	_panel.offset_right = -12
	_panel.offset_top = 60
	_panel.offset_bottom = -60
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_panel.add_child(scroll)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 6)
	scroll.add_child(col)

	var head := Label.new()
	head.text = "TESTING TOOLS   (F1 or ` to close)"
	head.add_theme_font_size_override("font_size", 17)
	head.add_theme_color_override("font_color", Color(1.0, 0.8, 0.35))
	col.add_child(head)
	_status = Label.new()
	_status.add_theme_color_override("font_color", Color(0.6, 1.0, 0.7))
	col.add_child(_status)

	# --- live ---
	_live = VBoxContainer.new()
	_live.add_theme_constant_override("separation", 6)
	col.add_child(_live)
	_heading(_live, "This run")
	var r := _row(_live)
	_w["round"] = _spin(r, 1, 999, 1)
	_btn(r, "Jump to round", func(): jump_to_round(int(_w["round"].value)))
	r = _row(_live)
	_btn(r, "Skip round", skip_round)
	_btn(r, "Kill all", kill_all)
	r = _row(_live)
	_w["kind"] = _opt(r, KINDS)
	_btn(r, "Next round as this", func(): start_next(KINDS[_w["kind"].selected]))
	r = _row(_live)
	_w["spawn"] = _opt(r, SPAWNS)
	_w["count"] = _spin(r, 1, 50, 1)
	_btn(r, "Spawn", func(): spawn(SPAWNS[_w["spawn"].selected], int(_w["count"].value)))

	_heading(_live, "Hero")
	r = _row(_live)
	_w["level"] = _spin(r, 1, 200, 1)
	_btn(r, "Set (random picks)", func(): set_level(int(_w["level"].value), true))
	_btn(r, "Set (pick)", func(): set_level(int(_w["level"].value), false))
	r = _row(_live)
	_btn(r, "+100 coins", func():
		main.player.coins += 100
		_say("Coins: %d" % main.player.coins))
	_btn(r, "+100 spores", func():
		Meta.add_spores(100)
		_say("Spores: %d" % Meta.spores()))
	_btn(r, "Full heal", full_heal)
	r = _row(_live)
	_w["god"] = CheckBox.new()
	_w["god"].text = "God mode"
	_w["god"].focus_mode = Control.FOCUS_NONE
	_w["god"].toggled.connect(func(on: bool):
		god = on
		_say("God mode " + ("on" if on else "off")))
	r.add_child(_w["god"])
	_w["pause"] = CheckBox.new()
	_w["pause"].text = "Pause while open (solo)"
	_w["pause"].button_pressed = true
	_w["pause"].focus_mode = Control.FOCUS_NONE
	r.add_child(_w["pause"])

	_heading(_live, "World")
	r = _row(_live)
	_btn(r, "Day", func(): set_night(false))
	_btn(r, "Night", func(): set_night(true))
	_offline_only.append(_btn(r, "Add test bot", add_bot))
	r = _row(_live)
	_w["map"] = _opt(r, IDS)
	_w["map"].selected = maxi(0, IDS.find(DungeonTheme.id()))
	_offline_only.append(_btn(r, "Switch map", func(): switch_map(IDS[_w["map"].selected])))

	# --- prototypes (prototypes.gd) ---
	_heading(col, "Extra features")
	var P = main.PROTOTYPES
	r = _row(col)
	var lk := _opt(r, P.LOOKS)
	lk.selected = P.look()
	lk.item_selected.connect(func(i: int): P.set_look(i))
	for pair in [["heart", "Rot Hearts: hold a circle mid-round"], ["shrine", "Cursed shrine between rounds"], ["evolve", "Upgrade evolutions"], ["intro", "Boss entrance"], ["lastkill", "Slow motion on the last kill"]]:
		var cb := CheckBox.new()
		cb.text = pair[1]
		cb.focus_mode = Control.FOCUS_NONE
		cb.button_pressed = P.on(pair[0])
		cb.toggled.connect(func(v: bool): P.set_on(pair[0], v))
		col.add_child(cb)

	# --- setup ---
	_heading(col, "Test run setup (every run start, R too)")
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	col.add_child(grid)
	_w["s_round"] = _spin(_label(grid, "Start round"), 1, 999, 1)
	_w["s_level"] = _spin(_label(grid, "Hero level"), 1, 200, 1)
	_w["s_map"] = _opt(_label(grid, "Map"), ["(as picked)"] + IDS)
	_w["s_time"] = _opt(_label(grid, "Time"), ["(normal)", "day", "night"])
	_w["s_next"] = _opt(_label(grid, "First round kind"), ["(normal order)"] + KINDS)
	_w["s_coins"] = _spin(_label(grid, "Coins"), 0, 99999, 0)
	_w["s_bots"] = _spin(_label(grid, "Test bots"), 0, 3, 0)
	_w["s_god"] = CheckBox.new()
	_w["s_god"].text = "on"
	_w["s_god"].focus_mode = Control.FOCUS_NONE
	_label(grid, "God mode").add_child(_w["s_god"])
	r = _row(col)
	_w["start"] = _btn(r, "Start test run", _start_test_run)
	_offline_only.append(_w["start"])
	_btn(r, "Clear setup", func():
		set_opts({})
		_sync_setup()
		_say("Setup cleared (normal runs from now on)"))
	var hint := Label.new()
	hint.text = "Launch: -- --round=20 --level=10 --map=caverns --god --night\n--coins=N --spores=N --next=boss --bots=N --dev --title"
	hint.add_theme_color_override("font_color", Color(0.65, 0.65, 0.65))
	hint.add_theme_font_size_override("font_size", 12)
	col.add_child(hint)
	if Net.online():
		var note := Label.new()
		note.text = "Online: host only. Map switch, bots and test restarts are offline only."
		note.autowrap_mode = TextServer.AUTOWRAP_WORD
		note.add_theme_color_override("font_color", Color(1.0, 0.6, 0.4))
		col.add_child(note)

func _empty_box() -> ImageTexture:
	var im := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	im.fill_rect(Rect2i(1, 1, 14, 14), Color(0.62, 0.62, 0.62))
	im.fill_rect(Rect2i(2, 2, 12, 12), Color(0.1, 0.1, 0.1))
	return ImageTexture.create_from_image(im)

func _heading(parent: Control, text: String) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_color_override("font_color", Color(1.0, 0.8, 0.35, 0.85))
	parent.add_child(l)

func _row(parent: Control) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	parent.add_child(h)
	return h

## A grid row: the label, then a box for the widget (returned)
func _label(grid: GridContainer, text: String) -> HBoxContainer:
	var l := Label.new()
	l.text = text
	grid.add_child(l)
	var h := HBoxContainer.new()
	grid.add_child(h)
	return h

func _btn(parent: Control, text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE   # so Space (jump) never presses it again
	b.pressed.connect(action)
	parent.add_child(b)
	return b

func _spin(parent: Control, lo: int, hi: int, val: int) -> SpinBox:
	var s := SpinBox.new()
	s.min_value = lo
	s.max_value = hi
	s.step = 1
	s.value = val
	s.custom_minimum_size = Vector2(80, 0)
	parent.add_child(s)
	return s

func _opt(parent: Control, items: Array) -> OptionButton:
	var o := OptionButton.new()
	for it in items:
		o.add_item(str(it))
	o.focus_mode = Control.FOCUS_NONE
	parent.add_child(o)
	return o
