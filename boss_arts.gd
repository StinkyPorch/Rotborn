extends RefCounted
## The big bosses' heavy attacks (2026-12-24), on top of what each one already did (enemy.gd, boss_tricks.gd).
## They are made to be read: the boss plants its feet, shows what is coming, does it, and is spent for a moment
## after. That moment is yours. One hangs on every big boss (Enemy.arts), on the host and playing alone.
##   sweep   a beam that cuts across the way you run (roll through it, get close, or behind a rock)
##   lances  three quick beams, each at where you will be
##   cross   beams all round it, turning: walk with them
##   leap    up and down on your head, and a ring along the floor to jump
##   combo   two quick blows and a late third one, when you are close
## Hurting it enough breaks its stance: it goes down on a knee and takes everything you have.

const BEAM := preload("res://boss_beam.gd")
const KITS := {   # what each one can do: [far off, close by, only once it is hurt]
	"boss": [["leap", "leap", "lances"], ["combo", "combo", "leap"], ["sweep"]],
	"boss2": [["lances", "sweep"], ["combo", "sweep"], ["cross"]],
	"boss3": [["sweep", "lances"], ["combo", "lances"], ["cross"]],
	"king": [["leap", "sweep", "lances"], ["combo", "combo", "leap"], ["cross", "sweep"]],
}
const HURT_FROM := 0.55           # health share where the last list opens
const EVERY := [6.5, 5.0]         # seconds between two of them: fresh, badly hurt
const TEAM_QUICK := [1.0, 0.92, 0.85, 0.78]
const SWEEP_DMG := 26.0
const LANCE_DMG := 22.0
const CROSS_DMG := 20.0
const LEAP_DMG := 30.0
const RING_DMG := 15.0
const BLOWS := [18.0, 18.0, 30.0]
const LEAP_R := 4.6
const REACH := 5.4
const SPENT := {"sweep": 1.3, "lances": 0.9, "cross": 1.8, "leap": 1.1, "combo": 1.4, "stagger": 3.0}
const BREAK_AT := {"boss": 0.2, "boss2": 0.2, "boss3": 0.27, "king": 0.27}   # share of its health to break its stance

var e
var now := ""             # the one under way
var open := false         # spent or down on a knee: it takes more (enemy.gd _armour)
var broken := 0.0         # health lost since its stance last broke (share)
var _t := 0.0
var _cd := 4.0
var _plan: Array = []     # [when, what]
var _end := 0.0
var _last := ""
var _go := Vector3.ZERO   # pushes forward with a blow
var _go_t := 0.0
var _from := Vector3.ZERO
var _to := Vector3.INF
var _fly := Vector2.ZERO  # leap: when it leaves the ground, when it lands

func _init(enemy) -> void:
	e = enemy

## How hard it hits: from the first boss on, these are meant to be got out of the way of
func _power() -> float:
	return e._hit_power() * maxf(1.0, 0.68 / maxf(e.power, 0.1))

func _main():
	return e.get_parent()

func _col() -> Color:
	return {"boss": Color(0.35, 1.0, 0.75), "boss2": Color(0.35, 0.65, 1.0), "boss3": Color(0.4, 1.0, 0.7), "king": Color(1.0, 0.32, 0.12)}[e.kind]

## True while one is under way: the boss does nothing else then
func tick(delta: float) -> bool:
	if e.veiled:
		_stop()
		return false
	if now == "":
		_cd -= delta
		if _cd > 0.0 or e._tell_t > 0.0 or e._lunge_t > 0.0 or e._swing_t > 0.0 or e.climbing or e.sliding:
			return false
		var off: Vector3 = e.target.global_position - e.global_position
		var d := Vector2(off.x, off.z).length()
		if d > 27.0 or absf(off.y) > 4.0 or e.global_position.y < -1.0:
			return false
		_begin(_choose(d))
	_t += delta
	while not _plan.is_empty() and _t >= float(_plan[0][0]):
		var what: Callable = _plan.pop_front()[1]
		what.call()
	_move(delta)
	if _t >= _end:
		_stop()
	return true

func _stop() -> void:
	if now == "":
		return
	now = ""
	open = false
	_plan.clear()
	if _to != Vector3.INF and _t > _fly.x:   # (cut short in the air: down where it was going)
		e.global_position = _to
	_to = Vector3.INF
	var bad: float = clampf(1.0 - e.hp / e.max_hp, 0.0, 1.0)
	_cd = lerpf(EVERY[0], EVERY[1], bad) * TEAM_QUICK[clampi(_main().players.size(), 1, 4) - 1] * randf_range(0.85, 1.15)
	e.attack_cd = maxf(e.attack_cd, 0.4)

func _choose(d: float) -> String:
	var kit: Array = KITS[e.kind]
	var can: Array = (kit[1] if d < 8.0 else kit[0]).duplicate()
	if e.hp < e.max_hp * HURT_FROM:
		can += kit[2] + kit[2]
	can = can.filter(func(a): return a != _last)
	return can.pick_random()

func _at(secs: float, what: Callable) -> void:
	_plan.append([secs, what])

func _begin(id: String) -> void:
	now = id
	_last = id
	_t = 0.0
	_plan.clear()
	open = false
	_go_t = 0.0
	e.velocity = Vector3.ZERO
	match id:
		"sweep": _sweep()
		"lances": _lances()
		"cross": _cross()
		"leap": _leap()
		"combo": _combo()
	var rest: float = SPENT[id]
	_at(_end, func():
		open = true
		e.art_pose("spent", rest))
	_end += rest

func _roar(pitch: float) -> void:
	Sfx.play("boss_roar", -3.0, pitch)

func _mouth() -> float:
	return {"boss": 3.4, "boss2": 3.4, "boss3": 2.1, "king": 3.6}[e.kind]

func _yaw_to(at: Vector3) -> float:
	return atan2(at.x - e.global_position.x, at.z - e.global_position.z)

func _beam(o: Dictionary, base: float) -> void:
	o["at"] = Vector3(e.global_position.x, _main().scenery.ground_y(e.global_position.x, e.global_position.z), e.global_position.z)
	o["y"] = _mouth()
	o["col"] = _col()
	o["len"] = 27.0
	_main().rounds.beam(o, base * _power(), e)

func _sweep() -> void:
	var to := _yaw_to(e.target.global_position)
	var side := signf(e.target.velocity.cross(e.target.global_position - e.global_position).y)   # it comes from the way you're running
	if side == 0.0 or e.target.velocity.length() < 1.0:
		side = 1.0 if randf() < 0.5 else -1.0
	var back: bool = e.hp < e.max_hp * 0.4
	var secs := 3.1 if back else 1.75
	e._face(to)
	_roar(1.25)
	e.art_pose("beam", 1.0 + secs)
	_beam({"yaw": to - side * 0.95, "sweep": side * 1.9, "n": 1, "delay": 1.0, "secs": secs, "w": 0.85, "back": back}, SWEEP_DMG)
	_end = 1.0 + secs

func _lances() -> void:
	var n := 3 if e.hp > e.max_hp * 0.5 else 5
	for i in n:
		_at(i * 0.62, func():
			e._face(_yaw_to(e.target.global_position))
			e.art_pose("point", 0.7)
			Sfx.play("howl", -9.0, 1.7)
			for p in e.moves.targets():
				_beam({"yaw": _yaw_to(_main().rounds.ahead(p, 0.42)), "sweep": 0.0, "n": 1, "delay": 0.58, "secs": 0.2, "w": 0.7}, LANCE_DMG))
	_end = (n - 1) * 0.62 + 0.85

func _cross() -> void:
	var n := 4 if e.kind == "king" or _main().players.size() > 2 else 3
	var side := 1.0 if randf() < 0.5 else -1.0
	_roar(0.8)
	e.art_pose("cast", 6.3)
	_beam({"yaw": _yaw_to(e.target.global_position) + PI / n, "sweep": side * 3.3, "n": n, "delay": 1.3, "secs": 5.0, "w": 0.7}, CROSS_DMG)
	if e.kind == "king":   # and something to jump while you walk
		_at(2.6, func(): _main().rounds.wave(e.global_position, 8.0, 24.0, RING_DMG * _power(), 0.6, _col(), e))
		_at(4.6, func(): _main().rounds.wave(e.global_position, 8.0, 24.0, RING_DMG * _power(), 0.6, _col(), e))
	_end = 6.3

func _leap() -> void:
	e.art_pose("leap", 1.35)
	_roar(1.0)
	_at(0.3, func():
		var m = _main()
		var want: Vector3 = m.rounds.ahead(e.target, 0.55)
		_from = e.global_position
		var off := (want - _from).slide(Vector3.UP).limit_length(20.0)
		_to = _from
		for k in 8:   # as near to that as there is room
			var at := _from + off * (1.0 - k * 0.12)
			at.x = clampf(at.x, -Scenery.FLOOR + 3.0, Scenery.FLOOR - 3.0)
			at.z = clampf(at.z, -Scenery.FLOOR + 3.0, Scenery.FLOOR - 3.0)
			if m._room_to_stand(at, true):
				at.y = m.scenery.ground_y(at.x, at.z) + 0.05
				_to = at
				break
		e._face(_yaw_to(_to) if _to.distance_to(_from) > 0.5 else e.rotation.y)
		Fx.warn(m, _to, LEAP_R, _col(), 0.95)
		_fly = Vector2(0.55, 1.25))
	_at(1.25, func():
		var m = _main()
		e.global_position = _to
		_to = Vector3.INF
		Sfx.play("mega", -2.0, 0.55)
		Fx.shockwave(m, e.global_position + Vector3(0, 0.1, 0), LEAP_R, _col())
		Fx.burst(m, e.global_position + Vector3(0, 0.5, 0), DungeonTheme.c("floor_a").lightened(0.15), 34, 9.0, 0.2)
		_blow(LEAP_R, PI, LEAP_DMG)
		m.rounds.wave(e.global_position, 11.0, 17.0, RING_DMG * _power(), 0.12, _col(), e))
	_end = 1.5

func _combo() -> void:
	var beats := [[0.0, 0.5, "swing_l"], [0.72, 0.42, "swing_r"], [1.4, 0.95, "swing_both"]]   # [starts, lands after, how]
	for i in 3:
		var b: Array = beats[i]
		_at(b[0], func():
			var off: Vector3 = (e.target.global_position - e.global_position).slide(Vector3.UP)
			e._face(atan2(off.x, off.z))
			e.art_pose(b[2], b[1])
			_go = off.normalized() * clampf((off.length() - 2.6) / float(b[1]), 0.0, 9.0)
			_go_t = b[1]
			Sfx.play("howl", -8.0, 0.8 if i == 2 else 1.1)
			if i == 2:
				_go *= 0.5
				Fx.warn(_main(), e.global_position + _go * float(b[1]), REACH, _col(), b[1]))
		_at(b[0] + b[1], func():
			var front: Vector3 = e.global_position + Basis(Vector3.UP, e.rotation.y) * Vector3(0, 0.3, 2.6)
			Sfx.play("mega" if i == 2 else "hit", -3.0, 0.6)
			Fx.burst(_main(), front, DungeonTheme.c("floor_a").lightened(0.15), 16 + i * 8, 7.0, 0.16)
			if i == 2:
				Fx.shockwave(_main(), e.global_position + Vector3(0, 0.1, 0), REACH, _col())
			_blow(REACH, PI if i == 2 else 1.25, BLOWS[i]))
	_end = 2.45

## Everyone within r and `wide` radians either side of where it faces
func _blow(r: float, wide: float, dmg: float) -> void:
	for p in Player.living(e.get_tree()):
		var off: Vector3 = p.global_position - e.global_position
		var d := Vector2(off.x, off.z).length()
		if d < r + 3.0:
			p.add_trauma(0.4)
		if d < r and absf(off.y) < 2.6 and (d < 1.6 or absf(angle_difference(atan2(off.x, off.z), e.rotation.y)) < wide):
			p.hurt(dmg * _power(), e)

func _move(delta: float) -> void:
	if _to != Vector3.INF and _t >= _fly.x:   # in the air
		var u := clampf((_t - _fly.x) / (_fly.y - _fly.x), 0.0, 1.0)
		var at := _from.lerp(_to, u)
		at.y += 4.0 * u * (1.0 - u) * 7.0
		e.velocity = Vector3.ZERO
		e.global_position = at
		return
	var v := Vector3.ZERO
	if _go_t > 0.0:
		_go_t -= delta
		v = _go
	e.velocity = Vector3(v.x, 0.0 if e._light or e.is_on_floor() else e.velocity.y - 24.0 * delta, v.z)
	e._step()
	e._animate(delta, v.length() > 0.5)
	e._tick_pools(delta)
	if e._rain_t > 0.0:
		e._rain_t -= delta
		if e._rain_t <= 0.0:
			e._m_rain_land()

## It lost `share` of its health (enemy.gd take_damage)
func hurt(share: float) -> void:
	if open and now == "stagger" or e.veiled or _to != Vector3.INF:
		return
	broken += share
	if broken < float(BREAK_AT[e.kind]):
		return
	broken = 0.0
	_plan.clear()
	now = "stagger"
	_last = ""
	open = true
	_t = 0.0
	_go_t = 0.0
	_end = SPENT["stagger"]
	e._tell_t = 0.0
	e._lunge_t = 0.0
	e._swing_t = 0.0
	var m = _main()
	m.rounds.beams_off()
	e.art_pose("kneel", _end)
	Sfx.play("boss_die", -4.0, 1.4)
	Fx.shockwave(m, e.global_position + Vector3(0, 0.1, 0), 6.0, Color(1.0, 0.9, 0.5))
	Fx.burst(m, e.global_position + Vector3(0, e.center_y, 0), Color(1.0, 0.9, 0.5), 36, 8.0, 0.18)
	m._banner("STANCE BROKEN\nHit it now!", 1.8)
