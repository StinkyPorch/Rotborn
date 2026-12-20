class_name DungeonTheme
extends RefCounted
## The three look-and-feel prototypes. Gameplay is the same in all of them; only
## models, colors, lighting, particles and names change.
## The look is picked on the title screen. During a run, every 20 rounds the player is
## teleported to the next look (main.gd _teleport) through the "map_offset" meta.

const DEFAULT := 1   # 1 = Fungal Caverns, the chosen look (2026-12-14)
const IDS := ["crypt", "caverns", "forge"]

static func base_index() -> int:
	return int(Engine.get_meta("dungeon_theme", DEFAULT)) % IDS.size()

static func index() -> int:
	return (base_index() + int(Engine.get_meta("map_offset", 0))) % IDS.size()

## Title screen: pick the starting look
static func cycle() -> void:
	Engine.set_meta("dungeon_theme", (base_index() + 1) % IDS.size())

static func id() -> String:
	return IDS[index()]

static func get_data() -> Dictionary:
	return DATA[id()]

# Shortcut: DungeonTheme.c("key") for a color, DungeonTheme.s("key") for text
static func c(key: String) -> Color:
	return get_data()[key]

static func s(key: String) -> String:
	return get_data()[key]

const DATA := {
	# ---------------- 1. Torchlit Crypt: grey stone, warm torches, the undead ----------------
	"crypt": {
		"title": "Torchlit Crypt",
		# world
		"bg": Color(0.015, 0.012, 0.01),
		"ambient": Color(0.55, 0.5, 0.45), "ambient_energy": 0.45,
		"fog": Color(0.07, 0.06, 0.05), "fog_density": 0.018,
		"vol_fog": Color(0.9, 0.8, 0.65),
		"key_light": Color(0.55, 0.65, 0.85), "key_energy": 0.55,
		"floor_a": Color(0.36, 0.34, 0.31), "floor_b": Color(0.26, 0.25, 0.23),
		"grout": Color(0.08, 0.07, 0.06), "floor_glow": Color(0, 0, 0), "floor_style": 0, "tile": 2.5,
		"wall": Color(0.3, 0.28, 0.26), "ceiling": Color(0.06, 0.055, 0.05),
		"light": Color(1.0, 0.62, 0.28), "light_energy": 2.2,
		"accent": Color(0.45, 1.0, 0.55),          # ghostly green
		"pool": Color(0.12, 0.35, 0.2),            # stagnant water
		"motes": Color(0.9, 0.8, 0.6, 0.5), "motes_rise": -0.25,   # dust drifting down
		# spores and wisps in the air (weather.gd, player.gd motes): ghost green, bone, torch orange
		"spores": [Color(0.45, 1.0, 0.55), Color(0.85, 0.8, 0.65), Color(1.0, 0.62, 0.28)],
		# player and shots
		"player_main": Color(0.62, 0.64, 0.68), "player_trim": Color(0.55, 0.12, 0.12),
		"player_skin": Color(0.85, 0.68, 0.55), "player_glow": Color(1.0, 0.8, 0.4),
		"shot": Color(1.0, 0.88, 0.5), "enemy_shot": Color(0.45, 1.0, 0.55), "hit": Color(1.0, 0.9, 0.6),
		# pickups
		"xp": Color(0.45, 1.0, 0.6), "coin": Color(1.0, 0.8, 0.2),
		"potion": Color(0.9, 0.1, 0.15), "rush": Color(1.0, 0.35, 0.1), "chest": Color(0.45, 0.28, 0.12),
		# enemies
		"enemy_main": Color(0.88, 0.85, 0.75), "enemy_dark": Color(0.3, 0.28, 0.24), "enemy_eye": Color(0.4, 1.0, 0.5),
		"boss_trim": Color(0.35, 0.1, 0.45),
		# text
		"shot_name": "bolt", "shots": "bolts", "Shots": "Bolts",
		"enemies": "skeletons", "hounds": "BONE HOUNDS", "bugs": "CARRION BATS", "boss": "The Bone Tyrant",
		"rush_name": "BLOODRAGE", "barrage": "Spirit barrage",
		"lose": "The dead claim another.",
	},
	# ---------------- 2. Fungal Caverns: wet rock, bioluminescent mushrooms and crystals ----------------
	"caverns": {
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
		"floor_glow_b": Color(0.8, 0.3, 1.0), "saturation": 0.92, "rock_tint": Color(0.06, 0.02, 0.1),
		"key_light": Color(0.75, 0.74, 0.68), "key_energy": 0.55,   # a stronger key light gives real shadows
		# floor style 3: river cobbles about 0.8 m across (style 1 was the old dark cave rock)
		"floor_a": Color(0.46, 0.41, 0.34), "floor_b": Color(0.31, 0.28, 0.24),
		"grout": Color(0.03, 0.045, 0.02), "floor_glow": Color(0.1, 0.9, 0.8), "floor_style": 3, "tile": 0.8,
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
	},
	# ---------------- 3. Molten Forge: black obsidian, lava cracks, embers, demons ----------------
	"forge": {
		"title": "Molten Forge",
		"bg": Color(0.03, 0.008, 0.005),
		"ambient": Color(0.75, 0.6, 0.55), "ambient_energy": 0.5,
		"fog": Color(0.06, 0.02, 0.012), "fog_density": 0.016,
		"vol_fog": Color(0.6, 0.45, 0.4),
		"key_light": Color(1.0, 0.75, 0.6), "key_energy": 0.6,
		"floor_a": Color(0.16, 0.15, 0.15), "floor_b": Color(0.1, 0.095, 0.095),
		"grout": Color(0.02, 0.015, 0.015), "floor_glow": Color(1.0, 0.35, 0.05), "floor_style": 2, "tile": 4.5,
		"wall": Color(0.13, 0.11, 0.1), "ceiling": Color(0.05, 0.02, 0.015),
		"light": Color(1.0, 0.45, 0.12), "light_energy": 2.6,
		"accent": Color(1.0, 0.4, 0.05),           # lava
		"pool": Color(1.0, 0.35, 0.05),            # lava (2026-12-20: the forge has a burning lava river instead of a pool, lava_river.gd)
		"motes": Color(1.0, 0.55, 0.15, 0.9), "motes_rise": 0.6,   # embers rising
		"spores": [Color(1.0, 0.45, 0.12), Color(1.0, 0.2, 0.06), Color(1.0, 0.75, 0.3)],   # orange, red, yellow embers
		# a blood-red aurora at night (weather.gd), [hem, top] per curtain
		"aurora": [[Color(1.0, 0.12, 0.06), Color(0.55, 0.02, 0.12)], [Color(1.0, 0.3, 0.08), Color(0.7, 0.03, 0.06)],
			[Color(0.95, 0.08, 0.15), Color(1.0, 0.4, 0.1)]],
		"player_main": Color(0.3, 0.3, 0.42), "player_trim": Color(0.85, 0.65, 0.25),
		"player_skin": Color(0.8, 0.6, 0.5), "player_glow": Color(1.0, 0.5, 0.15),
		"shot": Color(1.0, 0.55, 0.15), "enemy_shot": Color(0.6, 0.2, 1.0), "hit": Color(1.0, 0.6, 0.2),
		"xp": Color(1.0, 0.85, 0.3), "coin": Color(1.0, 0.8, 0.2),
		"potion": Color(0.2, 0.5, 1.0), "rush": Color(1.0, 0.2, 0.1), "chest": Color(0.2, 0.18, 0.18),
		"enemy_main": Color(0.55, 0.18, 0.12), "enemy_dark": Color(0.3, 0.1, 0.08), "enemy_eye": Color(1.0, 0.85, 0.2),
		"boss_trim": Color(1.0, 0.75, 0.2),
		"shot_name": "fireball", "shots": "fireballs", "Shots": "Fireballs",
		"enemies": "imps", "hounds": "CINDER HOUNDS", "bugs": "EMBER WASPS", "boss": "The Ashen Warlord",
		"rush_name": "INFERNO", "barrage": "Meteor barrage",
		"lose": "The forge burns on without you.",
	},
}
