extends SceneTree
# co-op check: the host gives the joined hero upgrades; the joined screen must end up with the same numbers
var t := 0.0
var j := -1.0
var who := OS.get_environment("WHO")
var done := false
func _initialize(): change_scene_to_file("res://main.tscn")
func line(p): return "dmg %.3f delay %.3f up %.2f/%.2f crit %.2f taken %.3f shots %d blades %d x%.1f blossom %.1f lv %d moves %.2f" % [p.damage, p.fire_delay, p.dmg_up, p.rate_up, p.crit_chance, p.dmg_taken, p.projectiles, p.blades, p.blade_mult, p.blossom_dmg, p.level, load("res://player.gd").omen_moves]
func _process(d):
	t += d
	var s = current_scene
	if s == null or s.get("proto") == null: return false
	if who == "host":
		if s.players.size() > 1 and j < 0.0: j = t
		if j >= 0.0 and t - j > 4.0 and not done:
			done = true
			var c = s.players[1]
			for n in ["Whetstone", "Whetstone", "Quick hands", "Lucky charm", "Thick hide", "Long reach"]: print("pick ", n, " ", s._apply_pick(c, "level", n))
			for n in ["Orbiting blades", "Orbiting blades", "Death blossom", "Death blossom"]: s._apply_pick(c, "milestone", n)
			s._apply_pick(c, "relic", "Berserker's rhythm")
			s._start_round()
			print("HOST loot %.2f xp %.2f to_spawn %d team dmg %.2f" % [load("res://enemy.gd").loot, load("res://player.gd").xp_scale, s.to_spawn, load("res://enemy.gd").team_dmg])
			s.dev_force_kind = "boss"; s.round_num = 9; s._start_round(); s.set_omens({"Hollow lungs": 1}); print("HOST boss hp ", s.boss.max_hp)
		if j >= 0.0 and t - j > 12.0 and s.players.size() > 1: print("HOST   ", line(s.players[1])); quit()
	elif s.boss != null and is_instance_valid(s.boss) and not done and t > 5.0 and s.player.dmg_up > 0.0:
		j = t if j < 0.0 else j
		if t - j > 3.0 and s.boss.net_id > 0 and s.boss.max_hp > 200.0: done = true; print("CLIENT ", line(s.player), " boss hp ", s.boss.max_hp)
	if t > 55.0: quit()
	return false
