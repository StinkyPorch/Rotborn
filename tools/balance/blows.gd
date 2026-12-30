extends SceneTree
# How many ordinary blows bring each hero down, by round and build (median of N builds). Real hurt(), real upgrades.
var w := 0
func _initialize():
	AudioServer.set_bus_mute(0, true); Engine.set_meta("dev_opts", {"round": 1, "map": "caverns"}); Engine.set_meta("dev_args_read", true); Engine.set_meta("skip_title", true); change_scene_to_file("res://main.tscn")
func fresh(m, h, how, r):
	m.swap_local_hero("delver" if h != "delver" else "witch"); m.swap_local_hero(h); var p = m.player
	give(m, p, how, r); return p
func give(m, p, how, r):
	for sg in ["leveled_up", "bonus_picked", "damaged", "died"]:
		for cn in p.get_signal_connection_list(sg): p.disconnect(sg, cn["callable"])
	p.is_local = false
	for i in int(0.9 * r):
		var kind: String = "relic" if i % 9 == 8 else "milestone" if i % 5 == 4 else "level"
		var n: Array = m._roll_names(kind, p); var b = null
		if how == "def":
			for x in n:
				for q in ["Heart of", "Stout", "Thick", "Troll", "Leech", "Thornhide"]:
					if String(x).begins_with(q): b = x
		if not n.is_empty(): m._apply_pick(p, kind, b if b != null else n[randi() % n.size()])
	p.revives = 0; p.shield_every = 0.0 if how == "x" else p.shield_every
func count(p, amt) -> float:
	p.hp = p.max_hp; p.is_dead = false; var n := 0; var t := 0.0
	while not p.is_dead and n < 400:   # two a second, with what heals and blocks in between
		p.invuln = 0.0; p.no_cover(); if "_cover_t" in p: p._cover_t = 0.0
		if p.shield_every > 0.0: p.shield_cd = p.shield_every - fmod(t, p.shield_every) if fmod(t, p.shield_every) >= 0.5 else 0.0
		p.hurt(amt); n += 1; t += 0.5
		if not p.is_dead: p.hp = minf(p.max_hp, p.hp + 0.5 * (p.regen + minf(4.0, 0.4 * p.heal_per_kill + 4.0 * p.lifesteal_chance)))
	p.is_dead = false; return float(n)
func med(a): a.sort(); return a[a.size() / 2]
func _process(_d):
	w += 1; var m = current_scene
	if w < 20 or m == null or m.get("player") == null or m.player == null: return false
	m.set_process(false); m.round_active = false; var Th = m.player.THREAT; seed(5)
	for r in [2, 5, 12, 20, 30]:
		Th.round_num = r; m.round_num = r; var z: float = m._difficulty(false).z
		for how in ["rnd", "def"]:
			var s := "N|r%d|%s" % [r, how]
			for h in ["huntress", "reaper", "sellsword", "bulwark"]:
				var a := []; var pw := []
				for k in 9:
					var p = fresh(m, h, how, r); Th.hp_scale([p]); a.append((count(p, 14.0 * z) + count(p, 7.0 * z) * 0.5) * 0.5); pw.append(p.rating)
				s += "|%s %.1f (build %.2f)" % [h, med(a), med(pw)]
			print(s)
		# a thin one beside a tank
		var alone := []; var pair := []; var tank := []
		for k in 7:
			var f = fresh(m, "huntress", "rnd", r); var b = m._add_hero(false, "bulwark"); give(m, b, "def", r)
			Th.hp_scale([f]); alone.append(count(f, 14.0 * z)); Th.hp_scale([f, b]); pair.append(count(f, 14.0 * z)); tank.append(count(b, 14.0 * z))
			m.players.erase(b); b.free()
		print("N|r%d|duo|huntress alone %.0f, beside a tank %.0f, the tank %.0f" % [r, med(alone), med(pair), med(tank)])
	return true
