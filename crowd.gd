extends Node
## (Loaded by path: const Crowd := preload("res://crowd.gd"))
## What a crowd shares, so a swarm of 150 doesn't ask the same things 150 times (2026-12-24):
##  - one list of the enemies with their places and sizes, looked up once a tick (refresh), for
##    heroes, bots, shots and the enemies' own spacing;
##  - the heroes: who is up, where, and whether they stand on open ground;
##  - a grid for the spacing (sep_*), rebuilt every few ticks;
##  - the models' animations, played here instead of by themselves: close ones often, far ones and
##    those off screen less often (a node of this script sits in the level for that).

const NavGrid := preload("res://nav_grid.gd")
const TunnelNet := preload("res://tunnels.gd")

# ---------------- This tick's lists ----------------
static var _frame := -1
static var list: Array = []                    # the "enemies" group
static var n := 0
static var at := PackedVector3Array()          # where each one is
static var r := PackedFloat32Array()           # its hit_r
static var walks := PackedByteArray()          # 1 = on foot
static var fly := PackedInt32Array()           # which of them fly
static var heroes: Array = []                  # living heroes
static var hero_at := PackedVector3Array()

## Call before using the lists. (An enemy in them may have died since: check e.dead.)
static func refresh(tree: SceneTree) -> void:
	var f := Engine.get_physics_frames()
	if f == _frame:
		return
	_frame = f
	var now := tree.get_nodes_in_group("enemies")
	if now != list:
		list = now
		n = now.size()
		at.resize(n)
		r.resize(n)
		walks.resize(n)
		_sep_age = -9
		fly.clear()
		var i := 0
		for e in now:
			e._slot = i
			r[i] = e.hit_r
			walks[i] = 0 if e.flyer() else 1
			if walks[i] == 0:
				fly.append(i)
			i += 1
	var k := 0
	for e: Node3D in list:
		at[k] = e.position   # (enemies hang right under the level, which sits at the origin)
		k += 1
	heroes = Player.living(tree)
	hero_at.resize(heroes.size())
	var grid = NavGrid.current
	if grid != null:
		grid.pump()
	var tn = TunnelNet.current
	k = 0
	for p: Player in heroes:
		var h := p.global_position
		hero_at[k] = h
		p.on_open = grid != null and grid.is_open(h)
		p.below = tn != null and tn.underground(h)
		p.perched = grid != null and h.y > 0.0 and h.y - grid.sc.ground_y(h.x, h.z) > 0.28   # (up on something)
		k += 1

## Enemies within `radius` (plus their own size) of p, flat list. What's under the ground or the rot is left out.
static func near(tree: SceneTree, p: Vector3, radius: float) -> Array:
	refresh(tree)
	var out := []
	for i in n:
		var reach := radius + r[i]
		if at[i].distance_squared_to(p) < reach * reach:
			var e = list[i]
			if is_instance_valid(e) and not e.dead and not e.burrowed and not e.sunk:
				out.append(e)
	return out

# ---------------- Spacing: a grid of linked lists ----------------
const SEP_CELL := 1.6          # grid cell size (m); about one normal enemy's spacing
const SEP_W := 96              # cells across
const SEP_EVERY := 3           # rebuilt this often (ticks)
static var _sep_age := -9
static var _head := PackedInt32Array()
static var _next := PackedInt32Array()

static func sep_grid(tree: SceneTree) -> void:
	refresh(tree)
	if _frame - _sep_age < SEP_EVERY and _frame >= _sep_age:
		return
	_sep_age = _frame
	_head.resize(SEP_W * SEP_W)
	_head.fill(-1)
	_next.resize(n)
	for i in n:
		if walks[i] == 0:
			continue
		var p := at[i]
		var c := clampi(floori(p.z / SEP_CELL) + SEP_W / 2, 1, SEP_W - 2) * SEP_W + clampi(floori(p.x / SEP_CELL) + SEP_W / 2, 1, SEP_W - 2)
		_next[i] = _head[c]
		_head[c] = i

## How hard the ones round it push enemy `slot` (standing at `here`), 1 = one fully overlapping
static func push(slot: int, here: Vector3, most: int) -> Vector2:
	var cx := clampi(floori(here.x / SEP_CELL) + SEP_W / 2, 1, SEP_W - 2)
	var cz := clampi(floori(here.z / SEP_CELL) + SEP_W / 2, 1, SEP_W - 2)
	var my_r := r[slot] * 0.6
	var x := here.x
	var z := here.z
	var px := 0.0
	var pz := 0.0
	var found := 0
	for row in range(cz - 1, cz + 2):
		for c in range(row * SEP_W + cx - 1, row * SEP_W + cx + 2):
			var i := _head[c]
			while i >= 0:
				if i != slot:
					var p := at[i]
					var ox := x - p.x
					var oz := z - p.z
					var want := my_r + r[i] * 0.6
					var d2 := ox * ox + oz * oz
					if d2 < want * want:
						if d2 < 0.0001:
							ox = randf() - 0.5
							oz = randf() - 0.5
							d2 = ox * ox + oz * oz + 0.00001
						var d := sqrt(d2)
						var k := (1.0 - d / want) / d
						px += ox * k
						pz += oz * k
						found += 1
						if found >= most:
							return Vector2(px, pz)
				i = _next[i]
	return Vector2(px, pz)

# ---------------- Animations ----------------
const NEAR := 11.0             # closer than this: ANIM_NEAR times a second...
const MID := 24.0
const ANIM_NEAR := 1.0 / 100.0
const ANIM_MID := 1.0 / 50.0
const ANIM_FAR := 1.0 / 25.0
const ANIM_AWAY := 1.0 / 10.0  # not on the screen at all
# Not all in one frame (2026-12-27): after a slow frame every body was behind at once, which made the next one
# slow as well (12 ms and more with 70 of them). Now each frame moves as many on as fit, and the rest are first
# in the next one.
const BUDGET := 1200.0         # microseconds a frame...
const BUDGET_SHARE := 0.2      # ...or this much of the frame when frames are long, so nobody stands still

static var _node: Node = null
var _mix: Array = []           # AnimationPlayers and AnimationTrees...
var _who: Array = []           # ...the enemy each belongs to...
var _due := PackedFloat32Array()    # ...seconds until it moves on...
var _acc := PackedFloat32Array()    # ...and how far it's behind
var _from := 0                 # who is first this frame
var _gone: Array = []

## Takes over the playing of an enemy's animations
static func animate(e: Node3D) -> void:
	if e.visual == null:
		return
	var all: Array = e.visual.find_children("*", "AnimationMixer", true, false).filter(func(m): return m.active and m.callback_mode_process == AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE)
	if all.size() > 1:   # (a tree plays its player's clips: only the tree runs)
		var trees := all.filter(func(m): return m is AnimationTree)
		if not trees.is_empty():
			all = trees
	if all.is_empty():
		return
	if _node == null or not is_instance_valid(_node):
		_node = new()
		_node.name = "CrowdAnim"
		e.get_parent().add_child(_node)
	for m: AnimationMixer in all:
		m.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		_node._mix.append(m)
		_node._who.append(e)
		_node._due.append(randf() * ANIM_MID)
		_node._acc.append(0.0)

func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	var eye := cam.global_position if cam != null else Vector3.ZERO
	var stop := Time.get_ticks_usec() + int(maxf(BUDGET, delta * 1e6 * BUDGET_SHARE))
	var full := false
	var i := mini(_from, _mix.size() - 1)
	for k in _mix.size():
		_acc[i] += delta
		_due[i] -= delta
		if _due[i] <= 0.0 and not full:
			var m = _mix[i]
			var e = _who[i]
			if not is_instance_valid(m):
				_gone.append(i)
			elif not is_instance_valid(e) or e.dead:   # a body falling: it plays that by itself
				m.advance(_acc[i])
				m.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE
				_gone.append(i)
			else:
				if e.can_process():
					m.advance(_acc[i])
					e.bank(_acc[i])
				_acc[i] = 0.0
				_due[i] = gap(cam, eye, e.position)
			if Time.get_ticks_usec() > stop:
				full = true
				_from = i - 1 if i > 0 else 999999
		i = i - 1 if i > 0 else _mix.size() - 1
	if not _gone.is_empty():
		_gone.sort()   # (from the back: the last one takes the place of the one that goes)
		for k in range(_gone.size() - 1, -1, -1):
			_drop(_gone[k])
		_gone.clear()

func _drop(i: int) -> void:
	var last := _mix.size() - 1
	_mix[i] = _mix[last]
	_who[i] = _who[last]
	_due[i] = _due[last]
	_acc[i] = _acc[last]
	_mix.pop_back()
	_who.pop_back()
	_due.resize(last)
	_acc.resize(last)

## Seconds between poses for a body at p
static func gap(cam: Camera3D, eye: Vector3, p: Vector3) -> float:
	var d2 := eye.distance_squared_to(p)
	if cam != null and d2 > 36.0 and not cam.is_position_in_frustum(p + Vector3(0, 1.0, 0)) and not cam.is_position_in_frustum(p + (eye - p) * 0.12):
		return ANIM_AWAY
	if d2 < NEAR * NEAR:
		return ANIM_NEAR
	return ANIM_MID if d2 < MID * MID else ANIM_FAR
