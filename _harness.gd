extends Node
func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS
	Engine.set_meta("skip_title", true)
	_run.call_deferred()
func _run():
	for i in 240:
		await get_tree().process_frame
		var main = get_tree().current_scene
		if main and "menus" in main and main.menus: main.menus.resume()
		get_tree().paused = false
	var main = get_tree().current_scene
	var cam := Camera3D.new()
	main.add_child(cam)
	cam.process_mode = Node.PROCESS_MODE_ALWAYS
	cam.current = true
	cam.global_position = Vector3(13, 9, -1)
	cam.look_at(Vector3(0, 8.5, -20), Vector3.UP)
	cam.fov = 60
	for i in 15: await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOT_OUT"))
	get_tree().quit()
