extends Node3D
## The map's four areas (cavern_regions.gd) each have a rule (2026-12-23):
##   Old Ruins       the dead get up once more, weaker, and pay twice
##   Ember Grove     vents blow in turn: they throw heroes up and scald enemies
##   Crystal Garden  whatever dies there shatters and cuts what stands near it
##   Glow Marsh      pools: enemies wade at half speed, heroes a little slower too
## Enemies' side of it runs on the host. Being thrown or slowed happens on the screen that moves the hero;
## the vents follow the run's clock, so they blow at the same moment everywhere.

const Regions := preload("res://cavern_regions.gd")
const Looks := preload("res://ring_looks.gd")
const RUINS := 0
const EMBER := 1
const CRYSTAL := 2
const MARSH := 3
const COL := [Color(0.75, 1.0, 0.38), Color(1.0, 0.5, 0.18), Color(0.72, 0.4, 1.0), Color(0.25, 0.9, 0.95)]
const NAMES := ["OLD RUINS", "EMBER GROVE", "CRYSTAL GARDEN", "GLOW MARSH"]
const RULES := ["The dead here get up once more, and pay twice.", "Vents blow. They throw you up and scald the rest.",
	"What dies here shatters and cuts the rest.", "Lure them into the pools. They sink deeper than you."]
const HEART := 16.0          # no rule this close to the middle
const POOL_R := 4.6
const VENT_EVERY := 8.5
const VENT_WARN := 1.3
const VENT_R := 2.3
const VENT_UP := 20.0
const SHATTER_R := 4.5
const SHATTER := 0.45        # of the dead one's full health
const RISEN_HP := 0.4
const RISE_PAY := 0.35       # the risen pay at most this share of a round's coins

var ledge: Ledge
var vents: Array = []        # [pos, how many times it has blown, warned for]
var pools: Array = []
const Crowd := preload("res://crowd.gd")
const SHARE := 9             # the enemies are looked at a ninth at a time, one lot a tick
var _in := {}                # enemy id -> [enemy, area, last position, full health, rank, may rise]
var _lot := 0
var _t := 0.0
var _at := -1
var _said := {}
var _pay_left := 0.0
var _round := -1

func build(l: Ledge) -> void:
	ledge = l
	for i in [EMBER, MARSH]:
		var c := Ledge.normal(i) * 37.0
		var list: Array = vents if i == EMBER else pools
		var room := 2.2 if i == EMBER else POOL_R * 0.8
		for tries in 200:
			if list.size() >= 6:
				break
			var p := c + Ledge.tangent(i) * randf_range(-24, 24) + Ledge.normal(i) * randf_range(-14, 12)
			if not l.sc._is_free(p, room) or l.sc.ground_y(p.x, p.z) > 0.05 or Regions.at(p) != i \
					or list.any(func(o): return (o[0] if o is Array else o).distance_to(p) < room + 7.0):
				continue
			if i == EMBER:
				vents.append([p, -1, -1])
				Looks.vent(l, p)
			else:
				pools.append(p)
				Looks.pool(l, p)
			l.sc._reserve(p, room, i == EMBER)

## The area whose rule holds at p, -1 for none
static func area_at(p: Vector3) -> int:
	if p.y < -0.6 or p.y > 6.0 or maxf(absf(p.x), absf(p.z)) < HEART:
		return -1
	return Regions.at(p)

func in_pool(p: Vector3) -> bool:
	return p.y < 1.0 and _wet(p)

func _wet(p: Vector3) -> bool:
	for c: Vector3 in pools:
		if Vector2(p.x - c.x, p.z - c.z).length_squared() < POOL_R * POOL_R:
			return true
	return false

func _physics_process(delta: float) -> void:
	var main = ledge.sc.get_parent()
	if main == null or main.get("player") == null or main.game_over:
		return
	var drowned: bool = main.round_ev != null and main.round_ev.level > 0.0
	if not drowned:
		_tick_vents(main)
	if not Net.is_client():
		_mark(drowned)
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.15
	for p in main.players:
		if p.net_puppet or p.is_dead or drowned:
			continue
		var k := area_at(p.global_position)
		if k == MARSH and p.is_on_floor() and in_pool(p.global_position):
			p.frost(0.2)
		if p.is_local and k != _at and not main._banner_on:
			if k < 0 or _said.has(k):
				_at = k
			elif _quiet(main):   # the first time you walk in, once nothing else asks to be read
				_at = k
				_said[k] = true
				_last_said = main.elapsed
				main._banner_local("%s\n%s" % [NAMES[k], RULES[k]], 3.5)
	if not Net.is_client():
		_rules(main, drowned)

## Room for an area's name: no countdown, no round sign, no boss coming in, and not two of them close together
const SAY_GAP := 20.0
var _last_said := 0.0
func _quiet(main) -> bool:
	var w = main.warn
	return main.elapsed - _last_said > SAY_GAP and not w._up(w._signs) and not w._up(w._intro) and not main.entrance.active and not main.quick_pick

## Where each enemy stands, for the rule it dies under; the pools slow it
func _mark(drowned: bool) -> void:
	Crowd.refresh(get_tree())
	_lot = (_lot + 1) % SHARE
	for i in range(_lot, Crowd.n, SHARE):
		var at := Crowd.at[i]
		var k := -1 if drowned else area_at(at)
		var e = Crowd.list[i]
		if not is_instance_valid(e) or e.dead:
			continue
		var id: int = e.get_instance_id()
		if k < 0:
			_in.erase(id)
			continue
		if k == MARSH and not e.flyer() and in_pool(at):
			e.chill(0.3)
		var was = _in.get(id)
		if was == null:
			if e.is_boss():
				continue
			_in[id] = [e, k, at, e.max_hp, e.rank, e.pays and e.variant == "" and not e.flyer()]
		else:
			was[1] = k
			was[2] = at
			was[3] = e.max_hp

func _rules(main, _drowned: bool) -> void:
	if main.round_num != _round:
		_round = main.round_num
		_pay_left = (main.LOOT_BASE + main.LOOT_GROWTH * _round) * main.players.size() * RISE_PAY
	for id in _in.keys():
		var was: Array = _in[id]
		if is_instance_valid(was[0]) and not was[0].dead:
			continue
		_in.erase(id)
		var at: Vector3 = was[2]
		if was[1] == CRYSTAL:
			Fx.shockwave(main, at + Vector3(0, 0.2, 0), SHATTER_R, COL[CRYSTAL])
			Fx.burst(main, at + Vector3(0, 1, 0), COL[CRYSTAL], 18, 8.0, 0.12)
			for e in get_tree().get_nodes_in_group("enemies"):
				if not e.dead and e.global_position.distance_to(at) < SHATTER_R:
					e.take_damage(float(was[3]) * SHATTER)
		elif was[1] == RUINS and was[5] and was[4] == 0 and main.round_active:
			_rise(main, at, float(was[3]) * RISEN_HP)

func _rise(main, at: Vector3, hp: float) -> void:
	await get_tree().create_timer(1.1, false).timeout
	if not is_inside_tree() or not main.round_active or main.game_over or main.round_ev.level > 0.0:
		return
	var e = main._spawn_enemy("grunt", 0, at + Vector3(0, 0.2, 0), "risen")
	if e == null:
		return
	e.hp = maxf(hp, 1.0)
	e.max_hp = e.hp
	e.pays = false
	Fx.burst(main, at + Vector3(0, 0.5, 0), Color(0.9, 0.85, 0.7), 16, 5.0, 0.12)
	for i in randi_range(1, 2):   # its second pay comes up with it: as much as the first
		if randf() < Enemy.loot and _pay_left >= 1.0:
			_pay_left -= 1.0
			main._spawn_pickup("coin", at + Vector3(randf_range(-1, 1), 0.8, randf_range(-1, 1)))

func _tick_vents(main) -> void:
	for i in vents.size():
		var v: Array = vents[i]
		var at: Vector3 = v[0]
		var clock: float = main.elapsed + i * 1.4
		var n := floori(clock / VENT_EVERY)
		if v[1] < 0:
			v[1] = n
			v[2] = n
		if n == v[2] and clock - n * VENT_EVERY > VENT_EVERY - VENT_WARN:
			v[2] = n + 1
			if not Net.is_client():
				Fx.warn(main, at, VENT_R, COL[EMBER], VENT_WARN)
		if n <= v[1]:
			continue
		v[1] = n
		v[2] = n
		for p in main.players:
			var d: Vector3 = p.global_position - at
			if not p.net_puppet and not p.is_dead and Vector2(d.x, d.z).length() < VENT_R and d.y > -0.5 and d.y < 2.0:
				Ledge.throw(p, VENT_UP)
		if Net.is_client():
			continue
		for k in 4:
			Fx.burst(main, at + Vector3(0, 0.5 + k * 1.8, 0), COL[EMBER].lightened(0.2), 18, 9.0, 0.2)
		Fx.shockwave(main, at + Vector3(0, 0.1, 0), VENT_R + 1.0, COL[EMBER])
		if main.player.global_position.distance_to(at) < 30.0:
			Sfx.play("vent", -8.0, 1.0, at)
		for e in get_tree().get_nodes_in_group("enemies"):
			var d: Vector3 = e.global_position - at
			if not e.dead and d.y > -0.5 and d.y < 6.0 and Vector2(d.x, d.z).length() < VENT_R + e.hit_r:
				e.take_damage(e.max_hp * (0.6 if not e.is_boss() and e.rank < 2 else 0.04))
