extends Node
## The travelling merchant's stock (2026-12-22). He comes after boss and mini boss rounds only
## (main.gd _merchant_due) with STOCK_SIZE of the wares below, the same ones for everyone, and
## none of them heal: each one bends the rest of your run. The host rolls the stock and does the
## selling; a joined screen only shows it. What you bought is Player.trades (ware -> times), so
## it is in the snapshots, survives a rejoin, and keeps to the limits here.
## Loaded by path from main.gd (no class_name).

const HIRELING := preload("res://hireling.gd")
const STOCK_SIZE := 4
const PRICE_PER_ROUND := 0.05   # prices grow 5% a round (round 10: x1.5)

# ---- Numbers (first guesses, for balance) ----
const BLOOD_HP := 0.75          # Blood relic: max health x this...
const BLOOD_MIN_HP := 40.0      # ...not sold to anyone with less max health than this
const RAGE_DMG := 0.35          # Pact of rage: damage +35% of base, and damage taken x
const RAGE_TAKEN := 1.3
const STONE_TAKEN := 0.72       # Pact of stone: damage taken x, speed x
const STONE_SPEED := 0.87
const MIND_CD := 0.6            # Pact of the mind: Q recharge x, time between attacks x
const MIND_DELAY := 1.15
const PURSE_TAKEN := 1.15       # Cursed purse: coins x2, damage taken x
const WHET_DMG := 0.08          # Whetstone: damage +8% of base. The cheap one, always there until you have it
const DRUM_DMG := 0.1           # War drum: the whole team's damage + and speed x
const DRUM_SPEED := 1.05
const DICE_LOSS := 12.0         # Rot dice: max health a bad roll costs
const DICE := [["lose", 45], ["pick", 35], ["relic", 17], ["jackpot", 3]]   # chances in %
const DICE_JACKPOT := 150       # coins that come with the jackpot's relic

# limit: times one hero can buy it in a run ("team": times the whole team can)
const WARES := {
	"w_whet": {"name": "Whetstone", "price": 14, "limit": 1, "icon": "damage", "color": Color(0.75, 0.9, 0.95),
		"desc": "+8% damage\nNo catch", "quip": "First one's cheap. That's how it starts."},
	"w_blood": {"name": "Blood relic", "price": 50, "limit": 2, "icon": "crit", "color": Color(1.0, 0.3, 0.35),
		"desc": "Pick a relic\nBUT -25% max health for good", "quip": "It drinks a little. You'll hardly notice."},
	"w_rage": {"name": "Pact of rage", "price": 45, "limit": 1, "icon": "damage", "color": Color(1.0, 0.5, 0.25),
		"desc": "+35% damage\nBUT you take 30% more", "quip": "Shout if it burns. It burns."},
	"w_stone": {"name": "Pact of stone", "price": 40, "limit": 1, "icon": "jump", "color": Color(0.7, 0.75, 0.8),
		"desc": "-28% damage taken\nBUT -13% move speed", "quip": "Heavy? That's the point."},
	"w_mind": {"name": "Pact of the mind", "price": 35, "limit": 1, "icon": "rate", "color": Color(0.65, 0.55, 1.0),
		"desc": "-40% ability cooldown\nBUT you attack 15% slower", "quip": "Think more, swing less."},
	"w_echo": {"name": "Echo spore", "price": 55, "limit": 2, "icon": "multi", "color": Color(0.45, 0.9, 1.0),
		"desc": "Copy one of your upgrades\nPick 1 of 3", "quip": "Say it twice and it's twice as true."},
	"w_banish": {"name": "Black page", "price": 40, "limit": 3, "icon": "area", "color": Color(0.75, 0.5, 0.9),
		"desc": "Free upgrade\nBan another one for this run", "quip": "Struck out. Nobody will remember it."},
	# (2026-12-26: no longer sold. He is a rare upgrade card: main.gd FRIEND_CHANCE)
	"w_hire": {"name": "Hired sporeling", "price": 70, "limit": 1, "icon": "star", "color": Color(0.6, 1.0, 0.5),
		"desc": "A helper fights with you\nWith 60% of your damage", "quip": "My nephew. Bring him back. Or don't."},
	"w_dice": {"name": "Rot dice", "price": 40, "limit": 4, "icon": "star", "color": Color(0.8, 0.95, 0.35),
		"desc": "Gamble!\n35% upgrade, 20% relic\n45% lose 12 max health", "quip": "The dice are fair. Mostly."},
	"w_drum": {"name": "War drum", "price": 80, "team": 2, "limit": 2, "icon": "area", "color": Color(1.0, 0.8, 0.3),
		"desc": "+10% damage for the team\n+5% speed for the team", "quip": "Loud enough for all of you."},
	"w_purse": {"name": "Cursed purse", "price": 35, "limit": 1, "icon": "coin", "color": Color(1.0, 0.82, 0.3),
		"desc": "+1 per coin\nBUT you take 15% more", "quip": "Don't look inside. Just spend."},
}
const HELLO := ["Beat something big, did you? Then you can afford me.", "No bandages here, friend. Only bargains.", "Everything has a price. Some have two."]
# picks these wares open (main.gd _pool); the host hands out one per sale (net_world.gd owe)
const PICKS := ["echo", "banish", "ware"]

var main: Node
var stock: Array = []     # ware ids on sale this visit

# ---------------- Stock and prices ----------------
## Host: four wares for this visit, leaving out what nobody could buy any more
func roll_stock() -> Array:
	var ids: Array = WARES.keys().filter(func(id): return id != "w_hire" and main.players.any(func(p): return not _used_up(p, id)))
	ids.shuffle()
	if ids.has("w_whet"):   # (something everyone can afford on a first visit)
		ids.erase("w_whet")
		ids.push_front("w_whet")
	return ids.slice(0, STOCK_SIZE)

func price(id: String) -> int:
	return roundi(float(WARES[id]["price"]) * (1.0 + PRICE_PER_ROUND * main.round_num) * float(main.get_meta("ware_price", 1.0)))

func _team_bought(id: String) -> int:
	var n := 0
	for p in main.players:
		if is_instance_valid(p):
			n += int(p.trades.get(id, 0))
	return n

func _used_up(p, id: String) -> bool:
	var w: Dictionary = WARES[id]
	return int(p.trades.get(id, 0)) >= int(w["limit"]) or (w.has("team") and _team_bought(id) >= int(w["team"]))

## Why hero p can't buy it now ("" = they can)
func refusal(p, id: String) -> String:
	if not id in stock or not WARES.has(id):
		return "Not for sale"
	if main._is_sold(p, id):
		return "SOLD"
	if _used_up(p, id):
		return "No more this run"
	if id == "w_blood" and p.max_hp < BLOOD_MIN_HP:
		return "Too little health"
	if id == "w_echo" and pool("echo", p).is_empty():
		return "Nothing to copy yet"
	if id == "w_mind" and p.ability_cd_mult <= Player.ABILITY_CD_MIN + 0.001:
		return "Your ability can't get faster"
	if id == "w_stone" and p.dmg_taken <= Player.TAKEN_MIN + 0.001:
		return "You can't get tougher"
	if p.coins < price(id):
		return "Need %d more" % (price(id) - p.coins)
	return ""

## The cards for your screen
func cards() -> Array:
	var out: Array = []
	for id in stock:
		var w: Dictionary = WARES[id]
		var note := refusal(main.player, id)
		var lim: int = w.get("team", w["limit"])
		var tag := "%d a run" % lim if not w.has("team") else "team, %d a run" % lim
		out.append({"name": w["name"], "desc": w["desc"], "tag": tag, "icon": w["icon"], "color": w["color"],
			"price": price(id), "note": note, "disabled": note != "", "action": main._buy_ware.bind(id)})
	return out

# ---------------- Selling (host) ----------------
func sell(p, id: String) -> bool:
	if refusal(p, id) != "":
		return false
	p.coins -= price(id)
	main._mark_sold(p, id)
	match id:
		"w_blood":
			p.max_hp = roundf(p.max_hp * BLOOD_HP)
			p.hp = minf(p.hp, p.max_hp)
			main._offer(p, "relic")
		"w_whet":
			p.add_damage(WHET_DMG)
		"w_rage":
			p.add_damage(RAGE_DMG)
			p.dmg_taken *= RAGE_TAKEN
		"w_stone":
			p.dmg_taken *= STONE_TAKEN
			p.speed *= STONE_SPEED
		"w_mind":
			p.ability_cd_mult *= MIND_CD
			p.fire_delay *= MIND_DELAY
		"w_echo":
			_grant(p, "echo")
		"w_banish":
			_grant(p, "banish")
		"w_dice":
			_roll_dice(p)
		"w_drum":
			for h in main.players:
				h.add_damage(DRUM_DMG)
				h.speed *= DRUM_SPEED
			main._banner("%s bought a war drum: everyone +10%% damage and +5%% speed" % p.display_name(), 3.0)
		"w_purse":
			p.coin_mult += 1
			p.dmg_taken *= PURSE_TAKEN
	main._sound_for(p, "buy")   # (w_hire: _process sees the trade and brings him)
	return true

func _roll_dice(p) -> void:
	var r := randi() % 100
	var res := "lose"
	for d in DICE:
		r -= int(d[1])
		if r < 0:
			res = d[0]
			break
	match res:
		"lose":
			p.max_hp = maxf(20.0, p.max_hp - DICE_LOSS)
			p.hp = minf(p.hp, p.max_hp)
			main.note_for(p, "ROT DICE\nA bad roll: you lose %d max health." % int(DICE_LOSS))
		"pick":
			main.note_for(p, "ROT DICE\nA good roll: pick an upgrade.")
			_grant(p, "ware")
		"relic":
			main.note_for(p, "ROT DICE\nA great roll: a relic!")
			main._offer(p, "relic")
		"jackpot":
			main.note_for(p, "ROT DICE\nJACKPOT! A relic and %d coins." % DICE_JACKPOT)
			p.coins += DICE_JACKPOT
			main._offer(p, "relic")

# ---------------- Picks that come from a ware ----------------
func _grant(p, kind: String) -> void:
	main._offer(p, kind)

func banished(p) -> Array:
	return main.proto.state(p).get_or_add("banished", [])

## The list for one of PICKS: normal upgrades, as main.gd _upgrade_pool has them
func pool(kind: String, p) -> Array:
	var list: Array = main._pool("level", p).filter(func(ch): return ch["name"] != main.FRIEND)
	match kind:
		"echo":
			var had: Dictionary = main.proto.state(p)["picked"]
			return list.filter(func(ch): return had.has(ch["name"]))
		"banish":
			return list.map(func(ch):
				var out: Dictionary = ch.duplicate()
				out["apply"] = _banish.bind(p, ch["name"])
				out["desc"] = "BAN THIS\n" + ch["desc"].replace("\n", ", ")
				return out)
	return list

func _banish(p, upgrade: String) -> void:
	banished(p).append(upgrade)
	main.proto.tell_board(p)
	_grant(p, "ware")

## Title, line under it and colour of such a pick
func heading(kind: String) -> Array:
	return {"echo": ["ECHO SPORE", "Pick an upgrade to get again.", WARES["w_echo"]["color"]],
		"banish": ["BLACK PAGE", "Pick an upgrade to BANISH for the rest of the run.", WARES["w_banish"]["color"]],
		"ware": ["MERCHANT'S PICK", "Pick a free upgrade.", DungeonTheme.c("coin")]}[kind]

# ---------------- Hired sporelings ----------------
## Every screen makes its own from the trades in the snapshots; only the host's one does damage
func _process(_delta: float) -> void:
	for p in main.players:
		if is_instance_valid(p) and int(p.trades.get("w_hire", 0)) > 0 and not p.has_meta("hireling"):
			var h := HIRELING.new()
			h.boss_man = p
			p.set_meta("hireling", h)
			main.add_child(h)
