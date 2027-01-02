extends RefCounted
## The loading screen (2026-12-26): the logo's mushroom, which fills with colour while main.gd builds the cave, and a tip.
## The build is one long step, so nothing here waits for a frame: it draws straight away, without nodes, and lets
## Windows know the game is still there. warmup.gd's cover (the same picture) takes over at the end.

const LOGO := preload("res://rot_logo.gd")
const FADE := 0.45      # how it goes when there is no intro after it
const TIPS := ["Rot rising? Hop across the teal caps. Each one sinks under you.",
	"A red circle hits when its bright ring reaches the edge.",
	"Bosses are worn out after a big blow. Hit them then.",
	"When the rot rises, get up on a cap. Each flood has its own trick.",
	"Tougher heroes get hit harder. Armor alone won't save you.",
	"You can change every key and button in Settings.",
	"Golden caps on the rising rot carry treasure."]
static var _layer: CanvasLayer
static var _bar: RID
static var _full := 0.0
static var _tip := -1
static var _size := Vector2.ZERO
static var _front := false   # was our window in front when it began?

static func font() -> Font:
	return load("res://fonts/TitanOne-Regular.ttf")

static func tip() -> String:
	return TIPS[_tip] if _tip >= 0 else ""

static func begin(main: Node) -> void:
	_front = DisplayServer.window_is_focused()
	if DisplayServer.get_name() == "headless":
		return
	_layer = CanvasLayer.new()
	_layer.layer = 119
	main.add_child(_layer)
	main.get_viewport().disable_3d = true   # (half a cave is nothing to look at, and slow)
	var back := RenderingServer.canvas_item_create()
	RenderingServer.canvas_item_set_parent(back, _layer.get_canvas())

	if _tip < 0:
		_tip = randi() % TIPS.size()
	_tip = (_tip + 1) % TIPS.size()
	_bar = RenderingServer.canvas_item_create()
	RenderingServer.canvas_item_set_parent(_bar, _layer.get_canvas())
	_layer.set_meta("items", [back, _bar])
	_layer.set_meta("hold", [font()])   # (or they are gone before they are drawn)
	_size = Vector2.ZERO
	step(0.03)

## The picture and the tip, again when the window changes size (the saved fullscreen is set halfway)
static func _back(size: Vector2) -> void:
	_size = size
	var back: RID = _layer.get_meta("items")[0]

	RenderingServer.canvas_item_clear(back)
	RenderingServer.canvas_item_add_rect(back, Rect2(Vector2.ZERO, size), LOGO.BACK)
	_layer.get_meta("hold")[0].draw_string(back, Vector2(0, size.y * 0.8), TIPS[_tip], HORIZONTAL_ALIGNMENT_CENTER, size.x, 20, Color(0.86, 0.88, 0.82))

## How far it is, 0..1. `listen`: also answer Windows (only while nothing that takes input is there yet)
static func step(k: float, listen := false) -> void:
	if OS.is_debug_build() and OS.has_environment("ROTBORN_DEBUG_MAP"):
		print("load: %.2f at %d ms" % [k, Time.get_ticks_msec()])
	if _layer == null or not is_instance_valid(_layer):
		return
	var size := _layer.get_viewport().get_visible_rect().size
	if size != _size:
		_back(size)
	RenderingServer.canvas_item_clear(_bar)
	var look: Dictionary = LOGO.ONLY_MUSHROOM.duplicate()
	look["fill"] = clampf(k, 0.0, 1.0)
	LOGO.paint(_bar, LOGO.place(size * 0.5, LOGO.fit(size)), look)
	if listen:
		DisplayServer.process_events()
	RenderingServer.force_draw()

## fade: let the game come out from under it (no intro is about to take over)
static func finish(fade := false) -> void:
	if _layer == null or not is_instance_valid(_layer):
		return
	step(1.0)
	_layer.get_viewport().disable_3d = false
	for it in _layer.get_meta("items"):
		RenderingServer.free_rid(it)
	if fade:
		var veil: Control = LOGO.cover()
		_layer.add_child(veil)
		_layer.process_mode = Node.PROCESS_MODE_ALWAYS
		var tw := veil.create_tween()
		tw.tween_interval(0.12)   # (the first frames of a new cave are slow)
		tw.tween_property(veil, "modulate:a", 0.0, FADE)
		tw.tween_callback(_layer.queue_free)
	else:
		_layer.queue_free()
	_layer = null

## Alt-tabbed away meanwhile: nobody was there yet to hear it and pause (main.gd)
static func lost_focus() -> bool:
	return _front and not DisplayServer.window_is_focused()
