extends GameHud.UpgradeCard
## One of the three upgrades on the Upgrades screen: its mushroom, name, what it does, a pip per level and
## the price, or how many spores you still need. Loaded by path from menus.gd.

const UI := preload("res://mush_ui.gd")
const ICONS := {"vitality": "health", "power": "damage", "swift": "speed", "greed": "coin", "magnet": "magnet", "haste": "rate",
	"heirloom": "star", "friend": "multi", "stubborn": "health", "packed": "area", "dice": "crit", "customer": "coin"}
# each its own colour, so three cards never look like the same one
const COLS := {"vitality": Color(0.95, 0.32, 0.38), "power": Color(1.0, 0.5, 0.24), "swift": Color(0.35, 0.8, 1.0), "greed": Color(1.0, 0.78, 0.28),
	"magnet": Color(0.72, 0.5, 1.0), "haste": Color(1.0, 0.68, 0.3), "heirloom": Color(1.0, 0.82, 0.4), "friend": Color(0.5, 0.9, 0.45),
	"stubborn": Color(1.0, 0.42, 0.6), "packed": Color(0.4, 0.88, 0.72), "dice": Color(0.92, 0.45, 0.95), "customer": Color(0.42, 0.72, 1.0)}
var id := ""

func setup_meta(upgrade: String, f: Font) -> void:
	id = upgrade
	var u: Array = Meta.UPGRADES[id]
	setup({"name": u[0], "desc": u[1], "icon": ICONS.get(id, "star"), "color": COLS.get(id, UI.MOSS),
		"disabled": Meta.is_maxed(id) or Meta.spores() < Meta.cost(id)}, 1, f)
	custom_minimum_size = Vector2(280, 350)

func _draw() -> void:
	var u: Array = Meta.UPGRADES[id]
	var lv := Meta.level(id)
	var full := Meta.is_maxed(id)
	var poor := disabled and not full
	var sel := 1.0 if has_focus() else _hover
	var c := col.lerp(Color(0.36, 0.38, 0.38), 0.45) if poor else col
	UI.box(self, Rect2(Vector2.ZERO, size), Color(c, 0.55 + 0.45 * sel), 22, 2 + int(sel > 0.5), 6 + int(16.0 * sel), 0.96, UI.PANEL.lerp(c.darkened(0.75), 0.35 + 0.5 * sel))
	var mid := size.x * 0.5
	var at := Vector2(mid, 112 - 3.0 * sel)
	for i in 4:
		draw_circle(at - Vector2(0, 30), 104.0 - i * 18.0, Color(c, 0.025 + 0.035 * sel), true, -1.0, true)
	UI.shroom(self, at, Vector2(88, 78), c.lerp(c.darkened(0.4), 0.55), 0.0, 6, 0.0, 9)
	UI.glow_rim(self, at, Vector2(88, 78), c.lightened(0.25), 0.45 + 0.55 * sel)
	_icon(at - Vector2(0, 36), 25.0, Color(0, 0, 0, 0.35))
	_icon(at - Vector2(0, 38), 24.0, UI.CREAM if not poor else Color(0.76, 0.76, 0.72))
	UI.text(self, u[0], Vector2(mid, 146), UI.fit(u[0], 26, size.x - 28), Color.WHITE if not poor else Color(0.85, 0.86, 0.83), 0, 6)
	var font := ThemeDB.fallback_font
	var lines := _wrap(font, u[1], size.x - 40, 17)
	for i in lines.size():
		draw_string(font, Vector2(0, 182 + i * 22), lines[i], HORIZONTAL_ALIGNMENT_CENTER, size.x, 17, Color(0.9, 0.92, 0.88, 0.75 if poor else 1.0))
	var most := int(u[2])
	for i in most:   # one pip per level, the one you'd buy ringed
		var p := Vector2(mid + (i - (most - 1) * 0.5) * 26.0, 268)
		draw_circle(p, 8.5, Color(0, 0, 0, 0.55), true, -1.0, true)
		draw_arc(p, 8.0, 0, TAU, 24, Color(c, 0.9 if i <= lv else 0.35), 1.6, true)
		if i < lv:
			draw_circle(p, 5.8, c.lightened(0.25), true, -1.0, true)
	if full:
		UI.pill(self, Vector2(mid, 312), "MAX", 18, c)
		return
	var price := str(Meta.cost(id))
	var w := UI.wide(price, 25)
	var y := 302.0 if poor else 314.0
	UI.spore(self, Vector2(mid - w * 0.5 - 8, y), 9.0, UI.SPORE if not poor else Color(0.5, 0.62, 0.52))
	UI.text(self, price, Vector2(mid + 12, y), 25, UI.SPORE.lightened(0.3) if not poor else Color(0.7, 0.76, 0.7), 0, 5)
	if poor:
		UI.text(self, "%d more to go" % (Meta.cost(id) - Meta.spores()), Vector2(mid, 328), 14, Color(1.0, 0.62, 0.5), 0, 4)
