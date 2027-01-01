extends RefCounted
## (Loaded by path: const Climb := preload("res://climb.gd") in enemy.gd)
## Enemies climb (2026-12-22): no rock, ruin, pillar, cliff or cap is a safe place to stand.
##
## An enemy that walks into something while its hero is up on it (or while the way round is much
## longer than the way over: nav_grid.gd _nav_over) plans one climb with a few rays: up the face,
## over the lip, onto the first flat bit. Then it just follows those points (no physics at all
## while it climbs, so a climbing enemy is cheaper than a walking one). It walks off the other
## side by itself and slides down (enemy.gd SLIDE_SPEED).
## Within reach of its hero on the way up, it clings there and swings, so a pillar top with no
## room for two isn't safe either. Under something it can't climb (an arch) it
## leaps up after LEAP_WAIT s.

const SPEED := 0.85          # climb speed, times its walk speed...
const SPEED_MIN := 3.2       # ...no slower than this (m/s)...
const SPEED_MAX := 6.5       # ...and no faster
const UP := 1.0              # a hero this much higher counts as up on something
const UP_LOW := 0.3          # ...or this much, when they stand on a thing and not on the ground (2026-12-29: anything knee-high was safe)
const STEP := 0.5            # looks at the ground every this far ahead
const COLS := 14             # ...this many times
const FACE_STEP := 1.3       # a ray at the wall's face every this far up
const REPLAN := 0.4          # seconds before the next try after a failed plan
const GIVE_UP := 7.0         # the way over turned out longer: walks round for this long
const PLANS_PER_FRAME := 2   # all enemies together
const LEAP_WAIT := 1.4
const LEAP_SPEED := 13.0

static var _frame := -1
static var _plans := 0

## Is that spot up on something, for this enemy?
static func is_up(e, goal: Vector3) -> bool:
	var rise: float = goal.y - e.global_position.y
	return rise >= UP or rise >= UP_LOW and e.target.perched

static func _budget() -> bool:
	var f := Engine.get_physics_frames()
	if f != _frame:
		_frame = f
		_plans = 0
	_plans += 1
	return _plans <= PLANS_PER_FRAME

static func climb_speed(e) -> float:
	return clampf(e.speed * SPEED, SPEED_MIN, SPEED_MAX) * Enemy.omen_speed

## Where to walk for a hero who is up on something: the floor under them (nav_grid.gd finds the
## way), then the last few metres straight at them. Sets e._at_foot when it's there.
static func floor_goal(e, goal: Vector3) -> Vector3:
	e._at_foot = false
	var grid = Enemy.NavGrid.current
	var from: Vector3 = e.global_position
	if grid == null or not is_up(e, goal) or goal != e.target.global_position:
		return goal
	if Enemy.Caves.current != null:   # in the caves or on the dragon: to the foot of the way in
		var way: PackedVector3Array = Enemy.Caves.current.way_in(from, goal)
		if not way.is_empty():
			var foot := Vector3(way[0].x, from.y, way[0].z)
			var off := Vector2(foot.x - from.x, foot.z - from.z).length()
			e._at_foot = off < 1.6 + e.body_r or (e.blocked or e._stuck_n >= 2) and off < 7.0
			return goal if e._at_foot else foot
	var lim := Scenery.FLOOR - 0.6
	var g := Vector3(clampf(goal.x, -lim, lim), 0.0, clampf(goal.z, -lim, lim))
	var gap := Vector2(g.x - from.x, g.z - from.z).length()
	var near: bool = gap < 3.0 + e.body_r or (e.blocked and gap < 9.0)   # (or up against something close to it)
	if not near and not e._nav_path.is_empty():   # the way there ends as close as you can walk
		var last: Vector2 = e._nav_path[-1]
		near = e._nav_i >= e._nav_path.size() - 1 and last.distance_to(Vector2(from.x, from.z)) < 1.2
	if near or not grid.on_floor(from):
		e._at_foot = true
		return goal
	g.y = grid.sc.ground_y(g.x, g.z)
	return g

## Called while it walks: true when it has started to climb (or leap)
static func watch(e, goal: Vector3, delta: float) -> bool:
	e._climb_cd -= delta
	var here: Vector3 = e.global_position
	var up: bool = e._at_foot
	if up and Enemy.Caves.current != null:
		var way: PackedVector3Array = Enemy.Caves.current.way_in(here, goal)
		if not way.is_empty():
			if e._climb_cd > 0.0 or not _budget():
				return false
			e._climb_cd = REPLAN
			_begin(e, way, true, false)
			return true
	if up and e.is_on_floor() and Vector2(goal.x - here.x, goal.z - here.z).length() < 5.0:
		e._leap_wait += delta
		if e._leap_wait > LEAP_WAIT and _budget():
			e._leap_wait = -randf_range(0.0, 1.2)   # (a pack takes turns)
			if _leap(e):
				return true
	else:
		e._leap_wait = minf(e._leap_wait, 0.0)
	if e._climb_cd > 0.0 or not (e.blocked or e._stuck_n >= 2):
		return false
	var grid = Enemy.NavGrid.current
	if not (up or e._nav_over or e._stuck_n >= 2 or grid == null or not grid.on_floor(here)):
		return false   # the ordinary way: round it
	if not _budget():
		return false
	e._climb_cd = REPLAN
	var pts := plan(e, goal, up)
	if pts.is_empty():
		if e._nav_over:   # can't be climbed: walk round after all
			e._over_no = GIVE_UP
			e._nav_age = 99.0
		return false
	if e._nav_over and not up:
		var secs := _length(here, pts) / climb_speed(e) + here.distance_to(goal) / maxf(e.speed, 1.0)
		if secs > e._nav_len / maxf(e.speed, 1.0):
			e._over_no = GIVE_UP
			e._nav_age = 99.0
			return false
	_begin(e, pts, up, false)
	return true

static func _begin(e, pts: PackedVector3Array, up: bool, leap: bool) -> void:
	e.climbing = true
	e._climb_pts = pts
	e._climb_i = 0
	e._climb_up = up
	e._climb_leap = leap
	e._climb_check = 0.5
	e._climb_hang = false
	e._leap_wait = 0.0
	e._stuck_n = 0
	e._detour_t = 0.0
	e.velocity = Vector3.ZERO
	if e.kind == "burrower" and e.burrowed:   # nothing to dig through up there
		e.set_burrowed(false)
		e._surface_t = 6.0

static func _length(from: Vector3, pts: PackedVector3Array) -> float:
	var l := 0.0
	for p in pts:
		l += from.distance_to(p)
		from = p
	return l

static func _ray(space: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, b, 1)
	q.hit_from_inside = true
	return space.intersect_ray(q)

## The highest ground at p below y0. Starting inside rock, it looks again from far above.
static func _column(space: PhysicsDirectSpaceState3D, p: Vector3, y0: float, low: float) -> Dictionary:
	var h := _ray(space, Vector3(p.x, y0, p.z), Vector3(p.x, low, p.z))
	if not h.is_empty() and (h["normal"] as Vector3).length_squared() < 0.5:
		if y0 < 0.0:
			return {}
		h = _ray(space, Vector3(p.x, Scenery.RING_H + 14.0, p.z), Vector3(p.x, low, p.z))
	return h

## Points up the wall in front and onto the first flat bit past its edge; empty = nothing to climb
static func plan(e, to: Vector3, up: bool) -> PackedVector3Array:
	var out := PackedVector3Array()
	var space: PhysicsDirectSpaceState3D = e.get_world_3d().direct_space_state
	var from: Vector3 = e.global_position
	var flat := Vector3(to.x - from.x, 0, to.z - from.z)
	var dist := flat.length()
	if dist < 0.2:
		return out
	var dir := flat / dist
	var r: float = e.body_r
	var y0 := maxf(from.y, to.y if up else from.y) + 3.5
	var tn = Enemy.TunnelNet.current
	if tn != null and tn.underground(from):
		y0 = minf(y0, Enemy.TunnelNet.CEIL - 0.15)
	var step := maxf(STEP, r * 0.7)
	var prev := from
	var rose := -1
	for i in COLS:
		var x := r + 0.15 + i * step
		var last := up and x >= dist
		if last:
			x = dist
		var p := from + dir * x
		if maxf(absf(p.x), absf(p.z)) > Scenery.ARENA - 1.0 or (rose < 0 and x > r * 2.0 + 2.2):
			break
		var h := _column(space, p, y0, from.y - 3.0)
		if h.is_empty():
			break
		p.y = (h["position"] as Vector3).y
		var rise := p.y - prev.y
		if rise > (0.45 if not up else 0.25):   # up the face: hug it, whatever its shape
			rose = i
			var along := Vector2(prev.x - from.x, prev.z - from.z).length()
			var y := prev.y + 0.6
			while y < p.y:
				var a := from + dir * (along - 1.2)
				a.y = y
				var f := _ray(space, a, a + dir * (1.2 + step + 1.0))
				var at := along
				if not f.is_empty() and (f["normal"] as Vector3).length_squared() > 0.5:
					at = clampf(along - 1.2 + a.distance_to(f["position"]) - r * 0.9, along - 1.2, along + step)
				out.append(from + dir * at + Vector3(0, y - from.y, 0))
				y += FACE_STEP
			var top: Vector3 = out[-1] if not out.is_empty() else prev
			top.y = p.y + 0.1
			out.append(top)
		elif rise < -0.9:
			if rose < 0:
				return PackedVector3Array()   # a drop, not a wall
			break
		out.append(p + Vector3(0, 0.06, 0))
		prev = p
		if last or (rose >= 0 and i > rose and (h["normal"] as Vector3).y > 0.75):
			break
	return out if rose >= 0 else PackedVector3Array()

## Straight up at a hero with nothing to climb: a crouch, then a jump in an arc to beside them
static func _leap(e) -> bool:
	var hero: Vector3 = e.target.global_position
	var from: Vector3 = e.global_position
	var tn = Enemy.TunnelNet.current
	if tn != null and tn.underground(from) != tn.underground(hero):
		return false
	if absf(e.target.velocity.y) > 1.0 and e.target.rooted < 0.5:   # (mid jump: they'll be down in a moment. One wedged between two stones keeps "falling": not safe there)
		return false
	var space: PhysicsDirectSpaceState3D = e.get_world_3d().direct_space_state
	var back := Vector3(from.x - hero.x, 0, from.z - hero.z)
	back = back.normalized() if back.length() > 0.1 else Vector3.RIGHT
	var reach: float = maxf(minf(e.body_r + 0.7, maxf(e.attack_range, 1.4) * 0.8), 0.8)
	var land := hero + back * reach + Vector3(0, -0.2, 0)   # (nothing to stand on: it hangs on there)
	for a: float in [0.0, 0.9, -0.9, 1.8, -1.8, PI]:
		var p: Vector3 = hero + back.rotated(Vector3.UP, a) * (e.body_r + 0.7)
		var h := _ray(space, p + Vector3(0, 0.8, 0), p + Vector3(0, -0.9, 0))
		if not h.is_empty() and (h["normal"] as Vector3).y > 0.7:
			land = (h["position"] as Vector3) + Vector3(0, 0.05, 0)
			break
	var pts := PackedVector3Array()
	var hop := 1.2
	for k in range(1, 9):
		var t := k / 8.0
		var q := from.lerp(land, t)
		q.y = from.y + (land.y - from.y) * sin(t * PI * 0.5) + sin(t * PI) * hop
		pts.append(q)
	_begin(e, pts, true, true)
	e._climb_crouch = 0.4
	Fx.burst(e.get_parent(), from + Vector3(0, 0.3, 0), DungeonTheme.c("floor_a").lightened(0.2), 10, 3.0, 0.1)
	Sfx.play("skitter", -5.0, 1.0, from)
	return true

static func stop(e) -> void:
	e.climbing = false
	e._climb_pts = PackedVector3Array()
	e._climb_cd = 0.15
	e.velocity = Vector3.ZERO
	e.blocked = false
	e._nav_age = 99.0
	e._stuck_clock = 0.0
	e._stuck_from = e.global_position

## One tick on the wall
static func tick(e, delta: float) -> void:
	var here: Vector3 = e.global_position
	var to: Vector3 = e.target.global_position - here
	var d := Vector2(to.x, to.z).length()
	var face := Vector3(to.x, 0, to.z)
	var close: bool = e.attack_range > 0.0 and d < e.attack_range * 0.85 and e._reaches(to.y)
	e.attack_cd -= delta
	e._melee(delta, d)
	if e.kind == "bloater" and d < 2.2 and absf(to.y) < 1.8:
		e.die()
		return
	e._animate(delta, not close)
	if close and (e._climb_i < e._climb_pts.size() or e._climb_hang):   # near enough to hit: hang on right there
		if d > 0.05:
			e.rotation.y = atan2(face.x, face.z)
		return
	if e._climb_crouch > 0.0:
		e._climb_crouch -= delta
		return
	e._climb_check -= delta
	if e._climb_check <= 0.0:
		e._climb_check = 0.5
		if e._climb_up and to.y < -1.5 and not e._climb_leap:   # they've jumped down: let go
			stop(e)
			return
	if e._climb_i >= e._climb_pts.size():
		stop(e)
		return
	var left: float = (LEAP_SPEED * Enemy.omen_speed if e._climb_leap else climb_speed(e)) * e._chill_mult() * delta
	while left > 0.0 and e._climb_i < e._climb_pts.size():
		var p: Vector3 = e._climb_pts[e._climb_i]
		var gap := here.distance_to(p)
		if gap > left:
			here = here.move_toward(p, left)
			left = 0.0
		else:
			here = p
			left -= gap
			e._climb_i += 1
			if e._climb_i == e._climb_pts.size():   # nothing underfoot at the end: it holds on by its claws
				var f := _ray(e.get_world_3d().direct_space_state, here + Vector3(0, 0.4, 0), here + Vector3(0, -0.6, 0))
				e._climb_hang = f.is_empty()
	var went := Vector3(here.x - e.global_position.x, 0, here.z - e.global_position.z)
	e.global_position = here
	if d > 0.3:
		e.rotation.y = lerp_angle(e.rotation.y, atan2(face.x, face.z) if e._climb_up or went.length() < 0.01 else atan2(went.x, went.z), minf(1.0, 12.0 * delta))
