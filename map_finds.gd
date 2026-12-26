extends Node3D
## A small lasting reason to be on each level (2026-12-23):
##   down    ore veins in the tunnels: a few hold coins each round, all of them during a rockfall
##   ground  blooms: walk through one for a little health and all your stamina; back every round
##   up      clear air (HIGH_Y and higher): your Shift, Ctrl and ability come back half as fast again
## And the puff caps: flat caps lying about the floor that float up on the rising rot (round_events.gd).
## Placed with the map's dice. The host hands things out and says what is ripe and how deep the caps sit.

const Looks := preload("res://ring_looks.gd")
const PUFFS := 9
const PUFF_R := 2.7
const SINK := 0.075           # a cap goes down this fast with someone on it...
const SINK_BACK := 0.2        # ...and up again
const ORE := 7
const ORE_RIPE := 3           # veins with coins in a round
const ORE_COINS := 2          # each, and one more every 10 rounds
const BLOOMS := 6
const BLOOM_HEAL := 0.1       # of full health
const HIGH_Y := 5.5
const CLEAR_AIR := 0.5        # extra cooldown recovery
var sc: Node3D
var puffs: Array = []         # {body, rest, sink}
var things: Array = []        # [node, position, ripe, is ore]
var _round := -1
var _high := {}
var _t := 0.0
var _told := -1

func build(scenery: Node3D) -> void:
	sc = scenery
	for ring in [[4, 24.0, 33.0], [PUFFS - 4, 36.0, 48.0]]:   # spread round the map, near and far
		var off := randf() * TAU
		for k in ring[0]:
			for tries in 24:
				var a: float = off + (k + randf_range(-0.3, 0.3)) * TAU / ring[0]
				var r: float = randf_range(ring[1], ring[2])
				var p := Vector3(clampf(cos(a) * r, -50, 50), 0, clampf(sin(a) * r, -50, 50))
				if sc._is_free(p, PUFF_R * 0.8) and sc.ground_y(p.x, p.z) < 0.05:
					_puff(p)
					break
	for tries in 80:
		if things.size() >= BLOOMS:
			break
		var p := Vector3(randf_range(-46, 46), 0, randf_range(-46, 46))
		if sc._is_free(p, 1.4) and not things.any(func(b): return b[1].distance_to(p) < 22.0):
			p.y = sc.ground_y(p.x, p.z)
			_thing(p, false)
			sc._reserve(p, 1.4, false)
	var tn = sc.tunnels
	if tn != null and not tn.cells.is_empty():
		var cells: Array = tn.cells.keys().filter(func(c): return tn.cells[c]["ramp"] < 0)
		var step := maxf(cells.size() / float(ORE), 1.0)
		for k in mini(ORE, cells.size()):
			var c: Vector2i = cells[int(k * step)]
			for dv: Vector2i in tn.DIRS:
				if not tn.cells.has(c + dv):   # against a wall
					_thing(tn._center(c, -tn.DEPTH) + Vector3(dv.x, 0, dv.y) * 1.35, true)
					break

func _puff(p: Vector3) -> void:
	var b := AnimatableBody3D.new()
	b.sync_to_physics = true
	b.position = p   # (before it goes in: set later, it stays at the middle of the map while the game is paused, on the title hero)
	add_child(b)
	Looks.puff(b)
	var cs := CollisionShape3D.new()
	var cy := CylinderShape3D.new()
	cy.radius = PUFF_R * 0.9
	cy.height = 0.42
	cs.shape = cy
	cs.position.y = 0.2
	for m in b.find_children("*", "MeshInstance3D", true, false):   # the dome you see (2026-12-26: you sank in up to the shins)
		var hull: ConvexPolygonShape3D = m.mesh.create_convex_shape(true, false)
		if hull != null and m.mesh is ArrayMesh:
			cs.shape = hull
			cs.transform = m.transform
			break
	b.add_child(cs)
	puffs.append({"body": b, "rest": p.y, "sink": 0.0})
	sc._reserve(p, PUFF_R, true)

func _thing(p: Vector3, is_ore: bool) -> void:
	var n := Node3D.new()
	add_child(n)
	n.position = p
	if is_ore:
		Looks.ore(n)
	else:
		Looks.bloom(n)
	n.visible = not is_ore
	things.append([n, p, not is_ore, is_ore])

# ---------------- Puff caps ----------------
## The rot is at `level` now: float the caps on it. The host lets the loaded ones settle.
func float_to(level: float, delta: float) -> void:
	for f in puffs:
		var b: AnimatableBody3D = f["body"]
		if not Net.is_client():
			var on := false
			for p in Player.living(get_tree()):
				var d: Vector3 = p.global_position - b.global_position
				on = on or (d.y > -0.3 and d.y < 1.6 and Vector2(d.x, d.z).length() < PUFF_R)
			f["sink"] = clampf(f["sink"] + (SINK if on else -SINK_BACK) * delta, 0.0, 0.9)
		b.position.y = maxf(f["rest"], level + 0.12 - f["sink"])

func sinks() -> PackedFloat32Array:
	return PackedFloat32Array(puffs.map(func(f): return f["sink"]))

func set_sinks(a: PackedFloat32Array) -> void:
	for i in mini(a.size(), puffs.size()):
		puffs[i]["sink"] = a[i]

func puff_tops() -> Array:
	return puffs.filter(func(f): return f["sink"] < 0.5).map(func(f): return f["body"].global_position + Vector3(0, 0.45, 0))

# ---------------- Ore and blooms ----------------
## Host: a new round's blooms and ore (every vein, when the roof comes down)
func ripen(all_ore: bool) -> void:
	var ore: Array = range(things.size()).filter(func(i): return things[i][3])
	ore.shuffle()
	var some: Array = ore if all_ore else ore.slice(0, ORE_RIPE)
	for i in things.size():
		things[i][2] = not things[i][3] or i in some
	_show()

func _mask() -> int:
	var m := 0
	for i in things.size():
		m |= int(things[i][2]) << i
	return m

func _show() -> void:
	for o in things:
		o[0].visible = o[2]
	if Net.is_host() and _mask() != _told:
		_told = _mask()
		Net.event_all("finds", [_told])

func catch_up(id: int) -> void:
	Net.event_to(id, "finds", [_mask()])

func on_net(mask: int) -> void:
	for i in things.size():
		things[i][2] = mask & (1 << i) != 0
	_show()

func _physics_process(delta: float) -> void:
	var main = sc.get_parent()
	if main == null or main.get("player") == null:
		return
	for p in Player.living(get_tree()):   # clear air: each screen for the hero it moves, the host for abilities
		var up: bool = p.global_position.y > HIGH_Y and (absf(p.velocity.y) < 0.5 if p.net_puppet else p.is_on_floor())
		var id: int = p.get_instance_id()
		var was: float = _high.get(id, 0.0)
		_high[id] = minf(was + delta, 3.0) if up else maxf(was - delta * 0.4, 0.0)   # (lasts a few seconds after)
		if _high[id] <= 0.3:
			continue
		if was <= 0.3 and p.is_local:
			_popup_here(main, p.global_position + Vector3(0, 2.4, 0), "Clear air: moves come back faster")
		for i in 2:
			p.moves.cd[i] = maxf(0.0, p.moves.cd[i] - CLEAR_AIR * delta)
			p.moves._h_cd[i] = maxf(0.0, p.moves._h_cd[i] - CLEAR_AIR * delta)
		if not Net.is_client():
			p.ability_cd = maxf(0.0, p.ability_cd - CLEAR_AIR * delta)
	if Net.is_client():
		return
	if main.round_num != _round:
		_round = main.round_num
		ripen(false)
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.1
	for p in Player.living(get_tree()):
		for o in things:
			if o[2] and o[1].distance_to(p.global_position) < 1.8:
				o[2] = false
				_show()
				if o[3]:
					_take_ore(main, o[1])
				else:
					_take_bloom(main, p, o[1])

## Only on this screen
func _popup_here(main, at: Vector3, text: String) -> void:
	var q: bool = Net.quiet
	Net.quiet = true
	Fx.popup(main, at, text, Color(0.7, 1.0, 0.95), 30, 0.6)
	Net.quiet = q

func _take_ore(main, at: Vector3) -> void:
	for k in ORE_COINS + int(main.round_num / 10.0):
		main._spawn_pickup("coin", at + Vector3(randf_range(-0.6, 0.6), 1.0, randf_range(-0.6, 0.6)))
	Fx.burst(main, at + Vector3(0, 0.8, 0), Color(1.0, 0.8, 0.3), 16, 5.0, 0.1)
	Sfx.play("hit", -2.0, 1.5)

func _take_bloom(main, p, at: Vector3) -> void:
	p.hp = minf(p.max_hp, p.hp + p.max_hp * BLOOM_HEAL)
	p.stamina = p.STAMINA_MAX
	if main.is_remote(p):   # (their screen keeps their stamina)
		Net.event_to(p.net_peer, "event", ["breath", []])
	Fx.burst(main, at + Vector3(0, 0.8, 0), Color(1.0, 0.5, 0.7), 18, 4.0, 0.12)
	Fx.popup(main, at + Vector3(0, 2.0, 0), "+%d" % roundi(p.max_hp * BLOOM_HEAL), Color(1.0, 0.6, 0.75), 40)
	Sfx.play("powerup", -6.0)
