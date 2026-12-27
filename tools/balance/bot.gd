extends RefCounted
# A decent player for the balance runs: keeps its weapon's distance, sidesteps shots, picks loot
# up, slides out of a crush, uses Q, revives mates and holds Rot Hearts.
var p
var main
var H                 # the run harness (shared enemy list)
var t := 0.0
var dir := Vector3.ZERO
var stuck := 0.0
var react := 0.2      # seconds between decisions
var blind := 0.0      # seconds without anything in reach to hit
var nav
func tick(delta: float) -> void:
	if p.is_dead: return
	p.yaw = 0.0
	t -= delta
	var chased := false
	if blind > 1.5: chased = _chase(delta)
	if t <= 0.0:
		var vis: Array = p._visible_nearest(maxf(p.attack_range, 3.5), 1)
		blind = 0.0 if not vis.is_empty() or H.foes.is_empty() else blind + 0.2
		t = react * randf_range(0.7, 1.3)
		if not chased: _think()
	p.move_input = Vector2(dir.x, dir.z)
	if _event(): return
	var v := Vector2(p.velocity.x, p.velocity.z).length()
	stuck = stuck + delta if dir.length() > 0.5 and v < 1.2 else 0.0
	for w in main.rounds._waves:   # jump the rings
		var gap: float = Vector2(p.global_position.x - w["at"].x, p.global_position.z - w["at"].z).length() - w["r"]
		if gap > 0.0 and gap < w["speed"] * 0.17 and p.is_on_floor() and not _late(w): p.want_jump = true
	if stuck > 0.3 and p.stamina > 20.0:
		stuck = 0.0
		p.want_jump = true
# Nobody jumps every ring: one in six is missed
func _late(w: Dictionary) -> bool:
	if not w.has("bot"): w["bot"] = {}
	if not w["bot"].has(p): w["bot"][p] = randf() < 0.17
	return w["bot"][p]
func _think() -> void:
	var me: Vector3 = p.global_position
	var melee: bool = p.weapon in ["cleave", "slam", "spin", "orbs"]
	var reach: float = p.attack_range * (p._area() if p.weapon in ["cleave", "slam", "spin"] else 1.0)
	var D: float = clampf(reach * 0.8, 2.2, 6.0) if melee else clampf(reach * 0.5, 5.0, 8.0)
	var frac: float = p.hp / p.max_hp
	if melee and frac < 0.35: D += 4.0
	var near := []
	var best_d := 999.0
	var best = null
	for e in H.foes:
		if not is_instance_valid(e) or e.dead: continue
		var d: float = e.global_position.distance_to(me)
		if d < best_d and e.get("veiled") != true: best_d = d; best = e
		if d < 13.0: near.append(e)
	if near.size() > 30: near = near.slice(0, 30)
	var shots := []
	for s in H.shots:
		if is_instance_valid(s) and s.global_position.distance_to(me) < 11.0: shots.append(s)
	var goal = null
	var gw := 0.0
	var big = null      # a boss or mini boss near enough to fight: stay in reach of it
	for e in H.foes:
		if is_instance_valid(e) and not e.dead and (e.is_boss() and e.get("veiled") != true or e.rank == 2 or e.kind == "lantern") and e.global_position.distance_to(me) < 45.0:
			if big == null or e.global_position.distance_to(me) < big.global_position.distance_to(me): big = e
	for m in main.players:
		if m != p and m.is_dead and (H.reviver.get(m) == p or H.reviver.get(m) == null or not is_instance_valid(H.reviver.get(m)) or H.reviver[m].is_dead) and frac > 0.3:
			H.reviver[m] = p
			goal = m.global_position; gw = 3.5
			break
	if goal == null:
		var hs: Array = main.proto.get("_hearts")
		var no: int = main.players.find(p)
		if not hs.is_empty() and frac > 0.4 and (big == null) and (no < hs.size() or main.players.size() > 2 and no < hs.size() * 2):
			var hp_: Vector3 = hs[no % hs.size()]["node"].global_position
			gw = 1.6 if hp_.distance_to(me) > 3.0 else 0.4
			goal = hp_
	for hv in main.rounds._havens:   # the King's decree: into the light
		var to_ = null
		for s in hv["spots"]:
			if to_ == null or s.distance_to(me) < to_.distance_to(me): to_ = s
		goal = to_; gw = 30.0 if to_.distance_to(me) > 1.6 else 6.0
	if goal == null and big != null and frac > 0.3 and big.global_position.distance_to(me) > reach * 0.85 + big.hit_r:
		goal = big.global_position; gw = 1.4
	if goal == null and best_d > 16.0 and best != null:
		goal = best.global_position; gw = 0.6
	if goal == null and main.players.size() > 1:   # loosely together
		var c := Vector3.ZERO
		for m in main.players: c += m.global_position / main.players.size()
		if c.distance_to(me) > 12.0: goal = c; gw = 0.5
	var inside := false
	var loot := []
	for l in H.loot:
		if is_instance_valid(l) and l.global_position.distance_to(me) < 14.0:
			loot.append(l)
			if loot.size() > 8: break
	var rings := []
	for c in H.circles:
		var off := Vector2(me.x - c.x, me.z - c.z).length()
		if off < 9.0: rings.append(c)
		if off < c.y + 0.2: inside = true
	var top := -1e9
	var pick := Vector3.ZERO
	var grid = H.grid()
	for i in 17:
		var d := Vector3.ZERO if i == 16 else Vector3(cos(i * TAU / 16.0), 0, sin(i * TAU / 16.0))
		var step: float = p.speed * 0.35
		var at: Vector3 = me + d * step
		var s := 0.0
		if i < 16:
			for k in [0.5, 1.0, 1.8]:
				var q: Vector3 = me + d * step * k
				if absf(q.x) > H.FLOOR - 4.0 or absf(q.z) > H.FLOOR - 4.0: s -= 4.0
				elif grid != null and me.y > -1.0 and me.y < 3.0 and grid.is_solid(grid.cell_of(q), false): s -= 3.0
		for c in rings:   # step out, or don't walk in; the sooner it lands the more it matters
			var cd_: float = Vector2(at.x - c.x, at.z - c.z).length()
			if cd_ < c.y + 0.6: s -= 9.0 + 4.0 * (c.y + 0.6 - cd_)
		var nd := 999.0
		for e in near:
			var ep: Vector3 = e.global_position
			var ed: float = Vector2(ep.x - at.x, ep.z - at.z).length()
			nd = minf(nd, ed)
			var r: float = e.attack_range + 0.5
			if e.hit_r > 1.4 and (e._tell_t > 0.0 or e._lunge_t > 0.0): r = maxf(r, 6.6 if "slam" in String(e._tell_act) or e._lunge_t > 0.0 else r)
			if ed < r: s -= 5.0 * (1.0 + (r - ed)) * (2.0 if e.hit_r > 1.5 else 1.0)
			s -= 1.2 / maxf(ed, 0.7)
		if nd < 900.0:
			s -= absf(nd - D) * (0.55 if nd > D else 1.0)
		for sh in shots:
			var rel: Vector3 = at - sh.global_position
			rel.y = 0
			var sd := Vector3(sh.dir.x, 0, sh.dir.z).normalized()
			var al: float = rel.dot(sd)
			if al > -0.5 and (rel - sd * al).length() < 1.3: s -= 3.0
		for l in loot:
			s += 0.9 / maxf(1.0, at.distance_to(l.global_position)) * (3.0 if l.get("kind") in ["relic", "chest", "potion"] else 1.0)
		if goal != null: s -= (goal as Vector3).distance_to(at) * gw * 0.35
		s += 0.5 * d.dot(dir) + randf() * 0.6
		if s > top: top = s; pick = d
	dir = pick
	var tight := 0
	var c8 := 0
	for e in near:
		var ed2: float = e.global_position.distance_to(me)
		if ed2 < 2.6: tight += 1
		if ed2 < 8.0: c8 += 1
	var cds: Array = p.moves.cd
	var crush: bool = tight >= 4 or (tight >= 2 and frac < 0.5) or (inside and tight >= 2)
	if crush and cds[0] <= 0.0: p.want_slide = true
	elif cds[1] <= 0.0 and not p.moves.busy():
		var hit: bool = p.hero_id in ["sellsword", "bulwark", "reaper"]   # these two land as an attack
		if hit and (c8 >= 4 or (big != null and big.global_position.distance_to(me) < 6.0)) and frac > 0.35:
			if best != null: dir = (best.global_position - me).slide(Vector3.UP).normalized()
			p.want_move2 = true
		elif p.hero_id == "witch" and c8 >= 3 or p.hero_id == "emily" and c8 >= 2 and tight == 0: p.want_move2 = true
		elif crush: p.want_move2 = true
	if p.ability_cd <= 0.0 and (c8 >= 3 or (best != null and best.hit_r > 1.5 and best_d < 8.0)): p.want_ability = true
# Nothing in reach for a while: walk to the nearest enemy the way enemies walk to you
func _chase(delta: float) -> bool:
	var me: Vector3 = p.global_position
	var best = null
	for e in H.foes:
		if is_instance_valid(e) and not e.dead and e.get("veiled") != true and (best == null or e.global_position.distance_to(me) < best.global_position.distance_to(me)): best = e
	if best == null: return false
	if nav == null:
		nav = load(get_script().resource_path.get_base_dir() + "/nav.gd").new()
		main.add_child(nav)
	nav.global_position = me
	var goal: Vector3 = best.global_position
	var tn = load("res://tunnels.gd").current
	if tn != null: goal = tn.waypoint(me, goal)
	if main.scenery.ledge != null: goal = main.scenery.ledge.waypoint(me, goal)
	if H.grid() != null: goal = H.grid().steer(nav, goal, delta)
	dir = goal - me
	dir.y = 0
	dir = dir.normalized()
	return true

# Rising rot and rockfall: go where the game's own bots go (player_bot.gd)
var _aim := Vector3.INF
var _hop := false
func _event() -> bool:
	var ev = main.get("round_ev")
	if ev == null: return false
	if ev.cur == "storm": return _shelter(ev)
	var safe: Vector3 = ev.bot_goal(p)
	if not safe.is_finite(): return false
	var me: Vector3 = p.global_position
	if me.distance_to(safe) <= 3.0: p.move_input = Vector2.ZERO; return true
	if p.is_on_floor() or not _hop or me.y < _aim.y - 3.5:
		_aim = ev.steer(me, safe)
		_hop = p.is_on_floor() and _aim.y > 0.9
	var to: Vector3 = _aim - me
	var flat := Vector2(to.x, to.z).length()
	if to.y > 0.7 and to.y < 2.7 and flat < 8.6 and p.is_on_floor(): p.want_jump = true
	elif to.y > -0.4 and to.y < 2.7 and flat < 8.6 and flat > 1.0 and not p.is_on_floor() and p.velocity.y < -1.0 and p.jumps_left > 0 and me.y > 0.5: p.want_jump = true
	p.move_input = Vector2(to.x, to.z).normalized()
	return true
# Rockfall: down the nearest ramp, and fight at its foot until the roof has stopped (it used to walk out after enemies)
var _ramp := {}
func _shelter(ev) -> bool:
	var me: Vector3 = p.global_position
	if _ramp.is_empty() or me.y > -1.0: _ramp = ev._nearest_ramp(me)
	var foot: Vector3 = _ramp["bottom"]
	var off := Vector2(foot.x - me.x, foot.z - me.z).length()
	if me.y < -4.0 and off < 5.0: return false
	var to: Vector3 = foot if me.y < -1.0 else ev.steer(me, foot)
	p.move_input = Vector2(to.x - me.x, to.z - me.z).normalized()
	var v := Vector2(p.velocity.x, p.velocity.z).length()
	stuck = stuck + 0.016 if v < 1.2 else 0.0
	if stuck > 0.4: stuck = 0.0; p.want_jump = true
	return true
