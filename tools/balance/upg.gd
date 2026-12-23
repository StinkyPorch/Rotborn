extends SceneTree
# Upgrade bench: one hero, every upgrade/milestone/relic x1, x3, x6 and some builds, against targets that stand still.
# Env HERO, SECT (seconds per case), ONLY (filter, comma list), STACKS ("1,3,6"). Prints "U|hero|case|single|crowd|boss|ttl|speed"
# single, crowd, boss: damage per second. ttl: seconds a hero lasts taking a 12-damage hit every 0.8 s (healing counted).
var HERO := OS.get_environment("HERO")
var SECT := float(OS.get_environment("SECT")) if OS.get_environment("SECT") != "" else 9.0
var ONLY := OS.get_environment("ONLY").split(",", false)
var STACKS := (OS.get_environment("STACKS") if OS.get_environment("STACKS") != "" else "1,3").split(",")
const BUILDS := {
	"B:crit": ["l:Lucky charm*5", "r:Assassin's eye"], "B:multi": ["l:Twin*2", "r:@multi"], "B:rate": ["l:Quick hands*3", "r:Berserker", "l:Bloodrush"],
	"B:chain": ["m:Chain*2", "m:Death blossom", "l:Quick hands*2"], "B:aura": ["l:Static*3", "m:Spore nova*2", "m:Orbiting"],
	"B:tank": ["l:Thick hide*3", "l:Iron skin*3", "l:Spore lungs*3", "r:Heart of", "m:Thornhide*2"], "B:leech": ["l:Leech*3", "l:Blood moss*3"],
	"B:god": ["l:Whetstone*3", "l:Quick hands*3", "l:Twin*2", "r:Berserker", "r:Runeforged", "m:Death blossom", "m:Orbiting", "l:Lucky charm*3"],
	"B:thunder": ["l:Static", "l:Lucky charm"], "B:redharvest": ["l:Leech", "l:Blood moss"]}
var m
var p
var foes := []
var foe_hp := {}
var spots := []
var cases := []
var ci := -1
var phase := 0
var t := 0.0
var acc := 0.0
var res := []
var base := {}
var hit_t := 0.0
var lost := 0.0
var healed := 0.0
var pin := 0.0
var Enemy
const HP := 11.0   # a grunt's health about round 10
func _initialize():
	Engine.set_meta("dev_opts", {"round": 10}); Engine.set_meta("dev_args_read", true); Engine.set_meta("skip_title", true)
	change_scene_to_file("res://main.tscn")
func _physics_process(d):
	if m == null:
		if current_scene != null and current_scene.get("proto") != null and Engine.get_physics_frames() > 6: _setup()
	else: _step(d)
	return false
func _setup():
	m = current_scene
	Enemy = load("res://enemy.gd")
	AudioServer.set_bus_mute(0, true)
	m.set_process(false)
	var probe = m._add_hero(false, HERO, false)
	var names := []
	for st in STACKS:
		for k in [["l", m._upgrade_pool(probe)], ["m", m._milestone_pool(probe)], ["r", m._epic_pool(probe)]]:
			for ch in k[1]:
				if int(st) > 1 and k[0] != "l" and int(st) > 3: continue
				names.append(["%s:%s x%s" % [k[0], ch["name"], st], ["%s:%s*%s" % [k[0], ch["name"], st]]])
	for b in BUILDS: names.append([b, BUILDS[b]])
	_drop(probe)
	cases = [["base", []]]
	for n in names:
		if OS.get_environment("SKIP") != "" and OS.get_environment("SKIP").split(",").has(n[0].substr(2).get_slice(" x", 0)): continue
		if ONLY.is_empty() or Array(ONLY).any(func(o): return o in n[0]): cases.append(n)
	var part := OS.get_environment("PART").split("/")
	if part.size() == 2:
		var all := cases.slice(1)
		cases = [cases[0]] + range(all.size()).filter(func(i): return i % int(part[1]) == int(part[0])).map(func(i): return all[i])
	_next()
func _drop(q):
	m.players.erase(q); q.queue_free()
func _give(q, spec: String):
	var kind := {"l": "level", "m": "milestone", "r": "relic"}[spec[0]] as String
	var bits := spec.substr(2).split("*")
	for i in (int(bits[1]) if bits.size() > 1 else 1):
		for ch in m._pool(kind, q):
			if String(ch["name"]).begins_with(bits[0]) or (bits[0] == "@multi" and ch["apply"].get_method() == "_epic_multi"):
				ch["apply"].call(); m.proto.on_pick(q, ch["name"]); break
func _next():
	if ci >= 0:
		if ci == 0: base = {"r": res.duplicate()}
		var r := []
		for i in res.size(): r.append("%.2f" % (res[i] / maxf(base["r"][i], 0.001)) if ci > 0 else "%.2f" % res[i])
		if ci > 0 or OS.get_environment("PART") in ["", "0/3"]: print("U|%s|%s|%s|hp%.0f" % [HERO, cases[ci][0], "|".join(r), p.max_hp])
	ci += 1
	if ci >= cases.size(): quit(); return
	if p != null: _drop(p)
	p = m._add_hero(false, HERO, false)
	p.global_position = Vector3(0, 400, 0)
	p.gravity = 0.0; p.xp_needed = 1e15
	m.player.global_position = Vector3(0, 0.5, 0); m.player.sim_combat = false
	for g in ["pickups", "pouches"]:
		for l in get_nodes_in_group(g): l.queue_free()
	for spec in cases[ci][1]: _give(p, spec)
	res = []; phase = -1
	_phase()
func _phase():
	if phase >= 0: res.append(acc / t)
	if phase == 1: res.append(p.max_hp / maxf((lost - healed) / t, 0.4)); res.append(p.speed)
	phase += 1
	for e in foes:
		if is_instance_valid(e): e.remove_from_group("enemies"); e.queue_free()
	foes = []; spots = []; acc = 0.0; t = 0.0; lost = 0.0; healed = 0.0
	if phase > 2: _next(); return
	var melee: bool = p.weapon in ["cleave", "slam", "spin", "orbs"]
	if phase != 1: spots.append(Vector3(2.6 if melee else 7.0, 0, 0))
	else:
		seed(7)
		for i in 25: spots.append(Vector3.RIGHT.rotated(Vector3.UP, i * 2.4) * (1.8 + 5.2 * i / 25.0))
	seed(7 + phase); hit_t = 0.8
	p.hp = p.max_hp * 0.5; pin = p.hp; p.ability_cd = 0.0
	for i in spots.size(): foes.append(_foe(i))
func _foe(i):
	var e = Enemy.new()
	e.kind = "boss" if phase == 2 else "grunt"
	e.hp = HP if phase == 1 else 1e7
	e.target = p
	m.add_child(e)
	e.set_physics_process(false)
	e.global_position = p.global_position + spots[i]
	foe_hp[i] = e.hp
	return e
func _step(d):
	if p == null: return
	t += d
	for i in foes.size():
		var e = foes[i]
		if not is_instance_valid(e) or e.dead:
			acc += foe_hp[i]
			foes[i] = _foe(i)
		else:
			e.global_position = p.global_position + spots[i]
			acc += foe_hp[i] - e.hp; foe_hp[i] = e.hp
	p.global_position = Vector3(0, 400, 0); p.velocity = Vector3.ZERO
	if p.ability_cd <= 0.0 and not HERO in ["huntress", "bulwark"]: p.want_ability = true
	if phase == 1:
		if p.is_dead: p.is_dead = false
		healed += maxf(0.0, p.hp - pin)
		p.hp = p.max_hp * 0.5
		hit_t -= d
		if hit_t <= 0.0:
			hit_t = 0.8
			var h: float = p.hp
			p.hp = 1e6; p.max_hp += 2e6
			p.hurt(12.0, foes[0] if is_instance_valid(foes[0]) and not foes[0].dead else null)
			lost += 1e6 - p.hp if p.hp <= 1e6 else 0.0
			p.max_hp -= 2e6; p.hp = h
		pin = p.hp
	if t >= SECT * (2.0 if phase == 1 else 1.0): _phase()
