extends Node
## Round warnings (2026-12-23): everything that makes a round different is announced together at
## its start, on one card: name, what to do about it, and a countdown. It only begins when its
## countdown ends. Then it stays listed under the minimap until the round is over; during the
## break the list says what is already known about the next round. (main.warn)
##
##   coming(id, {name, line, secs, col, good, start})   host: announce it now, start() when it begins
##   next(id, {name, line, col})                        host: "next round", during the break
##   is_coming(id)  is_live(id)  left(id)  done(id)
##
## The host keeps the list; joined screens get it whole whenever it changes ("rounds" event "warn")
## and count down by themselves.

const SECS := 7.0            # to react, unless said otherwise
const NEXT_SHOWN := 7.0      # how long the card shows during the break (the list stays)
const BAD := Color(1.0, 0.5, 0.35)
const GOOD := Color(0.6, 1.0, 0.6)
const CURSE := Color(0.82, 0.5, 1.0)

## What to do about each omen (main.gd OMENS)
const TIPS := {
	"Blood moon": "They are faster and hit harder. Stay back",
	"Frenzied rot": "They are much faster. Don't get surrounded",
	"Iron spores": "They hit much harder. Dodge first",
	"Spore bloom": "You are faster and hit harder. Go all in",
	"Hunter's wind": "You run much faster. Keep moving",
	"Leaden air": "You are slowed. Fight with your back free",
	"Withering": "You hit softer. Take the weak ones first",
	"Black fog": "You can barely see. Watch the minimap",
	"Bursting dead": "The dead explode. Step off the circles",
	"Blood bond": "You feel each other's wounds. Play safe",
	"Numb legs": "Stamina comes back slowly. Save it",
	"Quaking ground": "The ground breaks open. Never stand still",
	"Splitting rot": "The dead split in two. Keep some room",
	"Restless dead": "Some dead rise again. Watch the green rings",
	"Twin terrors": "Two mini bosses are coming. Get ready",
	"Champions": "All new ones are elites. One at a time",
	"Swarming season": "Swarm after swarm. Find a good spot",
	"Firing line": "Far more of them shoot. Use cover",
	"Stampede": "They all come at once. Keep a way out",
	"Marked": "They all hunt one of you. Run, or cover",
	"Brittle bones": "You take 35% more damage. Don't get hit",
	"Gravebound": "The dead rise again. Watch the green rings",
	"Eye of the rot": "Dark, and the ground breaks. Keep moving",
	"Hollow lungs": "Stamina and moves are slow to return",
	"Rotten harvest": "The dead explode and split. Keep away",
}

var main: Node
var items := {}       # id -> {name, line, secs, left, col, good, state: "next" | "coming" | "live"}
var _starts := {}     # id -> Callable (host)
var _changed := false
var _fresh := false   # something new was announced: sound and card
var _news := {"bad": false, "good": false, "curse": false}

func coming(id: String, o: Dictionary) -> void:
	if Net.is_client():
		return
	_put(id, o, "coming")
	if o.has("start"):
		_starts[id] = o["start"]

func next(id: String, o: Dictionary) -> void:
	if not Net.is_client():
		_put(id, o, "next")

func _put(id: String, o: Dictionary, state: String) -> void:
	var secs := maxf(0.1, float(o.get("secs", SECS)))
	var good: bool = o.get("good", false)
	items.erase(id)
	_starts.erase(id)
	items[id] = {"name": str(o.get("name", id)), "line": str(o.get("line", "")), "secs": secs, "left": secs,
		"col": o.get("col", GOOD if good else BAD), "good": good, "state": state}
	_changed = true
	_fresh = true
	if state == "coming":
		_news["good" if good else ("curse" if items[id]["col"] == CURSE else "bad")] = true

func is_coming(id: String) -> bool:
	return items.has(id) and items[id]["state"] == "coming"

func is_live(id: String) -> bool:
	return items.has(id) and items[id]["state"] == "live"

func left(id: String) -> float:
	return maxf(0.0, items[id]["left"]) if is_coming(id) else 0.0

func done(id: String) -> void:
	if not Net.is_client() and items.erase(id):
		_starts.erase(id)
		_changed = true

## main._start_round: what the break said about this round makes way for the real thing
func round_starts() -> void:
	_drop_all()

## main._round_clear: this round's are over; what we know about the next one
func round_over() -> void:
	if Net.is_client():
		return
	_drop_all()
	var n: int = main.round_num + 1
	if n % main.BOSS_EVERY == 0:
		next("kind", {"name": "Boss round", "line": "Spend your coins and get ready"})
	elif n % main.HOUND_EVERY == 0:
		next("kind", {"name": DungeonTheme.s("hounds"), "line": "Fast ones, and a mini boss leads them"})
	elif n % main.SWARM_EVERY == 0:
		next("kind", {"name": "Swarm round", "line": "Small, weak, and far too many"})
	for o in main.omens:
		next("omen:" + str(o), omen_item(o))

func _drop_all() -> void:
	if not Net.is_client() and not items.is_empty():
		items.clear()
		_starts.clear()
		_changed = true

func omen_item(n: String) -> Dictionary:
	var o: Dictionary = main.OMENS[n]
	return {"name": n, "line": TIPS.get(n, o["desc"]), "good": not o.get("bad", false),
		"col": CURSE if o.has("curse") else (BAD if o.get("bad", false) else GOOD)}

# ---------------- Every frame ----------------
var _tick := 0
func _process(delta: float) -> void:
	if main == null or main.player == null or main.hud == null:
		return
	if not Net.is_client():
		_host_tick(delta)
	else:
		for id in items:
			if items[id]["state"] == "coming":
				items[id]["left"] = maxf(0.0, items[id]["left"] - delta)
	var soon := 99   # 3, 2, 1 (each screen by itself)
	for id in items:
		if items[id]["state"] == "coming":
			soon = mini(soon, ceili(items[id]["left"]))
	if soon <= 3 and soon > 0 and soon != _tick:
		Sfx.play("pick", -9.0, 0.7)
	_tick = soon
	_tick_card(delta)
	_tick_list()

func _host_tick(delta: float) -> void:
	if main.game_over:
		return
	var began := false
	for id in items.keys():
		if not items.has(id) or items[id]["state"] != "coming":
			continue
		items[id]["left"] -= delta
		if items[id]["left"] > 0.0:
			continue
		items[id]["left"] = 0.0
		items[id]["state"] = "live"
		_changed = true
		began = true
		var f = _starts.get(id)
		_starts.erase(id)
		if f is Callable and f.is_valid():
			f.call()
	if main.round_active:
		for n in main.omens:   # (switched on by hand, from the testing panel: listed too)
			if not items.has("omen:" + str(n)):
				_put("omen:" + str(n), omen_item(n), "live")
				_fresh = false
	for id in items.keys():
		if str(id).begins_with("omen:") and not main.omens.has(str(id).trim_prefix("omen:")):
			done(id)
	if began:
		Sfx.play("boss_roar", -12.0, 1.25)
	if _changed:
		_changed = false
		if _fresh and (_news["bad"] or _news["good"] or _news["curse"]):   # one sound for the lot
			if _news["curse"]:
				Sfx.play("boss_roar", -3.0, 0.6)
			elif _news["bad"]:
				Sfx.play("howl", -5.0, 0.7)
			else:
				Sfx.play("powerup", -6.0, 0.7)
		_news = {"bad": false, "good": false, "curse": false}
		main.rounds._tell("warn", [items, _fresh, main.round_num])
		_num = main.round_num
		if _fresh:
			_open_card()
		_fresh = false

## Joined: the host's list
func on_net(list: Dictionary, fresh: bool, num: int) -> void:
	_num = num   # (the snapshot with the new number may come later)
	items = list
	if fresh:
		_open_card()

## Host: someone just came in
func catch_up(id: int) -> void:
	Net.event_to(id, "rounds", ["warn", [items, items.values().any(func(i): return i["state"] == "coming"), main.round_num]])

# ---------------- The card (top middle, where the round's banner is) ----------------
const CARD_TOP := 128.0
var _card: PanelContainer
var _head: Label
var _grid: GridContainer
var _rows := {}          # id -> [count label, bar]
var _card_ids: Array = []
var _num := 0            # the round it is about
var _hold := 0.0         # seconds it still stays
var _banner_at := -1.0   # where the HUD's banner box belongs (it moves below the card meanwhile)

func _label(text: String, size: int, col: Color, bold := false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	if bold:
		l.add_theme_font_override("font", main.hud.bold)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("outline_size", 5)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func _open_card() -> void:
	var active: Array = items.keys().filter(func(id): return items[id]["state"] == "coming")
	var brk := active.is_empty()
	_card_ids = active if not brk else items.keys().filter(func(id): return items[id]["state"] == "next")
	var cursed := "cursed" in _card_ids and _card_ids.size() > 1   # (then it is said in the title)
	if cursed:
		_card_ids.erase("cursed")
	if _card_ids.is_empty():
		return
	if _card == null:
		_card = PanelContainer.new()
		_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.02, 0.035, 0.025, 0.72)
		sb.border_color = Color(1.0, 0.75, 0.4, 0.45)
		sb.border_width_bottom = 2
		sb.set_corner_radius_all(6)
		sb.content_margin_left = 20
		sb.content_margin_right = 20
		sb.content_margin_top = 8
		sb.content_margin_bottom = 12
		_card.add_theme_stylebox_override("panel", sb)
		var v := VBoxContainer.new()
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_theme_constant_override("separation", 6)
		_card.add_child(v)
		_head = _label("", 20, Color(1.0, 0.93, 0.8), true)
		_head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(_head)
		_grid = GridContainer.new()
		_grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_grid.add_theme_constant_override("h_separation", 26)
		_grid.add_theme_constant_override("v_separation", 6)
		v.add_child(_grid)
		main.hud.root.add_child(_card)
		main.hud.root.move_child(_card, main.hud._banner_box.get_index())   # (under the upgrade cards)
		_card.anchor_left = 0.5
		_card.anchor_right = 0.5
		_card.grow_horizontal = Control.GROW_DIRECTION_BOTH
		_card.offset_top = CARD_TOP
	_head.text = "NEXT ROUND" if brk else "ROUND %d" % _num
	if cursed:
		_head.text += ": CURSED. Survive it for a relic"
	for c in _grid.get_children():
		_grid.remove_child(c)
		c.queue_free()
	_rows.clear()
	_grid.columns = 2 if _card_ids.size() > 3 else 1
	for id in _card_ids:
		var it: Dictionary = items[id]
		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", 14)
		row.custom_minimum_size.x = 315.0
		var text := VBoxContainer.new()
		text.mouse_filter = Control.MOUSE_FILTER_IGNORE
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text.add_theme_constant_override("separation", 0)
		text.add_child(_label(str(it["name"]).to_upper(), 17, it["col"], true))
		text.add_child(_label(it["line"], 13, Color(0.95, 0.93, 0.88)))
		var bar := ProgressBar.new()
		bar.show_percentage = false
		bar.custom_minimum_size.y = 4
		bar.max_value = 1.0
		bar.step = 0.0
		var fill := StyleBoxFlat.new()
		fill.bg_color = it["col"]
		var back := StyleBoxFlat.new()
		back.bg_color = Color(1, 1, 1, 0.12)
		bar.add_theme_stylebox_override("fill", fill)
		bar.add_theme_stylebox_override("background", back)
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.visible = not brk
		text.add_child(bar)
		row.add_child(text)
		var count := _label("", 25, Color(1, 1, 1), true)
		count.custom_minimum_size.x = 44
		count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		count.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		count.visible = not brk
		row.add_child(count)
		_grid.add_child(row)
		_rows[id] = [count, bar]
	_hold = NEXT_SHOWN if brk else 1.2
	_card.reset_size()
	if not _card.visible or _card.modulate.a < 0.05:
		_card.modulate.a = 0.0
	_card.show()
	if not brk and main.hud.center_label.text.begins_with("Round "):   # (its number is on the card)
		main.hud.show_banner("")
		main.banner_t = 0.0

func _tick_card(delta: float) -> void:
	if _card == null or not _card.visible:
		return
	var waiting := false
	for id in _rows:
		var it = items.get(id)
		var count: Label = _rows[id][0]
		var bar: ProgressBar = _rows[id][1]
		if it != null and it["state"] == "coming":
			waiting = true
			count.text = str(ceili(it["left"]))
			bar.value = it["left"] / it["secs"]
		elif count.text != "NOW":
			count.text = "NOW"
			count.add_theme_font_size_override("font_size", 16)
			bar.value = 0.0
	if not waiting:
		_hold -= delta
	var show: bool = waiting or _hold > 0.0
	_card.modulate.a = move_toward(_card.modulate.a, 1.0 if show else 0.0, delta * 5.0)
	var box: Control = main.hud._banner_box   # other banners go below it meanwhile
	if _banner_at < 0.0:
		_banner_at = box.offset_top
	var tall := box.offset_bottom - box.offset_top
	box.offset_top = CARD_TOP + _card.size.y + 6.0 if show else _banner_at
	box.offset_bottom = box.offset_top + tall
	if not show and _card.modulate.a <= 0.0:
		_card.hide()

# ---------------- The list under the minimap ----------------
var _list: VBoxContainer
var _list_sig := "-"
const LINE_MS := 12000   # what a round's rule means stays up this long, then only its name
var _live_at := {}
func _tick_list() -> void:
	if main.hud.minimap == null:
		return
	var now := Time.get_ticks_msec()
	var sig := ""
	for id in items:
		if items[id]["state"] == "coming":
			continue   # (it's on the card in the middle)
		if items[id]["state"] == "live" and not _live_at.has(id):
			_live_at[id] = now
		sig += "%s%s%s|" % [id, items[id]["state"], now - int(_live_at.get(id, 0)) < LINE_MS]
	for id in _live_at.keys():
		if not items.has(id) or items[id]["state"] != "live":
			_live_at.erase(id)
	sig += str(_card != null and _card.visible)
	if sig == _list_sig:
		return
	_list_sig = sig
	if _list == null:
		_list = VBoxContainer.new()
		_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_list.add_theme_constant_override("separation", 0)
		main.hud.root.add_child(_list)
		main.hud.root.move_child(_list, main.hud._banner_box.get_index())
		_list.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		_list.offset_left = -340.0
		_list.offset_right = -20.0
		_list.offset_top = main.hud.minimap.offset_bottom + 34.0
	_list.visible = _card == null or not _card.visible   # (the card says it all while it's up)
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	for id in items:
		var it: Dictionary = items[id]
		if it["state"] == "coming":
			continue
		var live: bool = it["state"] == "live"
		var tail := "" if live else "   next round"
		var more := int(main.omens.get(str(id).trim_prefix("omen:"), 1)) if live else 1
		if more > 1:
			tail = "   %d rounds" % more
		var col: Color = it["col"]
		_line(str(it["name"]).to_upper() + tail, 17, col if live else col.lerp(Color(0.75, 0.75, 0.72), 0.45))
		if live and now - int(_live_at.get(id, 0)) < LINE_MS:
			_line(it["line"], 13, Color(0.88, 0.88, 0.82))

func _line(text: String, size: int, col: Color) -> void:
	var l := _label(text, size, col)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_list.add_child(l)
