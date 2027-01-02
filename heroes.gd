class_name Heroes
extends RefCounted
## The hero roster, how each one is unlocked, and the saved choice.
## Each hero has its own weapon (fires automatically), a passive, and an ability on Q.
## Two movement moves: "shift" and "ctrl" (hero_moves.gd runs them; cd = cooldown in seconds).
## Numbers are first guesses for a playtest. Saved in user://heroes.cfg.
##
## Unlocks are paid from the Coin purse (coins you still carry when a run ends are banked)
## or earned by a task (lifetime kills, best round, bosses beaten).

const PATH := "user://heroes.cfg"
const SAFE_CFG := preload("res://safe_cfg.gd")

## weapon: bow (a crossbow), knives, cleave, orbs, slam, spin, stars   (player.gd runs them)
## look: default model option (hero_model.gd LOOKS)
const ROSTER := {
	"delver": {
		"name": "Delver", "role": "Ranged hunter",
		"look": "delver", "weapon": "bow", "weapon_name": "Crossbow",
		"weapon_desc": "Bolts at the nearest enemy, passing through one. Long range.",
		"range": 18.0, "damage": 1.15, "delay": 0.62, "hp": 100.0, "speed": 8.0,   # (balance 2026-12-21: was 0.75 / 0.7, the weakest)
		"passive": "Keen eye: +5% critical chance.",
		"ability": "Volley", "ability_desc": "Loose 16 bolts in a ring around you.", "cooldown": 12.0,
		"shift": {"name": "Combat roll", "desc": "Tumble 6.5 m, untouchable for 0.4 s.", "cd": 5.0},
		"ctrl": {"name": "Grapple hook", "desc": "Hook where you look, up to 26 m away, and fly there untouchable. Pulls you up onto rocks and ledges.", "cd": 10.0},
		"unlock": {"type": "free"},
		"color": Color(1.0, 0.44, 0.16),
	},
	"huntress": {
		"name": "Huntress", "role": "Fast skirmisher",
		"look": "huntress", "weapon": "knives", "weapon_name": "Throwing knives",
		"weapon_desc": "Fans of 3 knives that pierce two enemies. Medium range.",
		"range": 12.0, "damage": 0.62, "delay": 0.6, "hp": 85.0, "speed": 9.2,   # (balance: was 0.6 / 0.55, 2-3x everyone up close)
		"passive": "Light step: +15% move speed (already included).",
		"ability": "Shadow dash", "ability_desc": "Dash 6 m and can't be hurt for half a second.", "cooldown": 6.0,
		"shift": {"name": "Quickstep", "desc": "A 7 m blur nothing can hit.", "cd": 5.0},
		"ctrl": {"name": "Wall kick", "desc": "A long leap that throws a ring of 10 knives. Next to a wall you kick off it, higher and farther.", "cd": 9.0},
		"unlock": {"type": "kills", "amount": 300},
		"color": Color(0.55, 1.0, 0.3),
	},
	"sellsword": {
		"name": "Sellsword", "role": "Melee bruiser",
		"look": "sellsword", "weapon": "cleave", "weapon_name": "Claymore",
		"weapon_desc": "Cleaves everything in a wide arc in front. Short range, heavy hits.",
		"range": 3.6, "damage": 2.2, "delay": 1.0, "hp": 140.0, "speed": 7.6,
		"passive": "Thick skin: takes 15% less damage.",
		"ability": "Whirlwind", "ability_desc": "Spin for 2.5 s, hitting everything within 4.5 m.", "cooldown": 10.0,
		"shift": {"name": "Charge", "desc": "Rush 12 m, ramming enemies aside for a full hit each.", "cd": 7.0},
		"ctrl": {"name": "Battle leap", "desc": "Leap forward and slam down: a double hit to everything within 4.5 m.", "cd": 11.0},
		"unlock": {"type": "coins", "amount": 150},
		"color": Color(1.0, 0.65, 0.2),
	},
	"witch": {
		"name": "Spore Witch", "role": "Area control",
		"look": "witch", "weapon": "orbs", "weapon_name": "Spore orbs",
		"weapon_desc": "3 glowing orbs circle you and hurt what they touch. +1 orb per extra shot upgrade.",
		"range": 2.8, "damage": 0.75, "delay": 0.5, "hp": 95.0, "speed": 8.0,   # (balance: was 0.9 dmg, 90 hp)
		"passive": "Regrowth: heals 1 health per second.",
		"ability": "Bloom", "ability_desc": "Spore burst: 60 damage within 7 m and heal 20. Grows with half your damage upgrades.", "cooldown": 14.0,
		"shift": {"name": "Mist step", "desc": "Turn to mist and drift 11 m. Nothing can hurt you for 0.8 s.", "cd": 7.0},
		"ctrl": {"name": "Spore glide", "desc": "Glide fast under a glowing cap for 3.5 s, raining spores that hurt and slow what is below. Press again to drop.", "cd": 12.0},
		"unlock": {"type": "round", "amount": 10},
		"color": Color(0.75, 0.35, 1.0),
		"gear": {"glow": Color(0.75, 0.35, 1.0)},
	},
	"bulwark": {
		"name": "Bulwark", "role": "Tank",
		"look": "bulwark", "weapon": "slam", "weapon_name": "Quake hammer",
		"weapon_desc": "Slams the ground, hitting and pushing back everything close.",
		"range": 3.1, "damage": 1.55, "delay": 1.4, "hp": 145.0, "speed": 7.0,   # (2026-12-26: was 3.3, 1.65 and 170: he could stand still and live)
		"passive": "Shield: blocks one hit every 12 seconds.",
		"ability": "Shield wall", "ability_desc": "Can't be hurt for 2.5 seconds, but you walk slower.", "cooldown": 20.0,
		"shift": {"name": "Shield rush", "desc": "Push 11 m behind the shield, shoving enemies along. Hits hurt half as much meanwhile.", "cd": 8.0},
		"ctrl": {"name": "Braced hop", "desc": "A heavy hop. The landing hits, knocks back and slows everything within 5.5 m.", "cd": 12.0},
		"unlock": {"type": "coins", "amount": 300},
		"color": Color(0.35, 0.55, 1.0),
	},
	"emily": {
		"name": "Starcap", "role": "Starweaver (spells)",
		"look": "emily", "weapon": "stars", "weapon_name": "Star bolts",
		"weapon_desc": "Homing star bolts that curve onto the nearest enemy. Every 4th bolt bursts into 3 little stars on impact.",
		"range": 14.0, "damage": 0.68, "delay": 0.62, "hp": 90.0, "speed": 8.4,   # (balance: was 0.7)
		"passive": "Spells: Moon ward goes off by itself every 9 s (slows and pushes back everything within 6 m).",
		"ability": "Starfall", "ability_desc": "7 shooting stars crash down on the biggest crowd within 16 m (24 damage each, 2.6 m blast). Grows with your damage upgrades.", "cooldown": 11.0,
		"shift": {"name": "Star blink", "desc": "Teleport 10 m, untouchable for 0.4 s. Slows the enemies you leave behind.", "cd": 6.0},
		"ctrl": {"name": "Star float", "desc": "Hover on starlight for 3.5 s and cast 40% faster. Press again to drop.", "cd": 12.0},
		"unlock": {"type": "free"},
		"color": Color(1.0, 0.62, 0.92),
		"hat": Color(0.32, 0.16, 0.5),   # her star hat, worn with every model option
	},
	"reaper": {
		"name": "Reaper", "role": "Glass cannon",
		"look": "reaper", "weapon": "spin", "weapon_name": "Scythe",
		"weapon_desc": "Sweeps a full circle around you.",
		"range": 3.0, "damage": 1.6, "delay": 1.1, "hp": 80.0, "speed": 8.4,   # (balance: was 1.5 / 1.2: a glass cannon should hit hardest)
		"passive": "Harvest: heals 1 health per kill.",
		"ability": "Death mark", "ability_desc": "6 s of double damage and 30% faster swings.", "cooldown": 18.0,
		"shift": {"name": "Shadow step", "desc": "Appear behind the nearest enemy within 15 m and cut everything there for 1.5 hits. Nobody near: a short dash.", "cd": 7.0},
		"ctrl": {"name": "Scythe vault", "desc": "Flip up and over, cutting everything within 4 m for 1.5 hits as you go.", "cd": 9.0},
		"unlock": {"type": "bosses", "amount": 1},
		"color": Color(1.0, 0.35, 0.7),
	},
}

static var _cfg: ConfigFile

static func _c() -> ConfigFile:
	if _cfg == null:
		_cfg = SAFE_CFG.load_file(PATH)
	return _cfg

static func _save() -> void:
	SAFE_CFG.save_file(_c(), PATH)

static func ids() -> Array:
	return ROSTER.keys()

static func data(id: String) -> Dictionary:
	return ROSTER.get(id, ROSTER["delver"])

## The hero picked for the next run
static func current() -> String:
	var id: String = _c().get_value("pick", "hero", "delver")
	return id if ROSTER.has(id) and is_unlocked(id) else "delver"

## Who stands on the title screen: another hero every time (the one picked for the run stays picked)
static var _title := ""
static func title_hero() -> String:
	if _title == "":
		var forced := OS.get_environment("ROTBORN_TITLE_HERO")   # (to look at one: tools only)
		var last: String = _c().get_value("pick", "title", "")
		var them := ids().filter(func(id): return is_unlocked(id) and id != last)
		_title = forced if ROSTER.has(forced) else (str(them.pick_random()) if not them.is_empty() else current())
	return _title

static func title_shown() -> void:   # the next title gets somebody else
	_c().set_value("pick", "title", title_hero())
	_save()
	_title = ""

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
	return SAFE_CFG.whole(_c(), "stats", key)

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
	var run = _c().get_value("hero_best", id, {})
	return run if run is Dictionary and run.has("round") else {}   # (a damaged entry counts as none)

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
