extends SceneTree
## Makes mesh_store.bin, the model shapes the map building needs (mesh_store.gd), by building a few maps.
## The release build runs it; the game works without the file too, its first start is only slower.
##   godot --headless --path . -s tools/mesh_store.gd
const MAPS := 6
var _maps := 0
var _frames := 0
var _store

func _initialize() -> void:
	_store = load("res://mesh_store.gd")
	_store.to = _store.SHIPPED
	Engine.set_meta("skip_title", true)
	change_scene_to_file("res://main.tscn")

func _process(_delta: float) -> bool:
	var s := current_scene
	if s == null or s.get("player") == null or s.player == null:
		_frames = 0
		return false
	_frames += 1
	if _frames < 90:   # (the file is being written meanwhile)
		return false
	_maps += 1
	_frames = 0
	print("map ", _maps, ": ", _store.asked, " shapes asked for so far")
	if _maps < MAPS:
		reload_current_scene()
		return false
	var f := FileAccess.open(_store.SHIPPED, FileAccess.READ)
	print("mesh_store.bin: ", 0 if f == null else f.get_length() / 1024, " KB, ", _store._file(_store.SHIPPED).size(), " shapes")
	quit(0 if f != null else 1)
	return false
