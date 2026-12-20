class_name Pickup
extends Node3D
## Drops. kind: "xp" (soul / essence), "coin", "potion" (heal), "rush" (fire-rate buff),
## "chest" (hound-round reward: full heal + free upgrade), "relic" (boss reward: mega upgrade).

var kind: String = "xp"
var player: Player
var attracted: bool = false

func _ready() -> void:
	add_to_group("pickups")
	match kind:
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
		"chest", "relic":
			var light := OmniLight3D.new()
			light.light_color = DungeonTheme.c("coin")
			light.omni_range = 10.0
			light.light_energy = 2.5
			add_child(light)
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
				scale = Vector3.ONE * 1.7
				var gem := Gfx.part(Gfx.box(Vector3(0.4, 0.4, 0.4)), DungeonTheme.c("boss_trim"), Vector3.ZERO, true)
				gem.rotation = Vector3(PI / 4.0, 0, PI / 4.0)
				add_child(gem)
				var ring := TorusMesh.new()
				ring.inner_radius = 0.42
				ring.outer_radius = 0.5
				var r := Gfx.part(ring, DungeonTheme.c("coin"), Vector3.ZERO, true)
				r.rotation.x = PI / 2.0
				add_child(r)

func _process(delta: float) -> void:
	rotation.y += delta * 3.0
	if player == null or player.is_dead:
		return
	var to := (player.global_position + Vector3(0, 1.0, 0)) - global_position
	if not attracted and player.spore_buff("magnet") > 0.0:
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
	if d < magnet:
		attracted = true
	if attracted:
		global_position += to.normalized() * 16.0 * delta
	if d < 1.2:
		player.collect(kind)
		queue_free()
