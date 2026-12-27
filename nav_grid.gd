extends RefCounted
## (Loaded by path: const NavGrid := preload("res://nav_grid.gd") in main.gd and enemy.gd)
## Enemy pathing on the ground floor (2026-12-21). The floor is cut into 1 m cells; each one is
## probed against the real collision once the map is built (a box from knee to head height: logs,
## ruins, rocks, pillars, the tower, cliffs) and a ray down (tunnel holes and other drops). Paths
## come from Godot's AStarGrid2D (C++, fast). The other route makers still run first and hand
## this a goal: a tunnel hole or corridor. This only
## finds the way across the floor to that goal, and only when the enemy and the goal are both
## down on the floor.
##
## Each enemy asks again every 0.3-0.5 s. If it can see the goal across free cells it walks
## straight at it; otherwise it follows the path, skipping ahead to the furthest point it can
## see. No path (someone where nobody can walk, say) = the old straight-line steering.
##
## Bosses (3 m across) and the Rot Brute have their own copy of the grid with every obstacle one
## cell fatter: on the normal one they were sent through gaps they don't fit and wedged there.

const CELL := 1.0
const PROBE := Vector3(1.0, 1.15, 1.0)   # the space an enemy needs; its bottom sits STEP above the floor
const STEP := 0.35                       # anything lower than this it steps or slides over
const PROBE_TALL := Vector3(1.0, 3.9, 1.0)   # ...and the room over that a boss needs (5.5 m tall: cliff overhangs)
const FLOOR_BAND := 1.2                  # within this of the ground = "on the floor"

const OVER_MULT := 1.5                   # climbs straight over when the way round is this many times longer...
const OVER_ADD := 5.0                     # ...plus this many metres

static var current = null   # the grid for the map now built (or null)
static var seen: RefCounted = null   # joined screens: only for the minimap's picture (no enemy thinks there)

var astar := AStarGrid2D.new()
var half := 0                 # cells from the middle to the edge
var size := 0
var solid := PackedByteArray()
var astar_big := AStarGrid2D.new()    # the same for big bodies: obstacles one cell fatter
var solid_big := PackedByteArray()
## 1 = open ground: this cell and all eight round it are flat, with nothing at all on them. Enemies
## walk there without the physics engine (enemy.gd _ghost).
var open := PackedByteArray()
var bare := PackedByteArray()   # 1 = just this cell is flat and empty
var heights := PackedFloat32Array()   # the ground's height at each cell's centre (cached: on_floor runs every frame)
var sc: Node3D                # scenery (ground_y, tunnels)
var built_ms := 0

func cell_of(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / CELL) + half, floori(p.z / CELL) + half)

func center(c: Vector2i) -> Vector3:
	var x := (c.x - half + 0.5) * CELL
	var z := (c.y - half + 0.5) * CELL
	return Vector3(x, sc.ground_y(x, z), z)

func inside(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < size and c.y < size

func is_solid(c: Vector2i, big: bool = false) -> bool:
	return not inside(c) or (solid_big if big else solid)[c.y * size + c.x] == 1

static func _new_astar(n: int) -> AStarGrid2D:
	var a := AStarGrid2D.new()
	a.region = Rect2i(0, 0, n, n)
	a.cell_size = Vector2(CELL, CELL)
	a.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	a.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	a.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	a.jumping_enabled = true   # jump point search: paths come back as their turning points, far faster
	a.update()
	return a

## Probe every cell. Needs the map's bodies in the physics space (wait a physics frame or two
## after building it).
static func build(scenery: Node3D) -> RefCounted:
	var t0 := Time.get_ticks_msec()
	var g = load("res://nav_grid.gd").new()
	g.sc = scenery
	g.half = int(ceil(Scenery.FLOOR / CELL))
	g.size = g.half * 2
	g.solid.resize(g.size * g.size)
	g.solid_big.resize(g.size * g.size)
	g.heights.resize(g.size * g.size)
	g.open.resize(g.size * g.size)
	var bare: PackedByteArray = g.bare
	bare.resize(g.size * g.size)
	g.astar = _new_astar(g.size)
	g.astar_big = _new_astar(g.size)
	var space := scenery.get_world_3d().direct_space_state
	var box := BoxShape3D.new()
	box.size = PROBE
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = box
	q.collision_mask = 1
	var tall := BoxShape3D.new()
	tall.size = PROBE_TALL
	var q_tall := PhysicsShapeQueryParameters3D.new()
	q_tall.shape = tall
	q_tall.collision_mask = 1
	var thin := BoxShape3D.new()
	thin.size = Vector3(1.0, STEP - 0.05, 1.0)
	var q_thin := PhysicsShapeQueryParameters3D.new()
	q_thin.shape = thin
	q_thin.collision_mask = 1
	var ray := PhysicsRayQueryParameters3D.new()
	ray.collision_mask = 1
	var blocked := 0
	for cz in g.size:
		for cx in g.size:
			var c := Vector2i(cx, cz)
			var p: Vector3 = g.center(c)
			g.heights[cz * g.size + cx] = p.y
			var bad := false
			var low := false   # room for you, not for a boss
			ray.from = p + Vector3(0, 1.0, 0)
			ray.to = p + Vector3(0, -1.5, 0)
			var hit := space.intersect_ray(ray)
			if hit.is_empty() or (hit["position"] as Vector3).y < p.y - 0.6:
				bad = true   # a hole or a drop (tunnel ramps lead down from their top end)
			else:
				var floor_y: float = (hit["position"] as Vector3).y
				q.transform = Transform3D(Basis(), Vector3(p.x, floor_y + STEP + PROBE.y * 0.5, p.z))
				bad = not space.intersect_shape(q, 1).is_empty()
				if not bad:
					q_tall.transform = Transform3D(Basis(), Vector3(p.x, floor_y + STEP + PROBE.y + PROBE_TALL.y * 0.5, p.z))
					low = not space.intersect_shape(q_tall, 1).is_empty()
				if not bad and not low and absf(floor_y - p.y) < 0.03:
					q_thin.transform = Transform3D(Basis(), Vector3(p.x, floor_y + 0.05 + thin.size.y * 0.5, p.z))
					if space.intersect_shape(q_thin, 1).is_empty():
						bare[cz * g.size + cx] = 1
			if bad:
				g.solid[cz * g.size + cx] = 1
				g.astar.set_point_solid(c, true)
				blocked += 1
			if bad or low:
				var fat := 2 if low else 1   # (an overhang wedges a boss against the floor: well clear of those)
				for dz in range(-fat, fat + 1):
					for dx in range(-fat, fat + 1):
						var n := c + Vector2i(dx, dz)
						if g.inside(n) and g.solid_big[n.y * g.size + n.x] == 0:
							g.solid_big[n.y * g.size + n.x] = 1
							g.astar_big.set_point_solid(n, true)
	var opens := 0
	for cz in range(1, g.size - 1):
		for cx in range(1, g.size - 1):
			var i: int = cz * g.size + cx
			var y: float = g.heights[i]
			var ok := true
			for dz in range(-1, 2):
				for dx in range(-1, 2):
					var k: int = i + dz * g.size + dx
					if bare[k] == 0 or absf(g.heights[k] - y) > 0.02:
						ok = false
			if ok:
				g.open[i] = 1
				opens += 1
	g.bare = bare
	for k in 2:   # the worker thread's own copies
		var w := _new_astar(g.size)
		var from: PackedByteArray = g.solid_big if k == 1 else g.solid
		for i in from.size():
			if from[i] == 1:
				w.set_point_solid(Vector2i(i % g.size, i / g.size), true)
		g._theirs.append(w)
	g.built_ms = Time.get_ticks_msec() - t0
	if OS.is_debug_build() and OS.has_environment("ROTBORN_DEBUG_MAP"):
		print("nav: %d x %d cells, %d blocked, %d open, built in %d ms" % [g.size, g.size, blocked, opens, g.built_ms])
	return g

func on_floor(p: Vector3) -> bool:
	var cx := floori(p.x) + half
	var cz := floori(p.z) + half
	if cx < 0 or cz < 0 or cx >= size or cz >= size:
		return false
	return absf(p.y - heights[cz * size + cx]) < FLOOR_BAND

func is_open(p: Vector3) -> bool:
	return absf(open_y(p) - p.y) < 0.07

## The ground's height at p if it's open ground there (see `open`), else INF
func open_y(p: Vector3) -> float:
	var cx := floori(p.x) + half
	var cz := floori(p.z) + half
	if cx < 0 or cz < 0 or cx >= size or cz >= size:
		return INF
	var i := cz * size + cx
	return heights[i] if open[i] == 1 else INF

## The same for a body of radius r (under 1) at p: a little closer to things than `open` goes
func bare_y(p: Vector3, r: float) -> float:
	var x := p.x + half
	var z := p.z + half
	var cx := floori(x)
	var cz := floori(z)
	if cx < 1 or cz < 1 or cx >= size - 1 or cz >= size - 1:
		return INF
	var i := cz * size + cx
	if open[i] == 1:
		return heights[i]
	if bare[i] == 0:
		return INF
	var x0 := floori(x - r) - cx   # (-1 or 0: does it reach into the cell next door?)
	var x1 := floori(x + r) - cx
	var z0 := (floori(z - r) - cz) * size
	var z1 := (floori(z + r) - cz) * size
	if bare[i + x0] == 0 or bare[i + x1] == 0 or bare[i + z0] == 0 or bare[i + z1] == 0 \
			or bare[i + z0 + x0] == 0 or bare[i + z0 + x1] == 0 or bare[i + z1 + x0] == 0 or bare[i + z1 + x1] == 0:
		return INF
	return heights[i]

## Can you walk straight from a to b over free cells? (Every cell the line passes through.)
func clear_line(a: Vector3, b: Vector3, big: bool = false) -> bool:
	var c := cell_of(a)
	var end := cell_of(b)
	var dx := b.x - a.x
	var dz := b.z - a.z
	var sx := 1 if dx > 0.0 else -1
	var sz := 1 if dz > 0.0 else -1
	var ox := (a.x / CELL) - floorf(a.x / CELL)
	var oz := (a.z / CELL) - floorf(a.z / CELL)
	var tdx := absf(CELL / dx) if absf(dx) > 0.0001 else INF
	var tdz := absf(CELL / dz) if absf(dz) > 0.0001 else INF
	var tmx := tdx * ((1.0 - ox) if sx > 0 else ox)
	var tmz := tdz * ((1.0 - oz) if sz > 0 else oz)
	var grid := solid_big if big else solid
	var cx := c.x
	var cz := c.y
	var ex := end.x
	var ez := end.y
	var n := size
	for i in 200:   # (written out: it runs for every enemy)
		if cx < 0 or cz < 0 or cx >= n or cz >= n or grid[cz * n + cx] == 1:
			return false
		if cx == ex and cz == ez:
			return true
		if tmx < tmz:
			tmx += tdx
			cx += sx
		else:
			tmz += tdz
			cz += sz
	return false

## The nearest free cell to c (a goal standing in a blocked cell, or an enemy squeezed into one)
func free_near(c: Vector2i, big: bool = false) -> Vector2i:
	if not is_solid(c, big):
		return c
	for r in range(1, 4):
		for dz in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if maxi(absi(dx), absi(dz)) != r:
					continue
				var n := c + Vector2i(dx, dz)
				if not is_solid(n, big):
					return n
	return Vector2i(-1, -1)

## Turning points of a path from a to b (cell centres), as close as it can get; empty = none
func _path(from: Vector3, gc: Vector2i, big: bool) -> PackedVector2Array:
	return _route(astar_big if big else astar, from, gc, big)

func _route(grid: AStarGrid2D, from: Vector3, gc: Vector2i, big: bool) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var a := free_near(cell_of(from), big)
	var b := free_near(gc, big)
	if a.x >= 0 and b.x >= 0 and a != b:
		for id in grid.get_id_path(a, b, true):   # (partial: as close as it can get)
			pts.append(Vector2(id.x - half + 0.5, id.y - half + 0.5) * CELL)
	return pts

## The enemies' paths are worked out on another thread, a batch at a time; they come back a tick or two
## later (a crowd asking all at once was a spike). A job: [from, goal's cell, big, path, ready]
var _theirs: Array = []        # the thread's own grids: [normal, big]
var _queue: Array = []
var _running: Array = []
var _task := -1

func _ask(from: Vector3, gc: Vector2i, big: bool) -> Array:
	var job := [from, gc, big, PackedVector2Array(), false]
	_queue.append(job)
	return job

## Once a tick (crowd.gd): hands out what's ready, sends off what's waiting
func pump() -> void:
	if _task >= 0:
		if not WorkerThreadPool.is_task_completed(_task):
			return
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		for job in _running:
			job[4] = true
		_running = []
	if not _queue.is_empty():
		_running = _queue
		_queue = []
		_task = WorkerThreadPool.add_task(_work.bind(_running))

## Before the grid goes (a new map)
func finish() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1

func _work(jobs: Array) -> void:
	for job: Array in jobs:
		var gc: Vector2i = job[1]
		var pts := _route(_theirs[1 if job[2] else 0], job[0], gc, job[2])
		if job[2] and (pts.is_empty() or pts[-1].distance_to(Vector2(gc.x - half + 0.5, gc.y - half + 0.5)) > 5.0):
			pts = _route(_theirs[0], job[0], gc, false)   # no way round for a big one: try to squeeze through
		job[3] = pts

## Where enemy e should head this frame on its way to goal. Plans again about once a second,
## or sooner (at most every 0.3 s) when the goal has moved more than 2 cells; checks whether it
## can cut ahead along its path every 4th frame. (Planning every 0.4 s and checking every frame
## cost ~85 ms a frame with 80 enemies.)
func steer(e: Node3D, goal: Vector3, delta: float) -> Vector3:
	var from := e.global_position
	if not on_floor(from) or not on_floor(goal):
		if not e._nav_path.is_empty():
			e._nav_path = PackedVector2Array()
		e._nav_direct = true
		return goal
	e._nav_age += delta
	var gc := cell_of(goal)
	var big: bool = e._nav_big
	if not e._nav_job.is_empty():   # waiting for its path
		if e._nav_job[4]:
			var pts: PackedVector2Array = e._nav_job[3]
			e._nav_job = []
			_take(e, pts, from, goal)
	elif e._nav_age > e._nav_every or (e._nav_age > 0.3 and gc.distance_squared_to(e._nav_goal) > 4):
		e._nav_age = 0.0
		e._nav_every = randf_range(0.8, 1.2)
		e._nav_goal = gc
		if clear_line(from, goal, big):
			e._nav_direct = true
			e._nav_over = false
			e._nav_path = PackedVector2Array()
		else:
			e._nav_job = _ask(from, gc, big)
	return _along(e, goal, from, big)

## Enemy e's new path is here
func _take(e: Node3D, pts: PackedVector2Array, from: Vector3, goal: Vector3) -> void:
	e._nav_direct = false
	e._nav_over = false
	e._nav_path = pts if pts.size() >= 2 else PackedVector2Array()
	e._nav_i = 1
	if e._over_no <= 0.0:   # a long way round: straight at it and over the top instead (climb.gd)
		var long := 0.0
		for k in range(1, pts.size()):
			long += pts[k - 1].distance_to(pts[k])
		var straight := Vector2(goal.x - from.x, goal.z - from.z).length()
		e._nav_len = long if pts.size() >= 2 else straight * 3.0 + 20.0
		e._nav_over = e._nav_len > straight * OVER_MULT + OVER_ADD
	else:
		e._over_no -= e._nav_every

## On along the path it has
func _along(e: Node3D, goal: Vector3, from: Vector3, big: bool) -> Vector3:
	if e._nav_direct or e._nav_over:
		return goal
	var path: PackedVector2Array = e._nav_path
	if path.is_empty():
		return goal
	var here := Vector2(from.x, from.z)
	while e._nav_i < path.size() - 1 and here.distance_to(path[e._nav_i]) < 0.7:
		e._nav_i += 1
	e._nav_look -= e._dt
	var last: bool = e._nav_i >= path.size() - 1
	if e._nav_look <= 0.0:
		e._nav_look = 0.09
		if last:
			e._nav_see = clear_line(from, goal, big)
		else:
			e._nav_see = false
			var nxt := path[e._nav_i + 1]
			if clear_line(from, Vector3(nxt.x, from.y, nxt.y), big):
				e._nav_i += 1   # can walk straight to the one after: cut the corner
	if last and (e._nav_see or (big and here.distance_to(path[-1]) < 0.9)):
		return goal   # (you standing by a wall: a big one walks the last steps straight at you)
	var p := path[e._nav_i]
	return Vector3(p.x, from.y, p.y)
