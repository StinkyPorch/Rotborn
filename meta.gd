class_name Meta
extends RefCounted
## Upgrades you keep between runs. Each run pays out Spores when you die; spend them
## on the title screen (Upgrades). Saved in user://meta.cfg.
## All numbers here are first guesses for a playtest, edit freely.

const PATH := "user://meta.cfg"
const SAFE_CFG := preload("res://safe_cfg.gd")

## id: [name, description per level, max level, base cost, cost added per level]
## (the first six, 2026-12-24, change how a run starts; they are handed out by main.gd _start_gifts)
const UPGRADES := {
	"heirloom": ["Heirloom", "Your first level comes much sooner", 1, 150, 0],
	"stubborn": ["Stubborn heart", "Cheat death once a run", 1, 120, 0],
	"dice": ["Loaded dice", "+1 free reroll each run", 3, 25, 20],
	"customer": ["Old customer", "-10% merchant prices", 3, 25, 20],
	"vitality": ["Vitality", "+10 max health", 5, 20, 15],
	"power": ["Power", "+8% damage", 5, 30, 20],
	"swift": ["Swiftness", "+4% move speed", 5, 20, 15],
	"greed": ["Greed", "+8 coins at the start", 5, 15, 10],
	"magnet": ["Magnet", "+15% pickup range", 3, 15, 15],
	"haste": ["Haste", "+4% attack speed", 5, 35, 25],
}

## Spores paid out when a run ends
static func reward(round_num: int, kills: int) -> int:
	return roundi((round_num * 3 + kills / 10) * Player.THREAT.DEPTH.pay())

## The Rot King is dead: spores on the spot, once a run, for everyone in it
const KING_SPORES := 100
static var _cfg: ConfigFile

static func _cfg_ok() -> ConfigFile:
	if _cfg == null:
		_cfg = SAFE_CFG.load_file(PATH)
		_pay_back()
	return _cfg

## Upgrades that are gone (2026-12-26: a free chest and a helper at the start of every run felt odd): whoever had
## bought them gets every spore back, once
const GONE := {"friend": [90, 0], "packed": [40, 40]}
static func _pay_back() -> void:
	var back := 0
	for id in GONE:
		for n in int(_cfg.get_value("levels", id, 0)):
			back += int(GONE[id][0]) + int(GONE[id][1]) * n
		if _cfg.has_section_key("levels", id):
			_cfg.erase_section_key("levels", id)
	if back > 0:
		_cfg.set_value("meta", "spores", int(_cfg.get_value("meta", "spores", 0)) + back)
		SAFE_CFG.save_file(_cfg, PATH)

static func spores() -> int:
	return SAFE_CFG.whole(_cfg_ok(), "meta", "spores")

static func level(id: String) -> int:
	return clampi(SAFE_CFG.whole(_cfg_ok(), "levels", id), 0, int(UPGRADES[id][2]))

static func cost(id: String) -> int:
	var u: Array = UPGRADES[id]
	return int(u[3]) + int(u[4]) * level(id)

static func is_maxed(id: String) -> bool:
	return level(id) >= int(UPGRADES[id][2])

## The Upgrades screen shows three of them at a time (2026-12-24). They stay until you take one or finish a run
const OFFERED := 3
static func offer() -> Array:
	var was = _cfg_ok().get_value("meta", "offer", [])
	var ids: Array = (was if was is Array else []).filter(func(id): return UPGRADES.has(id) and not is_maxed(id))
	var rest: Array = UPGRADES.keys().filter(func(id): return not is_maxed(id) and not ids.has(id))
	if ids.size() >= mini(OFFERED, ids.size() + rest.size()):
		return ids
	rest.shuffle()
	if not ids.any(func(id): return cost(id) <= spores()):   # one you can pay for, if there is one
		rest.sort_custom(func(a, b): return int(cost(a) <= spores()) > int(cost(b) <= spores()))
	while ids.size() < OFFERED and not rest.is_empty():
		ids.append(rest.pop_front())
	ids.shuffle()
	_cfg.set_value("meta", "offer", ids)
	SAFE_CFG.save_file(_cfg, PATH)
	return ids

## The cheapest of the three on offer, for the end screen: [name, price], [] when you own everything
static func next_goal() -> Array:
	var ids := offer()
	if ids.is_empty():
		return []
	ids.sort_custom(func(a, b): return cost(a) < cost(b))
	return [UPGRADES[ids[0]][0], cost(ids[0])]

static func new_offer() -> void:
	_cfg_ok().set_value("meta", "offer", [])

static func add_spores(n: int) -> void:
	_cfg_ok().set_value("meta", "spores", spores() + n)
	new_offer()   # (a run paid: three others next time)
	SAFE_CFG.save_file(_cfg, PATH)

static func buy(id: String) -> bool:
	if is_maxed(id) or spores() < cost(id):
		return false
	var c := cost(id)
	_cfg.set_value("meta", "spores", spores() - c)
	_cfg.set_value("levels", id, level(id) + 1)
	new_offer()
	SAFE_CFG.save_file(_cfg, PATH)
	return true

## Applies the bought upgrades to a fresh player at the start of a run.
## Not in co-op (2026-12-21): online, every hero plays at base power so nobody out-levels the
## others. (Spores are still earned and spent; the upgrades only count in solo runs.)
static func apply(p: Player, levels = null) -> void:
	if Net.online():
		return
	var lv: Dictionary = levels if levels is Dictionary else my_levels()   # a joined player sends theirs
	p.set_meta("meta_levels", lv)
	_scale(p, lv, 1.0)
	p.hp = p.max_hp

## Takes the upgrades back off (the host's hero is made on the title screen, before hosting)
static func remove(p: Player) -> void:
	if not p.has_meta("meta_levels"):
		return
	var keep_frac := p.hp / maxf(p.max_hp, 1.0)
	_scale(p, p.get_meta("meta_levels"), -1.0)
	p.remove_meta("meta_levels")
	p.hp = p.max_hp * keep_frac

static func _scale(p: Player, lv: Dictionary, sgn: float) -> void:
	var on := sgn > 0.0
	p.max_hp += sgn * 10.0 * int(lv.get("vitality", 0))
	var dmg := 1.0 + 0.08 * int(lv.get("power", 0))
	var spd := 1.0 + 0.04 * int(lv.get("swift", 0))
	var rng := 1.0 + 0.15 * int(lv.get("magnet", 0))
	var hst := 1.0 + 0.04 * int(lv.get("haste", 0))
	p.damage = p.damage * dmg if on else p.damage / dmg
	p.speed = p.speed * spd if on else p.speed / spd
	p.pickup_range = p.pickup_range * rng if on else p.pickup_range / rng
	p.fire_delay = p.fire_delay / hst if on else p.fire_delay * hst
	p.coins = maxi(0, p.coins + int(sgn) * 8 * int(lv.get("greed", 0)))

## Every upgrade's level on this computer (a joined player sends these to the host)
static func my_levels() -> Dictionary:
	var out := {}
	for id in UPGRADES:
		out[id] = level(id)
	return out
