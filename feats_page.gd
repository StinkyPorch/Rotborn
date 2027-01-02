extends Control
## The Feats page off the title screen: every feat with how far along you are, and the cards they open. Drawn in one
## go, like the other mushroom screens. Loaded by path from menus.gd.

const UI := preload("res://mush_ui.gd")
const FEATS := preload("res://feats.gd")
const CARDS := preload("res://spare_cards.gd")
const ICON := preload("res://combo_look.gd")
const COLS := 4
const W := 282.0
const H := 47.0
const GAP := 8.0
const TOP := 128.0

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(COLS * (W + GAP) - GAP, TOP + ceili(FEATS.LIST.size() / float(COLS)) * (H + GAP) - GAP)

func _draw() -> void:
	var n := FEATS.done_count()
	# the cards they open
	UI.text(self, "%d of %d done" % [n, FEATS.LIST.size()], Vector2(0, 12), 19, UI.GOLD, -1, 5)
	UI.text(self, "Every few feats add a new card to your level-ups, in co-op too", Vector2(size.x, 12), 15, UI.SOFT, 1, 4)
	var k := 0
	var cw := (size.x - GAP * (CARDS.CARDS.size() - 1)) / CARDS.CARDS.size()
	for id in CARDS.CARDS:
		var c: Array = CARDS.CARDS[id]
		var open: bool = n >= int(c[1])
		var r := Rect2(k * (cw + GAP), 32, cw, 80)
		var col: Color = UI.GLOW if open else Color(0.4, 0.44, 0.42)
		UI.box(self, r, Color(col, 0.75 if open else 0.4), 14, 2 if open else 1, 5 if open else 0, 0.92)
		ICON.icon(self, c[2], r.position + Vector2(22, 22), 10.0, col.lightened(0.3) if open else col, 0.45)
		UI.text(self, c[0], r.position + Vector2(40, 22), UI.fit(c[0], 16, cw - 48.0), UI.CREAM if open else UI.SOFT, -1, 4)
		if open:
			var lines: PackedStringArray = str(c[3]).split("\n")
			for i in lines.size():
				UI.text(self, lines[i], r.position + Vector2(cw * 0.5, 46 + i * 17), UI.fit(lines[i], 12, cw - 14.0), UI.SOFT, 0, 3)
		else:
			UI.bar(self, Rect2(r.position + Vector2(14, 50), Vector2(cw - 28, 16)), n / float(c[1]), 0.0, UI.GOLD.darkened(0.35))
			UI.text(self, "%d / %d feats" % [n, c[1]], r.position + Vector2(cw * 0.5, 58), 12, UI.CREAM, 0, 4)
		k += 1
	# the feats
	k = 0
	for id in FEATS.LIST:
		var f: Array = FEATS.LIST[id]
		var done := FEATS.is_done(id)
		var r := Rect2((k % COLS) * (W + GAP), TOP + (k / COLS) * (H + GAP), W, H)
		UI.box(self, r, Color(UI.GOLD, 0.8) if done else Color(UI.MOSS, 0.35), 12, 2 if done else 1, 4 if done else 0, 0.92,
			UI.PANEL.lerp(UI.GOLD.darkened(0.75), 0.5) if done else UI.PANEL)
		UI.text(self, f[0], r.position + Vector2(12, 14), UI.fit(f[0], 15, W - (76.0 if done or int(f[3]) < 2 else 130.0)), UI.GOLD.lightened(0.3) if done else UI.CREAM, -1, 4)
		UI.text(self, f[1], r.position + Vector2(12, 31), UI.fit(f[1], 12, W - 24.0), UI.SOFT, -1, 3)
		if done:
			UI.text(self, "DONE", Vector2(r.end.x - 12, r.position.y + 14), 12, UI.GOLD, 1, 3)
		else:
			UI.spore(self, Vector2(r.end.x - 16, r.position.y + 14), 5.0)
			UI.text(self, str(f[4]), Vector2(r.end.x - 26, r.position.y + 14), 13, UI.SPORE.lightened(0.25), 1, 3)
			if int(f[3]) > 1:
				var have := mini(FEATS.have(f[2]), int(f[3]))
				var bar := Rect2(r.position + Vector2(12, 40), Vector2(W - 24, 3))
				draw_rect(bar, Color(0, 0, 0, 0.6))
				draw_rect(Rect2(bar.position, Vector2(bar.size.x * FEATS.part(id), 3)), UI.SPORE.darkened(0.1))
				UI.text(self, "%d / %d" % [have, f[3]], Vector2(r.end.x - 62, r.position.y + 14), 11, UI.DIM, 1, 2)
		k += 1
