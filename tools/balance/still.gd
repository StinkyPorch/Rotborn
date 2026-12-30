extends SceneTree
# A hero stands still: what bites, how hard, and why swings miss. CASES="hero:build:foe@round:place:team ..."
# build par|behind|user|bare ; foe normal|grunt|hound|bug|alpha|brute|boss ; place floor|h<lo>-<hi>|name:<part>|ledge
const BOSSES := ["boss", "boss2", "boss3", "king"]
var list := Array(OS.get_environment("CASES").split(" ", false))
var SEED := int(OS.get_environment("SEED")) if OS.get_environment("SEED") != "" else 1
var SECS := float(OS.get_environment("SECS")) if OS.get_environment("SECS") != "" else 45.0
var WHY := OS.get_environment("WHY") != ""
var m; var p; var hs := []
var c: PackedStringArray; var foe := ""; var rnd := 5; var wait := 0; var t := 0.0; var t0 := -1.0
var lost := 0.0; var healed := 0.0; var last := 0.0; var died := -1.0; var by := {}; var n_by := {}; var seen_foe := -1.0; var died_foe := -1.0; var lost_foe := 0.0; var hits_foe := 0
var started := 0; var landed := 0; var miss := {}; var prev := {}; var pv := {}
var spot := Vector3.ZERO; var what := "floor"; var settle := 0.0; var near := 0.0; var nn := 0; var best := 0.0; var mind := 0; var hot := []
var last_inv := 0.0; var mxa := 0
func _initialize(): AudioServer.set_bus_mute(0, true); _next()
func _next():
	if list.is_empty(): quit(); return
	c = String(list.pop_front()).split(":"); foe = c[2].split("@")[0]; rnd = int(c[2].split("@")[1])
	Engine.set_meta("dev_opts", {"round": rnd, "map": "caverns"}); Engine.set_meta("dev_args_read", true); Engine.set_meta("skip_title", true)
	seed(SEED); m = null; wait = 0; change_scene_to_file("res://main.tscn")
func _build(h, how):
	for sg in ["leveled_up", "bonus_picked", "damaged", "died"]:
		for cn in h.get_signal_connection_list(sg): h.disconnect(sg, cn["callable"])
	h.is_local = false
	var Th = h.THREAT; Th.round_num = rnd
	if how == "user":
		for want in ["Giant slayer", "Leech moss", "Long reach", "Thick hide"]:
			for pool in [m._upgrade_pool(h), m._milestone_pool(h)]:
				for u in pool:
					if u["name"].begins_with(want): u["apply"].call(); break
	elif how in ["rnd", "def"]:
		for i in int(0.9 * rnd):
			var kind: String = "relic" if i % 9 == 8 else "milestone" if i % 5 == 4 else "level"
			var n: Array = m._roll_names(kind, h); var best2 = null
			if how == "def":
				for x in n:
					for w in ["Heart of", "Stout", "Thick", "Troll", "Leech", "Second", "Thornhide"]: if String(x).begins_with(w): best2 = x
			if not n.is_empty(): m._apply_pick(h, kind, best2 if best2 != null else n[randi() % n.size()])
	elif how != "bare":
		var goal: float = Th.normal_power(rnd - 1.0) * (0.6 if how == "behind" else 1.0)
		for i in 60:
			if Th.power(h) >= goal: break
			var kind: String = "relic" if i % 9 == 8 else "milestone" if i % 5 == 4 else "level"
			var n: Array = m._roll_names(kind, h)
			if not n.is_empty(): m._apply_pick(h, kind, n[randi() % n.size()])
	h.hp = h.max_hp; h.revives = 0
func _ray(a, b, mask): return m.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, mask))
func _find(place: String):
	if place == "floor":
		what = "floor"
		for i in 400:
			var q := Vector3(randf_range(-25, 25), 0, randf_range(-25, 25)); var g = load("res://nav_grid.gd").current
			if m._spot_is_clear(q, 3.0) and g.is_open(q): return q
		return Vector3(6, 0, 6)
	var lo := 0.4; var hi := 9.0; var want := ""
	if place.begins_with("h"): lo = float(place.substr(1).split("-")[0]); hi = float(place.substr(1).split("-")[1])
	elif place.begins_with("name="): want = place.substr(5)
	elif place == "ledge": lo = 5.0; hi = 14.0
	for i in 60000:
		var L := 52.0 if place == "ledge" else 38.0
		var x := randf_range(-L, L); var z := randf_range(-L, L); var gy: float = m.scenery.ground_y(x, z)
		if gy > 0.3: continue
		var h = _ray(Vector3(x, hi + 0.5, z), Vector3(x, 0.02, z), 1 | (1 << 3))
		if h.is_empty() or h["position"].y < lo or h["position"].y > hi or h["normal"].y < 0.85: continue
		var a: Vector3 = h["position"]
		if not _ray(a + Vector3(0, 0.1, 0), a + Vector3(0, 2.3, 0), 1 | (1 << 3)).is_empty(): continue
		var flat := true
		for o in [Vector3(.45, 0, 0), Vector3(-.45, 0, 0), Vector3(0, 0, .45), Vector3(0, 0, -.45)]:
			var k = _ray(a + o + Vector3(0, .6, 0), a + o - Vector3(0, .4, 0), 1 | (1 << 3))
			if k.is_empty(): flat = false
		if not flat: continue
		for s in m.scenery.find_children("*", "Node3D", false, false):
			if "pads" in s and "cannons" in s:
				for q in s.pads + s.cannons: if Vector2(q["pos"].x - x, q["pos"].z - z).length() < 2.2: flat = false
			if "spins" in s and "vents" in s:
				for q in s.spins + s.vents: if Vector2(q["pos"].x - x, q["pos"].z - z).length() < 2.6: flat = false
		if not flat: continue
		what = _name_at(a)
		if want != "" and not what.contains(want): continue
		return a
	return null
func _name_at(a: Vector3) -> String:   # the smallest mesh whose box holds the spot
	var b := ""; var bv := INF
	for mi in m.scenery.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null: continue
		var ab: AABB = (mi.global_transform * mi.mesh.get_aabb()).grow(0.15)
		if ab.has_point(a) and ab.get_volume() < bv and maxf(ab.size.x, ab.size.z) > 0.7: bv = ab.get_volume(); b = str(mi.name) + "/" + str(mi.mesh.resource_name)
	return "%s@%.1f" % [b if b != "" else "?", a.y]
func _begin():
	m = current_scene
	seed(SEED * 1000 + rnd)
	if m.player.hero_id != c[0]: m.swap_local_hero(c[0])
	p = m.player; hs = [p]
	for i in range(1, int(c[4])):
		var b = m._add_hero(false, ["delver", "bulwark", "witch"][i - 1]); hs.append(b)
	for h in hs: _build(h, c[1])
	var at = _find(c[3])
	if at == null: print("Q|%s|no such place" % ":".join(c)); m = null; _next.call_deferred(); return
	spot = at
	for i in hs.size(): hs[i].place_at(spot + Vector3(1.6 * i if c[3] == "floor" else 0.0, 0.15, 0)); hs[i].velocity = Vector3.ZERO
	p.damaged.connect(_hurt)
	if BOSSES.has(foe): m.dev_force_kind = foe
	elif foe == "alpha": m.dev_force_kind = "hounds"; m._mini_bag = ["alpha"]
	elif foe in ["grunt", "hound", "bug"]: m.dev_force_kind = "swarm"
	else: m.dev_force_kind = "normal"
	m.intermission = 0.3; t = 0.0; t0 = -1.0; lost = 0.0; healed = 0.0; died = -1.0; by = {}; n_by = {}; seen_foe = -1.0; died_foe = -1.0; lost_foe = 0.0; hits_foe = 0; hot = []
	started = 0; landed = 0; miss = {}; prev = {}; pv = {}; near = 0.0; nn = 0; best = 0.0; last = p.hp; mind = 0
func _hurt():
	var d: float = last - p.hp
	if d <= 0.0: return
	lost += d; best = maxf(best, d); hot.append([t, d]); last = p.hp
	var fn := "?"
	for f in get_stack():
		if not "player.gd" in f["source"] and not "still.gd" in f["source"]: fn = f["function"]; break
	var w = null; var wd := 1.2
	for e in get_nodes_in_group("enemies"):
		if e.global_position.distance_to(p.struck_from) < 0.05: w = e; break
	var k: String = (("%s%s" % [e_name(w), ""]) if w != null else "ground") + "/" + fn
	by[k] = by.get(k, 0.0) + d; n_by[k] = n_by.get(k, 0) + 1
	if w != null and (w.rank == 2 or w.is_boss()):
		lost_foe += d; hits_foe += 1
	if t0 < 0.0: t0 = t
func e_name(e): return (e.variant + "_" if e.variant != "" else "") + e.kind + (["", "+", ""][e.rank])
func _physics_process(delta):
	if m == null:
		wait += 1
		if wait > 8 and current_scene != null and current_scene.get("proto") != null and current_scene.player != null and load("res://nav_grid.gd").current != null: _begin()
		return false
	if not is_instance_valid(p) or not p.is_inside_tree(): return false
	if m.menus.is_open(): m.menus.resume()
	if not m.round_active:
		if t > 3.0: _done("cleared"); return false
		m.intermission = minf(m.intermission, 0.3); last = p.hp; return false
	if foe in ["grunt", "hound", "bug"]:
		m.rounds.swarm_kind = foe
		for k in m.rounds._packs: k[1] = foe
	t += delta
	if p.hp > last: healed += p.hp - last
	elif p.hp < last: lost += last - p.hp; by["other"] = by.get("other", 0.0) + last - p.hp
	if died < 0.0 and lost - healed >= p.max_hp: died = t; mind = started
	for h in hs: h.is_dead = false; h.hp = h.max_hp * 0.7
	last = p.hp
	if c[3] != "floor" and p.global_position.distance_to(spot) > 2.5 and int(t * 60) % 30 == 0: p.place_at(spot + Vector3(0, 0.15, 0))
	var close := 0
	for e in get_nodes_in_group("enemies"):
		if e.dead or not e._prepped: continue
		if (e.rank == 2 or e.is_boss()) and seen_foe < 0.0: seen_foe = t
		if e.global_position.distance_to(p.global_position) < 3.0: close += 1
		if e.target != p: continue
		var was: float = prev.get(e, 0.0); var now: float = e._swing_t
		if e.kind == "bug": now = e._dive
		if now > 0.0 and was <= 0.0: started += 1
		elif now <= 0.0 and was > 0.0:
			var d := Vector2(e.global_position.x - p.global_position.x, e.global_position.z - p.global_position.z).length(); var dy: float = p.global_position.y - e.global_position.y
			var rs := "landed"
			if e.kind == "bug":
				if e._retreat < 1.0: rs = "dive timed out"
				elif p._covered < Engine.get_physics_frames() - 2: rs = "covered"
			elif d > e.attack_range * 1.15: rs = "range"
			elif (dy >= 2.3 or dy <= -1.6): rs = "height"
			elif p._covered < Engine.get_physics_frames() - 2: rs = "covered"
			if OS.get_environment("DBG") != "" and rs == "height" and randf() < 0.05: print("H d%.2f dy%.2f climb %s hang %s i %d of %d leap %s vel %s r%.2f" % [d, dy, e.climbing, e._climb_hang, e._climb_i, e._climb_pts.size(), e._climb_leap, e.velocity.snapped(Vector3.ONE * .1), e.attack_range])
			miss[rs] = miss.get(rs, 0) + 1
		prev[e] = now
	if OS.get_environment("DBG") != "" and int(t * 60) % 180 == 0:
		for e in get_nodes_in_group("enemies").slice(0, 7): print("E ", p.global_position.snapped(Vector3.ONE * .1), " spot ", spot.snapped(Vector3.ONE * .1), " ", p.is_on_floor(), " ", e.kind, " d%.1f dy%.1f" % [Vector2(e.global_position.x - p.global_position.x, e.global_position.z - p.global_position.z).length(), p.global_position.y - e.global_position.y], " foot ", e._at_foot, " climb ", e.climbing, " hang ", e._climb_hang, " bl ", e.blocked, " stuck ", e._stuck_n, " fl ", e.is_on_floor(), " pts ", e._climb_pts.size(), " vel ", e.velocity.snapped(Vector3.ONE * .1))
	mxa = maxi(mxa, get_nodes_in_group("enemies").size())
	near += close; nn += 1
	if (foe in BOSSES or foe == "alpha") and seen_foe > 0.0 and died_foe < 0.0:
		if not get_nodes_in_group("enemies").any(func(e): return not e.dead and (e.rank == 2 or e.is_boss())): died_foe = t
	if t > SECS or (t0 > 0.0 and t > t0 + 25.0 and not (foe in BOSSES or foe == "alpha")): _done("time")
	return false
func _done(how):
	var w := 0.0   # worst 5 seconds, in healths a second
	for a in hot:
		var s := 0.0
		for b in hot: if b[0] >= a[0] and b[0] < a[0] + 5.0: s += b[1]
		w = maxf(w, s / 5.0 / p.max_hp)
	var Th = p.THREAT
	print("K kills ", p.kills, " spawn left ", m.to_spawn, " t ", t, " alive ", get_nodes_in_group("enemies").size(), " max ", mxa)
	print("Q|%s|%s|%s|hp%.0f taken%.2f heat%.2f pow%.2f%s|first bite %.1f|DEAD AFTER %s|lost %.0f heal %.0f in %.0fs|peak %.2f hp/s|best %.0f|swings %d %s|within3m %.1f|foe hits %d for %.0f%s|%s" % [":".join(c), what, how, p.max_hp, p.dmg_taken, Th.hit(p), Th.power(p) / Th.normal_power(rnd), (" x%.2f bite%.2f" % [Th.sturdy(p), Th.bite(p)]) if Th.has_method("sturdy") else " bite%.2f" % Th.bite(p), t0, ("%.1f" % (died - t0)) if died > 0.0 else "never", lost, healed, t - t0, w, best, started, miss, near / maxi(nn, 1), hits_foe, lost_foe, " (it died %.0f)" % (died_foe - seen_foe) if died_foe > 0.0 else "", _fmt()])
	m = null; p = null; _next.call_deferred()
func _fmt():
	var o := []; var ks := by.keys(); ks.sort_custom(func(a, b): return by[a] > by[b])
	for k in ks.slice(0, 6): o.append("%s %.0f/%d" % [k, by[k], n_by.get(k, 0)])
	return ", ".join(o)
