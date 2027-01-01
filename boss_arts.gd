extends RefCounted
## The big bosses' heavy attacks (2026-12-24), on top of what each one does in between (enemy.gd,
## boss_tricks.gd). Made to be read, not learned by heart: every one shows itself first, and every one is
## made up afresh each time (how many, how fast, which side, which comes first). No boss has another's.
##   Matriarch  bound     leaps after you two to four times, the last one hangs back
##              stampede  charges again and again; into a rock and she is dizzy
##              thrash    slams round her that grow or shrink
##              bloom     bursts close by or far out, in any order: watch the floor
##              web       throws five seeds round you; light runs from seed to seed in a star: its heart is safe
##   Warden     lances    quick beams at you, or to both sides of you (then stand still)
##              prisms    crystals round you, each fires across: one by one or all at once
##              cage      rows of beams with gaps, then rows through the gaps or across
##              cross     turning beams that may turn back
##              rift      his fist: a crack of crystals runs after you and bends your way
##              surge     half dead he tears himself open, once (a wide blow, then a ring along the floor)
##   Keeper     reap      a sweeping beam that may stop short and come back
##              haunt     here, there and behind you, a blow each time
##              grave     rings of grave light with a gap: closing in, or opening out
##              wraiths   walls of hands from the side, each with a gap
##              whirl     swings his lantern: grave light uncoils from him in a spiral. Slip in behind it
##   King       blade     three to six blows made up on the spot, some held back
##              throne    rings along the floor in an uneven beat
##              pincer    two beams: closing from behind (stay in front), or crossing in front (roll)
##              split     the floor bursts down the middle or down both sides, then the other way round
##              decree    only the light is safe (boss_tricks.gd calls for it, twice in the fight)
## After one it is spent for a moment, and that moment is yours. Sometimes it goes straight on into another.
## Hurting it enough breaks its stance: it goes down on a knee and takes everything you have.

const KITS := {
	"boss": ["bound", "stampede", "thrash", "bloom", "web"],
	"boss2": ["lances", "prisms", "cage", "cross", "rift"],
	"boss3": ["reap", "haunt", "grave", "wraiths", "whirl"],
	"king": ["blade", "throne", "pincer", "split"],
}
const LIKES := {   # metres from its hero where it would rather do this one: [from, to]
	"bound": [6.0, 30.0], "stampede": [8.0, 30.0], "thrash": [0.0, 8.0], "bloom": [0.0, 14.0], "web": [7.0, 30.0],
	"lances": [7.0, 30.0], "prisms": [0.0, 30.0], "cage": [0.0, 30.0], "cross": [0.0, 16.0], "rift": [7.0, 26.0],
	"reap": [0.0, 20.0], "haunt": [8.0, 30.0], "grave": [0.0, 30.0], "wraiths": [6.0, 30.0], "whirl": [0.0, 13.0],
	"blade": [0.0, 13.0], "throne": [0.0, 18.0], "pincer": [5.0, 24.0], "split": [5.0, 24.0],
}
const NOT_PAST := {"thrash": 10.0, "blade": 17.0, "whirl": 16.0}   # never from further than this
const EVERY := [6.5, 5.0]         # seconds between two of them: fresh, badly hurt
const LINK := [0.2, 0.55]         # how often it goes straight on into another: fresh, badly hurt
const TEAM_QUICK := [1.0, 0.92, 0.85, 0.78]
const SPENT := {"bound": 1.1, "stampede": 1.4, "thrash": 1.2, "bloom": 1.3, "web": 1.1, "lances": 0.9, "prisms": 1.0, "cage": 1.1, "cross": 1.8, "rift": 1.1, "surge": 1.4,
	"reap": 1.3, "haunt": 1.4, "grave": 1.1, "wraiths": 1.1, "whirl": 1.4, "blade": 1.4, "throne": 1.2, "pincer": 1.3, "split": 1.1, "decree": 3.2, "stagger": 3.0}
const BREAK_AT := {"boss": 0.2, "boss2": 0.2, "boss3": 0.27, "king": 0.27}   # share of its health to break its stance
const LEAP_R := 4.4
const REACH := 5.4
const RING_DMG := 15.0

var e
var now := ""             # the one under way
var open := false         # spent or down on a knee: it takes more (enemy.gd _armour)
var broken := 0.0         # health lost since its stance last broke (share)
var asked := ""           # do this one next (boss_tricks.gd)
var danger: Array = []    # where a blow is about to land: Vector3(x, radius, z) (the test bots look here)
var _t := 0.0
var _cd := 4.0
var _plan: Array = []     # [when, what], in order
var _end := 0.0
var _was: Array = []      # the last ones, newest first
var _links := 0
var _go := Vector3.ZERO   # pushes forward with a blow
var _go_t := 0.0
var _ram := false         # ...with all its weight
var _rammed := {}
var _slow := 0
var _surged := false
var _from := Vector3.ZERO
var _to := Vector3.INF
var _fly := Vector2.ZERO  # when it leaves the ground, when it lands
var _told := [-1.0, false]

func _init(enemy) -> void:
	e = enemy

## How hard it hits: from the first boss on, these are meant to be got out of the way of
func _power() -> float:
	return e._hit_power() * maxf(1.0, 0.68 / maxf(e.power, 0.1))

func _main():
	return e.get_parent()

func _col() -> Color:
	return {"boss": Color(0.35, 1.0, 0.75), "boss2": Color(0.35, 0.65, 1.0), "boss3": Color(0.4, 1.0, 0.7), "king": Color(1.0, 0.32, 0.12)}[e.kind]

func _bad() -> float:   # how hurt it is, 0..1
	return clampf(1.0 - e.hp / e.max_hp, 0.0, 1.0)

func _more() -> int:   # one more of everything once it is half dead
	return int(_bad() > 0.5)

## True while one is under way: the boss does nothing else then
func tick(delta: float) -> bool:
	_tell_stance()
	if e.veiled:
		_stop()
		return false
	if now == "":
		_cd -= delta
		if e.kind == "boss2" and not _surged and _bad() > 0.5:
			_surged = true
			asked = "surge"
		if (_cd > 0.0 and asked == "") or e._tell_t > 0.0 or e._lunge_t > 0.0 or e._swing_t > 0.0 or e.climbing or e.sliding:
			return false
		var off: Vector3 = e.target.global_position - e.global_position
		var d := Vector2(off.x, off.z).length()
		if e.global_position.y < -1.0 or (asked == "" and (d > 27.0 or absf(off.y) > 4.0)):
			return false
		_links = 0
		for i in 1 + int(e.kind == "king" and _bad() > 0.5):
			_links += int(randf() < lerpf(LINK[0], LINK[1], _bad()))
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
	danger.clear()
	_ram = false
	if _to != Vector3.INF and _t > _fly.x:   # (cut short in the air: down where it was going)
		e.global_position = _to
	_to = Vector3.INF
	_cd = lerpf(EVERY[0], EVERY[1], _bad()) * TEAM_QUICK[clampi(_main().players.size(), 1, 4) - 1] * randf_range(0.7, 1.3)
	e.attack_cd = maxf(e.attack_cd, 0.4)

## Whichever suits the distance and hasn't been seen for longest, with luck mixed in. Never the same twice running
func _choose(d: float) -> String:
	if asked != "":
		var id := asked
		asked = ""
		return id
	var best := ""
	var top := -1.0
	for id: String in KITS[e.kind]:
		if (_was.size() > 0 and _was[0] == id) or d > float(NOT_PAST.get(id, 99.0)):
			continue
		var ago := _was.find(id)
		var s := randf() + (0.45 if d >= LIKES[id][0] and d <= LIKES[id][1] else 0.0) + (0.5 if ago < 0 else ago * 0.18)
		if s > top:
			top = s
			best = id
	return best

func _at(secs: float, what: Callable) -> void:
	var i := _plan.size()
	while i > 0 and float(_plan[i - 1][0]) > secs:
		i -= 1
	_plan.insert(i, [secs, what])

func _begin(id: String) -> void:
	now = id
	_was.push_front(id)
	_was.resize(mini(_was.size(), 4))
	_t = 0.0
	_plan.clear()
	danger.clear()
	open = false
	_go_t = 0.0
	_ram = false
	e.velocity = Vector3.ZERO
	call("_" + id)
	var rest: float = SPENT[id]
	_at(_end, func():
		danger.clear()
		if _links > 0 and not id in ["decree", "surge"]:   # straight on
			_links -= 1
			var off: Vector3 = e.target.global_position - e.global_position
			_begin(_choose(Vector2(off.x, off.z).length()))
			return
		open = true
		e.art_pose("spent", rest))
	_end += rest

# ---------------- What they are made of ----------------
func _roar(pitch: float) -> void:
	Sfx.play("voice_" + str(e.kind), -3.0, clampf(pitch, 0.85, 1.2), e.global_position)

func _mouth() -> float:
	return {"boss": 3.4, "boss2": 3.4, "boss3": 2.1, "king": 3.3}[e.kind]

func _yaw_to(at: Vector3) -> float:
	return atan2(at.x - e.global_position.x, at.z - e.global_position.z)

func _look() -> void:
	e._face(_yaw_to(e.target.global_position))

func _ground(at: Vector3) -> Vector3:
	return Vector3(at.x, _main().scenery.ground_y(at.x, at.z), at.z)

func _inside(at: Vector3, edge: float) -> Vector3:
	return Vector3(clampf(at.x, -Scenery.FLOOR + edge, Scenery.FLOOR - edge), at.y, clampf(at.z, -Scenery.FLOOR + edge, Scenery.FLOOR - edge))

func _beam(o: Dictionary, base: float) -> void:
	if not o.has("at"):
		o["at"] = _ground(e.global_position)
		o["y"] = _mouth()
		if e._own():
			o["who"] = e.net_id
	o["col"] = _col()
	if not o.has("len"):
		o["len"] = 27.0
	_main().rounds.beam(o, base * _power(), e)

func _zone(at: Vector3, r: float, delay: float, dmg: float) -> void:
	_main().rounds.zone(at, r, delay, dmg * _power(), {"col": _col(), "by": e, "bit": {"boss3": "hand", "boss2": "ridge"}.get(e.kind, "")})

## A circle that is about to be hit, for `secs`
func _mark(at: Vector3, r: float, secs: float) -> void:
	Fx.warn(_main(), at, r, _col(), secs)
	danger.append(Vector3(at.x, r + 0.8, at.z))

func _thump(r: float, pitch: float) -> void:
	danger.clear()
	Sfx.play("quake" if pitch <= 0.65 else "slam_big", -3.0, 1.0 if pitch <= 0.65 else pitch + 0.2, e.global_position)
	Fx.shockwave(_main(), e.global_position + Vector3(0, 0.1, 0), r, _col())
	Fx.burst(_main(), e.global_position + Vector3(0, 0.5, 0), DungeonTheme.c("floor_a").lightened(0.15), 26, 8.0, 0.18)

## Everyone within r and `wide` radians either side of where it faces
func _blow(r: float, wide: float, dmg: float) -> void:
	for p in Player.living(e.get_tree()):
		var off: Vector3 = p.global_position - e.global_position
		var d := Vector2(off.x, off.z).length()
		if d < r + 3.0:
			p.add_trauma(0.4)
		if d < r and absf(off.y) < 2.6 and (d < 1.6 or absf(angle_difference(atan2(off.x, off.z), e.rotation.y)) < wide):
			p.hurt(dmg * _power(), e)

func _either() -> float:
	return 1.0 if randf() < 0.5 else -1.0

# ---------------- The Spore Matriarch ----------------
func _bound() -> void:
	var n := 2 + randi() % 2 + _more()
	var at := 0.0
	_roar(1.0)
	for i in n:
		var last := i == n - 1
		var low := randf_range(0.28, 0.5) + (randf_range(0.0, 0.75) if last else 0.0)   # (how long the last one hangs back is anyone's guess)
		_hop(at, low, 0.88, last)
		at += low + 0.88 + 0.22
	_end = at

func _hop(at: float, low: float, air: float, big: bool) -> void:
	_at(at, func(): e.art_pose("crouch", low))
	_at(at + low - 0.08, func():
		var m = _main()
		var off: Vector3 = (m.rounds.ahead(e.target, randf_range(0.3, 0.7)) - e.global_position).slide(Vector3.UP).limit_length(17.0)
		_from = e.global_position
		_to = _from
		for k in 8:   # as near to that as there is room
			var q := _inside(_from + off * (1.0 - k * 0.12), 3.0)
			if m._room_to_stand(q, true):
				_to = _ground(q) + Vector3(0, 0.05, 0)
				break
		if _to.distance_to(_from) > 0.5:
			e._face(_yaw_to(_to))
		_fly = Vector2(_t + 0.08, _t + 0.08 + air)
		_mark(_to, LEAP_R, air + 0.08)
		e.art_pose("air", air - 0.12))
	_at(at + low + air, func():
		e.global_position = _to
		_to = Vector3.INF
		e.art_pose("m_land", 0.25)
		_thump(LEAP_R, 0.55 if big else 0.75)
		_blow(LEAP_R, PI, 30.0 if big else 22.0)
		if big:
			_main().rounds.wave(e.global_position, 11.0, 17.0, RING_DMG * _power(), 0.12, _col(), e))

func _stampede() -> void:
	var n := 2 + randi() % 2 + _more()
	var at := 0.0
	for i in n:
		var wind := randf_range(0.62, 1.05)
		_at(at, func():
			var to: Vector3 = _main().rounds.ahead(e.target, 0.45)
			var yaw := _yaw_to(to)
			e._face(yaw)
			e.art_pose("brace", wind)
			Sfx.play("tell", -3.0, 0.85, e.global_position)
			var way := Vector3(sin(yaw), 0, cos(yaw))
			var here := _ground(e.global_position) + Vector3(0, 0.12, 0)
			for s in [-1.7, 1.7]:   # her lane
				var o: Vector3 = way.cross(Vector3.UP) * s
				Fx.aim(_main(), here + o, here + o + way * 17.0, _col(), wind, 0.14)
			for k in range(2, 18, 3):
				danger.append(Vector3(here.x + way.x * k, 3.0, here.z + way.z * k)))
		_at(at + wind, func():
			_roar(1.25)
			_go = Vector3(sin(e.rotation.y), 0, cos(e.rotation.y)) * 20.0
			_go_t = 0.8
			_ram = true
			_rammed.clear()
			_slow = 0
			e.art_pose("m_ram", 0.8))
		_at(at + wind + 0.82, func():
			_ram = false
			danger.clear())
		at += wind + 0.82 + randf_range(0.1, 0.3)
	_end = at

## Ran into a rock: dizzy, and halfway to her knees already
func _crash() -> void:
	_plan.clear()
	danger.clear()
	_go_t = 0.0
	_ram = false
	open = true
	_links = 0
	_t = 0.0
	_end = 2.4
	e.art_pose("m_dizzy", 2.3)
	_thump(4.0, 0.45)
	Fx.burst(_main(), e.global_position + Vector3(0, e.center_y * 1.6, 0), Color(1.0, 0.9, 0.5), 24, 5.0, 0.16)
	for p in Player.living(e.get_tree()):
		p.add_trauma(0.35)
	broken = minf(broken + float(BREAK_AT[e.kind]) * 0.35, float(BREAK_AT[e.kind]) * 0.98)

func _thrash() -> void:
	var n := 3 + randi() % 2
	var grow := randf() < 0.6
	var at := 0.0
	for i in n:
		var r := lerpf(4.4, 8.0, float(i if grow else n - 1 - i) / (n - 1))
		var wind := randf_range(0.6, 0.8) + (0.35 if randf() < 0.3 else 0.0)
		_at(at, func():
			_look()
			e.art_pose(["swing_l", "swing_r", "swing_both"][i % 3], wind)
			_mark(e.global_position, r, wind))
		_at(at + wind, func():
			_thump(r, 0.9 - 0.07 * i)
			_blow(r, PI, 28.0 if i == n - 1 else 18.0))
		at += wind + 0.12
	_end = at

func _bloom() -> void:
	var n := 3 + _more()
	var near := randf() < 0.5
	var at := 0.3
	_roar(0.75)
	for i in n:
		if i > 0 and randf() < 0.7:   # (mostly the other one next, not always)
			near = not near
		var close := near
		_at(at, func():
			if close:
				e.art_pose("m_near", 1.15)
				_mark(e.global_position, 6.0, 1.15)
			else:
				e.art_pose("m_far", 1.15)
				for ring: Array in [[8.6, 12], [13.0, 18]]:
					var a0 := randf()
					for k in int(ring[1]):
						var a: float = a0 + k * TAU / ring[1]
						_zone(e.global_position + Vector3(cos(a), 0, sin(a)) * ring[0], 2.4, 1.15, 20.0))
		if close:
			_at(at + 1.15, func():
				_thump(6.0, 0.6)
				_blow(6.0, PI, 24.0))
		at += 1.3
	_end = at

## Five seeds fly from her hands and root in a ring round you. Threads show between them, then light runs along them: a
## star. Its middle is safe, and so is outside. Half dead she throws a second one, turned
const WEB_R := 7.0
var _seeds: Array = []
func _web() -> void:
	var at := 0.0
	_roar(1.1)
	for i in 1 + _more():
		_at(at, func():
			_look()
			e.art_pose("m_rain" if e._hero_skin != null and e._hero_skin.has_method("has_pose") and e._hero_skin.has_pose("m_rain") else "cast", 0.7))
		_at(at + 0.45, func():
			for p in e.moves.targets():
				var c: Vector3 = _ground(_main().rounds.ahead(p, 0.25))
				var turn := randf() * TAU
				var at_: Array = []
				for k in 5:
					var a := turn + k * TAU / 5.0
					at_.append(_ground(c + Vector3(cos(a), 0, sin(a)) * WEB_R))
					Fx.lob(_main(), e.global_position + Vector3(0, _mouth(), 0), at_[k], _col(), 0.6)
				_seeds.append(at_))
		_at(at + 1.05, func():
			var all := _seeds
			_seeds = []
			for at_: Array in all:
				for k in 5:
					var a_: Vector3 = at_[k]
					var b_: Vector3 = at_[(k + 2) % 5]
					_main().rounds.beam({"at": a_, "y": 0.9, "yaw": atan2(b_.x - a_.x, b_.z - a_.z), "sweep": 0.0, "n": 1, "delay": 0.9, "secs": 0.55, "len": a_.distance_to(b_), "w": 0.26, "from": 0.2, "col": _col().darkened(0.45)}, 17.0 * _power(), e))
		at += 1.9
	_end = at + 0.5

# ---------------- The Crystal Warden ----------------
func _lances() -> void:
	var n := 3 + randi() % 2 + _more()
	var at := 0.0
	var shot := -1.0   # when the last one went off: the arm draws back after that
	for i in n:
		var fork := i > 0 and randf() < 0.35   # to both sides: standing still is right
		var draw := maxf(at, shot + 0.04)
		shot = at + 0.6
		var wind := shot - draw
		_at(draw, func(): e.art_pose("fork" if fork else "lance", wind))
		_at(at, func():
			_look()
			Sfx.play("lock", -4.0, 0.85 if fork else 1.0, e.global_position)
			for p in e.moves.targets():
				var off: Vector3 = p.global_position - e.global_position
				var side := clampf(2.6 / maxf(off.length(), 3.0), 0.1, 0.8)
				for s in ([-side, side] if fork else [0.0]):
					_beam({"yaw": _yaw_to(p.global_position if fork else _main().rounds.ahead(p, 0.42)) + s, "sweep": 0.0, "n": 1, "delay": 0.6, "secs": 0.2, "w": 0.7, "aim": not fork and p == e.target}, 22.0))
		at += [0.45, 0.62, 0.62, 1.0].pick_random()
	_end = at + 0.4

## A crystal out of the floor at `at` that fires along `yaw`
func _prism(at: Vector3, yaw: float, delay: float, secs: float, dmg: float) -> void:
	_beam({"at": _ground(at), "y": 1.5, "from": 0.7, "post": true, "yaw": yaw, "sweep": 0.0, "n": 1, "delay": delay, "secs": secs, "w": 0.65, "len": 25.0}, dmg)

func _prisms() -> void:
	var together := randf() < 0.4
	var n := (4 if together else 5) + _more() * 2
	var a0 := randf() * TAU
	var turn := _either()
	e.art_pose("quake" if together else "root", 1.4 if together else n * 0.42 + 0.6)
	_roar(1.3)
	for i in n:
		_at(0.15 + (0.0 if together else i * 0.42), func():
			for p in e.moves.targets():
				var a: float = a0 + turn * i * TAU / n + randf_range(-0.2, 0.2)
				var from := _inside(p.global_position + Vector3(cos(a), 0, sin(a)) * randf_range(7.0, 10.5), 2.0)
				var to: Vector3 = _main().rounds.ahead(p, 0.0 if together else 0.45)
				if together:   # not all through the same spot
					to += Vector3(randf_range(-2.6, 2.6), 0, randf_range(-2.6, 2.6))
				_prism(from, atan2(to.x - from.x, to.z - from.z), 1.25 if together else 0.85, 0.4, 20.0))
	_end = (1.8 if together else 0.15 + n * 0.42 + 0.9)

func _cage() -> void:
	var n := 2 + _more()
	var yaw := randf() * TAU
	var c: Vector3 = e.target.global_position
	var at := 0.2
	_roar(1.15)
	var shift := 0.0
	for i in n:
		if i > 0:
			if randf() < 0.5:   # through the gaps of the last
				shift = 2.3 - shift
			else:   # or across them
				yaw += PI * 0.5
		var y := yaw
		var s := shift
		_at(at, func():
			if i > 0 and e.target.global_position.distance_to(c) > 9.0:
				c = e.target.global_position
			var way := Vector3(sin(y), 0, cos(y))
			for k in 5:
				_prism(_inside(c - way * 12.0, 1.5) + way.cross(Vector3.UP) * ((k - 2) * 4.6 + s), y, 1.15, 0.35, 20.0))
		at += randf_range(1.15, 1.6)
	_end = at + 0.4
	e.art_pose("cage", _end)

func _cross() -> void:
	var n := 4 if _main().players.size() > 2 or randf() < 0.4 else 3
	_roar(0.8)
	e.art_pose("cross", 6.3)
	var o := {"yaw": _yaw_to(e.target.global_position) + PI / n, "aim": false, "sweep": _either() * 3.3, "n": n, "delay": 1.3, "secs": 5.0, "w": 0.7}
	if randf() < 0.65:   # turns back somewhere on the way
		o["flip"] = randf_range(0.3, 0.7)
	_beam(o, 20.0)
	_end = 6.3

## His fist opens the floor: the crack runs at you and bends your way, only not sharply. Let it come, then step across
func _rift() -> void:
	var n := 2 + _more()
	var at := 0.0
	for i in n:
		_at(at, func():
			_look()
			e.art_pose("swing_l", 0.75)
			_mark(e.global_position + Vector3(sin(e.rotation.y), 0, cos(e.rotation.y)) * 2.4, 2.4, 0.75)
			Sfx.play("tell", -5.0, 1.1, e.global_position))
		_at(at + 0.75, func():
			danger.clear()
			Sfx.play("quake", -3.0, 1.05, e.global_position)
			var from: Vector3 = e.global_position + Vector3(sin(e.rotation.y), 0, cos(e.rotation.y)) * 2.4
			for p in Player.living(e.get_tree()):   # right under the fist
				var off: Vector3 = p.global_position - from
				if Vector2(off.x, off.z).length() < 2.4 and absf(off.y) < 2.6:
					p.hurt(26.0 * _power(), e)
			for p in e.moves.targets():
				var o := {"at": from, "yaw": atan2(p.global_position.x - from.x, p.global_position.z - from.z)}
				for k in 12:
					_at(_t + 0.03 + k * 0.085, func():
						if not is_instance_valid(p):
							return
						var a: Vector3 = o["at"]
						o["yaw"] += clampf(angle_difference(o["yaw"], atan2(p.global_position.x - a.x, p.global_position.z - a.z)), -0.17, 0.17) if a.distance_to(p.global_position) > 2.5 else 0.0
						o["at"] = a + Vector3(sin(o["yaw"]), 0, cos(o["yaw"])) * 2.1
						_zone(o["at"], 1.55, 0.55, 20.0)))
		at += randf_range(1.0, 1.4)
	_end = at + 0.9

## Half of him is gone: he shuts, then bursts. Get well away, then jump the ring
func _surge() -> void:
	_links = 0
	e.art_pose("surge", 1.6)
	Sfx.play("voice_" + str(e.kind), -3.0, 0.85, e.global_position)
	_mark(e.global_position, 7.5, 1.6)
	_at(1.6, func():
		_thump(7.5, 0.5)
		_blow(7.5, PI, 28.0)
		_main().rounds.wave(e.global_position, 12.0, 24.0, RING_DMG * _power(), 0.15, _col(), e))
	_end = 2.4

# ---------------- The Lantern Keeper ----------------
func _reap() -> void:
	var to := _yaw_to(e.target.global_position)
	var side := signf(e.target.velocity.cross(e.target.global_position - e.global_position).y)   # it comes from the way you're running
	if side == 0.0 or e.target.velocity.length() < 1.0 or randf() < 0.25:
		side = _either()
	e._face(to)
	_roar(1.25)
	var o := {"yaw": to - side * 0.95, "sweep": side * 1.9, "n": 1, "delay": 1.0, "secs": 1.75, "w": 0.85}
	var how := randf()
	if how < 0.35:   # there and back
		o["back"] = true
		o["secs"] = 3.1
	elif how < 0.7:   # stops just past you (or just short) and comes back
		o["flip"] = randf_range(0.4, 0.62)
		o["secs"] = 2.3
	elif _bad() > 0.4:   # one from each side, one after the other
		_at(0.9, func(): _beam({"yaw": to + side * 0.95, "sweep": -side * 1.9, "n": 1, "delay": 1.0, "secs": 1.75, "w": 0.85}, 26.0))
		_end = 0.9
	var more := 0.9 if o["secs"] == 1.75 and _end == 0.9 and not _plan.is_empty() else 0.0
	e.art_pose("beam", 1.0 + o["secs"] + more)
	_beam(o, 26.0)
	_end = 1.0 + float(o["secs"]) + more

func _haunt() -> void:
	var n := 3 + randi() % 2 + _more()
	var at := 0.0
	for i in n:
		var wind := randf_range(0.72, 1.1)
		_at(at, func():
			_blink(randf_range(2.6, 4.2))
			_look()
			e.art_pose(["swing_l", "swing_r", "swing_both"].pick_random(), wind)
			_mark(e.global_position, 4.8, wind))
		_at(at + wind, func():
			_thump(4.8, 1.0)
			_blow(4.8, PI, 26.0 if i == n - 1 else 19.0))
		at += wind + randf_range(0.12, 0.45)
	_end = at

## Gone, and back about r from its hero, on any side
func _blink(r: float) -> void:
	var m = _main()
	var c: Vector3 = m.rounds.ahead(e.target, 0.35)
	if c.y < -1.0 or c.y > 3.0:
		return
	var a0 := randf() * TAU
	for i in 12:
		var at := _inside(c + Vector3(cos(a0 + i * 2.4), 0, sin(a0 + i * 2.4)) * (r + 0.12 * i), 3.0)
		if m._room_to_stand(at, true):
			for k in 2:
				Fx.burst(m, e.global_position + Vector3(0, e.center_y, 0), _col(), 26, 6.0, 0.16)
				e.global_position = _ground(at) + Vector3(0, 0.1, 0)
			e.velocity = Vector3.ZERO
			e.reset_physics_interpolation()
			Sfx.play("hex", -4.0, 0.9, e.global_position)
			return

func _grave() -> void:
	var out := randf() < 0.4   # from under you outwards, or closing in
	var rings := [[9.6, 15], [6.9, 11], [4.2, 7], [0.0, 1]]
	if out:
		rings.reverse()
	_roar(1.4)
	e.art_pose("grave", 2.6)
	for p in e.moves.targets():
		var c: Vector3 = p.global_position
		var gap := randf() * TAU
		var turn := _either() * 0.35
		for i in 4:
			var r: float = rings[i][0]
			var m: int = rings[i][1]
			_at(0.1 + i * 0.5, func():
				for k in m:
					var a := k * TAU / m
					if m > 1 and absf(angle_difference(a, gap + turn * i)) < 2.3 / r:
						continue
					_zone(c + Vector3(cos(a), 0, sin(a)) * r, 1.9 if m > 1 else 2.6, 1.1, 18.0))
	_end = 2.8

func _wraiths() -> void:
	var walls := 2 + _more()
	_roar(1.5)
	e.art_pose("wraiths", 2.2)
	var yaw := randf() * TAU
	var c: Vector3 = e.target.global_position
	for w in walls:
		if w > 0:
			yaw += [PI, PI * 0.5, -PI * 0.5].pick_random()
		var way := Vector3(sin(yaw), 0, cos(yaw))
		var gap := randi_range(1, 5)
		for i in 7:
			_at(w * 1.5 + i * 0.24, func():
				for k in 7:
					if k != gap:
						_zone(c + way * (i * 3.1 - 9.5) + way.cross(Vector3.UP) * (k - 3) * 3.4, 1.85, 0.85, 18.0))
	_end = (walls - 1) * 1.5 + 2.4

## The lantern flies round him and grave light uncoils outwards. Where it has just come up is safe
func _whirl() -> void:
	var arms := 2 + _more()
	var way := _either()
	var a0 := randf() * TAU
	_roar(1.6)
	e.art_pose("whirl", 3.1)
	for k in 26:
		_at(0.45 + k * 0.09, func():
			for arm in arms:
				var a := a0 + way * k * (0.42 if arms == 2 else 0.34) + arm * TAU / arms
				_zone(e.global_position + Vector3(cos(a), 0, sin(a)) * (2.4 + k * 0.48), 1.45, 0.85, 18.0))
	_end = 3.7

# ---------------- The Rot King ----------------
func _blade() -> void:
	var n := 3 + randi() % 2 + _more()
	var at := 0.0
	var side := randi() % 2
	for i in n:
		var last := i == n - 1
		var how: String = "both" if last and randf() < 0.6 else ("thrust" if last or randf() < 0.28 else ["swing_l", "swing_r"][(side + i) % 2])
		var wind: float = {"both": 0.85, "thrust": 0.62}.get(how, 0.46)
		if i > 0 and randf() < 0.33:   # held back
			wind += randf_range(0.3, 0.6)
		_at(at, func():
			_look()
			e.art_pose({"both": "swing_both", "thrust": "point"}.get(how, how), wind)
			var off: Vector3 = (e.target.global_position - e.global_position).slide(Vector3.UP)
			_go = off.normalized() * clampf((off.length() - 2.6) / wind, 0.0, 17.0 if how == "thrust" else 9.0) * (0.5 if how == "both" else 1.0)
			_go_t = wind
			Sfx.play("tell", -5.0, {"both": 0.85, "thrust": 1.25}.get(how, 1.05), e.global_position)
			var land: Vector3 = e.global_position + _go * wind
			danger.append(Vector3(land.x, REACH + 0.6, land.z))
			var tip := _ground(land) + Vector3(0, 0.15, 0)
			if how == "both":
				Fx.warn(_main(), land, REACH, _col(), wind)
			elif how == "thrust":
				var here := _ground(e.global_position) + Vector3(0, 0.15, 0)
				Fx.aim(_main(), here, here + off.normalized() * (_go.length() * wind + 6.6), _col(), wind, 0.2)
			if how != "both":   # how wide it goes, from where he will stand
				var wide := 0.42 if how == "thrust" else 1.25
				for s in [-wide, wide]:
					Fx.aim(_main(), tip, tip + Vector3(sin(e.rotation.y + s), 0, cos(e.rotation.y + s)) * (6.6 if how == "thrust" else REACH), _col(), wind, 0.12))
		_at(at + wind, func():
			danger.clear()
			var front: Vector3 = e.global_position + Basis(Vector3.UP, e.rotation.y) * Vector3(0, 0.3, 2.6)
			Sfx.play("quake" if how == "both" else "thud", -3.0, 1.05, e.global_position)
			Fx.burst(_main(), front, DungeonTheme.c("floor_a").lightened(0.15), 16 + 14 * int(how == "both"), 7.0, 0.16)
			if how == "both":
				Fx.shockwave(_main(), e.global_position + Vector3(0, 0.1, 0), REACH, _col())
				_blow(REACH, PI, 26.0)
			elif how == "thrust":
				_blow(6.6, 0.42, 24.0)
			else:
				_blow(REACH, 1.25, 18.0))
		at += wind + randf_range(0.18, 0.34)
	_end = at

func _throne() -> void:
	var n := 3 + randi() % 2 + _more()
	e.art_pose("k_beat", 0.8)
	_mark(e.global_position, 3.5, 0.8)
	_roar(0.65)
	var at := 0.8
	for i in n:
		if i > 0:
			_at(at - 0.38, func():
				e.art_pose("k_beat", 0.38)
				_mark(e.global_position, 3.5, 0.38))
		_at(at, func():
			_thump(3.5, 0.6)
			_blow(3.5, PI, 20.0)
			_main().rounds.wave(e.global_position, 10.0, 24.0, RING_DMG * _power(), 0.05, _col(), e))
		at += [0.55, 0.85, 0.85, 1.3].pick_random()
	_end = at

func _pincer() -> void:
	var f := _yaw_to(e.target.global_position)
	e._face(f)
	_roar(0.9)
	var again := _bad() > 0.5 and randf() < 0.6
	var secs := 1.9 * (1.8 if again else 1.0)
	if randf() < 0.5:   # from behind him, closing on a gap in front
		for s in [-1.0, 1.0]:
			_beam({"yaw": f + s * (PI - 0.12), "sweep": -s * (PI - 0.12 - 0.34), "n": 1, "delay": 1.1, "secs": secs, "w": 0.8, "back": again}, 26.0)
	else:   # from the sides, crossing in front
		for s in [-1.0, 1.0]:
			_beam({"yaw": f + s * 1.25, "sweep": -s * 2.5, "n": 1, "delay": 1.1, "secs": secs, "w": 0.8, "back": again}, 26.0)
	e.art_pose("beam_long" if again else "beam", 1.1 + secs)
	_end = 1.1 + secs

func _split() -> void:
	var n := 2 + randi() % 2 + _more()
	var middle := randf() < 0.5
	var at := 0.0
	for i in n:
		var mid := middle
		middle = not middle if randf() < 0.8 else middle
		var turn := i > 0 and randf() < 0.4   # aims again
		_at(at, func():
			if i == 0 or turn:
				_look()
			if i == 0:
				e.art_pose("swing_both" if mid else "k_sides", 0.95)
			var way := Vector3(sin(e.rotation.y), 0, cos(e.rotation.y))
			for s in ([0.0] if mid else [-3.3, 3.3]):
				for k in 9:
					_zone(e.global_position + way * (2.0 + k * 2.5) + way.cross(Vector3.UP) * s, 1.75, 0.95 + k * 0.03, 22.0))
		if i > 0:   # (the last one lands first)
			_at(at + 0.22, func(): e.art_pose("swing_both" if mid else "k_sides", 0.73))
		at += randf_range(0.8, 1.2)
	_end = at + 0.3

## Everything but the light burns, three times over. Follow it
func _decree() -> void:
	_roar(0.55)
	_links = 0
	var at := 0.6
	var last := {}
	for i in 3:
		var secs: float = [2.5, 2.1, 1.9][i]
		_at(at, func():
			e.art_pose("k_decree", secs)
			var spots: Array = []
			for p in Player.living(e.get_tree()):
				var c: Vector3 = p.global_position
				var spot := _ground(c)
				var a0: float = randf() * TAU
				for k in 14:
					var a := a0 + k * 2.4
					var q := _inside(c + Vector3(cos(a), 0, sin(a)) * (randf_range(6.5, 9.0) - k * 0.2), 3.0)
					if _main()._room_to_stand(q, false):
						spot = _ground(q)
						break
				spots.append(spot)
			_main().rounds.haven(spots, 2.6, e.global_position, 30.0, secs, 25.0 * _power(), _col(), e))
		at += secs + 0.45
	_end = at

# ---------------- ----------------
func _move(delta: float) -> void:
	if _to != Vector3.INF and _t >= _fly.x:   # in the air
		var u := clampf((_t - _fly.x) / (_fly.y - _fly.x), 0.0, 1.0)
		var at := _from.lerp(_to, u)
		at.y += 4.0 * u * (1.0 - u) * 6.5
		e.velocity = Vector3.ZERO
		e.global_position = at
		return
	var v := Vector3.ZERO
	if _go_t > 0.0:
		_go_t -= delta
		v = _go
	var was: Vector3 = e.global_position
	e.velocity = Vector3(v.x, 0.0 if e._light or e.is_on_floor() else e.velocity.y - 24.0 * delta, v.z)
	e._step()
	if _ram and _go_t > 0.0:
		_charging(was, delta)
	e._animate(delta, v.length() > 0.5)
	e._tick_pools(delta)
	if e._rain_t > 0.0:
		e._rain_t -= delta
		if e._rain_t <= 0.0:
			e._m_rain_land()

func _charging(was: Vector3, delta: float) -> void:
	for p in Player.living(e.get_tree()):
		var off: Vector3 = p.global_position - e.global_position
		if not _rammed.has(p) and Vector2(off.x, off.z).length() < 2.9 and absf(off.y) < 2.4:
			_rammed[p] = true
			p.add_trauma(0.6)
			p.hurt(26.0 * _power(), e)
	var went := Vector2(e.global_position.x - was.x, e.global_position.z - was.z).length()
	_slow = _slow + 1 if went < _go.length() * delta * 0.35 else 0
	if _slow >= 4:
		var ahead: Vector3 = e.global_position + _go.normalized() * 2.0
		if not Player.living(e.get_tree()).any(func(p): return p.global_position.distance_to(ahead) < 3.0):   # (a hero in the way is no rock)
			_crash()

## It lost `share` of its health (enemy.gd take_damage)
func hurt(share: float) -> void:
	if now == "stagger" or now == "decree" or e.veiled or _to != Vector3.INF:
		return
	broken += share
	if broken < float(BREAK_AT[e.kind]):
		return
	broken = 0.0
	_plan.clear()
	danger.clear()
	now = "stagger"
	open = true
	_t = 0.0
	_go_t = 0.0
	_ram = false
	_end = SPENT["stagger"]
	e._tell_t = 0.0
	e._lunge_t = 0.0
	e._swing_t = 0.0
	var m = _main()
	m.rounds.beams_off()
	e.art_pose("kneel", _end)
	Sfx.play("stagger", -1.0, 0.9, e.global_position)
	Fx.shockwave(m, e.global_position + Vector3(0, 0.1, 0), 6.0, Color(1.0, 0.9, 0.5))
	Fx.burst(m, e.global_position + Vector3(0, e.center_y, 0), Color(1.0, 0.9, 0.5), 36, 8.0, 0.18)
	m._banner("STANCE BROKEN\nHit it now!", 1.8)

## The thin bar under its health (hud.gd), on every screen
func _tell_stance() -> void:
	var share := clampf(broken / float(BREAK_AT[e.kind]), 0.0, 1.0)
	if absf(share - float(_told[0])) < 0.03 and _told[1] == open:
		return
	_told = [share, open]
	e.stance = share
	e.stance_open = open
	_main().rounds._tell("stance", [e.net_id, share, open])
