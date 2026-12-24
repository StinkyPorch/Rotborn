extends RefCounted
## The Lantern Keeper ("boss3") and the Rot King ("king", round 30), 2026-12-24. One of these hangs on
## each of them (Enemy.tricks), on the host and playing alone. Loaded by path from enemy.gd.
##
## The Keeper's trick: twice in the fight he hides his soul in three lanterns. He fades, nothing can
## hurt him and he slowly heals, until every lantern is broken (soul_lantern.gd). Then he stands
## stunned for a moment. In between: grave light that follows you, slow wisps, and stepping out of
## the dark behind you.
## The King has learned from all of them: first he fights with crowns of rot of his own, then with the
## Warden's storms, last with the Matriarch's rage, and between those he hides like the Keeper.

const SOUL := Color(0.45, 1.0, 0.72)
const ROT := Color(1.0, 0.3, 0.16)
const HIDES_AT := {"boss3": [0.7, 0.35], "king": [0.66, 0.33]}   # shares of its health
const LANTERNS := [3, 3, 4, 4]     # by heroes in the run
const LANTERN_HP := 0.04           # of the boss's health, each
const HEAL := 0.004                # of its health a second while it hides...
const HEAL_MOST := 0.08            # ...up to this much each time
const HIDE_MOST := 40.0            # seconds: then it comes back by itself
const STUN := 3.2                  # stands there after the last lantern broke
const HAND_DMG := 13.0
const WISP_DMG := 11.0
const CROWN_DMG := 15.0
const STEP_FROM := 9.0             # steps out behind you when you're further than this

var e                 # the enemy (enemy.gd)
var stage := 0        # times it has hidden
var lamps: Array = []
var _hide_t := 0.0
var _heal_to := 0.0
var _turn := 0.0
var _ring_t := 0.0
var _soon: Array = []   # [seconds, what to do]
var cd := {"hands": 2.5, "wisps": 5.0, "step": 7.0, "fan": 2.0, "slam": 2.5, "rain": 5.0, "charge": 4.0, "ring": 3.0, "aim": 4.5, "crown": 4.0, "wave": 6.0}

func _init(enemy) -> void:
	e = enemy

func _main():
	return e.get_parent()

func _later(secs: float, what: Callable) -> void:
	_soon.append([secs, what])

func tick(delta: float, d: float) -> void:
	var R = _main().get("rounds")
	if R == null:
		return
	var quick: float = (0.8 if e.kind == "king" and stage >= 2 else 1.0) * [1.0, 0.93, 0.85, 0.78][clampi(_main().players.size(), 1, 4) - 1]
	for k in cd:
		cd[k] -= delta / quick
	for i in range(_soon.size() - 1, -1, -1):
		_soon[i][0] -= delta
		if _soon[i][0] <= 0.0:
			var what: Callable = _soon[i][1]
			_soon.remove_at(i)
			what.call()
	if e.veiled:
		_hiding(delta, d)
		return
	if stage < HIDES_AT[e.kind].size() and e.hp < e.max_hp * HIDES_AT[e.kind][stage]:
		_hide()
		return
	if e._tell_t > 0.0 or e._lunge_t > 0.0:
		return
	if e.kind == "king":
		_king(R, d)
	else:
		_keeper(R, d)

# ---------------- The Lantern Keeper ----------------
func _keeper(R, d: float) -> void:
	if cd["step"] <= 0.0 and d > STEP_FROM:
		cd["step"] = 9.0
		_step_out()
	elif cd["slam"] <= 0.0 and d < e.M_SLAM_RADIUS - 0.5:
		cd["slam"] = 5.0
		_slam(0.85)
	elif cd["hands"] <= 0.0 and d < 28.0:
		cd["hands"] = 5.0
		e._tell("moves", 0.5)
		_hands(R, 4)
	elif cd["wisps"] <= 0.0:
		cd["wisps"] = 6.0
		e._tell("moves", 0.45)
		_later(0.45, _wisps.bind(3))

## Grave light comes up where each hero stands, again and again: keep walking
func _hands(R, times: int) -> void:
	for p in e.moves.targets():
		for i in times:
			_later(0.05 + i * 0.5, func():
				if is_instance_valid(p) and not p.is_dead:
					R.zone(R.ahead(p, 0.25), 2.1, 0.85, HAND_DMG * e._hit_power(), {"col": SOUL, "by": e}))

func _wisps(n: int) -> void:
	Sfx.play("boss_shoot", -3.0, 1.4)
	for p in e.moves.targets():
		var from: Vector3 = e.global_position + Vector3(0, e.center_y + 0.6, 0)
		var to: Vector3 = (p.global_position + Vector3(0, 1, 0) - from).normalized()
		for i in n:
			var pr = e._hostile_shot(from, to.rotated(Vector3.UP, (i - (n - 1) * 0.5) * 0.75), WISP_DMG, 8.0, 5.0, "curse")
			pr.homing_hero = p
			pr.turn = 1.1

## Gone in a puff, and out of the dark behind you, winding up a slam
func _step_out() -> void:
	var m = _main()
	var h = e.target
	var back: Vector3 = Vector3(h.velocity.x, 0, h.velocity.z)
	back = -back.normalized() if back.length() > 1.0 else (h.global_position - e.global_position).slide(Vector3.UP).normalized()
	for i in 10:
		var at: Vector3 = h.global_position + back.rotated(Vector3.UP, (i % 2 * 2 - 1) * 0.35 * i) * (5.0 + 0.2 * i)
		if h.global_position.y < -1.0 or h.global_position.y > 3.0 or absf(at.x) > Scenery.FLOOR - 3.0 or absf(at.z) > Scenery.FLOOR - 3.0:
			continue
		if m._room_to_stand(at, true) and m._spot_is_clear(at, 2.0):
			Fx.burst(m, e.global_position + Vector3(0, e.center_y, 0), SOUL, 30, 6.0, 0.16)
			at.y = m.scenery.ground_y(at.x, at.z) + 0.1
			e.global_position = at
			e.velocity = Vector3.ZERO
			e.reset_physics_interpolation()
			Fx.burst(m, at + Vector3(0, e.center_y, 0), SOUL, 30, 6.0, 0.16)
			Sfx.play("howl", -4.0, 0.7)
			_slam(1.0)
			return

func _slam(secs: float) -> void:
	Fx.warn(_main(), e.global_position, e.M_SLAM_RADIUS, _col(), secs)
	e._tell("m_slam", secs)

func _col() -> Color:
	return ROT if e.kind == "king" else SOUL

# ---------------- Hiding in the lanterns ----------------
func _hide() -> void:
	stage += 1
	var m = _main()
	_soon.clear()
	_hide_t = 0.0
	_heal_to = minf(e.max_hp, e.hp + e.max_hp * HEAL_MOST)
	e._tell_t = 0.0
	e._lunge_t = 0.0
	lamps.clear()
	var c: Vector3 = e.target.global_position if absf(e.target.global_position.y) < 3.0 else e.global_position
	var n: int = LANTERNS[clampi(m.players.size(), 1, 4) - 1]
	var a0 := randf() * TAU
	for i in n:
		for k in 24:   # round the hero it's after, spread out, on open ground
			var a := a0 + (i + randf_range(-0.25, 0.25) * (1.0 + k * 0.1)) * TAU / n
			var r := randf_range(9.0, 15.0) + k * 0.25
			var at := c + Vector3(cos(a) * r, 0, sin(a) * r)
			at.x = clampf(at.x, -Scenery.FLOOR + 4.0, Scenery.FLOOR - 4.0)
			at.z = clampf(at.z, -Scenery.FLOOR + 4.0, Scenery.FLOOR - 4.0)
			if not (m._room_to_stand(at, true) and m._spot_is_clear(at, 1.6)) or lamps.any(func(l): return l.global_position.distance_to(at) < 5.0):
				continue
			at.y = m.scenery.ground_y(at.x, at.z)
			var l = m._spawn_enemy("lantern", 0, at, "soul")
			l.pays = false
			l.hp = e.max_hp * LANTERN_HP
			l.max_hp = l.hp
			lamps.append(l)
			break
	if lamps.is_empty():   # (no room anywhere)
		return
	e.set_veil(true)
	Sfx.play("boss_roar", -2.0, 1.4)
	Fx.shockwave(m, e.global_position + Vector3(0, 0.1, 0), 9.0, SOUL)
	m._banner("%s HIDES IN %s LANTERNS\nNothing can hurt him until you break them!" % [str(m.boss_title).to_upper(), ["", "ONE", "TWO", "THREE", "FOUR"][lamps.size()]], 3.5)

func _hiding(delta: float, d: float) -> void:
	_hide_t += delta
	e.hp = minf(maxf(_heal_to, e.hp), e.hp + e.max_hp * HEAL * delta)
	e.attack_cd = maxf(e.attack_cd, 0.8)
	lamps = lamps.filter(func(l): return is_instance_valid(l) and not l.dead)
	if lamps.is_empty() or _hide_t > HIDE_MOST:
		_come_back(lamps.is_empty())
		return
	if cd["wisps"] <= 0.0 and d < 30.0:
		cd["wisps"] = 5.0
		_wisps(2)

func _come_back(broken: bool) -> void:
	for l in lamps:
		l.vanish()
	lamps.clear()
	e.set_veil(false)
	var m = _main()
	Fx.shockwave(m, e.global_position + Vector3(0, 0.1, 0), 9.0, _col())
	Fx.burst(m, e.global_position + Vector3(0, e.center_y, 0), SOUL, 40, 8.0, 0.2)
	if broken:
		e._tell_t = STUN
		e._tell_act = ""
		e.attack_cd = STUN
		Sfx.play("boss_die", -3.0, 1.3)
		m._banner("THE LANTERNS ARE OUT\nHe is stunned. Strike now!", 2.5)
	else:
		Sfx.play("boss_roar", -2.0, 1.0)
	for k in cd:
		cd[k] = maxf(cd[k], 1.0)
	e._phase = stage + 1
	if e.kind == "king":
		_later(STUN if broken else 0.5, func():
			if e.dead or e.veiled:
				return
			Sfx.play("boss_roar", 0.0, 0.7)
			for p in Player.living(e.get_tree()):
				p.add_trauma(0.5)
			m._banner(["", "THE KING TAKES UP THE WARDEN'S STORM", "THE KING BURNS WITH THE MATRIARCH'S RAGE"][mini(stage, 2)], 2.5))

# ---------------- The Rot King ----------------
func _king(R, d: float) -> void:
	if _ring_t > 0.0:
		_ring_t -= TICK
		if _ring_t <= 0.0:
			e._shoot_ring(e._ring_off + PI / e.BOSS2_RING_SHOTS)
	if cd["slam"] <= 0.0 and d < e.M_SLAM_RADIUS - 0.5:
		cd["slam"] = 4.5
		_slam(0.8)
	elif stage >= 2 and cd["charge"] <= 0.0 and d > e.M_CHARGE_FROM:
		cd["charge"] = 8.0
		e._tell("m_charge", 0.8)
	elif stage == 1 and cd["ring"] <= 0.0:
		cd["ring"] = 4.5
		cd["aim"] = maxf(cd["aim"], 1.6)
		_ring_t = 0.5
		e._tell("ring", 0.5)
	elif stage == 1 and cd["wave"] <= 0.0:
		cd["wave"] = 9.0
		e._tell("moves", 0.6)
		for i in 2:
			R.wave(e.global_position, 9.0, 22.0, 15.0 * e._hit_power(), 0.7 + i * 0.9, ROT, e)
	elif stage != 1 and cd["crown"] <= 0.0 and d < 26.0:
		cd["crown"] = 6.5
		_crown(R)
	elif stage >= 2 and cd["rain"] <= 0.0:
		cd["rain"] = 7.0
		e._tell("m_rain", 0.4)
	elif stage == 1 and cd["aim"] <= 0.0:
		cd["aim"] = 2.8
		e._tell("aim", 0.4)
	elif stage != 1 and cd["fan"] <= 0.0 and d < 26.0:
		cd["fan"] = 3.2
		e._tell("m_fan", 0.45)
const TICK := 1.0 / 60.0

## His own: a crown of rot opens round him, spokes that turn a step between the first and the second.
## Stand between them, then step aside
func _crown(R) -> void:
	e._tell("moves", 0.8)
	var arms := 6
	_turn += 0.4
	for again in 2:
		for k in arms:
			var a := _turn + (k + again * 0.5) * TAU / arms
			for i in 6:
				R.zone(e.global_position + Vector3(cos(a), 0, sin(a)) * (3.4 + i * 2.7), 1.55 + i * 0.12, 1.0 + again * 0.95 + i * 0.05, CROWN_DMG * e._hit_power(), {"col": ROT, "by": e})
