extends Node
## Short hints for a first run (2026-12-26): one line low on the screen at a time, gone as soon as you have done it.
## Moving, jumping, the hero's moves and ability, that the weapon fires by itself, and where coins are spent.
## Each one shows once ever (settings "tips_seen"); Settings > Comfort turns them off or brings them back.
## Only on your own screen; main.gd adds it, hud.gd's spectate box has the same place (never both).

const GIVE_UP := 16.0    # seconds until an ignored one counts as read
const GAP := 0.8         # between two
const UI := preload("res://mush_ui.gd")
## What each move is for, in a few words (heroes.gd has the numbers; 2026-12-30: the name alone said nothing)
const MOVES := {"Combat roll": "Nothing hits you while you roll", "Grapple hook": "Flies you to where you look, up rocks too",
	"Quickstep": "Nothing hits you on the way", "Wall kick": "A long leap that throws knives",
	"Charge": "Ram through a crowd", "Battle leap": "Slam down for a double hit",
	"Mist step": "Drift away, nothing hits you", "Spore glide": "Fly and rain spores",
	"Shield rush": "Shove enemies and take half damage", "Braced hop": "Lands with a blow that slows them",
	"Star blink": "Teleport out and slow them", "Star float": "Hover and cast faster",
	"Shadow step": "Appear behind an enemy and cut", "Scythe vault": "Flip over them, cutting",
	"Volley": "Arrows in a ring around you", "Shadow dash": "Nothing hits you on the way", "Whirlwind": "Spin and hit all around you",
	"Bloom": "Hurts them, heals you", "Shield wall": "Nothing hurts you for a moment", "Starfall": "Stars crash on the biggest crowd",
	"Death mark": "Double damage for 6 seconds"}
var main: Node
var _todo: Array = []
var _now := ""
var _t := 0.0
var _wait := 1.5
var _from := Vector3.ZERO
var _box: Control
var _text := ""
var _cap := ""

func _ready() -> void:
	main = get_parent()
	process_mode = Node.PROCESS_MODE_ALWAYS   # (it steps aside for menus, which pause the game)
	if DisplayServer.get_name() == "headless" or not Settings.get_value("tips"):
		set_process(false)
		return
	var seen: Array = Settings.get_value("tips_seen")
	if seen.is_empty() and not HighScores.best().is_empty():   # (played before these existed)
		set_process(false)
		return
	_todo = ["move", "jump", "fire", "slide", "move2", "ability", "view", "shop"].filter(func(t): return not t in seen)
	if _todo.is_empty():
		set_process(false)
		return
	_box = Control.new()
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.modulate.a = 0.0
	main.hud.root.add_child(_box)
	main.hud.root.move_child(_box, main.hud.menu.get_index())   # (under the cards)
	_box.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_box.offset_left = 0.0
	_box.offset_right = 0.0
	_box.offset_top = -176.0
	_box.offset_bottom = -138.0
	_box.draw.connect(_draw_it)

func _process(delta: float) -> void:
	var p = main.player
	if main.menus == null or main.menus.on_title or p == null or main.game_over:
		return
	var calm: bool = not get_tree().paused and not p.is_dead and not main.quick_pick and not main.menu.visible and main.hud.visible \
		and not main.entrance.active and not (main.round_active and (main.round_ev.busy() or main.warn._up(main.warn._signs) and not main.warn._signs.mods.is_empty()))   # (rot, rocks or a countdown: that is what to read)
	if _now == "":
		_wait -= delta
		if _wait > 0.0 or not calm:
			return
		for t in _todo:
			if _fits(t, p):
				_now = t
				_t = 0.0
				_from = p.global_position
				_say()
				return
		return
	var a := move_toward(_box.modulate.a, 1.0 if calm else 0.0, delta * 5.0)
	if a != _box.modulate.a:
		_box.modulate.a = a
	if not calm:
		if main.quick_pick and _now == "shop":   # (the altar is open: that was it)
			_finish()
		return
	_t += delta
	if _cap != _key(_now):   # (keyboard to controller, or a key changed)
		_say()
	if not _fits(_now, p) and _now in ["slide", "move2", "ability", "view", "fire"] and not main.round_active:   # (the round ended first: make way for the altar, and come back in the next)
		_put_off()
		return
	if _t > GIVE_UP or (_t > 0.7 and _did(_now, p)):
		_finish()

func _fits(t: String, p) -> bool:
	match t:
		"fire": return main.round_active and main.round_num >= 1 and not get_tree().get_nodes_in_group("enemies").is_empty()
		"ability": return main.round_active and p.ability_cd <= 0.0
		"slide", "move2": return main.round_active
		"view": return main.round_active and not p.eyes_in
		"shop": return not main.round_active and main.round_num >= 1 and p.coins >= main.heal_cost() and main.intermission > 6.0
	return true

func _did(t: String, p) -> bool:
	match t:
		"move": return _from.distance_to(p.global_position) > 4.0
		"jump": return p.velocity.y > 3.0
		"fire": return _t > 5.0
		"slide": return p.moves.cd[0] > 0.0
		"move2": return p.moves.cd[1] > 0.0
		"ability": return p.ability_cd > 0.0
		"view": return p.eyes_in or _t > 7.0
	return main.round_active

func _key(t: String) -> String:
	match t:
		"move":
			return "L stick" if Settings.BINDS.pad else "%s %s %s %s" % ["fwd", "left", "back", "right"].map(Settings.BINDS.label)
		"fire": return ""
		"shop": return ""
	return Settings.BINDS.label(t)

func _say() -> void:
	var p = main.player
	_cap = _key(_now)
	_text = {"move": "Move", "jump": "Jump. Again in the air to jump twice", "fire": "Your weapon fires by itself. Keep moving",
		"slide": _move(p.moves.info(0)), "move2": _move(p.moves.info(1)), "ability": _move(p.ability_info()),
		"view": "See through your hero's eyes" + ("" if Settings.BINDS.pad else ". The wheel zooms"),
		"shop": "Spend coins at the tower in the middle"}[_now]
	_box.queue_redraw()

func _move(o: Dictionary) -> String:
	var n: String = o.get("name", "")
	return "%s. %s" % [n, MOVES[n]] if MOVES.has(n) else n

func _draw_it() -> void:
	var cap := _cap.to_upper()
	var kw := UI.wide(cap, 16) + 18.0 if cap != "" else 0.0
	var gap := 10.0 if cap != "" else 0.0
	var w := kw + gap + UI.wide(_text, 18) + 36.0
	UI.box(_box, Rect2(-w * 0.5, 0, w, 38), Color(UI.MOSS, 0.7), 16, 2, 6, 0.88)
	if cap != "":
		UI.key(_box, Vector2(-w * 0.5 + 18.0 + kw * 0.5, 19), cap, 16, UI.GOLD)
	UI.text(_box, _text, Vector2(-w * 0.5 + 18.0 + kw + gap, 19), 18, UI.CREAM, -1, 4)

## Not done yet: it asks again next round
func _put_off() -> void:
	_now = ""
	_wait = GAP
	_box.create_tween().tween_property(_box, "modulate:a", 0.0, 0.25)

func _finish() -> void:
	_todo.erase(_now)
	var seen: Array = (Settings.get_value("tips_seen") as Array).duplicate()
	seen.append(_now)
	Settings.set_value("tips_seen", seen)
	_now = ""
	_wait = GAP
	_box.create_tween().tween_property(_box, "modulate:a", 0.0, 0.25)
	if _todo.is_empty():
		set_process(false)
