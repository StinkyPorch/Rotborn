extends RefCounted
## How the Pack Leader fights (2026-12-26): like a wolf that has brought its pack. One of these hangs on it
## (Enemy.pack) on the host and playing alone; joined screens get the poses (enemy.gd art_pose), marks, sounds and
## places as they happen. Its body and the slices it marks on the floor: beast_rig.gd (same numbers).
##   combo   two bites, three once it is raging, the last one held back and heavy. It comes after you with its jaws
##           open and turns with you until COMMIT before they shut: standing there gets you bitten, a dash never does
##   pounce  crouches, a circle where it will land, and it pins (slows) whoever is under it, then bites
##   stalk   circles you with its eyes on you, then a paw comes up and it runs right through (rake)
##   howl    calls hounds; they spread out round you and jump in together, with one side left open
##   sweep   for anyone who stays behind it: the bone tail comes right round
##   rage    under half health: everything quicker, and more of it
## Hurt it enough and it goes down for a moment (stagger). When it dies the hounds it called go with it.

const COMMIT := 0.26           # seconds before a bite lands that it stops turning after you
const LEAD := [-0.35, 0.9]      # share of that time it looks ahead of a runner
const CHASE := 10.0             # how fast it comes while its jaws are open...
const LUNGE := 13.0             # ...and with the bite itself
const BITE := [4.3, 0.62]       # how far from its middle, radians either side
const BIG := [4.9, 0.7]
const SWEEP := [4.6, 1.75]
const POUNCE_R := 3.0
const RAKE_W := 1.75
const PAST := 2.6               # it stops this far behind whoever it ran through
const PIN := 1.1
const BACK := 5.0               # walks back this fast while it gets its breath...
const BACK_TO := 3.6            # ...until it stands this close
# (2026-12-29: 6, 9.5, 11, 9.5 and 9: a bite took a fourteenth of anyone. Now three to five of these are the end of you)
const DMG := {"bite": 11.0, "big": 17.0, "pounce": 17.0, "rake": 14.0, "sweep": 13.5}
const REST := {"combo": 0.75, "pounce": 1.1, "stalk": 1.1, "sweep": 0.4, "howl": 0.2, "stagger": 2.2}
const RAGE_AT := 0.5
const QUICK := 0.76             # times every wait and most wind-ups once it rages
const BREAK_AT := 0.3           # share of its health that knocks it down for a moment
const PACK := [3, 4, 5, 6]      # hounds of its own at once, by heroes
const HUNT_R := 6.5
const HUNT_WAIT := 1.5
const HUNT_WARN := 0.6

var e
var now := ""
var open := false               # out of breath or down: it takes more (enemy.gd _armour)
var hits_in := 0.0              # until the next blow lands (the test bots look here)
var raging := false
var pack: Array = []
var _t := 0.0
var _end := 0.0
var _plan: Array = []
var _cd := {"any": 1.0, "combo": 0.0, "pounce": 3.0, "stalk": 6.0, "howl": 1.5, "sweep": 0.0}
var _was := ""
var _behind := 0.0
var _broken := 0.0
var _track := false             # turns after its hero...
var _run := Vector3.ZERO        # ...and goes this way
var _chase := false             # ...or after them
var _circle := 0.0              # which way round it stalks
var _rake := {}                 # who this run has hit already
var _raking := false
var _from := Vector3.ZERO
var _to := Vector3.INF
var _fly := Vector2.ZERO
var _hit_one := false
var _hunt_in := 0.0             # until its hounds jump in
var _prey = null
var danger: Array = []         # where it is about to hit, Vector3(x, radius, z): the test bots keep out of these (tools/balance)
var _danger_until: Array = []
var _clock := 0.0

func _init(enemy) -> void:
	e = enemy

func _main():
	return e.get_parent()

func _rounds():
	return _main().get("rounds")

func _col() -> Color:
	return Color(1.0, 0.38, 0.16)

func _q() -> float:
	return QUICK if raging else 1.0

func _pow(id: String) -> float:
	return DMG[id] * e._hit_power()

func _flat(at: Vector3) -> Vector3:
	return Vector3(at.x - e.global_position.x, 0, at.z - e.global_position.z)

func _hounds() -> int:
	pack = pack.filter(func(h): return is_instance_valid(h) and not h.dead)
	return pack.size()

## True while it is busy with an attack: enemy.gd does nothing else then
func tick(delta: float) -> bool:
	if _rounds() == null:
		return false
	hits_in = maxf(0.0, hits_in - delta)
	_clock += delta
	while not _danger_until.is_empty() and _clock > float(_danger_until[0]):
		_danger_until.pop_front()
		danger.pop_front()
	if _hunt_in > 0.0:
		_hunt_in -= delta
		if _hunt_in <= 0.0:
			_jump_in()
	for k in _cd:
		_cd[k] -= delta / (_q() * (1.0 - 0.05 * mini(pack.size(), 4)))   # (bolder with its pack about it)
	var to := _flat(e.target.global_position)
	var d := to.length()
	if now == "":
		if e.climbing or e.sliding or e._lunge_t > 0.0 or e.global_position.y < -1.0 or absf(e.target.global_position.y - e.global_position.y) > 2.6:
			return false
		var id := _choose(delta, d, to)
		if id == "":
			return false
		_begin(id)
	_t += delta
	while not _plan.is_empty() and _t >= float(_plan[0][0]):
		var what: Callable = _plan.pop_front()[1]
		what.call()
	_move(delta)
	if _t >= _end:
		_stop()
	return true

func _choose(delta: float, d: float, to: Vector3) -> String:
	if not raging and e.hp < e.max_hp * RAGE_AT:
		return "rage"
	var back := false   # anyone staying behind it?
	for p in Player.living(e.get_tree()):
		var off := _flat(p.global_position)
		if off.length() < 4.2 and absf(angle_difference(atan2(off.x, off.z), e.rotation.y)) > 1.9:
			back = true
	_behind = _behind + delta if back else 0.0
	if _behind > 0.3 and _cd["sweep"] <= 0.0:
		return "sweep"
	if _cd["any"] > 0.0:
		return ""
	if _cd["howl"] <= 0.0 and _hounds() < _main().players.size() and d < 24.0:
		return "howl"
	if d < 5.2 and _cd["combo"] <= 0.0 and (_was != "combo" or _cd["stalk"] > 0.0 or randf() < 0.5):
		return "combo"
	if d > 5.5 and d < 15.0 and _cd["pounce"] <= 0.0:
		return "pounce"
	if d < 14.0 and _cd["stalk"] <= 0.0:
		return "stalk"
	return "combo" if d < 6.5 and _cd["combo"] <= 0.0 else ""

func _at(secs: float, what: Callable) -> void:
	var i := _plan.size()
	while i > 0 and float(_plan[i - 1][0]) > secs:
		i -= 1
	_plan.insert(i, [secs, what])

func _begin(id: String) -> void:
	now = id
	_was = id
	_t = 0.0
	_plan.clear()
	open = false
	_behind = 0.0
	_halt()
	e._swing_t = 0.0
	call("_" + id)
	if REST.has(id) and id != "stagger":
		var rest: float = REST[id] * _q()
		_at(_end, func():
			_halt()
			open = true
			if rest > 0.3:
				e.art_pose("spent", rest))
		_end += rest

func _halt() -> void:
	_track = false
	_chase = false
	_raking = false
	_circle = 0.0
	_run = Vector3.ZERO

func _stop() -> void:
	if _to != Vector3.INF:
		e.global_position = _to
	_to = Vector3.INF
	_halt()
	_plan.clear()
	open = false
	hits_in = 0.0
	_cd["any"] = {"combo": 1.0, "sweep": 0.6}.get(now, 1.1)
	_cd[now] = {"combo": 0.9, "pounce": 5.0, "stalk": 7.5, "howl": 17.0, "sweep": 3.2}.get(now, 0.0)
	now = ""

## It lost `share` of its health (enemy.gd take_damage)
func hurt(share: float) -> void:
	if now == "stagger" or now == "rage" or _to != Vector3.INF:
		return
	_broken += share
	if _broken < BREAK_AT:
		return
	_broken = 0.0
	now = "stagger"
	_plan.clear()
	_halt()
	hits_in = 0.0
	open = true
	_t = 0.0
	_end = REST["stagger"]
	e.art_pose("stagger", _end)
	Sfx.play("stagger", -2.0, 1.15, e.global_position)
	Fx.burst(_main(), e.global_position + Vector3(0, e.center_y, 0), Color(1.0, 0.9, 0.5), 26, 7.0, 0.16)

# ---------------- Its attacks ----------------
func _combo() -> void:
	var n := 3 if raging else 2
	var at := 0.0
	Sfx.play("snarl", -7.0, 0.85, e.global_position)
	for i in n:
		var big := i == n - 1 and (raging or randf() < 0.4)
		var wind: float = (0.5 if i == 0 else 0.4) * lerpf(1.0, _q(), 0.5)
		if big:
			wind = randf_range(0.62, 0.8)   # (held back: how long is anyone's guess)
		_bite(at, wind, big, i)
		at += wind + (0.2 if not big else 0.4)
	_end = at

## Jaws open at `at`, shut `wind` later
func _bite(at: float, wind: float, big: bool, i: int) -> void:
	_at(at, func():
		hits_in = wind
		_track = true
		_chase = true
		_beware(e.global_position + _fwd() * 2.4, 2.7, wind)
		e.art_pose("bite_big" if big else ("bite_l" if i % 2 == 0 else "bite_r"), wind)
		Sfx.play("snarl", -8.0, 0.85 if big else 1.1, e.global_position))
	_at(at + wind - COMMIT, func():   # now it can't turn any more: it guesses where you will be, and running round it fools it about half the time
		var v := Vector2(e.target.velocity.x, e.target.velocity.z).length()   # (ahead of a run, not of a dash)
		_look(_rounds().ahead(e.target, COMMIT * randf_range(LEAD[0], LEAD[1]) if v < 10.0 else 0.0), 0.5)
		_track = false
		_chase = false
		var gap := _flat(e.target.global_position).length() - 1.9
		_run = _fwd() * clampf(gap / COMMIT, 0.0, LUNGE))
	_at(at + wind, func():
		_run = Vector3.ZERO
		var s: Array = BIG if big else BITE
		Sfx.play("snap", -1.0, 0.8 if big else 1.0, e.global_position)
		Fx.burst(_main(), e.global_position + _fwd() * 2.4 + Vector3(0, 1.1, 0), _col(), 10 if not big else 18, 5.0, 0.1)
		_blow(0.0, s[0], s[1], _pow("big" if big else "bite")))

func _pounce() -> void:
	var n := 2 if raging else 1
	var at := 0.0
	Sfx.play("snarl", -6.0, 0.9, e.global_position)
	for i in n:
		var low: float = (0.62 if i == 0 else 0.42) * lerpf(1.0, _q(), 0.5)
		_leap(at, low, 0.55)
		at += low + 0.55 + 0.25
	_at(at - 0.2, func():   # somebody is under its paws
		if _hit_one:
			_bite(_t + 0.12, 0.5, true, 0)
			_end = maxf(_end, _t + 1.0)
			_plan_rest())
	_end = at

func _leap(at: float, low: float, air: float) -> void:
	_at(at, func():
		_track = true
		_hit_one = false
		hits_in = low + air
		e.art_pose("crouch", low))
	_at(at + low - 0.22, func():   # the circle: where it comes down, from now on fixed
		_track = false
		var m = _main()
		var off: Vector3 = _flat(m.rounds.ahead(e.target, randf_range(0.45, 0.75))).limit_length(14.0)
		_from = e.global_position
		var to := _from
		for k in 8:   # as near to that as there is room
			var q := _from + off * (1.0 - k * 0.12)
			q = Vector3(clampf(q.x, -Scenery.FLOOR + 3.0, Scenery.FLOOR - 3.0), q.y, clampf(q.z, -Scenery.FLOOR + 3.0, Scenery.FLOOR - 3.0))
			if m._room_to_stand(q, true):
				to = Vector3(q.x, m.scenery.ground_y(q.x, q.z) + 0.05, q.z)
				break
		_to = to
		_fly = Vector2(at + low, at + low + air)
		if _flat(to).length() > 0.5:
			e._face(atan2(to.x - _from.x, to.z - _from.z))
		Fx.warn(m, to, POUNCE_R, _col(), 0.22 + air)
		_beware(to, POUNCE_R, 0.22 + air))
	_at(at + low, func():
		_from = e.global_position
		e.art_pose("leap", air)
		Sfx.play("pounce", -3.0, 0.95, e.global_position)
		Fx.burst(_main(), e.global_position + Vector3(0, 0.3, 0), DungeonTheme.c("floor_a").lightened(0.15), 16, 6.0, 0.16))
	_at(at + low + air, func():
		e.global_position = _to
		_to = Vector3.INF
		e.art_pose("land", 0.4)
		Sfx.play("slam_big", -5.0, 1.05, e.global_position)
		Fx.shockwave(_main(), e.global_position + Vector3(0, 0.1, 0), POUNCE_R + 0.6, _col())
		Fx.burst(_main(), e.global_position + Vector3(0, 0.4, 0), DungeonTheme.c("floor_a").lightened(0.15), 22, 7.0, 0.17)
		for p in _blow(0.0, POUNCE_R, PI, _pow("pounce")):
			_hit_one = true
			p.frost(PIN))

## (a bite was added at the end: the rest comes after it)
func _plan_rest() -> void:
	for x in _plan:
		if x[0] < _t + 0.05 + 1.0 and x[0] > _t + 0.7:
			return
	_at(_end, func():
		_halt()
		open = true
		e.art_pose("spent", 0.8 * _q()))
	_end += 0.8 * _q()

func _stalk() -> void:
	var secs := randf_range(1.1, 2.0) * _q()
	_circle = 1.0 if randf() < 0.5 else -1.0
	Sfx.play("growl", -7.0, 0.8, e.global_position)
	# (going round with its left side to you: circle > 0)
	e.art_pose("stalk_l" if _circle > 0.0 else "stalk_r", secs)
	var at := secs
	for i in (2 if raging else 1):
		_run_through(at, 0.6 if i == 0 else 0.5)
		at += (0.6 if i == 0 else 0.5) + 0.62
	_end = at

func _run_through(at: float, wind: float) -> void:
	_at(at, func():
		_circle = 0.0
		_look(_rounds().ahead(e.target, 0.35), 9.0)
		hits_in = wind + clampf(_flat(e.target.global_position).length() / 24.0, 0.05, 0.5)
		e.art_pose("paw", wind)
		Sfx.play("snarl", -5.0, 1.0, e.global_position)
		for k in 6:   # its lane
			var spot: Vector3 = e.global_position + _fwd() * (2.2 + k * 2.4)
			Fx.warn(_main(), _ground(spot), RAKE_W, _col(), wind + k * 0.09)
			_beware(spot, RAKE_W, wind + k * 0.09))
	_at(at + wind, func():
		_rake.clear()
		_raking = true
		_run = _fwd() * 25.0
		e.art_pose("rake", 0.56)
		Sfx.play("drag", -1.0, 1.1, e.global_position))
	_at(at + wind + 0.56, func():
		_raking = false
		_run = Vector3.ZERO
		e.art_pose("land", 0.25))

func _sweep() -> void:
	var wind := 0.52 * lerpf(1.0, _q(), 0.4)
	hits_in = wind
	e.art_pose("sweep", wind)
	_beware(e.global_position - _fwd() * 2.4, 3.0, wind)
	Sfx.play("snarl", -7.0, 0.9, e.global_position)
	_at(wind, func():
		Sfx.play("swing_scythe", 0.0, 0.8, e.global_position)
		Fx.slash(_main(), e.global_position + Vector3(0, 0.8, 0), e.rotation.y + PI, SWEEP[0], SWEEP[1] * 2.0, _col())
		_blow(PI, SWEEP[0], SWEEP[1], _pow("sweep")))
	_end = wind + 0.45

func _rage() -> void:
	raging = true
	_end = 1.25
	e.art_pose("rage", 1.2)
	Sfx.play("roar_beast", 0.0, 1.0, e.global_position)
	_at(0.2, func():
		Fx.shockwave(_main(), e.global_position + Vector3(0, 0.1, 0), 7.0, Color(1.0, 0.15, 0.08))
		Fx.burst(_main(), e.global_position + Vector3(0, 1.6, 0), Color(1.0, 0.3, 0.1), 34, 8.0, 0.18)
		for p in Player.living(e.get_tree()):
			if _flat(p.global_position).length() < 16.0:
				p.add_trauma(0.4))
	_cd["howl"] = minf(_cd["howl"], 2.0)

# ---- The pack ----
func _howl() -> void:
	_end = 1.5
	e.art_pose("howl", 1.5)
	_at(0.3, func():
		Sfx.play("howl_long", 0.0, 0.9, e.global_position)
		Fx.shockwave(_main(), e.global_position + Vector3(0, 0.1, 0), 9.0, _col()))
	_at(0.65, func():
		Fx.shockwave(_main(), e.global_position + Vector3(0, 0.1, 0), 13.0, _col())
		var R = _rounds()
		var team := clampi(_main().players.size(), 1, 4)
		for i in maxi(0, PACK[team - 1] - _hounds()):
			var h = R.small_one("hound", R.floor_at(e.global_position, e.global_position.y), 5.0)
			if h != null:   # (bolder than strays while it leads them)
				h.power *= 1.1
				h.speed *= 1.12
				pack.append(h))
	_at(1.45, _hunt)

## Its hounds spread out round their prey, wait for each other, and jump in together. One side stays open.
func _hunt() -> void:
	if _hounds() == 0:
		return
	_prey = e.target
	_hunt_in = HUNT_WAIT
	var a0 := randf() * TAU
	var n := pack.size()
	for i in n:
		var a := a0 + TAU * 0.72 * i / maxi(n - 1, 1)
		pack[i].hunt(_prey, Vector3(sin(a), 0, cos(a)) * HUNT_R, HUNT_WAIT + 0.5)

## They are in their places: a circle where they will meet, and in they go
func _jump_in() -> void:
	if _hounds() == 0 or _prey == null or not is_instance_valid(_prey) or _prey.is_dead:
		return
	var at: Vector3 = _rounds().ahead(_prey, 0.3)
	at.y = _prey.global_position.y
	Fx.warn(_main(), _ground(at), 2.0, _col(), HUNT_WARN + HUNT_R / 19.0)
	_beware(at, 2.0, HUNT_WARN + HUNT_R / 19.0)
	Sfx.play("howl_long", -6.0, 1.15, e.global_position)
	for h in pack:
		if h.global_position.distance_to(at) < 13.0:
			h.spring(at, HUNT_WARN)

## It is dead: the hounds it called have nobody to follow (enemy.gd die)
func fallen() -> void:
	_hounds()
	var main = _main()
	var i := 0
	for h in pack:
		var id: int = h.get_instance_id()   # (it may be gone by then)
		main.get_tree().create_timer(0.35 + 0.16 * i, false).timeout.connect(func():
			var it = instance_from_id(id)
			if it != null and not it.dead:
				it.die())
		i += 1

# ---------------- What they are made of ----------------
func _fwd() -> Vector3:
	return Vector3(sin(e.rotation.y), 0, cos(e.rotation.y))

func _ground(at: Vector3) -> Vector3:
	return _rounds().floor_at(at, e.global_position.y)

func _beware(at: Vector3, r: float, secs: float) -> void:
	danger.append(Vector3(at.x, r, at.z))
	_danger_until.append(_clock + secs)

func _look(at: Vector3, most: float) -> void:
	var to := _flat(at)
	if to.length() > 0.1:
		e._face(e.rotation.y + clampf(angle_difference(e.rotation.y, atan2(to.x, to.z)), -most, most))

## Everyone within r and `wide` radians either side of `yaw` from where it faces. Gives back who it hit
func _blow(yaw: float, r: float, wide: float, dmg: float) -> Array:
	var got: Array = []
	for p in Player.living(e.get_tree()):
		var off := _flat(p.global_position)
		var d := off.length()
		if d < r + 2.0:
			p.add_trauma(0.2)
		if d < r and absf(p.global_position.y - e.global_position.y) < 2.8 and (d < 0.9 or absf(angle_difference(atan2(off.x, off.z), e.rotation.y + yaw)) < wide):
			if _hit(p, dmg):
				got.append(p)
	return got

func _hit(p, dmg: float) -> bool:
	var before: float = p.hp
	p.no_cover()
	p.hurt(dmg, e)
	if p.hp < before:
		p.add_trauma(0.3)
		e._landed(p)
		return true
	return false

func _move(delta: float) -> void:
	if _to != Vector3.INF and _t >= _fly.x:   # in the air
		var u := clampf((_t - _fly.x) / (_fly.y - _fly.x), 0.0, 1.0)
		var at := _from.lerp(_to, u)
		at.y += 4.0 * u * (1.0 - u) * 2.5
		e._heavy()
		e.velocity = Vector3.ZERO
		e.global_position = at
		return
	var to := _flat(e.target.global_position)
	var d := to.length()
	var v := _run
	if _track:
		_look(e.target.global_position, 8.0 * delta)
	if open and now != "stagger" and d > BACK_TO and d < 16.0:   # out of breath, but it comes back to you
		_look(e.target.global_position, 5.0 * delta)
		v = _fwd() * BACK
	if _chase and d > 2.3:
		v = _fwd() * minf(CHASE, (d - 2.2) / maxf(delta, 0.01)) * clampf(to.normalized().dot(_fwd()), 0.0, 1.0)
	if _circle != 0.0 and d > 0.1:
		var way := to / d
		v = (way.cross(Vector3.UP) * _circle + way * clampf((d - 7.0) * 0.35, -0.8, 0.8)).normalized() * 9.0
		e._face(lerp_angle(e.rotation.y, atan2(v.x, v.z), 1.0 - exp(-10.0 * delta)))
	v *= e.omen_speed * e._chill_mult()
	e.velocity = Vector3(v.x, 0.0 if e._light or e.is_on_floor() else e.velocity.y - 24.0 * delta, v.z)
	if e._step() and _circle != 0.0 and v.normalized().dot(e._wall_n) < -0.3:   # something in the way: that's far enough
		var left := INF
		for x in _plan:
			left = minf(left, x[0])
		_t = maxf(_t, left - 0.02)
	if _raking:
		if to.dot(_fwd()) < -PAST:   # (it ran on for ten metres past you and got its breath back over there: half the fight was running after it)
			_run = Vector3.ZERO
			_raking = false
		for p in Player.living(e.get_tree()):
			var off := _flat(p.global_position)
			var on := off.dot(_fwd())   # (inside the lane it marked, not behind it)
			if not _rake.has(p) and on > -1.0 and on < RAKE_W + 0.9 and absf(off.dot(_fwd().cross(Vector3.UP))) < RAKE_W and absf(p.global_position.y - e.global_position.y) < 2.0:
				_rake[p] = true
				Fx.slash(_main(), p.global_position + Vector3(0, 1.0, 0), e.rotation.y, 2.2, 2.0, _col())
				_hit(p, _pow("rake"))
	e._animate(delta, v.length() > 0.5)
