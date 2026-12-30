class_name Pickup
extends Node3D
## Drops. kind: "xp" (soul / essence), "coin", "potion" (heal), "rush" (fire-rate buff),
## "chest" (hound-round reward: full heal + free upgrade), "relic" (boss reward: mega upgrade).
## Drops fall: one dropped in mid air (a moth, an enemy knocked up or on a ledge) hops up a
## little, falls under GRAVITY onto the floor or ledge below it, and only then rests and bobs.
## (Online the host does the falling; joined players' copies just follow its positions.)

var kind: String = "xp"
var player: Player        # the hero it's flying to (with several heroes: the nearest living one)
var attracted: bool = false
var _pick_t := 0.0
# "purse": coins a hero dropped going down late in a run (main.gd _pay_for_down). It waits to be walked into.
var coins := 0
var owner_hero: Player
var whose := ""
const SHARE_XP_RANGE := 25.0   # co-op: soul orbs count for every teammate this close too
# Online co-op: joined players see the host's drops as copies (net_puppet) that only move
# where the host says; the host does the collecting
var net_id := 0
var net_puppet := false
var net_pos := Vector3.ZERO
static var _next_net_id := 0
# Falling (host / offline only)
const GRAVITY := 24.0                 # m/s^2
const MAX_FALL := 30.0                # m/s, fastest it falls
const POP_UP := Vector2(1.5, 3.0)     # m/s, the little hop up it makes when dropped (min, max)
const BOB_H := 0.1                    # m, bob height once landed
const REST_H := {"xp": 0.45, "coin": 0.4, "potion": 0.35, "rush": 0.3, "chest": 0.4, "relic": 1.2, "purse": 0.42}
var _vel_y := 0.0
var _floor_y := NAN                   # height it rests at (ground under it + REST_H), found once
var _landed := false
var _bob_t := 0.0

func _ready() -> void:
	add_to_group("pickups")
	if not net_puppet:
		_next_net_id += 1
		net_id = _next_net_id
	match "" if ItemKit.drop(self, kind) else kind:   # (the Blender models, item_kit.gd; else plain shapes)
		"xp":
			var o := Gfx.part(Gfx.shared_sphere(0.18), DungeonTheme.c("xp"), Vector3.ZERO, true)
			o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(o)
		"coin":
			var m := Gfx.part(Gfx.shared_cyl(0.3, 0.07), DungeonTheme.c("coin"), Vector3.ZERO, true)
			m.rotation.x = PI / 2.0
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(m)
		"potion":   # round flask with a cork
			add_child(Gfx.part(Gfx.sphere(0.28), DungeonTheme.c("potion"), Vector3.ZERO, true))
			add_child(Gfx.part(Gfx.cyl(0.09, 0.25), DungeonTheme.c("potion"), Vector3(0, 0.3, 0), true))
			add_child(Gfx.part(Gfx.cyl(0.1, 0.1), Color(0.5, 0.35, 0.2), Vector3(0, 0.46, 0)))
		"rush":   # tall vial
			add_child(Gfx.part(Gfx.cyl(0.14, 0.5), DungeonTheme.c("rush"), Vector3.ZERO, true))
			add_child(Gfx.part(Gfx.cyl(0.08, 0.12), Color(0.5, 0.35, 0.2), Vector3(0, 0.3, 0)))
		"purse":
			_purse_look()
		"chest", "relic":
			if kind == "chest":   # treasure chest with gold bands
				var gold := DungeonTheme.c("coin")
				add_child(Gfx.part(Gfx.box(Vector3(0.8, 0.5, 0.55)), DungeonTheme.c("chest"), Vector3(0, -0.1, 0)))
				var lid := Gfx.part(Gfx.cyl(0.275, 0.8), DungeonTheme.c("chest"), Vector3(0, 0.15, 0))
				lid.rotation.z = PI / 2.0
				add_child(lid)
				for sx in [-0.28, 0.28]:
					add_child(Gfx.part(Gfx.box(Vector3(0.07, 0.82, 0.6)), gold, Vector3(sx, 0.02, 0), true))
				add_child(Gfx.part(Gfx.box(Vector3(0.14, 0.16, 0.06)), gold, Vector3(0, 0.08, 0.29), true))
			else:   # floating relic: glowing gem inside a gold ring
				var gem := Gfx.part(Gfx.box(Vector3(0.4, 0.4, 0.4)), DungeonTheme.c("boss_trim"), Vector3.ZERO, true)
				gem.rotation = Vector3(PI / 4.0, 0, PI / 4.0)
				add_child(gem)
				var ring := TorusMesh.new()
				ring.inner_radius = 0.42
				ring.outer_radius = 0.5
				var r := Gfx.part(ring, DungeonTheme.c("coin"), Vector3.ZERO, true)
				r.rotation.x = PI / 2.0
				add_child(r)

	if kind == "chest" or kind == "relic":
		if kind == "relic":
			scale = Vector3.ONE * 1.7
		var light := OmniLight3D.new()
		light.light_color = DungeonTheme.c("coin")
		light.omni_range = 7.0
		light.light_energy = 1.4   # (was 2.5 over 10 m: it bleached the floor and the drop itself)
		add_child(light)
	if not net_puppet and not attracted:
		_vel_y = randf_range(POP_UP.x, POP_UP.y)
	if net_puppet:
		set_physics_process(false)   # the host's copy falls; this one follows its positions

## A tied leather bag with coins spilling round it, a soft shaft of light over it, a gold mark on the minimap
func _purse_look() -> void:
	var hide := Color(0.42, 0.24, 0.12)
	var bag := Gfx.part(Gfx.sphere(0.34), hide, Vector3(0, 0.0, 0))
	bag.scale = Vector3(1.0, 0.86, 1.0)
	add_child(bag)
	add_child(Gfx.part(Gfx.cyl(0.13, 0.14), hide, Vector3(0, 0.31, 0)))
	var tie := TorusMesh.new()
	tie.inner_radius = 0.11
	tie.outer_radius = 0.17
	add_child(Gfx.part(tie, DungeonTheme.c("coin"), Vector3(0, 0.28, 0)))
	var frill := Gfx.part(Gfx.sphere(0.19), hide.lightened(0.12), Vector3(0, 0.42, 0))
	frill.scale = Vector3(1.0, 0.5, 1.0)
	add_child(frill)
	for i in 5:
		var c := Node3D.new()
		c.position = Vector3(cos(i * 1.3) * 0.46, -0.24 + 0.03 * (i % 2), sin(i * 1.3) * 0.46)
		c.rotation = Vector3(1.3, i * 1.1, 0.2)
		c.scale = Vector3.ONE * 0.6
		add_child(c)
		if not ItemKit.drop(c, "coin"):
			c.add_child(Gfx.part(Gfx.cyl(0.2, 0.05), DungeonTheme.c("coin"), Vector3.ZERO, true))
	add_child(ItemKit.pillar(DungeonTheme.c("coin"), 4.0))
	set_meta("map_mark", DungeonTheme.c("coin"))
	add_to_group("proto_marks")   # (minimap.gd)

## Fall to the floor or ledge below, then rest there and bob (not while flying to a hero)
func _physics_process(delta: float) -> void:
	if is_nan(_floor_y):
		# first frame: find the ground under it once (floors and ledges don't move). The ray
		# starts a little above, so a drop on a ledge's top still finds that ledge.
		var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 0.5, 0), global_position + Vector3(0, -60.0, 0), 1)
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		_floor_y = (float(hit["position"].y) if not hit.is_empty() else 0.0) + float(REST_H.get(kind, 0.4))
	if attracted:
		return   # flying to a hero: no gravity
	if not _landed:
		_vel_y = maxf(_vel_y - GRAVITY * delta, -MAX_FALL)
		var y := global_position.y + _vel_y * delta
		if y <= _floor_y and _vel_y <= 0.0:
			y = _floor_y
			_landed = true
		global_position.y = y
	else:
		_bob_t += delta
		global_position.y = _floor_y + BOB_H * sin(_bob_t * 2.5)

## Can hero p draw it in from where they are? Not through the floor: from the tunnels under it, or
## down there from up here. Chests and relics also want you on the same level (a coin up on the
## ring may still come down to a big magnet).
const LEVEL_GAP := 3.0   # metres up or down that count as the same level
func _reaches(p: Player) -> bool:
	var me := global_position.y
	var them := p.global_position.y
	if absf(me - them) < LEVEL_GAP:
		return true
	return kind != "chest" and kind != "relic" and me > -1.0 and them > -1.0

## The nearest hero still standing who can reach it (or just the nearest)
func _pick_hero() -> Player:
	var best := Player.nearest_living(get_tree(), global_position)
	if best == null or _reaches(best):
		return best
	var best_d := INF
	for p in Player.living(get_tree()):
		var d := global_position.distance_squared_to(p.global_position)
		if d < best_d and _reaches(p):
			best_d = d
			best = p
	return best

func _process(delta: float) -> void:
	rotation.y += delta * 3.0
	if net_puppet:
		global_position = global_position.lerp(net_pos, 1.0 - exp(-14.0 * delta))
		return
	# with several heroes, look again a few times a second for the nearest one still standing
	# (once flying it keeps its hero unless they go down)
	_pick_t -= delta
	if player == null or not is_instance_valid(player) or not player.is_inside_tree() or player.is_dead or (not attracted and _pick_t <= 0.0):
		_pick_t = 0.25
		player = _pick_hero()
	if player == null:
		return
	var to := (player.global_position + Vector3(0, 1.0, 0)) - global_position
	if not attracted and kind != "purse" and player.spore_buff("magnet") > 0.0:
		attracted = true   # Drifting spores (spore_pouch.gd): everything drifts to you
	if not attracted:
		var reach := maxf(player.pickup_range, 10.0)   # biggest magnet any drop can have
		if to.length_squared() > reach * reach:
			return   # out of range: skip the rest (same result, less work per drop)
	var d := to.length()
	var magnet := 2.0
	if kind == "xp" or kind == "coin":
		magnet = player.pickup_range
	elif kind == "chest" or kind == "relic":
		magnet = 10.0
	if d < magnet and _reaches(player):
		attracted = true
	if attracted:
		global_position += to.normalized() * 16.0 * delta
	if d < 1.2 and kind == "purse":
		get_parent().purse_taken(self, player)
		queue_free()
	elif d < 1.2:
		player.collect(kind)
		if kind == "xp":   # so a support hero isn't left behind on levels
			for p in Player.living(get_tree()):
				if p != player and p.global_position.distance_to(player.global_position) < SHARE_XP_RANGE:
					p.collect("xp")
		queue_free()
