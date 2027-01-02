extends Node3D
## Builds the arena, HUD and menus, and runs the round system.

# ---- Round tuning (edit freely) ----
const ROUND_BASE := 5.0         # enemies in round 0 (2026-12-22: was 4)
const ROUND_GROWTH := 3.0       # extra enemies per round (2026-12-22: was 2; round 1 = 8, round 5 = 20, round 10 = 35)
# Loot and experience are paid as if a round had this many enemies per hero, however many there
# really are: more enemies and more heroes don't mean faster upgrades (_start_round, Enemy.loot).
const LOOT_BASE := 4.0
const LATE_XP := 0.05            # experience: this much more every round from 10 on...
const LATE_XP_MOST := 2.0        # ...up to twice as much
const LOOT_GROWTH := 2.0
# Somebody big comes in round 5, in round 8 and then every 3rd round (the user's, 2027-01-01; it was every 5th), in
# this order (the user's, 2026-12-27), and then all over again: mini bosses (with a pack) first, then the bosses.
const BIG_FIRST := 5
const BIG_FROM := 8
const BIG_EVERY := 3
const BIG_ORDER := ["alpha", "matron", "maw", "boss3", "boss", "boss2", "king"]   # rounds 5, 8, 11, 14, 17, 20, 23
const BOSS_HP_BASE := 50.0      # (2026-12-22: was 80 + 12 a round: bosses died in 3-10 seconds)
const BOSS_HP_PER_ROUND := 10.0
const BOSS_POWER := 0.56         # bosses hit this much softer now that they last ten times longer (2026-12-22)

const SPITTER_FROM := 3         # spitters join normal rounds from this round...
const SPITTER_CHANCE := 0.2     # ...as this share of spawns
const BURROWER_FROM := 7       # (2026-12-21) burrowers: tunnel under the floor and erupt by you
const BURROWER_CHANCE := 0.08
const SHAMAN_FROM := 9          # spore shamans: hang back and heal the enemies round them
const SHAMAN_CHANCE := 0.06
const SHAMAN_MAX := 2           # alive at once
const BLOATER_FROM := 6
const BLOATER_CHANCE := 0.12
const BUG_FROM := 2             # flying bugs join normal rounds from this round...
const BUG_CHANCE := 0.15        # ...as this share of spawns
const SWARM_FIRST := 6          # the first swarm round (round 4 is the first rising rot: round_events.gd), after it...
const SWARM_EVERY := 4          # ...every 4th round (unless it's a hound or boss round) is a swarm round: rounds_extra.gd SWARM_*

# Mini bosses (2026-12-20): only on BIG_ORDER's rounds (2026-12-31: strays, an omen and cursed rounds brought more), a big, named, glowing copy of a normal
# kind with its own moves (enemy.gd MINI_*) and a rich drop. Those rounds are all hound or
# boss rounds already: on hound rounds (5, 15, 25...) it leads the pack from the start; on
# boss rounds (10, 20, 30...) it joins once the boss is down to MINI_AT_BOSS_HP of its health.
const MINI_TOGETHER := [1, 1, 2, 2]   # how many come together, by heroes in the run...
const MINI_MORE_AT := [20, 35]  # ...one more from each of these rounds...
const MINI_MAX := 4             # ...at most this many
const MINI_SHARE_HP := 0.75     # each one's health when there are several
const MINI_HP_BASE := 55.0      # health (times the round's health scaling, like bosses; 2026-12-22: was 30 + 6 a round)
const MINI_HP_PER_ROUND := 10.0
const MINI_DMG := 1.25           # hits this much harder than its kind
const MINI_SPEED := {"hound": 0.8, "grunt": 1.15, "spitter": 1.1, "bloater": 1.5, "burrower": 1.1, "shaman": 1.1, "bug": 0.85}   # times its kind's speed
const MINI_AT_BOSS_HP := 0.5
var _mini_pending := false

# Ranged enemies (2026-12-22; how they fight: enemy_ranged.gd): [first round, share of spawns,
# most alive at once with one hero; each hero more allows one more]
const RANGED := {"mortar": [5, 0.06, 2], "spitfly": [6, 0.07, 3], "ray": [9, 0.05, 2], "sniper": [7, 0.085, 2], "spinner": [10, 0.05, 1]}

# Modifiers (2026-12-22; enemy.gd AFFIXES): ordinary enemies can carry one too
const MOD_FROM := 4
const MOD_CHANCE := 0.1         # share of spawns in round MOD_FROM...
const MOD_CHANCE_STEP := 0.015  # ...this much more each round...
const BUFFED_MAX := 0.25        # ...until this share has one, elites included (2026-12-24: it was over half late in a run)
const MOD_HP := 1.2

# Elites (2026-12-20): from ELITE_FROM, some spawns come bigger, always with a modifier
const ELITE_FROM := 9
const ELITE_CHANCE := 0.02      # share of spawns per round from ELITE_FROM (round 9: 2%, 17: 18%)...
const ELITE_CHANCE_MAX := 0.12  # ...up to this (2026-12-24: was 0.35 with 2x health: rarer now, and more of a fight)
const ELITE_HP := 2.2
const ELITE_SPEED := 1.12
const ELITE_DMG := 1.3

# Day and night (seconds). Night: lights dim, fungus glows, enemies come faster, more bugs fly
# and every enemy drops an extra coin. All of these numbers are first guesses.
const DAY_LEN := 150.0
const NIGHT_LEN := 75.0
const DUSK_LEN := 12.0             # fade time at each end of the night
const SUNSET_FROM := 40.0          # when in the day the sky starts to turn pink
const NIGHT_SPAWN_MULT := 0.75     # spawn gap at night (smaller = faster)
const NIGHT_BUG_MULT := 2.0
var clock := 20.0                  # seconds into the current day (runs start in the morning)
var is_night := false
var day_num := 1

# Difficulty: enemies grow every round from round 1.
# First guesses, meant to roughly keep pace with level-ups.
const HP_PER_ROUND := 0.046        # health per round, on top of each type's own growth
const DMG_START := 0.62             # there are more of them now, so the first rounds hit softer (2026-12-22)
const DMG_PER_ROUND := 0.036        # damage per round (2027-01-01: was 0.04)
const SPEED_PER_ROUND := 0.015     # +1.5% speed per round...
const SPEED_ROUND_CAP := 1.35      # ...up to +35%
const MAP_EVERY := 20              # only for tests that start late (dev_tools.gd): another layout of the map. The map never changes during a run
var map_tier := 0                  # set before the map is built, never after

# Late game (2026-12-20): past LATE_FROM the old caps stopped mattering and you could circle
# and wait. Now it keeps climbing. Rounds up to LATE_FROM play as before. First guesses.
const LATE_FROM := 13
const LATE_HP := 0.14              # health per round past LATE_FROM (on top of HP_PER_ROUND)
const LATE_DMG := 0.032             # damage per round past LATE_FROM (2027-01-01: was 0.06)
const LATE_BOSS_HP := 0.12         # bosses and mini bosses: +12% health per round past LATE_FROM
const LATE_SPEED := 0.005          # the SPEED_ROUND_CAP rises 0.5% a round past LATE_FROM...
const LATE_SPEED_MAX := 1.5        # ...up to +50%
const LATE_KIND_SPEED := 0.03      # each kind's own top speed (m/s) rises this much a round...
const LATE_KIND_SPEED_MAX := 1.0   # ...up to this much more
const SPAWN_GAP_FLOOR := 0.55      # shortest gap between spawns (normal rounds)...
const LATE_GAP := 0.012            # ...which shrinks this much a round past LATE_FROM...
const SPAWN_GAP_LATE_MIN := 0.35   # ...down to this
const LATE_MIX := 0.004            # spitter and bloater shares grow this much a round past LATE_FROM...
const LATE_MIX_MAX := 0.1          # ...by at most this
const LATE_HOUND_FROM := 21        # hounds join normal rounds from here...
const LATE_HOUND := 0.01           # ...+1% of spawns a round...
const LATE_HOUND_MAX := 0.15       # ...up to 15%
const SPIT_LEAD := 0.035           # spitters aim ahead of you: +3.5% a round past LATE_FROM...
const SPIT_LEAD_MAX := 0.7         # ...up to 70% of a perfect lead

func _late_rounds() -> int:
	return maxi(0, round_num - LATE_FROM)

## A kind's top speed, raised slowly late in a run
func _speed_cap(cap: float) -> float:
	return cap + minf(LATE_KIND_SPEED * _late_rounds(), LATE_KIND_SPEED_MAX)
var _markers: Array = []

const ARENA := Scenery.ARENA
const CROWD_CAP := 100  # Crowd: most enemies alive at once (2026-12-22: was 80)
const REROLL_COST := 3    # coins for the first reroll of a run...
const REROLL_STEP := 3    # ...and each one after costs this much more (2026-12-21: no endless rerolling)
func reroll_cost(p: Player) -> int:
	var free: int = p.get_meta("free_rerolls", 0)   # (Loaded dice, meta.gd)
	return 0 if p.rerolls < free else REROLL_COST + REROLL_STEP * (p.rerolls - free)

# ---- Altar shop (spend coins at the centerpiece; prices are guesses) ----
const ALTAR_POS := Vector3(0, 0, -20)   # same spot as the centerpiece in scenery.gd
const ALTAR_RANGE := 7.0
# What a draught or a vial costs: the first of a run is nearly free, then it climbs with how many of that one you
# have bought (2026-12-26), and SHOP_MORE more for each after the list. Counted per hero (Player.draughts, vials)
const SHOP_PRICES := [10, 18, 26, 34]   # (2027-01-01: was 3, 10, 15, 20: the user found the altar cheap)
const SHOP_MORE := 10
static func shop_price(bought: int) -> int:
	return SHOP_PRICES[bought] if bought < SHOP_PRICES.size() else SHOP_PRICES[-1] + SHOP_MORE * (bought - SHOP_PRICES.size() + 1)
func heal_cost(p: Player = null) -> int:
	return shop_price((p if p != null else player).draughts)
func rush_cost(p: Player = null) -> int:
	return shop_price((p if p != null else player).vials)
const SHOP_HEAL_AMOUNT := 40.0
# Healing draught scaling (2026-12-20), so it stays worth buying late in a run:
# heal = SHOP_HEAL_AMOUNT + SHOP_HEAL_MAX_HP_FRAC x max health + SHOP_HEAL_PER_ROUND x round
const SHOP_HEAL_MAX_HP_FRAC := 0.25
const SHOP_HEAL_PER_ROUND := 3.0
const SHOP_BLESS_FIRST := 25     # pick 1 of 3 upgrades: the first of a run (2027-01-01: was 10),
const SHOP_BLESS_COST := 45      # the second costs this... (was 25)
const SHOP_BLESS_STEP := 20      # ...and each one after that this much more than the last

var player: Player
var elapsed: float = 0.0
var game_over: bool = false
var scenery: Scenery

# Round state
var round_num: int = 0
var round_kind: String = "normal"   # normal, hounds, boss
var round_active: bool = false
var intermission: float = 6.0       # seconds until the next round starts
var to_spawn: int = 0
var spawn_cd: float = 0.0
var boss: Enemy
var boss_title: String = ""
var banner_t: float = 0.0

# Menus
var deep: Node              # deep.gd: the swarm in the tunnels
var pending: Array = []   # queued menus: "level", "milestone", "chest", "relic", "shop", "merchant", "blessing"
var choices: Array = []
var blessings_bought: int = 0
var prompt_label: Control   # hud_prompt.gd

var hud: GameHud          # screen-frame HUD and upgrade cards (hud.gd)
var center_label: Label
var flash: ColorRect
var menu: Control         # the card overlay; visible while an upgrade or shop menu is open
var menus: GameMenus   # title screen, pause menu, settings (menus.gd)
const DEV_TOOLS := preload("res://dev_tools.gd")   # testing panel (F1 or `) and --round=N etc. launch args
var dev: Node
const WARMUP := preload("res://warmup.gd")   # loads and draws everything once before play
const PROTOTYPES := preload("res://prototypes.gd")   # hearts, shrine, evolutions, boss entrance, lighting (F1 > Extra features)
var proto: Node
var round_ev: Node        # rising rot and rockfall (round_events.gd)
const WARN := preload("res://round_warn.gd")   # what makes this round different: the card, the countdowns, the list
var warn: Node
var feats: Node          # feats.gd
var spare: Node          # spare_cards.gd, the cards feats open
const ENTRANCE := preload("res://boss_intro.gd")   # bosses' entrance, on every screen
var entrance: Node
var lings: Node   # downed heroes as rotlings (rotling.gd)
const UI := preload("res://mush_ui.gd")
const ROUNDS := preload("res://rounds_extra.gd")   # swarms, omen rules, warning circles, going for a reviver
var rounds: Node
const BOARD := preload("res://tab_board.gd")   # hold Tab: everyone's upgrades, kills and coins; giving coins
var board: Control
var dev_force_kind := ""   # set by dev_tools.gd: the next round's kind (normal, hounds, swarm, boss, boss2)

func _ready() -> void:
	# Physics interpolation (project.godot) is for what moves on the physics tick: heroes,
	# enemies, shots (they turn it on themselves). The map, pickups and effects move every
	# frame or not at all, so they stay as they are.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var joined := Net.is_client() and not Net.welcome.is_empty()
	if joined:   # joining someone's run: their map, as far along as they are
		map_tier = int(Net.welcome["map_tier"])
	dev = DEV_TOOLS.new()
	dev.main = self
	if not joined:
		dev.before_build()   # test setup: starting round and map (dev_tools.gd)
	LOADING.begin(self)
	set_process_input(false)   # (nobody here to take it yet)
	set_process_unhandled_input(false)
	WARMUP.begin()
	for id in MeshyRig.SPECS:   # rig the Meshy enemy models now rather than mid-fight (only if one is in use)
		if id in [EnemySkins.choice("grunt"), EnemySkins.choice("boss")] or MeshyRig.SPECS[id].has("grown"):
			MeshyRig.prewarm(id)
	WARMUP.finish()
	LOADING.step(0.1, true)
	randomize()
	map_seed = int(Net.welcome["seed"]) if joined else (dev_seed() if dev_seed() != 0 else randi())
	_setup_input()
	Settings.apply_all()
	scenery = Scenery.new()
	scenery.fx_on = Settings.get_value("fancy_fx")
	add_child(scenery)
	_build_map()
	_fit_merchant()
	LOADING.step(0.85, true)
	set_process_input(true)
	set_process_unhandled_input(true)
	# anti-aliasing is set by Settings ("antialias"; default MSAA 4x + FXAA as before)
	# on the title screen it is anyone; your own hero takes over as a run starts (swap_local_hero)
	player = _add_hero(true, "" if joined or Net.online() or Engine.get_meta("skip_title", false) else Heroes.title_hero())
	for i in (0 if Net.is_client() else _bot_count()):   # test teammates (player_bot.gd)
		var ids := Heroes.ids().filter(func(id): return id != player.hero_id)
		var bot := _add_hero(false, ids[i % ids.size()] if not ids.is_empty() else "")
		bot.global_position = Vector3(2.5 * (i + 1), 0.5, 1.5)
	scenery.weather.player = player
	scenery.weather.roll(false)
	set_omens({})   # (the multipliers are static: a restart starts clean)
	if joined:
		scenery.weather.set_current(str(Net.welcome.get("weather", "Clear")))
		set_omens(Net.welcome.get("omens", {}))
	_add_coin_markers()
	Fx.ready_bursts(self)
	_build_hud()
	LOADING.step(0.92)
	menus = GameMenus.new()
	add_child(menus)
	menus.setup(self)
	proto = PROTOTYPES.new()
	proto.main = self
	add_child(proto)
	round_ev = load("res://round_events.gd").new()
	round_ev.main = self
	add_child(round_ev)
	deep = load("res://deep.gd").new()
	deep.main = self
	add_child(deep)
	lings = load("res://rotling.gd").new()
	lings.main = self
	add_child(lings)
	rounds = ROUNDS.new()
	rounds.main = self
	add_child(rounds)
	warn = WARN.new()
	warn.main = self
	add_child(warn)
	add_child(preload("res://first_tips.gd").new())
	var watch := preload("res://quality_watch.gd")
	if watch.wanted():
		var w := watch.new()
		w.main = self
		add_child(w)
	spare = load("res://spare_cards.gd").new()
	spare.main = self
	add_child(spare)
	feats = load("res://feats.gd").new()
	feats.main = self
	add_child(feats)
	entrance = ENTRANCE.new()
	entrance.main = self
	add_child(entrance)
	wares = WARES.new()
	wares.main = self
	add_child(wares)
	board = BOARD.new()
	board.main = self
	hud.add_child(board)   # (not in root: the HUD size setting is not for a whole screen of numbers)
	add_child(dev)
	dev.after_build()   # test setup: level, coins, time, god mode, bots
	Sfx.mood = "run" if Engine.get_meta("skip_title", false) else "title"
	Sfx.start_music()
	if Engine.get_meta("skip_title", false):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED   # restart: straight into the run
	else:
		menus.show_title()
	LOADING.finish(menus._intro < 0.0)   # (the intro takes over from it, or it fades)
	if not menus.on_title and can_pause() and LOADING.lost_focus():
		menus.open_pause()
	WARMUP.draw_all(self)
	if Net.is_host() or joined:   # online co-op (net.gd): the part of the game that talks to the others
		start_net()

# ---- Online co-op (step 3) ----
const NET_WORLD := preload("res://net_world.gd")
const NavGrid := preload("res://nav_grid.gd")   # enemy pathing across the floor   # (by path: a new class_name needs the editor to register it)
const LOADING := preload("res://loading.gd")
var net_world: Node        # net_world.gd while hosting or joined, else null
var map_seed := 0          # the map's layout comes from this, so a joined player builds the same one

## --seed=N: the same map every time (testing builds; 0 = random)
static func dev_seed() -> int:
	if OS.is_debug_build():
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--seed="):
				return a.trim_prefix("--seed=").to_int()
	return 0

## Build the map from the seed, then go back to real dice
func _build_map() -> void:
	seed(map_seed + map_tier * 7919)
	scenery.build()
	randomize()
	_build_nav()

## Enemy pathing grid (nav_grid.gd), once the new map's bodies are in the physics space.
## Joined screens keep theirs apart: only the minimap draws from it (minimap.gd).
func _build_nav() -> void:
	if NavGrid.current != null:
		NavGrid.current.finish()
	NavGrid.current = null
	NavGrid.seen = null
	var sc := scenery
	for i in 2:
		await get_tree().physics_frame
		if not is_inside_tree():   # (this run is being left already)
			return
	if is_instance_valid(sc) and sc == scenery:
		var grid := NavGrid.build(sc)
		if Net.is_client():
			NavGrid.seen = grid
		else:
			NavGrid.current = grid

## Title screen, Start run with another hero (2026-12-20): swap your hero on the map that's
## already built, instead of reloading the whole scene (that rebuilt the map: a 3 s stutter).
func swap_local_hero(id: String) -> void:
	Heroes.set_current(id)
	if player.hero_id == id:
		Meta.remove(player)   # upgrades bought on the title screen since this hero was made
		Meta.apply(player)
		return
	var old := player
	var pos := old.global_position
	var yaw := old.yaw
	players.erase(old)
	old.get_parent().remove_child(old)
	old.queue_free()
	player = _add_hero(true, "")
	player.global_position = pos
	player.yaw = yaw
	player.reset_physics_interpolation()
	scenery.weather.player = player
	for mk in _markers:
		if is_instance_valid(mk) and "player" in mk:
			mk.player = player
	for p in players:
		for b in p.get_children():
			if "leader" in b:
				b.leader = player

## The hero this player picked (Net's lobby list asks; net.gd names no game classes)
func lobby_hero_id() -> String:
	return Heroes.current()

## Host: what a joining player needs to build the same map
func net_welcome_data(_id: int) -> Dictionary:
	return {"seed": map_seed, "map_tier": map_tier,
		"weather": scenery.weather.current,
		"omens": omens}

## Hosting or joined: start the part of the game that talks to the other players (also from
## the title screen's Host button, after this run was already built)
func start_net() -> void:
	if net_world != null or not Net.online():
		return
	for h in players:   # co-op: everyone at base power (meta.gd apply)
		Meta.remove(h)
	player.net_peer = Net.my_id()
	player.player_name = Net.my_name()   # (shown over your hero on the others' screens)
	player.sim_combat = not Net.is_client()
	for i in players.size():
		if not players[i].is_local and players[i].net_peer == 0:   # test bots
			players[i].net_peer = 100 + i
	net_world = NET_WORLD.new()
	net_world.main = self
	add_child(net_world)
	net_world.start.call_deferred()   # (once this scene is the current one)
	# (2026-12-20: the "Hosting on port 7000..." banner at the start of a run is gone: it was too
	# much text over the game. The address is still in the lobby and the pause menu.)

## A hero left the run (its player disconnected)
func remove_hero(p: Player) -> void:
	players.erase(p)
	p.queue_free()

## A joined player's hero on the host: moved by its player, fighting here
func is_remote(p: Player) -> bool:
	return p != null and p.net_puppet and p.net_peer > 1

## Keys, controller buttons and the player's own changes to them: binds.gd
const BINDS := preload("res://binds.gd")
func _setup_input() -> void:
	BINDS.setup()

# ---------------- Rounds ----------------
# ---------------- Heroes (co-op step 1, see COOP_PLAN.md) ----------------
# `player` is always your own hero (camera, HUD, prompts, shop). `players` is every hero in
# the run, yours first. For now the others can only be test bots.
var players: Array[Player] = []
const BOT_SCRIPT := preload("res://player_bot.gd")   # (by path: a new class_name needs the editor to register it)

## bot: give a hero that isn't yours a test bot to drive it (false: the network drives it).
## meta_levels: a joined player's own between-run upgrades (null: this computer's)
func _add_hero(local: bool, hero_id: String, bot: bool = true, meta_levels = null) -> Player:
	var p := Player.new()
	p.is_local = local
	p.hero_override = hero_id
	add_child(p)
	players.append(p)
	p.died.connect(_on_hero_down.bind(p))
	p.leveled_up.connect(_on_level_up.bind(p))
	p.bonus_picked.connect(_on_bonus.bind(p))
	if local:
		p.damaged.connect(_on_damaged)
	elif bot:
		var b = BOT_SCRIPT.new()
		b.hero = p
		b.leader = player
		p.add_child(b)
		if Net.online():
			p.net_peer = 100 + players.size()
	Meta.apply(p, meta_levels)   # upgrades kept between runs (meta.gd)
	return p

## How to choose a card, for the hints: the controller has no number keys
func _keys(n: int) -> String:
	return "D-pad and %s" % BINDS.pad_name(JOY_BUTTON_A) if using_pad else "Keys 1-%d" % n

## Test bots: run the game with  -- --bots=N  (N = 1 to 3) after Godot's own arguments
func _bot_count() -> int:
	if not DEV_TOOLS.enabled():   # (never in the public release)
		return 0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--bots="):
			return clampi(a.trim_prefix("--bots=").to_int(), 0, 3)
	return 0

## A hero went down. The run only ends when every hero is down; anyone still down gets back
## up when the round is cleared (_round_clear).
func _on_hero_down(p: Player) -> void:
	if Net.is_host() and is_remote(p) and p.net_peer > 1:   # (for their end screen)
		Net.event_to(p.net_peer, "extra", ["slain", [p.slain_by]])
	if not Player.living(get_tree()).is_empty():
		var lost := _pay_for_down(p)
		var costs := PackedStringArray()   # (how to get up is on the sign over you)
		var theirs := "%s is down!" % p.display_name()
		if lost > 0:
			costs.append("-%d coins" % lost)
		if p.shaken:
			costs.append("-%d%% XP until a round without falling" % roundi((1.0 - Player.SHAKEN_XP) * 100.0))
		if lost > 0:
			theirs += " Grab their %d coins" % lost
		var mine := "You're down!\n" + ("Be a rotling until a friend picks you up" if costs.is_empty() else ", ".join(costs))
		p._sfx("down", -1.0)
		if p.is_local:
			_banner_local(mine, 4.0)
		else:
			_banner_local(theirs, 2.5)
		if Net.is_host():   # the same news on joined players' screens
			var who := p.net_peer if is_remote(p) else 1
			if who > 1:
				Net.event_to(who, "banner", [mine, 4.0])
			Net.event_others(who, "banner", [theirs, 2.5])
		return
	_on_died()

# Going down late costs something (2026-12-30): from DROP_FROM a share of your coins lies where you fell, for whoever
# gets there before the round ends, and from SHAKEN_FROM you earn less experience until a whole round without going down.
const DROP_FROM := 5
const DROP_SHARE := 1.0 / 3.0
const SHAKEN_FROM := 10
## Host: hero p went down with friends still up. Returns the coins it cost.
func _pay_for_down(p: Player) -> int:
	if Net.is_client():
		return 0
	p.fell_in = round_num
	if round_num >= SHAKEN_FROM:
		p.shaken = true
	var n := floori(p.coins * DROP_SHARE)
	if round_num < DROP_FROM or n < 1:
		return 0
	p.coins -= n
	var bag := Pickup.new()
	bag.kind = "purse"
	bag.coins = n
	bag.owner_hero = p
	bag.whose = p.display_name()
	add_child(bag)
	var at := p.global_position + Vector3(0, 0.8, 0)
	for i in 8:   # beside the body, on the first side with nothing in the way
		var side := at + Vector3(1.2, 0, 0).rotated(Vector3.UP, i * TAU / 8.0)
		if _spot_is_clear(side, 0.4) and get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at, side, 1)).is_empty() \
				and not get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(side, side + Vector3(0, -2.0, 0), 1)).is_empty():   # (not over an edge)
			at = side
			break
	bag.global_position = at
	return n

## Host: someone walked into a dropped purse
func purse_taken(bag: Pickup, by: Player) -> void:
	by.coins += bag.coins
	by._sfx("coin", 0.0)
	Fx.popup(self, bag.global_position + Vector3(0, 0.8, 0), "+%d coins" % bag.coins, DungeonTheme.c("coin"), 52, 0.8)
	_banner("%s got the coins back" % by.display_name() if bag.owner_hero == by else "%s took %s's coins" % [by.display_name(), bag.whose], 2.5)

# ---- Spectating (co-op, 2026-12-19) ----
# Down while teammates fight on: your camera follows one of them until the round is cleared
# and you get back up. Space / A / a click moves on to the next teammate still standing.
var spectating: Player = null

func _update_spectate() -> void:
	var want: Player = null
	if player.is_dead and not game_over and not lings.holds_view():   # (you run about as a rotling unless you ask to watch: rotling.gd)
		var team := Player.living(get_tree())
		if not team.is_empty():
			want = spectating if spectating != null and is_instance_valid(spectating) and team.has(spectating) else team[0]
	if want != spectating:
		spectating = want
		player.spectate(want)

func _spectate_input(event: InputEvent) -> bool:
	if game_over or menus.is_open() or board.is_open():
		return false
	if lings.takes(event):
		return true
	if spectating == null:
		return false
	var next: bool = event.is_action_pressed("jump") or (event is InputEventMouseButton and event.pressed
		and event.button_index == MOUSE_BUTTON_LEFT and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED)
	if not next:
		return false
	var team := Player.living(get_tree())
	if team.size() > 1:
		spectating = team[(team.find(spectating) + 1) % team.size()]
		player.spectate(spectating)
	return true

## The hero the HUD's hero plate shows: yours, or the teammate you watch while you're down
func hud_hero() -> Player:
	return spectating if spectating != null and is_instance_valid(spectating) else player

## Bottom-of-screen box while you're down and watching (hud.gd show_spectate)
func _spectate_text() -> String:
	if game_over or not player.is_dead:
		return ""
	if spectating == null:
		return lings.hint()
	var line := spectating.display_name()
	if Player.living(get_tree()).size() > 1:
		line += "      %s: next" % (BINDS.label("jump") + ("" if using_pad else " or click"))
	line += "      %s: your rotling" % BINDS.label("interact")
	var need := player.revive_need()
	if player.revive_progress > 0.01:
		line = "Reviving you: %.1f / %d s" % [minf(player.revive_progress, need), roundi(need)]
	return line

# ---- Reviving teammates (co-op, 2026-12-20) ----
# Stand on a downed teammate to bring them back (the time is per hero: Player.revive_need,
# 5 s, then 10, 15... and one step quicker again after every round cleared), or press E on
# them to pay for it at once. The host decides; snapshots carry the progress to every screen.
# Anyone still down when a round is cleared gets back up anyway, as before.
const REVIVE_HP := 0.5              # health a revived hero comes back with (as at a round's end)
const REVIVE_DECAY := 0.5           # progress lost per second while nobody stands on the body
const REVIVE_COST_BASE := 10        # coins for an instant revive (E on the body)...
const REVIVE_COST_PER_ROUND := 3    # ...plus this per round reached

func revive_cost() -> int:
	return REVIVE_COST_BASE + REVIVE_COST_PER_ROUND * maxi(round_num, 1)

## Is hero p standing on downed hero d?
func _on_body(p: Player, d: Player) -> bool:
	var a := p.global_position
	var b := d.global_position
	return Vector2(a.x - b.x, a.z - b.z).length() < Player.REVIVE_RANGE and absf(a.y - b.y) < 2.0

## The downed teammate hero p is standing on (null: none)
func _downed_near(p: Player) -> Player:
	if p == null or p.is_dead or players.size() < 2:
		return null
	for d in players:
		if d != p and is_instance_valid(d) and d.is_dead and _on_body(p, d):
			return d
	return null

## Host, every frame: a downed hero with a teammate on them fills up; when full they're back
func _update_revives(delta: float) -> void:
	if players.size() < 2:
		return
	for d in players.duplicate():
		if not is_instance_valid(d) or not d.is_dead:
			continue
		var helped: Player = null
		for p in players:
			if p != d and is_instance_valid(p) and not p.is_dead and _on_body(p, d):
				helped = p
				rounds.reviving(p, delta)   # (everything near runs them down)
				break
		if helped != null:
			d.revive_progress += delta * lings.help(d)
			if d.revive_progress >= d.revive_need():
				helped.saves += 1
				_revive_hero(d, null)
		else:
			d.revive_progress = maxf(0.0, d.revive_progress - delta * REVIVE_DECAY)

## Host: d is back up (paid_by: who paid coins for it, null = stood on). The next one takes longer.
func _revive_hero(d: Player, paid_by: Player) -> void:
	if not d.is_dead or game_over:
		return
	d.revive(REVIVE_HP)
	d.revive_tier += 1
	if paid_by != null:
		paid_by.saves += 1
		_banner("%s is back up! %s paid" % [d.display_name(), paid_by.display_name()], 2.5)
	else:
		_banner("%s is back up!" % d.display_name(), 2.5)

## The hero to put things in front of (the hound chest): yours, or a teammate still standing
func _lead_hero() -> Player:
	if not player.is_dead:
		return player
	var team := Player.living(get_tree())
	return team[0] if not team.is_empty() else player

var _start_hold := 0.0   # seconds the right stick has been held in (controller: start the next round)
func _process(delta: float) -> void:
	_hold_ready(delta)
	if Net.is_client():   # joined: the host runs the rounds, the clock and the drops
		banner_t -= delta
		if banner_t <= 0.0 and _banner_on:
			_banner_on = false
			hud.show_banner("")
		_update_menu_hold(delta)
		_update_hud()
		return
	if not game_over:
		elapsed += delta
		Enemy.team_dmg = _team(TEAM_DMG)   # (heroes in the run right now: a joiner counts at once)
		_fit_team_hp()
		_update_day(delta)
		_check_pouches()
		_update_revives(delta)
		banner_t -= delta
		if banner_t <= 0.0 and _banner_on:
			_banner_on = false
			hud.show_banner("")
		if round_active:
			_round_secs += delta
			Player.THREAT.clock(_round_secs, round_kind == "boss" or big_no(round_num) > 0)
			_update_round(delta)
		else:
			intermission -= delta
			_check_ready()
			if intermission <= 0.0:
				_start_round()
	_update_menu_hold(delta)
	_update_hud()

# ---- Ready up (2026-12-26): between rounds R or Enter (controller: hold the right stick in) says you're ready.
# Alone the round starts at once; with friends when everyone is, after a short count so nobody is surprised.
const READY_COUNT := 3.0
func can_ready() -> bool:
	return not round_active and not game_over and intermission > 0.6 and not menus.is_open() and not menu.visible

func _hold_ready(delta: float) -> void:   # (held, so a bumped stick doesn't end the break)
	if using_pad and Input.is_action_pressed("start_now") and can_ready():
		var was := _start_hold
		_start_hold += delta
		if was <= 0.6 and _start_hold > 0.6:
			press_ready()
	else:
		_start_hold = 0.0

func press_ready() -> void:
	if not can_ready():
		return
	Sfx.play("pick")
	if Net.is_client():
		player.ready_up = not player.ready_up   # (shown at once; the host's word follows)
		Net.request("ready")
	else:
		ready_for(player)

## Host: hero p is ready (or not after all, as long as someone else isn't yet)
func ready_for(p: Player) -> void:
	if not round_active and not game_over:
		p.ready_up = not p.ready_up

## How many are ready, of how many who have to be (test bots don't)
func ready_count() -> Array:
	var them := players.filter(func(p): return is_instance_valid(p) and (p.is_local or p.net_peer < 100 or p.net_puppet))
	return [them.filter(func(p): return p.ready_up).size(), them.size()]

func _check_ready() -> void:
	var c := ready_count()
	if c[1] > 0 and c[0] >= c[1]:
		intermission = minf(intermission, READY_COUNT if c[1] > 1 else 0.5)

func _update_day(delta: float) -> void:
	clock += delta
	if clock >= DAY_LEN + NIGHT_LEN:
		clock -= DAY_LEN + NIGHT_LEN
		day_num += 1
	_apply_daylight()
	var night := clock >= DAY_LEN
	if night != is_night:
		is_night = night
		var w := scenery.weather.roll(night)
		if Net.is_host():
			Net.event_all("weather", [w])
		var line: String = {"Mist": "A mist rolls in.", "Dripping rain": "Water drips from the ceiling.",
			"Spore drift": "Spores drift up from the moss.", "Glowfall": "Glowing spores drift down."}.get(w, "")
		if night:
			line = ("An aurora ripples overhead. " + line).strip_edges()
		line = line.trim_suffix(".")
		if not (round_active and round_kind == "boss"):
			_banner(("NIGHT FALLS\nMore enemies, double coins" if night else "Dawn breaks"), 2.5)

## The light for the time of day (joined players call this with the host's clock)
func _apply_daylight() -> void:
	# daylight: 1 through the day, fades down at dusk, 0 at night, fades up before dawn
	var d := 1.0
	if clock >= DAY_LEN - DUSK_LEN and clock < DAY_LEN:
		d = (DAY_LEN - clock) / DUSK_LEN
	elif clock >= DAY_LEN:
		var into := clock - DAY_LEN
		d = 0.0 if into < NIGHT_LEN - DUSK_LEN else (into - (NIGHT_LEN - DUSK_LEN)) / DUSK_LEN
	d = smoothstep(0.0, 1.0, d)
	# the sky turns from teal to pink and gold through the afternoon, and starts teal again at dawn
	var eve := clampf((clock - SUNSET_FROM) / (DAY_LEN - DUSK_LEN - 10.0 - SUNSET_FROM), 0.0, 1.0)
	if clock >= DAY_LEN + NIGHT_LEN * 0.5:
		eve = 0.0
	scenery.set_sunset(eve)
	scenery.set_daylight(d)

## The weather, for the HUD ("" when it's clear)
func sky_text() -> String:
	var w := scenery.weather.current if scenery != null and scenery.weather != null else "Clear"
	return "" if w == "Clear" else w.to_upper()


func _round_count() -> int:
	var base := int(ROUND_BASE + round_num * ROUND_GROWTH)
	var n := base
	if round_kind == "hounds":
		n = int(base * 1.3 * float(crew(round_num)["count"]))
	elif round_kind == "boss":
		n = maxi(3, int(base * 0.3))   # only a few grunts so the boss is the main event
	elif round_kind == "swarm":
		n = base   # (small ones; the big packs come on top: rounds_extra.gd)
	if round_kind != "boss" and has_rule("elites", true):
		n = int(n * 0.7)
	if round_num == 1:
		n += 3   # (eight of them one by one was a slow start)
	return int(n * Player.THREAT.count_scale() * Player.THREAT.DEPTH.count() * (minf(_team(TEAM_COUNT), BOSS_ADDS_TEAM) if round_kind == "boss" else _team(TEAM_COUNT)))

## How much each enemy of this round pays out (coins, potions, pouches and experience)
func _set_loot() -> void:
	var n := float(players.size())
	var each := (LOOT_BASE + LOOT_GROWTH * round_num) * (1.3 if round_kind == "hounds" else (0.3 if round_kind == "boss" else 1.0))
	Enemy.loot = clampf(each * n / maxf(to_spawn, 1.0), 0.1, 1.0)
	# (a team misses some orbs: they count for heroes within Pickup.SHARE_XP_RANGE only, and kills pay a share)
	Player.xp_scale = clampf(each * minf(LATE_XP_MOST, 1.0 + LATE_XP * maxi(0, round_num - 9)) / (maxf(to_spawn, 1.0) * (1.0 if n < 2.0 else 0.85)), 0.05, 1.5)

## What you bought between runs and get as this one starts (meta.gd). Alone only, like the rest of it.
func _start_gifts() -> void:
	if Net.online() or not player.has_meta("meta_levels") or has_meta("gifts"):
		return
	set_meta("gifts", true)
	var lv: Dictionary = player.get_meta("meta_levels")
	player.set_meta("free_rerolls", int(lv.get("dice", 0)))
	set_meta("ware_price", 1.0 - 0.1 * int(lv.get("customer", 0)))
	player.revives += int(lv.get("stubborn", 0))

	if int(lv.get("heirloom", 0)) > 0:
		player.xp_needed = 3.0   # (2027-01-01: nothing is handed out before round 1 any more, the user's: level 2 comes sooner instead)

## The Rot King fell (on every screen). There is nothing to win: he pays spores, once a run, and it goes on
var king_slain := false
func king_fell() -> void:
	if king_slain:
		return
	king_slain = true
	if Net.is_host():
		Net.event_all("won")
	if not Net.is_client():   # (a joined screen hears the host's)
		Sfx.play("evolve")
	Meta.add_spores(Meta.KING_SPORES)
	feats.king_fell()

func _start_round() -> void:
	_merchant_leave()
	for p in players:
		p.ready_up = false
	round_num += 1
	Player.THREAT.round_num = round_num
	if round_num == 1:
		_start_gifts()
		if not Net.is_client():
			feats.run_starts()
	warn.round_starts()
	round_kind = _kind_of(round_num)
	var forced := dev_force_kind   # testing panel (dev_tools.gd)
	dev_force_kind = ""
	if forced != "":
		round_kind = "boss" if Enemy.BOSSES.has(forced) else forced
	if not Net.is_client() and (plan.get("round") != round_num or plan.get("kind") != round_kind):   # (round 1, or changed by hand)
		plan = _plan_round(round_num, round_kind)
	if not Net.is_client():
		rounds._tell("grown", [Player.THREAT.hp_scale(players), Player.THREAT.team_heat])
	to_spawn = _round_count()
	_set_loot()
	_round_team = _team(TEAM_COUNT)
	spawn_cd = 1.0
	round_active = true
	_round_secs = 0.0
	if round_num <= 1:
		Player.THREAT.fresh()
	_mini_pending = big_no(round_num) > 0
	_mini_due = 0
	if round_kind != "boss":
		warn.begins(round_num)
	match round_kind:
		"hounds":
			warn.coming("hounds", {"name": crew(round_num)["name"], "line": crew(round_num)["line"]})
			spawn_cd = warn.SECS
			if _mini_pending:   # (it comes with them)
				_mini_due = _mini_count()
		"boss":
			Sfx.play("voice_" + (forced if Enemy.BOSSES.has(forced) else boss_of(round_num)))
			for p in players:
				p.add_trauma(0.6)
			var who: String = forced if Enemy.BOSSES.has(forced) else boss_of(round_num)
			var bname := Enemy.boss_name(who)
			boss_title = bname
			boss = _spawn_enemy(who)
			Sfx.set_mood("king" if who == "king" else "boss")
		"swarm":
			rounds.swarm_round()
			spawn_cd = warn.SECS
		_:
			pass   # (a round begins without a sound: the user asked for that. The sign says it)
	if not round_ev.special():   # (one of those is enough: no new omen on top)
		_roll_omens()
	announce_omens()
	rounds.round_started()
	if round_kind == "boss":
		entrance.begin([boss], false)

# ---- Omens (2026-12-20; many more and stacked 2026-12-22) ----
# Things that change the fight for 1 or 2 rounds. Rolled by the host when a round starts, shown
# in a banner and in the list under the minimap (rounds_extra.gd), and sent to joined players
# (what touches your own hero or your screen is applied there). From STACK_FROM rounds bring
# two at once, never more (2026-12-24: it was up to three). Numbers are first guesses.
#   e_speed e_dmg h_speed h_dmg: times enemies' / heroes' speed and damage
#   stamina: times stamina coming back, frail: times damage heroes take, bond: share of a hit teammates feel
#   run: a rule rounds_extra.gd carries out       team: needs this many heroes
#   boss: also on boss rounds late in a run        curse: only from the Cursed shrine
const OMEN_FROM := 3          # not before this round
const OMEN_CHANCE := 0.4      # chance a round gets one, from OMEN_FROM...
const OMEN_PER_ROUND := 0.025 # ...growing this much a round...
const OMEN_CHANCE_MAX := 0.9  # ...up to this
const STACK_FROM := [0, 10]              # a second one from round 10...
const STACK_CHANCE := [1.0, 0.5]         # ...with this chance
const OMEN_BOSS_FROM := 20    # boss rounds can have one (marked "boss") from here
const GOOD_SHARE := 0.15      # share that help the heroes instead
const OMENS := {
	"Blood moon": {"desc": "Enemies are faster and hit harder", "e_speed": 1.2, "e_dmg": 1.3, "bad": true},
	"Frenzied rot": {"desc": "Enemies are much faster", "e_speed": 1.35, "bad": true},
	"Iron spores": {"desc": "Enemies hit much harder", "e_dmg": 1.5, "bad": true},
	"Spore bloom": {"desc": "Heroes are faster and hit harder", "h_speed": 1.15, "h_dmg": 1.3},
	"Hunter's wind": {"desc": "Heroes move much faster", "h_speed": 1.25},
	"Leaden air": {"desc": "Heroes are slowed", "h_speed": 0.82, "bad": true},
	"Withering": {"desc": "Heroes deal less damage", "h_dmg": 0.75, "bad": true},
	"Black fog": {"desc": "You can barely see", "run": "dark", "bad": true, "boss": true},
	"Bursting dead": {"desc": "The dead explode. Step off the circles", "run": "burst", "bad": true},
	"Blood bond": {"desc": "Heroes feel part of each other's wounds", "bond": 0.35, "team": 2, "bad": true, "boss": true},
	"Numb legs": {"desc": "Stamina comes back very slowly", "stamina": 0.3, "bad": true},
	"Quaking ground": {"desc": "The ground breaks open under you. Keep moving", "run": "quake", "bad": true, "boss": true},
	"Splitting rot": {"desc": "The dead split into small ones", "run": "split", "bad": true},
	"Restless dead": {"desc": "Some of the dead get up again", "run": "rise", "bad": true},
	"Champions": {"desc": "Every enemy is an elite", "run": "elites", "bad": true, "from": 6},
	"Swarming season": {"desc": "Swarm after swarm", "run": "swarms", "bad": true, "from": 4},
	"Firing line": {"desc": "Far more of them shoot", "run": "ranged", "bad": true, "from": 4},
	"Stampede": {"desc": "They all come at once", "run": "rush", "bad": true, "from": 4},
	# from the Cursed shrine (prototypes.gd)
	"Marked": {"desc": "They all hunt one of you. The mark moves on", "run": "mark", "curse": true, "bad": true},
	"Brittle bones": {"desc": "Heroes take 35% more damage", "frail": 1.35, "curse": true, "bad": true},
	"Gravebound": {"desc": "The dead get up again", "run": "rise", "curse": true, "bad": true},
	"Eye of the rot": {"desc": "It goes dark, and the ground hunts you", "run": "dark quake", "curse": true, "bad": true},
	"Hollow lungs": {"desc": "Stamina, abilities and moves come back slowly", "stamina": 0.4, "moves": 0.55, "run": "silence", "curse": true, "bad": true},
	"Rotten harvest": {"desc": "The dead explode and split", "run": "burst split", "curse": true, "bad": true},
}
var omens := {}         # this round's omens: name -> rounds it still lasts, counting this one
var omens_wait: Array = []   # those announced but not begun yet (round_warn.gd): no effect so far

## Is an omen running with this rule (OMENS "run")?
func has_rule(rule: String, waiting := false) -> bool:   # waiting: also those that haven't begun
	for n in omens:
		if n in omens_wait and not waiting:
			continue
		if rule in str(OMENS[n].get("run", "")).split(" "):
			return true
	return false

## The new omens planned for this round (_plan_round) join the ones still running
func _roll_omens() -> void:
	if Net.is_client():
		return
	var fresh := false
	for n in plan.get("omens", {}):
		if not omens.has(n) and players.size() >= int(OMENS[n].get("team", 1)):   # (a teammate may have left meanwhile)
			omens[n] = plan["omens"][n]
			fresh = true
	if fresh:
		set_omens(omens)

## New omens for round n: name -> rounds they last
func _pick_omens(n: int, kind: String) -> Dictionary:
	var got := {}
	if n < OMEN_FROM or (kind == "boss" and (n < OMEN_BOSS_FROM or big_of(n) == "king")):   # (the King is enough)
		return got
	for k in STACK_FROM.size():
		if omens.size() + got.size() > k:   # (one still running counts)
			continue
		var chance: float = minf(OMEN_CHANCE + OMEN_PER_ROUND * (n - OMEN_FROM), OMEN_CHANCE_MAX) if k == 0 else STACK_CHANCE[k]
		if n < STACK_FROM[k] or randf() > chance:
			break
		var good := randf() < GOOD_SHARE
		var pool := OMENS.keys().filter(func(m):
			var o: Dictionary = OMENS[m]
			return not omens.has(m) and not got.has(m) and not o.has("curse") and o.get("bad", false) != good and n >= int(o.get("from", 0)) \
				and players.size() >= int(o.get("team", 1)) and (kind != "boss" or o.get("boss", false)) \
				and not (kind == "swarm" and "swarms" in str(o.get("run", ""))))   # (swarms on a swarm round: the same thing twice)
		if pool.is_empty():
			break
		got[pool.pick_random()] = randi_range(1, 2)
	return got

# ---- What the next round brings ----
# Decided by the host the moment a round is cleared, so the break can show it (round_intro.gd):
# {round, kind, omens (new ones: name -> rounds), foe ({id, count}: who is shown)}
var plan := {}

func _kind_of(n: int) -> String:
	if big_no(n) > 0:
		return "boss" if Enemy.BOSSES.has(big_of(n)) else "hounds"
	return "swarm" if n == SWARM_FIRST or n > SWARM_FIRST and n % SWARM_EVERY == 0 else "normal"

## Who round n is about (BIG_ORDER), "" for most rounds
func big_of(n: int) -> String:
	return BIG_ORDER[(big_no(n) - 1) % BIG_ORDER.size()] if big_no(n) > 0 else ""

## The how manieth of the big rounds n is, 0: none of them
static func big_no(n: int) -> int:
	if n < BIG_FROM:
		return int(n == BIG_FIRST)
	return 2 + (n - BIG_FROM) / BIG_EVERY if (n - BIG_FROM) % BIG_EVERY == 0 else 0

## [id, round] of whoever big comes next, or is here now
func next_big() -> Array:
	var n: int = maxi(1, round_num + (0 if round_active else 1))
	while big_of(n) == "":
		n += 1
	return [big_of(n), n]

## Its name
func big_name(id: String) -> String:
	return Enemy.boss_name(id) if Enemy.BOSSES.has(id) else str(Enemy.Moves.MINIS[id]["name"])

## The boss of a boss round (one started by hand in any round: the next one due)
func boss_of(n: int) -> String:
	while not Enemy.BOSSES.has(big_of(n)):
		n += 1
	return big_of(n)

func _plan_round(n: int, kind: String) -> Dictionary:
	var quiet: bool = kind == "normal" and round_ev.event_of(n) != ""   # (rising rot or rockfall: that's enough)
	var fresh := {} if quiet else _pick_omens(n, kind)
	var foe := {}
	if kind == "boss":
		foe = {"id": boss_of(n), "count": 1}
	else:
		var count := _mini_count(n, kind) if big_no(n) > 0 else 0
		if count > 0:
			foe = {"id": _peek_mini(n), "count": count}
	return {"round": n, "kind": kind, "omens": fresh, "foe": foe}

## Every omen of this round goes on the card; each begins when its countdown ends
func announce_omens() -> void:
	if Net.is_client() or omens.is_empty():
		return
	omens_wait = omens.keys()
	set_omens(omens)
	for n in omens:
		var o: Dictionary = warn.omen_item(n)
		o["start"] = func():
			omens_wait.erase(n)
			set_omens(omens)
		warn.coming("omen:" + str(n), o)

## The omens running from now on (name -> rounds): sets the numbers everyone uses
func set_omens(list: Dictionary) -> void:
	omens = {}
	for n in list:
		if OMENS.has(n) and int(list[n]) > 0:
			omens[n] = int(list[n])
	omens_wait = omens_wait.filter(func(n): return omens.has(n))
	var on: Array = omens.keys().filter(func(n): return not n in omens_wait)
	var all := func(key: String) -> float:
		var v := 1.0
		for n in on:
			v *= float(OMENS[n].get(key, 1.0))
		return v
	Enemy.omen_speed = all.call("e_speed")
	Enemy.omen_dmg = all.call("e_dmg")
	Player.omen_speed = all.call("h_speed")
	Player.omen_dmg = all.call("h_dmg")
	Player.omen_stamina = all.call("stamina")
	Player.omen_frail = all.call("frail")
	Player.omen_moves = all.call("moves")
	Player.omen_bond = 0.0
	for n in on:
		Player.omen_bond = maxf(Player.omen_bond, float(OMENS[n].get("bond", 0.0)))
	if Net.is_host():
		Net.event_all("omens", [omens, omens_wait])

## A round was cleared: every omen has one round less to go
func _omen_round_done() -> void:
	if omens.is_empty() or Net.is_client():
		return
	for n in omens.keys():
		omens[n] -= 1
		if omens[n] <= 0:
			omens.erase(n)
	omens_wait = omens.keys()   # (the rest rest during the break, and are announced again)
	set_omens(omens)

## Safety net: one enemy caught somewhere (a crack in the cliffs, a hole) must never keep a round
## from ending. If it hasn't got 2 m from the same spot in 12 s with every hero far off, or at the
## end of a round has been far from everyone for 40 s, it comes up near a hero instead.
var _rescue_t := 0.0
func _rescue_stuck(delta: float) -> void:
	_rescue_t += delta
	if _rescue_t < 1.0:
		return
	_rescue_t = 0.0
	for e in get_tree().get_nodes_in_group("enemies"):
		var h := Player.nearest_living(get_tree(), e.global_position)
		if h == null or e.dead or e.kind == "lantern" or e.variant == "thief":
			continue
		var at: Vector3 = e.global_position
		var info: Array = e.get_meta("stuck", [at, 0.0, 0.0])   # where, seconds there, seconds far off
		var far := at.distance_to(h.global_position)
		var still: float = info[1] + 1.0 if far > 10.0 and at.distance_to(info[0]) < 2.0 else 0.0
		var away: float = info[2] + 1.0 if far > 14.0 and to_spawn <= 0 else 0.0
		if still >= 12.0 and e.kind in ["spitter", "shaman", "sniper", "mortar", "spinner", "spitfly", "ray"] and h._can_see(e):
			still = 0.0   # (they stand off and shoot)
		if still >= 12.0 or away >= 40.0 or at.y < -11.0:   # (fell through the world: the tunnels' floor is at -8.5)
			var big: bool = e.is_boss() or e.rank == 2
			for attempt in 30:
				var ang := randf() * TAU
				var r := randf_range(13.0, 20.0)
				var p := Vector3(clampf(h.global_position.x + cos(ang) * r, -Scenery.FLOOR + 5.0, Scenery.FLOOR - 5.0), 0.3,
					clampf(h.global_position.z + sin(ang) * r, -Scenery.FLOOR + 5.0, Scenery.FLOOR - 5.0))
				if _spot_is_clear(p, 2.6 if big else 1.2) and _room_to_stand(p, big) and _clear_of_heroes(p, 9.0):
					Fx.burst(self, p, DungeonTheme.c("floor_a"), 14, 4.0, 0.12)
					e.global_position = p + Vector3(0, 2.0 if e.flyer() else 0.0, 0)
					e.velocity = Vector3.ZERO
					e.reset_physics_interpolation()
					at = e.global_position
					still = 0.0
					away = 0.0
					break
		e.set_meta("stuck", [info[0] if still > 0.0 else at, still, away])

func _update_round(delta: float) -> void:
	_rescue_stuck(delta)
	var alive := get_tree().get_node_count_in_group("enemies")
	if round_ev.grace():   # rot or rocks on their way: time to get clear first
		return
	var t: float = _team(TEAM_COUNT)
	if t != _round_team:   # someone joined or left mid-round: the rest of the round follows
		to_spawn = maxi(0, roundi(to_spawn * t / _round_team))
		_round_team = t
	spawn_cd -= delta
	if _mini_due > 0 and round_kind != "boss" and rounds.t > warn.SECS:
		_spawn_mini(_mini_due)
	if to_spawn > 0 and spawn_cd <= 0.0 and alive < _alive_cap():
		if _spawn_enemy(rounds.swarm_kind if round_kind == "swarm" else (_crew_kind() if round_kind == "hounds" else _pick_normal_kind()), 0, Vector3.INF, "swarm" if round_kind == "swarm" else "") != null:
			to_spawn -= 1
			spawn_cd = _spawn_interval()
		else:   # no room anywhere just now: try again shortly (it used to be lost)
			spawn_cd = 0.25
	if round_kind == "boss":
		if boss == null or not is_instance_valid(boss) or boss.dead:
			_round_clear()
		elif _mini_pending and boss.hp < boss.max_hp * MINI_AT_BOSS_HP:
			_spawn_mini()
	elif to_spawn == 0 and alive == 0 and _mini_due == 0 and not rounds.busy() and not round_ev.busy():
		_round_clear()

var _round_team := 1.0   # TEAM_COUNT when this round's count was set

var _mini_due := 0       # mini bosses still to come this round (off boss and hound rounds)
var _mini_bag: Array = []
var _led := 0            # the last round whose own mini boss (BIG_ORDER) has come
func _peek_mini(n: int) -> String:   # who comes next
	if _led != n and Enemy.Moves.MINIS.has(big_of(n)):
		return big_of(n)
	if _mini_bag.is_empty():
		_mini_bag = Enemy.Moves.MINIS.keys().filter(func(id): return not id in BIG_ORDER)   # (those have rounds of their own)
		_mini_bag.shuffle()
	return _mini_bag.back()

var guest := ""          # a mini boss that comes as well, off its own round (round_events.gd)
func _next_mini() -> String:
	if guest != "":
		return guest
	var id := _peek_mini(round_num)
	if id == big_of(round_num):
		_led = round_num
	else:
		_mini_bag.pop_back()
	return id

## How many mini bosses come together now
func _mini_count(num := round_num, kind := round_kind) -> int:
	var n: int = _team(MINI_TOGETHER) if kind != "boss" else 1   # (its boss is trouble enough)
	for r in MINI_MORE_AT:
		if num >= r:
			n += 1
	return mini(n, MINI_MAX)

## The round's mini bosses (big_no). Off a boss round, the first gets the boss health bar.
func _spawn_mini(count: int = 0) -> void:
	var planned := _mini_pending   # the one every 5th round pays (the balance counts on it); extra ones only a few coins
	_mini_pending = false
	_mini_due = 0
	if count <= 0:
		count = _mini_count()
	var names: Array = []
	var came: Array = []
	var first: Enemy = null
	for i in count:
		var id := _next_mini()
		var e := _spawn_enemy(Enemy.Moves.MINIS[id]["kind"], 2, Vector3.INF, id)
		if e == null:
			continue
		if count > 1:
			e.hp *= MINI_SHARE_HP
			e.max_hp = e.hp
		e.pays = planned and first == null
		e.title = Enemy.Moves.MINIS[id]["name"]
		names.append(e.title)
		came.append(e)
		if first == null:
			first = e
	if first == null:
		return
	warn.done("mini")
	var who: String = " and ".join(names)
	Sfx.play("roar_beast", -4.0)
	for p in players:
		p.add_trauma(0.3)
	if round_kind == "boss":
		_banner("%s %s the call!" % [who.to_upper(), "answers" if names.size() == 1 else "answer"], 3.0)
	else:
		boss = first
		boss_title = first.title
	entrance.begin(came, true)

## Who comes with the round's own mini boss (round_kind "hounds"). They all brought nothing but crawlers
## (2026-12-30): rounds 5, 10 and 15 were the same round with another leader
const CREW := {
	"alpha": {"name": "CAVE CRAWLERS", "line": "Kill their leader for a chest", "next": "Fast, and a mini boss leads them", "count": 1.0, "mix": [["hound", 1.0]]},
	"matron": {"name": "THE BROOD", "line": "Kill their leader for a chest", "next": "They fly, spit and burst for their mother", "count": 0.65, "mix": [["bug", 0.65], ["bloater", 0.25], ["spitter", 0.1]]},
	"maw": {"name": "THE DIGGERS", "line": "Kill their leader for a chest", "next": "They come up under your feet", "count": 0.8, "mix": [["burrower", 0.4], ["grunt", 0.6]]},
}
func crew(n: int) -> Dictionary:
	return CREW.get(big_of(n), CREW["alpha"])
func _crew_kind() -> String:
	var r := randf()
	for k: Array in crew(round_num)["mix"]:
		r -= float(k[1])
		if r < 0.0:
			return k[0]
	return "hound"

# Mix of enemies in normal rounds (and the grunts that come with a boss)
func _pick_normal_kind() -> String:
	if has_rule("ranged") and randf() < 0.45:
		var able := ["spitter"] + RANGED.keys().filter(func(k): return round_num >= RANGED[k][0])
		return able.pick_random()
	var r := randf()
	if round_num >= BUG_FROM and randf() < BUG_CHANCE * (NIGHT_BUG_MULT if is_night else 1.0):
		return "bug"
	if round_num >= LATE_HOUND_FROM and randf() < minf(LATE_HOUND * (round_num - LATE_HOUND_FROM + 1), LATE_HOUND_MAX):
		return "hound"   # late game: fast ones mixed in, so running in circles doesn't save you
	if round_num >= SHAMAN_FROM and randf() < SHAMAN_CHANCE \
			and get_tree().get_nodes_in_group("enemies").filter(func(e): return e.kind == "shaman").size() < SHAMAN_MAX:
		return "shaman"
	for k: String in RANGED:
		var rg: Array = RANGED[k]
		if k == "sniper" and _sniper_pack > 0:
			_sniper_pack -= 1
			return k
		if round_num >= rg[0] and randf() < rg[1] * (1.0 + (SNIPER_MORE * (round_num - rg[0]) if k == "sniper" else 0.0)):
			var most: int = rg[2] + players.size() - 1 + ((round_num - int(rg[0])) / SNIPER_STEP if k == "sniper" else 0)
			var here := get_tree().get_nodes_in_group("enemies").filter(func(e): return e.kind == k).size()
			if here < most:
				if k == "sniper":   # (they come two to four together, the user's, 2027-01-01)
					_sniper_pack = mini(most - here, randi_range(2, clampi(2 + (round_num - int(rg[0])) / 5, 2, 4))) - 1
				return k
	if round_num >= BURROWER_FROM and randf() < BURROWER_CHANCE:
		return "burrower"
	var late_mix := minf(LATE_MIX * _late_rounds(), LATE_MIX_MAX)
	if round_num >= BLOATER_FROM and r < BLOATER_CHANCE + late_mix:
		return "bloater"
	if round_num >= SPITTER_FROM and r < BLOATER_CHANCE + SPITTER_CHANCE + late_mix * 2.0:
		return "spitter"
	return "grunt"

const SNIPER_MORE := 0.05      # likelier by this share each round...
const SNIPER_STEP := 4         # ...and one more at once every so many rounds
var _sniper_pack := 0          # still to come right after the first one

func _alive_cap() -> int:
	var t: float = _team(TEAM_COUNT) * Player.THREAT.crowd_scale() * deep.crowd()
	if has_rule("rush"):
		return CROWD_CAP
	if round_kind == "swarm":
		return mini(int((26 + round_num * 3.0) * t), CROWD_CAP)
	if round_kind == "hounds":
		return int((16 + round_num) * t)
	if round_kind == "boss":
		return int((4 + round_num * 0.2) * minf(t, BOSS_ADDS_TEAM)) + 1   # boss counts as one
	return mini(int((8 + round_num * 2.0) * minf(t, 2.2 * Player.THREAT.crowd_scale())), CROWD_CAP)   # (2026-12-20: was 6 + 2 a round; first: 6 + round_num, up to 30)

func _spawn_interval() -> float:
	var g: float = _team(TEAM_GAP) * Player.THREAT.pace_scale() * deep.pace()
	if has_rule("rush"):
		g *= 0.35
	if round_kind == "swarm":
		return 0.12 * g
	if round_kind == "hounds":
		return 0.7 * g
	if round_kind == "boss":
		return 5.0 * maxf(g, 0.4)
	var gap_floor := maxf(SPAWN_GAP_FLOOR - LATE_GAP * _late_rounds(), SPAWN_GAP_LATE_MIN)
	if round_num < 4:
		g *= 0.5 + round_num * 0.1   # (the first rounds get going right away)
	return maxf(gap_floor, 1.5 - round_num * 0.06) * (NIGHT_SPAWN_MULT if is_night else 1.0) * g

const REST_HEAL := 0.28   # share of full health back when a round is cleared
var _round_secs := 0.0
func _round_clear() -> void:
	round_active = false
	if not Net.is_client():
		Player.THREAT.cleared(_round_secs, round_kind == "boss" or big_no(round_num) > 0)
	Sfx.set_mood("run")
	intermission = _break_secs()
	if _merchant_due() and not Net.is_client():
		_spawn_merchant(3.0)
	Sfx.play("round_clear")
	_omen_round_done()
	if not Net.is_client():
		plan = _plan_round(round_num + 1, _kind_of(round_num + 1))
	warn.round_over()
	if not Net.is_client() and _kind_of(round_num + 1) == "hounds":
		warn.next("kind", {"name": crew(round_num + 1)["name"], "line": crew(round_num + 1)["next"]})
	round_ev.news()
	for p in get_tree().get_nodes_in_group("pickups"):
		if p.kind == "purse":   # (nobody came for it)
			p.queue_free()
			continue
		p.attracted = true   # leftover loot flies to you
	for p in players:   # heroes who went down get back up
		if p.is_dead:
			p.revive(0.5)
		else:   # a breather, so one bad round doesn't doom the next (2026-12-23)
			p.hp = minf(p.max_hp, p.hp + p.max_hp * REST_HEAL)
		if p.fell_in < round_num:
			p.shaken = false
		p.revive_tier = maxi(0, p.revive_tier - 1)   # and the next stand-on revive is one step quicker (never under 5 s)
		p.revive_progress = 0.0
	if round_kind == "boss":
		for e in get_tree().get_nodes_in_group("enemies"):
			e.vanish()   # leftover grunts vanish with their boss
		var king: bool = boss_title == Enemy.boss_name("king")
		warn.cleared("%s DEFEATED%s" % [boss_title.to_upper(), "  +%d SPORES" % Meta.KING_SPORES if king and not king_slain else ""])
		if king:
			king_fell()
	elif round_kind == "hounds":
		var lead := _lead_hero()
		_spawn_pickup("chest", lead.global_position + Basis(Vector3.UP, lead.yaw) * Vector3(0, 1.2, -3.0))
		warn.cleared("GRAB THE CHEST")
	else:
		warn.cleared("CLEARED")

func _spawn_pickup(kind: String, pos: Vector3) -> void:
	var p := Pickup.new()
	p.kind = kind
	add_child(p)   # (it flies to the nearest hero by itself)
	p.global_position = pos

func _spot_is_clear(pos: Vector3, margin: float = 1.2) -> bool:
	var x := pos.x
	var z := pos.z
	for b: Vector3 in scenery.blockers:
		var r := b.z + margin
		if absf(x - b.x) < r and absf(z - b.y) < r and Vector2(x - b.x, z - b.y).length() < r:
			return false
	return true

## No log, rock or ruin right where it would stand (the blockers list only has the big things;
## a boss could come in wedged against the cliff and never move)
func _room_to_stand(pos: Vector3, big: bool) -> bool:
	var grid = NavGrid.current
	return grid == null or not grid.is_solid(grid.cell_of(pos), big)

## x = health, y = speed, z = damage multipliers for an enemy spawned now
func _difficulty(boss_kind: bool) -> Vector3:
	var r := float(round_num)
	var late := float(_late_rounds())
	# (2026-12-22: one smooth climb. The run stays on one map, so the jumps every 20 rounds are gone)
	var hp := 1.0 + HP_PER_ROUND * r + LATE_HP * late
	if boss_kind:
		hp = 1.0 + LATE_BOSS_HP * late   # boss health already grows per round (BOSS_HP_PER_ROUND)
	var spd_cap := minf(SPEED_ROUND_CAP + LATE_SPEED * late, LATE_SPEED_MAX)
	var spd := minf(1.0 + SPEED_PER_ROUND * r, spd_cap)
	var dmg := DMG_START + DMG_PER_ROUND * r + LATE_DMG * late
	return Vector3(hp, spd, dmg)

# Co-op: more heroes, more enemies that hit harder (2026-12-20: health no longer scales with
# the team). Index = heroes in the run - 1, read when used, so a player who joins mid-run
# counts from then on. Solo is 1.0 everywhere. First guesses.
# 2026-12-22 (balance): friends were a lot stronger than the enemies they brought along. The gap
# now shrinks as fast as the count grows (a round takes as long as alone), and health is back.
const TEAM_COUNT := [1.0, 1.7, 2.3, 2.8]   # enemies per round and alive at once
const TEAM_GAP := [1.0, 0.6, 0.45, 0.37]   # gap between spawns, smaller = faster
const TEAM_DMG := [1.0, 1.08, 1.15, 1.22]   # enemy damage (bosses too), as they hit (enemy.gd team_dmg)
const TEAM_HP := [1.0, 1.2, 1.35, 1.5]     # health of ordinary enemies and elites
# Bosses and mini bosses follow the team during the fight too, when someone joins or leaves
# (_fit_team_hp). What they do differently with more heroes: mini_moves.gd.
const BOSS_ADDS_TEAM := 1.8                # ordinary enemies with a boss: never more than this for a team (they soak up the shots)
const BOSS_TEAM_HP := [1.0, 1.7, 2.35, 3.0] # health of bosses...
const MINI_TEAM_HP := [1.0, 1.55, 2.05, 2.5] # ...and mini bosses
var _hp_team := 1
func _fit_team_hp() -> void:
	var n := players.size()
	if n == _hp_team:
		return
	var was := _hp_team
	_hp_team = n
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.is_boss() or e.rank == 2:
			var table: Array = BOSS_TEAM_HP if e.is_boss() else MINI_TEAM_HP
			var k: float = _team(table) / table[clampi(was, 1, table.size()) - 1]
			e.max_hp *= k
			e.hp *= k
func _team(table: Array) -> float:
	return table[clampi(players.size(), 1, table.size()) - 1]

## No hero standing within dist of pos (heroes who are down don't count)
func _clear_of_heroes(pos: Vector3, dist: float) -> bool:
	for p in Player.living(get_tree()):
		if pos.distance_to(p.global_position) < dist:
			return false
	return true

const SPAWN_AHEAD := 0.6   # share of spawns that come in ahead of a hero who is running
## Share of this round's spawns that come as elites, and of the others that carry a modifier
func _elite_share() -> float:
	return clampf(ELITE_CHANCE * (round_num - ELITE_FROM + 1), 0.0, ELITE_CHANCE_MAX)
func _mod_share() -> float:
	var el := _elite_share()
	return maxf(0.0, minf(MOD_CHANCE + MOD_CHANCE_STEP * (round_num - MOD_FROM), BUFFED_MAX) - el) / (1.0 - el)

## rank: 0 a normal spawn (may come as an elite late on), 2 a mini boss (_spawn_mini)
## at: exactly here (else it finds a place); variant: Enemy.variant
## A mini boss's health this round (a thief has a share of it: prototypes.gd)
func mini_health() -> float:
	return (MINI_HP_BASE + MINI_HP_PER_ROUND * round_num) * Player.THREAT.boss_scale(players) * _difficulty(false).x * _team(MINI_TEAM_HP)

func _spawn_enemy(kind: String, rank: int = 0, at: Vector3 = Vector3.INF, variant: String = "") -> Enemy:
	if round_ev != null and variant == "":
		kind = round_ev.swap_kind(kind, rank)
	var pos := at if at != Vector3.INF else Vector3.ZERO
	var ok := at != Vector3.INF
	var big := Enemy.BOSSES.has(kind) or rank == 2
	var dist_min := 18.0 if big else 22.0
	# ground spawns come in round one hero picked at random (round you, when you're alone)
	var team := Player.living(get_tree())
	var who: Player = team.pick_random() if not team.is_empty() else player
	var anchor: Vector3 = who.global_position
	# a hero on the run meets most of them head-on: wide laps used to leave every spawn behind
	var run: Vector3 = Enemy.run_ahead(who)
	var ahead: bool = not big and run != Vector3.ZERO and randf() < SPAWN_AHEAD
	if not ok and not big and deep.takes(who, kind):   # (down in the tunnels they come at you through the tunnels)
		pos = deep.spot(anchor)
		ok = pos != Vector3.INF
	for attempt in (0 if ok else 20):   # keep trying until the spot isn't inside a pillar
		var ang := randf() * TAU
		if ahead and attempt < 12:
			ang = atan2(run.z, run.x) + randf_range(-0.6, 0.6)
		var r := randf_range(dist_min, dist_min + 8.0)
		pos = Vector3(anchor.x, 0.0, anchor.z) + Vector3(cos(ang) * r, 0.3, sin(ang) * r)
		# ground floor only: the ring band (FLOOR..ARENA) is solid rock down here
		pos.x = clampf(pos.x, -Scenery.FLOOR + 3.0, Scenery.FLOOR - 3.0)
		pos.z = clampf(pos.z, -Scenery.FLOOR + 3.0, Scenery.FLOOR - 3.0)
		if _room_to_stand(pos, big) and _clear_of_heroes(pos, dist_min * 0.6) and _spot_is_clear(pos, 2.6 if big else 1.2):   # a boss is 3 m across
			ok = true
			break
	if not ok and not big:
		return null
	if not ok:   # a boss must come: search the whole floor for room (it used to appear at the
		# last random spot tried, which could be inside a pillar)
		for attempt in 200:
			var p2 := Vector3(randf_range(-Scenery.FLOOR + 5.0, Scenery.FLOOR - 5.0), 0.3, randf_range(-Scenery.FLOOR + 5.0, Scenery.FLOOR - 5.0))
			if _room_to_stand(p2, true) and _clear_of_heroes(p2, 12.0) and _spot_is_clear(p2, 2.6):
				pos = p2
				break
	var e := Enemy.new()
	e.kind = kind
	e.variant = variant
	e.target = Player.nearest_living(get_tree(), pos)
	match kind:   # (top speeds rise slowly late in a run: _speed_cap)
		"hound":
			e.hp = 1.0 + round_num * 0.15
			e.speed = minf(7.5 + round_num * 0.1, _speed_cap(10.0))
		"boss", "boss2", "boss3", "king":   # (enemy.gd BOSSES)
			e.hp = (BOSS_HP_BASE + BOSS_HP_PER_ROUND * round_num) * float(Enemy.BOSSES[kind]["hp"])
			e.speed = Enemy.BOSSES[kind]["speed"]
		"spitter":
			e.hp = 2.0 + round_num * 0.35
			e.speed = minf(3.9 + round_num * 0.09, _speed_cap(5.6))   # (2026-12-21: was 3.2 + 0.08, up to 5)
			e.lead = clampf(SPIT_LEAD * _late_rounds(), 0.0, SPIT_LEAD_MAX)
		"burrower":
			e.hp = 3.5 + round_num * 0.5
			e.speed = minf(3.3 + round_num * 0.08, _speed_cap(5.0))
		"shaman":
			e.hp = 2.2 + round_num * 0.3
			e.speed = minf(3.0 + round_num * 0.05, _speed_cap(4.2))
		"sniper":
			e.hp = 2.0 + round_num * 0.3
			e.speed = minf(3.2 + round_num * 0.05, _speed_cap(4.4))
		"mortar":
			e.hp = 4.5 + round_num * 0.5
			e.speed = minf(2.2 + round_num * 0.04, _speed_cap(3.2))
		"spinner":
			e.hp = 3.5 + round_num * 0.45
			e.speed = minf(3.2 + round_num * 0.06, _speed_cap(4.6))
		"spitfly":
			e.hp = 2.2 + round_num * 0.3
			e.speed = minf(4.2 + round_num * 0.06, _speed_cap(6.0))
		"ray":
			e.hp = 3.0 + round_num * 0.38
			e.speed = minf(6.2 + round_num * 0.06, _speed_cap(7.8))
		"bloater":
			e.hp = 5.0 + round_num * 0.6
			e.speed = minf(2.4 + round_num * 0.05, _speed_cap(3.5))
		"bug":
			e.hp = 1.5 + round_num * 0.25
			e.speed = minf(4.8 + round_num * 0.07, _speed_cap(6.8))   # (2026-12-19: was 5.5 + 0.08 a round, up to 8)
		_:
			e.hp = 3.0 + round_num * 0.5
			e.speed = minf(3.0 + round_num * 0.12, _speed_cap(6.0))
	var dif := _difficulty(big)
	var answer: float = Player.THREAT.hp_scale(players)   # (threat.gd: they grow with a build that runs away)
	if big or rank == 2:
		answer = Player.THREAT.boss_scale(players)
	e.hp *= answer * dif.x * (1.0 if rank == 2 else _team(BOSS_TEAM_HP if big else TEAM_HP))
	e.speed *= dif.y * Player.THREAT.DEPTH.speed()
	e.hp *= Player.THREAT.DEPTH.boss() if big and rank != 2 else 1.0
	e.power = dif.z * (BOSS_POWER if big and rank != 2 else 1.0)
	if round_ev != null and round_ev.airborne() and rank == 0 and variant == "":
		e.power *= round_ev.AIR_POWER   # (they come from everywhere at once, and the floor is gone)
	if rank == 2:   # mini boss: its own health, a little faster or slower, harder hits
		e.rank = 2
		e.hp = (MINI_HP_BASE + MINI_HP_PER_ROUND * round_num) * answer * dif.x * _team(MINI_TEAM_HP) * float(Enemy.Moves.MINIS.get(variant, {}).get("hp", 1.0))
		e.speed *= float(MINI_SPEED.get(kind, 1.0))
		e.power *= MINI_DMG
	elif variant == "swarm":
		e.hp *= rounds.SWARM_HP
		e.speed *= rounds.SWARM_SPEED.get(kind, 1.0)
		e.power *= rounds.SWARM_POWER * clampf(0.65 + 0.06 * (round_num - 4), 0.65, 1.0)   # (all of it from round 10)
	elif not big and variant == "" and (rank == 1 or has_rule("elites") or randf() < _elite_share()):
		e.rank = 1
		e.affix = Enemy.AFFIXES.keys().pick_random()
		e.hp *= ELITE_HP
		e.speed *= ELITE_SPEED
		e.power *= ELITE_DMG
	elif not big and kind != "lantern" and variant != "thief" and round_num >= MOD_FROM and randf() < _mod_share():
		e.affix = Enemy.AFFIXES.keys().pick_random()
		e.hp *= MOD_HP
	add_child(e)
	if e.flyer():
		pos.y = Enemy.BUG_ALT + randf_range(0.0, 1.5)
	e.global_position = pos
	Fx.burst(self, pos + Vector3(0, 0.5, 0), DungeonTheme.c("hit"), 16 if big else 10, 4.0)
	return e

# ---------------- HUD ----------------
var _banner_on := false
## A message across the top of the screen. Hosting, the joined players see it too.
func _banner(text: String, secs: float) -> void:
	_banner_local(text, secs)
	if Net.is_host():
		Net.event_all("banner", [text, secs])

## Only on this screen
func _banner_local(text: String, secs: float) -> void:
	if hud != null:
		hud.show_banner(text.replace("{key}", BINDS.label("interact")).replace("{start}", ("hold " if using_pad else "") + BINDS.label("start_now")))   # (each screen says its own button)
		_banner_on = text != ""
	banner_t = secs

func _build_hud() -> void:
	hud = GameHud.new()
	add_child(hud)
	hud.build()
	center_label = hud.center_label
	flash = hud.flash
	menu = hud.menu
	prompt_label = hud.prompt_label

func _update_hud() -> void:
	_update_spectate()
	var pr := "" if (game_over or menu.visible) else _current_prompt()
	prompt_label.key = BINDS.label("interact")
	prompt_label.text = pr
	prompt_label.visible = pr != ""
	hud.show_spectate(_spectate_text())
	var tags: bool = (spectating != null or lings.out()) and not game_over   # spectating: name and health over the heroes still up
	var coop := players.size() > 1 and not game_over
	var cost := revive_cost()
	for p in players:
		if is_instance_valid(p):
			p.update_overlay(tags and p != player, coop, cost, Net.online() and p != player)
	hud.refresh(self)

func _on_damaged() -> void:
	hud.struck()   # (a red edge, strongest where it came from)

## Quitting a run pays out too: spores for the rounds you cleared and your kills. Once per run.
var _run_paid := false
func quit_reward() -> int:
	if game_over or _run_paid or menus == null or menus.on_title:
		return 0
	return Meta.reward(maxi(0, round_num - 1 if round_active else round_num), player.kills)

## Joined, and already paid for part of this run when you left it before
func _paid_before() -> Dictionary:
	var was: Dictionary = Engine.get_meta("coop_paid", {})
	return was if Net.is_client() and was.get("seed", -1) == map_seed else {}

func quit_payout() -> void:
	if game_over or _run_paid or menus == null or menus.on_title:
		return
	var earned := quit_reward()
	_run_paid = true
	if earned <= 0:
		return
	var was := _paid_before()
	earned = maxi(0, earned - int(was.get("spores", 0)))
	Meta.add_spores(earned)
	Heroes.record_run(round_num, maxi(0, player.kills - int(was.get("kills", 0))),
		maxi(0, player.bosses_killed - int(was.get("bosses", 0))), maxi(0, player.coins - int(was.get("coins", 0))))
	if Net.is_client():   # you can come back to this run: what was paid now is not paid again
		Engine.set_meta("coop_paid", {"seed": map_seed, "spores": earned + int(was.get("spores", 0)),
			"kills": player.kills, "bosses": player.bosses_killed, "coins": player.coins})
	var run := {"round": round_num, "kills": player.kills, "level": player.level,
		"time": int(elapsed), "look": DungeonTheme.s("title"), "won": king_slain}
	HighScores.submit(run)
	Heroes.record_best(player.hero_id, run)

func _on_died() -> void:
	game_over = true
	Net.rest()
	if quick_pick:
		quick_pick = false
		hud.hide_quick()
	if Net.is_host():   # everyone's run ends (each player keeps their own scores and spores)
		Net.event_all("over")
	if not Net.is_client():   # (a joined screen hears the host's)
		Sfx.play("game_over")
		Sfx.set_mood("over")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_run_paid = true
	var t := int(elapsed)
	var place := HighScores.submit({"round": round_num, "kills": player.kills, "level": player.level,
		"time": t, "look": DungeonTheme.s("title"), "won": king_slain})
	var was := _paid_before()
	Heroes.record_run(round_num, maxi(0, player.kills - int(was.get("kills", 0))),
		maxi(0, player.bosses_killed - int(was.get("bosses", 0))), maxi(0, player.coins - int(was.get("coins", 0))))
	Heroes.record_best(player.hero_id, {"round": round_num, "kills": player.kills, "level": player.level,
		"time": t, "look": DungeonTheme.s("title"), "won": king_slain})   # this hero's best (shown on the Play solo screen)
	var earned := maxi(0, Meta.reward(round_num, player.kills) - int(was.get("spores", 0)))
	Meta.add_spores(earned)
	_banner_local("", 0.0)
	# the end-of-run screen (run_end.gd)
	var screen := RunEnd.new()
	screen.accent = hud.MOSS
	screen.gold = DungeonTheme.c("coin")
	screen.bold = hud.bold
	var over := CanvasLayer.new()   # (its own layer: the HUD goes away behind it)
	over.layer = hud.layer + 1
	add_child(over)
	over.add_child(screen)
	create_tween().tween_property(hud.root, "modulate:a", 0.0, 0.4).set_delay(0.5)
	screen.play_again.connect(func():
		if Net.is_client():   # the host starts the next run; it loads here on its own
			_banner_local("Waiting for the host to start the next run...", 600.0)
			return
		Engine.set_meta("skip_title", true)
		Engine.time_scale = 1.0
		get_tree().reload_current_scene())
	screen.to_title.connect(func(): menus._reload(true))
	screen.team = players.size() > 1
	if screen.team:   # everyone's cards, over the end screen
		board.reparent(over, false)
		screen.to_board.connect(func(): board.pin())
	screen.to_heroes.connect(func():
		Engine.set_meta("open_heroes", true)   # (menus.gd show_title)
		menus._reload(true))
	screen.to_upgrades.connect(func():
		Engine.set_meta("open_upgrades", true)   # (menus.gd show_title)
		menus._reload(true))
	var hd := player.hero
	screen.show_run({"lose": DungeonTheme.s("lose"), "hero": player.hero_name,
		"col": hd.get("color", hud.MOSS), "slain": player.slain_by, "picks": proto.picks_list(player), "next": Meta.next_goal(),
		"feats": feats.earned, "near": feats.nearest(), "depth": Player.THREAT.DEPTH.now,
		"look": {"look": Heroes.look(player.hero_id), "weapon": hd["weapon"], "hat": hd.get("hat", Color(0, 0, 0, 0)), "gear": hd.get("gear", {})} if hd.has("weapon") else {},
		"round": round_num, "kills": player.kills, "level": player.level, "time": t, "bosses": player.bosses_killed,
		"place": place, "spores": earned + feats.earned_spores, "spores_total": Meta.spores(), "banked": player.coins,
		"purse": Heroes.coin_purse(), "scores": HighScores.top()})

## Last input came from a controller? (prompts then name controller buttons; menus.gd watches, also while paused)
var using_pad: bool:
	get: return BINDS.pad
	set(v): BINDS.pad = v

func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventJoypadButton and not event is InputEventJoypadMotion and event.is_action_pressed("start_now") and can_ready():   # (Enter on a card is a choice, not "ready")
		press_ready()
		get_viewport().set_input_as_handled()
		return
	if _quick_input(event):   # co-op upgrade strip: 1/2/3, 4, LB/LT
		get_viewport().set_input_as_handled()
		return
	if _spectate_input(event):   # downed in co-op: switch whose view you watch
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_F11:
		Settings.toggle_fullscreen()
		get_viewport().set_input_as_handled()
		return
	if not game_over and not menu.visible and not menus.is_open() and BINDS.hit(event, "interact"):
		_interact()
	elif game_over and (event.is_action_pressed("restart") or event.is_action_pressed("pause")):
		if not Net.is_client():   # (joined: the host starts the next run)
			get_tree().reload_current_scene()
	elif event is InputEventMouseButton and event.pressed and not game_over and not menu.visible and not menus.is_open() and not board.is_open():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

# ---------------- Giving coins (the Tab board, 2026-12-22) ----------------
## Your click or key on the board. amount -1 = everything you have.
func give_coins(to: Player, amount: int) -> void:
	if Net.is_client():
		Net.request("give", [to.net_peer, amount])
	else:
		give_for(player, to, amount)

## Host: hero `from` hands coins to a teammate (checked here for everyone)
func give_for(from: Player, to: Player, amount: int) -> bool:
	if game_over or from == null or to == null or from == to or not from in players or not to in players:
		return false
	var n := from.coins if amount == -1 else amount
	if n <= 0 or n > from.coins:
		_sound_for(from, "ui_no")
		return false
	from.coins -= n
	to.coins += n
	proto.gift(to, n)
	note_for(from, "You gave %s %d coins" % [to.display_name(), n], 1.8)
	note_for(to, "%s gave you %d coins" % [from.display_name(), n], 2.5)
	_sound_for(from, "coin")
	_sound_for(to, "coin")
	return true

## A banner only hero p's player sees
func note_for(p: Player, text: String, secs: float = 3.0) -> void:
	if p.is_local:
		_banner_local(text, secs)
	elif is_remote(p):
		Net.event_to(p.net_peer, "banner", [text, secs])

# ---------------- Upgrade menus ----------------
# ---------------- Coin uses: the altar shop ----------------
# Glowing rings and floating price tags so you can see where coins can be spent
func _add_coin_markers() -> void:
	var altar := CoinMarker.new()
	altar.player = player
	altar.ring_radius = ALTAR_RANGE - 0.5   # the ring shows how close you must stand
	altar.eye = scenery.watcher
	altar.info = func(): return ["Altar shop", mini(rush_cost(), mini(heal_cost(), _bless_cost())), true]
	add_child(altar)
	_markers.append(altar)
	altar.global_position = Vector3(ALTAR_POS.x, 0, ALTAR_POS.z)

# Interaction for any hero p (yours by default). A joined player's E press reaches the host
# as a request (net_world.gd) and runs here for their hero; their altar shop opens on their
# own screen, and only the purchases go to the host.
func _near_altar(p: Player = null, extra: float = 0.0) -> bool:
	if round_ev != null and round_ev.altar_drowned():
		return false
	var at := (p if p != null else player).global_position
	return Vector2(at.x - ALTAR_POS.x, at.z - ALTAR_POS.z).length() < ALTAR_RANGE + extra and same_level(at, ALTAR_POS.y, extra)

func _current_prompt() -> String:
	if player.is_dead or _shop_strip_open():   # (spectating: hud.gd show_spectate has the keys, lower down)
		return ""
	var down := _downed_near(player)
	if down != null:
		var need := down.revive_need()
		return "Reviving %s  %.1f / %d s\n{key} Revive now for %d coins" % [
			down.display_name(), minf(down.revive_progress, need), roundi(need), revive_cost()]
	return ""

func _interact() -> void:
	if _shop_strip_open():   # E again (or X) puts the altar strip away
		_close_current_menu()
		_altar_dismissed = _near_altar()
		return
	if _near_merchant() and _downed_near(player) == null:   # (opens on your own screen, joined or not)
		if pending.is_empty():
			_queue_menu("merchant")
		return
	if Net.is_client():
		Net.request("interact")
		return
	interact_for(player)

## Hero p pressed interact (E / X)
func interact_for(p: Player) -> void:
	var down := _downed_near(p)   # standing on a downed teammate: pay to get them up at once
	if down != null:
		var cost := revive_cost()
		if p.coins >= cost:
			p.coins -= cost
			_revive_hero(down, p)
		else:
			_sound_for(p, "ui_no")


## A sound only hero p's player hears (yours here, or on a joined player's screen)
func _sound_for(p: Player, sound: String, db: float = 0.0, pitch: float = 1.0) -> void:
	if p.is_local:
		Net.quiet = true
		Sfx.play(sound, db, pitch)
		Net.quiet = false
	elif is_remote(p):
		Net.event_to(p.net_peer, "sound", [sound, db, pitch], false)

# ---------------- Loot: spore pouches (spore_pouch.gd has the drop table) ----------------
## 2026-12-20: no more "press E": a pouch bursts for the first hero who walks into it
func _check_pouches() -> void:
	for pouch in get_tree().get_nodes_in_group("pouches"):
		for p in players:
			if not p.is_dead and pouch.touched_by(p.global_position):
				_open_pouch(pouch, p)
				break

func _open_pouch(p: SporePouch, who: Player = null) -> void:
	if who == null:
		who = player
	var res := p.burst()
	var at := p.global_position + Vector3(0, 1.5, 0)
	var col: Color = SporePouch.RARITY[res]
	match res:
		"coins":   # a spray of coins that fly straight to whoever opened it
			var n := randi_range(4, 9) + round_num / 4
			for i in n:
				var c := Pickup.new()
				c.kind = "coin"
				c.player = who
				c.attracted = true
				add_child(c)
				c.global_position = p.global_position + Vector3(randf_range(-1.2, 1.2), randf_range(0.6, 2.0), randf_range(-1.2, 1.2))
			Fx.popup(self, at, "+%d coins" % (n * who.coin_mult), DungeonTheme.c("coin"), 52, 0.8)
		"heal":
			var amount := who.max_hp * SporePouch.HEAL_FRAC
			who.hp = minf(who.max_hp, who.hp + amount)
			who._sfx("heal")
			Fx.burst(self, who.global_position + Vector3(0, 1.0, 0), col, 16, 3.0, 0.08)
			Fx.popup(self, at, "Healing spores  +%d" % roundi(amount), col, 52, 0.8)
		"upgrade":
			who._sfx("bless", -2.0)
			Fx.popup(self, at, "FREE UPGRADE", col, 60, 0.8)
			_offer(who, "pouch")
		_:   # one of the timed spore buffs
			var b: Dictionary = SporePouch.BUFFS[res]
			who.add_spore_buff(res, SporePouch.buff_time(res))
			who._sfx("powerup")
			Fx.popup(self, at, "%s\n%s, %ds" % [b["name"], b["desc"], int(SporePouch.buff_time(res))], col, 52, 1.2)

## Health a Healing draught gives hero p now (SHOP_HEAL_* above)
func draught_heal(p: Player) -> float:
	return SHOP_HEAL_AMOUNT + SHOP_HEAL_MAX_HP_FRAC * p.max_hp + SHOP_HEAL_PER_ROUND * round_num

## (2026-12-22: counts hero p's own blessings; in co-op a teammate's used to raise your price)
func _bless_cost(p: Player = null) -> int:
	var n: int = (p if p != null else player).blessings
	return SHOP_BLESS_FIRST if n == 0 else SHOP_BLESS_COST + SHOP_BLESS_STEP * (n - 1)

func _build_shop() -> void:
	hud.show_cards("THE WATCHER'S OFFERINGS", "You have %d coins.  %s to buy." % [player.coins, _keys(3)], _shop_items(),
		[["Leave", _close_current_menu, false]])

## The altar's three offerings, for the cards (alone) or the strip (co-op)
func _shop_items() -> Array:
	var gold := DungeonTheme.c("coin")
	return [
		{"name": "Healing draught", "desc": "Heal %d\nCosts more each time" % int(draught_heal(player)) if player.hp < player.max_hp else "You are already at full health", "tag": "restore", "icon": "potion",
			"color": Color(1.0, 0.35, 0.45), "price": heal_cost(), "disabled": player.coins < heal_cost() or player.hp >= player.max_hp, "action": _buy_heal},
		{"name": "%s vial" % DungeonTheme.s("rush_name").capitalize(), "desc": Player.rush_desc(round_num), "tag": "boost", "icon": "rate",
			"color": DungeonTheme.c("rush"), "price": rush_cost(), "disabled": player.coins < rush_cost(), "action": _buy_rush},
		{"name": "Blessing", "desc": "Pick 1 of 3 upgrades\nCosts more each time", "tag": "upgrade", "icon": "star",
			"color": gold, "price": _bless_cost(), "disabled": player.coins < _bless_cost(), "action": _buy_blessing},
	]

## Co-op (2026-12-20): the altar shop is a strip along the bottom like the upgrade picks, not
## the full cards: nothing pauses, you keep moving and seeing, and it opens on your screen only.
## 1-3 buy (as on the strip), 4 or E leaves, and walking away from the altar closes it.
const ALTAR_LEAVE := 3.0   # metres past ALTAR_RANGE before the strip closes by itself
var _shop_sig := ""        # prices and what you can afford, as the strip last showed them

func _shop_strip_open() -> bool:
	return quick_pick and not pending.is_empty() and pending[0] == "shop"

func _show_shop_strip() -> void:
	choices = _shop_items()
	_shop_sig = _shop_signature()
	var items: Array = []
	for it in choices:
		var short: int = it["price"] - player.coins
		items.append({"name": it["name"], "desc": it["desc"], "color": it["color"], "icon": it["icon"],
			"price": it["price"], "disabled": it["disabled"], "note": "" if short <= 0 else "need %d more" % short})
	hud.show_quick("THE WATCHER'S OFFERINGS", items, _shop_hint())
	if using_pad:
		hud.quick_highlight(_quick_sel)

func _shop_hint() -> String:
	return "%s to choose, %s to buy, %s to leave" % [BINDS.label("strip_next"), BINDS.label("strip_take"), BINDS.label("interact")] if using_pad else "1, 2, 3 to buy     %s to leave" % BINDS.label("interact")

func _shop_signature() -> String:
	var sig := ""
	for it in _shop_items():
		sig += "%d%s," % [it["price"], "x" if it["disabled"] else ""]
	return sig

## Every frame while the strip is up: close it once you walk off (or go down); redraw it when
## what you can afford changes
func _update_shop_strip() -> void:
	if not _shop_strip_open():
		return
	if player.is_dead or not _near_altar(null, ALTAR_LEAVE):
		_close_current_menu()
		return
	if _shop_signature() != _shop_sig:
		_show_shop_strip()
	else:
		hud.set_quick_hint(_shop_hint())

## The altar opens when you walk into its ring and closes when you walk out (2026-12-21).
## Put away by hand while still inside, it stays shut until you've left. In a fight you have to stand there for a
## moment: running past the tower doesn't open it.
const ALTAR_STAND := 0.45
var _altar_still := 0.0
var _altar_dismissed := false
func _update_altar_walk_in() -> void:
	var at_merchant := _near_merchant()
	var inside := not player.is_dead and not game_over and (_near_altar() or _near_merchant(null, 1.0 if _altar_dismissed else 0.0))
	if not inside:
		_altar_dismissed = false
		return
	if _altar_dismissed or _shop_strip_open() or menu.visible or menus.is_open() or quick_pick or not pending.is_empty():
		return
	var calm: bool = Vector2(player.velocity.x, player.velocity.z).length() < 1.5
	_altar_still = _altar_still + get_process_delta_time() if calm else 0.0
	if round_active and not at_merchant and _altar_still < ALTAR_STAND:
		return
	_queue_menu("merchant" if at_merchant else "shop")

## A strip choice in the shop: buy it if you can
func _shop_take(i: int) -> void:
	if i < 0 or i >= choices.size():
		return
	if choices[i].get("disabled", false):
		Sfx.ui("no")
		return
	choices[i]["action"].call()

## After a purchase: show the shop (or the blessing's pick) again, as cards or as the strip
func _refresh_menu() -> void:
	if quick_pick:
		_show_quick()
	else:
		_rebuild_menu()

func _buy_heal() -> void:
	if _buy("heal"):
		_refresh_menu()

func _buy_rush() -> void:
	if _buy("rush"):
		_refresh_menu()

func _buy_blessing() -> void:
	if _buy("blessing"):
		pending[0] = "blessing"   # the shop turns into an upgrade pick
		_roll_choices()
		_refresh_menu()

## Your purchase at the altar. Joined, it's sent to the host (your coins there pay for it)
## and the coins come off here until the host's next report.
func _buy(what: String) -> bool:
	var cost: int = {"heal": heal_cost(), "rush": rush_cost(), "blessing": _bless_cost()}.get(what, wares.price(what) if WARES.WARES.has(what) else 9999)
	if player.coins < cost or (WARES.WARES.has(what) and wares.refusal(player, what) != "") or (what == "heal" and player.hp >= player.max_hp):
		return false
	if Net.is_client():
		Net.request("buy", [what])
		player.coins -= cost
		if what == "blessing":
			player.blessings += 1
		elif what == "heal":
			player.draughts += 1
		elif what == "rush":
			player.vials += 1
		elif WARES.WARES.has(what):
			_mark_sold(player, what)
		return true
	return buy_for(player, what)

## Hero p buys from the altar (the host runs this for everyone)
func buy_for(p: Player, what: String) -> bool:
	if what in ["heal", "rush", "blessing"] and not _near_altar(p, ALTAR_LEAVE + 2.0):   # (a little slack: they may have walked on while it was sent)
		return false
	match what:
		"heal":
			if p.coins < heal_cost(p) or p.hp >= p.max_hp:   # (full health: keep your coins)
				return false
			p.coins -= heal_cost(p)
			p.draughts += 1
			p.hp = minf(p.max_hp, p.hp + draught_heal(p))
			_sound_for(p, "heal")
		"rush":
			if p.coins < rush_cost(p):
				return false
			p.coins -= rush_cost(p)
			p.vials += 1
			p.start_rush(round_num)
			_sound_for(p, "powerup")
		"blessing":
			var cost := _bless_cost(p)
			if p.coins < cost:
				return false
			p.coins -= cost
			blessings_bought += 1   # (the team's total)
			p.blessings += 1
			if is_remote(p):   # (their screen has turned the shop into the pick)
				net_world.owe(p.net_peer, "blessing")
			_sound_for(p, "bless")
		_:   # the travelling merchant (wares.gd)
			return merchant != null and _near_merchant(p, 3.0) and wares.sell(p, what)
	return true

# ---------------- The break and the travelling merchant (2026-12-21) ----------------
# Breaks between rounds are 16 to 30 s (_break_secs), or until everyone is ready (press_ready). After every boss and mini
# boss round (every 5th; 2026-12-22, was every round) a merchant's cart rolls in near the middle
# for the break: a gold light beam and a sign make it easy to spot, and walking up opens his
# wares (wares.gd) on the full card screen. He leaves when the next round starts.
const BREAK_TIME := 30.0      # when the merchant comes (a full shelf to look through)...
const BREAK_SHORT := 22.0     # ...ordinary breaks (2026-12-30: loot, altar and shrine take 4 to 11 s)...
const BREAK_FIRST := 16.0     # ...and after rounds 1 to 3: they last about 22 s, and there is little to buy yet
func _break_secs() -> float:
	if _merchant_due():
		return BREAK_TIME
	return BREAK_FIRST if round_num <= 3 else BREAK_SHORT
const MERCHANT_RANGE := 3.4
const WARES := preload("res://wares.gd")
var wares: Node                # his stock, prices and what each ware does

## Does he come in the break after the round just played?
func _merchant_due() -> bool:
	return round_num > 0 and (round_kind == "boss" or big_no(round_num) > 0)

var _sold := {}                # hero (instance id) -> wares they bought this visit
var _trade_head: TradeHead     # the top of the merchant's screen
var _trade_quip := ""
var merchant: Node3D = null

func _near_merchant(p: Player = null, extra: float = 0.0) -> bool:
	if merchant == null:
		return false
	var a := (p if p != null else player).global_position
	var m := merchant.global_position
	return Vector2(a.x - m.x, a.z - m.z).length() < MERCHANT_RANGE + extra and same_level(a, m.y, extra)

## Is a hero at `at` on the floor at height y (or jumping there)? Every "stand here" check asks
## this too: the tunnels run 8 m under the shops, doors and circles, and the ring hangs 13 m over them.
func same_level(at: Vector3, y: float, extra: float = 0.0) -> bool:
	var d := at.y - y
	return d > -1.8 and d < 5.0 + extra * 2.0

func _is_sold(p: Player, what: String) -> bool:
	return what in _sold.get(p.get_instance_id(), [])

## Hero p bought it: gone until the merchant's next visit
func _mark_sold(p: Player, what: String) -> void:
	var id := p.get_instance_id()
	_sold[id] = _sold.get(id, []) + [what]
	p.trades[what] = int(p.trades.get(what, 0)) + 1

## The merchant's screen (2026-12-22): the full card screen, since nothing attacks during the
## break. Alone it pauses the game (and the break's clock); in co-op the clock keeps running.
func _build_trade() -> void:
	if _trade_head == null:
		_trade_head = TradeHead.new()
	_trade_head.refresh(player.coins, _trade_quip)
	hud.show_cards("", _keys(4) + " to buy.  One of each per visit. No two visits are alike." if can_pause()
		else _keys(4) + " to buy.  The break's clock is still running!", wares.cards(), [["Leave  (%s)" % (BINDS.pad_name(JOY_BUTTON_B) if using_pad else BINDS.label("interact")), _leave_trade, false]],
		{"header": _trade_head, "cancel": _leave_trade})

func _leave_trade() -> void:
	if pending.is_empty() or pending[0] != "merchant" or menus.is_open():
		return
	_altar_dismissed = true   # stays shut until you've walked away (E opens it again)
	_close_current_menu()

func _buy_ware(what: String) -> void:
	if not _buy(what):
		return
	_trade_quip = WARES.WARES[what]["quip"]
	if not pending.is_empty() and pending[0] == "merchant":   # (a pick he sold is already on screen)
		_rebuild_menu()

## Nothing solid (fallen logs, rubble) where the stand would go or just in front of it
func _stand_fits(p: Vector3, room: float) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(6.5 * room, 2.0, 7.5 * room)
	q.shape = box
	var yaw := Basis(Vector3.UP, atan2(-p.x, -p.z))
	q.transform = Transform3D(yaw, Vector3(p.x, scenery.ground_y(p.x, p.z) + 1.35, p.z) + yaw * Vector3(0, 0, 1.0 * room))
	q.collision_mask = 1
	return get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()

## Host / solo: pick a spot near the middle and set up (joined screens get the spot).
## say_in: seconds until its banner, so it doesn't fight the "round cleared" one
func _spawn_merchant(say_in: float) -> void:
	var pos := Vector3(0, 0, 14.0)
	for i in 180:
		var a := randf() * TAU
		var p := Vector3(cos(a), 0, sin(a)) * randf_range(12.0, 22.0)
		if Vector2(p.x - ALTAR_POS.x, p.z - ALTAR_POS.z).length() < ALTAR_RANGE + MERCHANT_RANGE + 3.0:
			continue   # (not in the altar's ring)
		if players.any(func(h): return Vector2(h.global_position.x - p.x, h.global_position.z - p.z).length() < 6.0):
			continue
		if _spot_is_clear(p, 3.4 if i < 120 else 2.4) and _stand_fits(p, 1.0 if i < 120 else 0.7):   # (takes a tighter spot if there's no roomy one)
			pos = p
			break
	pos.y = scenery.ground_y(pos.x, pos.z)
	wares.stock = wares.roll_stock()
	_merchant_at(pos)
	get_tree().create_timer(say_in, false).timeout.connect(func(): Sfx.play("merchant", -3.0, 1.0, pos + Vector3(0, 1.5, 0)))
	if Net.is_host():
		Net.event_all("merchant", [pos, wares.stock])
	get_tree().create_timer(say_in, false).timeout.connect(func():
		if merchant != null and not round_active and not game_over:
			var news := "A merchant is here. Follow the gold beam"
			_banner_local(news, 3.0)
			Net.event_all("banner", [news, 3.0]))   # (only the host can start it early)

## The shape of his cart for heroes to bump into, made while the map loads (60 ms the first time he came)
func _fit_merchant() -> void:
	var cart: Node3D = (load("res://models/merchant/Cart.glb") as PackedScene).instantiate()
	var body := Scenery.hero_body(self)
	body.add_child(cart)
	for mi: MeshInstance3D in cart.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh != null:
			scenery.fit(mi, body)
	remove_child(body)
	body.queue_free()

## The merchant's stand (2026-12-22: models made in Blender, models/merchant): a living wagon
## under a huge toadstool, shelves of potions, lanterns and vines, with its keeper out front.
func _merchant_at(pos: Vector3) -> void:
	_merchant_leave(false)
	_sold.clear()   # fresh stock every visit
	_trade_quip = WARES.HELLO.pick_random()
	var m := Node3D.new()
	add_child(m)
	m.global_position = pos
	m.rotation.y = atan2(-pos.x, -pos.z)   # facing the middle of the map
	var cart: Node3D = (load("res://models/merchant/Cart.glb") as PackedScene).instantiate()
	cart.position = Vector3(0, 0, -0.9)
	m.add_child(cart)
	var keeper := TradeHead.keeper()
	keeper.position = Vector3(1.05, 0, 0.75)
	keeper.rotation.y = -0.25
	m.add_child(keeper)
	CharLight.mark(m)
	var body := StaticBody3D.new()   # solid: you used to walk straight through it
	for part: Array in [[Vector3(4.4, 3.0, 2.1), Vector3(0, 1.5, -0.9)], [Vector3(0.9, 1.6, 0.8), Vector3(1.05, 0.8, 0.75)]]:
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = part[0]
		cs.shape = box
		cs.position = part[1]
		body.add_child(cs)
	body.add_to_group(Scenery.WRAPS)   # (enemies meet these boxes, heroes the cart and keeper as you see them)
	m.add_child(body)
	for h in Player.all_heroes(get_tree()):
		h.add_collision_exception_with(body)
	var skin := Scenery.hero_body(m)
	for part: Array in [[Vector3(2.6, 1.8, 1.0), Vector3(0, 1.1, -0.9)], [Vector3(0.6, 1.3, 0.5), Vector3(1.05, 0.65, 0.75)]]:   # (a core, so nobody ends up inside)
		var core := CollisionShape3D.new()
		var cb := BoxShape3D.new()
		cb.size = part[0]
		core.shape = cb
		core.position = part[1]
		skin.add_child(core)
	for mi: MeshInstance3D in cart.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh != null:
			scenery.fit(mi, skin)
	for at: Vector3 in [Vector3(-1.1, 1.9, 0.9), Vector3(1.1, 1.9, 0.9)]:   # lantern light
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.72, 0.38)
		l.light_energy = 1.6
		l.omni_range = 6.0
		l.position = at
		m.add_child(l)
	var beam := CylinderMesh.new()   # a gold pillar of light, seen from anywhere on the map
	beam.top_radius = 0.05
	beam.bottom_radius = 0.35
	beam.height = 20.0
	beam.radial_segments = 10
	var bm := StandardMaterial3D.new()
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	bm.albedo_color = Color(1.0, 0.78, 0.3, 0.35)
	var b := MeshInstance3D.new()
	b.mesh = beam
	b.material_override = bm
	b.position = Vector3(0, 13.4, -0.9)   # (rises from the roof)
	b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.add_child(b)
	var sign: Node3D = preload("res://world_sign.gd").put(m, 4.5, DungeonTheme.c("coin"), "coin")
	sign.title = "Merchant"
	sign.near = 26.0
	sign.position.z = -0.9
	Fx.burst(self, pos + Vector3(0, 1.0, 0), DungeonTheme.c("coin"), 24, 5.0, 0.1)
	merchant = m

## Packs up (round start); joined screens hear it too
func _merchant_leave(tell: bool = true) -> void:
	if merchant == null:
		return
	if is_instance_valid(merchant):
		Fx.burst(self, merchant.global_position + Vector3(0, 1.0, 0), DungeonTheme.c("coin"), 18, 4.0, 0.1)
		for b in merchant.find_children("*", "StaticBody3D", true, false):   # (a hero still passing through a body that is gone: an error every step they take)
			for h in Player.all_heroes(get_tree()):
				h.remove_collision_exception_with(b)
		merchant.queue_free()
	merchant = null
	if pending.has("merchant"):   # (co-op: the round started while you were still browsing)
		if pending[0] == "merchant":
			_close_current_menu()
		else:
			pending.erase("merchant")
	if tell and Net.is_host():
		Net.event_all("merchant_gone", [])

const MILESTONE_EVERY := 5   # levels 5, 10, 15... get a milestone pick instead of a normal one

func _on_level_up(p: Player) -> void:
	_offer(p, "milestone" if p.level % MILESTONE_EVERY == 0 else "level")

func _on_bonus(kind: String, p: Player) -> void:
	_offer(p, "relic" if kind == "relic" else "chest")

## Hero p gets an upgrade pick: your cards here; a joined player's open on their screen (and
## their hero is kept safe for the first MENU_GRACE seconds, as yours is); a bot picks at random
func _offer(p: Player, kind: String) -> void:
	if p.is_local:
		_queue_menu(kind)
	elif is_remote(p):   # (on their screen it's the quick strip: they keep playing, no safe time needed)
		net_world.owe(p.net_peer, kind)
		Net.event_to(p.net_peer, "menu", [kind])
	else:
		_auto_pick(p, kind)

## A teammate's upgrade. A test bot takes one of its three at random; over the network (step 3
## of COOP_PLAN.md) the three names go to that player's screen and their pick comes back.
func _auto_pick(p: Player, kind: String) -> void:
	var names := _roll_names(kind, p)
	if not names.is_empty():
		_apply_pick(p, kind, names.pick_random())

## The list a pick comes from: relics, milestones, or the normal list (level-ups, chests,
## spore pouches and altar blessings), built for hero p.
func _pool(kind: String, p: Player) -> Array:
	if kind in WARES.PICKS:
		return wares.pool(kind, p)
	return _epic_pool(p) if kind == "relic" else (_milestone_pool(p) if kind == "milestone" else _without(wares.banished(p), _upgrade_pool(p)))

## Three choices for hero p, by name (names are unique within a list)
func _roll_names(kind: String, p: Player) -> Array:
	return _three(kind, p).map(func(ch): return ch["name"])

## Three cards from the list. The sporeling (wares.gd) is no ordinary card: he only shows up now and then
const FRIEND := "Hired sporeling"
const FRIEND_CHANCE := 0.03
const WILD_CHANCE := 0.5   # of a cavern upgrade (cavern_cards.gd) among the three
func _three(kind: String, p: Player) -> Array:
	var all := _pool(kind, p)
	var pool := all.filter(func(ch): return ch["name"] != FRIEND)
	pool.shuffle()
	if not kind in WARES.PICKS:   # (cavern upgrades: one of the three at most, and not every time)
		var wild := pool.filter(func(ch): return ch.has("wild"))
		pool = pool.filter(func(ch): return not ch.has("wild"))
		if not wild.is_empty() and randf() < WILD_CHANCE:
			pool.insert(randi() % 3, wild[0])
	pool = pool.slice(0, 3)
	var friend := all.filter(func(ch): return ch["name"] == FRIEND)
	if not friend.is_empty() and not kind in WARES.PICKS and (randf() < FRIEND_CHANCE or has_meta("force_friend")):
		pool[randi() % pool.size()] = friend[0]
	return pool

## Give hero p the upgrade with this name. It's looked up again in p's own list, so a pick
## that arrives as a name (from a bot now, over the network later) works the same as a click.
func _apply_pick(p: Player, kind: String, upgrade_name: String) -> bool:
	for ch in _pool(kind, p):
		if ch["name"] == upgrade_name:
			ch["apply"].call()
			if kind != "banish":
				proto.on_pick(p, upgrade_name, kind)   # (prototypes.gd: evolutions, and the Tab board's list)
			return true
	return false

# ---- Pausing (co-op step 2) ----
# Alone, menus pause the game as they always have. With teammates the fight goes on: your
# cards open on your screen only, your hero stands still while any menu is open, and an
# upgrade pick keeps you safe for its first MENU_GRACE seconds (not the shop or pause menu).
const MENU_GRACE := 4.0
var _menu_grace := 0.0

func can_pause() -> bool:
	return players.size() <= 1 and not Net.online()   # (online someone can join any time)

func _queue_menu(kind: String) -> void:
	var falls: float = (Enemy.falls_until - Time.get_ticks_msec()) * 0.001
	if falls > 0.0 and can_pause() and not game_over and not kind in ["shop", "merchant"]:   # alone: the cards wait until the boss has come apart (they stop the game)
		create_tween().tween_callback(_queue_menu.bind(kind)).set_delay(falls + 0.05)
		return
	if kind == "shop" and pending.has("shop"):   # (already open)
		return
	if kind == "shop" and quick_pick:   # the altar opens now; the pick waits (same three choices) behind it
		_saved_choices = choices
		quick_pick = false
		hud.hide_quick()
		pending.push_front(kind)
		_menu_grace = 0.0
		_show_menu()
		return
	if kind == "merchant" and pending.has("merchant"):
		return
	if (kind == "relic" or kind in WARES.PICKS) and pending.has("merchant"):   # just bought: pick it now, then back to the wares
		if pending[0] == "merchant":
			pending.push_front(kind)
			_show_menu()
		else:   # (the free pick after a banish: next)
			pending.insert(1, kind)
		return
	pending.append(kind)
	if quick_pick:   # one more waiting: the strip's title counts it
		_show_quick()
	if not menu.visible and not quick_pick:
		_menu_grace = 0.0 if kind in ["shop", "merchant"] else MENU_GRACE
		_show_menu()

func _show_menu() -> void:
	var big: bool = pending.has("merchant")   # the merchant's screen, or a pick bought there
	if (not can_pause() and not big) or pending[0] == "shop":   # co-op: a strip you pick from on the move; the altar shop is one solo too (2026-12-21)
		if menu.visible:   # (coming back from the altar shop: put its cards away)
			menu.hide()
			if not menus.is_open():
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		if pending[0] == "shop":   # (_show_quick lists the offerings; a pick waiting behind stays saved)
			pass
		elif _saved_choices.is_empty():
			_roll_choices()
		else:
			choices = _saved_choices
			_saved_choices = []
		_show_quick()
		return
	if quick_pick:   # (solo: coming from the altar's strip, which would stay up under the cards)
		quick_pick = false
		hud.hide_quick()
	if can_pause():
		get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if pending[0] != "shop" and pending[0] != "merchant":
		if _saved_choices.is_empty():
			_roll_choices()
		else:   # a blessing the altar was opened in front of: the same three, not a free reroll
			choices = _saved_choices
			_saved_choices = []
	_rebuild_menu()
	menu.show()

# ---- Quick picks (co-op, 2026-12-19) ----
# The game can't pause with teammates, so the card overlay left you standing still taking
# hits. In co-op an upgrade pick shows as a strip along the bottom (hud.gd show_quick): keep
# moving and fighting, press 1, 2 or 3 (4 rerolls). Controller: LB moves the highlight, LT takes
# it. The altar shop (and a blessing bought there) still opens the full cards.
var quick_pick := false   # the current pick is on the strip
var _saved_choices: Array = []   # a pick's choices kept while the altar shop is open in front of it
var _quick_sel := 0

func _show_quick() -> void:
	quick_pick = true
	if pending[0] == "shop":
		_show_shop_strip()
		return
	_quick_sel = clampi(_quick_sel, 0, maxi(choices.size() - 1, 0))
	var kind: String = pending[0]
	var col: Color = {"relic": DungeonTheme.c("boss_trim").lerp(DungeonTheme.c("coin"), 0.5), "chest": Color(1.0, 0.6, 0.25),
		"pouch": SporePouch.RARITY["upgrade"], "milestone": Color(0.75, 0.45, 1.0), "blessing": DungeonTheme.c("accent")}.get(kind, DungeonTheme.c("light"))
	var title: String = {"relic": "RELIC FOUND", "chest": "TREASURE CHEST", "pouch": "SPORE POUCH", "heirloom": "HEIRLOOM",
		"milestone": "LEVEL %d MILESTONE" % _pick_level(), "blessing": "THE WATCHER'S BLESSING"}.get(kind, "LEVEL %d" % _pick_level())
	if pending.size() > 1:
		title += "   (+%d more)" % (pending.size() - 1)
	if kind in WARES.PICKS:
		var hd: Array = wares.heading(kind)
		title = "%s: %s" % [hd[0], hd[1]]
		col = hd[2]
	var items: Array = []
	for ch in choices:
		items.append({"name": ch["name"], "desc": ch["desc"], "color": ch.get("color", UI.ICON_COLS.get(ch.get("icon", ""), col) if kind == "level" else col), "icon": ch.get("icon", "star"), "mark": ch.get("mark", {})})
	hud.show_quick(title, items, _quick_line())
	if using_pad:
		hud.quick_highlight(_quick_sel)

## The strip's bottom line. Controller: LB goes on to "reroll" after the last card.
func _quick_line() -> String:
	var cost := reroll_cost(player)
	var can: bool = player.coins >= cost
	if not using_pad:
		return "1, 2, 3 to pick" + ("     4 to reroll (%d coins)" % cost if can else "")
	if _quick_sel >= choices.size():
		return "%s to reroll for %d coins, %s back to the cards" % [BINDS.label("strip_take"), cost, BINDS.label("strip_next")]
	return "%s to choose%s, %s to take" % [BINDS.label("strip_next"), " (last: reroll)" if can else "", BINDS.label("strip_take")]

func _quick_take(i: int) -> void:
	if _shop_strip_open():
		_shop_take(i)
		return
	if quick_pick and i >= 0 and i < choices.size():
		_quick_sel = 0
		_on_pick(choices[i])

## 1/2/3 (4 rerolls) and the controller's LB/LT while the strip is up
func _quick_input(event: InputEvent) -> bool:
	if not quick_pick or menu.visible or menus.is_open() or game_over:
		return false
	if event is InputEventKey and event.pressed and not event.echo:
		var k: int = event.physical_keycode
		if k >= KEY_1 and k <= KEY_3:
			_quick_take(k - KEY_1)
			return true
		if k >= KEY_KP_1 and k <= KEY_KP_3:
			_quick_take(k - KEY_KP_1)
			return true
		if k == KEY_4 or k == KEY_KP_4:
			_on_reroll()
			return true
	elif BINDS.hit(event, "strip_next"):
		var shop := _shop_strip_open()
		var more := 0 if shop or player.coins < reroll_cost(player) else 1
		_quick_sel = (_quick_sel + 1) % maxi(choices.size() + more, 1)
		hud.quick_highlight(_quick_sel)
		if not shop:
			hud.set_quick_hint(_quick_line())
		return true
	elif BINDS.hit(event, "strip_take"):
		if _quick_sel >= choices.size() and not _shop_strip_open():
			_quick_sel = 0
			_on_reroll()
		else:
			_quick_take(_quick_sel)
		return true
	return false

## Your hero, while a menu is open in co-op: hold still, and stay safe for the grace time
func _update_menu_hold(delta: float) -> void:
	player.input_blocked = menu.visible or menus.is_open()
	_update_shop_strip()
	_update_altar_walk_in()
	if menu.visible and _menu_grace > 0.0 and not can_pause():
		_menu_grace -= delta
		player.invuln = maxf(player.invuln, 0.1)

## The level the pick on screen is for: several gained at once are picked one after the other
func _pick_level() -> int:
	return maxi(1, player.level - pending.slice(1).filter(func(k): return k == "level" or k == "milestone").size())

func _roll_choices() -> void:
	var pool := _three(pending[0], player)
	choices = pool if pending[0] == "banish" else proto.mark_cards(pool)   # (prototypes.gd: evolution hints)

func _rebuild_menu() -> void:
	if pending[0] == "shop":
		_build_shop()
		return
	if pending[0] == "merchant":
		_build_trade()
		return
	var title := ""
	var sub := _keys(3) + " to pick."
	var col: Color = hud.MOSS
	var tag := "upgrade"
	match pending[0]:
		"relic":
			title = "RELIC FOUND"
			sub = "Pick a mega upgrade.  " + sub
			col = DungeonTheme.c("boss_trim").lerp(DungeonTheme.c("coin"), 0.5)
			tag = "relic"
		"chest":
			title = "TREASURE CHEST"
			sub = "Pick a free upgrade.  " + sub
			col = Color(1.0, 0.6, 0.25)
			tag = "treasure"
		"heirloom":
			title = "HEIRLOOM"
			sub = "Pick a free upgrade.  " + sub
			col = Color(1.0, 0.82, 0.4)
		"pouch":
			title = "SPORE POUCH"
			sub = "A rare find: pick a free upgrade.  " + sub
			col = SporePouch.RARITY["upgrade"]
			tag = "loot"
		"milestone":
			title = "LEVEL %d  MILESTONE" % _pick_level()
			sub = "A rare pick: these never show up on normal level-ups.  " + sub
			col = Color(0.75, 0.45, 1.0)
			tag = "milestone"
		"blessing":
			title = "THE WATCHER'S BLESSING"
			col = DungeonTheme.c("accent")
			tag = "blessing"
		"echo", "banish", "ware":   # (wares.gd)
			var hd: Array = wares.heading(pending[0])
			title = hd[0]
			sub = "%s  %s" % [hd[1], sub]
			col = hd[2]
			tag = "banish" if pending[0] == "banish" else "upgrade"
		_:
			title = "LEVEL %d" % _pick_level()
	if not can_pause():
		sub += "  The fight goes on while you choose!"
	var cards: Array = []
	for ch in choices:
		cards.append({"name": ch["name"], "desc": ch["desc"], "tag": ch.get("tag", tag), "icon": ch.get("icon", "star"), "mark": ch.get("mark", {}),
			"color": ch.get("color", UI.ICON_COLS.get(ch.get("icon", ""), col) if pending[0] == "level" else col), "action": _on_pick.bind(ch)})
	hud.show_cards(title, sub, cards,
		[["Reroll (%d coins)" % reroll_cost(player) if reroll_cost(player) > 0 else "Reroll (free)", _on_reroll, player.coins < reroll_cost(player)]])

func _on_pick(ch: Dictionary) -> void:
	if Net.is_client():   # the host gives it to your hero there
		Net.request("pick", [pending[0], ch["name"]])
		if pending[0] != "banish":
			proto.expect(ch["name"])
	else:
		_apply_pick(player, pending[0], ch["name"])
	Sfx.play("pick")
	_close_current_menu()

func _close_current_menu() -> void:
	pending.pop_front()
	if not pending.is_empty():
		_show_menu()
	else:
		if quick_pick:
			quick_pick = false
			hud.hide_quick()
		menu.hide()
		_menu_grace = 0.0
		player.hush = 2   # (B leaves the merchant, and it's a move too)
		if not menus.is_open():   # (the pause menu may be open on top)
			get_tree().paused = false
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

## A joined player rerolled their cards (the host takes the coins)
func reroll_for(p: Player) -> void:
	if p.coins >= reroll_cost(p):
		p.coins -= reroll_cost(p)
		p.rerolls += 1

func _on_reroll() -> void:
	if _shop_strip_open():   # (4 on the altar strip: leave)
		_close_current_menu()
		_altar_dismissed = _near_altar()
		return
	var cost := reroll_cost(player)
	if player.coins < cost:
		return
	if Net.is_client():   # the host takes the coins there (and counts the reroll)
		player.coins -= cost
		player.rerolls += 1
		Net.request("reroll")
	else:
		reroll_for(player)
	_roll_choices()
	if quick_pick:
		_show_quick()
	else:
		_rebuild_menu()

const SHOTS_MAX := 9   # shots (or orbs, or swing width) stop growing here
# Add your own upgrades: a name, a description, and a function that changes the hero (p).
# Cards that would do nothing for this hero are left out (2026-12-22, see _without).
func _upgrade_pool(p: Player) -> Array:
	var shots := DungeonTheme.s("shots")
	var skip := []
	if p.trades.has("w_hire"):
		skip.append(FRIEND)
	if not _shoots(p):
		skip.append("Barbed tips")
	if p.rate_up >= Player.RATE_MAX - 0.001:
		skip.append("Quick hands")
	if p.projectiles >= SHOTS_MAX:
		skip.append("Twin " + shots)
	if _speed_maxed(p) and p.slide_cd_mult <= Player.MOVE_CD_MIN + 0.001:
		skip.append("Swift boots")
	if p.crit_chance > Player.CRIT_MAX - 0.001:
		skip.append("Lucky charm")
	if p.ability_cd_mult <= Player.ABILITY_CD_MIN + 0.001:
		skip.append("Focus")
	return spare.pool(p) + _without(skip, [   # (2026-12-24: 26 cards were 20 in disguise. The small bumps are folded together: every card is worth picking)
		{"name": "Whetstone", "desc": "+20% damage", "apply": _up_damage.bind(p), "icon": "damage"},
		{"name": "Quick hands", "desc": "+15% attack speed", "apply": _up_rate.bind(p), "icon": "rate"},
		{"name": "Twin " + shots, "desc": _shots_desc(p, 1), "apply": _up_multi.bind(p), "icon": "multi"},
		{"name": "Swift boots", "desc": "+10% move speed" + ("\n-20% hero move cooldown" if p.slide_cd_mult > Player.MOVE_CD_MIN + 0.001 else ""), "apply": _up_speed.bind(p), "icon": "speed"},
		{"name": "Stout heart", "desc": "+25 max health\nHeal 25, then 0.5 a second", "apply": _up_health.bind(p), "icon": "health"},
		{"name": "Lodestone", "desc": "+75% pickup range\n40%: extra coin per kill\n+5% move speed", "apply": _up_magnet.bind(p), "icon": "magnet"},
		{"name": "Feather cloak", "desc": "+1 jump\nin the air", "apply": _up_jump.bind(p), "icon": "jump"},
		{"name": "Lucky charm", "desc": "+10% crit chance", "apply": _up_crit.bind(p), "icon": "crit"},
		{"name": "Long reach", "desc": "+12% range\n+8% damage", "apply": func(): p.attack_range *= 1.12; p.add_damage(0.08), "icon": "area"},
		{"name": "Leech moss", "desc": "Kills heal 1\n6% of hits heal 1 too", "apply": func(): p.heal_per_kill += 1.0; p.lifesteal_chance += 0.06, "icon": "health"},
		{"name": "Thick hide", "desc": ("-10% damage taken\nEvery hit is 2 lower too" if p.dmg_taken > Player.TAKEN_MIN + 0.001 else "Hits on you: 2 lower\nBut 70% always gets through"),
			"apply": func(): p.dmg_taken *= 0.9; p.flat_armor += 2.0, "icon": "jump"},
		{"name": "Focus", "desc": "-20% ability cooldown", "apply": func(): p.ability_cd_mult *= 0.8, "icon": "rate"},
		# 2026-12-18 batch
		{"name": "Barbed tips", "desc": "Pierce +1 enemy\n+15% damage", "apply": func(): p.pierce_bonus += 1; p.add_damage(0.15), "icon": "multi"},
		{"name": "Executioner", "desc": "2x damage to weak enemies\nUnder 30% health" if p.execute_bonus <= 0.0 else "+100% damage to weak enemies\nUnder 30% health", "apply": func(): p.execute_bonus += 1.0, "icon": "damage"},
		{"name": "Giant slayer", "desc": "+30% boss damage\nMini bosses too", "apply": func(): p.boss_dmg += 0.3, "icon": "damage"},
		{"name": "Frost rime", "desc": "15% chance to slow\n+5% damage", "apply": func(): p.chill_chance += 0.15; p.add_damage(0.05), "icon": "frost"},
		{"name": "Bloodrush", "desc": "+25% attack speed\nFor 3 s after a kill" if p.frenzy <= 0.0 else "Bloodrush +1.5 s",
			"apply": func(): p.frenzy = 3.0 if p.frenzy <= 0.0 else p.frenzy + 1.5, "icon": "rate"},
		{"name": "Second wind", "desc": "Under 40% health:\nheal 5% a second" if not p.second_wind else "+30 max health",
			"apply": _up_second_wind.bind(p), "icon": "potion"},
		{"name": "Scavenger", "desc": "+25% experience\n+75% item drops", "apply": func(): p.drop_luck *= 1.75; p.xp_mult += 0.25, "icon": "potion"},
		{"name": "Static field", "desc": ("Zap enemies near you\n%d%% damage every 0.6 s" % roundi(30.0 * p.aura_share())) if p.aura_dmg <= 0.0 else "Stronger zaps\n+%d%% of your damage each" % roundi(12.0 * p.aura_share()),
			"apply": func(): p.aura_dmg += 0.3 if p.aura_dmg <= 0.0 else 0.12, "icon": "bolt"},
		{"name": FRIEND, "desc": "A friend for life\nFights with 60% of your damage", "tag": "rare find", "color": Color(0.6, 1.0, 0.5),
			"apply": func(): p.trades["w_hire"] = 1, "icon": "star"},
	] + scenery.toys.cards.cards(p))

func _speed_maxed(p: Player) -> bool:
	return p.speed >= float(p.hero["speed"]) * Player.SPEED_MAX - 0.001

func _without(names: Array, list: Array) -> Array:
	return list.filter(func(ch): return not ch["name"] in names)

## Does this hero fire something? (The others swing or have orbs: nothing to pass through enemies)
func _shoots(p: Player) -> bool:
	return p.weapon in ["bow", "knives", "stars"]

## What n extra shots do for hero p (player.gd _area: wider swings for melee)
func _shots_desc(p: Player, n: int, more := "") -> String:   # (more: what else the card gives)
	match p.weapon:
		"orbs":
			return "+%d circling %s\n" % [n, "orb" if n == 1 else "orbs"] + (more if more != "" else "+12% damage")
		"knives":
			return "+%d knife %s\n3 knives, 45%% damage each" % [n, "fan" if n == 1 else "fans"] + ("" if more == "" else "\n" + more)
		"cleave", "slam", "spin":
			return "%d%% wider swings\n" % (12 * n) + (more if more != "" else "+12% damage")
	return "+%d %s per shot\n%s 45%% damage" % [n, DungeonTheme.s("shot_name" if n == 1 else "shots"), "It does" if n == 1 else "They do"] + ("" if more == "" else "\n" + more)

# Milestones (every 5th level): build-changing picks that the normal level-ups never offer
func _milestone_pool(p: Player) -> Array:
	var orb_word := "orbs" if p.weapon == "orbs" else "blades"
	return _without((["Chain spark"] if p.chain_every == 2 else []) + (["Overcharge"] if p.overcharged else []) + (["Spore nova"] if p.nova_every > 0.0 and p.nova_every <= 2.0 else []), [   # (every 2nd attack is as far as it goes)
		{"name": "Spore nova", "desc": "2x damage pulse\nAll within 6 m, every 5 s" if p.nova_every <= 0.0 else "Pulse 30% sooner",
			"apply": func(): p.nova_every = 5.0 if p.nova_every <= 0.0 else p.nova_every * 0.7, "icon": "area"},
		{"name": "Death blossom", "desc": "Kills explode\n0.35x damage close by" if not p.blossom else "Bigger kill explosions\n+0.15x damage",
			"apply": _ms_blossom.bind(p), "icon": "multi"},
		{"name": "Orbiting " + orb_word, "desc": ("+2 circling orbs" if p.weapon == "orbs" else ("2 blades circle you\n0.45x damage per cut" if p.blades == 0 else "+2 blades\nAll of them cut harder")),
			"apply": _ms_blades.bind(p), "icon": "crit"},
		{"name": "Glass cannon", "desc": "+50% damage\nBUT -30% max health",
			"apply": _ms_glass.bind(p), "icon": "damage"},
		{"name": "Second heart", "desc": "Cheat death once\nBack up with 40% health",
			"apply": func(): p.revives += 1, "icon": "health"},
		{"name": "Overcharge", "desc": "Your ability: +25%% damage for %d s\n-25%% ability cooldown" % int(Player.OVERCHARGE),
			"apply": func(): p.ability_cd_mult *= 0.75; p.overcharged = true, "icon": "rate"},
		{"name": "Gilded touch", "desc": "2x coins" if p.coin_mult == 1 else "+1 per coin",
			"apply": func(): p.coin_mult += 1, "icon": "coin"},
		{"name": "Chain spark", "desc": "Chain lightning\nYour damage to 3 more enemies, every 3rd attack" if p.chain_every <= 0 else "Faster chain lightning\nEvery 2nd attack",
			"apply": func(): p.chain_every = 3 if p.chain_every <= 0 else 2, "icon": "multi"},
		{"name": "Thornhide", "desc": "Hit back for 3x damage\nWhen an enemy hits you" if p.thorns <= 0.0 else "2x thorn damage",
			"apply": func(): p.thorns = 3.0 if p.thorns <= 0.0 else p.thorns * 2.0, "icon": "jump"},
	])

# Relics (boss loot): much bigger than the normal pool
func _epic_pool(p: Player) -> Array:
	var skip := []
	if not _shoots(p):
		skip.append("Hydra fangs")
	if p.crit_chance > Player.CRIT_MAX - 0.001 and p.crit_mult >= 2.5:
		skip.append("Assassin's eye")
	if p.berserk >= 1.0:
		skip.append("Berserker's rhythm")
	var more := mini(2, SHOTS_MAX - p.projectiles)   # (the cards say what is left to get)
	return _without(skip, [
		{"name": "Runeforged " + DungeonTheme.s("shots"), "desc": "+45% damage", "apply": _epic_damage.bind(p), "icon": "damage"},
		{"name": DungeonTheme.s("barrage"), "desc": _shots_desc(p, more, "+20% damage") if more > 0 else "+20% damage", "apply": _epic_multi.bind(p), "icon": "multi"},
		{"name": "Berserker's rhythm", "desc": "The more you are hurt, the faster\nUp to +50% attack speed, +15% always", "apply": _epic_rate.bind(p), "icon": "rate"},
		{"name": "Troll blood", "desc": "+60 max health\nFull heal now", "apply": _epic_health.bind(p), "icon": "health"},
		{"name": "Boots of the gale", "desc": ("" if _speed_maxed(p) else "+20% move speed\n") + "+1 jump" + ("\n-30% hero move cooldown" if p.slide_cd_mult > Player.MOVE_CD_MIN + 0.001 else ""), "apply": _epic_speed.bind(p), "icon": "speed"},
		{"name": "Dragon's hoard", "desc": "+60 coins\n2x pickup range\n+20% experience", "apply": _epic_sack.bind(p), "icon": "coin"},
		{"name": "Assassin's eye", "desc": "+20% crit chance\nCrits deal 2.5x", "apply": _epic_crit.bind(p), "icon": "crit"},
		{"name": "Hydra fangs", "desc": "Pierce +2 enemies\n+25% damage", "apply": _epic_hydra.bind(p), "icon": "multi"},
		{"name": "Heart of the mountain", "desc": ("-25% damage taken\n" if p.dmg_taken > Player.TAKEN_MIN + 0.001 else "") + "+40 max health", "apply": _epic_mountain.bind(p), "icon": "health"},
	])

func _ms_blades(p: Player) -> void:
	if p.blades > 0:
		p.blade_mult += 0.5
	p.blades += 2
func _ms_blossom(p: Player) -> void:
	if p.blossom:
		p.blossom_dmg += 0.15
	p.blossom = true
func _ms_glass(p: Player) -> void:
	p.add_damage(0.5)
	p.max_hp *= 0.7
	p.hp = minf(p.hp, p.max_hp)

func _up_damage(p: Player) -> void:
	p.add_damage(0.2)
func _up_rate(p: Player) -> void:
	p.add_rate(0.15)
func _up_multi(p: Player) -> void:
	p.projectiles = mini(p.projectiles + 1, SHOTS_MAX)
	if p.weapon in ["cleave", "slam", "spin", "orbs"]:   # (a wider swing alone is a weak pick)
		p.add_damage(0.12)
func _up_speed(p: Player) -> void:
	p.add_speed(0.1)
	p.slide_cd_mult *= 0.8
func _up_health(p: Player) -> void:
	p.regen += 0.5
	p.max_hp += 25.0
	p.hp = minf(p.max_hp, p.hp + 25.0)
func _up_magnet(p: Player) -> void:
	p.pickup_range *= 1.75
	p.coin_luck += 0.4
	p.add_speed(0.05)
func _up_jump(p: Player) -> void:
	p.max_jumps += 1

func _up_second_wind(p: Player) -> void:
	if p.second_wind:
		p.max_hp += 30.0
		p.hp += 30.0
	p.second_wind = true
func _epic_hydra(p: Player) -> void:
	p.pierce_bonus += 2
	p.add_damage(0.25)
func _epic_mountain(p: Player) -> void:
	p.dmg_taken *= 0.75
	p.max_hp += 40.0
	p.hp += 40.0

func _epic_damage(p: Player) -> void:
	p.add_damage(0.45)
func _epic_multi(p: Player) -> void:
	p.projectiles = mini(p.projectiles + 2, SHOTS_MAX)
	p.add_damage(0.2)
func _epic_rate(p: Player) -> void:
	p.add_rate(0.15)
	p.berserk += 0.5
func _epic_health(p: Player) -> void:
	p.max_hp += 60.0
	p.hp = p.max_hp
func _epic_speed(p: Player) -> void:
	p.add_speed(0.2)
	p.slide_cd_mult *= 0.7
	p.max_jumps += 1
func _epic_sack(p: Player) -> void:
	p.coins += 60
	p.xp_mult += 0.2
	p.pickup_range *= 2.0
func _up_crit(p: Player) -> void:
	p.crit_chance = minf(Player.CRIT_MAX, p.crit_chance + 0.1)
func _epic_crit(p: Player) -> void:
	p.crit_chance = minf(Player.CRIT_MAX, p.crit_chance + 0.2)
	p.crit_mult = maxf(p.crit_mult, 2.5)
