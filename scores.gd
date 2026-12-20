class_name HighScores
## Saved high scores. Kept in user://highscores.cfg so they survive restarts and quitting.
## On Windows that is %APPDATA%\Godot\app_userdata\Rotborn\highscores.cfg.
##
## Ranking: highest round first, then most kills, then fastest time.
## Other scripts only need: HighScores.submit(run) after a death, HighScores.top() or HighScores.best().

const PATH := "user://highscores.cfg"
const KEEP := 10   # entries kept on the board

## Returns the saved board, best first. Each entry is a Dictionary:
## round, kills, level, time (seconds), look (theme title), date (YYYY-MM-DD).
static func top() -> Array:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		return []
	var list = cfg.get_value("scores", "list", [])
	if typeof(list) != TYPE_ARRAY:
		return []
	var out: Array = []
	for e in list:
		if typeof(e) == TYPE_DICTIONARY and e.has("round"):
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
	var err := cfg.save(PATH)
	if err != OK:
		push_warning("High scores could not be saved (error %d)" % err)
	return place

## Deletes the board.
static func clear() -> void:
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))

## One line for a board entry, like "Round 12   48 kills   Lv 9   6:31   Torchlit Crypt".
static func format(e: Dictionary) -> String:
	var t := int(e.get("time", 0))
	return "Round %d   %d kills   Lv %d   %d:%02d   %s" % [
		int(e.get("round", 0)), int(e.get("kills", 0)), int(e.get("level", 1)),
		floori(t / 60.0), t % 60, str(e.get("look", ""))]

static func _better(a: Dictionary, b: Dictionary) -> bool:
	if int(a["round"]) != int(b["round"]):
		return int(a["round"]) > int(b["round"])
	if int(a.get("kills", 0)) != int(b.get("kills", 0)):
		return int(a.get("kills", 0)) > int(b.get("kills", 0))
	return float(a.get("time", 0)) < float(b.get("time", 0))
