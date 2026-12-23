extends Node3D
## Builds the arena, HUD and menus, and runs the round system.

# ---- Round tuning (edit freely) ----
const ROUND_BASE := 4.0         # enemies in round 0 (2026-12-20: was 3)
const ROUND_GROWTH := 2.0       # extra enemies per round (2026-12-20: was 1.5; round 1 = 6, round 5 = 14, round 10 = 24)
const HOUND_EVERY := 5          # every 5th round is a hound round
const BOSS_EVERY := 10          # every 10th round is a boss round (wins over hounds)
const BOSS_HP_BASE := 80.0
const BOSS_HP_PER_ROUND := 12.0
const BOSS2_EVERY := 20         # every 20th round brings the second boss instead
const BOSS2_HP_MULT := 1.25     # second boss has this much more health
const BOSS1_HP_MULT := 1.5      # the Spore Matriarch (2026-12-21: was 1.0, far too weak)
const BOSS1_SPEED := 3.4        # (was 2.8; 3.7 felt a touch fast)
const BOSS2_SPEED := 3.4        # second boss walk speed (2026-12-20: was 2.3, far too slow; see enemy.gd BOSS2_*)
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
const SWARM_EVERY := 7          # every 7th round (unless it's a hound or boss round) is mostly bugs

# Mini bosses (2026-12-20): every MINI_EVERY rounds, a big, named, glowing copy of a normal
# kind with its own moves (enemy.gd MINI_*) and a rich drop. Those rounds are all hound or
# boss rounds already: on hound rounds (5, 15, 25...) it leads the pack from the start; on
# boss rounds (10, 20, 30...) it joins once the boss is down to MINI_AT_BOSS_HP of its health.
const MINI_EVERY := 5
const MINI_KINDS := ["hound", "grunt", "spitter"]   # in turn: round 5 hound, 10 grunt, 15 spitter, 20 hound...
const MINI_HP_BASE := 30.0      # health (times the map's health scaling, like bosses)
const MINI_HP_PER_ROUND := 6.0
const MINI_DMG := 1.5           # hits this much harder than its kind
const MINI_SPEED := {"hound": 0.8, "grunt": 1.15, "spitter": 1.1}   # times its kind's speed
const MINI_AT_BOSS_HP := 0.5
var _mini_pending := false

# Elites (2026-12-20): from ELITE_FROM, some spawns come bigger with a gold outline
const ELITE_FROM := 12
const ELITE_CHANCE := 0.02      # share of spawns per round from ELITE_FROM (round 12: 2%, 20: 18%)...
const ELITE_CHANCE_MAX := 0.35  # ...up to this
const ELITE_HP := 2.0
const ELITE_SPEED := 1.12
const ELITE_DMG := 1.3

# Day and night (seconds). Night: lights dim, fungus glows, enemies come faster, more bugs fly
# and every enemy drops an extra coin. All of these numbers are first guesses.
const DAY_LEN := 150.0
const NIGHT_LEN := 75.0
const DUSK_LEN := 12.0             # fade time at each end of the night
const NIGHT_SPAWN_MULT := 0.75     # spawn gap at night (smaller = faster)
const NIGHT_BUG_MULT := 2.0
var clock := 20.0                  # seconds into the current day (runs start in the morning)
var is_night := false
var day_num := 1

# Difficulty: enemies grow every round from round 1, and each new map (every 20 rounds)
# multiplies everything again. First guesses, meant to roughly keep pace with level-ups.
const HP_PER_ROUND := 0.04         # +4% health per round, on top of each type's own growth
const DMG_PER_ROUND := 0.03        # +3% damage per round
const SPEED_PER_ROUND := 0.015     # +1.5% speed per round...
const SPEED_ROUND_CAP := 1.35      # ...up to +35%
const MAP_EVERY := 20              # rounds per map; after the boss of round 20, 40... you move on
const MAP_HP := 1.6                # per map reached: health x1.6
const MAP_DMG := 1.35              # damage x1.35
const MAP_SPEED := 1.1             # speed x1.1
var map_tier := 0                  # maps passed this run

# Late game (2026-12-20): past LATE_FROM the old caps stopped mattering and you could circle
# and wait. Now it keeps climbing. Rounds up to LATE_FROM play as before. First guesses.
const LATE_FROM := 15
const LATE_HP := 0.03              # +3% health per round past LATE_FROM (on top of HP_PER_ROUND)
const LATE_DMG := 0.025            # +2.5% damage per round past LATE_FROM
const LATE_SPEED := 0.005          # the SPEED_ROUND_CAP rises 0.5% a round past LATE_FROM...
const LATE_SPEED_MAX := 1.5        # ...up to +50%
const LATE_KIND_SPEED := 0.03      # each kind's own top speed (m/s) rises this much a round...
const LATE_KIND_SPEED_MAX := 1.0   # ...up to this much more
const SPAWN_GAP_FLOOR := 0.6       # shortest gap between spawns (normal rounds)...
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
const CROWD_CAP := 80   # Crowd: most enemies alive at once (was 30). Guess.
const REROLL_COST := 3    # coins for the first reroll of a run...
const REROLL_STEP := 3    # ...and each one after costs this much more (2026-12-21: no endless rerolling)
func reroll_cost(p: Player) -> int:
	return REROLL_COST + REROLL_STEP * p.rerolls

# ---- Altar shop (spend coins at the centerpiece; prices are guesses) ----
const ALTAR_POS := Vector3(0, 0, -20)   # same spot as the centerpiece in scenery.gd
const ALTAR_RANGE := 7.0
const SHOP_HEAL_COST := 10       # heal 40
const SHOP_HEAL_AMOUNT := 40.0
const SHOP_RUSH_COST := 8        # rush buff (how long and strong it is grows with the round: Player.RUSH_*)
# Healing draught scaling (2026-12-20), so it stays worth buying late in a run:
# heal = SHOP_HEAL_AMOUNT + SHOP_HEAL_MAX_HP_FRAC x max health + SHOP_HEAL_PER_ROUND x round
const SHOP_HEAL_MAX_HP_FRAC := 0.25
const SHOP_HEAL_PER_ROUND := 3.0
const SHOP_BLESS_COST := 25      # pick 1 of 3 upgrades...
const SHOP_BLESS_STEP := 15      # ...and each one costs this much more than the last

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
var pending: Array = []   # queued menus: "level", "milestone", "chest", "relic", "shop", "merchant", "blessing"
var choices: Array = []
var blessings_bought: int = 0
var prompt_label: Label

var hud: GameHud          # screen-frame HUD and upgrade cards (hud.gd)
var center_label: Label
var flash: ColorRect
var menu: Control         # the card overlay; visible while an upgrade or shop menu is open
var menus: GameMenus   # title screen, pause menu, settings (menus.gd)
const DEV_TOOLS := preload("res://dev_tools.gd")   # testing panel (F1 or `) and --round=N etc. launch args
var dev: Node
const PROTOTYPES := preload("res://prototypes.gd")   # hearts, shrine, evolutions, boss entrance, lighting (F1 > Extra features)
var proto: Node
var dev_force_kind := ""   # set by dev_tools.gd: the next round's kind (normal, hounds, swarm, boss, boss2)

func _ready() -> void:
	# Physics interpolation (project.godot) is for what moves on the physics tick: heroes,
	# enemies, shots (they turn it on themselves). The map, pickups and effects move every
	# frame or not at all, so they stay as they are.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	Engine.set_meta("map_offset", 0)   # every run starts on the look picked on the title screen
	var joined := Net.is_client() and not Net.welcome.is_empty()
	if joined:   # joining someone's run: their map, as far along as they are
		map_tier = int(Net.welcome["map_tier"])
		Engine.set_meta("map_offset", map_tier)
	dev = DEV_TOOLS.new()
	dev.main = self
	if not joined:
		dev.before_build()   # test setup: starting round and map (dev_tools.gd)
	for id in MeshyRig.SPECS:   # rig the Meshy enemy models now rather than mid-fight (only if one is in use)
		if id in [EnemySkins.choice("grunt"), EnemySkins.choice("boss")]:
			MeshyRig.prewarm(id)
	randomize()
	map_seed = int(Net.welcome["seed"]) if joined else randi()
	_setup_input()
	Settings.apply_all()
	scenery = Scenery.new()
	scenery.fx_on = Settings.get_value("fancy_fx")
	add_child(scenery)
	_build_map()
	# anti-aliasing is set by Settings ("antialias"; default MSAA 4x + FXAA as before)
	player = _add_hero(true, "")
	for i in (0 if Net.is_client() else _bot_count()):   # test teammates (player_bot.gd)
		var ids := Heroes.ids().filter(func(id): return id != player.hero_id)
		var bot := _add_hero(false, ids[i % ids.size()] if not ids.is_empty() else "")
		bot.global_position = Vector3(2.5 * (i + 1), 0.5, 1.5)
	scenery.sanctum.player = player
	scenery.weather.player = player
	scenery.weather.roll(false)
	set_omen("", 0)   # (the multipliers are static: a restart starts clean)
	if joined:
		scenery.weather.set_current(str(Net.welcome.get("weather", "Clear")))
		var om: Array = Net.welcome.get("omen", ["", 0])
		set_omen(str(om[0]), int(om[1]))
	_add_coin_markers()
	_build_hud()
	_banner_local(DungeonTheme.s("title"), 2.5)   # just the map's name (the controls list is in Pause > Controls)
	menus = GameMenus.new()
	add_child(menus)
	menus.setup(self)
	proto = PROTOTYPES.new()
	proto.main = self
	add_child(proto)
	add_child(dev)
	dev.after_build()   # test setup: level, coins, time, god mode, bots
	Sfx.mood = "run" if Engine.get_meta("skip_title", false) else "title"
	Sfx.start_music()
	if Engine.get_meta("skip_title", false):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED   # restart: straight into the run
	else:
		menus.show_title()
	if Net.is_host() or joined:   # online co-op (net.gd): the part of the game that talks to the others
		start_net()
		if joined and Net.welcome.get("ledge", false) and scenery.ledge != null:
			scenery.ledge.unlock()

# ---- Online co-op (step 3) ----
const NET_WORLD := preload("res://net_world.gd")
const NavGrid := preload("res://nav_grid.gd")   # enemy pathing across the floor   # (by path: a new class_name needs the editor to register it)
var net_world: Node        # net_world.gd while hosting or joined, else null
var map_seed := 0          # the map's layout comes from this, so a joined player builds the same one

## Build the map from the seed (each new map adds its number), then go back to real dice
func _build_map() -> void:
	seed(map_seed + map_tier * 7919)
	scenery.build()
	randomize()
	_build_nav()

## Enemy pathing grid (nav_grid.gd), once the new map's bodies are in the physics space.
## Only where the enemies think (solo and the host).
func _build_nav() -> void:
	NavGrid.current = null
	if Net.is_client():
		return
	var sc := scenery
	await get_tree().physics_frame
	await get_tree().physics_frame
	if is_instance_valid(sc) and sc == scenery:
		NavGrid.current = NavGrid.build(sc)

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
	scenery.sanctum.player = player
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
	return {"seed": map_seed, "theme": DungeonTheme.base_index(), "map_offset": map_tier, "map_tier": map_tier,
		"ledge": scenery.ledge != null and scenery.ledge.unlocked, "weather": scenery.weather.current,
		"omen": [omen, omen_rounds]}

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
	if scenery.sanctum.player == p:
		scenery.sanctum.player = player
	p.queue_free()

## A joined player's hero on the host: moved by its player, fighting here
func is_remote(p: Player) -> bool:
	return p != null and p.net_puppet and p.net_peer > 1

func _setup_input() -> void:
	# action name: list of keys that trigger it
	var keys := {
		"fwd": [KEY_W], "back": [KEY_S], "left": [KEY_A], "right": [KEY_D],
		"jump": [KEY_SPACE], "slide": [KEY_SHIFT, KEY_CTRL, KEY_C], "restart": [KEY_R], "interact": [KEY_E], "ability": [KEY_Q],
		"look_left": [KEY_LEFT], "look_right": [KEY_RIGHT], "look_up": [KEY_UP], "look_down": [KEY_DOWN],
	}
	keys["pause"] = [KEY_ESCAPE]
	_pad_ui()
	for action in keys:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action, 0.25)   # 0.25 = stick deadzone
		for k in keys[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(action, ev)
		# Controller (Xbox names; PlayStation: A=Cross, B=Circle, X=Square, Y=Triangle)
		for j in PADS.get(action, []):
			var jev: InputEvent
			if j is Vector2i:   # (axis, direction)
				jev = InputEventJoypadMotion.new()
				jev.axis = j.x
				jev.axis_value = float(j.y)
			else:
				jev = InputEventJoypadButton.new()
				jev.button_index = j
			jev.device = -1   # any controller
			InputMap.action_add_event(action, jev)

## Makes sure the menu actions answer to a controller (B = back, A = press)
func _pad_ui() -> void:
	var want := [["ui_cancel", JOY_BUTTON_B], ["ui_accept", JOY_BUTTON_A],
		["ui_up", JOY_BUTTON_DPAD_UP], ["ui_down", JOY_BUTTON_DPAD_DOWN],
		["ui_left", JOY_BUTTON_DPAD_LEFT], ["ui_right", JOY_BUTTON_DPAD_RIGHT],
		["ui_up", Vector2i(JOY_AXIS_LEFT_Y, -1)], ["ui_down", Vector2i(JOY_AXIS_LEFT_Y, 1)],
		["ui_left", Vector2i(JOY_AXIS_LEFT_X, -1)], ["ui_right", Vector2i(JOY_AXIS_LEFT_X, 1)]]
	for pair in want:
		var has := false
		for ev in InputMap.action_get_events(pair[0]):
			if pair[1] is int and ev is InputEventJoypadButton and ev.button_index == pair[1]:
				has = true
			elif pair[1] is Vector2i and ev is InputEventJoypadMotion and ev.axis == pair[1].x and signf(ev.axis_value) == float(pair[1].y):
				has = true
		if has:
			continue
		var jev: InputEvent
		if pair[1] is Vector2i:
			jev = InputEventJoypadMotion.new()
			jev.axis = pair[1].x
			jev.axis_value = float(pair[1].y)
		else:
			jev = InputEventJoypadButton.new()
			jev.button_index = pair[1]
		jev.device = -1
		InputMap.action_add_event(pair[0], jev)

## Controller layout: left stick moves, right stick turns the camera, A jump, B or RB slide,
## X interact, Y or RT ability, Start pause, Back (or Start on the game over screen) restart.
const PADS := {
	"fwd": [Vector2i(JOY_AXIS_LEFT_Y, -1), JOY_BUTTON_DPAD_UP], "back": [Vector2i(JOY_AXIS_LEFT_Y, 1), JOY_BUTTON_DPAD_DOWN],
	"left": [Vector2i(JOY_AXIS_LEFT_X, -1), JOY_BUTTON_DPAD_LEFT], "right": [Vector2i(JOY_AXIS_LEFT_X, 1), JOY_BUTTON_DPAD_RIGHT],
	"look_left": [Vector2i(JOY_AXIS_RIGHT_X, -1)], "look_right": [Vector2i(JOY_AXIS_RIGHT_X, 1)],
	"look_up": [Vector2i(JOY_AXIS_RIGHT_Y, -1)], "look_down": [Vector2i(JOY_AXIS_RIGHT_Y, 1)],
	"jump": [JOY_BUTTON_A], "slide": [JOY_BUTTON_B, JOY_BUTTON_RIGHT_SHOULDER], "interact": [JOY_BUTTON_X],
	"ability": [JOY_BUTTON_Y, Vector2i(JOY_AXIS_TRIGGER_RIGHT, 1)], "restart": [JOY_BUTTON_BACK],
	"pause": [JOY_BUTTON_START],
}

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
	return "D-pad and A" if using_pad else "Keys 1-%d" % n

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
	if not Player.living(get_tree()).is_empty():
		var mine := "You're down!\nA teammate can stand on you for %d s (or pay %d coins) to revive you. Or wait for the round to end." % [roundi(p.revive_need()), revive_cost()]
		var theirs := "%s is down!" % p.display_name()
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

# ---- Spectating (co-op, 2026-12-19) ----
# Down while teammates fight on: your camera follows one of them until the round is cleared
# and you get back up. Space / A / a click moves on to the next teammate still standing.
var spectating: Player = null

func _update_spectate() -> void:
	var want: Player = null
	if player.is_dead and not game_over:
		var team := Player.living(get_tree())
		if not team.is_empty():
			want = spectating if spectating != null and is_instance_valid(spectating) and team.has(spectating) else team[0]
	if want != spectating:
		spectating = want
		player.spectate(want)

func _spectate_input(event: InputEvent) -> bool:
	if spectating == null or game_over or menus.is_open():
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
	if spectating == null or game_over:
		return ""
	var line := "Watching %s      %s: next teammate" % [spectating.display_name(), "A" if using_pad else "Space or click"]
	var need := player.revive_need()
	if player.revive_progress > 0.01:
		line += "\nA teammate is reviving you: %.1f / %d s" % [minf(player.revive_progress, need), roundi(need)]
	else:
		line += "\nRevive: a teammate stands on you %d s or pays %d coins. Or wait for the round to end." % [roundi(need), revive_cost()]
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
		var helped := false
		for p in players:
			if p != d and is_instance_valid(p) and not p.is_dead and _on_body(p, d):
				helped = true
				break
		if helped:
			d.revive_progress += delta
			if d.revive_progress >= d.revive_need():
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
		_banner("%s paid %d coins: %s is back up!" % [paid_by.display_name(), revive_cost(), d.display_name()], 2.5)
	else:
		_banner("%s is back up!" % d.display_name(), 2.5)

## The hero to put things in front of (the hound chest): yours, or a teammate still standing
func _lead_hero() -> Player:
	if not player.is_dead:
		return player
	var team := Player.living(get_tree())
	return team[0] if not team.is_empty() else player

func _team_kills() -> int:
	var n := 0
	for p in players:
		n += p.kills
	return n

func _process(delta: float) -> void:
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
		_update_day(delta)
		_check_ledge()
		_check_pouches()
		_update_revives(delta)
		banner_t -= delta
		if banner_t <= 0.0 and _banner_on:
			_banner_on = false
			hud.show_banner("")
		if round_active:
			_update_round(delta)
		else:
			intermission -= delta
			if intermission <= 0.0:
				_start_round()
	_update_menu_hold(delta)
	_update_hud()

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
		if not (round_active and round_kind == "boss"):
			_banner(("Night falls. The spores wake: more enemies, double coins." if night else "Dawn. Light seeps back through the cracks.")
				+ ("\n" + line if line != "" else ""), 3.0)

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
	scenery.set_daylight(d)

## "DAY 1:20" / "NIGHT 0:45": time left in the current phase, for the HUD
func day_text() -> String:
	var left := (DAY_LEN - clock) if not is_night else (DAY_LEN + NIGHT_LEN - clock)
	var w := scenery.weather.current if scenery != null and scenery.weather != null else "Clear"
	var om := "" if omen == "" else "   OMEN: %s (%d)" % [omen.to_upper(), omen_rounds]
	return "%s %d:%02d%s%s" % ["NIGHT" if is_night else "DAY", floori(left / 60.0), int(left) % 60, "" if w == "Clear" else "   " + w.to_upper(), om]

## Move the run to the next map: new look and layout, tougher enemies, everything else kept
func _teleport() -> void:
	if game_over:
		return
	if not Net.is_client():
		_merchant_leave()
	map_tier += 1
	Engine.set_meta("map_offset", map_tier)
	if Net.is_host():   # joined players build the same new map
		Net.event_all("teleport", [map_tier])
	# Loot on the ground comes with you (it used to vanish: a relic still flying to you, or the
	# pouch you hadn't walked to yet). Joined screens drop their copies; the host's come again.
	var loot: Array = [] if Net.is_client() else get_tree().get_nodes_in_group("pickups") + get_tree().get_nodes_in_group("pouches")
	for g in (["enemies", "pickups", "pouches"] if Net.is_client() else ["enemies"]):
		for n in get_tree().get_nodes_in_group(g):
			n.queue_free()
	for c in get_children():
		if c is Projectile:
			c.queue_free()
	for mk in _markers:
		if is_instance_valid(mk):
			mk.queue_free()
	_markers.clear()
	var old := scenery
	remove_child(old)
	old.queue_free()
	scenery = Scenery.new()
	scenery.fx_on = Settings.get_value("fancy_fx")
	add_child(scenery)
	move_child(scenery, 0)
	_build_map()
	scenery.sanctum.player = player
	scenery.weather.player = player
	var w := scenery.weather.roll(is_night)
	if Net.is_host():
		Net.event_all("weather", [w])
	scenery.daylight = -1.0
	_add_coin_markers()
	for i in players.size():   # everyone lands together in the middle of the new map
		var p := players[i]
		if not (Net.is_client() and p.net_puppet):   # (others' heroes are placed by their own players)
			p.place_at(Vector3(2.5 * i, 0.5, 0))
		p.invuln = 2.0
	for n: Node3D in loot:
		var a := randf() * TAU
		if n is Pickup:
			n.attracted = true
			n.player = players.pick_random()   # (it finds someone standing if they're down)
			n.global_position = n.player.global_position + Vector3(cos(a) * 3.0, 1.0, sin(a) * 3.0)
		else:   # a pouch: a few steps off, inside the open start area
			n.global_position = Vector3(cos(a) * 4.5, 0.0, sin(a) * 4.5)
	if not Net.is_client():   # (a joined screen gets these from the host)
		Fx.shockwave(self, Vector3(0, 0.1, 0), 8.0, DungeonTheme.c("light"))
		Sfx.play("mega")
	player.add_trauma(0.5)
	_banner("You fall deeper: %s\nMap %d. Enemies hit %d%% harder and have %d%% more health." % [
		DungeonTheme.s("title"), map_tier + 1, roundi((pow(MAP_DMG, map_tier) - 1.0) * 100.0), roundi((pow(MAP_HP, map_tier) - 1.0) * 100.0)], 5.0)
	if not Net.is_client() and not round_active and round_num >= MERCHANT_FROM:   # the merchant sets up on the new map
		var sc := scenery
		for i in 3:   # (its bodies are in the physics space by then)
			await get_tree().physics_frame
		if sc == scenery and not round_active and not game_over:
			_spawn_merchant(5.0)

func _round_count() -> int:
	var base := int(ROUND_BASE + round_num * ROUND_GROWTH)
	var n := base
	if round_kind == "hounds":
		n = int(base * 1.3)
	elif round_kind == "boss":
		n = maxi(3, int(base * 0.3))   # only a few grunts so the boss is the main event
	return int(n * _team(TEAM_COUNT))

func _start_round() -> void:
	_merchant_leave()
	round_num += 1
	scenery.sanctum.round_num = round_num
	scenery.sanctum.dmg_scale = _difficulty(false).z
	if round_num % BOSS_EVERY == 0:
		round_kind = "boss"
	elif round_num % HOUND_EVERY == 0:
		round_kind = "hounds"
	elif round_num % SWARM_EVERY == 0:
		round_kind = "swarm"
	else:
		round_kind = "normal"
	var forced := dev_force_kind   # testing panel (dev_tools.gd)
	dev_force_kind = ""
	if forced != "":
		round_kind = "boss" if forced == "boss2" else forced
	to_spawn = _round_count()
	_round_team = _team(TEAM_COUNT)
	spawn_cd = 1.0
	round_active = true
	_mini_pending = round_num % MINI_EVERY == 0
	match round_kind:
		"hounds":
			Sfx.play("howl")
			_banner("Round %d: %s!\nFast but fragile. Clear them for a treasure chest." % [round_num, DungeonTheme.s("hounds")], 3.5)
			if _mini_pending:
				_spawn_mini()
		"boss":
			Sfx.play("boss_roar")
			for p in players:
				p.add_trauma(0.6)
			var second := round_num % BOSS2_EVERY == 0 or forced == "boss2"
			var bname: String = Enemy.boss2_name() if second else DungeonTheme.s("boss")
			boss_title = bname
			_banner("Round %d: %s!\nDefeat it for a relic." % [round_num, bname.to_upper()], 4.0)
			boss = _spawn_enemy("boss2" if second else "boss")
			Sfx.set_mood("boss")
			if not scenery.sanctum.sealed:
				scenery.sanctum.lock_for_boss(true)
				_banner("Round %d: %s!\nThe %s shuts while it lives. Nowhere to hide." % [round_num, bname.to_upper(), Sanctum.room_name()], 4.0)
		"swarm":
			Sfx.play("howl", -4.0, 1.6)
			_banner("Round %d: %s!\nThey dive at you from above." % [round_num, DungeonTheme.get_data().get("bugs", "SWARM")], 3.5)
		_:
			Sfx.play("round_start")
			_banner("Round %d" % round_num, 2.5)
	_roll_omen()

# ---- Omens (2026-12-20) ----
# Rare weather-like events that change the fight for 1 or 2 rounds: some help the enemies,
# some help the heroes, some weaken the heroes. Rolled by the host when a round starts (not on
# boss rounds), shown in a banner and on the HUD next to the clock, and sent to joined players
# (hero speed is applied on each player's own screen). Numbers are first guesses.
const OMEN_CHANCE := 0.15   # chance a round starts one (when none is running)
const OMEN_FROM := 3        # not before this round
const OMENS := {
	"Blood moon": {"desc": "Enemies are faster and hit harder", "e_speed": 1.2, "e_dmg": 1.3, "bad": true},
	"Frenzied rot": {"desc": "Enemies are much faster", "e_speed": 1.35, "bad": true},
	"Iron spores": {"desc": "Enemies hit much harder", "e_dmg": 1.5, "bad": true},
	"Spore bloom": {"desc": "Heroes are faster and hit harder", "h_speed": 1.15, "h_dmg": 1.3},
	"Hunter's wind": {"desc": "Heroes move much faster", "h_speed": 1.25},
	"Leaden air": {"desc": "Heroes are slowed", "h_speed": 0.82, "bad": true},
	"Withering": {"desc": "Heroes deal less damage", "h_dmg": 0.75, "bad": true},
}
var omen := ""          # the omen running now, "" for none
var omen_rounds := 0    # rounds it still lasts, counting this one

func _roll_omen() -> void:
	if Net.is_client() or omen != "" or round_num < OMEN_FROM or round_kind == "boss" or randf() > OMEN_CHANCE:
		return
	set_omen(OMENS.keys().pick_random(), randi_range(1, 2))
	var o: Dictionary = OMENS[omen]
	var rounds := "this round" if omen_rounds == 1 else "%d rounds" % omen_rounds
	get_tree().create_timer(2.8, false).timeout.connect(func():
		if omen != "":
			Sfx.play("howl" if o.get("bad", false) else "powerup", -6.0, 0.7)
			_banner("OMEN: %s\n%s (%s)." % [omen.to_upper(), o["desc"], rounds], 3.5))

## Start (or with "" end) an omen: sets the speed and damage numbers everyone uses
func set_omen(o_name: String, rounds: int) -> void:
	omen = o_name if OMENS.has(o_name) else ""
	omen_rounds = rounds if omen != "" else 0
	var o: Dictionary = OMENS.get(omen, {})
	Enemy.omen_speed = o.get("e_speed", 1.0)
	Enemy.omen_dmg = o.get("e_dmg", 1.0)
	Player.omen_speed = o.get("h_speed", 1.0)
	Player.omen_dmg = o.get("h_dmg", 1.0)
	if Net.is_host():
		Net.event_all("omen", [omen, omen_rounds])

## A round was cleared: the omen has one round less to go. Returns a line for the round's
## banner when it ends (its own banner was replaced by that one before anyone could see it).
func _omen_round_done() -> String:
	if omen == "" or Net.is_client():
		return ""
	omen_rounds -= 1
	if omen_rounds <= 0:
		var line := "\nThe %s passes." % omen.to_lower()
		set_omen("", 0)
		return line
	if Net.is_host():
		Net.event_all("omen", [omen, omen_rounds])
	return ""

## Safety net: one enemy caught somewhere (a crack in the cliffs, a hole) must never keep a round
## from ending. If it hasn't got 2 m from the same spot in 12 s with every hero far off, or at the
## end of a round has been far from everyone for 40 s, it comes up near a hero instead.
var _rescue_t := 0.0
func _rescue_stuck(delta: float) -> void:
	_rescue_t += delta
	if _rescue_t < 1.0:
		return
	_rescue_t = 0.0
	if scenery.sanctum.gate_down:   # they may be waiting at the gate
		return
	for e in get_tree().get_nodes_in_group("enemies"):
		var h := Player.nearest_living(get_tree(), e.global_position)
		if h == null or e.dead:
			continue
		var at: Vector3 = e.global_position
		var info: Array = e.get_meta("stuck", [at, 0.0, 0.0])   # where, seconds there, seconds far off
		var far := at.distance_to(h.global_position)
		var still: float = info[1] + 1.0 if far > 10.0 and at.distance_to(info[0]) < 2.0 else 0.0
		var away: float = info[2] + 1.0 if far > 14.0 and to_spawn <= 0 else 0.0
		if still >= 12.0 and e.kind in ["spitter", "shaman"] and h._can_see(e):
			still = 0.0   # (they stand off and shoot)
		if still >= 12.0 or away >= 40.0 or at.y < -30.0:
			var big: bool = e.kind == "boss" or e.kind == "boss2" or e.rank == 2
			for attempt in 30:
				var ang := randf() * TAU
				var r := randf_range(13.0, 20.0)
				var p := Vector3(clampf(h.global_position.x + cos(ang) * r, -Scenery.FLOOR + 5.0, Scenery.FLOOR - 5.0), 0.3,
					clampf(h.global_position.z + sin(ang) * r, -Scenery.FLOOR + 5.0, Scenery.FLOOR - 5.0))
				if _spot_is_clear(p, 2.6 if big else 1.2) and _room_to_stand(p, big) and _clear_of_heroes(p, 9.0):
					Fx.burst(self, p, DungeonTheme.c("floor_a"), 14, 4.0, 0.12)
					e.global_position = p + Vector3(0, 2.0 if e.kind == "bug" else 0.0, 0)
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
	var t: float = _team(TEAM_COUNT)
	if t != _round_team:   # someone joined or left mid-round: the rest of the round follows
		to_spawn = maxi(0, roundi(to_spawn * t / _round_team))
		_round_team = t
	spawn_cd -= delta
	if to_spawn > 0 and spawn_cd <= 0.0 and alive < _alive_cap():
		if _spawn_enemy("hound" if round_kind == "hounds" else _pick_normal_kind()) != null:
			to_spawn -= 1
			spawn_cd = _spawn_interval()
		else:   # no room anywhere just now: try again shortly (it used to be lost)
			spawn_cd = 0.25
	if round_kind == "boss":
		if boss == null or not is_instance_valid(boss) or boss.dead:
			_round_clear()
		elif _mini_pending and boss.hp < boss.max_hp * MINI_AT_BOSS_HP:
			_spawn_mini()
	elif to_spawn == 0 and alive == 0:
		_round_clear()

var _round_team := 1.0   # TEAM_COUNT when this round's count was set

## The round's mini boss (MINI_EVERY). Off a boss round, it gets the boss health bar.
func _spawn_mini() -> void:
	_mini_pending = false
	var mk: String = MINI_KINDS[(floori(float(round_num) / MINI_EVERY) - 1) % MINI_KINDS.size()]
	var e := _spawn_enemy(mk, 2)
	if e == null:
		return
	e.title = Enemy.MINI_NAMES.get(mk, "The Champion")
	Sfx.play("boss_roar", -4.0, 1.3)
	for p in players:
		p.add_trauma(0.3)
	if round_kind == "boss":
		_banner("%s answers the call!\nA mini boss joins the fight." % e.title.to_upper(), 3.0)
	else:
		boss = e
		boss_title = e.title
		if round_kind == "hounds":
			_banner("Round %d: %s, led by %s!\nKill it for a rich drop. Clear them all for a treasure chest." % [round_num, DungeonTheme.s("hounds"), e.title.to_upper()], 4.0)
		else:
			_banner("Round %d: %s!\nA mini boss. Kill it for a rich drop." % [round_num, e.title.to_upper()], 4.0)

# Mix of enemies in normal rounds (and the grunts that come with a boss)
func _pick_normal_kind() -> String:
	if round_kind == "swarm" and randf() < 0.75:
		return "bug"
	var r := randf()
	if round_num >= BUG_FROM and randf() < BUG_CHANCE * (NIGHT_BUG_MULT if is_night else 1.0):
		return "bug"
	if round_num >= LATE_HOUND_FROM and randf() < minf(LATE_HOUND * (round_num - LATE_HOUND_FROM + 1), LATE_HOUND_MAX):
		return "hound"   # late game: fast ones mixed in, so running in circles doesn't save you
	if round_num >= SHAMAN_FROM and randf() < SHAMAN_CHANCE \
			and get_tree().get_nodes_in_group("enemies").filter(func(e): return e.kind == "shaman").size() < SHAMAN_MAX:
		return "shaman"
	if round_num >= BURROWER_FROM and randf() < BURROWER_CHANCE:
		return "burrower"
	var late_mix := minf(LATE_MIX * _late_rounds(), LATE_MIX_MAX)
	if round_num >= BLOATER_FROM and r < BLOATER_CHANCE + late_mix:
		return "bloater"
	if round_num >= SPITTER_FROM and r < BLOATER_CHANCE + SPITTER_CHANCE + late_mix * 2.0:
		return "spitter"
	return "grunt"

func _alive_cap() -> int:
	var t: float = _team(TEAM_COUNT)
	if round_kind == "hounds":
		return int(16 * t)
	if round_kind == "boss":
		return int(4 * t) + 1   # boss counts as one
	return mini(int((8 + round_num * 2.5) * t), CROWD_CAP)   # (2026-12-20: was 6 + 2 a round; first: 6 + round_num, up to 30)

func _spawn_interval() -> float:
	var g: float = _team(TEAM_GAP)
	if round_kind == "hounds":
		return 0.7 * g
	if round_kind == "boss":
		return 5.0 * g
	var gap_floor := maxf(SPAWN_GAP_FLOOR - LATE_GAP * _late_rounds(), SPAWN_GAP_LATE_MIN)
	return maxf(gap_floor, 1.8 - round_num * 0.06) * (NIGHT_SPAWN_MULT if is_night else 1.0) * g

func _round_clear() -> void:
	round_active = false
	Sfx.set_mood("run")
	scenery.sanctum.lock_for_boss(false)   # the room opens again after a boss
	intermission = BREAK_TIME
	var moving_on := round_kind == "boss" and round_num % MAP_EVERY == 0   # (then it comes to the next map: _teleport)
	if round_num >= MERCHANT_FROM and not Net.is_client() and not moving_on:
		_spawn_merchant(3.0)
	Sfx.play("round_clear")
	var omen_line := _omen_round_done()
	for p in get_tree().get_nodes_in_group("pickups"):
		p.attracted = true   # leftover loot flies to you
	for p in players:   # heroes who went down get back up
		if p.is_dead:
			p.revive(0.5)
		p.revive_tier = maxi(0, p.revive_tier - 1)   # and the next stand-on revive is one step quicker (never under 5 s)
		p.revive_progress = 0.0
	if round_kind == "boss":
		for e in get_tree().get_nodes_in_group("enemies"):
			e.remove_from_group("enemies")
			e.queue_free()   # leftover grunts vanish with their boss
		_banner("%s defeated!" % boss_title + omen_line, 3.0)
		if moving_on:
			intermission = BREAK_TIME
			get_tree().create_timer(3.0, false).timeout.connect(_teleport)
	elif round_kind == "hounds":
		var lead := _lead_hero()
		_spawn_pickup("chest", lead.global_position + Basis(Vector3.UP, lead.yaw) * Vector3(0, 1.2, -3.0))
		_banner("Hound round cleared! Grab the treasure chest." + omen_line, 3.0)
	else:
		_banner("Round %d cleared" % round_num + omen_line, 2.0 if omen_line == "" else 3.0)

func _spawn_pickup(kind: String, pos: Vector3) -> void:
	var p := Pickup.new()
	p.kind = kind
	add_child(p)   # (it flies to the nearest hero by itself)
	p.global_position = pos

func _spot_is_clear(pos: Vector3, margin: float = 1.2) -> bool:
	for b in scenery.blockers:
		if Vector2(pos.x - b.x, pos.z - b.y).length() < b.z + margin:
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
	var hp := (1.0 + HP_PER_ROUND * r + LATE_HP * late) * pow(MAP_HP, map_tier)
	if boss_kind:
		hp = pow(MAP_HP, map_tier)   # boss health already grows per round (BOSS_HP_PER_ROUND)
	var spd_cap := minf(SPEED_ROUND_CAP + LATE_SPEED * late, LATE_SPEED_MAX)
	var spd := minf(1.0 + SPEED_PER_ROUND * r, spd_cap) * pow(MAP_SPEED, map_tier)
	var dmg := (1.0 + DMG_PER_ROUND * r + LATE_DMG * late) * pow(MAP_DMG, map_tier)
	return Vector3(hp, spd, dmg)

# Co-op: more heroes, more enemies that hit harder (2026-12-20: health no longer scales with
# the team). Index = heroes in the run - 1, read when used, so a player who joins mid-run
# counts from then on. Solo is 1.0 everywhere. First guesses.
const TEAM_COUNT := [1.0, 1.9, 2.7, 3.4]   # enemies per round and alive at once (2026-12-20: was 1.7, 2.3, 2.9)
const TEAM_GAP := [1.0, 0.8, 0.68, 0.6]    # gap between spawns, smaller = faster (was 0.85, 0.75, 0.68)
const TEAM_DMG := [1.0, 1.25, 1.45, 1.65]   # enemy damage (bosses too), as they hit (enemy.gd team_dmg; was 1.2, 1.35, 1.5)
func _team(table: Array) -> float:
	return table[clampi(players.size(), 1, table.size()) - 1]

## No hero standing within dist of pos (heroes who are down don't count)
func _clear_of_heroes(pos: Vector3, dist: float) -> bool:
	for p in Player.living(get_tree()):
		if pos.distance_to(p.global_position) < dist:
			return false
	return true

const SPAWN_AHEAD := 0.6   # share of spawns that come in ahead of a hero who is running
## rank: 0 a normal spawn (may come as an elite late on), 2 a mini boss (_spawn_mini)
func _spawn_enemy(kind: String, rank: int = 0) -> Enemy:
	var pos := Vector3.ZERO
	var ok := false
	var big := kind == "boss" or kind == "boss2" or rank == 2
	var dist_min := 18.0 if big else 22.0
	# Once the upper ring is open, about a third of the small fry come in up there
	var on_ring: bool = not big and Ledge.current != null and Ledge.current.unlocked and randf() < 0.33
	# ground spawns come in round one hero picked at random (round you, when you're alone)
	var team := Player.living(get_tree())
	var who: Player = team.pick_random() if not team.is_empty() else player
	var anchor: Vector3 = who.global_position
	# a hero on the run meets most of them head-on: wide laps used to leave every spawn behind
	var run: Vector3 = Enemy.run_ahead(who)
	var ahead: bool = not big and run != Vector3.ZERO and randf() < SPAWN_AHEAD
	for attempt in 20:   # keep trying until the spot isn't inside a pillar
		if on_ring:
			var side := randi() % 4
			pos = Ledge.side_point(side, randf_range(-Scenery.ARENA + 3.0, Scenery.ARENA - 3.0),
				randf_range(2.5, 8.0), Scenery.RING_H + 0.3)   # depth past the cliff edge: the walkway, clear of the outer-wall rock (Scenery.RING_CLEAR)
			if _clear_of_heroes(pos, dist_min):
				ok = true
				break
			continue
		var ang := randf() * TAU
		if ahead and attempt < 12:
			ang = atan2(run.z, run.x) + randf_range(-0.6, 0.6)
		var r := randf_range(dist_min, dist_min + 8.0)
		pos = Vector3(anchor.x, 0.0, anchor.z) + Vector3(cos(ang) * r, 0.3, sin(ang) * r)
		# ground floor only: the ring band (FLOOR..ARENA) is solid rock down here
		pos.x = clampf(pos.x, -Scenery.FLOOR + 3.0, Scenery.FLOOR - 3.0)
		pos.z = clampf(pos.z, -Scenery.FLOOR + 3.0, Scenery.FLOOR - 3.0)
		if _spot_is_clear(pos, 2.6 if big else 1.2) and _room_to_stand(pos, big) and _clear_of_heroes(pos, dist_min * 0.6):   # a boss is 3 m across
			ok = true
			break
	if not ok and not big:
		return null
	if not ok:   # a boss must come: search the whole floor for room (it used to appear at the
		# last random spot tried, which could be inside a pillar or the sealed room)
		for attempt in 200:
			var p2 := Vector3(randf_range(-Scenery.FLOOR + 5.0, Scenery.FLOOR - 5.0), 0.3, randf_range(-Scenery.FLOOR + 5.0, Scenery.FLOOR - 5.0))
			if _spot_is_clear(p2, 2.6) and _room_to_stand(p2, true) and _clear_of_heroes(p2, 12.0):
				pos = p2
				break
	var e := Enemy.new()
	e.kind = kind
	e.target = Player.nearest_living(get_tree(), pos)
	match kind:   # (top speeds rise slowly late in a run: _speed_cap)
		"hound":
			e.hp = 1.0 + round_num * 0.15
			e.speed = minf(7.5 + round_num * 0.1, _speed_cap(10.0))
		"boss":   # (2026-12-21 overhaul: was 1x health and 2.8 speed)
			e.hp = (BOSS_HP_BASE + BOSS_HP_PER_ROUND * round_num) * BOSS1_HP_MULT
			e.speed = BOSS1_SPEED
		"boss2":
			e.hp = (BOSS_HP_BASE + BOSS_HP_PER_ROUND * round_num) * BOSS2_HP_MULT
			e.speed = BOSS2_SPEED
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
	e.hp *= dif.x
	e.speed *= dif.y
	e.power = dif.z
	if rank == 2:   # mini boss: its own health, a little faster or slower, harder hits
		e.rank = 2
		e.hp = (MINI_HP_BASE + MINI_HP_PER_ROUND * round_num) * dif.x
		e.speed *= float(MINI_SPEED.get(kind, 1.0))
		e.power *= MINI_DMG
	elif not big and round_num >= ELITE_FROM and randf() < minf(ELITE_CHANCE * (round_num - ELITE_FROM + 1), ELITE_CHANCE_MAX):
		e.rank = 1
		e.affix = Enemy.AFFIXES.keys().pick_random()
		e.hp *= ELITE_HP
		e.speed *= ELITE_SPEED
		e.power *= ELITE_DMG
	add_child(e)
	if kind == "bug":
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
		hud.show_banner(text.replace("{key}", "X" if using_pad else "E"))   # (each screen says its own button)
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
	prompt_label.text = pr.replace("{key}", "X" if using_pad else "E")
	prompt_label.visible = pr != ""
	hud.show_spectate(_spectate_text())
	var tags := spectating != null and not game_over   # spectating: name and health over the heroes still up
	var coop := players.size() > 1 and not game_over
	var cost := revive_cost()
	for p in players:
		if is_instance_valid(p):
			p.update_overlay(tags and p != player, coop, cost, Net.online() and p != player)
	hud.refresh(self)

func _on_damaged() -> void:
	flash.color.a = 0.3
	create_tween().tween_property(flash, "color:a", 0.0, 0.3)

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
		"time": int(elapsed), "look": DungeonTheme.s("title")}
	HighScores.submit(run)
	Heroes.record_best(player.hero_id, run)

func _on_died() -> void:
	game_over = true
	if quick_pick:
		quick_pick = false
		hud.hide_quick()
	if Net.is_host():   # everyone's run ends (each player keeps their own scores and spores)
		Net.event_all("over")
	if not Net.is_client():   # (a joined screen hears the host's)
		Sfx.play("game_over")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_run_paid = true
	var t := int(elapsed)
	var place := HighScores.submit({"round": round_num, "kills": player.kills, "level": player.level,
		"time": t, "look": DungeonTheme.s("title")})
	var was := _paid_before()
	Heroes.record_run(round_num, maxi(0, player.kills - int(was.get("kills", 0))),
		maxi(0, player.bosses_killed - int(was.get("bosses", 0))), maxi(0, player.coins - int(was.get("coins", 0))))
	Heroes.record_best(player.hero_id, {"round": round_num, "kills": player.kills, "level": player.level,
		"time": t, "look": DungeonTheme.s("title")})   # this hero's best (shown on the Play solo screen)
	var earned := maxi(0, Meta.reward(round_num, player.kills) - int(was.get("spores", 0)))
	Meta.add_spores(earned)
	_banner_local("", 0.0)
	# the end-of-run screen (run_end.gd)
	var screen := RunEnd.new()
	screen.accent = hud.MOSS
	screen.gold = DungeonTheme.c("coin")
	screen.bold = hud.bold
	hud.root.add_child(screen)
	screen.play_again.connect(func():
		if Net.is_client():   # the host starts the next run; it loads here on its own
			_banner_local("Waiting for the host to start the next run...", 600.0)
			return
		Engine.set_meta("skip_title", true)
		Engine.time_scale = 1.0
		get_tree().reload_current_scene())
	screen.to_title.connect(func(): menus._reload(true))
	screen.show_run({"lose": DungeonTheme.s("lose"), "hero": player.hero_name, "map": DungeonTheme.s("title"),
		"round": round_num, "kills": player.kills, "level": player.level, "time": t, "bosses": player.bosses_killed,
		"place": place, "spores": earned, "spores_total": Meta.spores(), "banked": player.coins,
		"purse": Heroes.coin_purse(), "scores": HighScores.top()})

## Last input came from a controller? (prompts then name controller buttons)
var using_pad := false
func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.4):
		using_pad = true
	elif event is InputEventKey or event is InputEventMouseButton:
		using_pad = false

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and (event.physical_keycode == KEY_ENTER or event.physical_keycode == KEY_KP_ENTER) \
			and not round_active and not game_over and not Net.is_client() and intermission > 1.0 and not menus.is_open() and not menu.visible:   # (Enter on a card is a choice, not "start now")
		intermission = 0.5   # skip the rest of the break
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
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_F:
		scenery.toggle_fx()
		Settings.set_value("fancy_fx", scenery.fx_on)
	elif not game_over and not menu.visible and not menus.is_open() and event.is_action_pressed("interact"):
		_interact()
	elif game_over and (event.is_action_pressed("restart") or event.is_action_pressed("pause")):
		if not Net.is_client():   # (joined: the host starts the next run)
			get_tree().reload_current_scene()
	elif event is InputEventMouseButton and event.pressed and not game_over and not menu.visible and not menus.is_open():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

# ---------------- Upgrade menus ----------------
# ---------------- Coin uses: altar shop and the sanctum ----------------
# Glowing rings and floating price tags so you can see where coins can be spent
func _add_coin_markers() -> void:
	var altar := CoinMarker.new()
	altar.player = player
	altar.ring_radius = ALTAR_RANGE - 0.5   # the ring shows how close you must stand
	altar.tag_height = 17.5 if DungeonTheme.id() == "caverns" else 8.0   # (over the watchtower's beacon)   # drawn on top of models, see coin_marker.gd
	altar.info = func(): return ["Altar shop (E)", mini(SHOP_RUSH_COST, mini(SHOP_HEAL_COST, _bless_cost())), true]
	add_child(altar)
	_markers.append(altar)
	altar.global_position = Vector3(ALTAR_POS.x, 0, ALTAR_POS.z)
	var s := scenery.sanctum
	var door := CoinMarker.new()
	door.player = player
	door.ring_radius = 2.2
	door.tag_height = Sanctum.WALL_H + 1.6
	door.info = func():
		if not is_instance_valid(s) or not s.is_inside_tree():
			return ["", -1]   # (its map is being swapped for a new one)
		if s.sealed:
			return ["Unseal the %s (E)" % Sanctum.room_name(), Sanctum.UNSEAL_COST]
		if s.boss_lock:
			return ["", -1]
		if s.player_inside() and not s.gate_down:
			return ["Drop the %s (E)" % Sanctum.gate_name(), Sanctum.GATE_COST]
		return ["", -1]   # open room: nothing to buy until you're inside
	add_child(door)
	_markers.append(door)
	door.global_position = s.to_global(Vector3(0, 0, Sanctum.HD + 1.6))
	var lg := scenery.ledge
	if lg != null:
		for i in 4:
			var foot := CoinMarker.new()
			foot.player = player
			foot.ring_radius = 2.0   # on the landing at the ramp top, in front of the rubble
			foot.info = func():
				return ["", -1] if lg.unlocked else ["Upper ring", Ledge.UNLOCK_COST]
			add_child(foot)
			_markers.append(foot)
			foot.global_position = lg.gate_of(i)

# Interaction for any hero p (yours by default). A joined player's E press reaches the host
# as a request (net_world.gd) and runs here for their hero; their altar shop opens on their
# own screen, and only the purchases go to the host.
func _near_altar(p: Player = null) -> bool:
	var at := (p if p != null else player).global_position
	return Vector2(at.x - ALTAR_POS.x, at.z - ALTAR_POS.z).length() < ALTAR_RANGE

func _current_prompt() -> String:
	if player.is_dead or _shop_strip_open():   # (spectating: hud.gd show_spectate has the keys, lower down)
		return ""
	var down := _downed_near(player)
	if down != null:
		var need := down.revive_need()
		return "Reviving %s: %.1f / %d s  (stay on them)\nPress {key} to revive them now  [Cost: %d]" % [
			down.display_name(), minf(down.revive_progress, need), roundi(need), revive_cost()]
	var s := scenery.sanctum.prompt()
	if s != "":
		return s
	if _near_merchant() and pending.is_empty():
		return "Press {key} to trade with the merchant"
	if _near_altar() and _altar_dismissed:
		return "Press {key} to open the altar"
	if _near_ledge():
		return "Press {key} to open the upper ring  [Cost: %d]\nor free at %d kills (%d/%d)" % [Ledge.UNLOCK_COST, Ledge.FREE_AT_KILLS, _team_kills(), Ledge.FREE_AT_KILLS]
	return ""

func _near_ledge(p: Player = null) -> bool:
	var lg := scenery.ledge
	return lg != null and not lg.unlocked and lg.near_gate((p if p != null else player).global_position)

func _open_ledge(paid: bool) -> void:
	if scenery.ledge == null or not scenery.ledge.unlock():
		return
	if Net.is_host():
		Net.event_all("ledge")
	Sfx.play("mega")
	_banner(("The upper ring is open." if paid else "%d kills: the upper ring opens on its own." % Ledge.FREE_AT_KILLS)
		+ "\nMind the drop.", 4.0)

## Free unlock once you have enough kills (checked from _process)
func _check_ledge() -> void:
	var lg := scenery.ledge
	if lg != null and not lg.unlocked and _team_kills() >= Ledge.FREE_AT_KILLS:   # the whole team's kills
		_open_ledge(false)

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
		if _downed_near(player) == null and scenery.sanctum.prompt() == "" and _near_altar():
			_queue_menu("shop")   # the shop opens here; what you buy is sent to the host
		else:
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
			_sound_for(p, "hurt", -8.0, 1.5)
		return
	var sanctum := scenery.sanctum
	if sanctum.prompt_for(p) != "":
		var was_sealed := sanctum.sealed
		if sanctum.interact_for(p):
			if was_sealed:
				_banner("The %s is open.\nStand inside to heal. Press {key} at the door to drop the %s." % [Sanctum.room_name(), Sanctum.gate_name()], 4.0)
		else:
			_sound_for(p, "hurt", -8.0, 1.5)   # can't afford it (or standing in the doorway)
		return
	if _near_altar(p):
		if p.is_local:
			_queue_menu("shop")
		return
	if _near_ledge(p):
		if p.coins >= Ledge.UNLOCK_COST:
			p.coins -= Ledge.UNLOCK_COST
			_open_ledge(true)
		else:
			_sound_for(p, "hurt", -8.0, 1.5)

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
			var n := randi_range(6, 14) + round_num / 3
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
			Sfx.play("powerup")
			Fx.burst(self, who.global_position + Vector3(0, 1.0, 0), col, 16, 3.0, 0.08)
			Fx.popup(self, at, "Healing spores  +%d" % roundi(amount), col, 52, 0.8)
		"upgrade":
			Sfx.play("mega")
			Fx.popup(self, at, "FREE UPGRADE", col, 60, 0.8)
			_offer(who, "pouch")
		_:   # one of the timed spore buffs
			var b: Dictionary = SporePouch.BUFFS[res]
			who.add_spore_buff(res, SporePouch.buff_time(res))
			Sfx.play("powerup")
			Fx.popup(self, at, "%s\n%s, %ds" % [b["name"], b["desc"], int(SporePouch.buff_time(res))], col, 52, 1.2)

## Health a Healing draught gives hero p now (SHOP_HEAL_* above)
func draught_heal(p: Player) -> float:
	return SHOP_HEAL_AMOUNT + SHOP_HEAL_MAX_HP_FRAC * p.max_hp + SHOP_HEAL_PER_ROUND * round_num

## (2026-12-22: counts hero p's own blessings; in co-op a teammate's used to raise your price)
func _bless_cost(p: Player = null) -> int:
	return SHOP_BLESS_COST + SHOP_BLESS_STEP * (p if p != null else player).blessings

func _build_shop() -> void:
	hud.show_cards("ALTAR OFFERINGS", "You have %d coins.  %s to buy." % [player.coins, _keys(3)], _shop_items(),
		[["Leave", _close_current_menu, false]])

## The altar's three offerings, for the cards (alone) or the strip (co-op)
func _shop_items() -> Array:
	var gold := DungeonTheme.c("coin")
	return [
		{"name": "Healing draught", "desc": "Heal %d health" % int(draught_heal(player)) if player.hp < player.max_hp else "You are already at full health", "tag": "restore", "icon": "potion",
			"color": Color(1.0, 0.35, 0.45), "price": SHOP_HEAL_COST, "disabled": player.coins < SHOP_HEAL_COST or player.hp >= player.max_hp, "action": _buy_heal},
		{"name": "%s vial" % DungeonTheme.s("rush_name").capitalize(), "desc": Player.rush_desc(round_num), "tag": "boost", "icon": "rate",
			"color": DungeonTheme.c("rush"), "price": SHOP_RUSH_COST, "disabled": player.coins < SHOP_RUSH_COST, "action": _buy_rush},
		{"name": "Blessing", "desc": "Pick 1 of 3 upgrades.\nCosts %d more each time." % SHOP_BLESS_STEP, "tag": "upgrade", "icon": "star",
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
		items.append({"name": "%s  (%d)" % [it["name"], it["price"]],
			"desc": it["desc"].replace("\n", " ") + ("" if short <= 0 else "\nNeed %d more coins" % short),
			"color": it["color"] if not it["disabled"] else it["color"].darkened(0.55)})
	hud.show_quick("ALTAR OFFERINGS", items, _shop_hint())
	if using_pad:
		hud.quick_highlight(_quick_sel)

func _shop_hint() -> String:
	return ("LB to choose, LT to buy, X to leave" if using_pad else "Press 1, 2 or 3 to buy      4 or E: leave") + \
		"      You have %d coins. The fight goes on!" % player.coins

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
	var at := player.global_position
	if player.is_dead or Vector2(at.x - ALTAR_POS.x, at.z - ALTAR_POS.z).length() > ALTAR_RANGE + ALTAR_LEAVE:
		_close_current_menu()
		return
	if _shop_signature() != _shop_sig:
		_show_shop_strip()
	else:
		hud.set_quick_hint(_shop_hint())

## The altar opens when you walk into its ring and closes when you walk out (2026-12-21).
## Put away by hand while still inside, it stays shut until you've left (E opens it again).
var _altar_dismissed := false
func _update_altar_walk_in() -> void:
	var at_merchant := _near_merchant()
	var inside := not player.is_dead and not game_over and (_near_altar() or _near_merchant(null, 1.0 if _altar_dismissed else 0.0))
	if not inside:
		_altar_dismissed = false
		return
	if _altar_dismissed or _shop_strip_open() or menu.visible or menus.is_open() or quick_pick or not pending.is_empty():
		return
	_queue_menu("merchant" if at_merchant else "shop")

## A strip choice in the shop: buy it if you can
func _shop_take(i: int) -> void:
	if i < 0 or i >= choices.size():
		return
	if choices[i].get("disabled", false):
		Sfx.play("hurt", -8.0, 1.5)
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
	var cost: int = {"heal": SHOP_HEAL_COST, "rush": SHOP_RUSH_COST, "blessing": _bless_cost()}.get(what, merchant_price(player, what) if MERCHANT_PRICES.has(what) else 9999)
	if player.coins < cost or _is_sold(player, what) or (what == "heal" and player.hp >= player.max_hp):
		return false
	if Net.is_client():
		Net.request("buy", [what])
		player.coins -= cost
		if what == "blessing":
			player.blessings += 1
		elif MERCHANT_PRICES.has(what):
			_mark_sold(player, what)
		Sfx.play("mega" if what in ["blessing", "m_relic"] else "powerup")
		return true
	return buy_for(player, what)

## Hero p buys from the altar (the host runs this for everyone)
func buy_for(p: Player, what: String) -> bool:
	match what:
		"heal":
			if p.coins < SHOP_HEAL_COST or p.hp >= p.max_hp:   # (full health: keep your coins)
				return false
			p.coins -= SHOP_HEAL_COST
			p.hp = minf(p.max_hp, p.hp + draught_heal(p))
			_sound_for(p, "powerup")
		"rush":
			if p.coins < SHOP_RUSH_COST:
				return false
			p.coins -= SHOP_RUSH_COST
			p.start_rush(round_num)
			_sound_for(p, "powerup")
		"blessing":
			var cost := _bless_cost(p)
			if p.coins < cost:
				return false
			p.coins -= cost
			blessings_bought += 1   # (the team's total)
			p.blessings += 1
			_sound_for(p, "mega")
		"m_relic", "m_heart", "m_luck", "m_pouch":   # the travelling merchant
			var price := merchant_price(p, what)
			if merchant == null or p.coins < price or _is_sold(p, what):
				return false
			p.coins -= price
			_mark_sold(p, what)
			match what:
				"m_relic":
					_offer(p, "relic")
				"m_heart":
					p.max_hp += 15.0
					p.hp = minf(p.max_hp, p.hp + 15.0)
				"m_luck":
					p.drop_luck *= 1.25
				"m_pouch":
					var sp := SporePouch.new()
					sp.player = p
					add_child(sp)
					sp.global_position = p.global_position   # (at your feet: bursts as soon as you're back)
			_sound_for(p, "mega" if what == "m_relic" else "powerup")
		_:
			return false
	return true

# ---------------- The break and the travelling merchant (2026-12-21) ----------------
# Breaks between rounds are 30 s (Enter starts the next round early). From round MERCHANT_FROM
# a merchant's cart rolls in near the middle for the break: a gold light beam and a sign make
# it easy to spot, and walking up opens its wares on the full card screen. It leaves
# when the next round starts.
const BREAK_TIME := 30.0
const MERCHANT_FROM := 2
const MERCHANT_RANGE := 3.4
const MERCHANT_PRICES := {"m_relic": 90, "m_heart": 40, "m_luck": 30, "m_pouch": 20}
const MERCHANT_STEP := {"m_relic": 30, "m_heart": 10, "m_luck": 15, "m_pouch": 0}   # dearer for you each time you buy one
const QUIPS := {"hello": ["Mind the caps, friend. Everything's fresh from the rot!", "Ah, a live one! Come, look, touch nothing sticky.", "No enemies, no hurry. Have a proper look."],
	"m_relic": ["That one hums at night. Good luck with it."], "m_heart": ["Tastes of bark. Works like a charm."],
	"m_luck": ["Tuck it behind your ear. Don't ask."], "m_pouch": ["Stand back when it goes. Or don't."]}
var _sold := {}                # hero (instance id) -> wares they bought this visit
var _trade_head: TradeHead     # the top of the merchant's screen
var _trade_quip := ""
var merchant: Node3D = null

func _near_merchant(p: Player = null, extra: float = 0.0) -> bool:
	if merchant == null:
		return false
	var a := (p if p != null else player).global_position
	var m := merchant.global_position
	return Vector2(a.x - m.x, a.z - m.z).length() < MERCHANT_RANGE + extra

## What a ware costs hero p now: each one they've bought this run raises that ware's price
func merchant_price(p: Player, what: String) -> int:
	return MERCHANT_PRICES[what] + MERCHANT_STEP[what] * int(p.trades.get(what, 0))

func _is_sold(p: Player, what: String) -> bool:
	return what in _sold.get(p.get_instance_id(), [])

## Hero p bought it: gone until the merchant's next visit, and dearer after that
func _mark_sold(p: Player, what: String) -> void:
	var id := p.get_instance_id()
	_sold[id] = _sold.get(id, []) + [what]
	p.trades[what] = int(p.trades.get(what, 0)) + 1

func _merchant_items() -> Array:
	var rows := [["m_relic", "Relic of the deep", "Pick 1 of 3 relics:\nmega upgrades for the rest of the run", "crit", DungeonTheme.c("boss_trim").lerp(DungeonTheme.c("coin"), 0.5)],
		["m_heart", "Heartwood draught", "+15 max health for the rest of the run\n(now %d)" % roundi(player.max_hp), "health", Color(1.0, 0.4, 0.45)],
		["m_luck", "Lucky spore", "Potions, vials and pouches drop 25% more often", "potion", Color(0.55, 1.0, 0.5)],
		["m_pouch", "Spore pouch", "Bursts open when you leave: coins, healing, a buff or a free upgrade", "star", SporePouch.RARITY["upgrade"]]]
	var out: Array = []
	for row in rows:
		var what: String = row[0]
		var price := merchant_price(player, what)
		var note := ""
		if _is_sold(player, what):
			note = "SOLD"
		elif player.coins < price:
			note = "Need %d more" % (price - player.coins)
		out.append({"name": row[1], "desc": row[2], "tag": "one per visit", "icon": row[3], "color": row[4], "price": price,
			"note": note, "disabled": note != "", "action": _buy_ware.bind(what)})
	return out

## The merchant's screen (2026-12-22): the full card screen, since nothing attacks during the
## break. Alone it pauses the game (and the break's clock); in co-op the clock keeps running.
func _build_trade() -> void:
	if _trade_head == null:
		_trade_head = TradeHead.new()
	_trade_head.refresh(player.coins, _trade_quip)
	hud.show_cards("", _keys(4) + " to buy.  Every ware is one per visit, and most cost a little more next time." if can_pause()
		else _keys(4) + " to buy.  The break's clock is still running!", _merchant_items(), [["Leave  (%s)" % ("B" if using_pad else "E"), _leave_trade, false]],
		{"header": _trade_head, "cancel": _leave_trade})

func _leave_trade() -> void:
	if pending.is_empty() or pending[0] != "merchant" or menus.is_open():
		return
	_altar_dismissed = true   # stays shut until you've walked away (E opens it again)
	_close_current_menu()

func _buy_ware(what: String) -> void:
	if not _buy(what):
		return
	_trade_quip = QUIPS[what].pick_random()
	if not pending.is_empty() and pending[0] == "merchant":   # (a relic's pick is already on screen)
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
	_merchant_at(pos)
	if Net.is_host():
		Net.event_all("merchant", [pos])
	get_tree().create_timer(say_in, false).timeout.connect(func():
		if merchant != null and not round_active and not game_over:
			var news := "A travelling merchant has set up shop!\nFollow the gold beam. It leaves when the next round starts"
			_banner_local(news + " (Enter: start now).", 4.0)
			Net.event_all("banner", [news + ".", 4.0]))   # (only the host can start it early)

## The merchant's stand (2026-12-22: models made in Blender, models/merchant): a living wagon
## under a huge toadstool, shelves of potions, lanterns and vines, with its keeper out front.
func _merchant_at(pos: Vector3) -> void:
	_merchant_leave(false)
	_sold.clear()   # fresh stock every visit
	_trade_quip = QUIPS["hello"].pick_random()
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
	m.add_child(body)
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
	var sign := Label3D.new()
	sign.text = "MERCHANT"
	sign.font_size = 56
	sign.pixel_size = 0.012
	sign.modulate = DungeonTheme.c("coin")
	sign.outline_size = 12
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign.no_depth_test = true
	sign.position = Vector3(0, 4.7, -0.9)
	m.add_child(sign)
	Fx.burst(self, pos + Vector3(0, 1.0, 0), DungeonTheme.c("coin"), 24, 5.0, 0.1)
	merchant = m

## Packs up (round start); joined screens hear it too
func _merchant_leave(tell: bool = true) -> void:
	if merchant == null:
		return
	if is_instance_valid(merchant):
		Fx.burst(self, merchant.global_position + Vector3(0, 1.0, 0), DungeonTheme.c("coin"), 18, 4.0, 0.1)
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
	return _epic_pool(p) if kind == "relic" else (_milestone_pool(p) if kind == "milestone" else _upgrade_pool(p))

## Three choices for hero p, by name (names are unique within a list)
func _roll_names(kind: String, p: Player) -> Array:
	var pool := _pool(kind, p)
	pool.shuffle()
	return pool.slice(0, 3).map(func(ch): return ch["name"])

## Give hero p the upgrade with this name. It's looked up again in p's own list, so a pick
## that arrives as a name (from a bot now, over the network later) works the same as a click.
func _apply_pick(p: Player, kind: String, upgrade_name: String) -> bool:
	for ch in _pool(kind, p):
		if ch["name"] == upgrade_name:
			ch["apply"].call()
			proto.on_pick(p, upgrade_name)   # (prototypes.gd: evolutions)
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
	if kind == "relic" and not pending.is_empty() and pending[0] == "merchant":   # just bought: pick it now, then back to the wares
		pending.push_front(kind)
		_show_menu()
		return
	pending.append(kind)
	if quick_pick:   # one more waiting: the strip's title counts it
		_show_quick()
	if not menu.visible and not quick_pick:
		_menu_grace = 0.0 if kind in ["shop", "merchant"] else MENU_GRACE
		_show_menu()

func _show_menu() -> void:
	var big: bool = pending[0] == "merchant" or (pending.size() > 1 and pending[1] == "merchant")   # the merchant's screen, or a relic bought there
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
var _lt_down := false

func _show_quick() -> void:
	quick_pick = true
	if pending[0] == "shop":
		_show_shop_strip()
		return
	_quick_sel = clampi(_quick_sel, 0, maxi(choices.size() - 1, 0))
	var kind: String = pending[0]
	var col: Color = {"relic": DungeonTheme.c("boss_trim").lerp(DungeonTheme.c("coin"), 0.5), "chest": Color(1.0, 0.6, 0.25),
		"pouch": SporePouch.RARITY["upgrade"], "milestone": Color(0.75, 0.45, 1.0), "blessing": DungeonTheme.c("accent")}.get(kind, DungeonTheme.c("light"))
	var title: String = {"relic": "RELIC FOUND", "chest": "TREASURE CHEST", "pouch": "SPORE POUCH",
		"milestone": "LEVEL %d MILESTONE" % _pick_level(), "blessing": "ALTAR BLESSING"}.get(kind, "LEVEL %d" % _pick_level())
	if pending.size() > 1:
		title += "   (+%d more)" % (pending.size() - 1)
	var items: Array = []
	for ch in choices:
		items.append({"name": ch["name"], "desc": ch["desc"], "color": ch.get("color", col)})
	var hint := ("LB to choose, LT to take" if using_pad else "Press 1, 2 or 3") + \
		("      4: reroll (%d coins)" % reroll_cost(player) if player.coins >= reroll_cost(player) and not using_pad else "")
	hud.show_quick(title, items, hint)
	if using_pad:
		hud.quick_highlight(_quick_sel)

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
	elif event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_LEFT_SHOULDER:
		_quick_sel = (_quick_sel + 1) % maxi(choices.size(), 1)
		hud.quick_highlight(_quick_sel)
		return true
	elif event is InputEventJoypadMotion and event.axis == JOY_AXIS_TRIGGER_LEFT:
		var down: bool = event.axis_value > 0.6
		if down and not _lt_down:
			_lt_down = true
			_quick_take(_quick_sel)
			return true
		_lt_down = down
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
	return player.level - pending.slice(1).filter(func(k): return k == "level" or k == "milestone").size()

func _roll_choices() -> void:
	var pool := _pool(pending[0], player)
	pool.shuffle()
	choices = proto.mark_cards(pool.slice(0, 3))   # (prototypes.gd: evolution hints)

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
			title = "ALTAR BLESSING"
			col = DungeonTheme.c("accent")
			tag = "blessing"
		_:
			title = "LEVEL %d" % _pick_level()
	if not can_pause():
		sub += "  The fight goes on while you choose!"
	var cards: Array = []
	for ch in choices:
		cards.append({"name": ch["name"], "desc": ch["desc"], "tag": ch.get("tag", tag), "icon": ch.get("icon", "star"),
			"color": ch.get("color", col), "action": _on_pick.bind(ch)})
	hud.show_cards(title, sub, cards,
		[["Reroll (%d coins)" % reroll_cost(player), _on_reroll, player.coins < reroll_cost(player)]])

func _on_pick(ch: Dictionary) -> void:
	if Net.is_client():   # the host gives it to your hero there
		Net.request("pick", [pending[0], ch["name"]])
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

# Add your own upgrades: a name, a description, and a function that changes the hero (p).
# Cards that would do nothing for this hero are left out (2026-12-22, see _without).
func _upgrade_pool(p: Player) -> Array:
	var shots := DungeonTheme.s("shots")
	var skip := []
	if not _shoots(p):
		skip.append("Barbed tips")
	if p.crit_chance > 0.999:
		skip.append("Lucky charm")
	if p.ability_cd_mult <= Player.ABILITY_CD_MIN + 0.001:
		skip.append("Focus")
	return _without(skip, [
		{"name": "Whetstone", "desc": "+20% damage", "apply": _up_damage.bind(p), "icon": "damage"},
		{"name": "Quick hands", "desc": "Attack 12% faster", "apply": _up_rate.bind(p), "icon": "rate"},
		{"name": "Twin " + shots, "desc": _shots_desc(p, 1), "apply": _up_multi.bind(p), "icon": "multi"},
		{"name": "Swift boots", "desc": "+15% move speed", "apply": _up_speed.bind(p), "icon": "speed"},
		{"name": "Stout heart", "desc": "+25 max health and heal 25", "apply": _up_health.bind(p), "icon": "health"},
		{"name": "Lodestone", "desc": "+50% pickup range", "apply": _up_magnet.bind(p), "icon": "magnet"},
		{"name": "Feather cloak", "desc": "+1 extra jump", "apply": _up_jump.bind(p), "icon": "jump"},
		{"name": "Lucky charm", "desc": "+10% critical hit chance", "apply": _up_crit.bind(p), "icon": "crit"},
		{"name": "Long reach", "desc": "+12% attack range", "apply": func(): p.attack_range *= 1.12, "icon": "area"},
		{"name": "Leech moss", "desc": "Heal 1 health per kill", "apply": func(): p.heal_per_kill += 1.0, "icon": "health"},
		{"name": "Spore lungs", "desc": "Regenerate 0.6 health per second", "apply": func(): p.regen += 0.6, "icon": "potion"},
		{"name": "Thick hide", "desc": "Take 10% less damage", "apply": func(): p.dmg_taken *= 0.9, "icon": "jump"},
		{"name": "Focus", "desc": "Q ability recharges 15% faster", "apply": func(): p.ability_cd_mult *= 0.85, "icon": "rate"},
		{"name": "Prospector", "desc": "25% chance of a bonus coin per kill", "apply": func(): p.coin_luck += 0.25, "icon": "coin"},
		# 2026-12-18 batch
		{"name": "Barbed tips", "desc": "Shots pass through 1 more enemy", "apply": func(): p.pierce_bonus += 1, "icon": "multi"},
		{"name": "Executioner", "desc": "+40% damage to enemies under 30% health", "apply": func(): p.execute_bonus += 0.4, "icon": "damage"},
		{"name": "Giant slayer", "desc": "+30% damage to bosses", "apply": func(): p.boss_dmg *= 1.3, "icon": "damage"},
		{"name": "Blood moss", "desc": "8% chance per hit to heal 2", "apply": func(): p.lifesteal_chance += 0.08, "icon": "health"},
		{"name": "Frost rime", "desc": "12% chance per hit to slow the enemy", "apply": func(): p.chill_chance += 0.12, "icon": "area"},
		{"name": "Bloodrush", "desc": "Attack 25% faster for 3 s after each kill" if p.frenzy <= 0.0 else "Bloodrush lasts 1.5 s longer",
			"apply": func(): p.frenzy = 3.0 if p.frenzy <= 0.0 else p.frenzy + 1.5, "icon": "rate"},
		{"name": "Iron skin", "desc": "Every hit you take is 3 lower", "apply": func(): p.flat_armor += 3.0, "icon": "jump"},
		{"name": "Second wind", "desc": "Regenerate 3 health per second while under 30%" if not p.second_wind else "+15 max health",
			"apply": _up_second_wind.bind(p), "icon": "potion"},
		{"name": "Scavenger", "desc": "Potions, rush vials and spore pouches drop 50% more often", "apply": func(): p.drop_luck *= 1.5, "icon": "potion"},
		{"name": "Fleet foot", "desc": "Slide cooldown 25% shorter", "apply": func(): p.slide_cd_mult *= 0.75, "icon": "speed"},
		{"name": "Scholar", "desc": "+20% experience", "apply": func(): p.xp_mult *= 1.2, "icon": "star"},
		{"name": "Static field", "desc": "Zap enemies within 3.5 m for 30% damage every 0.6 s" if p.aura_dmg <= 0.0 else "Static field hits 30% harder",
			"apply": func(): p.aura_dmg = 0.3 if p.aura_dmg <= 0.0 else p.aura_dmg * 1.3, "icon": "area"},
	])

func _without(names: Array, list: Array) -> Array:
	return list.filter(func(ch): return not ch["name"] in names)

## Does this hero fire something? (The others swing or have orbs: nothing to pass through enemies)
func _shoots(p: Player) -> bool:
	return p.weapon in ["bow", "knives", "stars"]

## What n extra shots do for hero p (player.gd _area: wider swings for melee)
func _shots_desc(p: Player, n: int) -> String:
	match p.weapon:
		"orbs":
			return "+%d %s circling you" % [n, "orb" if n == 1 else "orbs"]
		"knives":
			return "+%d %s of 3 knives per throw" % [n, "fan" if n == 1 else "fans"]
		"cleave", "slam", "spin":
			return "Your swings reach %d%% wider" % (12 * n)
	return "+%d %s per volley" % [n, DungeonTheme.s("shot_name" if n == 1 else "shots")]

# Milestones (every 5th level): build-changing picks that the normal level-ups never offer
func _milestone_pool(p: Player) -> Array:
	var orb_word := "orbs" if p.weapon == "orbs" else "blades"
	return _without((["Chain spark"] if p.chain_every == 2 else []) + (["Overcharge"] if p.ability_cd_mult <= Player.ABILITY_CD_MIN + 0.001 else []), [   # (every 2nd attack is as far as it goes)
		{"name": "Spore nova", "desc": "Every 5 s a pulse hits everything within 6 m for 2x damage" if p.nova_every <= 0.0 else "Your pulse comes 30% sooner",
			"apply": func(): p.nova_every = 5.0 if p.nova_every <= 0.0 else p.nova_every * 0.7, "icon": "area"},
		{"name": "Death blossom", "desc": "Kills burst for 1.5x damage around the body" if not p.blossom else "+25% damage (you already burst)",
			"apply": _ms_blossom.bind(p), "icon": "multi"},
		{"name": "Orbiting " + orb_word, "desc": "+2 %s circle you and cut what they touch" % orb_word,
			"apply": func(): p.blades += 2, "icon": "crit"},
		{"name": "Glass cannon", "desc": "+60% damage, but 30% less max health",
			"apply": _ms_glass.bind(p), "icon": "damage"},
		{"name": "Second heart", "desc": "Once, survive a killing blow with 40% health",
			"apply": func(): p.revives += 1, "icon": "health"},
		{"name": "Overcharge", "desc": "Q ability recharges twice as fast",
			"apply": func(): p.ability_cd_mult *= 0.5, "icon": "rate"},
		{"name": "Gilded touch", "desc": "Every coin you pick up counts double",
			"apply": func(): p.coin_mult *= 2, "icon": "coin"},
		{"name": "Chain spark", "desc": "Every 3rd attack arcs lightning to 3 more enemies" if p.chain_every <= 0 else "Chain spark every 2nd attack",
			"apply": func(): p.chain_every = 3 if p.chain_every <= 0 else 2, "icon": "multi"},
		{"name": "Thornhide", "desc": "Enemies that hit you take 3x your damage" if p.thorns <= 0.0 else "Thorns hit twice as hard",
			"apply": func(): p.thorns = 3.0 if p.thorns <= 0.0 else p.thorns * 2.0, "icon": "jump"},
	])

# Relics (boss loot): much bigger than the normal pool
func _epic_pool(p: Player) -> Array:
	var skip := []
	if not _shoots(p):
		skip.append("Hydra fangs")
	if p.crit_chance > 0.999 and p.crit_mult >= 3.0:
		skip.append("Assassin's eye")
	return _without(skip, [
		{"name": "Runeforged " + DungeonTheme.s("shots"), "desc": "+60% damage", "apply": _epic_damage.bind(p), "icon": "damage"},
		{"name": DungeonTheme.s("barrage"), "desc": _shots_desc(p, 3), "apply": _epic_multi.bind(p), "icon": "multi"},
		{"name": "Berserker's rhythm", "desc": "Fire almost twice as fast", "apply": _epic_rate.bind(p), "icon": "rate"},
		{"name": "Troll blood", "desc": "+60 max health and full heal", "apply": _epic_health.bind(p), "icon": "health"},
		{"name": "Boots of the gale", "desc": "+30% speed and an extra jump", "apply": _epic_speed.bind(p), "icon": "speed"},
		{"name": "Dragon's hoard", "desc": "+25 coins and double pickup range", "apply": _epic_sack.bind(p), "icon": "coin"},
		{"name": "Assassin's eye", "desc": "+25% crit chance, crits deal 3x", "apply": _epic_crit.bind(p), "icon": "crit"},
		{"name": "Hydra fangs", "desc": "Shots pass through 2 more enemies and +25% damage", "apply": _epic_hydra.bind(p), "icon": "multi"},
		{"name": "Heart of the mountain", "desc": "Take 25% less damage and +40 max health", "apply": _epic_mountain.bind(p), "icon": "health"},
	])

func _ms_blossom(p: Player) -> void:
	if p.blossom:
		p.damage *= 1.25
	p.blossom = true
func _ms_glass(p: Player) -> void:
	p.damage *= 1.6
	p.max_hp *= 0.7
	p.hp = minf(p.hp, p.max_hp)

func _up_damage(p: Player) -> void:
	p.damage *= 1.2
func _up_rate(p: Player) -> void:
	p.fire_delay *= 0.88
func _up_multi(p: Player) -> void:
	p.projectiles += 1
func _up_speed(p: Player) -> void:
	p.speed *= 1.15
func _up_health(p: Player) -> void:
	p.max_hp += 25.0
	p.hp = minf(p.max_hp, p.hp + 25.0)
func _up_magnet(p: Player) -> void:
	p.pickup_range *= 1.5
func _up_jump(p: Player) -> void:
	p.max_jumps += 1

func _up_second_wind(p: Player) -> void:
	if p.second_wind:
		p.max_hp += 15.0
		p.hp += 15.0
	p.second_wind = true
func _epic_hydra(p: Player) -> void:
	p.pierce_bonus += 2
	p.damage *= 1.25
func _epic_mountain(p: Player) -> void:
	p.dmg_taken *= 0.75
	p.max_hp += 40.0
	p.hp += 40.0

func _epic_damage(p: Player) -> void:
	p.damage *= 1.6
func _epic_multi(p: Player) -> void:
	p.projectiles += 3
func _epic_rate(p: Player) -> void:
	p.fire_delay *= 0.55
func _epic_health(p: Player) -> void:
	p.max_hp += 60.0
	p.hp = p.max_hp
func _epic_speed(p: Player) -> void:
	p.speed *= 1.3
	p.max_jumps += 1
func _epic_sack(p: Player) -> void:
	p.coins += 25
	p.pickup_range *= 2.0
func _up_crit(p: Player) -> void:
	p.crit_chance = minf(1.0, p.crit_chance + 0.1)
func _epic_crit(p: Player) -> void:
	p.crit_chance = minf(1.0, p.crit_chance + 0.25)
	p.crit_mult = maxf(p.crit_mult, 3.0)
