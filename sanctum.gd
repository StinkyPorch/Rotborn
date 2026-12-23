class_name Sanctum
extends Node3D
## A sealed room you can open with coins and bunker down in. It replaces the old
## solid building landmark. Local +Z faces the middle of the map; the door is on that wall.
##
## How it works:
## - Sealed at the start. Stand at the door and press E with UNSEAL_COST coins to open it.
## - Inside, a ward heals you slowly (WARD_REGEN health per second).
## - Press E at the door to drop the gate (GATE_COST coins). Enemies can't get in, so they
##   claw at the gate until it breaks. You can shoot through it. Press E again to raise it (free).
##   Boss shots fly through walls, so the room is not a perfect hideout.

# ---- Tuning (guesses, edit freely) ----
const UNSEAL_COST := 40        # about round 3 or 4 with normal play
const GATE_COST := 5           # each time you drop the gate
const GATE_HP_BASE := 100.0
const GATE_HP_PER_ROUND := 15.0
const GATE_DMG_TAKEN := 0.25   # enemies only do a quarter of their hit damage to the gate
const WARD_REGEN := 2.0        # health per second while inside

# ---- Shape ----
const HW := 6.0      # outer half width (x)
const HD := 5.0      # outer half depth (z)
const WALL_T := 0.6
const WALL_H := 2.8  # visible height (low, so the camera can see in)
const COLL_H := 7.0  # collision height: you can't jump in or out over the walls
const DOOR_HW := 1.4 # half the doorway width

const ROOM_NAME := "Buried Temple"    # was "Crystal Grotto" (2026-12-18)
const GATE_NAME := "crystal lattice"

const Kit := preload("res://map_kit.gd")   # Blender models (2026-12-22)
static var current: Sanctum   # the one in the running scene (enemies use it to path)

var T: Dictionary
var sealed: bool = true
var boss_lock: bool = false   # closed during boss rounds: no hiding from the boss
var gate_down: bool = false
var gate_hp: float = 0.0
var gate_max: float = 0.0
var round_num: int = 0     # main.gd keeps this up to date for gate health
var dmg_scale: float = 1.0  # enemy damage multiplier now (main.gd): the gate gets as much tougher
var player: Player
var roof: Node3D
var walls_vis: Node3D   # all wall meshes; squashed to a low cutaway while you're inside
var seal: Node3D
var seal_shape: CollisionShape3D
var gate: Node3D
var gate_shape: CollisionShape3D
var gate_body: StaticBody3D   # shots ignore it (they fly between the bars)
var inner_light: OmniLight3D
var shrine_light: OmniLight3D   # the candles on the shrine, lit and put out with inner_light

func _enter_tree() -> void:
	current = self

func _exit_tree() -> void:
	if current == self:
		current = null

static func room_name() -> String:
	return ROOM_NAME

static func gate_name() -> String:
	return GATE_NAME

func build(theme: Dictionary) -> void:
	T = theme
	var wall_col: Color = Scenery.RUIN_STONE   # a half-buried temple (2026-12-18, look 3 "overgrown ruin")
	var body := StaticBody3D.new()
	add_child(body)
	walls_vis = Node3D.new()
	add_child(walls_vis)
	# Back and side walls
	_wall(body, Vector3(0, 0, -HD + WALL_T * 0.5), Vector3(HW * 2.0, 0, WALL_T), wall_col)
	_wall(body, Vector3(-HW + WALL_T * 0.5, 0, 0), Vector3(WALL_T, 0, HD * 2.0), wall_col)
	_wall(body, Vector3(HW - WALL_T * 0.5, 0, 0), Vector3(WALL_T, 0, HD * 2.0), wall_col)
	# Front wall, split around the door
	var seg := HW - DOOR_HW
	for s in [-1.0, 1.0]:
		_wall(body, Vector3(s * (DOOR_HW + seg * 0.5), 0, HD - WALL_T * 0.5), Vector3(seg, 0, WALL_T), wall_col)
	_build_temple(body)
	# Invisible ceiling so nobody jumps in over the top
	var lid := CollisionShape3D.new()
	var lid_box := BoxShape3D.new()
	lid_box.size = Vector3(HW * 2.0, 0.5, HD * 2.0)
	lid.shape = lid_box
	lid.position = Vector3(0, COLL_H, 0)
	body.add_child(lid)
	# Corner caps (front only: the back is buried under the earth)
	for sx in [-1.0, 1.0]:
		walls_vis.add_child(Gfx.part(Gfx.box(Vector3(1.0, WALL_H + 0.4, 1.0)), wall_col, Vector3(sx * (HW - 0.4), (WALL_H + 0.4) * 0.5, HD - 0.4)))
	_build_roof()
	_build_seal()
	_build_gate()
	# Light inside, off until the room is open
	inner_light = OmniLight3D.new()
	inner_light.light_color = T["accent"]
	inner_light.light_energy = 0.0
	inner_light.omni_range = 9.0
	inner_light.position = Vector3(0, 2.2, 0)
	inner_light.set_meta("own", true)   # (scenery.gd leaves it alone: it used to set it back to 0, so the open room stayed black)
	add_child(inner_light)
	shrine_light = OmniLight3D.new()
	shrine_light.light_color = Color(1.0, 0.68, 0.36)
	shrine_light.light_energy = 0.0
	shrine_light.omni_range = 8.5
	shrine_light.position = Vector3(0, 2.0, -HD + 2.0)
	shrine_light.set_meta("own", true)
	add_child(shrine_light)
	# Ward circle on the floor
	add_child(Gfx.part(Gfx.cyl(2.2, 0.04), T["accent"], Vector3(0, 0.03, -0.5), true))
	add_child(Gfx.part(Gfx.cyl(1.9, 0.05), T["floor_b"], Vector3(0, 0.065, -0.5)))   # clear of the glow ring under it
	if Kit.has("altar/ward"):   # a rune circle drawn on the floor
		for k in 2:
			get_child(get_child_count() - 1).free()
		Kit.split(self, "altar/ward", {"glow": T["accent"]}, Vector3(0, 0.03, -0.5))
	# Lamp at the door so you can find it
	var door_light := OmniLight3D.new()
	door_light.light_color = T["light"]
	door_light.light_energy = 2.0
	door_light.omni_range = 9.0
	door_light.position = Vector3(0, 2.6, HD + 1.5)
	add_child(door_light)

## Scenery calls this once the map's materials are final: the walls and the roof each become
## a few merged meshes (they still squash and hide as one while you're inside)
func merge_parts() -> void:
	Gfx.bake(walls_vis)
	Gfx.bake(roof)

func _wall(body: StaticBody3D, center: Vector3, size: Vector3, col: Color) -> void:
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(size.x, COLL_H, size.z)
	cs.shape = bs
	cs.position = Vector3(center.x, COLL_H * 0.5, center.z)
	body.add_child(cs)
	walls_vis.add_child(Gfx.part(Gfx.box(Vector3(size.x, WALL_H, size.z)), col, Vector3(center.x, WALL_H * 0.5, center.z), false, 0.0, 0.9))

func _build_roof() -> void:
	roof = Node3D.new()
	add_child(roof)
	# stone roof slab, mostly buried under a mound of earth that grows fungus
	roof.add_child(Gfx.part(Gfx.box(Vector3(HW * 2.0 + 0.5, 0.45, HD * 2.0 + 0.4)), Scenery.RUIN_STONE, Vector3(0, WALL_H + 0.22, 0)))
	var dome := SphereMesh.new()   # (2026-12-22: whole spheres hung down into the room, in view through the open door)
	dome.height = 1.0
	dome.radius = 1.0
	dome.is_hemisphere = true
	dome.radial_segments = 24
	dome.rings = 8
	var mound := Gfx.part(dome, T["wall"], Vector3(0, WALL_H + 0.3, -0.9))
	mound.scale = Vector3(HW + 0.9, 1.9, HD + 0.3)
	roof.add_child(mound)
	var moss := Gfx.part(dome, Scenery.RUIN_MOSS, Vector3(0.4, WALL_H + 0.45, -1.1))
	moss.scale = Vector3(HW * 0.8, 1.8, HD * 0.75)
	roof.add_child(moss)
	for k in 6:
		var a := randf() * TAU
		var mp := Vector3(cos(a) * randf_range(0.5, 3.8), WALL_H + 1.6, -0.9 + sin(a) * randf_range(0.5, 2.8))
		var sm := CavernFlora.placed(["Mushroom_RedCap", "Mushroom_Common", "Mushroom_Oyster"][k % 3], randf_range(0.7, 1.6), mp, randf() * TAU)
		if sm != null:
			CavernFlora.glow_model(sm, CavernFlora.palette(T), 0.6)
			roof.add_child(sm)
	CavernFlora.crystal_cluster(roof, Vector3(-2.6, WALL_H + 1.4, -2.0), T["accent"], 4, 1.6, 0.4)

# Fungal Caverns: a half-buried temple. Plinth and cornice courses on the walls, pilasters,
# a stone arch over the door with a glowing carved tympanum, and earth banked up against the
# back and sides (with collision a little out from the walls, so nobody walks into the dirt;
# enemy paths round the room stay clear of it, see waypoint()).
const BERM_OUT := 0.75  # how far the banked earth blocks walking, out from the walls
func _build_temple(body: StaticBody3D) -> void:
	var st := Scenery.RUIN_STONE
	var moss := Scenery.RUIN_MOSS
	# plinth and cornice courses along every wall (front split round the door)
	var runs := [[Vector3(0, 0, -HD + WALL_T * 0.5), HW * 2.0, true], [Vector3(-HW + WALL_T * 0.5, 0, 0), HD * 2.0, false],
		[Vector3(HW - WALL_T * 0.5, 0, 0), HD * 2.0, false]]
	var seg := HW - DOOR_HW
	for sx in [-1.0, 1.0]:
		runs.append([Vector3(sx * (DOOR_HW + seg * 0.5), 0, HD - WALL_T * 0.5), seg, true])
	for r in runs:
		var c: Vector3 = r[0]
		var len: float = r[1]
		var along_x: bool = r[2]
		var plinth := Vector3(len, 0.4, WALL_T + 0.24) if along_x else Vector3(WALL_T + 0.24, 0.4, len)
		var cornice := Vector3(len + 0.2, 0.26, WALL_T + 0.3) if along_x else Vector3(WALL_T + 0.3, 0.26, len + 0.2)
		walls_vis.add_child(Gfx.part(Gfx.box(plinth), st, c + Vector3(0, 0.2, 0)))
		walls_vis.add_child(Gfx.part(Gfx.box(cornice), st, c + Vector3(0, WALL_H + 0.1, 0)))
	# pilasters on the front, either side of the arch and at the ends
	for sx in [-1.0, 1.0]:
		for x in [DOOR_HW + 1.5, HW - 0.4]:
			walls_vis.add_child(Gfx.part(Gfx.box(Vector3(0.55, WALL_H, 0.25)), st, Vector3(sx * x, WALL_H * 0.5, HD + 0.08)))
	# Door: square posts, then a round arch of wedge stones over a carved tympanum
	const SPRING := 2.4   # where the arch starts
	for sx in [-1.0, 1.0]:
		walls_vis.add_child(Gfx.part(Gfx.box(Vector3(0.6, SPRING, 1.0)), st, Vector3(sx * (DOOR_HW + 0.3), SPRING * 0.5, HD - 0.3)))
	var ring_r := DOOR_HW + 0.3
	var n := 9
	for i in n:
		var ang := PI * (i + 0.5) / n
		var w := Gfx.part(Gfx.box(Vector3(0.62 if i != n / 2 else 0.8, 0.5, 1.05)), st,
			Vector3(cos(ang) * ring_r, SPRING + sin(ang) * ring_r, HD - 0.3))
		w.rotation.z = ang - PI * 0.5
		walls_vis.add_child(w)
	var tymp := Gfx.part(Gfx.box(Vector3(DOOR_HW * 2.0 + 1.2, ring_r + 0.2, 0.4)), st, Vector3(0, SPRING + (ring_r + 0.2) * 0.5, HD - 0.5))
	walls_vis.add_child(tymp)
	var rune := TorusMesh.new()   # glowing carved ring on the tympanum
	rune.inner_radius = 0.42
	rune.outer_radius = 0.5
	rune.rings = 24
	var rr := Gfx.part(rune, T["accent"], Vector3(0, SPRING + 0.8, HD - 0.27), true)
	rr.rotation.x = PI / 2.0
	walls_vis.add_child(rr)
	walls_vis.add_child(Gfx.part(Gfx.sphere(0.16), T["accent"], Vector3(0, SPRING + 0.8, HD - 0.27), true))
	# a gable over the arch
	var gable := PrismMesh.new()
	gable.size = Vector3(DOOR_HW * 2.0 + 2.6, 0.9, 1.1)
	walls_vis.add_child(Gfx.part(gable, st, Vector3(0, SPRING + ring_r + 0.7, HD - 0.3)))
	# Earth banked up the back and sides: visual mounds, plus collision just out from the walls
	var berms := [[Vector3(0, 0, -HD - 0.45), Vector3(HW + 1.4, 2.5, 1.0)],
		[Vector3(-HW - 0.45, 0, -0.9), Vector3(1.0, 2.3, HD + 0.2)],
		[Vector3(HW + 0.45, 0, -0.9), Vector3(1.0, 2.3, HD + 0.2)]]
	for b in berms:
		var mound := Gfx.part(Gfx.sphere(1.0), T["wall"], b[0])
		mound.scale = b[1]
		walls_vis.add_child(mound)
		var top := Gfx.part(Gfx.sphere(1.0), moss, (b[0] as Vector3) + Vector3(0, 0.25, 0))
		top.scale = (b[1] as Vector3) * Vector3(0.85, 0.95, 0.85)
		walls_vis.add_child(top)
	for sz in [-1.0]:
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(HW * 2.0 + BERM_OUT * 2.0, COLL_H, BERM_OUT)
		cs.shape = bs
		cs.position = Vector3(0, COLL_H * 0.5, sz * (HD + BERM_OUT * 0.5))
		body.add_child(cs)
	for sx in [-1.0, 1.0]:
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(BERM_OUT, COLL_H, HD * 2.0 - 0.8)
		cs.shape = bs
		cs.position = Vector3(sx * (HW + BERM_OUT * 0.5), COLL_H * 0.5, -0.4)
		body.add_child(cs)
	# fungus on the banks
	for k in 7:
		var side: float = -1.0 if k % 2 == 0 else 1.0
		var mp := Vector3(side * (HW + 0.8), 0.9, randf_range(-HD, HD * 0.4)) if k < 5 else Vector3(randf_range(-HW, HW), 0.9, -HD - 0.8)
		var sm := CavernFlora.placed(["Mushroom_RedCap", "Mushroom_Common", "Mushroom_Laetiporus"][k % 3], randf_range(0.5, 1.1), mp, randf() * TAU)
		if sm != null:
			CavernFlora.glow_model(sm, CavernFlora.palette(T), 0.6)
			walls_vis.add_child(sm)
	# Inside: two broken column stubs and a small shrine against the back wall
	for sx in [-1.0, 1.0]:
		var h := randf_range(0.9, 1.6)
		if not Kit.add(self, "tunnel/column", Vector3(sx * (HW - 1.3), 0, -HD + 1.4), sx * 0.6, Vector3(1.0, h / 1.25, 1.0)):
			add_child(Gfx.part(Gfx.cyl(0.35, h), st, Vector3(sx * (HW - 1.3), 0.6, -HD + 1.4)))
	if not Kit.add(self, "tunnel/shrine", Vector3(0, 0, -HD + 1.05)):
		add_child(Gfx.part(Gfx.box(Vector3(2.0, 0.9, 0.7)), st, Vector3(0, 0.45, -HD + 1.0)))
		add_child(Gfx.part(Gfx.box(Vector3(1.5, 0.08, 0.5)), moss, Vector3(0, 0.94, -HD + 1.0)))
	# (2026-12-22) candle niches down the side walls, whole columns in the front corners, jars.
	# No collision, all against the walls; the ones on the walls squash with them while you're inside
	for sx in [-1.0, 1.0]:
		for z in [-1.6, 1.4]:
			Kit.add(walls_vis, "tunnel/niche", Vector3(sx * (HW - WALL_T), 1.1, z), -sx * PI * 0.5)
		Kit.add(walls_vis, "tunnel/column_full", Vector3(sx * (HW - WALL_T - 0.35), 0, HD - WALL_T - 0.35))
		Kit.add(self, "tunnel/urns", Vector3(sx * (HW - 1.0), 0, 0.0), 1.2 + sx)

# Rune-carved slab that fills the doorway until you pay to open it
func _build_seal() -> void:
	var b := StaticBody3D.new()
	b.position = Vector3(0, 0, HD - WALL_T * 0.5)
	add_child(b)
	seal_shape = CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(DOOR_HW * 2.0, COLL_H, WALL_T)
	seal_shape.shape = bs
	seal_shape.position.y = COLL_H * 0.5
	b.add_child(seal_shape)
	seal = Node3D.new()
	b.add_child(seal)
	seal.add_child(Gfx.part(Gfx.box(Vector3(DOOR_HW * 2.0, WALL_H, WALL_T * 0.8)), Scenery.RUIN_STONE, Vector3(0, WALL_H * 0.5, 0)))
	for i in 3:   # glowing runes
		var rune := Gfx.part(Gfx.box(Vector3(0.35, 0.35, 0.05)), T["accent"], Vector3((i - 1) * 0.8, 1.5, WALL_T * 0.45), true)
		rune.rotation.z = PI / 4.0
		seal.add_child(rune)
	if Kit.has("altar/ruin_seal"):   # a carved slab
		Kit.clear(seal)
		Kit.split(seal, "altar/ruin_seal", {"stone": Scenery.RUIN_STONE, "glow": T["accent"]})

# Bars that drop into the doorway. Shots pass between them.
func _build_gate() -> void:
	var b := StaticBody3D.new()
	b.position = Vector3(0, 0, HD - WALL_T * 0.5)
	add_child(b)
	gate_body = b
	gate_shape = CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(DOOR_HW * 2.0, COLL_H, 0.4)
	gate_shape.shape = bs
	gate_shape.position.y = COLL_H * 0.5
	gate_shape.disabled = true
	b.add_child(gate_shape)
	gate = Node3D.new()
	gate.visible = false
	b.add_child(gate)
	var col: Color = T["accent"]
	var n := 6
	for i in n:
		var x := -DOOR_HW + (i + 0.5) * DOOR_HW * 2.0 / n
		gate.add_child(Gfx.part(Gfx.cyl(0.07, WALL_H), col, Vector3(x, WALL_H * 0.5, 0), true, 0.0, 0.4, 0.8))
	for y in [0.6, 1.6, 2.5]:
		gate.add_child(Gfx.part(Gfx.box(Vector3(DOOR_HW * 2.0, 0.1, 0.12)), col, Vector3(0, y, 0), true, 0.0, 0.4, 0.8))
	if Kit.has("altar/gate_caverns"):
		Kit.clear(gate)
		Kit.split(gate, "altar/gate_caverns", {"glow": col})

# ---------------- Queries ----------------
func is_inside_local(l: Vector3) -> bool:
	return absf(l.x) < HW - WALL_T and absf(l.z) < HD - WALL_T and _level(l)

## On its floor, not in the tunnels underneath (they are 6 m down) or on top of it
func _level(l: Vector3) -> bool:
	return l.y > -1.8 and l.y < COLL_H

func is_inside(pos: Vector3) -> bool:
	return is_inside_local(to_local(pos))

## Your own hero is inside (prompts, the roof cutaway, the HUD)
func player_inside() -> bool:
	return holds(player)

## This hero is inside (any hero: enemies ask about the one they're after)
func holds(p: Player) -> bool:
	return p != null and is_instance_valid(p) and not sealed and is_inside(p.global_position)

func door_pos() -> Vector3:
	return to_global(Vector3(0, 0, HD))

func near_door(pos: Vector3) -> bool:
	var l := to_local(pos)
	return l.distance_to(Vector3(0, l.y, HD)) < 3.2 and _level(l)

# Where an enemy at `from` should walk to reach `goal` (the player). Sends it round the
# walls and through the door when one of them is inside and the other is not.
func waypoint(from: Vector3, goal: Vector3) -> Vector3:
	if sealed or boss_lock:
		return goal
	var lf := to_local(from)
	var lg := to_local(goal)
	var fin := is_inside_local(lf)
	var gin := is_inside_local(lg)
	if fin == gin:
		return goal
	if gin:   # go in
		var ax := absf(lf.x)
		var in_door := ax < DOOR_HW + 0.2 and lf.z > HD - 1.0 and lf.z < HD + 0.8
		if in_door or (lf.z >= HD + 0.8 and ax < DOOR_HW - 0.4):
			return to_global(Vector3(0, 0, HD - 2.0))
		if lf.z >= HD + 0.8:   # in front of the wall: line up with the door
			return to_global(Vector3(0, 0, HD + 1.8))
		var sx := signf(lf.x) if lf.x != 0.0 else 1.0
		if ax > HW + 0.3:   # beside the room: go to the front corner
			return to_global(Vector3(sx * (HW + 1.6), 0, HD + 1.6))
		return to_global(Vector3(sx * (HW + 1.6), 0, -HD - 1.6))   # behind it: back corner first
	# go out
	if absf(lf.x) > DOOR_HW - 0.4 or lf.z < HD - 1.5:
		return to_global(Vector3(0, 0, HD - 1.2))
	return to_global(Vector3(0, 0, HD + 2.5))

# True when an enemy at pos is stuck at the dropped gate (it should attack the gate)
func gate_blocks(pos: Vector3) -> bool:
	if not gate_down:
		return false
	var l := to_local(pos)
	return l.z > HD - 0.5 and l.z < HD + 2.4 and absf(l.x) < DOOR_HW + 1.2 and _level(l)

func hit_gate(amount: float) -> void:
	if not gate_down:
		return
	gate_hp -= amount * GATE_DMG_TAKEN
	Sfx.play("hit", -4.0, 0.6)
	Fx.burst(get_parent(), door_pos() + Vector3(0, 1.2, 0), Color(0.6, 0.55, 0.5), 5, 3.0, 0.06)
	if gate_hp <= 0.0:
		_set_gate(false)
		Sfx.play("enemy_die", 0.0, 0.5)
		Fx.burst(get_parent(), door_pos() + Vector3(0, 1.2, 0), Color(0.6, 0.55, 0.5), 25, 6.0, 0.12)

# ---------------- Interaction (main.gd calls these) ----------------
# Text for the on-screen prompt, or "" when nothing to do here
func prompt() -> String:
	return prompt_for(player)

## The prompt for one hero (a joined player's hero asks through the host)
func prompt_for(p: Player) -> String:
	if p == null or p.is_dead or not near_door(p.global_position) or boss_lock:
		return ""
	if sealed:
		return "Press {key} to unseal the %s  [Cost: %d]%s" % [room_name(), UNSEAL_COST,
			"" if p.coins >= UNSEAL_COST else "   need %d more" % (UNSEAL_COST - p.coins)]
	if gate_down:
		return "Press {key} to raise the %s" % gate_name()
	if not holds(p):
		return ""   # you drop the gate from inside (from outside it would only lock you out)
	return "Press {key} to drop the %s  [Cost: %d]%s" % [gate_name(), GATE_COST,
		"" if p.coins >= GATE_COST else "   need %d more" % (GATE_COST - p.coins)]

func interact() -> bool:
	return interact_for(player)

func interact_for(p: Player) -> bool:
	if prompt_for(p) == "":
		return false
	if sealed:
		if p.coins < UNSEAL_COST:
			return false
		p.coins -= UNSEAL_COST
		_unseal()
		return true
	if gate_down:
		_set_gate(false)
		return true
	if p.coins < GATE_COST:
		return false
	# Standing in the doorway: step them inside rather than drop the bars on them
	var l := to_local(p.global_position)
	if absf(l.z - (HD - WALL_T * 0.5)) < 0.8 and absf(l.x) < DOOR_HW:
		p.place_at(to_global(Vector3(l.x, l.y, HD - WALL_T - 1.0)))
	p.coins -= GATE_COST
	gate_max = (GATE_HP_BASE + GATE_HP_PER_ROUND * round_num) * dmg_scale
	gate_hp = gate_max
	_set_gate(true)
	return true

## Boss rounds: the room shuts and throws everyone out, so the boss can always reach you.
## It opens again (no charge) once the boss is dead. Sealed rooms just stay sealed.
func lock_for_boss(on: bool) -> void:
	if on == boss_lock or sealed:
		return
	boss_lock = on
	if on:
		if gate_down:
			_set_gate(false)
		var out := to_global(Vector3(0, 0.3, HD + 2.5))
		var k := 0
		for p in Player.all_heroes(get_tree()):   # every hero inside is put out by the door
			if holds(p):
				p.place_at(out + Vector3((k % 3 - 1) * 1.6, 0, (k / 3) * 1.6))
				p.velocity = Vector3.ZERO
				k += 1
		for e in get_tree().get_nodes_in_group("enemies"):
			if is_inside(e.global_position):
				e.global_position = out + Vector3(randf_range(-2.0, 2.0), 0, randf_range(0.5, 2.5))
		seal_shape.set_deferred("disabled", false)
		seal.show()
		create_tween().tween_property(seal, "position:y", 0.0, 0.6).set_trans(Tween.TRANS_QUAD)
		create_tween().tween_property(inner_light, "light_energy", 0.3, 0.6)
		create_tween().tween_property(shrine_light, "light_energy", 0.0, 0.6)
		Sfx.play("slide", 0.0, 0.5)
		Fx.burst(get_parent(), door_pos() + Vector3(0, 1.4, 0), T["accent"], 20, 5.0, 0.1)
	else:
		_unseal()

func _unseal() -> void:
	sealed = false
	seal_shape.set_deferred("disabled", true)
	Sfx.play("mega")
	Fx.burst(get_parent(), door_pos() + Vector3(0, 1.4, 0), T["accent"], 30, 6.0, 0.12)
	var tw := create_tween()
	tw.tween_property(seal, "position:y", -WALL_H - 0.2, 1.2).set_trans(Tween.TRANS_QUAD)
	tw.tween_callback(seal.hide)
	create_tween().tween_property(inner_light, "light_energy", 2.5, 1.2)
	create_tween().tween_property(shrine_light, "light_energy", 2.0, 1.2)

var _gate_tw: Tween
func _set_gate(down: bool) -> void:
	if _gate_tw != null:   # (raised and dropped again quickly: the old move hid the gate that had just come down)
		_gate_tw.kill()
	gate_down = down
	gate_shape.set_deferred("disabled", not down)
	Sfx.play("slide", 0.0, 0.6)
	if down:
		gate.visible = true
		gate.position.y = WALL_H
		_gate_tw = create_tween()
		_gate_tw.tween_property(gate, "position:y", 0.0, 0.25).set_trans(Tween.TRANS_QUAD)
	else:
		_gate_tw = create_tween()
		_gate_tw.tween_property(gate, "position:y", WALL_H, 0.3)
		_gate_tw.tween_callback(gate.hide)

func _process(delta: float) -> void:
	var inside := player_inside()
	# Cutaway while you're inside: hide the roof and squash the walls so the camera can see you
	roof.visible = not inside
	walls_vis.scale.y = lerpf(walls_vis.scale.y, 0.3 if inside else 1.0, minf(1.0, 10.0 * delta))
	if not boss_lock and not sealed and not Net.is_client():   # the ward heals every hero inside (the host does it)
		for p in Player.all_heroes(get_tree()):
			if not p.is_dead and holds(p):
				p.hp = minf(p.max_hp, p.hp + WARD_REGEN * delta)

## Joined screens: match the host's room (unsealed, shut for a boss, gate up or down). The
## host's sounds and sparks for the change arrive on their own, so these stay quiet.
func net_sync(n_sealed: bool, n_lock: bool, n_gate: bool, n_hp: float, n_max: float) -> void:
	Net.quiet = true
	var was_quiet := Sfx.fx_db
	Sfx.fx_db = -80.0
	if sealed and not n_sealed:
		_unseal()
	if n_lock != boss_lock:
		lock_for_boss(n_lock)
	if n_gate != gate_down:
		_set_gate(n_gate)
	Sfx.fx_db = was_quiet
	Net.quiet = false
	gate_hp = n_hp
	gate_max = n_max
