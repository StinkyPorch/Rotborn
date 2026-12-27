extends RefCounted
## Loads and saves the small save files (meta.cfg, heroes.cfg, highscores.cfg) so a crash, a power
## cut or a full disk can't wipe them (2026-12-22). A save goes to a .tmp file first and then
## takes the real file's place; the one before it is kept as .bak. A file that can't be read is
## set aside as .broken and the .bak is used instead: before, a damaged file loaded as empty and
## the next run's save wrote over it.
## (By path, preload("res://safe_cfg.gd"): a new class_name needs the editor to register it)

## What happened to damaged files this time, for the title screen: [file name, true = the backup was good]
static var trouble: Array = []

static func load_file(path: String) -> ConfigFile:
	var cfg := _read(path)
	if cfg != null:
		return cfg
	if FileAccess.file_exists(path):
		DirAccess.copy_absolute(path, path + ".broken")
		push_warning("%s could not be read; using the backup" % path)
	var hurt := FileAccess.file_exists(path)
	cfg = _read(path + ".bak")
	if hurt and not trouble.any(func(t): return t[0] == path.get_file()):
		trouble.append([path.get_file(), cfg != null])
	if hurt and cfg != null:   # (whole again, so the next start does not say it twice)
		DirAccess.copy_absolute(path + ".bak", path)
	elif hurt:
		DirAccess.remove_absolute(path)   # (it is kept as .broken)
	return cfg if cfg != null else ConfigFile.new()

## The file's contents, or null if it's missing, damaged or empty (a power cut can leave 0 bytes)
static func _read(path: String) -> ConfigFile:
	var cfg := ConfigFile.new()
	if not FileAccess.file_exists(path) or cfg.load(path) != OK or cfg.get_sections().is_empty():
		return null
	return cfg

## A whole number out of it, 0 if something else stands there
static func whole(cfg: ConfigFile, section: String, key: String) -> int:
	var v = cfg.get_value(section, key, 0)
	return int(v) if v is int or v is float else 0

static func save_file(cfg: ConfigFile, path: String) -> int:
	var err := cfg.save(path + ".tmp")
	if err != OK:
		push_warning("%s could not be saved (error %d)" % [path, err])
		return err
	if _read(path) != null:   # (a broken file never replaces a good backup)
		DirAccess.copy_absolute(path, path + ".bak")
	return DirAccess.rename_absolute(path + ".tmp", path)
