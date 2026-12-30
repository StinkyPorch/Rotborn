extends RefCounted
## Which key or button does what (2026-12-26): the standard layout, the player's own changes (Settings > Controls,
## saved in settings.cfg as "binds"), and what to call each button on screen. Every prompt asks label() here, so it
## names the right key after a change, on another keyboard layout, and on an Xbox, PlayStation, Nintendo or
## Steam Deck controller. `pad` says what was used last; menus.gd keeps it up to date, also while the game is paused.
## Loaded by path (a new class_name needs the editor to register it).

## Keys (the place on the keyboard, so WASD is ZQSD on a French one)
const KEYS := {
	"fwd": [KEY_W], "back": [KEY_S], "left": [KEY_A], "right": [KEY_D],
	"look_left": [KEY_LEFT], "look_right": [KEY_RIGHT], "look_up": [KEY_UP], "look_down": [KEY_DOWN],
	"jump": [KEY_SPACE], "slide": [KEY_SHIFT], "move2": [KEY_CTRL, KEY_C], "ability": [KEY_Q], "interact": [KEY_E],
	"start_now": [KEY_R, KEY_ENTER, KEY_KP_ENTER], "board": [KEY_TAB], "music": [KEY_M], "view": [KEY_V],
	"strip_next": [], "strip_take": [], "restart": [KEY_R], "pause": [KEY_ESCAPE],
}
## Controller: a button, or a stick or trigger as (axis, direction)
const PADS := {
	"fwd": [Vector2i(JOY_AXIS_LEFT_Y, -1), JOY_BUTTON_DPAD_UP], "back": [Vector2i(JOY_AXIS_LEFT_Y, 1), JOY_BUTTON_DPAD_DOWN],
	"left": [Vector2i(JOY_AXIS_LEFT_X, -1), JOY_BUTTON_DPAD_LEFT], "right": [Vector2i(JOY_AXIS_LEFT_X, 1), JOY_BUTTON_DPAD_RIGHT],
	"look_left": [Vector2i(JOY_AXIS_RIGHT_X, -1)], "look_right": [Vector2i(JOY_AXIS_RIGHT_X, 1)],
	"look_up": [Vector2i(JOY_AXIS_RIGHT_Y, -1)], "look_down": [Vector2i(JOY_AXIS_RIGHT_Y, 1)],
	"jump": [JOY_BUTTON_A], "slide": [JOY_BUTTON_B], "move2": [JOY_BUTTON_RIGHT_SHOULDER], "interact": [JOY_BUTTON_X],
	"ability": [JOY_BUTTON_Y, Vector2i(JOY_AXIS_TRIGGER_RIGHT, 1)],
	"start_now": [JOY_BUTTON_RIGHT_STICK],   # hold it in
	"view": [JOY_BUTTON_LEFT_STICK],
	"board": [JOY_BUTTON_BACK],              # (hold; Back only restarts once the run is over)
	"strip_next": [JOY_BUTTON_LEFT_SHOULDER], "strip_take": [Vector2i(JOY_AXIS_TRIGGER_LEFT, 1)],
	"restart": [JOY_BUTTON_BACK], "pause": [JOY_BUTTON_START],
}
## What Settings > Controls lists: [heading, [action, what it says, key can change, button can change]]
const LIST := [
	["Moving", [
		["fwd", "Forward", true, false], ["back", "Back", true, false], ["left", "Left", true, false], ["right", "Right", true, false],
		["jump", "Jump (twice)", true, true], ["slide", "Hero move 1", true, true], ["move2", "Hero move 2", true, true]]],
	["Fighting", [
		["ability", "Hero ability", true, true], ["interact", "Use, trade, revive", true, true],
		["start_now", "Ready: next round", true, true], ["board", "Team and upgrades", true, true],
		["strip_next", "Altar and co-op picks: next", false, true], ["strip_take", "Altar and co-op picks: take", false, true]]],
	["Other", [
		["pause", "Pause", false, false], ["music", "Music on / off", true, false], ["view", "First person on / off", true, true]]],
]
## Never given away: they do one thing everywhere
const FIXED_KEYS := [KEY_ESCAPE, KEY_F11, KEY_F1, KEY_QUOTELEFT, KEY_1, KEY_2, KEY_3, KEY_4, KEY_KP_1, KEY_KP_2, KEY_KP_3, KEY_KP_4, KEY_META]
const FIXED_BUTTONS := [JOY_BUTTON_START, JOY_BUTTON_GUIDE, JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT]

static var pad := false        # last used: a controller?
static var family := "xbox"    # whose button names: xbox, ps, nin, deck
static var _done := false
static var _labels := {}       # [action, pad] -> text, made once

# ---------------- Setting up ----------------
static func setup() -> void:
	if _done:   # (once: actions outlive the scene)
		return
	_done = true
	for a in KEYS:
		if not InputMap.has_action(a):
			InputMap.add_action(a, 0.25)   # 0.25 = stick deadzone
	_menu_buttons()
	apply()

## The saved changes: action -> {"k": [keys], "p": [buttons]}. A mouse button is its number below zero
static func _mine() -> Dictionary:
	return Settings.get_value("binds")

static func keys_of(a: String) -> Array:
	return (_mine().get(a, {}) as Dictionary).get("k", KEYS[a])

static func pads_of(a: String) -> Array:
	return (_mine().get(a, {}) as Dictionary).get("p", PADS.get(a, []))

static func apply() -> void:
	_labels.clear()
	if not _done:
		return
	for a in KEYS:
		InputMap.action_erase_events(a)
		for k in keys_of(a):
			if k < 0:
				var mb := InputEventMouseButton.new()
				mb.button_index = -k
				InputMap.action_add_event(a, mb)
			else:
				var ev := InputEventKey.new()
				ev.physical_keycode = k
				InputMap.action_add_event(a, ev)
		for j in pads_of(a):
			InputMap.action_add_event(a, _pad_event(j))

static func _pad_event(j) -> InputEvent:
	var jev: InputEvent
	if j is Vector2i:
		jev = InputEventJoypadMotion.new()
		jev.axis = j.x
		jev.axis_value = float(j.y)
	else:
		jev = InputEventJoypadButton.new()
		jev.button_index = j
	jev.device = -1   # any controller
	return jev

## Makes sure the menu actions answer to a controller (B = back, A = press)
static func _menu_buttons() -> void:
	for pair in [["ui_cancel", JOY_BUTTON_B], ["ui_accept", JOY_BUTTON_A],
			["ui_up", JOY_BUTTON_DPAD_UP], ["ui_down", JOY_BUTTON_DPAD_DOWN],
			["ui_left", JOY_BUTTON_DPAD_LEFT], ["ui_right", JOY_BUTTON_DPAD_RIGHT],
			["ui_up", Vector2i(JOY_AXIS_LEFT_Y, -1)], ["ui_down", Vector2i(JOY_AXIS_LEFT_Y, 1)],
			["ui_left", Vector2i(JOY_AXIS_LEFT_X, -1)], ["ui_right", Vector2i(JOY_AXIS_LEFT_X, 1)]]:
		var ev := _pad_event(pair[1])
		if not InputMap.action_get_events(pair[0]).any(func(e): return e.is_match(ev)):
			InputMap.action_add_event(pair[0], ev)

# ---------------- Changing one ----------------
## What an event would be saved as: null = can't be used
static func code_of(ev: InputEvent, for_pad: bool) -> Variant:
	if for_pad:
		if ev is InputEventJoypadButton and ev.pressed and not ev.button_index in FIXED_BUTTONS:
			return int(ev.button_index)
		if ev is InputEventJoypadMotion and ev.axis_value > 0.6 and ev.axis in [JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT]:
			return Vector2i(ev.axis, 1)
	elif ev is InputEventKey and ev.pressed and not ev.echo and not ev.physical_keycode in FIXED_KEYS and ev.physical_keycode != KEY_NONE:
		return int(ev.physical_keycode)
	elif ev is InputEventMouseButton and ev.pressed and not ev.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_LEFT, MOUSE_BUTTON_WHEEL_RIGHT]:
		return -int(ev.button_index)
	return null

## Gives `a` this key or button. Whoever had it gets a's old one, so nothing is ever left without. Returns that other action ("" = none)
static func change(a: String, code, for_pad: bool) -> String:
	var slot := "p" if for_pad else "k"
	var get_now := pads_of if for_pad else keys_of
	var mine: Dictionary = _mine().duplicate(true)
	var old: Array = get_now.call(a)
	var other := ""
	if not code in old:
		for g in LIST:
			for row in g[1]:
				var b: String = row[0]
				if b == a or not code in get_now.call(b):
					continue
				other = b
				var left: Array = get_now.call(b).filter(func(x): return x != code)
				if left.is_empty() and not old.is_empty():
					left = [old[0]]
				mine[b] = mine.get(b, {})
				mine[b][slot] = left
	mine[a] = mine.get(a, {})
	mine[a][slot] = [code]
	Settings.set_value("binds", mine)
	return other

# ---------------- Names ----------------
## What to press for an action, on whatever was used last
static func label(a: String) -> String:
	var by: Dictionary = _labels.get_or_add(pad, {})
	if not by.has(a):
		var l := names(a, pad)
		by[a] = l[0] if not l.is_empty() else "-"
	return by[a]

static func names(a: String, for_pad: bool) -> Array:
	return (pads_of(a) if for_pad else keys_of(a)).map(pad_name if for_pad else key_name)

static func key_name(k: int) -> String:
	match k:
		-1: return "Left click"
		-2: return "Right click"
		-3: return "Middle click"
		KEY_CTRL: return "Ctrl"
		KEY_ESCAPE: return "Esc"
		KEY_KP_ENTER: return "Num Enter"
		KEY_LEFT: return "Left"
	if k < 0:
		return "Mouse %d" % -k
	var here := k
	if DisplayServer.get_name() != "headless":
		here = DisplayServer.keyboard_get_keycode_from_physical(k)
	return OS.get_keycode_string(here if here != KEY_NONE else k)

const NAMES := {
	"xbox": ["A", "B", "X", "Y", "View", "Guide", "Menu", "L stick", "R stick", "LB", "RB", "LT", "RT"],
	"ps": ["Cross", "Circle", "Square", "Triangle", "Share", "PS", "Options", "L3", "R3", "L1", "R1", "L2", "R2"],
	"nin": ["B", "A", "Y", "X", "-", "Home", "+", "L stick", "R stick", "L", "R", "ZL", "ZR"],
	"deck": ["A", "B", "X", "Y", "View", "Steam", "Menu", "L stick", "R stick", "L1", "R1", "L2", "R2"],
}
static func pad_name(j) -> String:
	var n: Array = NAMES[family]
	if j is Vector2i:
		match j.x:
			JOY_AXIS_TRIGGER_LEFT: return n[11]
			JOY_AXIS_TRIGGER_RIGHT: return n[12]
			JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y: return "L stick"
			_: return "R stick"
	if j >= 0 and j <= 10:
		return n[j]
	if j in [JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT]:
		return "D-pad"
	return "Button %d" % j

static func on_deck() -> bool:
	return OS.get_environment("SteamDeck") == "1"

## Call with every input event: true when keyboard and mouse gave way to a controller or back
static func see(ev: InputEvent) -> bool:
	var now := pad
	if ev is InputEventJoypadButton or (ev is InputEventJoypadMotion and absf(ev.axis_value) > 0.4):
		now = true
		_who(ev.device)
	elif ev is InputEventKey or ev is InputEventMouseButton:
		now = false
	elif ev is InputEventMouseMotion and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and ev.relative.length() > 3.0:   # (a nudged table doesn't count)
		now = false
	if now == pad:
		return false
	pad = now
	return true

static var _seen := -99
static func _who(device: int) -> void:
	if device == _seen:
		return
	_seen = device
	var n := Input.get_joy_name(device).to_lower()
	family = "xbox"
	if on_deck() or n.contains("steam deck"):
		family = "deck"
	elif n.contains("dualsense") or n.contains("dualshock") or n.contains("playstation") or n.contains("sony") or n.contains("ps4") or n.contains("ps5") or n.contains("ps3"):
		family = "ps"
	elif n.contains("nintendo") or n.contains("switch") or n.contains("joy-con"):
		family = "nin"
	_labels.clear()

## A fresh press of an action in _input / _unhandled_input. (A trigger sends an event for every hair it moves, so
## is_action_pressed says yes many times over; this says it once, to everyone who asks about the same event.)
static var _down := {}
static var _last := {}   # action -> [event id, answer]
static func hit(ev: InputEvent, a: String) -> bool:
	if not ev is InputEventJoypadMotion:
		return ev.is_action_pressed(a)
	if not ev.is_action(a):
		return false
	var was: Array = _last.get(a, [0, false])
	if was[0] == ev.get_instance_id():
		return was[1]
	var now := absf(ev.axis_value) > 0.6
	var yes: bool = now and not _down.get(a, false)
	_down[a] = now
	_last[a] = [ev.get_instance_id(), yes]
	return yes
