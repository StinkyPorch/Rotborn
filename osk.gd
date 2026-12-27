extends VBoxContainer
## A keyboard on screen for typing a name or an address with a controller (2026-12-26). menus.gd opens it when A is
## pressed on a text box; Done or B goes back. Y = space, X = delete, L stick in = capitals. Loaded by path.

signal done
const ROWS := ["1234567890", "qwertyuiop", "asdfghjkl-", "zxcvbnm.:_"]
var box: LineEdit           # what is being typed into
var _show: Label
var _keys: Array = []
var _caps := false
var first: Button

func setup(make: Callable) -> void:   # make(row, text, action) -> Button, in the menus' look
	add_theme_constant_override("separation", 6)
	_show = Label.new()
	_show.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_show.add_theme_font_size_override("font_size", 28)
	_show.custom_minimum_size = Vector2(620, 52)
	_show.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(_show)
	for r in ROWS:
		var row := _row()
		for ch in r:
			var b: Button = make.call(row, ch, func(): type(ch))
			b.custom_minimum_size = Vector2(56, 48)
			b.set_meta("ch", ch)
			_keys.append(b)
			if first == null:
				first = b
	var last := _row()
	for z: Array in [["Capitals", capitals], ["Space", func(): type(" ")], ["Delete", delete], ["Done", func(): done.emit()]]:
		var b: Button = make.call(last, z[0], z[1])
		b.custom_minimum_size = Vector2(150, 48)

func _row() -> HBoxContainer:
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 6)
	add_child(h)
	return h

func open(b: LineEdit) -> void:
	box = b
	_tell()

func type(ch: String) -> void:
	if box.max_length > 0 and box.text.length() >= box.max_length:
		Sfx.ui("no")
		return
	_put(box.text + (ch.to_upper() if _caps else ch))

func delete() -> void:
	_put(box.text.left(-1) if box.text != "" else "")

func capitals() -> void:
	_caps = not _caps
	for b in _keys:
		b.text = b.get_meta("ch").to_upper() if _caps else b.get_meta("ch")

func _put(s: String) -> void:
	box.text = s
	box.text_changed.emit(s)   # (setting it doesn't)
	_tell()

func _tell() -> void:
	_show.text = box.text + "_"

## Shortcuts while it is open
func pad(ev: InputEventJoypadButton) -> bool:
	match ev.button_index:
		JOY_BUTTON_X: delete()
		JOY_BUTTON_Y: type(" ")
		JOY_BUTTON_LEFT_STICK: capitals()
		_: return false
	Sfx.ui("press")
	return true
