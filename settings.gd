class_name Settings
extends RefCounted
## Player settings: loaded from and saved to user://settings.cfg, applied at startup.
## Read with Settings.get_value("key"), change with Settings.set_value("key", value)
## (that applies and saves it straight away).

const PATH := "user://settings.cfg"

const RESOLUTIONS := [Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080), Vector2i(2560, 1440), Vector2i(3840, 2160)]
const WINDOW_MODES := ["Windowed", "Fullscreen", "Exclusive fullscreen"]
const FPS_LIMITS := [30, 60, 90, 120, 144, 165, 240, 0]   # the old "fps_limit" list; only read to carry old saves over
## Refresh rate (Hz): the game's frame rate cap. -1 = match the monitor, 0 = no limit.
## (Godot can't change the monitor's own refresh rate: that's set in the OS display settings.)
const REFRESH_RATES := [-1, 30, 60, 75, 90, 100, 120, 144, 165, 180, 240, 360, 0]
const MOUSE_SENS_MIN := 0.1
const MOUSE_SENS_MAX := 3.0
static var shake := 1.0
static var pad_sens := 1.0
static var invert_y := false
static var crosshair_on := true   # cached for player.gd (_place_camera)
static var mouse_sens := 1.0   # cached for player.gd, which reads it on every mouse move

## The monitor's refresh rate in Hz (60 if the system doesn't say)
static func monitor_hz() -> int:
	if DisplayServer.get_name() == "headless":
		return 60
	var hz := DisplayServer.screen_get_refresh_rate(DisplayServer.window_get_current_screen())
	return roundi(hz) if hz > 0.0 else 60

## Frames per second the "refresh" setting allows (0 = no limit)
static func hud_scale() -> float:
	return HUD_UNIT * HUD_SCALES[clampi(get_value("hud_size"), 0, HUD_SCALES.size() - 1)]

static func refresh_fps() -> int:
	var r: int = REFRESH_RATES[clampi(get_value("refresh"), 0, REFRESH_RATES.size() - 1)]
	return monitor_hz() if r < 0 else r
const RENDER_SCALES := [0.5, 0.67, 0.75, 0.85, 1.0]        # 3D resolution, lower = faster
const SHADOW_LEVELS := ["High", "Medium", "Off"]
const UI_SCALES := [0.8, 0.9, 1.0, 1.15, 1.3, 1.5]   # on top of the automatic window scaling
const HUD_SCALES := [0.7, 0.8, 0.9, 1.0, 1.15, 1.3, 1.5]   # the in-game HUD only (2026-12-21)...
const HUD_UNIT := 0.8   # ...times this (2026-12-26: what used to be 80% is 100% now)
## Quality presets: one pick sets the heavy graphics options together. On an integrated GPU
## (laptop graphics) Medium or Low is where 60 fps lives; see README "Frame rate".
const QUALITY_NAMES := ["Low", "Medium", "High", "Ultra", "Custom"]
const QUALITY := [   # fancy_fx, shadows, antialias, render_scale (indexes into the lists above)
	{"fancy_fx": false, "shadows": 2, "antialias": 2, "render_scale": 2},
	{"fancy_fx": false, "shadows": 1, "antialias": 1, "render_scale": 4},
	{"fancy_fx": true, "shadows": 1, "antialias": 4, "render_scale": 4},
	{"fancy_fx": true, "shadows": 0, "antialias": 4, "render_scale": 4},
]

## Which preset the current options match (4 = Custom)
static func quality_now() -> int:
	for i in QUALITY.size():
		var ok := true
		for k in QUALITY[i]:
			if get_value(k) != QUALITY[i][k]:
				ok = false
		if ok:
			return i
	return 4

static func apply_quality(i: int) -> void:
	if i < 0 or i >= QUALITY.size():
		return
	for k in QUALITY[i]:
		set_value(k, QUALITY[i][k])

const AA_MODES := ["MSAA 4x + FXAA (soft)", "MSAA 2x", "FXAA only", "Off", "MSAA 4x (sharp)"]

const DEFAULTS := {
	"window_mode": 0,        # index into WINDOW_MODES
	"resolution": 0,         # index into RESOLUTIONS (used in windowed mode)
	"vsync": true,
	"refresh": 0,            # index into REFRESH_RATES (0 = match the monitor)
	"mouse_sens": 1.0,       # camera turn speed from the mouse, MOUSE_SENS_MIN..MAX (1 = the old speed)
	"pad_sens": 1.0,         # camera turn speed from the controller stick (and arrow keys)
	"invert_y": false,       # look up / down the other way round
	"shake": 1.0,            # screen shake, 0 = none
	"master_volume": 1.0,    # everything, 0..1
	"render_scale": 4,       # index into RENDER_SCALES (4 = 100%)
	"fancy_fx": true,        # glow, ambient occlusion, volumetric fog (F in game)
	"shadows": 0,            # index into SHADOW_LEVELS
	"antialias": 4,          # index into AA_MODES (4 = MSAA 4x without the FXAA blur)
	"show_fps": false,
	"draw_thread": false,    # drawing on its own processor core: faster in swarms, but Godot calls it experimental. Takes a restart
	"ui_scale": 2,           # index into UI_SCALES (2 = 100%)
	"hud_size": 3,          # index into HUD_SCALES (3 = 100%)
	"crosshair": true,       # the dot in the middle of the screen (crosshair.gd)
	"crosshair_color": Color(0, 0, 0),
	"crosshair_size": 6.0,   # across, in pixels at 1280x720
	"outline_strength": 0.5, # colored rims on enemies and the hero: 0 = off, 1 = the old full rim
	"outline_enemy": Color(1.0, 0.55, 0.2),   # rim color on enemies (bosses stay red)
	"outline_hero": Color(0.55, 0.95, 1.0),   # rim color on your hero
	"music_on": true,
	"music_volume": 0.8,     # 0..1
	"sfx_volume": 1.0,       # 0..1
}

static var _cfg: ConfigFile

static func _ensure_loaded() -> void:
	if _cfg != null:
		return
	_cfg = ConfigFile.new()
	var first_run := _cfg.load(PATH) != OK   # a missing file is fine: defaults are used
	# First launch on laptop / integrated graphics: start on Medium (about 66 fps at 1080p on
	# an Intel Iris Xe, where Ultra gives about 38). Desktop graphics cards keep Ultra.
	if first_run and RenderingServer.get_video_adapter_type() == RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU:
		for k in QUALITY[1]:
			_cfg.set_value("settings", k, QUALITY[1][k])
		_cfg.save(PATH)

static func get_value(key: String) -> Variant:
	_ensure_loaded()
	# the old on/off "outlines" setting: off carries over as strength 0
	if key == "outline_strength" and not _cfg.has_section_key("settings", key) \
			and not _cfg.get_value("settings", "outlines", true):
		return 0.0
	# the old "FPS limit" setting carries over to the nearest refresh rate entry
	if key == "refresh" and not _cfg.has_section_key("settings", key) and _cfg.has_section_key("settings", "fps_limit"):
		var old: int = FPS_LIMITS[clampi(int(_cfg.get_value("settings", "fps_limit")), 0, FPS_LIMITS.size() - 1)]
		var i := REFRESH_RATES.find(old)
		if i >= 0:
			return i
	return _cfg.get_value("settings", key, DEFAULTS[key])

static func set_value(key: String, value: Variant) -> void:
	_ensure_loaded()
	_cfg.set_value("settings", key, value)
	_cfg.save(PATH)
	apply(key)

## Applies every setting. main.gd calls it on every scene load (each run, each restart).
## The window is only set the first time (2026-12-20): setting it again on every load pulled
## you out of fullscreen (when it was entered with F11 or the OS) and re-centred the window.
## Changing it in Settings still applies at once (set_value -> apply).
static var _window_done := false
static func apply_all() -> void:
	for key in DEFAULTS:
		if (key == "window_mode" or key == "resolution") and _window_done:
			continue
		apply(key)
	_window_done = true

## F11 (main.gd): fullscreen <-> windowed, remembered like the Settings option
static func toggle_fullscreen() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var full := tree != null and tree.root.mode != Window.MODE_WINDOWED
	set_value("window_mode", 0 if full else 1)

static func apply(key: String) -> void:
	match key:
		"window_mode", "resolution":
			_apply_window()
		"hud_size":
			var t2 := Engine.get_main_loop() as SceneTree
			var m2 = t2.current_scene if t2 != null else null
			if m2 != null and m2.get("hud") != null:
				m2.hud.set_hud_scale(hud_scale())
		"ui_scale":
			var tree := Engine.get_main_loop() as SceneTree
			if tree != null:
				tree.root.content_scale_factor = UI_SCALES[clampi(get_value("ui_scale"), 0, UI_SCALES.size() - 1)]
		"vsync", "refresh":
			_apply_pace()
		"draw_thread":
			_write_draw_thread()
		"mouse_sens":
			mouse_sens = clampf(float(get_value("mouse_sens")), MOUSE_SENS_MIN, MOUSE_SENS_MAX)
		"pad_sens":
			pad_sens = clampf(float(get_value("pad_sens")), 0.3, 3.0)
		"invert_y":
			invert_y = bool(get_value("invert_y"))
		"shake":
			shake = clampf(float(get_value("shake")), 0.0, 1.0)
		"master_volume":
			AudioServer.set_bus_volume_db(0, linear_to_db(maxf(float(get_value("master_volume")), 0.0001)))
		"render_scale":
			var tree := Engine.get_main_loop() as SceneTree
			if tree != null:
				tree.root.scaling_3d_scale = RENDER_SCALES[clampi(get_value("render_scale"), 0, RENDER_SCALES.size() - 1)]
		"antialias":
			var tree := Engine.get_main_loop() as SceneTree
			if tree != null:
				var mode := clampi(get_value("antialias"), 0, AA_MODES.size() - 1)
				tree.root.msaa_3d = [Viewport.MSAA_4X, Viewport.MSAA_2X, Viewport.MSAA_DISABLED, Viewport.MSAA_DISABLED, Viewport.MSAA_4X][mode]
				tree.root.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if mode == 0 or mode == 2 else Viewport.SCREEN_SPACE_AA_DISABLED
		"crosshair", "crosshair_color", "crosshair_size":
			crosshair_on = bool(get_value("crosshair"))
			var t4 := Engine.get_main_loop() as SceneTree
			if t4 != null:
				t4.call_group("crosshair", "queue_redraw")
		"outline_enemy", "outline_hero":
			Enemy.refresh_outline_colors()
		"outline_strength":
			var tree := Engine.get_main_loop() as SceneTree
			Enemy.set_outline_strength(float(get_value("outline_strength")), tree.current_scene if tree != null else null)
		"music_on", "music_volume", "sfx_volume":
			Sfx.apply_settings(get_value("music_on"), get_value("music_volume"), get_value("sfx_volume"))
		# fancy_fx, shadows and show_fps are read by main.gd / menus.gd when they need them
	if key in QUALITY[0]:   # Low and Medium switch far things to their simpler shapes sooner
		var t3 := Engine.get_main_loop() as SceneTree
		if t3 != null:
			t3.root.mesh_lod_threshold = [3.0, 2.0, 1.0, 1.0, 1.0][quality_now()]

## Godot picks how it draws before any script runs, so the choice waits in a file it reads at
## the next start (project.godot, config/project_settings_override).
const DRAW_THREAD_PATH := "user://draw_thread.cfg"
static func _write_draw_thread() -> void:
	var on: bool = get_value("draw_thread")
	if on == FileAccess.file_exists(DRAW_THREAD_PATH):
		return
	if on:
		var f := FileAccess.open(DRAW_THREAD_PATH, FileAccess.WRITE)
		if f != null:
			f.store_string("[rendering]\n\ndriver/threads/thread_model=2\n")
	else:
		DirAccess.remove_absolute(DRAW_THREAD_PATH)

## VSync and the frame cap. (Dropping the cap when VSync runs at the same rate was tried on 2026-12-23: no steadier.)
static func _apply_pace() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var vs: bool = get_value("vsync")
	var mode := DisplayServer.VSYNC_ENABLED if vs else DisplayServer.VSYNC_DISABLED
	if DisplayServer.window_get_vsync_mode() != mode:   # (setting it rebuilds the swapchain: a hitch)
		DisplayServer.window_set_vsync_mode(mode)
	Engine.max_fps = refresh_fps()

static func _apply_window() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or DisplayServer.get_name() == "headless":
		return
	var win := tree.root
	# Menus and HUD scale with the window, using 1280x720 as the base size.
	win.content_scale_size = Vector2i(1280, 720)
	win.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	win.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	match int(get_value("window_mode")):
		1:
			win.mode = Window.MODE_FULLSCREEN
		2:
			win.mode = Window.MODE_EXCLUSIVE_FULLSCREEN
		_:
			win.mode = Window.MODE_WINDOWED
			var size: Vector2i = RESOLUTIONS[clampi(get_value("resolution"), 0, RESOLUTIONS.size() - 1)]
			var screen := DisplayServer.window_get_current_screen()
			var usable := DisplayServer.screen_get_usable_rect(screen)
			size = size.min(usable.size)   # never bigger than the monitor
			win.size = size
			win.position = usable.position + (usable.size - size) / 2
	_apply_pace()   # "match monitor" follows the screen the window is on
