extends Node
## What makes rounds harder (2026-12-22): swarms, the rules of the omens (main.gd OMENS "run"),
## warning circles and floor waves that anything can use, and enemies
## running down whoever revives a teammate. Loaded by path from main.gd (main.rounds).
## The host runs it; joined screens are told what to show ("rounds" events, on_net).

var main: Node
var t := 0.0            # seconds into this round

func _ready() -> void:
	process_priority = 110   # after prototypes.gd has set this frame's light

func _tell(what: String, args: Array) -> void:
	if Net.is_host():
		Net.event_all("rounds", [what, args])

func on_net(what: String, a: Array) -> void:
	match what:
		"wave":
			_show_wave(a[0], a[1], a[2], a[3], a[4])
		"beam":
			_show_beam(a[0])
		"bit":
			_show_bit(a[0], a[1], a[2], a[3])
		"beams_off":
			beams_off()
		"grown":   # (threat.gd, for the Tab board)
			Player.THREAT.hp_now = a[0]
			Player.THREAT.team_heat = a[1]
		"haven":
			_show_haven(a[0], a[1], a[2], a[3], a[4], a[5])
		"stance":
			for e in get_tree().get_nodes_in_group("enemies"):
				if e.net_id == a[0]:
					e.stance = a[1]
					e.stance_open = a[2]
		"pose":
			for e in get_tree().get_nodes_in_group("enemies"):
				if e.net_id == a[0]:
					e.art_pose(a[1], a[2])
		"marks":
			_swarm_marks(a[0])
		"warn":
			main.warn.on_net(a[0], a[1], a[2])
		"cleared":
			main.warn.show_cleared(a[0], a[1], a[2], a[3])
		"begins":
			main.warn.show_begins(a[0])
		_:
			main.entrance.on_net(what, a)   # intro, intro_votes, intro_end

func _process(delta: float) -> void:
	if main == null or main.player == null or main.scenery == null:
		return
	_tick_dark(delta)
	_tick_edge()
	if Net.is_client() or main.game_over:
		return
	_tick_zones(delta)
	_tick_rips(delta)
	_tick_havens(delta)
	_tick_waves(delta)
	_tick_rage(delta)
	if main.round_active:
		t += delta
		_tick_swarms(delta)
		_tick_rules(delta)
		_next_bar()

## Damage for things no enemy did (quakes, blasts): grows with the round and team like theirs
func hazard(base: float) -> float:
	return base * main._difficulty(false).z * Enemy.team_dmg * Enemy.omen_dmg

## Where hero p will be in `secs`
func ahead(p, secs: float) -> Vector3:
	return p.global_position + Vector3(p.velocity.x, 0, p.velocity.z).limit_length(11.0) * secs

## The floor at pos, on the level y is on: the ground, or y itself in the tunnels and up on the ring
func floor_at(pos: Vector3, y: float) -> Vector3:
	return Vector3(pos.x, main.scenery.ground_y(pos.x, pos.z) if y > -1.0 and y < 5.0 else y, pos.z)

## The same, or the top of what stands there within a man's height or two under `pos` (a log, a cap, a block): a
## circle meant for someone up on it lies at their feet, not hidden underneath (2026-12-29)
func perch_at(pos: Vector3, y: float) -> Vector3:
	var low := floor_at(pos, y)
	if y - low.y < 0.35:
		return low
	var q := PhysicsRayQueryParameters3D.create(Vector3(pos.x, y + 0.8, pos.z), low, 1 | preload("res://ledge.gd").RIM_LAYER)
	var h: Dictionary = main.get_world_3d().direct_space_state.intersect_ray(q)
	return low if h.is_empty() else Vector3(pos.x, (h["position"] as Vector3).y, pos.z)

# ---------------- The bosses' beams (boss_beam.gd, fired by boss_arts.gd) ----------------
const CRYSTAL_FX := preload("res://crystal_fx.gd")
const BEAM := preload("res://boss_beam.gd")
var _beams: Array = []

func beam(o: Dictionary, dmg: float, by) -> void:
	_tell("beam", [o])
	var b = _show_beam(o)
	b.dmg = dmg
	b.by = by

func _show_beam(o: Dictionary):
	var b := BEAM.new()
	b.o = o
	b.main = main
	main.add_child(b)
	_beams = _beams.filter(func(x): return is_instance_valid(x))
	_beams.append(b)
	return b

func beams_off() -> void:
	_tell("beams_off", [])
	for b in _beams:
		if is_instance_valid(b):
			b.queue_free()
	_beams.clear()

# ---------------- Only the light is safe (the Rot King's decree) ----------------
var _havens: Array = []

## After `secs`, everyone within `far` of c who isn't in one of the lights is hurt
func haven(spots: Array, r: float, c: Vector3, far: float, secs: float, dmg: float, col: Color, by) -> void:
	_havens.append({"spots": spots, "r": r, "c": c, "far": far, "t": secs, "dmg": dmg, "col": col, "by": by})
	_show_haven(spots, r, floor_at(c, c.y), far, secs, col)
	_tell("haven", [spots, r, floor_at(c, c.y), far, secs, col])

func _tick_havens(delta: float) -> void:
	for i in range(_havens.size() - 1, -1, -1):
		var h: Dictionary = _havens[i]
		h["t"] -= delta
		if not is_instance_valid(h["by"]) or h["by"].dead:
			_havens.remove_at(i)
			continue
		if h["t"] > 0.0:
			continue
		_havens.remove_at(i)
		Sfx.play("blast", 1.0, 0.75, h["c"])
		Fx.shockwave(main, h["c"] + Vector3(0, 0.2, 0), h["far"], h["col"])
		for p in Player.living(get_tree()):
			p.add_trauma(0.5)
			var at: Vector3 = p.global_position
			if at.y < -1.0 or at.y > 4.0 or Vector2(at.x - h["c"].x, at.z - h["c"].z).length() > h["far"]:
				continue
			Fx.burst(main, at + Vector3(0, 0.4, 0), h["col"], 20, 7.0, 0.16)
			if not h["spots"].any(func(s): return Vector2(at.x - s.x, at.z - s.z).length() < h["r"] + 0.4):
				p.hurt(h["dmg"], h["by"])

const LOOKS := preload("res://ring_looks.gd")
const HAVEN_COL := Color(1.0, 0.86, 0.42)
## Kept for good: made anew each time, the graphics card had to compile them again at every decree
static var _lit: Array = []
static func haven_mats() -> Array:
	if _lit.is_empty():
		for a in [0.22, 0.07]:
			var m := StandardMaterial3D.new()
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			m.albedo_color = Color(HAVEN_COL, a)
			_lit.append(m)
	return _lit

func _show_haven(spots: Array, r: float, c: Vector3, far: float, secs: float, col: Color) -> void:
	var q: bool = Net.quiet   # (each screen draws its own)
	Net.quiet = true
	var burn: MeshInstance3D = ItemKit.zone(far, col, false)   # the whole floor heats up
	main.add_child(burn)
	burn.global_position = c + Vector3(0, 0.05, 0)
	var m: ShaderMaterial = burn.material_override
	var tw := burn.create_tween()
	tw.tween_method(func(k: float): m.set_shader_parameter("grow", k), 0.05, 0.99, secs)
	tw.tween_method(func(k: float): m.set_shader_parameter("fade", k), 1.0, 0.0, 0.2)
	tw.tween_callback(burn.queue_free)
	var mats := haven_mats()
	for s: Vector3 in spots:
		var n := Node3D.new()
		main.add_child(n)
		n.global_position = s
		n.set_meta("map_mark", HAVEN_COL)
		n.add_to_group("proto_marks")   # (minimap.gd)
		LOOKS.beam(n, HAVEN_COL, 16.0)
		var disc := Node3D.new()
		n.add_child(disc)
		for part: Array in [[Gfx.cyl(r, 0.05), mats[0], 0.12], [Gfx.cyl(r, 3.2), mats[1], 1.6]]:   # a lit floor, and light standing on it
			var mi := MeshInstance3D.new()
			mi.mesh = part[0]
			mi.material_override = part[1]
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.position.y = part[2]
			disc.add_child(mi)
		var t2 := n.create_tween()
		t2.tween_property(disc, "scale", Vector3.ONE, 0.25).from(Vector3(0.1, 1, 0.1))
		t2.tween_interval(maxf(secs - 0.05, 0.1))
		t2.tween_callback(n.queue_free)
	Net.quiet = q

# ---------------- Warning circles and waves ----------------
var _zones: Array = []
const POOL_TICK := 0.5

## A circle shows at `at`; after `delay` s whoever stands in it is hurt. o: col, by (the enemy),
## pool (seconds it stays and burns), dps
func zone(at: Vector3, r: float, delay: float, dmg: float, o: Dictionary = {}) -> void:
	if absf(at.x) > Scenery.ARENA - 1.0 or absf(at.z) > Scenery.ARENA - 1.0 or _zones.size() > 150:
		return
	var spot := perch_at(at, at.y)
	Fx.warn(main, spot, r, o.get("col", Color(1.0, 0.4, 0.2)), delay)
	_zones.append({"at": spot, "r": r, "t": delay, "dmg": dmg, "o": o, "pool": false, "tick": 0.0, "who": _whose(o.get("by"))})
	if o.get("bit", "") != "":
		_tell("bit", [o["bit"], spot, r, delay])
		_show_bit(o["bit"], spot, r, delay)

## The ground tears open from `from` along `way` (Fx.rip): after `secs` it breaks up, nearest first, and whoever stands on
## the line then is hurt and thrown up. o as for zone(); o.spread: glowing rot wells up along it and stays this long
var _rips: Array = []
func rip(from: Vector3, way: Vector3, far: float, wide: float, secs: float, dmg: float, o: Dictionary = {}) -> void:
	way = (way * Vector3(1, 0, 1)).normalized()
	if way == Vector3.ZERO or _rips.size() > 24:
		return
	var at := floor_at(from, from.y)
	Fx.rip(main, at, way, far, wide, o.get("col", Color(1.0, 0.5, 0.2)), secs, float(o.get("spread", 0.0)))
	_rips.append({"at": at, "way": way, "far": far, "wide": wide, "t": -secs, "dmg": dmg, "o": o, "hit": {}, "tick": 0.5, "who": _whose(o.get("by"))})

func _tick_rips(delta: float) -> void:
	for i in range(_rips.size() - 1, -1, -1):
		var z: Dictionary = _rips[i]
		var was: float = z["t"]
		z["t"] += delta
		if z["t"] < 0.0:
			continue
		if was < 0.0:
			Sfx.play("quake", -6.0, 1.15, z["at"])
		var o: Dictionary = z["o"]
		var by = o.get("by")
		if by != null and not is_instance_valid(by):
			by = null
		var run: float = clampf(z["t"] / Fx.RIP_BREAK, 0.0, 1.0) * z["far"]
		for p in Player.living(get_tree()):
			var off: Vector3 = p.global_position - z["at"]
			var along := Vector2(off.x, off.z).dot(Vector2(z["way"].x, z["way"].z))
			var side := absf(off.x * z["way"].z - off.z * z["way"].x)
			if along > run and along - run < 3.0 and side < 4.0:
				p.add_trauma(0.06)
			if o.has("spread") and z["tick"] <= 0.0 and z["t"] > Fx.RIP_BREAK * 1.6 and along > 0.5 and along < z["far"] * 0.97 and side < z["wide"] * 0.85 and absf(off.y) < 1.0:
				p.hurt(o.get("dps", 6.0) * POOL_TICK, null, z["who"])
			if z["hit"].has(p) or z["t"] > Fx.RIP_BREAK + 0.15 or along < -0.3 or along > run or run - along > z["far"] * 0.45 or side > z["wide"] * 0.94 or absf(off.y) > 1.5:
				continue
			z["hit"][p] = true
			p.add_trauma(0.35)
			p.hurt(z["dmg"], by, z["who"])
		z["tick"] = POOL_TICK if z["tick"] <= 0.0 else z["tick"] - delta
		if z["t"] > Fx.RIP_BREAK + 0.15 + float(o.get("spread", 0.0)):
			_rips.remove_at(i)

## What comes up out of a circle when it goes off (crystal_fx.gd): a hand of bone, a row of crystals
func _show_bit(id: String, at: Vector3, r: float, delay: float) -> void:
	var tw := create_tween()
	tw.tween_interval(maxf(delay - 0.05, 0.01))
	tw.tween_callback(CRYSTAL_FX.grow.bind(id, at, r * (0.62 if id == "ridge" else 0.72), randf() * TAU, 0.08, 0.7 if id == "ridge" else 0.28))

var _zone_snd := 0.0
func _tick_zones(delta: float) -> void:
	_zone_snd -= delta
	for i in range(_zones.size() - 1, -1, -1):
		var z: Dictionary = _zones[i]
		z["t"] -= delta
		if z["pool"]:
			z["tick"] -= delta
			if z["tick"] <= 0.0:
				z["tick"] = POOL_TICK
				_hurt_in(z, z["o"].get("dps", 6.0) * POOL_TICK, null)
			if z["t"] <= 0.0:
				_zones.remove_at(i)
			continue
		if z["t"] > 0.0:
			continue
		var col: Color = z["o"].get("col", Color(1.0, 0.4, 0.2))
		Fx.burst(main, z["at"] + Vector3(0, 0.4, 0), col, 14, 6.0, 0.14)
		if _zone_snd <= 0.0:
			_zone_snd = 0.09
			Sfx.play("blast", -7.0, 1.0, z["at"])
		var by = z["o"].get("by")
		_hurt_in(z, z["dmg"], by if by != null and is_instance_valid(by) else null)
		if z["o"].has("pool"):
			z["pool"] = true
			z["t"] = float(z["o"]["pool"])
			Fx.warn(main, z["at"], z["r"], col.darkened(0.35), z["t"])
		else:
			_zones.remove_at(i)

## Whose blow it was, for the end screen: whoever made it may be dead by the time it lands
func _whose(by) -> String:
	return by.called() if is_instance_valid(by) and by is Enemy else ""

func _hurt_in(z: Dictionary, dmg: float, by) -> void:
	for p in Player.living(get_tree()):
		var off: Vector3 = p.global_position - z["at"]
		if Vector2(off.x, off.z).length() < z["r"] and absf(off.y) < 2.4:
			p.add_trauma(0.25)
			p.hurt(dmg, by, z["who"])

## A ring that runs out along the floor from `at` after `delay` s: jump over it
const WAVE_JUMP := 0.55   # feet higher than this over the floor and it passes under you
var _waves: Array = []
func wave(at: Vector3, speed: float, reach: float, dmg: float, delay: float, col: Color, by = null) -> void:
	var spot := floor_at(at, at.y)
	_waves.append({"at": spot, "r": -speed * delay, "speed": speed, "reach": reach, "dmg": dmg, "by": by, "hit": [], "who": _whose(by)})
	_show_wave(spot, speed, reach, delay, col)
	_tell("wave", [spot, speed, reach, delay, col])

func _tick_waves(delta: float) -> void:
	for i in range(_waves.size() - 1, -1, -1):
		var w: Dictionary = _waves[i]
		var was: float = w["r"]
		w["r"] += w["speed"] * delta
		if w["r"] > w["reach"]:
			_waves.remove_at(i)
			continue
		if w["r"] <= 0.0:
			continue
		for p in Player.living(get_tree()):
			var off: Vector3 = p.global_position - w["at"]
			var d := Vector2(off.x, off.z).length()
			if w["hit"].has(p) or d < was - 0.35 or d > w["r"] + 0.35:
				continue
			var up: float = p.global_position.y - floor_at(p.global_position, w["at"].y).y
			if up > -1.0 and up < WAVE_JUMP:
				w["hit"].append(p)
				p.add_trauma(0.3)
				p.hurt(w["dmg"], w["by"] if w["by"] != null and is_instance_valid(w["by"]) else null, w["who"])

static var _wave_mesh: TorusMesh
func _show_wave(at: Vector3, speed: float, reach: float, delay: float, col: Color) -> void:
	if _wave_mesh == null:
		_wave_mesh = TorusMesh.new()
		_wave_mesh.inner_radius = 0.95
		_wave_mesh.outer_radius = 1.0
		_wave_mesh.rings = 48
		_wave_mesh.ring_segments = 6
	var mi := MeshInstance3D.new()
	mi.mesh = _wave_mesh
	mi.material_override = Gfx.material(col, true)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	main.add_child(mi)
	mi.global_position = at + Vector3(0, 0.15, 0)
	mi.scale = Vector3(0.8, 8.0, 0.8)
	var tw := mi.create_tween()
	tw.tween_interval(maxf(delay, 0.01))
	tw.tween_property(mi, "scale", Vector3(reach, 12.0, reach), reach / speed).from(Vector3(0.05, 12.0, 0.05))
	tw.tween_callback(mi.queue_free)

# ---------------- Swarms ----------------
# A horn, a banner that says from where, circles where they come up: then a big pack of small,
# weak, fast ones pours in. They come on top of the round's own enemies.
const SWARM_FROM := 4            # not before this round
const SWARM_CHANCE := 0.35       # an ordinary round brings one this often...
const SWARM_PER_ROUND := 0.015    # ...and more each round...
const SWARM_CHANCE_MAX := 0.75
const SWARM_TWICE_FROM := 12     # from here often two
const SWARM_SIZE := 22.0         # how many: this...
const SWARM_SIZE_ROUND := 1.8    # ...plus this a round...
const SWARM_SIZE_MAX := 80       # ...up to this...
const SWARM_TEAM := [1.0, 1.3, 1.6, 1.9]       # ...times this for the team (index = heroes - 1)...
const SWARM_TEAM_MAX := 105       # ...and never more than this
const SWARM_ALIVE := [110, 125, 140, 150]      # most enemies alive at once while a swarm pours in
const SWARM_HP := 0.6            # times its kind's health... (2026-12-26: quicker, sharper, and more of them)
const SWARM_POWER := 1.2         # ...and damage
const SWARM_SPEED := {"grunt": 1.8, "hound": 1.15, "bug": 1.35}
const SWARM_RATE := 45.0         # a second, once they come
const SWARM_WARN := 2.0          # horn to first one
const SWARM_GAP := 4.5           # between the packs of a swarm round
const SWARM_COL := Color(1.0, 0.55, 0.15)
const SWARM_NAMES := {"grunt": "THE SMALL ONES", "hound": "THE PACK", "bug": "THE CLOUD"}
var swarm_kind := "grunt"        # a swarm round's kind
var _plan: Array = []            # round seconds when the next ones come
var _must := false               # the round waits for every planned swarm
var _packs: Array = []           # [seconds to go, kind, points, how many left]
var _pour := 0.0

func _pick_kind() -> String:
	var up := Player.living(get_tree()).filter(func(p): return p.global_position.y > 8.0)
	if not up.is_empty() and randf() < 0.6:
		return "bug"   # (someone is up on the ring)
	return ["grunt", "grunt", "hound", "hound", "bug"].pick_random()

func round_started() -> void:
	t = 0.0
	_packs.clear()
	_plan.clear()
	_must = false
	_rising.clear()
	_mark = null
	var r: int = main.round_num
	var quiet: bool = main.round_ev.special()   # (rising rot or rockfall: that's enough)
	if main.round_kind == "swarm":
		_must = true
		for i in 2 + int(r >= 12) + int(main.players.size() >= 3):   # (one on the heels of the other)
			_plan.append(main.warn.SECS + i * SWARM_GAP)
	elif main.has_rule("swarms", true):
		_must = true
		for i in 3 + int(r >= 15):
			_plan.append(main.warn.SECS + 1.0 + i * 10.0)
	elif main.round_kind == "normal" and not quiet and r >= SWARM_FROM and randf() < minf(SWARM_CHANCE + SWARM_PER_ROUND * r, SWARM_CHANCE_MAX):
		_plan.append(randf_range(8.0, 15.0))
		if r >= SWARM_TWICE_FROM and randf() < 0.45:
			_plan.append(_plan[0] + randf_range(14.0, 22.0))

## main._start_round: a swarm round begins
func swarm_round() -> void:
	swarm_kind = _pick_kind()
	main.warn.coming("swarm", {"name": "Swarm: " + SWARM_NAMES[swarm_kind], "line": "", "col": SWARM_COL})

## Small ones announced but not here yet (for the "left" count; joined screens get it with to_spawn)
func coming() -> int:
	var n := _rising.size()
	for pack in _packs:
		n += int(pack[3])
	return n

## Something is still on its way: the round isn't over
func busy() -> bool:
	return not _packs.is_empty() or not _rising.is_empty() or (_must and not _plan.is_empty())

func _tick_swarms(delta: float) -> void:
	var alive := get_tree().get_node_count_in_group("enemies")
	if not _plan.is_empty():
		if _must and alive == 0 and main.to_spawn <= 0:
			_plan[0] = minf(_plan[0], t + 0.5)   # (nobody left: bring it on)
		if t >= _plan[0]:
			_plan.pop_front()
			start_swarm()
	if _packs.is_empty():
		return
	var cap: int = SWARM_ALIVE[clampi(main.players.size(), 1, 4) - 1]
	_pour = minf(_pour + SWARM_RATE * delta, 3.0)
	for pack in _packs:
		pack[0] -= delta
	var turn := 0
	while _pour >= 1.0 and not _packs.is_empty() and alive < cap:
		_pour -= 1.0
		var pack: Array = _packs[turn % _packs.size()]
		if pack[0] > 0.0:
			turn += 1
			if turn >= _packs.size():
				break
			continue
		var at: Vector3 = pack[2][randi() % pack[2].size()]
		small_one(pack[1], at, 3.5)
		alive += 1
		pack[3] -= 1
		if pack[3] <= 0:
			_packs.erase(pack)

## The warning, then the pack
func start_swarm(size: int = 0, kind: String = "") -> void:
	var n: int = main.players.size()
	if kind == "":
		kind = swarm_kind if main.round_kind == "swarm" and randf() < 0.6 else _pick_kind()
	if size <= 0:
		size = mini(int(minf(SWARM_SIZE + SWARM_SIZE_ROUND * main.round_num, SWARM_SIZE_MAX) * SWARM_TEAM[clampi(n, 1, 4) - 1]), SWARM_TEAM_MAX)
	var team := Player.living(get_tree())
	if team.is_empty():
		return
	var ways := randi_range(2, clampi(2 + main.round_num / 7 + (n - 1), 2, 4))
	var a0 := randf() * TAU
	var points: Array = []
	var names: Array = []
	for i in ways:
		var c: Vector3 = team[i % team.size()].global_position
		var p := _swarm_point(c, a0 + i * TAU / ways)
		points.append(p)
		var side := _side_name(p - c)
		if not side in names:
			names.append(side)
	_packs.append([SWARM_WARN, kind, points, size])
	Sfx.play("howl_long", 0.0, 0.8)
	Sfx.play("boss_roar", -8.0, 0.6)
	for p in points:
		Fx.warn(main, p, 4.0, SWARM_COL, SWARM_WARN + 0.6)
	_swarm_marks(points)
	_tell("marks", [points])
	if main.round_kind != "normal" or main.has_rule("swarms"):   # (its sign has said so: the minimap shows from where)
		return
	var said: String = "every side" if names.size() > 3 else "the " + (names[0] if names.size() == 1 else ", ".join(names.slice(0, -1)) + " and " + names[-1])
	main._banner("SWARM\nFrom " + said, 2.8)

func _side_name(d: Vector3) -> String:   # (north is -z, as on the minimap)
	if absf(d.x) > absf(d.z):
		return "east" if d.x > 0.0 else "west"
	return "south" if d.z > 0.0 else "north"

func _swarm_point(c: Vector3, a: float) -> Vector3:
	for i in 40:
		var b := a + randf_range(-0.12, 0.12) * i * 0.6
		var r := randf_range(20.0, 28.0)
		var p := Vector3(clampf(c.x + cos(b) * r, -Scenery.FLOOR + 5.0, Scenery.FLOOR - 5.0), 0.0,
			clampf(c.z + sin(b) * r, -Scenery.FLOOR + 5.0, Scenery.FLOOR - 5.0))
		if main._room_to_stand(p, true) and main._clear_of_heroes(p, 13.0) and main._spot_is_clear(p, 1.6):
			return floor_at(p, 0.0)
	return floor_at(Vector3(clampf(c.x, -40.0, 40.0), 0.0, clampf(c.z + (30.0 if c.z < 0.0 else -30.0), -40.0, 40.0)), 0.0)

## One small one near `at`
func small_one(kind: String, at: Vector3, spread: float) -> Enemy:
	var p := at
	for i in 6:
		var q := at + Vector3(randf_range(-spread, spread), 0.0, randf_range(-spread, spread))
		if main._room_to_stand(q, false) and main._spot_is_clear(q, 0.8):
			p = q
			break
	var e: Enemy = main._spawn_enemy(kind, 0, floor_at(p, at.y) + Vector3(0, 0.3, 0), "swarm")
	if e != null:
		e.pays = false   # on top of the round's count: no loot, no experience
	return e

## A boss or mini boss calls some to its side
func call_small(at: Vector3, n: int) -> void:
	var cap: int = SWARM_ALIVE[clampi(main.players.size(), 1, 4) - 1]
	Sfx.play("summon", -7.0, 1.0, at)
	Fx.shockwave(main, at + Vector3(0, 0.1, 0), 4.0, SWARM_COL)
	for i in n:
		if get_tree().get_node_count_in_group("enemies") < cap:
			small_one("hound" if i % 3 == 2 else "grunt", floor_at(at, at.y), 4.0)

## Minimap marks where a swarm comes from (every screen)
func _swarm_marks(points: Array) -> void:
	for p in points:
		var n := Node3D.new()
		main.add_child(n)
		n.global_position = p
		n.set_meta("map_mark", SWARM_COL)
		n.add_to_group("proto_marks")   # (minimap.gd)
		var tw := n.create_tween()
		tw.tween_interval(6.0)
		tw.tween_callback(n.queue_free)

# ---------------- Omen rules ----------------
const BLAST_R := 2.3
const BLAST_DMG := 11.0
const QUAKE_EVERY := [2.4, 2.0, 1.7, 1.5]   # by heroes; each time one circle ahead of each hero and one beside
const QUAKE_R := 2.6
const QUAKE_DMG := 13.0
const RISE_CHANCE := 0.45
const RISE_HP := 0.5
const MARK_SECS := 9.0
const CURSE_COL := Color(0.72, 0.3, 1.0)
var _rising: Array = []      # [seconds, kind, where]
var _quake := 3.0
var _mark = null             # Marked: who
var _mark_t := 0.0
var _mark_beat := 0.0

## enemy.gd die()
func enemy_died(e) -> void:
	if Net.is_client() or not main.round_active or e.rank == 2 or e.is_boss():
		return
	var small: bool = e.variant == "swarm"
	var at: Vector3 = e.global_position
	if main.has_rule("burst") and not e.flyer() and (not small or randf() < 0.3):
		zone(at, BLAST_R, 0.85, hazard(BLAST_DMG), {"col": Color(1.0, 0.42, 0.12)})
	if small or e.variant == "risen" or e.flyer() or e.affix == Enemy.SPLITLING:
		return
	if main.has_rule("split"):
		for i in 2:
			small_one.call_deferred(e.kind if e.kind in SWARM_SPEED else "grunt", at, 1.2)
	if main.has_rule("rise") and randf() < RISE_CHANCE:
		_rising.append([1.7, e.kind, at])
		Fx.warn(main, floor_at(at, at.y), 1.0, Color(0.5, 1.0, 0.55), 1.7)

func _tick_rules(delta: float) -> void:
	for i in range(_rising.size() - 1, -1, -1):
		_rising[i][0] -= delta
		if _rising[i][0] <= 0.0:
			var up: Array = _rising[i]
			_rising.remove_at(i)
			var e: Enemy = main._spawn_enemy(up[1], 0, floor_at(up[2], up[2].y) + Vector3(0, 0.3, 0), "risen")
			if e != null:
				e.pays = false
				e.hp *= RISE_HP
				e.max_hp = e.hp
				Sfx.play("erupt", -10.0, 1.15, e.global_position)
	if main.has_rule("quake"):
		_quake -= delta
		if _quake <= 0.0:
			_quake = QUAKE_EVERY[clampi(main.players.size(), 1, 4) - 1]
			for p in Player.living(get_tree()):
				var a := randf() * TAU
				zone(ahead(p, 0.8), QUAKE_R, 1.1, hazard(QUAKE_DMG), {"col": Color(0.95, 0.35, 0.15)})
				zone(p.global_position + Vector3(cos(a), 0, sin(a)) * randf_range(3.5, 7.0), QUAKE_R, 1.3, hazard(QUAKE_DMG), {"col": Color(0.95, 0.35, 0.15)})
	if main.has_rule("silence"):
		for p in main.players:
			if p.ability_cd > 0.0:
				p.ability_cd += delta * 0.45
	if main.has_rule("mark"):
		_tick_mark(delta)

func _tick_mark(delta: float) -> void:
	_mark_t -= delta
	var team := Player.living(get_tree())
	if team.is_empty():
		return
	if _mark == null or not is_instance_valid(_mark) or _mark.is_dead or _mark_t <= 0.0:
		_mark_t = MARK_SECS
		var others := team.filter(func(p): return p != _mark)
		_mark = others.pick_random() if not others.is_empty() else team[0]
		Fx.popup(main, _mark.global_position + Vector3(0, 2.8, 0), "MARKED", CURSE_COL, 72, 0.8)
		Sfx.play("mark", -4.0)
	_mark_beat -= delta
	if _mark_beat > 0.0:
		return
	_mark_beat = 0.6
	Fx.shockwave(main, _mark.global_position + Vector3(0, 0.1, 0), 2.2, CURSE_COL)
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.rage_t <= 0.0:
			e.target = _mark
			e._retarget_t = 1.0
			if team.size() == 1:   # alone they come for you anyway: so they come faster
				e.rage_t = 0.35

## A mini boss with the health bar died and another still stands: it gets the bar
func _next_bar() -> void:
	if main.round_kind == "boss" or (main.boss != null and is_instance_valid(main.boss) and not main.boss.dead):
		return
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.rank == 2 and not e.dead:
			main.boss = e
			main.boss_title = e.title
			return

# ---------------- Going for a reviver (co-op) ----------------
# While a hero stands on a downed teammate, everything near turns on them and sprints
# (Enemy.rage_t, RAGE_SPEED). It lets go within half a second of the revive ending.
const RAGE_RANGE := 26.0
const RAGE_HOLD := 0.45
const RAGE_COL := Color(1.0, 0.12, 0.1)
var _revivers := {}     # hero -> [seconds since last seen reviving, look-round timer, ring timer]

func reviving(p, _delta: float) -> void:
	if not _revivers.has(p):
		_revivers[p] = [0.0, 0.0, 0.0]
		Sfx.play("howl_long", -3.0, 0.9)
		var line := "They're coming for you!"
		if p.is_local:
			main._banner_local(line, 1.6)
		elif main.is_remote(p):
			Net.event_to(p.net_peer, "banner", [line, 1.6])
	_revivers[p][0] = 0.0
	p.saving = 0.3   # (they hold out better meanwhile: player.gd hurt)

func _tick_rage(delta: float) -> void:
	for p in _revivers.keys():
		if not is_instance_valid(p):
			_revivers.erase(p)
			continue
		var R: Array = _revivers[p]
		R[0] += delta
		if R[0] > 0.25 or p.is_dead:
			_revivers.erase(p)
			continue
		R[2] -= delta
		if R[2] <= 0.0:
			R[2] = 0.8
			Fx.shockwave(main, p.global_position + Vector3(0, 0.1, 0), 3.0, RAGE_COL)
		R[1] -= delta
		if R[1] > 0.0:
			continue
		R[1] = 0.2
		var shown := 0
		for e in get_tree().get_nodes_in_group("enemies"):
			if e.dead or e.global_position.distance_to(p.global_position) > RAGE_RANGE:
				continue
			if e.rage_t > 0.0 and e.target != p and is_instance_valid(e.target) and _revivers.has(e.target):
				continue   # (already after another reviver)
			if e.rage_t <= 0.0 and shown < 8:
				shown += 1
				Fx.popup(main, e.global_position + Vector3(0, e.center_y * 2.0 + 0.6, 0), "!", RAGE_COL, 90, 0.2)
			e.target = p
			e._retarget_t = RAGE_HOLD
			e.rage_t = RAGE_HOLD

# ---------------- The dark, and the list under the minimap (every screen) ----------------
const DARK_FOG := 0.075       # fog density in the dark
const DARK_LIGHT := 0.35      # times the light that's there
var _dark := 0.0
func _tick_dark(delta: float) -> void:
	var was := _dark
	_dark = move_toward(_dark, 1.0 if main.has_rule("dark") else 0.0, delta / 2.0)
	if _dark <= 0.0 and was <= 0.0:
		return
	var sc = main.scenery
	if sc.env == null or sc._base.is_empty():
		return
	sc.set_sky("dim", _dark * 0.93)
	if main.proto.look() == 0 or was > 0.0 and _dark <= 0.0:   # (the looks set the light afresh every frame, the plain one doesn't)
		var d: float = sc.daylight
		sc.daylight = -1.0
		sc.set_daylight(d)
		if _dark <= 0.0:
			return
	sc.env.fog_density = lerpf(sc.env.fog_density, maxf(DARK_FOG, sc.env.fog_density), _dark)
	sc.env.fog_light_color = sc.env.fog_light_color.lerp(Color(0.01, 0.012, 0.02), _dark)
	sc.env.ambient_light_energy *= lerpf(1.0, DARK_LIGHT, _dark)
	sc.key_light.light_energy *= lerpf(1.0, DARK_LIGHT, _dark)

var _edge: TextureRect       # purple rim of the screen while cursed (the list itself: round_warn.gd)
func _tick_edge() -> void:
	if main.hud == null:
		return
	var cursed: bool = main.omens.keys().any(func(n): return main.OMENS[n].has("curse") and not n in main.omens_wait)
	if _edge == null:
		if not cursed:
			return
		_edge = TextureRect.new()
		var g := Gradient.new()
		g.offsets = [0.0, 0.72, 1.0]
		g.colors = [Color(0.5, 0.1, 0.9, 0.0), Color(0.5, 0.1, 0.9, 0.0), Color(0.45, 0.08, 0.85, 0.6)]
		var gt := GradientTexture2D.new()
		gt.gradient = g
		gt.fill = GradientTexture2D.FILL_RADIAL
		gt.fill_from = Vector2(0.5, 0.5)
		gt.fill_to = Vector2(1.0, 0.5)
		_edge.texture = gt
		_edge.stretch_mode = TextureRect.STRETCH_SCALE
		_edge.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		main.hud.root.add_child(_edge)
		main.hud.root.move_child(_edge, 0)
		_edge.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_edge.visible = cursed
