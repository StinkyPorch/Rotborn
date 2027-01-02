extends Node
## The game was renamed from "Dungeon Panic 3D" (briefly "Rotlight") to "Rotborn", which moves Godot's save folder
## (user://). On first start under the new name, copy the old saves over so scores, settings,
## hero unlocks and upgrades carry on. Runs before anything else reads them (first autoload).

const OLD_NAMES := ["Rotlight", "Dungeon Panic 3D"]   # newest first
const FILES := ["settings.cfg", "highscores.cfg", "heroes.cfg", "meta.cfg"]

func _init() -> void:
	load("res://early.gd").begin()
	var new_dir := OS.get_user_data_dir()
	if new_dir.get_file() in OLD_NAMES:
		return
	for old in OLD_NAMES:
		_copy_from(new_dir.get_base_dir().path_join(old), new_dir)

func _ready() -> void:   # (2026-12-27: the files a run needs are read while the game itself is still starting)
	load("res://warmup.gd").begin()

func _copy_from(old_dir: String, new_dir: String) -> void:
	if not DirAccess.dir_exists_absolute(old_dir):
		return
	for f in FILES:
		var src := old_dir.path_join(f)
		var dst := new_dir.path_join(f)
		if FileAccess.file_exists(src) and not FileAccess.file_exists(dst):
			DirAccess.make_dir_recursive_absolute(new_dir)
			DirAccess.copy_absolute(src, dst)
