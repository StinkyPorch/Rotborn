extends Node
## (Loaded by path: const ZOOM := preload("res://cam_zoom.gd"))
## The mouse wheel brings your camera nearer to your hero or farther away. Remembered between games ("view_dist").
## player.gd makes one for your own hero. (First person was taken out on 2027-01-01: it didn't suit the game.)

const NEAREST := 3.6         # metres behind the hero
const FARTHEST := 10.5
const NOTCH := 0.9           # one click of the wheel

var p: Player
var _to := 8.0

func _ready() -> void:
	p = get_parent() as Player
	_to = clampf(float(Settings.get_value("view_dist")), NEAREST, FARTHEST)
	p.cam_want = _to

func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.pressed and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED):
		return
	if p.is_dead or p.input_blocked or p.board_pad or not p.cam.current:
		return
	if event.button_index == MOUSE_BUTTON_WHEEL_UP:
		_zoom(-NOTCH)
	elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		_zoom(NOTCH)

func _zoom(by: float) -> void:
	_to = clampf(_to + by, NEAREST, FARTHEST)
	Settings.set_value("view_dist", _to)

func _process(delta: float) -> void:
	p.cam_want = lerpf(p.cam_want, _to, 1.0 - exp(-11.0 * delta))
