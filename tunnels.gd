extends Node3D
## Underground tunnels (2026-12-20; replaces the burrow mounds of earlier the same day, which
## sat on the floor and didn't feel underground).
##
## One entrance hole near a side of the ground floor: a ramp cut into the ground goes down
## DEPTH metres into a corridor, which runs inward to a junction and splits into branches.
## Each branch turns toward another side of the map and comes back up a ramp of its own: a
## different exit hole. All on a grid of C-metre cells, so junctions and corners build
## themselves; the rock round them is one smooth skin (tunnel_rock.gd, 2026-12-29) with glowing
## mycelium in it, in a colour of its own for each branch. Lit by that, glowing mushrooms and a few
## lights. Cross passages, a hall, side pockets and alcoves: _nooks.
##
## Enemies (and flying bugs) follow you down: waypoint() walks them to the best hole, down the
## ramp and along the corridors (a step at a time over the grid), and out again the same way.
##
## Placed with the map's dice (joined players get the same layout), after the landmarks, hills
## and mountains and before the pillars and props, which keep off the holes (scenery.gd).
## Loaded by path from scenery.gd and enemy.gd (no class_name).

const CavernKit := preload("res://cavern_kit.gd")   # Blender-made models (2026-12-22)
const Kit := preload("res://map_kit.gd")   # pit props, rubble, stalactites, roots (2026-12-22)
const Rock := preload("res://tunnel_rock.gd")   # the walls, vault and what you bump into
const C := 6.0              # grid cell size = corridor width (m) (2026-12-29: was 4, too cramped)
const DEPTH := 8.5          # tunnel floor height is -DEPTH (was 6)
const CEIL := -1.0          # tunnel ceiling: the underside of the ground slab
const RAMP_CELLS := 3       # a ramp is 3 cells long (18 m down 8.5 m: about 25 degrees)
const EXITS := 3            # branches from the junction (fewer if they don't fit)
const OUT := 7              # how far out (cells from the middle) the holes sit: about 45 m
const RAIL_H := 0.8         # low rock rail round the sides and back of each hole
const LIGHTS := 13          # all of them, the lanterns over the ramps too (no more than before the nooks)
const DIRS := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]

static var current: Node3D   # the running map's tunnels (enemies ask it for directions)

var sc: Node3D               # scenery.gd
var cells := {}              # Vector2i -> {"ramp": -1 or the ramp's index, "k": 0 bottom .. 2 top}
var ramps: Array = []        # {"cells": [bottom, mid, top], "dir": Vector2i (bottom to top), "top": Vector3, "bottom": Vector3}
var junction := Vector2i.ZERO
var alcoves := {}            # solid cell -> {"host": the cell it opens on, "at": middle, "r": radius, "out": away from the host}
var pockets := {}            # blind side cell -> direction in
var tint := {}               # cell -> its branch's colour
var rng := RandomNumberGenerator.new()
var _dist := {}              # target cell -> {cell: steps}, filled as asked
var _cols: Array = []
var _stem_mat: StandardMaterial3D
var _soft: ShaderMaterial

func _enter_tree() -> void:
	current = self

func _exit_tree() -> void:
	if current == self:
		current = null

func build(scenery: Node3D) -> void:
	sc = scenery
	var T: Dictionary = sc.T
	_cols = T.get("spores", [T["accent"]])
	_stem_mat = Gfx.material(Color(0.82, 0.78, 0.68), false, 0.0, 0.9)
	for attempt in 80:   # (the first tries hold out for a way out on every side)
		if _plan() and (ramps.size() > EXITS or attempt >= 24):
			break
	if ramps.size() < 2:   # no room this map (rare): no tunnels
		cells.clear()
		ramps.clear()
		return
	rng.seed = randi()
	_nooks()
	_tint()
	var holes: Array = []
	for r in ramps:
		holes.append(_ramp_rect(r))
		for c: Vector2i in r["cells"]:   # no pillars, props or enemy spawns on a hole (or just round it)
			sc._reserve(_center(c, 0.0), C * 0.75 + 1.0, true)
		sc._reserve(r["top"], 2.5, true)   # and a clear way in at the top
	sc.cut_ground(holes)
	_build_geometry()
	if OS.is_debug_build() and OS.has_environment("ROTBORN_DEBUG_MAP"):
		print("map: tunnels, %d cells, %d loops, %d alcoves, entrance %s, exits %s" % [cells.size(), loops(), alcoves.size(), ramps[0]["top"], ramps.slice(1).map(func(r): return r["top"])])

# ---------------- Layout ----------------
## One try at a layout with random sides and offsets: true if the entrance and at least one
## exit fit (holes on free ground, no corridor running into a ramp from the side)
func _plan() -> bool:
	cells.clear()
	ramps.clear()
	_dist.clear()
	var sides := DIRS.duplicate()
	sides.shuffle()
	var n: Vector2i = sides[0]
	var top := _out_cell(n, randi_range(-4, 3))
	var ent := _ramp_cells(top, n)
	if not _holes_free(ent):
		return false
	_add_ramp(ent, n)
	junction = ent[0] - n * randi_range(3, 5)   # straight in from the ramp's foot
	_carve_line(ent[0] - n, junction)
	for k in range(1, 4):
		if ramps.size() - 1 >= EXITS:
			break
		var en: Vector2i = sides[k]
		for t in 16:   # a few offsets along that side
			var et := _out_cell(en, randi_range(-5, 4))
			var ec := _ramp_cells(et, en)
			if not _holes_free(ec) or _touches(ec):
				continue
			var approach: Vector2i = ec[0] - en
			if _along(approach - junction, en) < 1:
				continue   # (the junction is already past it on that side)
			var before := cells.duplicate()
			# L-shaped: across to line up with the ramp, then straight at its foot
			var corner := junction + _perp(en) * _along(approach - junction, _perp(en))
			_carve_line(junction, corner)
			_carve_line(corner, approach)
			if _ramps_crossed():
				cells = before
				continue
			_add_ramp(ec, en)
			break
	return ramps.size() >= 2 and not _ramps_crossed()

## The top cell of a hole near side n, `lat` cells sideways
func _out_cell(n: Vector2i, lat: int) -> Vector2i:
	var out := OUT if n.x + n.y > 0 else -OUT - 1   # (cell -12 spans -48..-44, the mirror of cell 11)
	return Vector2i(out, lat) if n.x != 0 else Vector2i(lat, out)

func _ramp_cells(top: Vector2i, n: Vector2i) -> Array:
	var out := []
	for k in RAMP_CELLS:
		out.append(top - n * (RAMP_CELLS - 1 - k))   # [bottom, mid, top]
	return out

func _perp(n: Vector2i) -> Vector2i:
	return Vector2i(n.y, n.x) if n.x != 0 else Vector2i(1, 0)

func _along(v: Vector2i, axis: Vector2i) -> int:
	return v.x * axis.x + v.y * axis.y

func _holes_free(rc: Array) -> bool:
	var half: float = sc.FLOOR - 8.0
	for c: Vector2i in rc:
		var p := _center(c, 0.0)
		if absf(p.x) > half or absf(p.z) > half or cells.has(c) or not sc._is_free(p, C * 0.5 + 1.0):
			return false
	return true

## Would these ramp cells sit right beside (or on) a corridor?
func _touches(rc: Array) -> bool:
	for c: Vector2i in rc:
		if cells.has(c):
			return true
		for d: Vector2i in DIRS:
			if cells.has(c + d) and not rc.has(c + d):
				return true
	return false

## Some corridor runs into a ramp from the side (or through it, or on past its top)
func _ramps_crossed() -> bool:
	for r in ramps:
		var axis: Vector2i = r["dir"]
		if cells.has(r["cells"][RAMP_CELLS - 1] + axis):
			return true
		for c: Vector2i in r["cells"]:
			for d: Vector2i in DIRS:
				if _along(d, axis) != 0:
					continue
				if cells.has(c + d):
					return true
	return false

func _carve_line(a: Vector2i, b: Vector2i) -> void:
	var c := a
	var step := Vector2i(signi(b.x - a.x), signi(b.y - a.y))
	while true:
		if not cells.has(c):
			cells[c] = {"ramp": -1, "k": 0}
		if c == b:
			break
		c += Vector2i(step.x, 0) if c.x != b.x else Vector2i(0, step.y)

func _add_ramp(rc: Array, n: Vector2i) -> void:
	var i := ramps.size()
	for k in rc.size():
		cells[rc[k]] = {"ramp": i, "k": k}
	var top: Vector2i = rc[RAMP_CELLS - 1]
	var dn := Vector3(n.x, 0, n.y)
	ramps.append({"cells": rc, "dir": n,
		"top": _center(top, 0.0) + dn * (C * 0.5 + 1.5),          # just outside the top edge, on the ground
		"bottom": _center(rc[0], -DEPTH) - dn * (C * 0.5 - 0.5)})  # at its foot, in the corridor

func _ramp_rect(r: Dictionary) -> Rect2:
	var a: Vector3 = _center(r["cells"][0], 0.0)
	var b: Vector3 = _center(r["cells"][RAMP_CELLS - 1], 0.0)
	var lo := Vector2(minf(a.x, b.x), minf(a.z, b.z)) - Vector2(C, C) * 0.5
	var hi := Vector2(maxf(a.x, b.x), maxf(a.z, b.z)) + Vector2(C, C) * 0.5
	return Rect2(lo, hi - lo)

# ---------------- Off the main corridors (2026-12-29) ----------------
# All from dice of their own (one roll of the map's starts them): a hall at the junction, cross passages
# that join the branches (so a rockfall round has loops to run, not dead ends), blind side pockets (all
# cells like any other: paths, gas and flood know them), and alcoves, hollows less than a cell deep that
# count as part of the cell they open on.
const RAMPS := 5       # ways in and out, at most
const CROSS := 3       # cross passages, at most
const POCKETS := 2
const ALCOVES := 8

func _nooks() -> void:
	for n in CROSS:
		var way := _shortcut()
		if way.is_empty():
			break
		_dig(way)
	_more_ramps()
	var corners := [Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]
	_mix(corners)
	for d: Vector2i in corners:   # the hall: the junction twice as wide, both ways
		var way: Array = [junction + Vector2i(d.x, 0), junction + Vector2i(0, d.y), junction + d].filter(func(c): return not cells.has(c))
		if way.has(junction + d) and way.all(func(c): return _clear_of_ramps(c)):
			_dig(way)
			break
	var walls: Array = []   # [cell, way out] for every wall
	for c: Vector2i in cells:
		if cells[c]["ramp"] < 0:
			for dv: Vector2i in DIRS:
				if not cells.has(c + dv):
					walls.append([c, dv])
	_mix(walls)
	for w in walls:
		var p: Vector2i = w[0] + w[1]
		if pockets.size() < POCKETS and _clear_of_ramps(p) and _room_for([p], [w[0]]):
			_dig([p])
			pockets[p] = w[1]
	for w in walls:
		var q: Vector2i = w[0] + w[1]
		if alcoves.size() >= ALCOVES:
			break
		if not _clear_of_ramps(q) or not _room_for([q], [w[0]]) or alcoves.keys().any(func(o): return absi(o.x - q.x) + absi(o.y - q.y) < 3):
			continue
		var out := Vector3(w[1].x, 0, w[1].y)
		var big := rng.randf() < 0.5
		alcoves[q] = {"host": w[0], "out": out, "r": 2.1 if big else 1.7,
			"at": _center(w[0], -DEPTH) + out * (C * 0.5 + (0.8 if big else 0.5))}

## The cells of the passage that closes the best loop: far apart by the corridors, not much to dig (empty: none fits)
func _shortcut() -> Array:
	var list: Array = cells.keys().filter(func(c): return cells[c]["ramp"] < 0)
	var best: Array = []
	var score := 2.0
	for i in list.size():
		var a: Vector2i = list[i]
		var steps := _steps_to(a)
		for j in range(i + 1, list.size()):
			var b: Vector2i = list[j]
			var far := absi(a.x - b.x) + absi(a.y - b.y)
			var worth: float = steps.get(b, 0) - 0.45 * far
			if far < 3 or worth <= score:
				continue
			var ways: Array = []
			if a.x == b.x or a.y == b.y:   # on one straight: round beside it
				var side := Vector2i(signi(b.y - a.y), signi(b.x - a.x))
				for k in [2, -2, 3, -3]:
					ways.append([a, a + side * k, b + side * k, b])
			else:
				ways = [[a, Vector2i(a.x, b.y), b], [a, Vector2i(b.x, a.y), b]]
			for turns: Array in ways:
				var way: Array = [a]
				for n in range(1, turns.size()):
					way.append_array(_line(turns[n - 1], turns[n]).slice(1))
				way = way.slice(1, -1)
				if _room_for(way, [a, b]):
					best = way
					score = worth
					break
	return best

## More ways up, out of any corridor where the ground above is free, well apart from the others
func _more_ramps() -> void:
	var list: Array = []
	for c: Vector2i in cells:
		if cells[c]["ramp"] < 0:
			for n: Vector2i in DIRS:
				list.append([c, n])
	_mix(list)
	for want in [26.0, 20.0]:   # (metres from hole to hole)
		for e in list:
			if ramps.size() >= RAMPS:
				return
			var n: Vector2i = e[1]
			var rc: Array = _ramp_cells(e[0] + n * RAMP_CELLS, n)
			var top := _center(rc[-1], 0.0)
			if cells.has(rc[0]) or absi(2 * rc[-1].x + 1) > 2 * OUT + 1 or absi(2 * rc[-1].y + 1) > 2 * OUT + 1 \
					or ramps.any(func(r): return _center(r["cells"][1], 0.0).distance_to(_center(rc[1], 0.0)) < want):
				continue
			if not _holes_free(rc) or not sc._is_free(top + Vector3(n.x, 0, n.y) * (C * 0.5 + 1.5), 1.5) or cells.has(rc[-1] + n):
				continue
			if rc.any(func(c): return cells.has(c + _perp(n)) or cells.has(c - _perp(n))):
				continue
			_add_ramp(rc, n)
			_dist.clear()

func _line(a: Vector2i, b: Vector2i) -> Array:
	var out := [a]
	while out[-1] != b:
		out.append(out[-1] + Vector2i(signi(b.x - a.x), signi(b.y - a.y)))
	return out

## Pillars of rock you can run round
func loops() -> int:
	var n := 1
	for c: Vector2i in cells:
		n += (1 if _linked(c, Vector2i(1, 0)) else 0) + (1 if _linked(c, Vector2i(0, 1)) else 0) - 1
		if _linked(c, Vector2i(1, 0)) and _linked(c, Vector2i(0, 1)) and _linked(c + Vector2i(1, 0), Vector2i(0, 1)) and _linked(c + Vector2i(0, 1), Vector2i(1, 0)):
			n -= 1
	return n

func _linked(c: Vector2i, dv: Vector2i) -> bool:
	return cells.has(c + dv) and _joins(c, dv) and _joins(c + dv, -dv)

func _clear_of_ramps(c: Vector2i) -> bool:
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			var q := c + Vector2i(dx, dz)
			if cells.has(q) and cells[q]["ramp"] >= 0:
				return false
	return true

## Can these be dug out? Solid now, inside the map, and touching nothing but `beside`
func _room_for(way: Array, beside: Array) -> bool:
	for c: Vector2i in way:
		if cells.has(c) or absi(2 * c.x + 1) > 2 * OUT + 1 or absi(2 * c.y + 1) > 2 * OUT + 1:
			return false
		for d: Vector2i in DIRS:
			if cells.has(c + d) and not beside.has(c + d):
				return false
	return true

func _dig(way: Array) -> void:
	for c: Vector2i in way:
		cells[c] = {"ramp": -1, "k": 0}
	_dist.clear()

func _mix(a: Array) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var t = a[i]
		a[i] = a[j]
		a[j] = t

## Every branch has a colour: that of the ramp it is nearest to
func _tint() -> void:
	var picks: Array = []
	for c: Color in _cols:
		if picks.all(func(o): return minf(absf(o.h - c.h), 1.0 - absf(o.h - c.h)) > 0.08):
			picks.append(c)
	_mix(picks)
	var from: Array = ramps.map(func(r): return _steps_to(r["cells"][0]))
	for c: Vector2i in cells:
		var best := 0
		for i in ramps.size():
			if from[i].get(c, 999) < from[best].get(c, 999):
				best = i
		tint[c] = picks[best % picks.size()]

## Mostly the branch's own colour, now and then another
func _near_col(c: Vector2i) -> Color:
	return tint[c] if rng.randf() < 0.65 else _cols[rng.randi() % _cols.size()]

## Good places for something to find: the alcoves and blind ends (map_finds.gd)
func find_spots() -> Array:
	var out: Array = []
	for q: Vector2i in alcoves:
		out.append(alcoves[q]["at"])
	for c: Vector2i in pockets:
		out.append(_center(c, -DEPTH) + Vector3(pockets[c].x, 0, pockets[c].y) * 1.2)
	return out

# ---------------- Questions (enemies, weather) ----------------
## The cell p is in. In an alcove: the one it opens on
func cell_of(p: Vector3) -> Vector2i:
	var c := Vector2i(floori(p.x / C), floori(p.z / C))
	return alcoves[c]["host"] if alcoves.has(c) and in_alcove(p) else c

func in_alcove(p: Vector3) -> bool:
	var al = alcoves.get(Vector2i(floori(p.x / C), floori(p.z / C)))
	return al != null and (Vector2(p.x - al["at"].x, p.z - al["at"].z).length() < al["r"] + 0.3 or (p - _center(al["host"], p.y)).dot(al["out"]) < C * 0.5 + 0.8)

## Where gas in p's cell comes up: its middle, or by the alcove p is in (no hiding from it there)
func gas_at(p: Vector3) -> Vector3:
	var at := _center(cell_of(p), -DEPTH)
	if in_alcove(p):
		at += alcoves[Vector2i(floori(p.x / C), floori(p.z / C))]["out"] * 2.6
	return at

func _center(c: Vector2i, y: float) -> Vector3:
	return Vector3((c.x + 0.5) * C, y, (c.y + 0.5) * C)

## Floor height in cell c at p (ramps slope up to the ground)
func floor_y(c: Vector2i, p: Vector3) -> float:
	var info: Dictionary = cells[c]
	if info["ramp"] < 0:
		return -DEPTH
	var r: Dictionary = ramps[info["ramp"]]
	var n: Vector2i = r["dir"]
	var start: Vector3 = _center(r["cells"][0], 0.0) - Vector3(n.x, 0, n.y) * C * 0.5
	var f := clampf(Vector3(p.x - start.x, 0, p.z - start.z).dot(Vector3(n.x, 0, n.y)) / (C * RAMP_CELLS), 0.0, 1.0)
	return -DEPTH * (1.0 - f)

## In the tunnels: below ground in a corridor, or anywhere down a ramp
func underground(p: Vector3) -> bool:
	var c := cell_of(p)
	if not cells.has(c) or p.y > floor_y(c, p) + (DEPTH + CEIL) - 0.2:   # (up to just under the ceiling)
		return false
	return cells[c]["ramp"] >= 0 or p.y < -0.6

## Spore plumes for weather.gd: one rising out of each hole
func vent_spots() -> Array:
	return ramps.map(func(r): return _center(r["cells"][1], -DEPTH * 0.5))

## Steps from each cell to `target` over the grid (a ramp only joins along its own slope)
func _steps_to(target: Vector2i) -> Dictionary:
	if _dist.has(target):
		return _dist[target]
	var d := {target: 0}
	var q := [target]
	while not q.is_empty():
		var c: Vector2i = q.pop_front()
		for nb in _links(c):
			if not d.has(nb):
				d[nb] = d[c] + 1
				q.append(nb)
	_dist[target] = d
	return d

func _links(c: Vector2i) -> Array:
	var out := []
	for dv: Vector2i in DIRS:
		var nb: Vector2i = c + dv
		if cells.has(nb) and _joins(c, dv) and _joins(nb, -dv):
			out.append(nb)
	return out

func _joins(c: Vector2i, dv: Vector2i) -> bool:
	var info: Dictionary = cells[c]
	if info["ramp"] < 0:
		return true
	return _along(dv, ramps[info["ramp"]]["dir"]) != 0

## Where a walker at `from` should head to get to `goal`. Both on the surface: goal itself.
## Otherwise down the best hole, cell by cell along the corridors, and up the best exit.
func waypoint(from: Vector3, goal: Vector3) -> Vector3:
	if cells.is_empty():
		return goal
	var fu := underground(from)
	var gu := underground(goal)
	if not fu and not gu:
		return goal
	if not fu:   # on the surface, the target is down there: to the best hole, then in
		var best := _best_ramp_for(from, cell_of(goal), true)
		var r: Dictionary = ramps[best]
		var top: Vector3 = r["top"]
		if Vector2(from.x - top.x, from.z - top.z).length() < 2.2:
			return _center(r["cells"][1], -DEPTH * 0.5)
		return top
	var here := cell_of(from)
	var target: Vector2i
	var exit_r := -1
	if gu:
		target = cell_of(goal)
		if here == target:
			return goal
	else:   # out the exit that leaves least to walk
		exit_r = _best_ramp_for(goal, here, false)
		target = ramps[exit_r]["cells"][RAMP_CELLS - 1]
		if here == target:
			return ramps[exit_r]["top"] + Vector3(0, 0.5, 0)
	if in_alcove(from):   # out of the hollow first
		return _center(here, -DEPTH)
	var steps := _steps_to(target)
	if not steps.has(here):
		return goal
	var next := here
	var nd: int = steps[here]
	for nb in _links(here):
		if steps.has(nb) and steps[nb] < nd:
			nd = steps[nb]
			next = nb
	var p := _center(next, 0.0)
	p.y = floor_y(next, p)
	return p

## The ramp whose hole is best for `outside` (a point on the surface) to reach cell `inside`:
## walking distance to (or from) its top plus steps along the corridors
func _best_ramp_for(outside: Vector3, inside: Vector2i, going_in: bool) -> int:
	var best := 0
	var bd := INF
	for i in ramps.size():
		var r: Dictionary = ramps[i]
		var top_cell: Vector2i = r["cells"][RAMP_CELLS - 1]
		var steps := _steps_to(top_cell)
		if not steps.has(inside):
			continue
		var t: Vector3 = r["top"]
		var d: float = Vector2(outside.x - t.x, outside.z - t.z).length() + steps[inside] * C
		if d < bd:
			bd = d
			best = i
	return best

# ---------------- Building it ----------------
func _build_geometry() -> void:
	var body := StaticBody3D.new()
	add_child(body)
	var floor_mat: Material = sc.floor_mat if sc.floor_mat != null else Gfx.material(sc.T["floor_a"], false)
	var ground := {}   # the cells that need a floor: the corridors, and the alcoves beside them
	for c: Vector2i in cells:
		if cells[c]["ramp"] < 0:
			ground[c] = true
	for c: Vector2i in alcoves:
		ground[c] = true
	for c: Vector2i in ground:
		var at := _center(c, -DEPTH - 0.25)
		_solid(body, at, Vector3(C, 0.5, C))
		var fl := MeshInstance3D.new()
		fl.mesh = Gfx.box(Vector3(C, 0.5, C))
		fl.material_override = floor_mat
		fl.position = at
		body.add_child(fl)
		var rim := MeshInstance3D.new()   # (the walls wander out past the slab: floor there too, a hair lower)
		rim.mesh = Gfx.box(Vector3(C + 1.8, 0.2, C + 1.8))
		rim.material_override = floor_mat
		rim.position = _center(c, -DEPTH - 0.13)
		body.add_child(rim)
	var rock := Rock.new(self)
	rock.shape(tint)
	rock.solids(body)
	var mat := _rock_material()
	for arr in rock.skin():
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var mi := MeshInstance3D.new()
		mi.mesh = am
		mi.material_override = mat
		body.add_child(mi)
	var decor := Node3D.new()   # looks only: nobody bumps into any of it
	decor.set_meta("no_hull", true)   # (scenery.gd _fit_heroes made heroes stop at every post and stone)
	body.add_child(decor)
	for r in ramps:
		_build_ramp(body, r, sc.T["wall"], floor_mat)
	_furnish(decor, rock)
	_light(body)

func _rock_material() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/tunnel.gdshader")
	m.set_shader_parameter("detail", load("res://models/nature/Rocks_Diffuse.png"))
	m.set_shader_parameter("noises", load("res://textures/caverns/noises.png"))
	m.set_shader_parameter("chisel", load("res://textures/caverns/rock_n.webp"))
	m.set_shader_parameter("chisel_amount", 0.7)
	return m

## A ramp: one tilted slab from the corridor floor up to the ground, rock walls down both
## sides, a low rail round the hole at the surface (open at the top end, where you walk in),
## and a big glowing mushroom by the way in so you can spot it
func _build_ramp(body: StaticBody3D, r: Dictionary, wall: Color, floor_mat: Material) -> void:
	var n: Vector2i = r["dir"]
	var dn := Vector3(n.x, 0, n.y)
	var side := Vector3(n.y, 0, n.x)
	var length := C * RAMP_CELLS
	var mid := _center(r["cells"][1], 0.0)
	var ang := atan2(DEPTH, length)
	var slab_len := sqrt(length * length + DEPTH * DEPTH) + 0.6
	var basis := Basis.looking_at(dn * cos(ang) + Vector3(0, sin(ang), 0), Vector3.UP)   # local -Z up the slope
	var xf := Transform3D(basis, mid + Vector3(0, -DEPTH * 0.5, 0) - basis.y * 0.3)   # top face on the slope line
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(C, 0.6, slab_len)
	cs.shape = bs
	cs.transform = xf
	body.add_child(cs)
	var sm := MeshInstance3D.new()
	sm.mesh = Gfx.box(Vector3(C, 0.6, slab_len))
	sm.material_override = floor_mat
	sm.transform = xf
	body.add_child(sm)
	# side walls, from below the corridor floor up to a rail above the ground
	for s: float in [-1.0, 1.0]:
		var wc := mid + side * s * (C * 0.5 + 0.3) + Vector3(0, (-DEPTH + RAIL_H) * 0.5, 0)
		var size := Vector3(length + 0.6, DEPTH + RAIL_H + 0.4, 0.6) if n.x != 0 else Vector3(0.6, DEPTH + RAIL_H + 0.4, length + 0.6)
		_solid(body, wc, size)
		body.add_child(Gfx.part(CavernKit.block(size), STONE, wc))   # (2026-12-21: dressed masonry, not rough rock)
		var capsz := Vector3(length + 0.8, 0.25, 0.9) if n.x != 0 else Vector3(0.9, 0.25, length + 0.8)
		body.add_child(Gfx.part(CavernKit.block(capsz), STONE, mid + side * s * (C * 0.5 + 0.3) + Vector3(0, RAIL_H + 0.12, 0)))   # capstones
	# rail across the back of the hole (the corridor runs on underneath it)
	var back := mid - dn * (length * 0.5 + 0.3) + Vector3(0, RAIL_H * 0.5, 0)
	var bsize := Vector3(0.6, RAIL_H, C + 1.8) if n.x != 0 else Vector3(C + 1.8, RAIL_H, 0.6)
	_solid(body, back, bsize)
	var deep := bsize + Vector3(0, -CEIL, 0)   # (its stone goes on down to the corridor's ceiling)
	body.add_child(Gfx.part(CavernKit.block(deep), STONE, back + Vector3(0, CEIL * 0.5, 0)))
	# the way in (2026-12-21, was two big glowing mushrooms): an arched stone gateway over the
	# top of the ramp, a lantern hanging in it, a glowing rune on the keystone, sconces down the walls
	var col: Color = tint[r["cells"][0]]
	var top_edge := mid + dn * (length * 0.5)
	_gateway(body, top_edge, dn, side, col)
	for k in 2:
		var f := 0.3 + k * 0.4
		var sp := mid + dn * (length * (f - 0.5)) + side * (C * 0.5 - 0.05) * (1.0 if k == 0 else -1.0)
		sp.y = -DEPTH * (1.0 - f) + 2.0
		var inward := side * (-1.0 if k == 0 else 1.0)
		var lamp := CavernKit.node("WallLamp", CavernKit.fungus(Color(1.0, 0.62, 0.28), true), sp, Vector3.ONE * 1.3, atan2(inward.x, inward.z))
		if lamp != null:
			body.add_child(lamp)
			continue
		body.add_child(Gfx.part(Gfx.box(Vector3(0.25, 0.35, 0.25)), Color(0.2, 0.17, 0.14), sp))
		body.add_child(Gfx.part(Gfx.sphere(0.13), Color(1.0, 0.7, 0.35), sp + Vector3(0, 0.28, 0), true))

const STONE := Color(0.5, 0.47, 0.42)   # Scenery.RUIN_STONE: worked stone (scenery.gd _texture_rock)
const GATE_H := 3.6                     # where the arch springs from its pillars

## The arched gateway over the top of a ramp: square pillars either side of the hole, a round
## arch of wedge stones with a keystone, a lantern on a chain in the middle
func _gateway(body: StaticBody3D, edge: Vector3, dn: Vector3, side: Vector3, col: Color) -> void:
	var half := C * 0.5 + 0.6
	for s: float in [-1.0, 1.0]:
		var pc := edge + side * s * half + Vector3(0, GATE_H * 0.5, 0) - dn * 0.3
		var psz := Vector3(1.0, GATE_H, 1.0)
		_solid(body, pc, psz)
		body.add_child(Gfx.part(CavernKit.block(psz), STONE, pc))
		body.add_child(Gfx.part(CavernKit.block(Vector3(1.3, 0.3, 1.3)), STONE, pc + Vector3(0, GATE_H * 0.5 + 0.1, 0)))
		body.add_child(Gfx.part(CavernKit.block(Vector3(1.3, 0.4, 1.3)), STONE, edge + side * s * half + Vector3(0, 0.2, 0) - dn * 0.3))
	var n := 13
	var yaw := atan2(side.x, side.z)
	for i in n:
		var a := PI * (i + 0.5) / n
		var p := edge - dn * 0.3 + side * cos(a) * half + Vector3(0, GATE_H + 0.15 + sin(a) * half * 0.8, 0)
		var w := Gfx.part(CavernKit.block(Vector3(0.75 if i != n / 2 else 1.0, 0.55, 1.0)), STONE, p)
		w.rotation = Vector3(0, yaw - PI * 0.5, 0)
		w.rotate_object_local(Vector3(0, 0, 1), a - PI * 0.5)
		body.add_child(w)
	var key := edge - dn * 0.3 + Vector3(0, GATE_H + 0.15 + half * 0.8, 0)
	var rune := Gfx.part(Gfx.box(Vector3(0.3, 0.3, 0.06)), col, key + dn * 0.53, true)
	rune.rotation.y = yaw - PI * 0.5
	body.add_child(rune)
	var hang := key - Vector3(0, 0.6, 0) - dn * 0.3
	var lantern := CavernKit.node("Lantern", CavernKit.fungus(Color(1.0, 0.62, 0.28), true), hang + Vector3(0, 0.2, 0))
	if lantern != null:
		body.add_child(lantern)
	else:
		body.add_child(Gfx.part(Gfx.cyl(0.02, 0.9), Color(0.2, 0.18, 0.16), hang + Vector3(0, 0.1, 0)))
		body.add_child(Gfx.part(Gfx.box(Vector3(0.35, 0.45, 0.35)), Color(0.22, 0.18, 0.12), hang - Vector3(0, 0.5, 0)))
		body.add_child(Gfx.part(Gfx.sphere(0.15), Color(1.0, 0.72, 0.35), hang - Vector3(0, 0.5, 0), true))
	var l: OmniLight3D = sc._omni(body, hang - Vector3(0, 0.7, 0), Color(1.0, 0.72, 0.4), 1.6, 8.0)
	l.shadow_enabled = false

# ---------------- Things down here ----------------
# (2026-12-29: no more rails, mine cart, pit props, spikes and vines. The camera rides just under the
# roof, so nothing hangs there; what stands on the floor hugs the walls.)
## Is cell c a straight piece of corridor along dv (open both ways along it, walled both sides)?
func _straight(c: Vector2i, dv: Vector2i) -> bool:
	var perp := Vector2i(dv.y, dv.x)
	return cells.has(c + dv) and cells.has(c - dv) and not cells.has(c + perp) and not cells.has(c - perp)

func _furnish(decor: Node3D, rock) -> void:
	var k := 0
	for c: Vector2i in cells:   # old roots arching over the straight runs
		for dv: Vector2i in [Vector2i(1, 0), Vector2i(0, 1)]:
			var nb: Vector2i = c + dv
			if cells[c]["ramp"] >= 0 or not cells.has(nb) or cells[nb]["ramp"] >= 0 or not (_straight(c, dv) and _straight(nb, dv)):
				continue
			var perp := Vector2i(dv.y, dv.x)
			if [c + perp, c - perp, nb + perp, nb - perp].any(func(q): return alcoves.has(q)):
				continue
			k += 1
			if k % 2 == 0:
				_kit(decor, "tunnel/arch_" + "ab"[k / 2 % 2], _center(c, -DEPTH) + Vector3(dv.x, 0, dv.y) * C * 0.5, atan2(dv.x, dv.y), tint[c])
	for c: Vector2i in cells:
		if cells[c]["ramp"] >= 0:
			continue
		for i in DIRS.size():   # along the foot of the walls: round stones and glowing caps, with gaps
			var dv: Vector2i = DIRS[i]
			if cells.has(c + dv) or alcoves.has(c + dv):
				continue
			var out := Vector3(dv.x, 0, dv.y)
			var side := Vector3(dv.y, 0, dv.x)
			var s := rng.randf_range(-1.4, 1.4)
			var roll := rng.randf()
			if roll < 0.45:
				var at := _foot(rock, _center(c, -DEPTH) + side * s, out)
				_kit(decor, "tunnel/pebbles_" + "abc"[rng.randi() % 3], at + out * 0.05, atan2(-out.x, -out.z), tint[c])
			elif roll < 0.85:
				for n in rng.randi_range(3, 5):
					var h := rng.randf_range(0.3, 0.95)
					_shroom(decor, _foot(rock, _center(c, -DEPTH) + side * (s + rng.randf_range(-0.8, 0.8)), out) - out * rng.randf_range(0.02, 0.25), h, _near_col(c))
			if rng.randf() < 0.3:   # bracket fungi up the wall
				var at := _foot(rock, _center(c, -DEPTH) - side * s, out)
				_kit(decor, "tunnel/shelves_" + "ab"[rng.randi() % 2], at + out * 0.22 + Vector3(0, rng.randf_range(0.9, 1.5), 0), atan2(-out.x, -out.z), tint[c])
	for q: Vector2i in alcoves:   # each alcove has something in it, against its back wall
		var al: Dictionary = alcoves[q]
		var out: Vector3 = al["out"]
		var back: Vector3 = _foot(rock, al["at"], out)
		_grow(decor, back - out * 0.35, out, al["host"])
	for c: Vector2i in pockets:   # and so do the blind ends
		var out := Vector3(pockets[c].x, 0, pockets[c].y)
		_grow(decor, _foot(rock, _center(c, -DEPTH), out) - out * 0.4, out, c)

## Where the wall's foot is from p towards out
func _foot(rock, p: Vector3, out: Vector3) -> Vector3:
	for n in 24:
		if rock.at(p.x, p.z) <= 0.05:
			break
		p += out * maxf(rock.at(p.x, p.z) * 0.8, 0.04)
	return p

func _grow(decor: Node3D, p: Vector3, out: Vector3, c: Vector2i) -> void:
	var side := Vector3(out.z, 0, -out.x)
	match rng.randi() % 4:
		0:   # a heap of crystals
			CavernFlora.crystal_cluster(decor, p + out * 0.15, tint[c], 5, 1.0, 0.45)
		1:   # a family of big caps
			for n in 5:
				_shroom(decor, p + side * (n - 2) * 0.34 + out * (0.1 - 0.06 * (n % 2)), [0.55, 0.9, 1.35, 0.75, 0.45][n], tint[c] if n % 2 == 0 else _near_col(c))
		2:   # old bones, long overgrown
			for n in 4:
				var bone := CavernKit.node("Bone", CavernKit.fungus(), p + side * rng.randf_range(-0.5, 0.5) - out * rng.randf_range(0.0, 0.4) + Vector3(0, 0.05, 0), Vector3(0.7, 0.7, rng.randf_range(0.35, 0.6)), rng.randf() * TAU)
				if bone != null:
					decor.add_child(bone)
			var skull := CavernKit.node("Skull", CavernKit.fungus(), p + out * 0.1, Vector3.ONE * 1.3, atan2(-out.x, -out.z) + 0.4)
			if skull != null:
				decor.add_child(skull)
			for n in 3:
				_shroom(decor, p + side * (n - 1) * 0.5 + out * 0.2, rng.randf_range(0.3, 0.5), tint[c])
		3:   # shelves up the back wall over a bed of stones
			_kit(decor, "tunnel/shelves_a", p + out * 0.55 + Vector3(0, 0.7, 0), atan2(-out.x, -out.z), tint[c])
			_kit(decor, "tunnel/shelves_b", p + out * 0.5 + side * 0.75 + Vector3(0, 1.3, 0), atan2(-out.x, -out.z), tint[c])
			_kit(decor, "tunnel/pebbles_b", p + out * 0.3, atan2(-out.x, -out.z), tint[c])

## A model from Tunnel.glb, its buds in the tunnel's colour
func _kit(into: Node3D, name: String, pos: Vector3, yaw: float, col: Color) -> void:
	var me := Kit.mesh(name)
	if me == null:
		return
	var mi := MeshInstance3D.new()
	mi.mesh = me
	mi.transform = Transform3D(Basis(Vector3.UP, yaw), pos)
	for si in me.get_surface_count():
		var m := me.surface_get_material(si)
		if m is ShaderMaterial and m.shader.resource_path.ends_with("kit_glow.gdshader"):
			mi.set_surface_override_material(si, CavernKit.fungus(col, true))
		elif m is ShaderMaterial:   # (a little light of its own: brown wood went black down here)
			if _soft == null:
				_soft = m.duplicate()
				_soft.set_shader_parameter("lift", 0.3)
			mi.set_surface_override_material(si, _soft)
	into.add_child(mi)

## Lights: at the junction, along the corridors, and where a stretch would be black. In the tunnel's colour
func _light(body: Node3D) -> void:
	var lit: Array = []
	for l in body.find_children("*", "OmniLight3D", true, false):
		lit.append(l.position)
	var left := LIGHTS - lit.size()
	var order := [junction]
	order.append_array(cells.keys())
	for c: Vector2i in order:
		if left <= 0:
			break
		var p := _center(c, -DEPTH + 3.6)
		if cells[c]["ramp"] >= 0 or lit.any(func(q: Vector3): return q.distance_to(p) < C * 2.2):
			continue
		left -= 1
		lit.append(p)
		var l: OmniLight3D = sc._omni(body, p, (tint[c] as Color).lerp(Color(1.0, 0.85, 0.65), 0.4), 2.1, 14.0)
		l.shadow_enabled = false

func _solid(body: StaticBody3D, pos: Vector3, size: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.position = pos
	body.add_child(cs)

## A glowing mushroom: pale stem, cap lit from within (no collision: you walk through the small ones)
func _shroom(body: Node3D, pos: Vector3, h: float, col: Color) -> void:
	var stem := CylinderMesh.new()
	stem.top_radius = h * 0.07
	stem.bottom_radius = h * 0.1
	stem.height = h
	stem.radial_segments = 8   # (2026-12-22: 64 by default: these were most of the triangles on the map)
	stem.rings = 1
	var s := MeshInstance3D.new()
	s.mesh = stem
	s.material_override = _stem_mat
	s.position = pos + Vector3(0, h * 0.5, 0)
	s.rotation = Vector3(rng.randf_range(-0.15, 0.15), 0, rng.randf_range(-0.15, 0.15))
	var km := CavernKit.node("GlowCap", CavernKit.fungus(col, true), pos, Vector3(h * 0.44, h * 1.15, h * 0.44), pos.x * 9.0)
	if km != null:
		s.free()
		body.add_child(km)
		return
	body.add_child(s)
	var cap := SphereMesh.new()
	cap.radius = h * 0.42
	cap.height = h * 0.36
	cap.is_hemisphere = true
	cap.radial_segments = 16
	cap.rings = 6
	var c := MeshInstance3D.new()
	c.mesh = cap
	c.material_override = Gfx.material(col, true)
	c.position = pos + Vector3(0, h * 0.95, 0)
	body.add_child(c)

