extends GameHud.UpgradeCard
## One between-run upgrade on the Upgrades screen: icon, name, what it does, a pip per level
## and the price. Loaded by path from menus.gd.

const MOSS := Color(0.56, 0.8, 0.36)
const ICONS := {"vitality": "health", "power": "damage", "swift": "speed", "greed": "coin", "magnet": "magnet", "haste": "rate",
	"heirloom": "star", "friend": "multi", "stubborn": "health", "packed": "area", "dice": "crit", "customer": "coin"}
var id := ""

func setup_meta(upgrade: String, f: Font) -> void:
	id = upgrade
	var u: Array = Meta.UPGRADES[id]
	setup({"name": u[0], "desc": u[1], "icon": ICONS.get(id, "star"), "color": MOSS,
		"disabled": Meta.is_maxed(id) or Meta.spores() < Meta.cost(id)}, 1, f)
	custom_minimum_size = Vector2(222, 172)

func _draw() -> void:
	var u: Array = Meta.UPGRADES[id]
	var lv := Meta.level(id)
	var full := Meta.is_maxed(id)
	var on := 0.55 if disabled and not full else 1.0
	var sel := 1.0 if has_focus() else _hover
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.05, 0.08, 0.04).lerp(Color(0.12, 0.2, 0.08), sel)
	bg.border_color = Color(MOSS, 0.4 + 0.6 * sel)
	bg.set_border_width_all(2)
	bg.set_corner_radius_all(14)
	draw_style_box(bg, Rect2(Vector2.ZERO, size))
	var mid := size.x * 0.5
	draw_circle(Vector2(mid, 38), 27.0, Color(MOSS.darkened(0.6), 0.9))
	_icon(Vector2(mid, 38), 17.0, Color(MOSS.lightened(0.3), on))
	var font := ThemeDB.fallback_font
	draw_string(bold_font, Vector2(0, 88), u[0], HORIZONTAL_ALIGNMENT_CENTER, size.x, 21, Color(1, 1, 1, on))
	var two: bool = font.get_string_size(u[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x > size.x - 20
	draw_multiline_string(font, Vector2(10, 105 if two else 112), u[1], HORIZONTAL_ALIGNMENT_CENTER, size.x - 20, 14, 2, Color(0.85, 0.9, 0.8, on))
	var most := int(u[2])
	for i in most:   # one pip per level
		var at := Vector2(mid + (i - (most - 1) * 0.5) * 18.0, 137)
		draw_circle(at, 6.0, MOSS.darkened(0.65))
		if i < lv:
			draw_circle(at, 4.8, MOSS.lightened(0.25))
	var price := "MAX" if full else "%d spores" % Meta.cost(id)
	draw_string(bold_font, Vector2(0, 163), price, HORIZONTAL_ALIGNMENT_CENTER, size.x, 17, MOSS.lightened(0.3) if full else Color(1.0, 0.82, 0.3, on))
