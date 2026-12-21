extends RefCounted
## (Loaded by path: const NavGrid := preload("res://nav_grid.gd") in main.gd and enemy.gd)
## Enemy pathing on the ground floor (2026-12-21). The floor is cut into 1 m cells; each one is
## probed against the real collision once the map is built (a box from knee to head height: logs,
## ruins, rocks, pillars, the tower, cliffs) and a ray down (tunnel holes and other drops). Paths
## come from Godot's AStarGrid2D (C++, fast). The other route makers still run first and hand
## this a goal: the sanctum's door, a tunnel hole or corridor, a ramp up to the ring. This only
## finds the way across the floor to that goal, and only when the enemy and the goal are both
## down on the floor.
##
## Each enemy asks again every 0.3-0.5 s. If it can see the goal across free cells it walks
## straight at it; otherwise it follows the path, skipping ahead to the furthest point it can
## see. No path (someone in a sealed room, say) = the old straight-line steering.

const CELL := 1.0
const PROBE := Vector3(1.0, 1.15, 1.0)   # the space an enemy needs; its bottom sits STEP above the floor
const STEP := 0.35                       # anything lower than this it steps or slides over
const FLOOR_BAND := 1.2                  # within this of the ground = "on the floor"

static var current = null   # the grid for the map now built (or null)

var astar := AStarGrid2D.new()
var half := 0                 # cells from the middle to the edge
var size := 0
var solid := PackedByteArray()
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

func is_solid(c: Vector2i) -> bool:
	return not inside(c) or solid[c.y * size + c.x] == 1

## Probe every cell. Needs the map's bodies in the physics space (wait a physics frame or two
## after building it).
static func build(scenery: Node3D) -> RefCounted:
	var t0 := Time.get_ticks_msec()
	var g = load("res://nav_grid.gd").new()
	g.sc = scenery
	g.half = int(ceil(Scenery.FLOOR / CELL))
	g.size = g.half * 2
	g.solid.resize(g.size * g.size)
	g.heights.resize(g.size * g.size)
	g.astar.region = Rect2i(0, 0, g.size, g.size)
	g.astar.cell_size = Vector2(CELL, CELL)
	g.astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	g.astar.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	g.astar.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	g.astar.jumping_enabled = true   # jump point search: paths come back as their turning points, far faster
	g.astar.update()
	var space := scenery.get_world_3d().direct_space_state
	var box := BoxShape3D.new()
	box.size = PROBE
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = box
	q.collision_mask = 1
	var ray := PhysicsRayQueryParameters3D.new()
	ray.collision_mask = 1
	var blocked := 0
	for cz in g.size:
		for cx in g.size:
			var c := Vector2i(cx, cz)
			var p: Vector3 = g.center(c)
			g.heights[cz * g.size + cx] = p.y
			var bad := false
			ray.from = p + Vector3(0, 1.0, 0)
			ray.to = p + Vector3(0, -1.5, 0)
			var hit := space.intersect_ray(ray)
			if hit.is_empty() or (hit["position"] as Vector3).y < p.y - 0.6:
				bad = true   # a hole or a drop (tunnel ramps lead down from their top end)
			else:
				var floor_y: float = (hit["position"] as Vector3).y
				q.transform = Transform3D(Basis(), Vector3(p.x, floor_y + STEP + PROBE.y * 0.5, p.z))
				bad = not space.intersect_shape(q, 1).is_empty()
			if bad:
				g.solid[cz * g.size + cx] = 1
				g.astar.set_point_solid(c, true)
				blocked += 1
	g.built_ms = Time.get_ticks_msec() - t0
	if OS.is_debug_build() and OS.has_environment("ROTBORN_DEBUG_MAP"):
		print("nav: %d x %d cells, %d blocked, built in %d ms" % [g.size, g.size, blocked, g.built_ms])
	return g

func on_floor(p: Vector3) -> bool:
	var cx := floori(p.x) + half
	var cz := floori(p.z) + half
	if cx < 0 or cz < 0 or cx >= size or cz >= size:
		return false
	return absf(p.y - heights[cz * size + cx]) < FLOOR_BAND

## Can you walk straight from a to b over free cells? (Every cell the line passes through.)
func clear_line(a: Vector3, b: Vector3) -> bool:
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
	for i in 200:
		if is_solid(c):
			return false
		if c == end:
			return true
		if tmx < tmz:
			tmx += tdx
			c.x += sx
		else:
			tmz += tdz
			c.y += sz
	return false

## The nearest free cell to c (a goal standing in a blocked cell, or an enemy squeezed into one)
func free_near(c: Vector2i) -> Vector2i:
	if not is_solid(c):
		return c
	for r in range(1, 4):
		for dz in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if maxi(absi(dx), absi(dz)) != r:
					continue
				var n := c + Vector2i(dx, dz)
				if not is_solid(n):
					return n
	return Vector2i(-1, -1)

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
	if e._nav_age > e._nav_every or (e._nav_age > 0.3 and gc.distance_squared_to(e._nav_goal) > 4):
		e._nav_age = 0.0
		e._nav_every = randf_range(0.8, 1.2)
		e._nav_goal = gc
		e._nav_path = PackedVector2Array()
		e._nav_direct = clear_line(from, goal)
		if not e._nav_direct:
			var a := free_near(cell_of(from))
			var b := free_near(gc)
			if a.x >= 0 and b.x >= 0 and a != b:
				var ids := astar.get_id_path(a, b, true)   # (partial: as close as it can get)
				var pts := PackedVector2Array()
				for id in ids:
					var w := center(id)
					pts.append(Vector2(w.x, w.z))
				if pts.size() >= 2:
					e._nav_path = pts
					e._nav_i = 1
	if e._nav_direct:
		return goal
	var path: PackedVector2Array = e._nav_path
	if path.is_empty():
		return goal
	var here := Vector2(from.x, from.z)
	while e._nav_i < path.size() - 1 and here.distance_to(path[e._nav_i]) < 0.7:
		e._nav_i += 1
	if (Engine.get_physics_frames() + e.get_instance_id()) % 4 == 0 and e._nav_i < path.size() - 1:
		var nxt := path[e._nav_i + 1]
		if clear_line(from, Vector3(nxt.x, from.y, nxt.y)):
			e._nav_i += 1   # can walk straight to the one after: cut the corner
	if e._nav_i >= path.size() - 1 and clear_line(from, goal):
		return goal
	var p := path[e._nav_i]
	return Vector3(p.x, from.y, p.y)
