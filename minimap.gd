extends Control
## Minimap (2026-12-21): a round radar in the HUD's top-right corner. It turns with the camera,
## so up is always the way you're looking. Shows:
## - you (arrow in the middle) and your teammates (dots in their hero colour)
## - enemies (red dots; elites orange; mini bosses and bosses big and purple)
## - the healing pool (a green cross, grey when it's dry)
## - the altar (gold diamond) and the travelling merchant (coin), pinned to the rim when
##   they're out of range so you can always find them
## hud.gd builds it; main is set by hud.refresh().

const RANGE := 38.0          # metres from the middle to the rim
const LANTERN := Color(0.45, 1.0, 0.72)
const R := 78.0              # radius in pixels (at HUD scale 1)
const MOSS := Color(0.56, 0.8, 0.36)
const ENEMY := Color(1.0, 0.32, 0.28)
const ELITE := Color(1.0, 0.62, 0.2)
const BOSS := Color(0.85, 0.35, 1.0)
const ALTAR := Color(1.0, 0.8, 0.3)
const MERCHANT := Color(1.0, 0.9, 0.35)

var main: Node = null
var _fwd := Vector2(0, -1)   # camera forward on the ground (x, z)

func _ready() -> void:
	custom_minimum_size = Vector2(R * 2.0 + 8.0, R * 2.0 + 8.0)
	size = custom_minimum_size
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var dial := Dial.new()   # backdrop: dark disc, faint range rings, moss rim
	dial.show_behind_parent = true
	dial.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dial)
	dial.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

## The dots and marks move 60 times a second, like what they stand for; the dial under them is drawn once
var _due := 0.0
func _process(delta: float) -> void:
	get_child(0).visible = main != null
	_due -= delta
	if _due <= 0.0 and is_visible_in_tree():
		_due = maxf(_due + 1.0 / 60.0, 0.0)
		queue_redraw()

class Dial extends Control:
	func _draw() -> void:
		var c := size * 0.5
		draw_circle(c, R + 3.0, Color(0.02, 0.04, 0.02, 0.72))
		for k in [0.33, 0.66]:
			draw_arc(c, R * k, 0, TAU, 48, Color(MOSS, 0.12), 1.0, true)
		draw_line(c + Vector2(-R, 0), c + Vector2(R, 0), Color(MOSS, 0.07), 1.0)
		draw_line(c + Vector2(0, -R), c + Vector2(0, R), Color(MOSS, 0.07), 1.0)
		draw_arc(c, R + 2.0, 0, TAU, 64, Color(MOSS, 0.75), 2.0, true)

## World point -> radar point (centre is `me`, up is the camera's forward)
func _to_map(me: Vector3, p: Vector3) -> Vector2:
	var d := Vector2(p.x - me.x, p.z - me.z)
	var right := Vector2(-_fwd.y, _fwd.x)   # (fwd rotated 90 degrees)
	var v := Vector2(d.dot(right), -d.dot(_fwd))
	return v * (R / RANGE)

func _draw() -> void:
	if main == null or not is_instance_valid(main) or main.player == null:
		return
	var c := size * 0.5
	var me_p: Player = main.hud_hero() if main.has_method("hud_hero") else main.player
	var me: Vector3 = me_p.global_position
	var cam := get_viewport().get_camera_3d()
	if cam != null:
		var f := -cam.global_basis.z
		if Vector2(f.x, f.z).length() > 0.01:
			_fwd = Vector2(f.x, f.z).normalized()
	var north := _to_map(me, me + Vector3(0, 0, -1)).normalized()
	draw_string(ThemeDB.fallback_font, c + north * (R - 8.0) + Vector2(-4, 5), "N",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(MOSS, 0.6))
	# enemies
	for e in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(e) or e.dead or e.burrowed:
			continue
		var v := _to_map(me, e.global_position)
		var big: bool = e.is_boss() or e.rank == 2 or e.kind == "lantern"
		if v.length() > R - 3.0:
			if not big:
				continue
			v = v.normalized() * (R - 3.0)   # bosses stay on the rim so you know where they are
		var col := LANTERN if e.kind == "lantern" else BOSS if big else (ELITE if e.rank == 1 else ENEMY)
		draw_circle(c + v, 5.5 if big else (3.2 if e.rank == 1 else 2.4), col)
	# landmarks (pinned to the rim when out of range)
	_mark_diamond(c + _pin(_to_map(me, main.ALTAR_POS)), 6.0, ALTAR)
	if main.merchant != null and is_instance_valid(main.merchant):
		var mp := c + _pin(_to_map(me, main.merchant.global_position))
		draw_circle(mp, 6.0, Color(0.15, 0.12, 0.02))
		draw_circle(mp, 4.6, MERCHANT)
		draw_string(ThemeDB.fallback_font, mp + Vector2(-3.5, 4.5), "$", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.25, 0.18, 0.0))
	for n in get_tree().get_nodes_in_group("proto_marks"):   # (prototypes.gd)
		_mark_diamond(c + _pin(_to_map(me, n.global_position)), 6.0, n.get_meta("map_mark"))
	var hp_pool = main.scenery.healing   # the healing pool: a cross, grey when it's dry
	var hc: Color = hp_pool.COL if hp_pool.open() else Color(0.5, 0.55, 0.52)
	var hp := c + _pin(_to_map(me, hp_pool.global_position))
	draw_circle(hp, 7.5, Color(0.02, 0.08, 0.06, 0.95))
	draw_rect(Rect2(hp - Vector2(5.5, 1.8), Vector2(11, 3.6)), hc)
	draw_rect(Rect2(hp - Vector2(1.8, 5.5), Vector2(3.6, 11)), hc)
	# teammates, then you on top
	for p in Player.all_heroes(get_tree()):
		if p == me_p or not is_instance_valid(p):
			continue
		var v := _pin(_to_map(me, p.global_position))
		var col: Color = p.hero.get("color", Color.WHITE) if not p.hero.is_empty() else Color.WHITE
		draw_circle(c + v, 5.0, Color(0, 0, 0, 0.8))
		draw_circle(c + v, 3.8, col if not p.is_dead else Color(col, 0.35))
	var mine: Color = me_p.hero.get("color", MOSS) if not me_p.hero.is_empty() else MOSS
	var arrow := PackedVector2Array([c + Vector2(0, -8), c + Vector2(6, 6), c + Vector2(0, 3), c + Vector2(-6, 6)])
	draw_colored_polygon(arrow, Color(0, 0, 0, 0.85))
	var inner := PackedVector2Array([c + Vector2(0, -6), c + Vector2(4.4, 4.4), c + Vector2(0, 2), c + Vector2(-4.4, 4.4)])
	draw_colored_polygon(inner, mine)

func _pin(v: Vector2) -> Vector2:
	return v.normalized() * (R - 4.0) if v.length() > R - 4.0 else v

func _mark_diamond(at: Vector2, s: float, col: Color) -> void:
	draw_colored_polygon(PackedVector2Array([at + Vector2(0, -s - 1.5), at + Vector2(s + 1.5, 0), at + Vector2(0, s + 1.5), at + Vector2(-s - 1.5, 0)]), Color(0, 0, 0, 0.8))
	draw_colored_polygon(PackedVector2Array([at + Vector2(0, -s), at + Vector2(s, 0), at + Vector2(0, s), at + Vector2(-s, 0)]), col)
