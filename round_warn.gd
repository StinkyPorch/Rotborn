extends Node
## Round warnings (2026-12-23): everything that makes a round different is announced together at
## its start, on neon signs down the left (round_intro.gd): what it is, what it does, a countdown. It only begins when its
## countdown ends. Then it stays listed under the minimap until the round is over. When a round is
## cleared the next one's (main.gd _plan_round) come on the big intro, with its boss or mini boss,
## and stay in the list during the break. (main.warn)
##
##   coming(id, {name, line, secs, col, good, start})   host: announce it now, start() when it begins
##   next(id, {name, line, col})                        host: "next round", during the break
##   is_coming(id)  is_live(id)  left(id)  done(id)
##
## The host keeps the list; joined screens get it whole whenever it changes ("rounds" event "warn")
## and count down by themselves.

const SECS := 7.0            # to react, unless said otherwise
const INTRO := preload("res://round_intro.gd")
const BAD := Color(1.0, 0.5, 0.35)
const GOOD := Color(0.6, 1.0, 0.6)
const CURSE := Color(0.82, 0.5, 1.0)

## What each omen does (main.gd OMENS), in a few words: read at a glance
const TIPS := {
	"Blood moon": "They are faster and hit harder",
	"Frenzied rot": "They are much faster",
	"Iron spores": "They hit much harder",
	"Spore bloom": "You run faster and hit harder",
	"Hunter's wind": "You run much faster",
	"Leaden air": "You are slowed",
	"Withering": "You hit softer",
	"Black fog": "You can barely see",
	"Bursting dead": "The dead explode",
	"Blood bond": "You feel each other's wounds",
	"Numb legs": "Stamina comes back slowly",
	"Quaking ground": "The ground breaks. Keep moving",
	"Splitting rot": "The dead split in two",
	"Restless dead": "Some dead rise again",
	"Twin terrors": "Two mini bosses are coming",
	"Champions": "Every enemy is an elite",
	"Swarming season": "Swarm after swarm",
	"Firing line": "Far more of them shoot",
	"Stampede": "They all come at once",
	"Marked": "They all hunt one of you",
	"Brittle bones": "You take 35% more damage",
	"Gravebound": "The dead rise again",
	"Eye of the rot": "Dark, and the ground breaks",
	"Hollow lungs": "Stamina and moves return slowly",
	"Rotten harvest": "The dead explode and split",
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
	var kind: String = main._kind_of(n)
	if kind == "boss":
		next("kind", {"name": "Boss round", "line": "Spend your coins first"})
	elif kind == "hounds":
		next("kind", {"name": DungeonTheme.s("hounds"), "line": "Fast, and a mini boss leads them"})
	elif kind == "swarm":
		next("kind", {"name": "Swarm round", "line": "Weak, but far too many"})
	for o in main.omens.keys() + main.plan.get("omens", {}).keys():   # (still running, then new)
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
	_tick_signs()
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
		if str(id).begins_with("omen:") and items[id]["state"] != "next" and not main.omens.has(str(id).trim_prefix("omen:")):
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
			_open_signs()
		_fresh = false

## Joined: the host's list
func on_net(list: Dictionary, fresh: bool, num: int) -> void:
	_num = num   # (the snapshot with the new number may come later)
	items = list
	if fresh:
		_open_signs()

## Host: someone just came in
func catch_up(id: int) -> void:
	Net.event_to(id, "rounds", ["warn", [items, items.values().any(func(i): return i["state"] == "coming"), main.round_num]])

# ---------------- The intro and the signs (round_intro.gd) ----------------
var _intro: Control      # the round was cleared: what comes next
var _signs: Control      # the round begins, or something new in it: with countdowns
var _intro_num := 0      # the round the intro says was cleared
var _num := 0            # the round it is about

func _open(mode: String, title: String, sub: String) -> Control:
	var c = INTRO.new()
	c.mode = mode
	c.title = title
	c.sub = sub
	c.party = main.hud._party
	return c

func _show(c: Control) -> void:
	main.hud.root.add_child(c)
	main.hud.root.move_child(c, main.hud._banner_box.get_index())   # (under the upgrade cards)

static func _up(c) -> bool:
	return is_instance_valid(c) and not c.is_queued_for_deletion() and not c.leaving()

func _sign_of(id: String) -> Dictionary:
	var it: Dictionary = items[id]
	var col: Color = it["col"]
	var m := {"id": id, "name": _title_case(it["name"]), "line": str(it["line"]), "how": "good" if it["good"] else ("curse" if col.is_equal_approx(CURSE) else "bad")}
	if it["state"] == "coming":
		m["left"] = it["left"]
		m["secs"] = it["secs"]
	return m

static func _title_case(s: String) -> String:
	return " ".join(Array(s.to_lower().split(" ")).map(func(w): return w.left(1).to_upper() + w.substr(1)))

## main._round_clear, on the host: everyone sees the round's end and what comes next
func cleared(sub: String) -> void:
	if Net.is_client():
		return
	var signs: Array = items.keys().filter(func(id): return items[id]["state"] == "next").map(_sign_of)
	var foe: Dictionary = main.plan.get("foe", {})
	main.rounds._tell("cleared", [main.round_num, sub, signs, foe])
	show_cleared(main.round_num, sub, signs, foe)

func show_cleared(num: int, sub: String, signs: Array, foe: Dictionary) -> void:
	if main.hud == null or main.player == null:
		return
	for old in [_intro, _signs]:
		if is_instance_valid(old):
			old.queue_free()
	_intro_num = num
	_intro = _open("clear", "ROUND %d" % num, sub)
	_intro.mods = signs.duplicate(true)
	_intro.foe = foe.duplicate()
	_intro.hold = func(): return main.menu != null and main.menu.visible
	_show(_intro)

## main._start_round: the number on a small cap (a boss makes its own entrance)
func begins(num: int) -> void:
	if Net.is_host():
		main.rounds._tell("begins", [num])
	show_begins(num)

func show_begins(num: int) -> void:
	if main.hud == null or main.player == null:
		return
	if _up(_intro):
		_intro.leave()
	if _up(_signs):   # (the signs came first)
		if _signs.t < 1.0:
			_signs.title = "ROUND %d" % num
			_signs.cap = true
		return
	_signs = _open("start", "ROUND %d" % num, "BEGINS")
	_signs.secs = INTRO.CAP_SECS
	_show(_signs)

## Something is coming: its sign, with the countdown
func _open_signs() -> void:
	var active: Array = items.keys().filter(func(id): return items[id]["state"] == "coming")
	if active.is_empty() or main.hud == null:
		return
	if _up(_intro):
		_intro.leave()
	if not _up(_signs):
		_signs = _open("start", "ROUND %d" % _num, "BEGINS")
		_signs.cap = false
		_signs.secs = 1.0
		_show(_signs)
	var there: Array = _signs.mods.map(func(m): return m["id"])
	for id in active:
		if not id in there:
			_signs.add(_sign_of(id))

func _tick_signs() -> void:
	if main.round_active and main.round_num > _intro_num and _up(_intro):   # (joined, the message is here before the round is over)
		_intro.leave()
	if not is_instance_valid(_signs):
		return
	var party: Control = main.hud._party   # (they stay in view: it's a fight)
	_signs.top = party.position.y + party.size.y + 12.0 if main.players.size() > 1 else 0.0
	var waiting := false
	for m in _signs.mods:
		var it = items.get(m["id"])
		m["left"] = it["left"] if it != null and it["state"] == "coming" else 0.0
		waiting = waiting or m["left"] > 0.0
	if waiting:
		_signs.secs = maxf(_signs.secs, _signs.t + 1.4)

# ---------------- The list under the minimap ----------------
var _list: VBoxContainer
var _list_sig := "-"
const LINE_MS := 12000   # what a round's rule means stays up this long, then only its name
var _live_at := {}
func _tick_list() -> void:
	if main.hud.minimap == null:
		return
	var now := Time.get_ticks_msec()
	var stay := LINE_MS if items.size() < 3 else LINE_MS / 3   # (many at once: down to their names sooner)
	var sig := ""
	for id in items:
		if items[id]["state"] == "coming":
			continue   # (it has a sign)
		if items[id]["state"] == "live" and not _live_at.has(id):
			_live_at[id] = now
		sig += "%s%s%s|" % [id, items[id]["state"], now - int(_live_at.get(id, 0)) < stay]
	for id in _live_at.keys():
		if not items.has(id) or items[id]["state"] != "live":
			_live_at.erase(id)
	var hidden: bool = _up(_intro) or (_up(_signs) and not _signs.mods.is_empty())   # (they say it all)
	sig += str(hidden)
	if sig == _list_sig:
		return
	_list_sig = sig
	if _list == null:
		_list = VBoxContainer.new()
		_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_list.add_theme_constant_override("separation", 5)
		main.hud.root.add_child(_list)
		main.hud.root.move_child(_list, main.hud._banner_box.get_index())
		_list.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		_list.offset_left = -340.0
		_list.offset_right = -20.0
		_list.offset_top = main.hud.minimap.offset_bottom + 34.0
	_list.visible = not hidden
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	var first := true
	for id in items:
		var it: Dictionary = items[id]
		if it["state"] == "coming":
			continue
		var live: bool = it["state"] == "live"
		if not live and first:
			var head := _label("NEXT ROUND", 13, INTRO.CYAN)
			head.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			_list.add_child(head)
			first = false
		var m := _sign_of(id)
		var more := int(main.omens.get(str(id).trim_prefix("omen:"), 1)) if live else 1
		_row(m, "%d rounds" % more if more > 1 else "", live and now - int(_live_at.get(id, 0)) < stay)

func _label(text: String, size: int, col: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_font_override("font", INTRO.font())
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("outline_size", 4)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

## A small neon sign: what it is, and its badge at the right
func _row(m: Dictionary, tail: String, long: bool) -> void:
	var L: Dictionary = INTRO.LOOK[m["how"]]
	var pc := PanelContainer.new()
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pc.size_flags_horizontal = Control.SIZE_SHRINK_END
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(INTRO.PANEL, 0.82)
	sb.border_color = Color(L["col"], 0.9)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 11
	sb.content_margin_right = 7
	sb.content_margin_top = 3
	sb.content_margin_bottom = 4
	pc.add_theme_stylebox_override("panel", sb)
	var h := HBoxContainer.new()
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_theme_constant_override("separation", 8)
	pc.add_child(h)
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", -1)
	h.add_child(v)
	for l in [_label(m["name"], 16, L["ink"])] + ([_label(m["line"], 13, INTRO.SOFT)] if long else []) + ([_label(tail, 12, INTRO.CYAN)] if tail != "" else []):
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		v.add_child(l)
	var b := Control.new()
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.custom_minimum_size = Vector2(20, 20)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.draw.connect(func(): INTRO.badge(b, Vector2(10, 10), 9.0, m["how"]))
	h.add_child(b)
	_list.add_child(pc)
