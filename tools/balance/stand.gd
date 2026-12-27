extends SceneTree
# How dangerous is each boss and mini boss to a hero who only stands there (WAY=stand) or who fights like a
# bot (WAY=bot)? The hero can't die: what they lose is added up, in healths. Env: HERO, FOES "alpha@5 brute@10 boss@10 ..."
# (minis come in an ordinary round, alpha and the bosses in their own), SEED, WAY. Prints "D|..." per fight.
const Bot := preload("bot.gd")
const BOSSES := ["boss", "boss2", "boss3", "king"]
var hero := OS.get_environment("HERO")
var list := Array(OS.get_environment("FOES").split(" ", false))
var way := OS.get_environment("WAY")
var FLOOR := 40.0
var foes := []
var shots := []
var circles := []
var loot := []
var reviver := {}
var hold := false
var m
var p
var bot
var foe := ""
var rnd := 5
var t := 0.0
var seen := -1.0
var lost := 0.0
var lost_boss := 0.0
var healed := 0.0
var last := 0.0
var first_death := -1.0
var bhp := 0.0
var frame := 0
var wait := 0
var tn := 0.0
func grid(): return load("res://nav_grid.gd").current
func _initialize(): AudioServer.set_bus_mute(0, true); _next()
func _next():
	if list.is_empty(): quit(); return
	var a: PackedStringArray = list.pop_front().split("@"); foe = a[0]; rnd = int(a[1])
	Engine.set_meta("dev_opts", {"round": rnd, "map": "caverns"}); Engine.set_meta("dev_args_read", true); Engine.set_meta("skip_title", true)
	m = null; wait = 0; change_scene_to_file("res://main.tscn")
func _begin():
	m = current_scene; FLOOR = load("res://scenery.gd").FLOOR
	if m.player.hero_id != hero: m.swap_local_hero(hero)
	p = m.player
	for sg in ["leveled_up", "bonus_picked", "damaged", "died"]:
		for cn in p.get_signal_connection_list(sg): p.disconnect(sg, cn["callable"])
	p.is_local = false
	seed(int(OS.get_environment("SEED")) * 100 + rnd)
	var Th = p.THREAT; Th.round_num = rnd
	for i in 60:
		if Th.power(p) >= Th.normal_power(rnd - 1.0): break
		var kind: String = "relic" if i % 9 == 8 else "milestone" if i % 5 == 4 else "level"
		var n: Array = m._roll_names(kind, p)
		if not n.is_empty(): m._apply_pick(p, kind, n[randi() % n.size()])
	p.hp = p.max_hp; last = p.hp; p.revives = 0
	bot = null
	if way == "bot": bot = Bot.new(); bot.p = p; bot.main = m; bot.H = self
	if BOSSES.has(foe): m.dev_force_kind = foe
	elif foe == "swarm": m.dev_force_kind = "swarm"
	elif foe == "none": m.dev_force_kind = "normal"
	else:
		m.dev_force_kind = "hounds" if foe == "alpha" else "normal"
		m._mini_bag = [foe]
	m.intermission = 0.2; t = 0.0; seen = -1.0; lost = 0.0; lost_boss = 0.0; healed = 0.0; first_death = -1.0; tn = 0.0
func _physics_process(delta):
	if m == null:
		wait += 1
		if wait > 8 and current_scene != null and current_scene.get("proto") != null and current_scene.player != null: _begin()
		return false
	if not is_instance_valid(p): return false
	frame += 1
	if frame % 6 == 0: _look()
	if bot != null: bot.tick(delta)
	if not m.round_active:
		if t > 3.0: _done("ok")
		elif t == 0.0: m.intermission = minf(m.intermission, 0.2)
		return false
	if t == 0.0 and foe not in ["alpha", "swarm", "none"] and not BOSSES.has(foe): m._mini_due = 1; m._mini_pending = false; m._mini_bag = [foe]
	t += delta
	if seen < 0.0:
		for e in foes:
			if is_instance_valid(e) and (e.is_boss() or e.rank == 2): seen = t; bhp = e.max_hp
	elif tn == 0.0 and not foes.any(func(e): return is_instance_valid(e) and not e.dead and (e.is_boss() or e.rank == 2)): tn = t - seen; lost_boss = lost
	if p.hp < last: lost += last - p.hp
	elif p.hp > last: healed += p.hp - last
	if first_death < 0.0 and lost - healed >= p.max_hp: first_death = t
	p.is_dead = false; p.hp = p.max_hp * 0.7; last = p.hp
	if t > 150.0: _done("LONG")
	return false
func _done(how):
	print("D|%s|%s|%s@%d|%s|round %.0fs|foe lived %.0fs|hp%.0f|lost %.2f of %.0f (with the foe %.2f)|healed %.2f|dead at %.0f|pow %.1f" % [way, hero, foe, rnd, how, t, (tn if tn > 0.0 else t - seen), bhp, lost / p.max_hp, p.max_hp, (lost_boss if tn > 0.0 else lost) / p.max_hp, healed / p.max_hp, first_death, p.THREAT.power(p)])
	m = null; p = null; foes = []; shots = []; circles = []; loot = []; _next.call_deferred(); return false
func _look():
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
	if m.rounds.get("_beams") != null:
		for b in m.rounds._beams:
			if not is_instance_valid(b) or b.is_queued_for_deletion(): continue
			var on: float = clampf((b._t + 0.25 - b.o["delay"]) / b.o["secs"], 0.0, 1.0)
			for i in int(b.o["n"]):
				var w := Vector3.BACK.rotated(Vector3.UP, b._yaw(on) + i * TAU / int(b.o["n"]))
				for k in range(2, 26, 2): circles.append(Vector3(b.global_position.x + w.x * k, 1.9, b.global_position.z + w.z * k))
	for z in m.rounds._zones:
		if z["pool"] or z["t"] < 1.0: circles.append(Vector3(z["at"].x, z["r"], z["at"].z))
	for c in m.get_children():
		if c.get("dps") != null and c.get("radius") != null and c.get("at") is Vector3: circles.append(Vector3(c.at.x, c.radius, c.at.z))
