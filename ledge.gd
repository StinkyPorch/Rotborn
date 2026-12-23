class_name Ledge
extends Node3D
## What's above the ground floor (2026-12-23): a broken ring. It replaced the raised walkway that ran all
## round the map behind a 40 coin lock. Solid cliffs go up to the roof; one ledge is left on each side,
## 13 m up, over one of the map's four areas, each with a job and a reward (ledge_jobs.gd). Ways up:
##   corners   steps of mushroom caps up to a big cap, and from it cap by cap to that side's ledge
##   springs   one under each ledge: throws you straight up onto it
##   vines     from each ledge down to the middle of the map
## Enemies climb after you by themselves (climb.gd). The high places are dry when the rot rises
## (round_events.gd). What it all looks like is in ring_looks.gd; the rules on the ground in area_rules.gd.
## Built with the map's dice, so every screen of a co-op game gets the same one. Springs and vines move a
## hero on the screen that moves it.
##
## Sides: 0 north (-Z), 1 east (+X), 2 south (+Z), 3 west (-X). Positions on a side use
## (along, depth): along runs along the cliff, depth is outward from the cliff's foot
## (negative = out over the ground floor).

const Looks := preload("res://ring_looks.gd")
const FLOOR := Scenery.FLOOR
const ARENA := Scenery.ARENA
const H := Scenery.RING_H
const RIM_LAYER := 1 << 3    # things only heroes bump into (tunnels.gd)
const LEDGE_HALF := 13.0     # half a ledge's length
const CORNER := 46.5         # the big caps: this far out both ways
const CORNER_TOP := 7.2
const CHAIN := [[37.0, 8.4, 2.9, -5.5], [30.0, 9.8, 2.8, -5.5], [23.2, 11.1, 2.8, -5.5], [16.8, 12.3, 2.5, -3.6]]   # corner to ledge: along, top, radius, depth
const SPRING_R := 1.5
const SPRING_RISE := H + 3.2
const VINE_SPEED := 19.0

static var current: Ledge

var T: Dictionary
var sc: Node3D                # scenery.gd
var fixed := Node3D.new()     # still shapes: textured with the map, then merged (finish)
var body := StaticBody3D.new()
var springs: Array = []       # [pos, speed up]
var vines: Array = []         # [from, to]
var ways: Array = []          # [foot, top]: how a bot gets up
var stairs: Array = []        # the first step of each corner's stairs, on the floor beside it
var safe_spots: Array = []    # dry places to stand, well above the rot
var jobs: Node3D              # ledge_jobs.gd
var areas: Node3D             # area_rules.gd
var _top_mat: Material
var _riding := {}             # hero -> [vine, metres along]
var _rest := {}               # hero -> seconds until the next spring or vine

func _enter_tree() -> void:
	current = self

func _exit_tree() -> void:
	if current == self:
		current = null

static func normal(side: int) -> Vector3:
	return [Vector3(0, 0, -1), Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(-1, 0, 0)][side]

static func tangent(side: int) -> Vector3:
	return [Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(-1, 0, 0), Vector3(0, 0, -1)][side]

static func side_point(side: int, along: float, depth: float, y: float = 0.0) -> Vector3:
	return normal(side) * (FLOOR + depth) + tangent(side) * along + Vector3(0, y, 0)

func build(theme: Dictionary, top_mat: Material) -> void:
	T = theme
	_top_mat = top_mat if top_mat != null else Gfx.material(T["floor_b"], false)
	sc = get_parent()
	add_child(fixed)
	add_child(body)
	for i in 4:
		_build_side(i)
	for i in 4:
		_build_corner(i)
		_build_ways(i)
	sc.healing = load("res://healing_pool.gd").new()
	sc.add_child(sc.healing)
	sc.healing.build(sc)
	areas = load("res://area_rules.gd").new()
	add_child(areas)
	areas.build(self)
	jobs = load("res://ledge_jobs.gd").new()
	add_child(jobs)
	jobs.build(self)

## The map is up and textured: merge the still parts
func finish() -> void:
	Gfx.bake(fixed, 40.0)

# ---------------- Rock ----------------
func _build_side(i: int) -> void:
	_rock(i, -FLOOR, -LEDGE_HALF, Scenery.CEILING_Y)
	_rock(i, LEDGE_HALF, FLOOR, Scenery.CEILING_Y)
	Looks.crags(self, i, -FLOOR, -LEDGE_HALF - 2.0, H - 1.0)
	Looks.crags(self, i, LEDGE_HALF + 2.0, FLOOR, H - 1.0)
	Looks.crags(self, i, -LEDGE_HALF, LEDGE_HALF, H, ARENA - FLOOR)   # behind the ledge (these are solid: you can stand by them)
	_rock(i, -LEDGE_HALF, LEDGE_HALF, H)
	Looks.ledge_top(self, i, LEDGE_HALF, _top_mat)
	for a in [-8.0, 0.0, 8.0]:
		safe_spots.append(side_point(i, a, 5.0, H + 0.1))

## Solid cliff along a side from a0 to a1, h high
func _rock(side: int, a0: float, a1: float, h: float) -> void:
	_slab(side, a0, a1, 0.0, h, 0.0, ARENA - FLOOR)

func _slab(side: int, a0: float, a1: float, y0: float, y1: float, d0: float, d1: float) -> void:
	var size := Vector3(a1 - a0, y1 - y0, d1 - d0) if side % 2 == 0 else Vector3(d1 - d0, y1 - y0, a1 - a0)
	solid_box(side_point(side, (a0 + a1) * 0.5, (d0 + d1) * 0.5, (y0 + y1) * 0.5), size)
	Looks.cliff_part(self, side, a0, a1, y0, y1, d0, d1)

func solid_box(at: Vector3, size: Vector3) -> void:
	var bs := BoxShape3D.new()
	bs.size = size
	_shape(at, bs)

func solid_cyl(at: Vector3, r: float, h: float) -> void:
	var cy := CylinderShape3D.new()
	cy.radius = r
	cy.height = h
	_shape(at, cy)

func _shape(at: Vector3, s: Shape3D) -> void:
	var cs := CollisionShape3D.new()
	cs.shape = s
	cs.position = at
	body.add_child(cs)

# ---------------- Caps, springs, vines ----------------
static func corner_at(i: int) -> Vector3:   # between side i and the next
	return (normal(i) + tangent(i)) * CORNER + Vector3(0, CORNER_TOP, 0)

## Steps from the ground to the big cap in the corner, then cap by cap to side i's ledge
func _build_corner(i: int) -> void:
	var c := corner_at(i)
	var inward := -(normal(i) + tangent(i)).normalized()
	var across := Vector3(-inward.z, 0, inward.x)
	var prev := Vector3.ZERO
	for k in 4:
		var p := c + inward.rotated(Vector3.UP, lerpf(1.0, 0.0, k / 3.0)) * (15.5 - k * 2.4)
		p.y = 1.3 + k * 1.5
		_cap(p, 2.5 - k * 0.1, i)
		if k == 0:
			prev = Vector3(p.x, 0, p.z) + across * 3.4
			stairs.append(prev)
		ways.append([prev, p])
		prev = p
	_cap(c, 5.2, i)
	ways.append([prev, c])
	prev = c
	for q in CHAIN:
		var p := side_point(i, q[0], q[3], q[1])
		_cap(p, q[2], i)
		ways.append([prev, p])
		prev = p
	ways.append([prev, side_point(i, LEDGE_HALF - 1.0, 1.5, H)])

## A walkable cap r wide with its top at `at`, on a stem down to the floor
func _cap(at: Vector3, r: float, area: int) -> void:
	Looks.cap(self, at, r, area, true)
	solid_cyl(at + Vector3(0, -0.35, 0), r * 0.93, 0.7)
	var foot := Vector3(at.x, 0, at.z)
	var h := at.y - 0.5
	solid_cyl(foot + Vector3(0, h * 0.5, 0), clampf(r * 0.2, 0.45, 1.1), h)
	sc._reserve(foot, r * 0.7 + 1.0, true)
	if r > 5.0:   # (room for a team)
		for q: Vector3 in [Vector3(-2, 0.1, 0), Vector3(2, 0.1, 0)]:
			safe_spots.append(at + q)

func _build_ways(i: int) -> void:
	var at := side_point(i, -9.0, -5.0)   # a spring under the ledge's other end
	Looks.spring(self, at, i)
	springs.append([at, sqrt(2.0 * 24.0 * SPRING_RISE)])
	sc._reserve(at, SPRING_R + 1.2, true)
	ways.append([at, side_point(i, -9.0, 2.0, H)])
	var a := side_point(i, 8.5, 2.2, H)   # and a vine from it to the middle
	var b := normal(i) * 13.0 + tangent(i) * 10.0
	Looks.vine(self, a, b)
	vines.append([a, b])
	for k in 14:   # nothing tall under it
		var z := a.lerp(b, k / 13.0)
		sc._reserve(Vector3(z.x, 0, z.z), 1.4, k > 11)

## Throw a hero up. Runs on the screen that moves it: a joined player's own is told by the host.
static func throw(p, up: float) -> void:
	if p.net_puppet:
		if Net.is_host() and p.net_peer > 1:
			Net.event_to(p.net_peer, "event", ["throw", [up]])
		return
	p.moves.stop()
	p.moves._up = up   # (hero_moves.gd launch gives the push on the hero's next tick)
	p.jumps_left = p.max_jumps
	p._fall_top = p.global_position.y
	p.soft_land = true

## How high the rot stands (round_events.gd), far below the map when there's none
func _rot() -> float:
	var main = sc.get_parent()
	return main.round_ev.level if main != null and main.get("round_ev") != null else -20.0

func _physics_process(delta: float) -> void:
	var rot := _rot()
	for p in Player.all_heroes(get_tree()):
		if p.net_puppet:   # (moved by its own screen)
			continue
		var id: int = p.get_instance_id()
		_rest[id] = float(_rest.get(id, 0.0)) - delta
		if p.is_dead:
			_riding.erase(id)
			continue
		if _riding.has(id):
			_ride(p, id, delta)
			continue
		if _rest[id] > 0.0:
			continue
		var at: Vector3 = p.global_position
		if over_spring(at, rot) and p.velocity.y < 1.0:
			for s in springs:
				var d: Vector3 = at - s[0]
				if Vector2(d.x, d.z).length() < SPRING_R:
					throw(p, s[1])
					_rest[id] = 0.5
					Fx.burst(sc.get_parent(), at + Vector3(0, 0.4, 0), Color(1.0, 0.6, 0.85), 14, 6.0, 0.1)
					p._sfx("jump", 0.0, 0.7)
					break
			continue
		if rot > -1.0:   # (the vines end in the rot)
			continue
		for z in vines:
			var d: Vector3 = at - z[0]
			if absf(d.y) < 1.5 and Vector2(d.x, d.z).length() < 1.4 and p.is_on_floor():
				_riding[id] = [z, 0.0]
				p._sfx("slide", -2.0, 1.4)
				break

## On a spring, or on the rot right over one: they still throw through it
func over_spring(at: Vector3, rot: float) -> bool:
	for s in springs:
		var d: Vector3 = at - s[0]
		if d.y > -0.4 and d.y < maxf(0.9, rot - s[0].y + 0.6) and Vector2(d.x, d.z).length() < SPRING_R:
			return true
	return false

func _ride(p, id: int, delta: float) -> void:
	var z: Array = _riding[id][0]
	var a: Vector3 = z[0]
	var b: Vector3 = z[1]
	var long := a.distance_to(b)
	_riding[id][1] += VINE_SPEED * delta
	var f: float = _riding[id][1] / long
	var dir := (b - a) / long
	if f >= 1.0 or (p.is_local and Input.is_action_just_pressed("jump") and _riding[id][1] > 2.0):
		_riding.erase(id)
		_rest[id] = 1.2
		p.velocity = Vector3(dir.x, 0, dir.z) * 9.0
		p._fall_top = p.global_position.y
		return
	p.moves.stop()
	p.global_position = a.lerp(b, f) + Vector3(0, 0.3 - sin(f * PI) * long * 0.03, 0)
	p.velocity = Vector3(dir.x, 0, dir.z) * 2.0
	p._fall_top = p.global_position.y

# ---------------- Getting up there (test bots; enemies climb) ----------------
## The next place to walk (or jump) to from `from` on the way up to `goal`
func waypoint(from: Vector3, goal: Vector3) -> Vector3:
	if goal.y < from.y + 1.8:
		return goal
	var at := -1
	var bd := INF
	for k in ways.size():
		var top: Vector3 = ways[k][1]
		if top.y < from.y + 0.6 or top.y > goal.y + 2.5:
			continue
		var foot: Vector3 = ways[k][0]
		if absf(foot.y - from.y) > 1.0:
			continue
		var d := Vector2(from.x - foot.x, from.z - foot.z).length()
		if d < 3.2 and foot.y > 0.5:   # standing on that cap: on to the next
			return top
		d += top.distance_to(goal) * 0.5
		if d < bd:
			bd = d
			at = k
	if at < 0:
		return goal
	var f: Vector3 = ways[at][0]
	return ways[at][1] if Vector2(from.x - f.x, from.z - f.z).length() < 1.3 else f
