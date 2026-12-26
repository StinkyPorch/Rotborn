extends Node3D
## Underground tunnels (2026-12-20; replaces the burrow mounds of earlier the same day, which
## sat on the floor and didn't feel underground).
##
## One entrance hole near a side of the ground floor: a ramp cut into the ground goes down
## DEPTH metres into a corridor, which runs inward to a junction and splits into branches.
## Each branch turns toward another side of the map and comes back up a ramp of its own: a
## different exit hole. All on a grid of C-metre cells, so junctions and corners build
## themselves: every carved cell gets a floor and a ceiling, and a wall on each side with no
## carved neighbour. Lit by glowing mushrooms, hanging spore sacs and a few coloured lights.
##
## Enemies (and flying bugs) follow you down: waypoint() walks them to the best hole, down the
## ramp and along the corridors (a step at a time over the grid), and out again the same way.
##
## Placed with the map's dice (joined players get the same layout), after the landmarks, hills
## and mountains and before the pillars and props, which keep off the holes (scenery.gd).
## Loaded by path from scenery.gd and enemy.gd (no class_name).

const CavernKit := preload("res://cavern_kit.gd")   # Blender-made models (2026-12-22)
const Kit := preload("res://map_kit.gd")   # pit props, rubble, stalactites, roots (2026-12-22)
const C := 4.0              # grid cell size = corridor width (m)
const DEPTH := 6.0          # tunnel floor height is -DEPTH (2026-12-21: was 5; a 5 m ceiling now, was 4)
const CEIL := -1.0          # tunnel ceiling: the underside of the ground slab
const RAMP_CELLS := 3       # a ramp is 3 cells long (12 m down 5 m: about 23 degrees)
const EXITS := 3            # branches from the junction (fewer if they don't fit)
const OUT := 11             # how far out (cells from the middle) the holes sit: about 46 m
const RAIL_H := 0.8         # low rock rail round the sides and back of each hole
const MAX_LIGHTS := 8
const FILL_LIGHTS := 10    # more lights where a stretch would be black (2026-12-22)
const SHROOM_EVERY := 2     # mushroom clusters in every 2nd cell along each wall
const DIRS := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]

static var current: Node3D   # the running map's tunnels (enemies ask it for directions)

var sc: Node3D               # scenery.gd
var cells := {}              # Vector2i -> {"ramp": -1 or the ramp's index, "k": 0 bottom .. 2 top}
var ramps: Array = []        # {"cells": [bottom, mid, top], "dir": Vector2i (bottom to top), "top": Vector3, "bottom": Vector3}
var junction := Vector2i.ZERO
var _dist := {}              # target cell -> {cell: steps}, filled as asked
var _cols: Array = []
var _stem_mat: StandardMaterial3D
var _lights := 0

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
	for attempt in 80:
		if _plan():
			break
	if ramps.size() < 2:   # no room this map (rare): no tunnels
		cells.clear()
		ramps.clear()
		return
	var holes: Array = []
	for r in ramps:
		holes.append(_ramp_rect(r))
		for c: Vector2i in r["cells"]:   # no pillars, props or enemy spawns on a hole (or just round it)
			sc._reserve(_center(c, 0.0), C * 0.75 + 1.0, true)
		sc._reserve(r["top"], 2.5, true)   # and a clear way in at the top
	sc.cut_ground(holes)
	_build_geometry()
	if OS.is_debug_build() and OS.has_environment("ROTBORN_DEBUG_MAP"):
		print("map: tunnels, %d cells, entrance %s, exits %s" % [cells.size(), ramps[0]["top"], ramps.slice(1).map(func(r): return r["top"])])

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
	var top := _out_cell(n, randi_range(-5, 5))
	var ent := _ramp_cells(top, n)
	if not _holes_free(ent):
		return false
	_add_ramp(ent, n)
	junction = ent[0] - n * randi_range(4, 6)   # straight in from the ramp's foot
	_carve_line(ent[0] - n, junction)
	for k in range(1, 4):
		if ramps.size() - 1 >= EXITS:
			break
		var en: Vector2i = sides[k]
		for t in 6:   # a few offsets along that side
			var et := _out_cell(en, randi_range(-6, 6))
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
		if absf(p.x) > half or absf(p.z) > half or cells.has(c) or not sc._is_free(p, C * 0.75 + 0.5):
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

# ---------------- Questions (enemies, weather) ----------------
func cell_of(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / C), floori(p.z / C))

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
	var wall: Color = sc.T["wall"]
	var floor_mat: Material = sc.floor_mat if sc.floor_mat != null else Gfx.material(sc.T["floor_a"], false)
	var n_cell := 0
	for c: Vector2i in cells:
		var info: Dictionary = cells[c]
		if info["ramp"] >= 0:
			continue
		n_cell += 1
		var ctr := _center(c, 0.0)
		# floor, and a rough rock ceiling just under the ground slab
		_solid(body, ctr + Vector3(0, -DEPTH - 0.25, 0), Vector3(C, 0.5, C))
		var fl := MeshInstance3D.new()
		fl.mesh = Gfx.box(Vector3(C, 0.5, C))
		fl.material_override = floor_mat
		fl.position = ctr + Vector3(0, -DEPTH - 0.25, 0)
		body.add_child(fl)
		body.add_child(Gfx.part(Gfx.box(Vector3(C, 0.3, C)), wall, ctr + Vector3(0, CEIL - 0.16, 0)))
		if randf() < 0.35:   # a lump hanging from the ceiling
			var lump := Gfx.part(Gfx.box(Vector3(randf_range(0.8, 1.6), randf_range(0.4, 0.9), randf_range(0.8, 1.6))), wall,
				ctr + Vector3(randf_range(-1.0, 1.0), CEIL - 0.4, randf_range(-1.0, 1.0)))
			lump.rotation = Vector3(randf_range(-0.3, 0.3), randf() * TAU, randf_range(-0.3, 0.3))
			var rock := CavernKit.mesh("Lump", lump.position)
			if rock != null:
				lump.scale = (lump.mesh as BoxMesh).size * 0.75
				lump.mesh = rock
			body.add_child(lump)
		# walls on every side that doesn't lead on
		for dv: Vector2i in DIRS:
			if cells.has(c + dv) and _joins(c, dv) and _joins(c + dv, -dv):
				continue
			var wc := ctr + Vector3(dv.x, 0, dv.y) * (C * 0.5 + 0.3) + Vector3(0, (-DEPTH + CEIL) * 0.5, 0)
			var size := Vector3(0.6, DEPTH + CEIL + 0.6, C + 0.6) if dv.x != 0 else Vector3(C + 0.6, DEPTH + CEIL + 0.6, 0.6)
			_solid(body, wc, size)
			body.add_child(Gfx.part(Gfx.box(size), wall, wc))
			body.add_child(Gfx.part(_vault(c, dv, 0.0, -C * 0.5 - 0.35, C * 0.5 + 0.35, 0.28), wall, Vector3.ZERO))   # the rounded rock face
			if n_cell % SHROOM_EVERY == 0:   # mushrooms at the foot of the wall
				var col := _col()
				var foot := ctr + Vector3(dv.x, 0, dv.y) * (C * 0.5 - 0.45) + Vector3(0, -DEPTH, 0)
				var side := Vector3(dv.y, 0, dv.x)
				for k in randi_range(2, 4):
					_shroom(body, foot + side * randf_range(-1.4, 1.4) - Vector3(dv.x, 0, dv.y) * randf_range(0.0, 0.4), randf_range(0.3, 0.8), col)
		if randf() < 0.3:
			_sac(body, ctr + Vector3(randf_range(-1.0, 1.0), CEIL - 0.3, randf_range(-1.0, 1.0)), _col())
		_dress(body, c, ctr)
		if (c == junction or n_cell % 6 == 0) and _lights < MAX_LIGHTS:
			_lights += 1
			var l: OmniLight3D = sc._omni(body, ctr + Vector3(0, -DEPTH + 2.6, 0), _col(), 1.6, 9.0)
			l.shadow_enabled = false
	for r in ramps:
		_build_ramp(body, r, wall, floor_mat)
	_build_ribs(body)
	_build_mine_cart(body)
	_furnish(body)
	_fill_lights(body)
	sc._flush_vines(self)   # the roots hanging from the ceilings (scenery.gd draws them in bulk)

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
	var deep := bsize + Vector3(0, -CEIL + 0.3, 0)   # (its stone goes on down to the corridor's ceiling)
	body.add_child(Gfx.part(CavernKit.block(deep), STONE, back + Vector3(0, (CEIL - 0.3) * 0.5, 0)))
	# the way in (2026-12-21, was two big glowing mushrooms): an arched stone gateway over the
	# top of the ramp, a lantern hanging in it, a glowing rune on the keystone, sconces down the walls
	var col := _col()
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
	if _lights < MAX_LIGHTS:
		_lights += 1
		var l: OmniLight3D = sc._omni(body, _center(r["cells"][0], -DEPTH + 2.4), col, 1.5, 8.0)
		l.shadow_enabled = false

# ---------------- Round tunnels (2026-12-20) ----------------
# The walls used to be flat boxes meeting a flat ceiling. Now every wall gets a curved rock
# face: straight up from the floor, then curving in toward the ceiling, so a corridor reads as
# a vault. The surface is roughened with noise of its world position (so neighbouring panels
# match) and pushed back into the wall, never out past the collision. Flat-shaded, in the
# map's rock (scenery.gd _texture_rock gives it the banded sediment look).
const VAULT_IN := 1.35   # how far the vault curves in from the wall at the top (m)
const VAULT_STEPS := 9   # up the curve
const VAULT_ALONG := 6   # along the wall

## Height and inset of the vault profile at t (0 floor .. 1 top)
func _vault_profile(t: float) -> Vector2:
	var a := t * PI * 0.5
	return Vector2(VAULT_IN * (1.0 - cos(a)), -DEPTH + (DEPTH + CEIL - 0.2) * sin(a))

## Rocky bumps: the same everywhere for the same spot (0..1)
func _bump(p: Vector3) -> float:
	var v := sin(p.x * 1.7 + p.z * 0.9) * 0.5 + sin(p.y * 2.3 - p.x * 0.6 + p.z * 1.3) * 0.3 + sin((p.x - p.z) * 3.1 + p.y) * 0.2
	return clampf(v * 0.5 + 0.5, 0.0, 1.0)

## One curved face along side dv of cell c, from s0 to s1 along the wall, set `extra` metres
## in from it (ribs stand proud of the rock), roughened by `rough` metres
func _vault(c: Vector2i, dv: Vector2i, extra: float, s0: float, s1: float, rough: float) -> ArrayMesh:
	var ctr := _center(c, 0.0)
	var out := Vector3(dv.x, 0, dv.y)
	var along := Vector3(dv.y, 0, dv.x)
	var grid: Array = []
	for i in VAULT_STEPS + 1:
		var row: Array = []
		var t := float(i) / VAULT_STEPS
		var pr := _vault_profile(t)
		for j in VAULT_ALONG + 1:
			var s := lerpf(s0, s1, float(j) / VAULT_ALONG)
			var p := ctr + out * (C * 0.5 - pr.x - extra) + along * s
			p.y = pr.y
			if rough > 0.0 and i > 0 and i < VAULT_STEPS:   # (edges stay put: they meet the floor and ceiling)
				var b := _bump(p)
				p += out * b * rough * (1.0 - t * 0.5) - Vector3(0, b * rough * t * 0.6, 0)
			row.append(p)
		grid.append(row)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in VAULT_STEPS:
		for j in VAULT_ALONG:
			var a: Vector3 = grid[i][j]
			var b: Vector3 = grid[i][j + 1]
			var cc: Vector3 = grid[i + 1][j + 1]
			var d: Vector3 = grid[i + 1][j]
			_tri(st, a, b, cc, -out)
			_tri(st, a, cc, d, -out)
	return st.commit()

## A triangle facing `facing` (Godot draws clockwise faces), flat-shaded
func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, facing: Vector3) -> void:
	var n := (b - a).cross(c - a)
	if n.length_squared() < 1e-8:
		return
	if n.dot(facing) > 0.0:
		var tmp := b
		b = c
		c = tmp
	else:
		n = -n
	n = n.normalized()
	for v in [a, b, c]:
		st.set_normal(n)
		st.add_vertex(v)

## Root ribs arching over the straight runs, every other cell: two curved halves following the
## vault, a beam across the top, the odd one glowing faintly
func _build_ribs(body: Node3D) -> void:
	var root := Color(0.34, 0.25, 0.18)
	var k := 0
	for c: Vector2i in cells:
		if cells[c]["ramp"] >= 0:
			continue
		for dv: Vector2i in [Vector2i(1, 0), Vector2i(0, 1)]:   # each boundary once
			var nb: Vector2i = c + dv
			if not cells.has(nb) or cells[nb]["ramp"] >= 0 or not (nb in _links(c)):
				continue
			if not (_straight(c, dv) and _straight(nb, dv)):
				continue
			k += 1
			if k % 2 == 1:   # pit props between the ribs
				Kit.add(body, "tunnel/timber_" + "ab"[k / 2 % 2], _center(c, -DEPTH) + Vector3(dv.x, 0, dv.y) * C * 0.5, atan2(dv.x, dv.y))
				continue
			var glow := k % 6 == 0
			var col: Color = _col() if glow else root
			var perp := Vector2i(dv.y, dv.x)
			var edge := C * 0.5   # the shared edge, along +dv from c's centre
			for side: Vector2i in [perp, -perp]:
				body.add_child(Gfx.part(_rib_half(c, side, dv, edge), col, Vector3.ZERO, glow))
			var top := _center(c, CEIL - 0.45) + Vector3(dv.x, 0, dv.y) * edge
			var beam := Gfx.part(Gfx.box(Vector3(0.42, 0.34, C - VAULT_IN * 1.6) if dv.y != 0 else Vector3(C - VAULT_IN * 1.6, 0.34, 0.42)), col, top, glow)
			body.add_child(beam)

## Is cell c a straight piece of corridor along dv (open both ways along it, walled both sides)?
func _straight(c: Vector2i, dv: Vector2i) -> bool:
	var perp := Vector2i(dv.y, dv.x)
	var links := _links(c)
	return not (c + perp in links) and not (c - perp in links)

## Half a rib: a band 0.42 m wide following the vault on side `side` of cell c, at distance
## `edge` along dv from the cell's centre, standing 0.12 m proud of the rock
func _rib_half(c: Vector2i, side: Vector2i, dv: Vector2i, edge: float) -> ArrayMesh:
	var along := Vector3(side.y, 0, side.x)   # the direction _vault() runs along for this side
	var dvv := Vector3(dv.x, 0, dv.y)
	var s := edge * along.dot(dvv)
	return _vault(c, side, 0.12, s - 0.21, s + 0.21, 0.0)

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
	var n := 9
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
	if _lights < MAX_LIGHTS + 3:
		_lights += 1
		var l: OmniLight3D = sc._omni(body, hang - Vector3(0, 0.7, 0), Color(1.0, 0.72, 0.4), 1.6, 8.0)
		l.shadow_enabled = false

# ---- Things down here (2026-12-21) ----
# Roots and vines hanging from the ceiling, crystal clusters in the corners, glowing spore
# pools, old mine rails along the straight runs (and one abandoned cart), bones, and the odd
# giant mushroom growing up to the roof. Only visual, nothing to bump into but the cart.
var _cart_spot := []   # [centre, axis] of a straight cell for the mine cart
func _dress(body: StaticBody3D, c: Vector2i, ctr: Vector3) -> void:
	var fy := -DEPTH
	var lr := randf()
	if lr < 0.45:   # roots through the ceiling
		for k in randi_range(3, 6):
			sc._vine(body, ctr + Vector3(randf_range(-1.6, 1.6), CEIL - 0.25, randf_range(-1.6, 1.6)), randf_range(0.8, 3.0), Vector3(0.3, 0, 0.3), randf() < 0.3)
	for dv: Vector2i in [Vector2i(1, 0), Vector2i(0, 1)]:   # mine rails along straight runs
		if c == junction or not _straight(c, dv) or not cells.has(c + dv) and not cells.has(c - dv):
			continue
		if not (_joins(c, dv) or _joins(c, -dv)):
			continue
		var ax := Vector3(dv.x, 0, dv.y)
		var across := Vector3(dv.y, 0, dv.x)
		var track := CavernKit.node("Track", CavernKit.fungus(), ctr + Vector3(0, fy, 0), Vector3.ONE, atan2(ax.x, ax.z))
		if track != null:
			body.add_child(track)
		for sx: float in ([] if track != null else [-0.45, 0.45]):
			body.add_child(Gfx.part(Gfx.box(Vector3(0.07, 0.08, C) if dv.y != 0 else Vector3(C, 0.08, 0.07)), Color(0.32, 0.26, 0.22), ctr + across * sx + Vector3(0, fy + 0.2, 0)))
		for k in 5:
			var sl := Gfx.part(Gfx.box(Vector3(1.3, 0.1, 0.22) if dv.y != 0 else Vector3(0.22, 0.1, 1.3)), Color(0.3, 0.2, 0.12), ctr + ax * (-C * 0.5 + 0.4 + k * 0.8) + Vector3(0, fy + 0.08, 0))
			sl.rotation.y = randf_range(-0.06, 0.06)
			if track != null:   # (the dice are still rolled)
				sl.free()
			else:
				body.add_child(sl)
		if randf() < 0.3:
			_cart_spot = [ctr, ax]
		break
	var r := randf()
	var corner := ctr + Vector3(signf(randf() - 0.5) * 1.3, fy, signf(randf() - 0.5) * 1.3)
	if r < 0.18:   # crystals
		CavernFlora.crystal_cluster(body, corner, _col(), randi_range(3, 6), randf_range(0.6, 1.4), 0.5)
	elif r < 0.3:   # a glowing spore pool
		var pool := Gfx.part(Gfx.cyl(randf_range(0.6, 1.0), 0.04), _col().darkened(0.2), ctr + Vector3(randf_range(-0.6, 0.6), fy + 0.03, randf_range(-0.6, 0.6)), true)
		pool.scale = Vector3(1.0, 1.0, randf_range(0.6, 1.0))
		body.add_child(pool)
	elif r < 0.38:   # bones
		for k in randi_range(3, 6):
			var b := Gfx.part(Gfx.cyl(0.04, randf_range(0.3, 0.6)), Color(0.85, 0.82, 0.72), corner + Vector3(randf_range(-0.4, 0.4), 0.05, randf_range(-0.4, 0.4)))
			b.rotation = Vector3(PI * 0.5, randf() * TAU, 0)
			var bone := CavernKit.node("Bone", CavernKit.fungus(), b.position, Vector3(0.7, 0.7, (b.mesh as CylinderMesh).height), b.rotation.y)
			if bone != null:
				b.free()
				b = bone
			body.add_child(b)
		var skull := CavernKit.node("Skull", CavernKit.fungus(), corner, Vector3.ONE * 1.15, corner.x + corner.z)
		body.add_child(skull if skull != null else Gfx.part(Gfx.sphere(0.15), Color(0.88, 0.85, 0.76), corner + Vector3(0, 0.13, 0)))
	elif r < 0.46 and c != junction:   # a giant mushroom up to the roof
		var col := _col()
		var h := DEPTH + CEIL - 0.6
		var giant := CavernFlora.placed_fit("Mushroom_RedCap", h + 0.2, 2.0, corner, corner.x) if CavernKit.has("Giant_RedCap_m") else null
		if giant != null:
			CavernFlora.glow_model(giant, col)
			body.add_child(giant)
			return
		body.add_child(Gfx.part(Gfx.cyl(0.14, h), Color(0.82, 0.78, 0.68), corner + Vector3(0, h * 0.5, 0)))
		var cap := Gfx.part(Gfx.sphere(0.8), col, corner + Vector3(0, h, 0), true)
		cap.scale = Vector3(1.0, 0.35, 1.0)
		body.add_child(cap)

## Rubble at the foot of the walls, stalactites and roots on the ceiling (2026-12-22). Picked by a
## hash of the cell, never the map's dice, and without collision: it all hugs the rock
func _furnish(body: Node3D) -> void:
	for c: Vector2i in cells:
		if cells[c]["ramp"] >= 0:
			continue
		var ctr := _center(c, 0.0)
		var h := absi(hash(c))
		for i in DIRS.size():
			var dv: Vector2i = DIRS[i]
			var r := (h >> (i * 3)) % 7
			if r > 3 or (cells.has(c + dv) and _joins(c, dv) and _joins(c + dv, -dv)):
				continue
			var out := Vector3(dv.x, 0, dv.y)
			Kit.add(body, "tunnel/rubble_" + "abca"[r], ctr + out * (C * 0.5 - 0.12) + Vector3(0, -DEPTH, 0), atan2(-out.x, -out.z), Vector3(1.0, 0.85 + r * 0.12, 1.0))
		var spot := ctr + Vector3((h >> 13) % 5 - 2, 0, (h >> 16) % 5 - 2) * 0.35 + Vector3(0, CEIL - 0.28, 0)
		var pick := (h >> 19) % 6
		if pick < 4:
			Kit.add(body, "tunnel/" + ["drips_a", "drips_b", "roots_a", "roots_b"][pick], spot, (h >> 5) % 628 * 0.01)

## Soft lights in the stretches no other light reaches, coloured by place (no dice)
func _fill_lights(body: Node3D) -> void:
	var lit: Array = []
	for l in body.find_children("*", "OmniLight3D", true, false):
		lit.append(l.position)
	var n := 0
	for c: Vector2i in cells:
		if n >= FILL_LIGHTS:
			break
		var p := _center(c, -DEPTH + 2.6)
		if cells[c]["ramp"] >= 0 or lit.any(func(q: Vector3): return q.distance_to(p) < C * 2.4):
			continue
		n += 1
		lit.append(p)
		var l: OmniLight3D = sc._omni(body, p, (_cols[absi(hash(c)) % _cols.size()] as Color).lerp(Color(1.0, 0.8, 0.55), 0.45), 1.3, 9.0)
		l.shadow_enabled = false

## One abandoned mine cart, tipped a little, spilling crystals, on a stretch of rails
func _build_mine_cart(body: StaticBody3D) -> void:
	if _cart_spot.is_empty():
		return
	var ctr: Vector3 = _cart_spot[0]
	var ax: Vector3 = _cart_spot[1]
	var cart := Node3D.new()
	cart.position = ctr + Vector3(0, -DEPTH + 0.25, 0)
	cart.rotation = Vector3(0, atan2(ax.x, ax.z), 0.08)
	body.add_child(cart)
	var iron := Color(0.28, 0.25, 0.23)
	var model := CavernKit.node("MineCart", CavernKit.fungus(), Vector3.ZERO, Vector3(0.95, 0.95, 0.95))
	if model != null:
		cart.add_child(model)
	else:
		cart.add_child(Gfx.part(Gfx.box(Vector3(1.1, 0.12, 1.5)), iron, Vector3(0, 0.3, 0)))
		for sx: float in [-0.55, 0.55]:
			cart.add_child(Gfx.part(Gfx.box(Vector3(0.08, 0.6, 1.5)), iron.lightened(0.1), Vector3(sx, 0.6, 0)))
		for sz: float in [-0.75, 0.75]:
			cart.add_child(Gfx.part(Gfx.box(Vector3(1.1, 0.6, 0.08)), iron.lightened(0.1), Vector3(0, 0.6, sz)))
		for sx: float in [-0.45, 0.45]:
			for sz: float in [-0.5, 0.5]:
				var w := Gfx.part(Gfx.cyl(0.18, 0.08), iron.darkened(0.3), Vector3(sx, 0.18, sz))
				w.rotation.z = PI * 0.5
				cart.add_child(w)
	CavernFlora.crystal_cluster(cart, Vector3(0, 0.5, 0), _col(), 5, 0.7, 0.35)
	var only_heroes := StaticBody3D.new()   # (bloaters, elites and bosses didn't fit past it and got stuck: they walk through)
	only_heroes.collision_layer = Ledge.RIM_LAYER
	only_heroes.collision_mask = 0
	body.add_child(only_heroes)
	_solid(only_heroes, cart.position + Vector3(0, 0.5, 0), Vector3(1.2, 1.0, 1.6) if absf(ax.z) > 0.5 else Vector3(1.6, 1.0, 1.2))

func _solid(body: StaticBody3D, pos: Vector3, size: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.position = pos
	body.add_child(cs)

func _col() -> Color:
	return _cols[randi() % _cols.size()]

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
	s.rotation = Vector3(randf_range(-0.15, 0.15), 0, randf_range(-0.15, 0.15))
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

## A glowing spore sac hanging from the ceiling
func _sac(body: Node3D, pos: Vector3, col: Color) -> void:
	var km := CavernKit.node("Sac", CavernKit.fungus(col, true), pos + Vector3(0, 0.25, 0), Vector3.ONE * 1.1, pos.x * 7.0)
	if km != null:
		body.add_child(km)
		return
	var cord := CylinderMesh.new()
	cord.top_radius = 0.02
	cord.bottom_radius = 0.02
	cord.height = 0.5
	cord.radial_segments = 5
	cord.rings = 1
	var cm := MeshInstance3D.new()
	cm.mesh = cord
	cm.material_override = _stem_mat
	cm.position = pos - Vector3(0, 0.25, 0)
	body.add_child(cm)
	var ball := SphereMesh.new()
	ball.radius = 0.16
	ball.height = 0.36
	ball.radial_segments = 12
	ball.rings = 6
	var b := MeshInstance3D.new()
	b.mesh = ball
	b.material_override = Gfx.material(col.lightened(0.2), true)
	b.position = pos - Vector3(0, 0.6, 0)
	body.add_child(b)
