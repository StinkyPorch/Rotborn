class_name SporePouch
extends Node3D
## Loot (2026-12-18, idea C "spore pouches"). Any enemy can drop one (DROP_CHANCE, bosses
## always do). It sits where it fell, glowing, with a faint light pillar so you can spot it
## across the map. Walk into it and it bursts (main.gd _check_pouches, 2026-12-20): it rolls the
## loot table below. Unopened pouches rot away after LIFETIME seconds.
##
## Loot table, like a WoW drop table: each entry's weight out of the total is its chance.
## The color is the rarity color the result pops up in (white, green, blue, purple).

const DROP_CHANCE := 0.04   # per normal enemy kill (Scavenger raises it like potions)
const LIFETIME := 45.0      # seconds before an unopened pouch rots away
const TOUCH := 1.3          # walk this close and it bursts (m; was "press E within 2.4 m")
const BUFF_TIME := 30.0     # length of the spore buffs (s)
const HEAL_FRAC := 0.4      # "Healing spores" heal this share of max health
# Gloweye spores (night vision, 2026-12-20): nights are dark, map 2's most of all. They come
# from pouches (far likelier at night) and from glowcaps, a drop only night kills leave.
# player.gd brightens your own screen while they last (Player.NIGHTSIGHT_*).
const NIGHTSIGHT_TIME := 45.0          # length of Gloweye spores (s): most of a night
const NIGHTSIGHT_NIGHT_WEIGHT := 3     # at night its pouch weight is multiplied by this
const GLOWCAP_DROP_CHANCE := 0.03      # per normal enemy killed at night (Scavenger raises it)

const TABLE := [   # [result, weight]: weights add up to 100, so each is its % chance (by day)
	["coins", 30],     # common: a spray of coins (6-14, more in later rounds)
	["heal", 22],      # uncommon: heal 40% of max health
	["might", 12],     # rare: Mighty spores, double damage for 30 s
	["magnet", 11],    # rare: Drifting spores, every drop on the map drifts to you for 30 s
	["haste", 11],     # rare: Quickening spores, +35% move speed for 30 s
	["upgrade", 8],    # epic: a free upgrade card
	["nightsight", 6], # rare: Gloweye spores, see in the dark for 45 s (x3 as likely at night)
]
const RARITY := {
	"coins": Color(0.92, 0.9, 0.86), "heal": Color(0.35, 1.0, 0.4),
	"might": Color(0.35, 0.6, 1.0), "magnet": Color(0.35, 0.6, 1.0), "haste": Color(0.35, 0.6, 1.0),
	"nightsight": Color(0.35, 0.6, 1.0),
	"upgrade": Color(0.75, 0.4, 1.0),
}
## The timed buffs (player.gd keeps the timers; the HUD shows them as chips).
## "time" (optional) overrides BUFF_TIME.
const BUFFS := {
	"might": {"name": "MIGHTY SPORES", "desc": "double damage", "color": Color(1.0, 0.45, 0.3)},
	"magnet": {"name": "DRIFTING SPORES", "desc": "every drop drifts to you", "color": Color(0.45, 0.8, 1.0)},
	"haste": {"name": "QUICKENING SPORES", "desc": "+35% speed", "color": Color(0.6, 1.0, 0.35)},
	"nightsight": {"name": "GLOWEYE SPORES", "desc": "see in the dark", "color": Color(0.7, 1.0, 0.55), "time": NIGHTSIGHT_TIME},
}
const HIDE := Color(0.42, 0.22, 0.46)   # the pouch's purple fungal hide
const CORD := Color(0.95, 0.75, 0.3)

var player: Player
var glow: Color = Color(0.4, 1.0, 0.8)
var opened := false
var _t := 0.0
var _landed := false
var _body: Node3D
var _light: OmniLight3D
# Online co-op: joined players see a copy (net_puppet) that the host opens for them
var net_id := 0
var net_puppet := false
static var _next_net_id := 0

static func roll(night := false) -> String:
	var total := 0
	for e in TABLE:
		total += _weight(e, night)
	var r := randi() % total
	for e in TABLE:
		r -= _weight(e, night)
		if r < 0:
			return e[0]
	return TABLE[0][0]

static func _weight(e: Array, night: bool) -> int:
	return int(e[1]) * (NIGHTSIGHT_NIGHT_WEIGHT if night and e[0] == "nightsight" else 1)

## How long a timed buff lasts (s)
static func buff_time(id: String) -> float:
	return float(BUFFS[id].get("time", BUFF_TIME)) if BUFFS.has(id) else BUFF_TIME

func _ready() -> void:
	add_to_group("pouches")
	if net_puppet:
		_landed = true   # (the host already dropped it to the floor)
	else:
		_next_net_id += 1
		net_id = _next_net_id
	scale = Vector3.ONE * 1.4   # read clearly next to a hero
	glow = CavernFlora.palette(DungeonTheme.get_data()) if DungeonTheme.id() == "caverns" else DungeonTheme.c("accent")
	_body = Node3D.new()
	_body.position.y = 0.34
	add_child(_body)
	var sack := Gfx.part(Gfx.shared_sphere(0.34), HIDE, Vector3.ZERO, false, 0.35, 0.7)
	sack.scale = Vector3(1.0, 0.86, 1.0)
	_body.add_child(sack)
	var neck := CylinderMesh.new()
	neck.top_radius = 0.2
	neck.bottom_radius = 0.11
	neck.height = 0.2
	neck.radial_segments = 10
	_body.add_child(Gfx.part(neck, HIDE, Vector3(0, 0.36, 0), false, 0.35, 0.7))
	var cord := TorusMesh.new()
	cord.inner_radius = 0.1
	cord.outer_radius = 0.15
	cord.rings = 12
	cord.ring_segments = 6
	_body.add_child(Gfx.part(cord, CORD, Vector3(0, 0.29, 0), true))
	for k in 7:   # glowing spore spots on the hide
		var a := k * 2.4
		var y := randf_range(-0.12, 0.2)
		var r := sqrt(maxf(0.0, 0.34 * 0.34 - y * y / 0.74)) * 0.97
		var spot := Gfx.part(Gfx.shared_sphere(0.05, 8, 4), glow, Vector3(cos(a) * r, y, sin(a) * r), true)
		spot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_body.add_child(spot)
	# a faint light pillar, so you can spot it from across the map
	var beam := CylinderMesh.new()
	beam.top_radius = 0.02
	beam.bottom_radius = 0.09
	beam.height = 4.0
	beam.radial_segments = 8
	var bm := StandardMaterial3D.new()
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	bm.albedo_color = Color(glow.r, glow.g, glow.b, 0.35)
	bm.cull_mode = BaseMaterial3D.CULL_DISABLED
	var b := MeshInstance3D.new()
	b.mesh = beam
	b.material_override = bm
	b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	b.position.y = 2.3
	add_child(b)
	# spores puffing out of the neck
	var p := CPUParticles3D.new()
	p.amount = 10
	p.lifetime = 1.6
	p.position.y = 0.75
	p.direction = Vector3.UP
	p.spread = 35.0
	p.gravity = Vector3(0, 0.4, 0)
	p.initial_velocity_min = 0.2
	p.initial_velocity_max = 0.5
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.0
	var pm := SphereMesh.new()
	pm.radius = 0.035
	pm.height = 0.07
	pm.radial_segments = 6
	pm.rings = 3
	var pmat := StandardMaterial3D.new()
	pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pmat.albedo_color = glow * 1.5
	pm.material = pmat
	p.mesh = pm
	add_child(p)
	_light = OmniLight3D.new()
	_light.light_color = glow
	_light.light_energy = 1.2
	_light.omni_range = 4.0
	_light.position.y = 0.6
	add_child(_light)

func _physics_process(_delta: float) -> void:
	if _landed:
		return
	_landed = true   # once: drop onto whatever is below (moths die in mid air)
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 1.0, 0), global_position + Vector3(0, -40.0, 0), 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		global_position = hit["position"]

func _process(delta: float) -> void:
	_t += delta
	if opened:
		return
	if _t > LIFETIME and not net_puppet:
		Fx.burst(get_parent(), global_position + Vector3(0, 0.4, 0), HIDE, 8, 2.0, 0.08)
		queue_free()
		return
	# breathe and bob; blink in the last 8 seconds
	var s := 1.0 + 0.06 * sin(_t * 3.0)
	_body.scale = Vector3(s, 2.0 - s, s)
	_body.position.y = 0.34 + 0.05 * sin(_t * 1.7)
	_body.rotation.y += delta * 0.6
	if _t > LIFETIME - 8.0:
		visible = fmod(_t, 0.4) < 0.28
	_light.light_energy = 1.0 + 0.3 * sin(_t * 3.0)

func touched_by(pos: Vector3) -> bool:
	if opened:
		return false
	var d := global_position - pos
	return absf(d.y) < 2.0 and Vector2(d.x, d.z).length() < TOUCH * scale.x

## Bursts the pouch (main.gd applies the result). Returns the rolled result.
func burst() -> String:
	opened = true
	remove_from_group("pouches")
	var res := roll(get_parent() != null and get_parent().get("is_night") == true)
	var at := global_position + Vector3(0, 0.5, 0)
	Fx.burst(get_parent(), at, glow, 30, 6.0, 0.1)
	Fx.burst(get_parent(), at, HIDE, 10, 3.5, 0.12)
	Fx.shockwave(get_parent(), global_position + Vector3(0, 0.08, 0), 2.5, glow)
	Sfx.play("gift", 0.0, 1.15)
	var tw := create_tween()
	tw.tween_property(_body, "scale", Vector3(1.5, 0.5, 1.5), 0.08)
	tw.tween_callback(queue_free)
	return res
