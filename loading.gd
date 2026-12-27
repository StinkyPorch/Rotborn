extends RefCounted
## The loading screen (2026-12-26): the start picture with a bar that fills while main.gd builds the cave, and a tip.
## The build is one long step, so nothing here waits for a frame: it draws straight away, without nodes, and lets
## Windows know the game is still there. warmup.gd's cover (the same picture) takes over at the end.

const TIPS := ["Rot rising? Hop across the teal caps. Each one sinks under you.",
	"A red circle hits when its bright ring reaches the edge.",
	"Bosses are worn out after a big blow. Hit them then.",
	"Falling rocks aim where you're heading. Change direction.",
	"Tougher heroes get hit harder. Armor alone won't save you.",
	"You can change every key and button in Settings.",
	"Golden caps on the rising rot carry treasure."]
static var _layer: CanvasLayer
static var _bar: RID
static var _full := 0.0
static var _tip := -1
static var _size := Vector2.ZERO
static var _front := false   # was our window in front when it began?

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
	var logo: Texture2D = load("res://splash.png")
	if _tip < 0:
		_tip = randi() % TIPS.size()
	_tip = (_tip + 1) % TIPS.size()
	var font: Font = load("res://fonts/TitanOne-Regular.ttf")
	_bar = RenderingServer.canvas_item_create()
	RenderingServer.canvas_item_set_parent(_bar, _layer.get_canvas())
	_layer.set_meta("items", [back, _bar])
	_layer.set_meta("hold", [logo, font])   # (or they are gone before they are drawn)
	_size = Vector2.ZERO
	step(0.03)

## The picture and the tip, again when the window changes size (the saved fullscreen is set halfway)
static func _back(size: Vector2) -> void:
	_size = size
	var back: RID = _layer.get_meta("items")[0]
	var logo: Texture2D = _layer.get_meta("hold")[0]
	var font: Font = _layer.get_meta("hold")[1]
	RenderingServer.canvas_item_clear(back)
	RenderingServer.canvas_item_add_rect(back, Rect2(Vector2.ZERO, size), ProjectSettings.get_setting("application/boot_splash/bg_color"))
	var k := minf(size.x / logo.get_width(), size.y / logo.get_height())
	var at := logo.get_size() * k
	RenderingServer.canvas_item_add_texture_rect(back, Rect2((size - at) * 0.5, at), logo.get_rid())
	font.draw_string(back, Vector2(0, size.y * 0.8), TIPS[_tip], HORIZONTAL_ALIGNMENT_CENTER, size.x, 20, Color(0.86, 0.88, 0.82))

## How far it is, 0..1. `listen`: also answer Windows (only while nothing that takes input is there yet)
static func step(k: float, listen := false) -> void:
	if _layer == null or not is_instance_valid(_layer):
		return
	var size := _layer.get_viewport().get_visible_rect().size
	if size != _size:
		_back(size)
	var r := Rect2(size.x * 0.5 - 180.0, size.y * 0.7, 360.0, 14.0)
	RenderingServer.canvas_item_clear(_bar)
	for part in [[r.grow(2.0), Color(0.56, 0.8, 0.36, 0.55)], [r, Color(0.01, 0.01, 0.02)],
			[Rect2(r.position + Vector2(2, 2), Vector2((r.size.x - 4.0) * clampf(k, 0.0, 1.0), r.size.y - 4.0)), Color(0.86, 0.16, 0.12)]]:
		var box := StyleBoxFlat.new()
		box.bg_color = part[1]
		box.set_corner_radius_all(int(part[0].size.y * 0.5))
		if part[0].size.x > 4.0:
			box.draw(_bar, part[0])
	if listen:
		DisplayServer.process_events()
	RenderingServer.force_draw()

static func finish() -> void:
	if _layer == null or not is_instance_valid(_layer):
		return
	step(1.0)
	_layer.get_viewport().disable_3d = false
	for it in _layer.get_meta("items"):
		RenderingServer.free_rid(it)
	_layer.queue_free()
	_layer = null

## Alt-tabbed away meanwhile: nobody was there yet to hear it and pause (main.gd)
static func lost_focus() -> bool:
	return _front and not DisplayServer.window_is_focused()
