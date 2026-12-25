extends Control
## A boss at the top of the screen (2026-12-24): its name, health in its own colour with a mark where something
## changes, and under it its stance: when the thin bar is full it goes down. Gold all over: hit it now.

const UI := preload("res://mush_ui.gd")
const MARKS := {"boss": [0.6, 0.3], "boss3": [0.7, 0.35], "king": [0.66, 0.33]}   # (enemy.gd, boss_tricks.gd)
var _name := ""
var _col := Color(1, 0.4, 0.3)
var _kind := ""
var _f := 1.0
var _ghost := 1.0
var _stance := 0.0
var _open := false
var _veiled := false
var _big := false
var _hit := 0.0
var _t := 0.0
var _who := 0
var _shown := []

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE

func follow(b, title: String) -> void:
	var id: int = b.get_instance_id()
	if id != _who:
		_who = id
		_kind = b.kind
		_big = b.is_boss()
		_col = Enemy.BOSSES[_kind]["col"] if _big else DungeonTheme.c("boss_trim")
		if _kind == "boss":
			_col = Color(0.4, 0.95, 0.5)
		elif _kind == "boss2":
			_col = Color(0.42, 0.68, 1.0)
		_ghost = 1.0
		_stance = 0.0
		_f = 1.0
	_name = title.to_upper()
	var f := clampf(b.hp / maxf(b.max_hp, 0.001), 0.0, 1.0)
	if f < _f - 0.0005:
		_hit = 1.0
	_f = f
	_stance = lerpf(_stance, b.stance, 0.15)
	_open = b.stance_open
	_veiled = b.veiled

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_t += delta
	_hit = maxf(0.0, _hit - delta * 5.0)
	_ghost = maxf(_f, move_toward(_ghost, _f, delta * 0.25))
	var now := [_name, _open, _veiled, snappedf(_f, 0.001), snappedf(_ghost, 0.001), snappedf(_stance, 0.005), size, snappedf(_hit, 0.2)]
	if _open or _veiled or now != _shown:
		_shown = now
		queue_redraw()

func _draw() -> void:
	var w := size.x
	var glow := 0.6 + 0.4 * sin(_t * 9.0)
	var edge := UI.GOLD.lerp(Color.WHITE, 0.3 * glow) if _open else _col
	if _veiled:
		edge = UI.DIM
	var px := UI.fit(_name, 24, w - 40.0)
	UI.text(self, _name, Vector2(w * 0.5 + 14, 12), px, _col.lightened(0.55), 0, 8)
	var nw := UI.wide(_name, px)
	UI.skull(self, Vector2(w * 0.5 - nw * 0.5 - 4, 12), 10.0, _col.lightened(0.45))
	var r := Rect2(8, 26, w - 16, 18)
	UI.box(self, r.grow(3), Color(edge, 0.95), 12, 2, 7 + int(9.0 * glow) * int(_open), 0.9)
	UI.bar(self, r, _f, _ghost, (_col if not _veiled else _col.lerp(Color(0.4, 0.42, 0.45), 0.7)).lerp(Color.WHITE, 0.25 * _hit), 0, Color(0, 0, 0, 0))
	for m in MARKS.get(_kind, []):
		if _big:
			var x := r.position.x + r.size.x * float(m)
			draw_colored_polygon(PackedVector2Array([Vector2(x, r.position.y + 2), Vector2(x + 5, r.get_center().y), Vector2(x, r.end.y - 2), Vector2(x - 5, r.get_center().y)]), Color(1, 1, 1, 0.85 if _f > float(m) else 0.25))
	if not _big:
		return
	var s := Rect2(w * 0.2, 50, w * 0.6, 6)
	var full := 1.0 if _open else _stance
	UI.bar(self, s, full, 0.0, UI.GOLD.lerp(Color.WHITE, 0.4 * glow) if _open else Color(1.0, 0.72, 0.25), 0, Color(1, 1, 1, 0.2))
