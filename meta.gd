class_name Meta
extends RefCounted
## Upgrades you keep between runs. Each run pays out Spores when you die; spend them
## on the title screen (Upgrades). Saved in user://meta.cfg.
## All numbers here are first guesses for a playtest, edit freely.

const PATH := "user://meta.cfg"

## id: [name, description per level, max level, base cost, cost added per level]
const UPGRADES := {
	"vitality": ["Vitality", "+10 max health", 5, 20, 15],
	"power": ["Power", "+8% damage", 5, 30, 20],
	"swift": ["Swiftness", "+4% move speed", 5, 20, 15],
	"greed": ["Greed", "Start each run with +8 coins", 5, 15, 10],
	"magnet": ["Magnet", "+15% pickup range", 3, 15, 15],
	"haste": ["Haste", "Fire 4% faster", 5, 35, 25],
}

## Spores paid out when a run ends
static func reward(round_num: int, kills: int) -> int:
	return round_num * 3 + kills / 10

static var _cfg: ConfigFile

static func _cfg_ok() -> ConfigFile:
	if _cfg == null:
		_cfg = ConfigFile.new()
		_cfg.load(PATH)
	return _cfg

static func spores() -> int:
	return int(_cfg_ok().get_value("meta", "spores", 0))

static func level(id: String) -> int:
	return int(_cfg_ok().get_value("levels", id, 0))

static func cost(id: String) -> int:
	var u: Array = UPGRADES[id]
	return int(u[3]) + int(u[4]) * level(id)

static func is_maxed(id: String) -> bool:
	return level(id) >= int(UPGRADES[id][2])

static func add_spores(n: int) -> void:
	_cfg_ok().set_value("meta", "spores", spores() + n)
	_cfg.save(PATH)

static func buy(id: String) -> bool:
	if is_maxed(id) or spores() < cost(id):
		return false
	var c := cost(id)
	_cfg.set_value("meta", "spores", spores() - c)
	_cfg.set_value("levels", id, level(id) + 1)
	_cfg.save(PATH)
	return true

## Applies the bought upgrades to a fresh player at the start of a run
static func apply(p: Player, levels = null) -> void:
	var lv: Dictionary = levels if levels is Dictionary else my_levels()   # a joined player sends theirs
	p.max_hp += 10.0 * int(lv.get("vitality", 0))
	p.hp = p.max_hp
	p.damage *= 1.0 + 0.08 * int(lv.get("power", 0))
	p.speed *= 1.0 + 0.04 * int(lv.get("swift", 0))
	p.coins += 8 * int(lv.get("greed", 0))
	p.pickup_range *= 1.0 + 0.15 * int(lv.get("magnet", 0))
	p.fire_delay /= 1.0 + 0.04 * int(lv.get("haste", 0))

## Every upgrade's level on this computer (a joined player sends these to the host)
static func my_levels() -> Dictionary:
	var out := {}
	for id in UPGRADES:
		out[id] = level(id)
	return out
