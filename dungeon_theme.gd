class_name DungeonTheme
extends RefCounted
## The map's look: colours, lighting, particles and names. One map since 2026-12-22, the Fungal
## Caverns (the Torchlit Crypt and the Molten Forge are gone). Old saves only ever kept a map's
## name as text on the score board, so those still show as they were.

static func id() -> String:
	return "caverns"

static func get_data() -> Dictionary:
	return DATA

# Shortcut: DungeonTheme.c("key") for a color, DungeonTheme.s("key") for text
static func c(key: String) -> Color:
	return get_data()[key]

static func s(key: String) -> String:
	return get_data()[key]

const DATA := {
	# wet rock, bioluminescent mushrooms and crystals
	"title": "Fungal Caverns",
	"bg": Color(0.005, 0.012, 0.02),
	# 2026-12-18: mossy river cobbles and sediment walls, a little lighter and warmer
	"ambient": Color(0.5, 0.47, 0.46), "ambient_energy": 0.4,   # was 0.38/0.42/0.55 at 0.36 (cold)
	"fog": Color(0.045, 0.05, 0.06), "fog_density": 0.02,
	"vol_fog": Color(0.88, 0.86, 0.85),                         # pale, so colored lights tint it
	# Colors for fungus, crystals and lamps (2026-12-15: "more colorful but keep the fog")
	"palette": [Color(0.3, 0.95, 0.9), Color(0.75, 0.35, 1.0), Color(1.0, 0.35, 0.7),
		Color(1.0, 0.65, 0.2), Color(0.55, 1.0, 0.3), Color(0.35, 0.55, 1.0)],
	"moss_colors": [Color(0.1, 0.35, 0.3, 0.85), Color(0.3, 0.12, 0.4, 0.8), Color(0.35, 0.2, 0.08, 0.7), Color(0.2, 0.35, 0.1, 0.75)],
	"floor_glow_b": Color(0.8, 0.3, 1.0), "saturation": 0.92,
	"key_light": Color(0.75, 0.74, 0.68), "key_energy": 0.55,   # a stronger key light gives real shadows
	# river cobbles about 0.8 m across
	"floor_a": Color(0.46, 0.41, 0.34), "floor_b": Color(0.31, 0.28, 0.24),
	"floor_glow": Color(0.1, 0.9, 0.8), "tile": 0.8,
	# walls use shaders/sediment.gdshader; this color only marks which parts get it
	"wall": Color(0.3, 0.22, 0.15), "ceiling": Color(0.04, 0.035, 0.03),
	"light": Color(0.3, 0.95, 0.9), "light_energy": 2.4,
	"accent": Color(0.75, 0.35, 1.0),          # violet crystals
	"pool": Color(0.05, 0.45, 0.5),            # glowing underground lake
	"motes": Color(0.5, 1.0, 0.85, 0.6), "motes_rise": 0.35,   # spores floating up
	"spores": [Color(0.3, 0.95, 0.9), Color(0.75, 0.35, 1.0), Color(1.0, 0.35, 0.7), Color(0.55, 1.0, 0.3)],   # teal, violet, pink, lime
	"player_main": Color(0.62, 0.46, 0.3), "player_trim": Color(0.3, 0.5, 0.38),
	"player_skin": Color(0.8, 0.62, 0.5), "player_glow": Color(1.0, 0.95, 0.7),
	"shot": Color(0.4, 1.0, 0.95), "enemy_shot": Color(0.85, 0.4, 1.0), "hit": Color(0.6, 1.0, 0.9),
	"xp": Color(0.4, 0.9, 1.0), "coin": Color(1.0, 0.8, 0.2),
	"potion": Color(1.0, 0.25, 0.4), "rush": Color(0.75, 1.0, 0.2), "chest": Color(0.35, 0.3, 0.28),
	"enemy_main": Color(0.75, 0.3, 0.55), "enemy_dark": Color(0.75, 0.7, 0.6), "enemy_eye": Color(0.5, 1.0, 0.9),
	"boss_trim": Color(0.3, 1.0, 0.85),
	"shot_name": "shard", "shots": "shards", "Shots": "Shards",
	"enemies": "shroomkin", "hounds": "CAVE CRAWLERS", "bugs": "SPORE MOTHS", "boss": "The Spore Matriarch",
	"rush_name": "SPORE FRENZY", "barrage": "Crystal storm",
	"lose": "The caverns grow over you.",
}
