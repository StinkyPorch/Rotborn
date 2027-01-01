class_name CoinMarker
extends Node3D
## In-world sign for a place where coins can be spent (the altar shop).
## A glowing ring on the floor. (The floating 3D price tag is gone, 2026-12-17: it showed
## through models from far away. Standing in the ring shows an on-screen prompt instead.)
## Gold and pulsing = you can afford it now. Grey with "need N more" = not yet.
## Hidden when there is nothing to buy there.
##
## info: Callable returning [title: String, price: int, (optional) is_cheapest_of_many: bool].
## price < 0 hides the marker, price == 0 shows it as free.

const AFFORD := Color(1.0, 0.82, 0.25)
const CANT := Color(0.62, 0.6, 0.58)
const SHOW_RANGE := 45.0   # tags farther away than this are hidden to keep the view clean

var info: Callable
var player: Player
var tag_height := 3.0
var ring_radius := 1.8
var tag: Label3D
var ring: MeshInstance3D
var eye: Node3D            # watcher.gd: the torn ground round it is the ring, and glows when you can afford something
var _mat_yes: StandardMaterial3D
var _mat_no: StandardMaterial3D
var _t := 0.0
var _last := ""

func _ready() -> void:
	_mat_yes = Gfx.material(AFFORD, true)
	_mat_no = Gfx.material(CANT.darkened(0.4), false)
	var torus := TorusMesh.new()
	torus.inner_radius = ring_radius - 0.12
	torus.outer_radius = ring_radius
	torus.rings = 32
	torus.ring_segments = 6
	ring = MeshInstance3D.new()
	ring.mesh = torus
	ring.position.y = 0.06
	ring.scale = Vector3(1.0, 0.3, 1.0)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring)
	tag = Label3D.new()
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.font_size = 56
	tag.pixel_size = 0.008
	tag.outline_size = 14
	tag.outline_modulate = Color(0, 0, 0, 0.9)
	tag.shaded = false
	# Always drawn on top, so the mushroom cap, the room's roof or an enemy can't hide the price
	tag.no_depth_test = true
	tag.render_priority = 20
	tag.outline_render_priority = 19
	tag.fixed_size = false
	tag.position.y = tag_height
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(tag)

func _process(delta: float) -> void:
	_t += delta
	if player == null or not info.is_valid():
		return
	var data: Array = info.call()
	var title: String = data[0]
	var price: int = data[1]
	var from: String = "from " if data.size() > 2 and data[2] else ""   # cheapest of several items
	var far := global_position.distance_squared_to(player.global_position) > SHOW_RANGE * SHOW_RANGE
	visible = price >= 0 and not player.is_dead
	if not visible:
		if eye != null:
			eye.can_buy = false
		return
	var ok := player.coins >= price
	if eye != null:
		eye.can_buy = ok
		ring.visible = false
		return
	ring.material_override = _mat_yes if ok else _mat_no
	var pulse := 1.0 + (0.08 * sin(_t * 4.0) if ok else 0.0)
	ring.scale = Vector3(pulse, 0.3, pulse)
	tag.visible = false   # prompts are on the HUD now (main._current_prompt)
	if not tag.visible:   # hidden: skip rebuilding its text every frame
		return
	tag.position.y = tag_height + (0.12 * sin(_t * 2.0) if ok else 0.0)
	var text: String
	if price == 0:
		text = "%s\nfree" % title
	elif ok:
		text = "%s\n%s%d coins" % [title, from, price]
	else:
		text = "%s\n%s%d coins  (need %d more)" % [title, from, price, price - player.coins]
	if text != _last:   # only rebuild the text when it changes
		_last = text
		tag.text = text
	tag.modulate = AFFORD if ok else CANT
