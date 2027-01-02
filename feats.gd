extends Node
## Feats (2027-01-01): about thirty things to do once, kept between runs in user://feats.cfg. Each pays spores once,
## and every few of them open a new card for the level-up list (spare_cards.gd), in co-op too. Every screen counts
## for its own player from what it sees itself, so a joined player earns theirs without the host's save. Only what a
## joined screen can't see (a thief killed, a curse survived) is told by the host (tell_all).
## main.gd makes one (main.feats). Loaded by path. The page on the title screen is feats_page.gd.

const SAFE_CFG := preload("res://safe_cfg.gd")
const CARDS := preload("res://spare_cards.gd")
const DEPTH := preload("res://depth.gd")
const UI := preload("res://mush_ui.gd")
const PATH := "user://feats.cfg"

## id (also its name on Steam one day: never change one) -> [name, what to do, what it counts, how many, spores].
## What it counts: SUM adds up over all runs, a set counts different things, anything else is the most in one run.
const LIST := {
	"ROUND_3": ["Fresh spores", "Reach round 3", "round", 3, 10],
	"BLESSED": ["Eye contact", "Buy a blessing from the Watcher", "bless", 1, 10],
	"CANNON": ["Human cannonball", "Ride a cannon flower", "cannon", 1, 10],
	"BOUNCE": ["Boing", "Bounce on 4 caps without touching the ground", "bounce", 4, 20],
	"BOOM_5": ["Big bang", "Catch 5 enemies in one boom shroom", "boom", 5, 20],
	"SNAP_15": ["Feeding time", "Lure 15 enemies to a snapjaw", "snap", 15, 20],
	"LING_10": ["Gotcha", "Catch 10 runaway sporelings", "ling", 10, 20],
	"DRAGON": ["Bone walker", "Stand on the dragon's back", "dragon", 1, 20],
	"TUNNEL_60": ["Mole", "Fight in the tunnels for a minute in one run", "tunnel", 60, 15],
	"KILL_500": ["Gardener", "Defeat 500 enemies", "kills", 500, 15],
	"KILL_5000": ["Weed killer", "Defeat 5000 enemies", "kills", 5000, 60],
	"ROUND_8": ["Settling in", "Reach round 8", "round", 8, 20],
	"ROUND_14": ["Deep roots", "Reach round 14", "round", 14, 40],
	"ROUND_20": ["Old growth", "Reach round 20", "round", 20, 80],
	"ROUND_30": ["Evergreen", "Reach round 30", "round", 30, 150],
	"LEVEL_25": ["Full bloom", "Reach level 25", "level", 25, 30],
	"RICH_300": ["Deep pockets", "Hold 300 coins at once", "coins", 300, 25],
	"SHOP_4": ["Good customer", "Buy 4 wares in one run", "wares", 4, 20],
	"CLEAN": ["Untouchable", "Clear a round from 5 on without a scratch", "clean", 1, 40],
	"FLOOD_3": ["High tide", "Outlast the rising rot 3 times", "flood", 3, 20],
	"FLOOD_DRY": ["Dry feet", "Outlast the rising rot without touching it", "dry", 1, 40],
	"THIEF_1": ["Stop, thief", "Kill a thief before it digs itself in", "thief", 1, 15],
	"THIEF_12": ["Long arm", "Kill 12 thieves", "thief", 12, 40],
	"CURSE_1": ["Dared it", "Survive a cursed round", "curse", 1, 15],
	"CURSE_4": ["Glutton", "Survive 4 cursed rounds in one run", "curse_run", 4, 50],
	"COMBO_1": ["Evolved", "Make a combo", "combo", 1, 15],
	"COMBO_5": ["Alchemist", "Make 5 different combos", "combo", 5, 50],
	"BOSS_1": ["Top of the food chain", "Defeat a boss", "boss", 1, 20],
	"BOSS_6": ["Trophy wall", "Defeat 6 different bosses", "boss", 6, 80],
	"KING": ["King slayer", "Defeat the Rot King", "king", 1, 100],
	"DEPTH_3": ["Rock bottom", "Defeat the Rot King at Depth 3 or deeper", "king_depth", 3, 200],
	"HERO_3": ["New faces", "Reach round 5 with 3 different heroes", "hero", 3, 20],
	"HERO_7": ["Whole crew", "Reach round 5 with all 7 heroes", "hero", 7, 60],
	"SAVE_1": ["On your feet", "Revive a friend", "saves", 1, 15],
	"SAVE_15": ["Field medic", "Revive friends 15 times", "saves", 15, 40],
	"TEAM_10": ["Better together", "Reach round 10 with a friend", "team_round", 10, 30],
}
const SUM := ["snap", "ling", "kills", "flood", "thief", "curse", "saves"]
const SETS := ["combo", "boss", "hero"]
const BOOM_R := 5.5

# ---------------- The save ----------------
static var _cfg: ConfigFile
static var _dirty := false
static func _c() -> ConfigFile:
	if _cfg == null:
		_cfg = SAFE_CFG.load_file(PATH)
	return _cfg

static func save() -> void:
	if _dirty:
		_dirty = false
		SAFE_CFG.save_file(_c(), PATH)

static func is_done(id: String) -> bool:
	return _c().get_value("done", id, false) is bool and _c().get_value("done", id, false)

static func done_count() -> int:
	return LIST.keys().filter(is_done).size()

static func _set_of(key: String) -> Array:
	var a = _c().get_value("sets", key, [])
	return a if a is Array else []

## How far along what it counts is
static func have(key: String) -> int:
	return _set_of(key).size() if key in SETS else maxi(0, SAFE_CFG.whole(_c(), "count", key))

static func part(id: String) -> float:
	return clampf(float(have(LIST[id][2])) / float(LIST[id][3]), 0.0, 1.0)

## The one you are closest to, for the end screen: [name, what to do, have, need, spores], [] when all are done
static func nearest() -> Array:
	var best := ""
	for id in LIST:
		if not is_done(id) and not (LIST[id][2] in ["saves", "team_round"] and not Net.online() and have(LIST[id][2]) == 0) \
				and (best == "" or part(id) > part(best) + 0.001):
			best = id
	return [] if best == "" else [LIST[best][0], LIST[best][1], mini(have(LIST[best][2]), LIST[best][3]), LIST[best][3], LIST[best][4]]

# ---- Depths: how many are open here, and the one picked ----
static func depth_open() -> int:
	return clampi(SAFE_CFG.whole(_c(), "depth", "open"), 0, DEPTH.MOST)
static func depth_pick() -> int:
	return clampi(SAFE_CFG.whole(_c(), "depth", "pick"), 0, depth_open())
static func pick_depth(n: int) -> void:
	_c().set_value("depth", "pick", clampi(n, 0, depth_open()))
	_dirty = true
	save()

# ---------------- Counting ----------------
var main: Node
var earned: Array = []        # ids, this run
var earned_spores := 0
var _queue: Array = []
var _pop: Control
var _pop_t := 0.0
var _showing := ""
var _run := {}                # key -> this run's own count, for the "most in one run" ones that add up
var _was := {}                # what we last saw of the hero and the map
var _settle := 3.0            # joined: seconds before counting (coming back to a run, your old numbers arrive first)
var _tick := 0.0
var _active := false
var _hurt0 := 0.0
var _clean_ok := false
var _tide := 0                # 0 none, 1 it is up
var _wet := false
var _boom := {}

## n more of something, over all runs
func add(key: String, n := 1) -> void:
	if n > 0:
		_c().set_value("count", key, have(key) + n)
		_dirty = true
		_check(key)

## So many at once (or so far this run): the best counts
func most(key: String, n: int) -> void:
	if n > have(key):
		_c().set_value("count", key, n)
		_dirty = true
		_check(key)

func one_of(key: String, what: String) -> void:
	var had := _set_of(key)
	if what != "" and not had.has(what) and had.size() < 40:
		_c().set_value("sets", key, had + [what])
		_dirty = true
		_check(key)

func _in_run(key: String, n: int) -> void:
	_run[key] = int(_run.get(key, 0)) + n
	most(key, _run[key])

func _check(key: String) -> void:
	for id in LIST:
		if LIST[id][2] == key and not is_done(id) and have(key) >= int(LIST[id][3]):
			_earn(id)

func _earn(id: String) -> void:
	_c().set_value("done", id, true)
	_dirty = true
	save()
	earned.append(id)
	earned_spores += int(LIST[id][4])
	_queue.append(id)
	Meta.add_spores(int(LIST[id][4]))
	# (a card it opens comes with the next run: lists don't change under you in the middle of one)

## Host: everybody in the run did this
func tell_all(key: String) -> void:
	if Net.is_host():
		Net.event_all("feat", ["did", key])
	did(key)

func did(key: String) -> void:
	match key:
		"thief":
			add("thief")
		"curse":
			add("curse")
			_in_run("curse_run", 1)

func on_net(a: Array) -> void:
	match a[0]:
		"did":
			did(str(a[1]))
		"cards":
			main.spare.set_on(a[1])
		"depth":
			DEPTH.now = clampi(int(a[1]), 0, DEPTH.MOST)

func catch_up(id: int) -> void:
	Net.event_to(id, "feat", ["depth", DEPTH.now])
	Net.event_to(id, "feat", ["cards", main.spare.on])

## main.gd, as a run starts (not on a joined screen: the host says)
func run_starts() -> void:
	DEPTH.now = depth_pick()
	if Net.is_host():
		Net.event_all("feat", ["depth", DEPTH.now])
	if DEPTH.now > 0:
		main._banner("DEPTH %d\n%s" % [DEPTH.now, ", ".join(DEPTH.LIST.slice(0, DEPTH.now))], 3.0)

## The Rot King fell, on every screen: the next depth is open
func king_fell() -> void:
	most("king", 1)
	if DEPTH.now > 0:
		most("king_depth", DEPTH.now)
	if DEPTH.now >= depth_open() and depth_open() < DEPTH.MOST:
		_c().set_value("depth", "open", DEPTH.now + 1)
		_dirty = true
		save()
		_queue.append("depth:%d" % (DEPTH.now + 1))

func _enter_tree() -> void:
	DEPTH.now = 0   # (static: a new run starts clean)

func _exit_tree() -> void:
	save()

func _physics_process(delta: float) -> void:
	if main == null or main.player == null or main.menus == null or main.menus.on_title or main.game_over or main.scenery.toys == null:
		return
	if Net.is_client() and _settle > 0.0:
		_settle -= delta
		_base(main.player)
		return
	_toys(main.player)
	_flood_watch(main.player)
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = 0.2
	_look_at(main.player)

func _base(p) -> void:
	_was["kills"] = p.kills
	_was["saves"] = p.saves
	_active = main.round_active
	_hurt0 = p.hurt_sum
	_clean_ok = false

func _look_at(p) -> void:
	if not _was.has("kills"):
		_was["kills"] = 0
		_was["saves"] = 0
	for k in ["kills", "saves"]:
		var now: int = p.get(k)
		if now > int(_was[k]):
			add(k, now - int(_was[k]))
		_was[k] = now
	most("round", main.round_num)
	most("level", p.level)
	most("coins", p.coins)
	if p.blessings > 0:
		most("bless", 1)
	var w := 0
	for id in p.trades:
		w += int(p.trades[id]) if main.WARES.WARES.has(id) and id != "w_hire" else 0
	most("wares", w)
	if main.round_num >= 5:
		one_of("hero", p.hero_id)
	if main.players.size() > 1:
		most("team_round", main.round_num)
	for evo in main.proto.state(p)["evolved"]:
		one_of("combo", evo)
	var at: Vector3 = p.global_position
	if not p.is_dead:
		var caves = main.scenery.ledge.caves if main.scenery.ledge != null else null
		if caves != null and caves.giant != null and caves.giant.spot(at) >= 0 and p.is_on_floor():
			most("dragon", 1)
		if at.y < -3.0 and main.round_active and main.scenery.tunnels != null and main.scenery.tunnels.underground(at):
			_run["below"] = float(_run.get("below", 0.0)) + 0.2
			if int(_run["below"]) % 5 == 0:
				most("tunnel", int(_run["below"]))
	if main.round_active and not _active:
		_hurt0 = p.hurt_sum
		_clean_ok = true
	elif _active and not main.round_active:
		_cleared(p)
	_active = main.round_active

func _cleared(p) -> void:
	if main.round_kind == "boss":
		one_of("boss", str(main.boss_title))
	if main.round_num >= 5 and _clean_ok and not p.is_dead and p.hurt_sum <= _hurt0 + 0.01:
		most("clean", 1)
	_clean_ok = false
	save()

# ---- The map's toys, each screen for its own hero (playthings.gd) ----
func _toys(p) -> void:
	var t = main.scenery.toys
	var id: int = p.get_instance_id()
	var at: Vector3 = p.global_position
	if t._fly.has(id):
		most("cannon", 1)
	var hops := int(t._combo.get(id, 0))
	if hops > 1:
		most("bounce", hops)
	for i in t.snaps.size():
		var s: Dictionary = t.snaps[i]
		var k := "snap%d" % i
		if float(s["rest"]) > float(_was.get(k, 0.0)) + 1.0 and at.distance_to(s["pos"]) < 14.0 and not p.is_dead:
			add("snap")
		_was[k] = s["rest"]
	for i in t.lings.size():
		var l: Dictionary = t.lings[i]
		var k := "ling%d" % i
		if _was.has(k) and not l["out"] and _was[k].distance_to(at) < 2.6 and not p.is_dead:
			add("ling")
		if l["out"] and is_finite(l["pos"].x):
			_was[k] = l["pos"]
		else:
			_was.erase(k)
	for i in t.booms.size():
		var b: Dictionary = t.booms[i]
		if b["fuse"] >= 0.0:
			if not _boom.has(i):
				_boom[i] = [0, at.distance_to(b["pos"]) < 13.0 and not p.is_dead]   # (yours if you were there to light it)
			var n := 0
			if b["fuse"] < 0.15 and _boom[i][1]:   # (the last moment before it goes: the host's are gone right after)
				for e in get_tree().get_nodes_in_group("enemies"):
					var d: Vector3 = e.global_position - b["pos"]
					n += int(not e.dead and absf(d.y) < 4.0 and Vector2(d.x, d.z).length() <= BOOM_R + e.hit_r)
				_boom[i][0] = n
		elif _boom.has(i):
			if _boom[i][1]:
				most("boom", _boom[i][0])
			_boom.erase(i)

func _flood_watch(p) -> void:
	var ev = main.round_ev
	if ev.cur == "flood":
		if ev.level > 0.3:
			if _tide == 0:
				_wet = p.is_dead
			_tide = 1
			_wet = _wet or p.is_dead or ev.level > p.global_position.y + 0.1
	elif _tide == 1:
		_tide = 0
		if not p.is_dead and main.round_num > 0:
			add("flood")
			if not _wet:
				most("dry", 1)

# ---------------- The pop ----------------
const SECS := 3.6
func _process(delta: float) -> void:
	if main == null or main.get("hud") == null or main.menus == null:
		return
	if _showing == "":
		if _queue.is_empty() or main.game_over or main.menus.on_title or main.entrance.active or main.menu.visible or not main.hud.visible or get_tree().paused:
			return
		_showing = _queue.pop_front()
		_pop_t = 0.0
		if _pop == null:
			_pop = Control.new()
			_pop.mouse_filter = Control.MOUSE_FILTER_IGNORE
			main.hud.root.add_child(_pop)
			main.hud.root.move_child(_pop, main.hud.menu.get_index())   # (under the cards)
			_pop.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
			_pop.offset_left = -330.0
			_pop.offset_right = -16.0
			_pop.offset_top = -84.0
			_pop.offset_bottom = -22.0
			_pop.draw.connect(_draw_pop)
		Sfx.play("ready", -9.0, 1.15)
	_pop_t += delta
	var up := clampf(minf(_pop_t / 0.25, (SECS - _pop_t) / 0.5), 0.0, 1.0)
	_pop.visible = not main.entrance.active
	_pop.modulate.a = up
	_pop.queue_redraw()
	if _pop_t >= SECS:
		_showing = ""
		_pop.visible = false

func _draw_pop() -> void:
	if _showing == "":
		return
	var deep := _showing.begins_with("depth:")
	var say: String = "Depth %s is open" % _showing.trim_prefix("depth:") if deep else LIST[_showing][0]
	var sub: String = "A harder run, for more spores" if deep else LIST[_showing][1]
	var c: Color = UI.PURPLE if deep else UI.GOLD
	var w := minf(314.0, maxf(UI.wide(say, 19) + (30.0 if deep else 92.0), UI.wide(sub, 12)) + 74.0)
	var r := Rect2(_pop.size.x - w, 0, w, 62)
	UI.box(_pop, r, Color(c, 0.8), 16, 2, 6, 0.9)
	UI.shroom(_pop, r.position + Vector2(32, 36), Vector2(19, 15.5), c.darkened(0.2), 16.0, 5, 0.0, 4)
	UI.text(_pop, say, r.position + Vector2(62, 21), 19, UI.CREAM, -1, 5)
	UI.text(_pop, sub, r.position + Vector2(62, 44), UI.fit(sub, 12, w - 74.0), UI.SOFT, -1, 3)
	if not deep:
		UI.spore(_pop, Vector2(r.end.x - 18, 21), 6.0)
		UI.text(_pop, "+%d" % LIST[_showing][4], Vector2(r.end.x - 30, 21), 15, UI.SPORE.lightened(0.3), 1, 4)
