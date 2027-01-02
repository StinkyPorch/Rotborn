extends Node
## The first minutes on a new computer (2027-01-01): when the graphics card can't keep up, the quality goes down a
## step by itself, and a line says so. Never up, never again once you have played a while, and never once you picked
## a quality yourself (settings.gd "quality_tuned"). Loaded by path from main.gd.

const LOOK := 6.0             # seconds looked at, each time
const LEAST_FPS := 45.0
const ITS_FAULT := 0.6        # only if this share of a frame is the graphics card's: fewer effects don't help a slow processor
const ENOUGH := 150.0         # seconds of fighting that went well: done for good
var main: Node
var _t := -2.0
var _n := 0
var _gpu := 0.0
var _good := 0.0

static func wanted() -> bool:
	return not Settings.get_value("quality_tuned") and (OS.has_feature("template") or OS.has_environment("ROTBORN_TUNE"))

func _ready() -> void:
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)

func _exit_tree() -> void:
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), false)

func _process(delta: float) -> void:
	if not main.round_active or get_tree().paused or main.menus.is_open() or not DisplayServer.window_is_focused() or delta > 0.5:
		_again(-2.0)   # (the first moments back are never smooth)
		return
	_t += delta
	if _t <= 0.0:
		return
	_n += 1
	_gpu += RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()) * 0.001
	if _t < LOOK:
		return
	var cap := minf(Engine.max_fps if Engine.max_fps > 0 else 999.0, maxf(DisplayServer.screen_get_refresh_rate(), 30.0))
	var slow := _n / _t < minf(LEAST_FPS, cap * 0.75) and _gpu / _t > ITS_FAULT
	_good += 0.0 if slow else _t
	_again(0.0)
	var now := Settings.quality_now()
	if slow and now in [1, 2, 3]:
		Settings.apply_quality(now - 1)
		main.scenery.fx_on = Settings.get_value("fancy_fx")
		main.scenery._apply_fx()
		main.scenery.apply_shadows(Settings.get_value("shadows"))
		main.menus._sync_quality()
		main.note_for(main.player, "Graphics set to %s so it runs smoothly. You can change it in Settings" % Settings.QUALITY_NAMES[now - 1], 5.0)
		_again(-4.0)
	if _good > ENOUGH or now == 0 or now == 4:
		Settings.set_value("quality_tuned", true)
		queue_free()

func _again(from: float) -> void:
	_t = from
	_n = 0
	_gpu = 0.0
