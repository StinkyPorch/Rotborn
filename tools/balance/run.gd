extends SceneTree
# Balance runs: 1-4 bot heroes play real rounds. Env: N heroes, SEED, FROM first round, TO last round,
# SECS wall-clock seconds, STATE file to go on from / save to, TAG. LEVEL level to start with (late FROM). Prints "R|..." per round, "B|..." per boss.
const Bot := preload("bot.gd")
var N := int(OS.get_environment("TEAM"))
var SEED := int(OS.get_environment("SEED"))
var TO := int(OS.get_environment("TO"))
var STATE := OS.get_environment("STATE")
var TAG := OS.get_environment("TAG")
var LIM := float(OS.get_environment("SECS")) * 1000.0
var LOSE := float(OS.get_environment("DUMB")) if OS.get_environment("DUMB") != "" else 0.0
var CURSE := float(OS.get_environment("CURSE")) if OS.get_environment("CURSE") != "" else 0.0   # share of cursed shrines taken
var GOON := OS.get_environment("GOON") != ""   # after a wipe go on with the next round (to see late rounds too)
var FLOOR := 40.0
var foes := []
var shots := []
var circles := []   # danger on the floor: Vector3(x, radius, z)
var loot := []
var reviver := {}
var bots := []
var m
var ready := false
var was := false
var rt := 0.0
var frame := 0
var dmg0 := {}
var lasthp := {}
var taken := 0.0
var downs := 0
var dead_was := {}
var alive_sum := 0.0
var alive_max := 0
var alive_n := 0
var bosses := {}
var picks := {}
var spawned := 0
var rkind := ""
var hold := false
var Nav
var start_ms := 0
const HEROES := ["delver", "sellsword", "emily", "witch", "huntress", "bulwark", "reaper"]
const GOOD := {"Whetstone": 5, "Quick hands": 5, "Twin": 6, "Lucky charm": 4, "Bloodrush": 4.5, "Static field": 4, "Long reach": 3, "Stout heart": 3, "Thick hide": 3, "Leech moss": 3.5,
	"Death blossom": 6, "Spore nova": 5, "Glass cannon": 5, "Orbiting": 5, "Chain spark": 5, "Second heart": 4.5, "Runeforged": 6, "Berserker": 7, "Hydra": 5, "Assassin": 5.5, "Heart of the mountain": 4, "Troll": 3,
	"Lodestone": 0.5, "Feather": 0.5, "Swift": 2, "Executioner": 3}
func grid(): return Nav.current
func _initialize():
	start_ms = Time.get_ticks_msec()
	var a := {"round": int(OS.get_environment("FROM")) if OS.get_environment("FROM") != "" else 1}
	if STATE != "" and FileAccess.file_exists(STATE):
		var d = str_to_var(FileAccess.get_file_as_string(STATE))
		a["round"] = d["round"] + 1
	a["map"] = OS.get_environment("MAP") if OS.get_environment("MAP") != "" else "caverns"
	Engine.set_meta("dev_opts", a)
	Engine.set_meta("dev_args_read", true)
	Engine.set_meta("skip_title", true)
	change_scene_to_file("res://main.tscn")
func _pick(kind, p):
	var names: Array = m._roll_names(kind, p)
	var top := -1.0
	var best := ""
	for n in names:
		var s := 2.0
		for k in GOOD:
			if String(n).begins_with(k): s = GOOD[k]
		s += randf() * 3.0
		if s > top: top = s; best = n
	if best != "":
		m._apply_pick(p, kind, best)
		picks[p.get_instance_id()].append(best)
func _swap(p):
	for c in p.get_children():
		if c.get_script() != null and "leader" in c: p.remove_child(c); c.queue_free()
	for sg in ["leveled_up", "bonus_picked", "damaged"]:
		for cn in p.get_signal_connection_list(sg): p.disconnect(sg, cn["callable"])
	p.leveled_up.connect(func(): _pick("milestone" if p.level % m.MILESTONE_EVERY == 0 else "level", p))
	p.bonus_picked.connect(func(k): _pick("relic" if k == "relic" else "chest", p))
	if OS.get_environment("HURT") != "": p.damaged.connect(func(): _who_hurt(p))   # needs godot -d
	picks[p.get_instance_id()] = []
	p.is_local = false
	var b = Bot.new()
	b.p = p; b.main = m; b.H = self
	bots.append(b)
func _setup():
	m = current_scene
	FLOOR = load("res://scenery.gd").FLOOR
	Nav = load("res://nav_grid.gd")
	var team := []
	for i in N: team.append(HEROES[(SEED + i * 2 + (1 if i > 3 else 0)) % HEROES.size()])
	m.swap_local_hero(team[0]) if m.player.hero_id != team[0] else null
	for i in range(1, N):
		var b = m._add_hero(false, team[i]); b.global_position = Vector3(2.5 * i, 0.5, 1.5)
	if STATE != "" and FileAccess.file_exists(STATE):
		var d = str_to_var(FileAccess.get_file_as_string(STATE))
		for i in N:
			for k in d["p"][i]: m.players[i].set(k, d["p"][i][k])
			m.proto.set_state(m.players[i], d["s"][i])
	for p in m.players: _swap(p); lasthp[p] = p.hp; dead_was[p] = false
	seed(SEED * 1000 + m.round_num * 7 + N)
	if OS.get_environment("LEVEL") != "" and (STATE == "" or not FileAccess.file_exists(STATE)):   # start late with what a run brings
		for p in m.players:
			for i in int(OS.get_environment("LEVEL")) - 1: p.add_xp(p.xp_needed - p.xp)
			for i in int(OS.get_environment("LEVEL")) / 5: _pick("relic", p)
			p.hp = p.max_hp; lasthp[p] = p.hp
	if OS.get_environment("HEIR") != "" and (STATE == "" or not FileAccess.file_exists(STATE)):   # the Heirloom of the shop
		for p in m.players: _pick(OS.get_environment("HEIR"), p)
	m.intermission = 0.5
	AudioServer.set_bus_mute(0, true)
	ready = true
func _save():
	if STATE == "": return
	var ps := []; var ss := []
	for p in m.players:
		var o := {}
		for pr in p.get_property_list():
			if pr["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE and pr["type"] in [TYPE_BOOL, TYPE_INT, TYPE_FLOAT, TYPE_DICTIONARY] and not String(pr["name"]).begins_with("_") and not String(pr["name"]).begins_with("net_") and not pr["name"] in ["hero", "is_local", "sliding", "yaw", "pitch"]:
				o[pr["name"]] = p.get(pr["name"])
		ps.append(o); ss.append(m.proto.state(p))
	var f := FileAccess.open(STATE, FileAccess.WRITE)
	f.store_string(var_to_str({"round": m.round_num, "p": ps, "s": ss})); f.close()
var hurt_by := {}
func _who_hurt(p):
	var st := get_stack()
	var k := "?"
	for f in st:
		if not f["source"] in ["res://player.gd", get_script().resource_path] and not "run.gd" in f["source"]: k = "%s:%d %s" % [f["source"].get_file(), f["line"], f["function"]]; break
	hurt_by[k] = hurt_by.get(k, 0.0) + lasthp[p] - p.hp
func _report(end: String):
	if not hurt_by.is_empty(): print("H|", m.round_num, "|", hurt_by); hurt_by.clear()
	var lv := 0.0; var np := 0; var dm := 0.0; var hpm := 0.0
	for p in m.players: lv += p.level; np += picks[p.get_instance_id()].size(); hpm += p.max_hp; dm += p.damage / p.fire_delay * p.projectiles / (p.hero["damage"] / p.hero["delay"])
	var Th = m.player.THREAT
	print("T|%s|%d|%d|%d|pow %s|tough %s|hpx%.2f|bite %s|build %s" % [TAG, SEED, N, m.round_num, m.players.map(func(p): return snappedf(Th.power(p), .1)), m.players.map(func(p): return snappedf(Th.tough(p), .1)), Th.hp_now, m.players.map(func(p): return snappedf(Th.bite(p), .1)), m.players.map(func(p): return "%.1f n%d" % [Th.build(p), picks[p.get_instance_id()].size()])])
	print("R|%s|%d|%d|%d|%s|%s|t%.0f|dmg%.0f|downs%d|alive%.0f/%d|n%d|lv%.1f|pow%.1f|hp%.0f|cur%s" % [TAG, SEED, N, m.round_num, rkind, end, rt, taken / N, downs, alive_sum / maxi(1, alive_n), alive_max, spawned, lv / N, dm / N, hpm / N, hold])
func _physics_process(delta):
	if m == null:
		if current_scene != null and current_scene.get("proto") != null and Engine.get_physics_frames() > 6: _setup()
		return false
	_step(delta)
	return false
func _step(delta):
	frame += 1
	if frame % 6 == 0:
		foes = get_nodes_in_group("enemies"); loot = get_nodes_in_group("pickups") + get_nodes_in_group("pouches")
		shots = m.get_children().filter(func(c): return c.get("hostile") == true and "pierce" in c)
		circles = []
		for e in foes:
			if e.kind in ["boss", "king"]:
				for c in e.get("_rain_at"): circles.append(Vector3(c.x, 2.3, c.z))
				for c in e.get("_pools"): circles.append(Vector3(c[0].x, 1.9, c[0].z))
			var art = e.get("arts")
			if art != null: circles.append_array(art.danger)
			if e.get("pack") != null: circles.append_array(e.pack.danger)
		if m.rounds.get("_beams") != null:   # the bosses' beams: where they are and where they are going
			for b in m.rounds._beams:
				if not is_instance_valid(b) or b.is_queued_for_deletion(): continue
				var on: float = clampf((b._t + 0.25 - b.o["delay"]) / b.o["secs"], 0.0, 1.0)
				for i in int(b.o["n"]):
					var way := Vector3.BACK.rotated(Vector3.UP, b._yaw(on) + i * TAU / int(b.o["n"]))
					for k in range(2, 26, 2): circles.append(Vector3(b.global_position.x + way.x * k, 1.9, b.global_position.z + way.z * k))
		for z in m.rounds._zones:
			if z["pool"] or z["t"] < 1.0: circles.append(Vector3(z["at"].x, z["r"], z["at"].z))
		for c in m.get_children():   # mortars, blasts (enemy_ranged.gd Hazard)
			if c.get("dps") != null and c.get("radius") != null and c.get("at") is Vector3: circles.append(Vector3(c.at.x, c.radius, c.at.z))
	for b in bots: b.tick(delta)
	for p in m.players:
		if p.hp < lasthp[p]: taken += lasthp[p] - p.hp
		if OS.get_environment("GOD") != "" and not p.is_dead: p.hp = p.max_hp   # (only how long it takes)
		lasthp[p] = p.hp
		if p.is_dead and not dead_was[p]: downs += 1
		dead_was[p] = p.is_dead
	if m.round_active:
		if not was:
			rt = 0.0; taken = 0.0; downs = 0; alive_sum = 0; alive_n = 0; alive_max = 0; rkind = m.round_kind; bosses.clear(); spawned = m.to_spawn; hold = m.proto.get("_cursed") == true or m.proto.get("_cursed_next") == true
		was = true
		rt += delta
		if frame % 6 == 0:
			alive_sum += foes.size(); alive_n += 1; alive_max = maxi(alive_max, foes.size())
			for e in foes:
				if (e.is_boss() or e.rank == 2) and not bosses.has(e): bosses[e] = [e.kind, rt, e.max_hp, e.rank]
		for e in bosses.keys():
			if not is_instance_valid(e) or e.dead:
				print("B|%s|%d|%d|%d|%s%s|%.0f|hp%.0f" % [TAG, SEED, N, m.round_num, "mini_" if bosses[e][3] == 2 else "", bosses[e][0], rt - bosses[e][1], bosses[e][2]]); bosses.erase(e)
	elif was:
		was = false
		_report("ok"); _save()
		if m.round_num >= TO: quit(); return
		get_nodes_in_group("pickups").map(func(l): l.attracted = true)
		_break()
	if not m.round_active and not m.game_over: m.intermission = minf(m.intermission, 4.5 if m.round_num % m.MAP_EVERY == 0 else 2.0)
	if m.game_over or rt > 240.0 and was:
		for e in bosses: print("B|%s|%d|%d|%d|%s%s|ALIVE %.0f|hp%.0f left%.0f" % [TAG, SEED, N, m.round_num, "mini_" if bosses[e][3] == 2 else "", bosses[e][0], rt - bosses[e][1], bosses[e][2], e.hp if is_instance_valid(e) else 0.0])
		if not m.game_over: print("S|left ", foes.map(func(e): return "%s@%s" % [e.kind, Vector3i(e.global_position)]).slice(0, 5), " me ", Vector3i(m.player.global_position), " ", m.scenery.name, " spawn ", m.to_spawn)
		if m.game_over: print("K|%d|%s" % [m.round_num, m.players.map(func(p): return "%s by %s at %s" % [p.hero_id, p.slain_by, Vector3i(p.global_position)])])   # who got them
		_report("WIPE" if m.game_over else "SLOW")
		if OS.get_environment("PICKS") != "":
			for p in m.players: print("P|", p.hero_id, "|", picks[p.get_instance_id()])
		if GOON and STATE != "" and m.round_num < TO:   # carry on with the next round as if they had lived
			for p in m.players: p.is_dead = false; p.hp = p.max_hp
			_save()
		elif STATE != "": var f := FileAccess.open(STATE + ".done", FileAccess.WRITE); f.store_string("x")
		quit()
	elif Time.get_ticks_msec() - start_ms > LIM or frame % 60 == 0 and FileAccess.file_exists(OS.get_environment("ROTBORN_TMP") + "/balance/stop"): quit()
# Between rounds: spend coins (heal when hurt, then blessings), sometimes take the curse
func _break():
	var w = m.get("wares")
	if w != null and m.has_method("_merchant_due") and m._merchant_due():
		w.stock = w.roll_stock()
		for id in w.stock:
			if id in ["w_purse", "w_banish", "w_hire"]: continue
			for p in m.players:
				if w.refusal(p, id) == "": w.sell(p, id); break
	for p in m.players:
		if p.hp < p.max_hp * 0.6 and p.coins >= 10: m.buy_for(p, "heal")
		for k in 3:
			if p.coins >= m._bless_cost(p) + 12 and m.buy_for(p, "blessing"): _pick("blessing", p)
	if m.proto.get("_shrine") != null and randf() < CURSE and m.proto.get("_shrine_t") != null: m.proto._shrine_t = 99.0
