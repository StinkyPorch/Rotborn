extends RefCounted
## Loads and saves the small save files (meta.cfg, heroes.cfg, highscores.cfg) so a crash, a power
## cut or a full disk can't wipe them (2026-12-22). A save goes to a .tmp file first and then
## takes the real file's place; the one before it is kept as .bak. A file that can't be read is
## set aside as .broken and the .bak is used instead: before, a damaged file loaded as empty and
## the next run's save wrote over it.
## (By path, preload("res://safe_cfg.gd"): a new class_name needs the editor to register it)

static func load_file(path: String) -> ConfigFile:
	var cfg := _read(path)
	if cfg != null:
		return cfg
	if FileAccess.file_exists(path):
		DirAccess.copy_absolute(path, path + ".broken")
		push_warning("%s could not be read; using the backup" % path)
	cfg = _read(path + ".bak")
	return cfg if cfg != null else ConfigFile.new()

## The file's contents, or null if it's missing, damaged or empty (a power cut can leave 0 bytes)
static func _read(path: String) -> ConfigFile:
	var cfg := ConfigFile.new()
	if not FileAccess.file_exists(path) or cfg.load(path) != OK or cfg.get_sections().is_empty():
		return null
	return cfg

static func save_file(cfg: ConfigFile, path: String) -> int:
	var err := cfg.save(path + ".tmp")
	if err != OK:
		push_warning("%s could not be saved (error %d)" % [path, err])
		return err
	if _read(path) != null:   # (a broken file never replaces a good backup)
		DirAccess.copy_absolute(path, path + ".bak")
	return DirAccess.rename_absolute(path + ".tmp", path)
