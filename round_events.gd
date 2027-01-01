extends Node
## Rounds that send the team up or down (2026-12-23). The first is round FIRST, then one every three to five
## rounds, in turn, always in an ordinary round (event_of). The round before says so when it's cleared.
##
##   flood  "Rising rot": molten rot fills the tunnels, then climbs over the ground floor, holds, and drains.
##          Touching it burns and throws you back up, so you can always hop to safety. The puff caps
##          (map_finds.gd) float on it with coins. Only what flies comes in these rounds (2027-01-01), and when
##          it has risen the Dusk Moth comes down as well.
##
## (The rockfall rounds are gone since 2027-01-01: the tunnels have their own danger now, deep.gd.)
##
## Each starts with a warning: what comes, where to go, a countdown (no signs or lights over the ways out, 2026-12-26), and no
## enemies until it's nearly over. The card and its countdown are round_warn.gd's. No new omens in these rounds, so the two never talk at once.
## The host runs it and says when each part begins; joined screens follow with their own clock. A hero is
## thrown about on the screen that moves it, and the host takes the health.
## Everything runs on game time, so it stops while the game is paused.

const Looks := preload("res://ring_looks.gd")
const NavGrid := preload("res://nav_grid.gd")
const TunnelNet := preload("res://tunnels.gd")
const IDS := ["flood"]
const FIRST := 7
const GAP := 6                # rounds from one to the next, or the first ordinary round after that
const DRY := -20.0
const COL := {"flood": Color(1.0, 0.5, 0.1)}
# What the warning card says (round_warn.gd): in the round itself, and in the break before it
const CARD := {"flood": ["Rising rot", "The floor floods. Get up high", "The floor floods. Find a way up"]}

var main
var cur := ""                 # event running now
var t := 0.0                  # seconds into its phase
var phase := 0
var level := DRY              # height of the rot
var stat := {"hero_dmg": 0.0, "burns": 0, "washed": 0, "flushed": 0, "melted": 0, "downs": 0}   # (for test runs)
var _from := DRY
var _was_active := false
var _forced := 0              # dev_tools.gd F7: which one comes next
var _line: Label
var _plate_of := ""            # the event its plate is coloured for
var _cool := {}
var _wet := {}
var _tick := 0.0
var _tell_t := 0.0

func _ready() -> void:
	process_priority = 110   # after prototypes.gd has set the light
	var cl := CanvasLayer.new()
	cl.layer = 3
	add_child(cl)
	_line = Label.new()
	_line.add_theme_font_override("font", preload("res://mush_ui.gd").font())
	_line.add_theme_font_size_override("font_size", 19)
	_line.add_theme_color_override("font_color", preload("res://mush_ui.gd").CREAM)
	_line.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_line.add_theme_constant_override("outline_size", 5)
	_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_line.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_line.offset_left = 0
	_line.offset_right = 0
	_line.grow_horizontal = Control.GROW_DIRECTION_BOTH   # (the plate is as wide as the words)
	_line.offset_top = 92
	_line.offset_bottom = 92
	cl.add_child(_line)

# ---------------- When ----------------
static var _plan := {}
## The event of round n, "" for none
func event_of(n: int) -> String:
	if _plan.is_empty():
		var r := FIRST
		var i := 0
		while r < 400:
			while main.big_no(r) > 0 or r % main.SWARM_EVERY == 0:
				r += 1
			_plan[r] = IDS[i % IDS.size()]
			i += 1
			r += GAP
	return _plan.get(n, "")

## This round is one of these: no swarms, stray mini bosses, thieves or new omens on top
func special() -> bool:
	return main.round_kind == "normal" and event_of(main.round_num) != ""

## A round was cleared: is the next one of these?
func news() -> void:
	var id := event_of(main.round_num + 1)
	if id != "" and not Net.is_client():
		main.warn.next(id, {"name": CARD[id][0], "line": CARD[id][2], "col": COL[id]})

## On the card with its countdown; the harm begins when that ends
func _announce(id: String, secs: float) -> void:
	main.warn.coming(id, {"name": CARD[id][0], "line": CARD[id][1], "col": COL[id], "secs": secs, "start": _begin})

func _begin() -> void:
	if cur == "flood" and phase == 0:
		_flood_phase(1)

## Can this omen run on top of these? (no quakes, no darkness)
func goes_with(omen: String) -> bool:
	var rule := str(main.OMENS[omen].get("run", ""))
	return not ("quake" in rule or "dark" in rule)

## No new enemies yet: time to get away first
func grace() -> bool:
	return cur == "flood" and phase < 2

## The round isn't over until the event is: a strong team would clear it before anything happened
func busy() -> bool:
	return cur == "flood" and phase < FLOOD.size() - 1

func _process(delta: float) -> void:
	if main == null or main.player == null or main.scenery == null:
		return
	_looks()
	if Net.is_client():
		return
	var active: bool = main.round_active and not main.game_over
	if active and not _was_active and special():
		start(event_of(main.round_num))
	elif cur != "" and not active and _was_active:
		if cur == "flood" and phase < FLOOD.size() - 1 and not main.game_over:
			_flood_phase(FLOOD.size() - 1)   # it drains
	_was_active = active
	if active and busy() and not grace():
		_feed(delta)

const FEED := 4               # keep at least this many about until the event is over...
const FEED_EVERY := 5.0       # ...topping up this often (these pay nothing)
var _feed_t := 0.0
func _feed(delta: float) -> void:
	_feed_t -= delta
	if _feed_t > 0.0 or main.to_spawn > 0:
		return
	_feed_t = FEED_EVERY
	for k in FEED + main.players.size() - 1 - get_tree().get_node_count_in_group("enemies"):
		var e = main._spawn_enemy(main._pick_normal_kind())
		if e != null:
			e.pays = false

func start(id: String) -> void:
	stop()
	var calm: Dictionary = main.omens.duplicate()   # no quakes or fog on top of these
	for n in main.omens:
		if not goes_with(n):
			calm.erase(n)
	if calm.size() < main.omens.size():
		main.set_omens(calm)
	cur = id
	_cool.clear()
	_wet.clear()
	_caught.clear()
	_from = -9.1
	level = -9.1
	_flood_phase(0)
	for p in main.players:
		p.add_trauma(0.5)

func stop() -> void:
	if cur == "":
		return
	var was := cur
	main.warn.done(was)
	cur = ""
	level = DRY
	phase = 0
	t = 0.0
	_line.text = ""
	if was == "flood":
		for e in get_tree().get_nodes_in_group("enemies"):
			e.sunk = false
		var flat := PackedFloat32Array()
		flat.resize(main.scenery.finds.puffs.size())
		main.scenery.finds.set_sinks(flat)
		main.scenery.finds.pads_down()
		main.scenery.finds.float_to(DRY, 10.0)   # (any still up are gone)
		if not Net.is_client():
			for k in get_tree().get_nodes_in_group("pickups"):   # they fall to the floor again
				k._floor_y = NAN
				k._landed = false
	_tell_state()

## F7 in a testing build: the next one, now
func cycle() -> void:
	if not main.round_active:
		main.dev_force_kind = "normal"
		main.intermission = 0.0
		main._start_round()
		_was_active = true
	start(IDS[_forced % IDS.size()])
	_forced += 1

func _physics_process(delta: float) -> void:
	if cur == "" or main == null or main.player == null or main.game_over:
		return
	t += delta
	_flood(delta)
	if Net.is_host():
		_tell_t -= delta
		if _tell_t <= 0.0:
			_tell_t = 0.25
			if cur == "flood" and level > -0.5:
				Net.event_all("event", ["sinks", [main.scenery.finds.sinks()]], false)

# ---------------- Online ----------------
func _tell_state() -> void:
	if Net.is_host():
		Net.event_all("event", ["state", [cur, phase, t, level, _from]])

## Host: a player who has just come in
func catch_up(id: int) -> void:
	if cur != "":
		Net.event_to(id, "event", ["state", [cur, phase, t, level, _from]])
		if cur == "flood" and phase > 0 and phase < FLOOD.size() - 1:
			Net.event_to(id, "event", ["pads", [main.scenery.finds.pad_spots()]])

## Where someone who joins now should stand (at: where they'd have been put)
func arrive(at: Vector3) -> Vector3:
	if cur == "flood" and level > -2.0:
		return nearest_dry(at)
	return at

func on_net(what: String, a: Array) -> void:
	match what:
		"state":
			if a[0] == "":
				stop()
				return
			cur = a[0]
			phase = a[1]
			t = a[2]
			level = a[3]
			_from = a[4]
		"pads":
			main.scenery.finds.pads_up(a[0])
		"sinks":
			main.scenery.finds.set_sinks(a[0])
		"throw":
			Ledge.throw(main.player, a[0])
		"breath":
			main.player.stamina = Player.STAMINA_MAX

## Host: a joined player's screen says the rot got its hero (it has thrown them up already)
func from_peer(p) -> void:
	if cur != "flood" or p.is_dead or p.global_position.y > level + 3.0:
		return
	var id: int = p.get_instance_id()
	if float(_cool.get(id, 0.0)) > 0.15:
		return
	_scald(p)

# ================================ Rising rot ================================
# [name, seconds, height it ends at, banner, line]
const FLOOD := [
	["warn", 3.5, -8.9, "", ""],
	["tunnels", 2.0, -0.7, "", "Rot rising  %d"],
	["edge", 2.0, 0.22, "", "Climb!  %d"],
	["low", 4.0, 1.7, "", "Get high  %d"],
	["high", 5.0, 4.2, "Caps sink under you", "Get high  %d"],
	["hold", 28.0, 4.2, "", "Drains in  %d"],
	["drain", 8.0, -9.1, "The rot drains away", ""],
]
const HOLD_LEAST := 8.0       # it stays up this long at least (time for the coins)...
## ...and then drains as soon as nothing is left but what the event itself keeps sending
func _all_paid() -> bool:
	return main.to_spawn <= 0 and main._mini_due == 0 and not main.rounds.busy() \
		and not get_tree().get_nodes_in_group("enemies").any(func(e): return not e.dead and e.pays)
const BURN := 0.08            # share of full health each time you touch it
const BURN_EDGE := 0.02       # ...a wade through the shallow start, every half second
const FLUSH := 0.15           # ...caught in the tunnels: it blows you out of the nearest hole
const FLUSH_AFTER := 2.5
const HOP := 12.5             # it throws you up this fast
const HOP_BELOW := 7.0        # (low roof down there)
const TOUCH_EVERY := 0.55
const SOAK := 1.2             # what climbs out of it hits this much harder
const MELTS := ["spitter", "sniper", "mortar", "spinner", "shaman", "bloater", "burrower"]
const TREASURE_COINS := 1     # on each puff cap (each hero)
var _caught := {}             # hero -> seconds in it down in the tunnels

func altar_drowned() -> bool:
	return level > 0.2

func _flood_phase(i: int) -> void:
	phase = i
	t = 0.0
	_from = level
	_tell_state()
	if i == 0:
		_announce("flood", FLOOD[0][1])
	if FLOOD[i][3] != "":
		main._banner(FLOOD[i][3], 4.0)
	if i in [2, 3, 4]:
		Sfx.play("flood", -3.0)
		for p in main.players:
			p.add_trauma(0.35)
	if i == 1 and not Net.is_client():   # stepping stones, somewhere new each time (map_finds.gd)
		var at: PackedVector3Array = main.scenery.finds.scatter(FLOOD[4][2])
		main.scenery.finds.pads_up(at)
		if Net.is_host():
			Net.event_all("event", ["pads", [at]])
	if FLOOD[i][0] == "high":
		_treasure()
		if not Net.is_client() and main.round_num >= GUEST_FROM:   # she bombs the caps you stand on
			main.guest = "moth"
			main._spawn_mini(1)
			main.guest = ""

## Something to dare the rot for
func _treasure() -> void:
	var tops: Array = main.scenery.finds.puff_tops()
	if tops.is_empty():
		return
	for at: Vector3 in tops:
		for k in TREASURE_COINS * main.players.size():
			main._spawn_pickup("coin", at + Vector3(randf_range(-1, 1), 0.8, randf_range(-1, 1)))

func _flood(delta: float) -> void:
	if phase == FLOOD.size() - 1 and level < 0.9:
		main.scenery.finds.pads_down()
	var ph: Array = FLOOD[phase]
	level = lerpf(_from, ph[2], clampf(t / float(ph[1]), 0.0, 1.0))
	_line.text = "" if ph[4] == "" else str(ph[4]) % ceili(maxf(0.0, ph[1] - t))
	if ph[0] == "hold" and t >= HOLD_LEAST and t < ph[1] and not Net.is_client() and _all_paid():
		_flood_phase(phase + 1)   # (the round's own enemies are dead: no standing about for the rest of it)
		return
	if t >= ph[1] + (1.0 if phase == 0 else 0.0) and not Net.is_client():   # (the first ends with the card)
		if phase == FLOOD.size() - 1:
			stop()
			return
		_flood_phase(phase + 1)
	main.scenery.finds.float_to(level, delta)
	for p in main.players:
		_touch(p, delta)
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = 0.1
	for e in get_tree().get_nodes_in_group("enemies"):
		if not e.dead and not e.flyer():
			e.sunk = level - e.global_position.y > 1.5 and e.rank < 2 and not e.is_boss()
			if not Net.is_client():
				_soak(e)
	if Net.is_client():
		return
	for k in get_tree().get_nodes_in_group("pickups"):   # drops float
		if not k.attracted and k.global_position.y < level + 0.5 and not is_nan(k._floor_y):
			k._floor_y = level + 0.5
			k._landed = true

## The rot and one hero. Every screen throws the hero it moves; the host takes the health of all.
func _touch(p, delta: float) -> void:
	var id: int = p.get_instance_id()
	var at: Vector3 = p.global_position
	var deep: float = level - at.y
	var host: bool = not Net.is_client()
	if p.is_dead:   # a body doesn't go under: it's carried to a dry place where a friend can stand
		if host and deep > -0.3 and level > -8.0:
			p.place_at(nearest_dry(at))
			stat["washed"] += 1
			main._banner("The rot carries %s to dry ground." % p.display_name(), 2.5)
		return
	_cool[id] = float(_cool.get(id, 0.0)) - delta
	var below: bool = at.y < -0.8
	if deep < 0.12 and (not below or _cool[id] < -0.7):   # (between two hops down there still counts)
		_caught[id] = maxf(0.0, float(_caught.get(id, 0.0)) - delta)
		return
	if below or p.net_puppet:
		_caught[id] = float(_caught.get(id, 0.0)) + delta
	if below and host and _caught[id] > FLUSH_AFTER:
		_caught[id] = 0.0
		var r := _nearest_ramp(at)
		_hurt(p, p.max_hp * FLUSH)
		p.place_at(r["top"] + Vector3(0, 1.0, 0))
		Ledge.throw(p, 14.0)
		stat["flushed"] += 1
		Fx.burst(main, r["top"] + Vector3(0, 1, 0), Color(1.0, 0.5, 0.1), 30, 10.0, 0.2)
		return
	if deep < 0.12 or main.scenery.ledge.over_spring(at, level):   # (a spring throws you out unharmed)
		return
	if deep < 0.45 and phase < 3:   # shallow: it only stings
		if not p.net_puppet:
			p.frost(0.2)
		if host and _cool[id] <= 0.0:
			_cool[id] = 0.5
			_hurt(p, p.max_hp * BURN_EDGE)
		return
	if p.net_puppet:   # (their own screen says when; this is for one that has gone quiet)
		if host and not below and _caught[id] > 1.5:
			_caught[id] = 0.0
			_scald(p)
			Ledge.throw(p, HOP)
		return
	if _cool[id] > 0.0:
		if p.velocity.y < 0.0 and _cool[id] < 0.35:   # still going down: up again without another burn
			p.moves._up = HOP * 0.8
		return
	Ledge.throw(p, HOP_BELOW if below else HOP)
	p._sfx("hit", 0.0, 0.5)
	if host:
		_scald(p)
	else:
		_cool[id] = TOUCH_EVERY
		Net.request("rot")

func _scald(p) -> void:
	_cool[p.get_instance_id()] = TOUCH_EVERY
	stat["burns"] += 1
	Fx.burst(main, Vector3(p.global_position.x, level + 0.2, p.global_position.z), Color(1.0, 0.45, 0.08), 22, 8.0, 0.16)
	_hurt(p, p.max_hp * BURN)

func _hurt(p, amount: float) -> void:
	var before: float = p.hp
	p.hurt(amount, null, "the rising rot")
	stat["hero_dmg"] += before - p.hp
	if p.is_dead:
		stat["downs"] += 1

func _soak(e) -> void:
	var id: int = e.get_instance_id()
	var deep: float = level - e.global_position.y
	if deep > 0.3:
		if e.kind in MELTS and e.rank < 2:
			_wet[id] = float(_wet.get(id, 0.0)) + 0.1
			if _wet[id] > 2.0:
				stat["melted"] += 1
				e.sunk = false
				if e.burrowed:   # (nothing can hurt it down there: it comes up to die)
					e.set_burrowed(false)
				e.take_damage(e.hp + e.shield + 1.0)
				Fx.burst(main, e.global_position + Vector3(0, deep, 0), Color(1.0, 0.45, 0.1), 16, 6.0, 0.15)
			return
		if not _wet.has(id):
			_wet[id] = 1.0
		if e.kind != "hound":   # (crawlers swim)
			e.chill(0.2)
		if randf() < 0.12:   # a bubble over where it walks
			Fx.burst(main, Vector3(e.global_position.x, level + 0.1, e.global_position.z), Color(1.0, 0.75, 0.25), 5, 3.0, 0.14)
	elif _wet.get(id, 0.0) == 1.0:   # out of it, dripping
		_wet[id] = 2.0
		if not e.has_meta("soaked"):
			e.set_meta("soaked", true)
			e.power *= SOAK
		Fx.burst(main, e.global_position + Vector3(0, 1, 0), Color(1.0, 0.5, 0.1), 16, 5.0, 0.14)

## Only what flies comes in these rounds: moths mostly, and some of those that shoot from up there
const AIR_POWER := 0.72
const GUEST_FROM := 13          # (the first flood is enough by itself)
const AIR := {"bug": 0.58, "spitfly": 0.22, "ray": 0.2}
const AIR_MOST := {"spitfly": 6, "ray": 4}   # (at once, and one more for each friend)
func swap_kind(kind: String, rank: int) -> String:
	if rank > 0 or cur != "flood" and not special():
		return kind
	var r := randf()
	for k: String in AIR:
		r -= AIR[k]
		if r < 0.0:
			if AIR_MOST.has(k) and get_tree().get_nodes_in_group("enemies").filter(func(e): return e.kind == k).size() >= AIR_MOST[k] + main.players.size() - 1:
				break
			return k
	return "bug"

func _nearest_ramp(at: Vector3) -> Dictionary:
	var best: Dictionary = TunnelNet.current.ramps[0]
	for r in TunnelNet.current.ramps:
		if at.distance_to(r["top"]) < at.distance_to(best["top"]):
			best = r
	return best

## The dry place for someone at `at`: by the nearest hero who is dry already, else the nearest one
func nearest_dry(at: Vector3) -> Vector3:
	var by := at
	var bd := INF
	for p in Player.living(get_tree()):
		if p.global_position.y > 4.8 and p.global_position.distance_to(at) < bd:
			bd = p.global_position.distance_to(at)
			by = p.global_position
	var best := Vector3.INF
	for s: Vector3 in main.scenery.ledge.safe_spots:
		if Vector2(by.x - s.x, by.z - s.z).length() < Vector2(by.x - best.x, by.z - best.z).length():
			best = s
	return best

# ================================ What it looks like ================================
var _plane: MeshInstance3D
var _under: DirectionalLight3D
func _looks() -> void:
	var foot: float = main.hud.banner_foot()
	_line.offset_top = foot + 8.0 if foot > 0.0 else (130.0 if main.boss != null else 92.0)   # (under the banner, or the boss bar)
	_line.offset_bottom = _line.offset_top   # (as tall as its words)
	_line.visible = _line.text != "" and not main.player.is_dead and not main.game_over and main.hud.visible
	if cur != _plate_of and COL.has(cur):
		_plate_of = cur
		_line.add_theme_stylebox_override("normal", preload("res://mush_ui.gd").skin(COL[cur], 14, 2, 6, 0.84))
	if cur == "flood" and _plane == null:
		_plane = Looks.rot_surface()
		main.add_child(_plane)
		_under = DirectionalLight3D.new()   # its glow on everything above it
		_under.light_color = Color(1.0, 0.42, 0.14)
		_under.rotation.x = PI * 0.5
		_under.shadow_enabled = false
		main.add_child(_under)
	if _plane != null:
		_plane.visible = cur == "flood"
		_plane.position.y = level
		_under.visible = cur == "flood" and level > -1.0
		_under.light_energy = 0.7 * clampf((level + 1.0) / 2.0, 0.0, 1.0)

# ================================ Bots ================================
## Where a test bot should go now (INF: nowhere special)
func bot_goal(p) -> Vector3:
	if cur == "flood" and phase < FLOOD.size() - 1:
		if p.global_position.y > 4.6 and p.is_on_floor():
			return Vector3.INF
		return way_up(p.global_position)
	return Vector3.INF

## Where the nearest spring or corner stairs lead
func way_up(at: Vector3) -> Vector3:
	if at.y > 0.9:   # on the caps: on up
		var best := Vector3.INF
		for i in 4:
			var c := Ledge.corner_at(i)
			if at.distance_to(c) < at.distance_to(best):
				best = c
		if at.distance_to(best) < 24.0:
			return best
	var side := 0
	for i in 4:
		if Ledge.corner_at(i).distance_to(at) < Ledge.corner_at(side).distance_to(at):
			side = i
	return Ledge.corner_at(side)

## The next step for a bot on its way to `goal`: holes, springs, caps, and round what stands on the floor
func steer(me: Vector3, goal: Vector3) -> Vector3:
	var to := goal
	if TunnelNet.current != null:
		to = TunnelNet.current.waypoint(me, goal)
	if to == goal:
		to = main.scenery.ledge.waypoint(me, goal)
	var g = NavGrid.current
	if g == null or not g.on_floor(me) or not g.on_floor(to) or g.clear_line(me, to):
		return to
	var pts: PackedVector2Array = g._path(me, g.cell_of(to), false)
	for k in range(1, pts.size()):
		if Vector2(me.x, me.z).distance_to(pts[k]) > 0.8:
			return Vector3(pts[k].x, me.y, pts[k].y)
	return to
