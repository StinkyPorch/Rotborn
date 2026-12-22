class_name Heroes
extends RefCounted
## The hero roster, how each one is unlocked, and the saved choice.
## Each hero has its own weapon (fires automatically), a passive, and an ability on Q.
## Numbers are first guesses for a playtest. Saved in user://heroes.cfg.
##
## Unlocks are paid from the Coin purse (coins you still carry when a run ends are banked)
## or earned by a task (lifetime kills, best round, bosses beaten).

const PATH := "user://heroes.cfg"

## weapon: bow, knives, cleave, orbs, slam, spin, stars   (player.gd runs them)
## look: default model option (hero_model.gd LOOKS)
const ROSTER := {
	"delver": {
		"name": "Delver", "role": "Ranged hunter",
		"look": "ranger_m", "weapon": "bow", "weapon_name": "Longbow",
		"weapon_desc": "Arrows at the nearest enemy. Long range.",
		"range": 18.0, "damage": 0.9, "delay": 0.62, "hp": 100.0, "speed": 8.0,   # (balance 2026-12-21: was 0.75 / 0.7, the weakest)
		"passive": "Keen eye: +5% critical chance.",
		"ability": "Volley", "ability_desc": "Loose 16 arrows in a ring around you.", "cooldown": 12.0,
		"unlock": {"type": "free"},
		"color": Color(0.3, 0.95, 0.9),
		"gear": {"tint": Color(0.6, 0.85, 1.0)},   # (capes removed 2026-12-21)
	},
	"huntress": {
		"name": "Huntress", "role": "Fast skirmisher",
		"look": "ranger_f", "weapon": "knives", "weapon_name": "Throwing knives",
		"weapon_desc": "Fans of 3 knives that pierce one enemy. Medium range.",
		"range": 12.0, "damage": 0.45, "delay": 0.6, "hp": 85.0, "speed": 9.2,   # (balance: was 0.6 / 0.55, 2-3x everyone up close)
		"passive": "Light step: +15% move speed (already included).",
		"ability": "Shadow dash", "ability_desc": "Dash 9 m and can't be hurt for half a second.", "cooldown": 6.0,
		"unlock": {"type": "kills", "amount": 300},
		"color": Color(0.55, 1.0, 0.3),
		"gear": {"headband": Color(0.55, 1.0, 0.3), "tint": Color(1.0, 1.0, 0.5)},
	},
	"sellsword": {
		"name": "Sellsword", "role": "Melee bruiser",
		"look": "peasant_m", "weapon": "cleave", "weapon_name": "Claymore",
		"weapon_desc": "Cleaves everything in a wide arc in front. Short range, heavy hits.",
		"range": 3.6, "damage": 2.2, "delay": 1.0, "hp": 140.0, "speed": 7.6,
		"passive": "Thick skin: takes 15% less damage.",
		"ability": "Whirlwind", "ability_desc": "Spin for 2.5 s, hitting everything within 4.5 m.", "cooldown": 10.0,
		"unlock": {"type": "coins", "amount": 150},
		"color": Color(1.0, 0.65, 0.2),
		"gear": {"pauldrons": Color(1.0, 0.65, 0.2), "tint": Color(1.0, 0.82, 0.62)},
	},
	"witch": {
		"name": "Spore Witch", "role": "Area control",
		"look": "peasant_f", "weapon": "orbs", "weapon_name": "Spore orbs",
		"weapon_desc": "3 glowing orbs circle you and hurt what they touch. +1 orb per extra shot upgrade.",
		"range": 2.8, "damage": 0.75, "delay": 0.5, "hp": 95.0, "speed": 8.0,   # (balance: was 0.9 dmg, 90 hp)
		"passive": "Regrowth: heals 1 health per second.",
		"ability": "Bloom", "ability_desc": "Spore burst: 60 damage within 7 m and heal 20.", "cooldown": 14.0,
		"unlock": {"type": "round", "amount": 10},
		"color": Color(0.75, 0.35, 1.0),
		"gear": {"cap": Color(0.75, 0.35, 1.0), "glow": Color(0.75, 0.35, 1.0), "tint": Color(0.85, 0.72, 1.0)},
	},
	"bulwark": {
		"name": "Bulwark", "role": "Tank",
		"look": "hero_m", "weapon": "slam", "weapon_name": "Quake hammer",
		"weapon_desc": "Slams the ground, hitting and pushing back everything close.",
		"range": 3.3, "damage": 1.5, "delay": 1.4, "hp": 170.0, "speed": 7.0,   # (balance: was 1.9, top crowd damage and top survival)
		"passive": "Shield: blocks one hit every 8 seconds.",
		"ability": "Shield wall", "ability_desc": "Can't be hurt for 3 seconds.", "cooldown": 18.0,
		"unlock": {"type": "coins", "amount": 300},
		"color": Color(0.35, 0.55, 1.0),
		"gear": {"pauldrons": Color(0.35, 0.55, 1.0)},
	},
	"emily": {
		"name": "Emily", "role": "Starweaver (spells)",
		"look": "starweaver", "weapon": "stars", "weapon_name": "Star bolts",
		"weapon_desc": "Homing star bolts that curve onto the nearest enemy. Every 4th bolt bursts into 3 little stars on impact.",
		"range": 14.0, "damage": 0.8, "delay": 0.62, "hp": 90.0, "speed": 8.4,   # (balance: was 0.7)
		"passive": "Spells: Moon ward goes off by itself every 9 s (slows and pushes back everything within 6 m).",
		"ability": "Starfall", "ability_desc": "7 shooting stars crash down on the biggest crowd within 16 m (30 damage each, 2.6 m blast).", "cooldown": 11.0,
		"unlock": {"type": "free"},
		"color": Color(1.0, 0.62, 0.92),
		"hat": Color(0.32, 0.16, 0.5),   # her star hat, worn with every model option
	},
	"reaper": {
		"name": "Reaper", "role": "Glass cannon",
		"look": "hero_f", "weapon": "spin", "weapon_name": "Scythe",
		"weapon_desc": "Sweeps a full circle around you.",
		"range": 3.0, "damage": 1.6, "delay": 1.1, "hp": 80.0, "speed": 8.4,   # (balance: was 1.5 / 1.2: a glass cannon should hit hardest)
		"passive": "Harvest: heals 1 health per kill.",
		"ability": "Death mark", "ability_desc": "6 s of double damage and 30% faster swings.", "cooldown": 18.0,
		"unlock": {"type": "bosses", "amount": 1},
		"color": Color(1.0, 0.35, 0.7),
		"gear": {"horns": Color(1.0, 0.35, 0.7)},
	},
}

static var _cfg: ConfigFile

static func _c() -> ConfigFile:
	if _cfg == null:
		_cfg = ConfigFile.new()
		_cfg.load(PATH)
	return _cfg

static func _save() -> void:
	_c().save(PATH)

static func ids() -> Array:
	return ROSTER.keys()

static func data(id: String) -> Dictionary:
	return ROSTER.get(id, ROSTER["delver"])

## The hero picked for the next run
static func current() -> String:
	var id: String = _c().get_value("pick", "hero", "delver")
	return id if ROSTER.has(id) and is_unlocked(id) else "delver"

static func set_current(id: String) -> void:
	_c().set_value("pick", "hero", id)
	_save()

## Model option per hero (the in-game look picker)
## Each hero has one look of their own (2026-12-21: the model switcher is gone; old saved
## choices are ignored)
static func look(id: String) -> String:
	return data(id)["look"]

static func set_look(id: String, look_id: String) -> void:
	_c().set_value("looks", id, look_id)
	_save()

# ---------------- Progress used by the unlocks ----------------
static func stat(key: String) -> int:
	return int(_c().get_value("stats", key, 0))

static func coin_purse() -> int:
	return stat("purse")

## Called once when a run ends (main.gd _on_died)
static func record_run(round_num: int, kills: int, bosses: int, coins_left: int) -> void:
	var c := _c()
	c.set_value("stats", "kills", stat("kills") + kills)
	c.set_value("stats", "best_round", maxi(stat("best_round"), round_num))
	c.set_value("stats", "bosses", stat("bosses") + bosses)
	c.set_value("stats", "purse", stat("purse") + coins_left)
	_save()

## Best run with each hero (2026-12-20, shown on the Play solo screen): round first, then
## kills, then the quicker time (HighScores._better). Same fields as a high-score entry.
static func best_run(id: String) -> Dictionary:
	return _c().get_value("hero_best", id, {})

static func record_best(id: String, run: Dictionary) -> bool:
	var old := best_run(id)
	if not old.is_empty() and not HighScores._better(run, old):
		return false
	_c().set_value("hero_best", id, run)
	_save()
	return true

## 2026-12-19: every hero is free to play. The unlock rules in ROSTER are kept (set this to
## false to bring them back).
const ALL_FREE := true

static func is_unlocked(id: String) -> bool:
	if ALL_FREE:
		return true
	if _c().get_value("unlocked", id, false):
		return true
	var u: Dictionary = data(id)["unlock"]
	match u["type"]:
		"free":
			return true
		"kills":
			return stat("kills") >= u["amount"]
		"round":
			return stat("best_round") >= u["amount"]
		"bosses":
			return stat("bosses") >= u["amount"]
	return false   # "coins": must be bought

static func can_buy(id: String) -> bool:
	var u: Dictionary = data(id)["unlock"]
	return u["type"] == "coins" and not is_unlocked(id) and coin_purse() >= u["amount"]

static func buy(id: String) -> bool:
	if not can_buy(id):
		return false
	var c := _c()
	c.set_value("stats", "purse", coin_purse() - int(data(id)["unlock"]["amount"]))
	c.set_value("unlocked", id, true)
	_save()
	return true

## "Kill 300 enemies (120/300)" style text for a locked hero
static func requirement(id: String) -> String:
	var u: Dictionary = data(id)["unlock"]
	match u["type"]:
		"kills":
			return "Kill %d enemies in total (%d so far)" % [u["amount"], mini(stat("kills"), u["amount"])]
		"round":
			return "Reach round %d (best so far: %d)" % [u["amount"], stat("best_round")]
		"bosses":
			return "Defeat a boss (%d so far)" % stat("bosses")
		"coins":
			return "Buy for %d coins from the Coin purse (you have %d)" % [u["amount"], coin_purse()]
	return ""
