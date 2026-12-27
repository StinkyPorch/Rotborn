class_name HighScores
## Saved high scores. Kept in user://highscores.cfg so they survive restarts and quitting.
## On Windows that is %APPDATA%\Godot\app_userdata\Rotborn\highscores.cfg.
##
## Ranking: highest round first, then most kills, then fastest time.
## Other scripts only need: HighScores.submit(run) after a death, HighScores.top() or HighScores.best().

const PATH := "user://highscores.cfg"
const SAFE_CFG := preload("res://safe_cfg.gd")
const KEEP := 10   # entries kept on the board

## Returns the saved board, best first. Each entry is a Dictionary:
## round, kills, level, time (seconds), look (the map's name; older runs may name maps that are gone), date (YYYY-MM-DD).
static func top() -> Array:
	var list = SAFE_CFG.load_file(PATH).get_value("scores", "list", [])
	if typeof(list) != TYPE_ARRAY:
		return []
	var out: Array = []
	for e in list:
		if typeof(e) == TYPE_DICTIONARY and e.has("round") and ["round", "kills", "level", "time"].all(func(k): return e.get(k, 0) is int or e.get(k, 0) is float):
			out.append(e)
	out.sort_custom(_better)
	return out

## The best run so far, or an empty Dictionary when nothing is saved yet.
static func best() -> Dictionary:
	var list := top()
	return list[0] if not list.is_empty() else {}

## Adds a run to the board and saves it. Returns its place (0 = new best),
## or -1 if it did not make the board.
static func submit(run: Dictionary) -> int:
	var entry := run.duplicate()
	entry["date"] = Time.get_date_string_from_system()
	var list := top()
	list.append(entry)
	list.sort_custom(_better)
	var place := list.find(entry)
	list = list.slice(0, KEEP)
	if place >= KEEP:
		place = -1
	var cfg := ConfigFile.new()
	cfg.set_value("scores", "version", 1)
	cfg.set_value("scores", "list", list)
	SAFE_CFG.save_file(cfg, PATH)
	return place

## Deletes the board.
static func clear() -> void:
	for f in [PATH, PATH + ".bak"]:   # (the backup too, or it would come back)
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(f))

## One line for a board entry, like "Round 12   48 kills   Lv 9   6:31".
static func format(e: Dictionary) -> String:
	var t := int(e.get("time", 0))
	return "Round %d   %d kill%s   Lv %d   %d:%02d" % [
		int(e.get("round", 0)), int(e.get("kills", 0)), "" if int(e.get("kills", 0)) == 1 else "s", int(e.get("level", 1)),
		floori(t / 60.0), t % 60] + ("   King slain" if e.get("won", false) else "")

static func _better(a: Dictionary, b: Dictionary) -> bool:
	if int(a["round"]) != int(b["round"]):
		return int(a["round"]) > int(b["round"])
	if int(a.get("kills", 0)) != int(b.get("kills", 0)):
		return int(a.get("kills", 0)) > int(b.get("kills", 0))
	return float(a.get("time", 0)) < float(b.get("time", 0))
