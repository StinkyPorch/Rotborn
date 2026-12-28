extends Node3D
## A sign over something in the world (2026-12-28): the cursed shrine, a Rot Heart, the healing pool, the jobs on the
## ledges, the merchant, a friend. Put one where it should hang and fill it in; sign_layer.gd draws them all on the
## screen in the game's own style, so the letters are always sharp and never hide behind anything.
##   title, line    the name, and under it what to do (short!). `text` sets both, split at the first new line
##   col, icon      its colour, and what is on its badge: skull, heart, plus, coin, star, flag, "" (none)
##   k              how far along it is, 0 to 1 (< 0: no bar)
##   near           closer than this (metres): the whole sign. Further off: a small tag with how far it is
##   far            further than this: nothing
##   bare           no plate at all, just the name (friends)

const GROUP := "world_signs"
var title := ""
var line := ""
var col := Color.WHITE
var icon := ""
var k := -1.0
var near := 20.0
var far := 400.0
var bare := false
var text: String:
	get: return title if line == "" else title + "\n" + line
	set(v):
		var p := v.split("\n", true, 1)
		title = p[0]
		line = p[1].replace("\n", " ") if p.size() > 1 else ""

func _enter_tree() -> void:
	add_to_group(GROUP)

static func put(parent: Node3D, y: float, c: Color, badge := "") -> Node3D:
	var s := new()
	s.col = c
	s.icon = badge
	s.position.y = y
	parent.add_child(s)
	return s
