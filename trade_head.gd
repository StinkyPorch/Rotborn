class_name TradeHead
extends HBoxContainer
## Top of the merchant's screen (2026-12-22): the keeper himself, waving, what he has to say,
## and your purse. Main keeps one for the run and refreshes it after every purchase.

var _quip: Label
var _purse: Label
var _view: SubViewport

func _init() -> void:
	alignment = BoxContainer.ALIGNMENT_CENTER
	add_theme_constant_override("separation", 22)
	var frame := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.085, 0.045, 0.95)
	sb.border_color = Color(1.0, 0.78, 0.35, 0.9)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	frame.add_theme_stylebox_override("panel", sb)
	add_child(frame)
	var box := SubViewportContainer.new()
	box.stretch = true
	box.custom_minimum_size = Vector2(190, 176)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(box)
	_view = SubViewport.new()
	_view.own_world_3d = true
	_view.transparent_bg = true
	_view.msaa_3d = Viewport.MSAA_4X
	_view.render_target_update_mode = SubViewport.UPDATE_WHEN_PARENT_VISIBLE
	box.add_child(_view)
	_build_view()
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 6)
	add_child(col)
	col.add_child(_text("TRAVELLING MERCHANT", 34, Color(1.0, 0.86, 0.5), true))
	_quip = _text("", 17, Color(0.86, 0.92, 0.8), true)
	_quip.custom_minimum_size = Vector2(520, 0)
	_quip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_quip)
	_purse = _text("", 24, Color(1.0, 0.82, 0.3), true)
	col.add_child(_purse)

func _text(t: String, size_px: int, c: Color, lettering := false) -> Label:
	var l := Label.new()
	if lettering:   # (the game's own font, like every other heading)
		l.add_theme_font_override("font", preload("res://mush_ui.gd").font())
	l.text = t
	l.add_theme_font_size_override("font_size", size_px)
	l.add_theme_color_override("font_color", c)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	l.add_theme_constant_override("outline_size", 7)
	return l

func _build_view() -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0, 0, 0, 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.6, 0.7, 0.62)
	env.ambient_light_energy = 0.55
	we.environment = env
	_view.add_child(we)
	for a: Array in [[Vector3(-32, 28, 0), 1.3, Color(1.0, 0.92, 0.78)], [Vector3(-15, -150, 0), 0.9, Color(0.5, 1.0, 0.75)]]:
		var l := DirectionalLight3D.new()
		l.rotation_degrees = a[0]
		l.light_energy = a[1]
		l.light_color = a[2]
		_view.add_child(l)
	var k := keeper()
	if k != null:
		k.process_mode = Node.PROCESS_MODE_ALWAYS   # (the game is paused behind the screen)
		k.rotation.y = 0.18
		_view.add_child(k)
	var cam := Camera3D.new()
	cam.position = Vector3(-0.08, 1.22, 3.1)
	cam.fov = 33.0
	_view.add_child(cam)

func refresh(coins: int, quip: String) -> void:
	_purse.text = "%d coins" % coins
	_quip.text = "\"%s\"" % quip

## The keeper: models/merchant/Keeper.glb, bobbing, and waving his right arm now and then.
static func keeper(waves := true) -> Node3D:
	var ps := load("res://models/merchant/Keeper.glb") as PackedScene
	if ps == null:
		return null
	var k: Node3D = ps.instantiate()
	k.ready.connect(func():
		var bob := k.create_tween().set_loops()
		bob.tween_property(k, "scale", Vector3(1.025, 0.97, 1.025), 0.6).set_trans(Tween.TRANS_SINE)
		bob.tween_property(k, "scale", Vector3.ONE, 0.6).set_trans(Tween.TRANS_SINE)
		var arm := k.find_child("arm_r*", true, false) as Node3D
		if arm == null:
			return
		arm.rotation.z = 0.35
		if not waves:   # (hireling.gd: his nephew throws with it)
			return
		var wave := arm.create_tween().set_loops()
		wave.tween_interval(2.0)
		for i in 3:
			wave.tween_property(arm, "rotation:z", 2.5, 0.24).set_trans(Tween.TRANS_SINE)
			wave.tween_property(arm, "rotation:z", 1.9, 0.24).set_trans(Tween.TRANS_SINE)
		wave.tween_property(arm, "rotation:z", 0.35, 0.4).set_trans(Tween.TRANS_SINE), CONNECT_ONE_SHOT)
	return k
