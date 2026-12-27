extends RefCounted
## The Credits screen's words (2026-12-26). Only what the notes next to the files say: models/*/LICENSE*.txt,
## music/CREDITS.txt, fonts/TitanOne-OFL.txt. Add a line here when something from someone else comes in.
## menus.gd shows it; loaded by path.

const HEAD := "[font_size=22][color=#b8e39a]%s[/color][/font_size]\n"
const ROWS := [
	["Game", ["[b]Rotborn[/b] by StinkyPorch.", "Copyright (c) 2026 StinkyPorch."]],
	["Music", ["\"Boss Battle Music\" by Juhani Junkala", "\"Determined Pursuit\" by Emma_MA", "\"Dark Forest Theme\" by cynicmusic",
		"\"Fantasy Battlegrounds\" by Doge", "\"Cathedral in the Forest\", \"Evil Approach\", \"Fantasy Choir\", \"Sinister Boss Appears\"",
		"[color=#9aa]All from OpenGameArt.org, CC0 1.0.[/color]"]],
	["Models", ["[b]Quaternius[/b] (quaternius.com): heroes, outfits, hair, weapons, animations, several enemies, plants and rocks. CC0 1.0.",
		"[b]Kay Lousberg[/b] (kaylousberg.com): KayKit Adventurers. CC0 1.0.",
		"Fungal miner and fungal giant models made with Meshy (meshy.ai), CC BY 4.0. Remade in Blender for this game.",
		"[color=#9aa]Everything else was made for Rotborn, with some of the above changed to fit.[/color]"]],
	["Sound effects", ["Mixed for Rotborn from recordings by rubberduck, StarNinjas, Independent NU and others.",
		"[color=#9aa]All from OpenGameArt.org, CC0 1.0.[/color]"]],
	["Lettering", ["[b]Titan One[/b] by Rodrigo Fuenzalida, SIL Open Font License 1.1."]],
	["Engine", ["Made with [b]Godot Engine[/b] (godotengine.org), MIT license."]],
	["Licenses in full", ["CC0 1.0: creativecommons.org/publicdomain/zero/1.0", "CC BY 4.0: creativecommons.org/licenses/by/4.0",
		"Godot, the parts it is built from and Titan One: press Licenses below."]],
]

static func text() -> String:
	var out := ""
	for r in ROWS:
		out += HEAD % r[0] + "\n".join(r[1]) + "\n\n"
	return out.strip_edges()

## Godot's own licence, those of everything inside it, and the font's
static func licenses() -> String:
	var out := "GODOT ENGINE\n\n" + Engine.get_license_text() + "\n\n"
	out += "TITAN ONE\n\n" + FileAccess.get_file_as_string("res://fonts/TitanOne-OFL.txt") + "\n\n"
	out += "PARTS OF GODOT ENGINE\n\n"
	for c in Engine.get_copyright_info():
		out += str(c["name"]) + "\n"
		for p in c["parts"]:
			for who in p["copyright"]:
				out += "    (c) " + str(who) + "\n"
			out += "    License: " + str(p["license"]) + "\n"
		out += "\n"
	var all := Engine.get_license_info()
	for id in all:
		out += "\n" + str(id).to_upper() + "\n\n" + str(all[id]) + "\n"
	return out
