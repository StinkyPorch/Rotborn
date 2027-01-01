class_name Ledge
extends Node3D
## (2027-01-01, the user's: along the ledges, through the caves and across the dragon, but not on top of the caves. The
## jobs, bells, vines and cannon flowers up there are gone.)
## What's above the ground floor (2026-12-23): a broken ring. It replaced the raised walkway that ran all
## round the map behind a 40 coin lock. Solid cliffs go up to the roof; one ledge is left on each side,
## 13 m up, over one of the map's four areas, each with a job and a reward (ledge_jobs.gd). Ways up:
##   corners   steps of mushroom caps up to a big cap, and from it cap by cap into the cave above, which joins
##             both ledges round that corner (ring_caves.gd)
##   vines     hang from a lookout in every corner: walk into one to climb it
##   springs   one under each ledge: throws you straight up onto it
##   flowers   one on each ledge fires you down to the middle of the map (playthings.gd)
## Enemies climb after you by themselves (climb.gd). The high places are dry when the rot rises
## (round_events.gd). What it all looks like is in ring_looks.gd; the rules on the ground in area_rules.gd.
## Built with the map's dice, so every screen of a co-op game gets the same one. Springs move a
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
const LEDGE_HALF := 13.0 * Scenery.WIDER     # half a ledge's length
const CORNER := 46.5 * Scenery.WIDER         # the big caps: this far out both ways
const CORNER_TOP := 7.2
const STEPS := [[15.0, 0.9, 2.4], [11.0, 0.25, 2.3]]   # up to the corner's big cap: how far from it, turned by, radius (2026-12-26: were four, too easy)
const CHAIN := [[31.5, 9.2, 2.6, -10.4], [21.5, 11.2, 2.6, -11.6]]   # corner to the cave's first opening: along, top, radius, depth (ring_caves.gd)
const SPRING_R := 1.5
const LEDGE_RISE := H + 3.2    # the springs under the ledges
const SPRING_TOUCH := SPRING_R + 0.6   # (its cap is solid: walking up against it counts too)
const SPRING_RISE := CORNER_TOP + 3.4
const SPRING_OUT := 7.9       # how far from the middle of the corner's cap it stands
const LID := 25.0             # no hero gets higher than this

static var current: Ledge

var T: Dictionary
var sc: Node3D                # scenery.gd
var fixed := Node3D.new()     # still shapes: textured with the map, then merged (finish)
var body := StaticBody3D.new()
var springs: Array = []       # [pos, speed up]
var ways: Array = []          # [foot, top]: how a bot gets up
var stairs: Array = []        # the first step of each corner's stairs, on the floor beside it
var safe_spots: Array = []    # dry places to stand, well above the rot
var areas: Node3D             # area_rules.gd
var caves: Node3D             # ring_caves.gd
var _top_mat: Material
var _rest := {}               # hero -> seconds until the next spring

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
	if load("res://ring_caves.gd").ok():
		caves = load("res://ring_caves.gd").new()
		add_child(caves)
		caves.build(self)
	sc.healing = load("res://healing_pool.gd").new()
	sc.add_child(sc.healing)
	sc.healing.build(sc)
	sc.rides = load("res://map_rides.gd").new()   # (vents and spinning caps, before the floor fills up)
	sc.add_child(sc.rides)
	sc.rides.build(sc)
	areas = load("res://area_rules.gd").new()
	add_child(areas)
	areas.build(self)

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
	_build_rim(i)
	for a in [-8.0, 0.0, 8.0]:
		safe_spots.append(side_point(i, a, 5.0, H + 0.1))

## The ragged edge juts out over the drop, and what stands up there is solid (tools/blender/cavern_ledges.py)
const RIM := 1.5
const RIMS := [[[-1.0, 6.4, 2.6]], [[-3.4, 4.6, 1.6], [4.2, 3.6, 0.9]], [[1.2, 5.2, 1.8], [-4.0, 3.2, 0.6]], [[0.0, 8.2, 5.0]]]   # circles: along, radius, depth
const STANDING := [   # along, depth, radius, height
	[[-9.6, 8.0, 0.75, 7.0], [-7.0, 10.3, 0.75, 7.0], [-3.6, 11.2, 0.75, 7.0], [3.6, 11.2, 0.75, 7.0], [7.0, 10.3, 0.75, 7.0], [9.8, 7.6, 0.75, 2.6], [-5.7, -1.0, 0.7, 2.3], [4.4, -0.2, 0.7, 1.5]],
	[[-9.3, 9.2, 0.95, 7.0], [9.4, 9.6, 0.85, 6.0], [-5.4, 11.2, 0.5, 4.0], [5.8, 11.4, 0.5, 4.0]],
	[[-9.6, 8.4, 1.3, 3.0], [9.8, 8.8, 1.3, 3.0], [-5.2, 11.2, 0.9, 2.0], [5.4, 11.3, 0.9, 2.0]],
	[[0.0, 11.2, 2.7, 1.5], [-3.2, 9.4, 1.9, 0.75], [2.9, 9.3, 1.7, 0.55], [-9.6, 8.6, 0.5, 5.0], [9.8, 9.2, 0.55, 5.0]]]

func _build_rim(i: int) -> void:
	if not Looks.Models.has_places():
		return
	var strip := Vector3(LEDGE_HALF * 2.0, 1.2, RIM) if i % 2 == 0 else Vector3(RIM, 1.2, LEDGE_HALF * 2.0)
	solid_box(side_point(i, 0.0, -RIM * 0.5, H - 0.6), strip)
	for c in RIMS[i]:
		solid_cyl(side_point(i, c[0], c[2], H - 0.6), c[1], 1.2)
	for c in STANDING[i]:
		solid_cyl(side_point(i, c[0], c[1], H + c[3] * 0.5), c[2], c[3])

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

# ---------------- Caps and springs ----------------
static func corner_at(i: int) -> Vector3:   # between side i and the next
	return (normal(i) + tangent(i)) * CORNER + Vector3(0, CORNER_TOP, 0)

## Steps from the ground to the big cap in the corner
func _build_corner(i: int) -> void:
	var c := corner_at(i)
	var inward := -(normal(i) + tangent(i)).normalized()
	var across := Vector3(-inward.z, 0, inward.x)
	var prev := Vector3.ZERO
	for k in STEPS.size():
		var p: Vector3 = c + inward.rotated(Vector3.UP, STEPS[k][1]) * STEPS[k][0]
		p.y = CORNER_TOP * (k + 1) / (STEPS.size() + 1.0)
		_cap(p, STEPS[k][2], i)
		if k == 0:
			prev = Vector3(p.x, 0, p.z) + across * 5.4   # (clear of its rim)
			stairs.append(prev)
		ways.append([prev, p])
		prev = p
	_cap(c, 5.2, i)
	ways.append([prev, c])
	prev = c
	for q in CHAIN:
		var p := side_point(i, q[0] * Scenery.WIDER, q[3] * Scenery.WIDER, q[1])
		_cap(p, q[2], i)
		ways.append([prev, p])
		prev = p
	ways.append([prev, side_point(i, 21.0 * Scenery.WIDER, -5.0, H)])   # (into the cave)

## A walkable cap r wide with its top at `at`, on a stem down to the floor
func _cap(at: Vector3, r: float, area: int) -> void:
	Looks.cap(self, at, r, area, true)
	var disc := at + Vector3(0, -0.35, 0)
	if at.y < 3.0:   # the first step: heroes walk under its rim (they hit their heads on a 0.7 m slab nobody can see). Enemies and their paths keep it
		_slab_for(disc, r * 0.93, 0.7, 1, Scenery.WRAPS)
		_slab_for(at + Vector3(0, -0.06, 0), r * 0.93, 0.12, RIM_LAYER, "")
	else:
		solid_cyl(disc, r * 0.93, 0.7)
	var foot := Vector3(at.x, 0, at.z)
	var h := at.y - 0.5
	solid_cyl(foot + Vector3(0, h * 0.5, 0), clampf(r * 0.2, 0.45, 1.1), h)
	sc._reserve(foot, r * 0.7 + 1.0, true)
	if r > 5.0:   # (room for a team)
		for q: Vector3 in [Vector3(-2, 0.1, 0), Vector3(2, 0.1, 0)]:
			safe_spots.append(at + q)

func _slab_for(at: Vector3, r: float, h: float, layer: int, group: String) -> void:
	var b := StaticBody3D.new()
	b.collision_layer = layer
	b.collision_mask = 0
	if group != "":
		b.add_to_group(group)
	var cy := CylinderShape3D.new()
	cy.radius = r
	cy.height = h
	var cs := CollisionShape3D.new()
	cs.shape = cy
	cs.position = at
	b.add_child(cs)
	add_child(b)

func _build_ways(i: int) -> void:
	var c := corner_at(i)   # a spring beside each corner's cap
	var at := Vector3(c.x, 0, c.z) - tangent(i) * SPRING_OUT + normal(i) * 1.5
	Looks.spring(self, at, i)
	springs.append([at, sqrt(2.0 * 24.0 * SPRING_RISE), (Vector3(c.x, 0, c.z) - at).normalized()])
	sc._reserve(at, SPRING_R + 1.2, true)
	ways.append([at, c])
	var up := side_point(i, -7.0, -5.4)   # and one under each ledge
	Looks.spring(self, up, i)
	springs.append([up, sqrt(2.0 * 24.0 * LEDGE_RISE), normal(i)])
	sc._reserve(up, SPRING_R + 1.2, true)
	ways.append([up, side_point(i, -6.0, 2.0, H)])

var _roof := {}           # hero -> how long it has been on top of a cave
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
		if p.global_position.y > LID and p.velocity.y > 0.0:
			p.velocity.y = 0.0
			p.moves._up = 0.0
			p.global_position.y = minf(p.global_position.y, LID + 0.2)
		if caves != null and caves.over(p.global_position):   # up on the roof of a cave: it lets nobody stand there
			p.velocity.y = minf(p.velocity.y, 0.0)
			p.moves._up = 0.0
			p.move_and_collide((p.global_position * Vector3(-1, 0, -1)).normalized() * 9.0 * delta)
			_roof[id] = float(_roof.get(id, 0.0)) + delta
			if _roof[id] > 1.2:   # (wedged between rocks: back into the cave under it)
				_roof.erase(id)
				p.place_at(caves.under(p.global_position))
		elif _roof.has(id):
			_roof.erase(id)
		if p.is_dead:
			continue
		if _rest[id] > 0.0:
			continue
		var at: Vector3 = p.global_position
		if over_spring(at, rot) and p.velocity.y < 1.0:
			for s in springs:
				var d: Vector3 = at - s[0]
				if Vector2(d.x, d.z).length() < SPRING_TOUCH:
					throw(p, s[1])
					_rest[id] = 0.5
					Fx.burst(sc.get_parent(), at + Vector3(0, 0.4, 0), Color(1.0, 0.6, 0.85), 14, 6.0, 0.1)
					p._sfx("boing", -3.0, 0.9)
					break


## On a spring, or on the rot right over one: they still throw through it
func over_spring(at: Vector3, rot: float) -> bool:
	for s in springs:
		var d: Vector3 = at - s[0]
		if d.y > -0.4 and d.y < maxf(0.9, rot - s[0].y + 0.6) and Vector2(d.x, d.z).length() < SPRING_TOUCH:
			return true
	return false

# ---------------- Getting up there (test bots; enemies climb) ----------------
## The next place to walk (or jump) to from `from` on the way up to `goal`
func waypoint(from: Vector3, goal: Vector3) -> Vector3:
	if caves != null and from.y > 11.8:
		var w: Vector3 = caves.next(from, goal)
		if w != goal:
			return w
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
