extends Node
## Online co-op, the game's side (COOP_PLAN.md step 3, 2026-12-19). net.gd carries the
## messages; this turns them into heroes, enemies, drops and screens. main.gd makes one while
## hosting or joined (start_net).
##
## Host: adds a hero for each player who joins (moved by that player, fighting here), sends
## everyone a snapshot of the run ~15 times a second, and does what joined players ask
## (interact, ability, card picks, altar purchases).
## Joined: shows the host's run from the snapshots (copies of the host's enemies, drops,
## shots and other heroes), moves your own hero and reports where it is.

var main   # main.gd

# Hero stats in snapshots: FAST every time, FULL about once a second (they change rarely)
const FAST := ["hp", "max_hp", "xp", "xp_needed", "level", "coins", "kills", "bosses_killed", "is_dead",
	"ability_cd", "ability_time", "rush_time", "shield_cd", "revives", "spore_buffs", "dmg_mult",
	"dealt", "best_hit", "hurt_sum", "downs", "saves", "rating",   # (the scoreboard)
	"draughts", "vials", "ready_up", "blessings", "trades", "rerolls"]   # (what your next blessing, ware or reroll costs)
const FULL := ["speed", "jump_speed", "max_jumps", "damage", "fire_delay", "projectiles", "pickup_range",
	"attack_range", "crit_chance", "crit_mult", "shield_every", "ability_cd_mult", "blades", "coin_mult",
	"coin_luck", "slide_cd_mult", "nova_every", "blossom", "pierce_bonus", "execute_bonus", "boss_dmg",
	"lifesteal_chance", "chill_chance", "frenzy", "flat_armor", "second_wind", "drop_luck", "xp_mult",
	"aura_dmg", "chain_every", "thorns", "dmg_taken", "regen", "heal_per_kill",
	"dmg_up", "rate_up", "blossom_dmg", "blade_mult", "berserk", "overcharged", "wild"]
const REVIVE_STATS := ["revive_tier", "revive_progress", "shaken"]   # sent with FAST: the revive ring over a downed hero
const FULL_EVERY := 15     # snapshots
const STATE_EVERY := 1.0 / 20.0   # joined: how often your hero's position goes to the host
const PICKS := ["level", "milestone", "chest", "relic", "pouch", "blessing", "echo", "banish", "ware"]   # (the last three: wares.gd)

var _heroes := {}    # peer id -> Player (host: joined players' heroes; joined: everyone else's)
var _enemies := {}   # joined: host's enemy id -> copy
var _pickups := {}
var _pouches := {}
var _shots := {}
var _snap_n := 0
var _state_t := 0.0

func start() -> void:
	if Net.is_host():
		for id in Net.seated():   # after a restart: everyone still here loads the new run
			Net.send_welcome(id)
	elif Net.is_client():
		Net.client_loaded(main.player.hero_id, Meta.my_levels().merged({"cards": main.spare.mine()}), main.player.player_name)

# ======================= Host =======================
func add_remote_hero(id: int, hero_id: String, levels: Dictionary, pname: String = "") -> void:
	if _heroes.has(id) and is_instance_valid(_heroes[id]):
		main.remove_hero(_heroes[id])
	if not hero_id in Heroes.ids():
		hero_id = ""
	var lv := {}   # their between-run upgrades, kept inside the normal limits
	for k in Meta.UPGRADES:
		var n = levels.get(k, 0)
		lv[k] = clampi(n if n is int else 0, 0, int(Meta.UPGRADES[k][2]))
	_free_ghost(id, hero_id, pname)
	var p: Player = main._add_hero(false, hero_id, false, lv)
	p.net_peer = id
	p.net_puppet = true
	p.sim_combat = true
	var lead: Player = main._lead_hero()
	p.place_at(main.round_ev.arrive(lead.global_position + Vector3(2.0, 0.5, 1.5)))
	p.invuln = 2.0
	p.player_name = pname if pname != "" else "Player %d" % main.players.size()
	_heroes[id] = p
	var picks: Array = _kept.get(p.player_name + "|" + p.hero_id, {}).get("_owes", [])
	_owes[id] = []
	_missed.erase(id)
	if _restore(p):
		for k in picks:
			owe(id, k)
		_offer_again(id, picks)
		main._banner("%s is back, level %d." % [p.display_name(), p.level], 3.0)
	else:
		main._banner("%s joined the run as %s." % [p.display_name(), p.hero_name], 3.0)
	send_names()
	_catch_up(id)
	main.spare.add(levels.get("cards", []))   # (the cards they have opened are in for everyone)

## Host: things told once, as they happen, that this player missed: before they joined, or
## while their game was still building the map.
func _catch_up(id: int) -> void:
	Net.event_to(id, "weather", [main.scenery.weather.current])
	Net.event_to(id, "omens", [main.omens, main.omens_wait])
	main.warn.catch_up(id)
	main.entrance.catch_up(id)
	Net.event_to(id, "mood", [Sfx.mood])
	main.proto.catch_up(id)
	main.feats.catch_up(id)
	main.round_ev.catch_up(id)
	main.scenery.finds.catch_up(id)
	main.scenery.toys.catch_up(id)
	if main.merchant != null and is_instance_valid(main.merchant):
		Net.event_to(id, "merchant", [main.merchant.global_position, main.wares.stock])
	if main.game_over:
		Net.event_to(id, "banner", ["This run is over.\nYou're in the next one, as soon as the host starts it.", 600.0])

# ---- Coming back (2026-12-22): leave or drop out, rejoin with the same name and hero, and
# your level, upgrades and coins are still there for the rest of the run ----
var _kept := {}    # "name|hero" -> stats
var _heard := {}   # peer id -> when its hero last moved (ms)

func _keep(p: Player) -> void:
	if p.player_name == "":
		return
	var s := {}
	for n in FAST + FULL + REVIVE_STATS:
		var v = p.get(n)
		s[n] = v.duplicate(true) if v is Dictionary else v
	s["_evo"] = main.proto.state(p).duplicate(true)
	s["_owes"] = _owes.get(p.net_peer, []).duplicate()
	s["_sold"] = main._sold.get(p.get_instance_id(), []).duplicate()
	_kept[p.player_name + "|" + p.hero_id] = s

func _restore(p: Player) -> bool:
	var key := p.player_name + "|" + p.hero_id
	if not _kept.has(key):
		return false
	var s: Dictionary = _kept[key]
	_kept.erase(key)
	main.proto.set_state(p, s["_evo"])
	if main.merchant != null and not s["_sold"].is_empty():   # (the same visit: what they bought stays sold)
		main._sold[p.get_instance_id()] = s["_sold"]
	for extra in ["_evo", "_owes", "_sold"]:
		s.erase(extra)
	for n in s:
		if not n in ["is_dead", "dmg_mult", "ability_time", "rush_time", "revive_progress", "ready_up"]:   # (nothing half-finished)
			p.set(n, s[n])
	p.hp = clampf(p.hp, p.max_hp * 0.4, p.max_hp)
	return true

# ---- Picks (2026-12-26): the host writes down each one it offers a joined player, until their choice arrives.
# Leave with some open and they are offered again when you come back; one that was never offered counts for nothing ----
var _owes := {}     # peer id -> kinds, oldest first
var _missed := {}   # peer id -> choices in a row that weren't on the host's list
func owe(id: int, kind: String) -> void:
	_owes.get_or_add(id, []).append(kind)

func _offer_again(id: int, kinds: Array) -> void:
	if kinds.is_empty():
		return
	await get_tree().create_timer(1.5).timeout   # (their screen needs their hero's numbers first, or the cards are for a new one)
	for k in kinds:
		if is_inside_tree() and _owes.get(id, []).has(k):
			Net.event_to(id, "menu", [k])

func _picked(p: Player, id: int, kind: String, upgrade: String) -> void:
	var k: String = "level" if kind == "blessing" or kind == "pouch" else kind
	if not _owes.get(id, []).has(kind):
		main.proto.tell_board(p)   # (their screen had counted it)
		return
	if main._apply_pick(p, k, upgrade):
		_missed.erase(id)
	elif int(_missed.get(id, 0)) < 2:   # their cards were a little out of date (two picks in a row, and the first one maxed it out)
		_missed[id] = int(_missed.get(id, 0)) + 1
		main.proto.tell_board(p)
		main.note_for(p, "%s is at its limit. Pick again" % upgrade.left(40))
		_offer_again(id, [kind])
		return
	else:
		_missed.erase(id)
		main._auto_pick(p, k)
	_owes[id].erase(kind)

## Back before the host noticed the old connection was gone: that one makes way
func _free_ghost(id: int, hero_id: String, pname: String) -> void:
	if pname == "":
		return
	for old in _heroes.keys():
		var h = _heroes[old]
		if old == id or not is_instance_valid(h) or h.player_name != pname or h.hero_id != hero_id:
			continue
		if Time.get_ticks_msec() - int(_heard.get(old, 0)) > 4000:   # (a live game reports 20 times a second)
			multiplayer.multiplayer_peer.disconnect_peer(old, true)
			Net._on_peer_disconnected(old)
			return

func peer_left(id: int) -> void:
	var p = _heroes.get(id)
	_heroes.erase(id)
	if p != null and is_instance_valid(p):
		_keep(p)
		main._banner("%s left the run." % p.display_name(), 3.0)
		main.remove_hero(p)
	send_names()
	# they were the last one standing: nobody is left to revive the rest or clear the round
	if not main.game_over and main.players.all(func(h): return h.is_dead):
		main._on_died()

## Host: every hero's player name (peer -> name) to everyone, when someone joins or leaves.
## Sent once as an event rather than in every snapshot (those are already near a packet's size).
func send_names() -> void:
	var names := {}
	for p in main.players:
		if is_instance_valid(p) and p.net_peer != 0 and p.player_name != "":
			names[p.net_peer] = p.player_name
	Net.event_all("names", [names])

func remote_hero_state(id: int, data: Array) -> void:
	var p = _heroes.get(id)
	if p == null or not is_instance_valid(p) or data.size() < 5:
		return
	if not (data[0] is Vector3 and data[1] is Vector3 and data[2] is float and data[3] is String and data[4] is float):
		return
	if not (data[0].is_finite() and data[1].is_finite() and is_finite(data[2]) and is_finite(data[4])):
		return   # (one bad number would spread to every enemy that chases them)
	_heard[id] = Time.get_ticks_msec()
	if data.size() < 6 or data[5] is int and data[5] == p.net_warps:   # (sent before it heard it was moved: that put it back, and the rot carried a body off three times)
		p.net_pos = data[0]
		p.velocity = data[1]
	p.ling_at = Vector3.INF
	if p.is_dead and data.size() >= 8 and data[6] is Vector3 and data[7] is float and data[6].is_finite() and is_finite(data[7]) and data[6].length() < 120.0:
		p.ling_at = data[6]   # (their rotling: rotling.gd)
		p.ling_yaw = data[7]
	p.net_body_yaw = data[2]
	p.net_anim = data[3]
	p.yaw = data[4]

func on_request(id: int, kind: String, args: Array) -> void:
	var p = _heroes.get(id)
	if p == null or not is_instance_valid(p) or main.game_over:
		return
	match kind:
		"interact":
			if not p.is_dead:
				main.interact_for(p)
		"ability":
			p.want_ability = true
		"pick":
			if args.size() == 2 and args[0] is String and args[0] in PICKS:
				_picked(p, id, args[0], str(args[1]))
		"reroll":
			main.reroll_for(p)
		"ready":
			main.ready_for(p)
		"buy":
			if args.size() == 1 and not p.is_dead:
				main.buy_for(p, str(args[0]))
		"give":   # coins to a teammate (the Tab board): [their peer id, how many or -1 for all]
			if args.size() == 2 and args[0] is int and args[1] is int:
				for h in main.players:
					if is_instance_valid(h) and h.net_peer == args[0]:
						main.give_for(p, h, args[1])
						return
		"move":   # Shift or Ctrl: their screen moves the hero, the damage and safety are ours (hero_moves.gd)
			p.moves.from_peer(args)
		"ling":   # their rotling's burst
			main.lings.burst(p)
		"rot":   # the rising rot got them
			main.round_ev.from_peer(p)
		"fall":
			if args.size() == 1 and args[0] is float and is_finite(args[0]) and not p.is_dead:
				var dmg := clampf(args[0], 0.0, 500.0)
				p._fall_hurt(dmg)

## Enemies, packed small (2026-12-22: a swarm of 150 made one 10 kB message): 17 bytes each, in
## parts that each fit one network packet. The first part goes with the rest of the run's state,
## the others on their own (net.gd). A part: [snapshot number, which part, how many parts, kinds, bytes]
const E_SIZE := 17
const E_PER_PART := 60
const E_FIRST := 9      # ...in the first part (it shares its packet with the heroes, drops and round)
const POS_STEP := 200.0   # positions in half centimetres
var _parts: Array = []
func _pack_enemies() -> void:
	_parts.clear()
	var list := get_tree().get_nodes_in_group("enemies").filter(func(e): return not e.dead and not e.net_puppet)
	var n := 1 + maxi(0, ceili(float(list.size() - E_FIRST) / E_PER_PART))
	for k in n:
		var kinds := PackedStringArray()   # "grunt", "grunt:1:fast", "bloater:2::bile" = kind:rank:affix:variant
		var some := list.slice(0, E_FIRST) if k == 0 else list.slice(E_FIRST + (k - 1) * E_PER_PART, E_FIRST + k * E_PER_PART)
		var b := PackedByteArray()
		b.resize(some.size() * E_SIZE)
		var o := 0
		for e in some:
			var full: String = e.kind if e.rank == 0 and e.variant == "" and e.affix == "" else "%s:%d:%s:%s" % [e.kind, e.rank, e.affix, e.variant]
			var ki := kinds.find(full)
			if ki < 0:
				ki = kinds.size()
				kinds.append(full)
			b.encode_u16(o, e.net_id)
			b.encode_u8(o + 2, ki)
			_put_pos(b, o + 3, e.global_position)
			b.encode_u8(o + 9, int(fposmod(e.rotation.y, TAU) / TAU * 256.0) & 255)
			var fit := minf(1.0, 60000.0 / maxf(e.max_hp, 1.0))   # (as much as fits in a half; both the same way, or a huge boss's bar stays full)
			b.encode_half(o + 10, clampf(e.hp * fit, 0.0, 60000.0))
			b.encode_half(o + 12, e.max_hp * fit)
			b.encode_u8(o + 14, clampi(int(e.speed * 8.0), 0, 255))
			b.encode_u8(o + 15, e.net_attacks & 255)
			b.encode_u8(o + 16, int(e.burrowed) | (e.climb_state() << 1) | (int(e.shield_broke) << 3) | (int(e.veiled) << 4))   # (climb state: 1 climbing, 2 sliding down)
			o += E_SIZE
		_parts.append([_snap_n, k, n, kinds, b])

static func _put_pos(b: PackedByteArray, o: int, p: Vector3) -> void:
	b.encode_s16(o, clampi(roundi(p.x * POS_STEP), -32768, 32767))
	b.encode_s16(o + 2, clampi(roundi(p.y * POS_STEP), -32768, 32767))
	b.encode_s16(o + 4, clampi(roundi(p.z * POS_STEP), -32768, 32767))

static func _get_pos(b: PackedByteArray, o: int) -> Vector3:
	return Vector3(b.decode_s16(o), b.decode_s16(o + 2), b.decode_s16(o + 4)) / POS_STEP

## The enemy parts after the first (net.gd sends each on its own)
func enemy_parts() -> Array:
	return _parts.slice(1) + ([["drops", _drops]] if not _drops.is_empty() else [])
const DROPS_APART := 12   # more drops than this go in a packet of their own (45 coins took half of it)
var _drops: Array = []

## The run as it is now (the same for every joined player)
func build_snapshot() -> Array:
	_snap_n += 1
	var full := _snap_n % FULL_EVERY == 1
	var m = main
	var boss_id: int = m.boss.net_id if m.boss != null and is_instance_valid(m.boss) and not m.boss.dead else 0
	var state := [m.round_num, m.round_kind, m.round_active, m.intermission, m.to_spawn + m.rounds.coming(), m.clock, m.day_num,
		m.is_night, m.elapsed, m.map_tier, m.boss_title, boss_id, m.blessings_bought,
		snappedf(m.scenery.healing.left, 0.5)]
	var heroes := []
	for p in m.players:
		if not is_instance_valid(p):
			continue
		heroes.append([p.net_peer, p.hero_id, p.global_position, p.body.rotation.y,
			p.net_anim if p.net_puppet else p.anim_now(), p.net_attacks, _stats(p, FAST + REVIVE_STATS), _stats(p, FULL) if full else null] + ([p.ling_at, p.ling_yaw] if p.is_dead and p.ling_at.is_finite() else []))
	_pack_enemies()
	var d_ids := PackedInt32Array()
	var d_kinds := PackedStringArray()
	var d_pos := PackedByteArray()
	for d in get_tree().get_nodes_in_group("pickups"):
		if d.net_puppet or d.is_queued_for_deletion():
			continue
		d_ids.append(d.net_id)
		d_kinds.append(d.kind)
		d_pos.resize(d_ids.size() * 6)
		_put_pos(d_pos, d_ids.size() * 6 - 6, d.global_position)
	var b_ids := PackedInt32Array()
	var b_pos := PackedVector3Array()
	for b in get_tree().get_nodes_in_group("pouches"):
		if b.net_puppet or b.opened:
			continue
		b_ids.append(b.net_id)
		b_pos.append(b.global_position)
	var drops := [d_ids, d_kinds, d_pos]
	_drops = drops if d_ids.size() > DROPS_APART else []
	return [state, heroes, _parts[0], drops if _drops.is_empty() else null, [b_ids, b_pos]]

func _stats(p: Player, names: Array) -> Array:
	var out := []
	for n in names:
		out.append(p.get(n))
	return out

# ======================= Joined =======================
func _process(delta: float) -> void:
	if not Net.is_client():
		return
	_state_t -= delta
	if _state_t > 0.0:
		return
	_state_t = STATE_EVERY
	var p: Player = main.player
	if is_instance_valid(p):
		Net.send_hero_state([p.global_position, p.velocity, p.body.rotation.y, p.anim_now(), p.yaw, p.net_warps, p.ling_at, p.ling_yaw])

func apply_snapshot(data: Array) -> void:
	if data.size() == 5 and data[0] is int:   # more enemies (a part of its own)
		if main.scenery != null:
			_apply_enemies(data)
		return
	if data.size() == 2 and data[0] is String:   # the drops, when there are many
		if main.scenery != null:
			_apply_pickups(data[1])
		return
	if data.size() < 5 or main.scenery == null:
		return
	var m = main
	var st: Array = data[0]
	# (st[9], the map tier, never changes a map: a run stays on its starting map)
	m.round_num = st[0]
	m.round_kind = st[1]
	m.round_active = st[2]
	m.intermission = st[3]
	m.to_spawn = st[4]
	m.clock = st[5]
	m.day_num = st[6]
	m.is_night = st[7]
	m.elapsed = st[8]
	m.boss_title = st[10]
	m.blessings_bought = st[12]
	m._apply_daylight()
	m.scenery.healing.left = st[13]
	_apply_heroes(data[1])
	_apply_enemies(data[2])
	if data[3] != null:
		_apply_pickups(data[3])
	_apply_pouches(data[4])
	var boss_id: int = st[11]
	m.boss = _enemies.get(boss_id) if boss_id != 0 else null

func _apply_heroes(list: Array) -> void:
	var m = main
	var seen := {}
	for h in list:
		var peer: int = h[0]
		seen[peer] = true
		var p: Player
		if peer == Net.my_id():
			p = m.player
		else:
			p = _heroes.get(peer)
			if p == null or not is_instance_valid(p):
				p = m._add_hero(false, h[1], false)
				p.net_peer = peer
				p.net_puppet = true
				p.sim_combat = false
				p.global_position = h[2]
				p.reset_physics_interpolation()
				_heroes[peer] = p
			p.player_name = str(_names.get(peer, ""))   # (the host's "names" event)
			p.net_pos = h[2]
			p.net_body_yaw = h[3]
			p.net_anim = h[4]
			p.ling_at = h[8] if h.size() > 9 else Vector3.INF
			p.ling_yaw = h[9] if h.size() > 9 else 0.0
		if int(h[5]) != p.net_attacks:   # it attacked: play the swing or shot pose
			p.net_attacks = int(h[5])
			if p.model != null and p.model.arm == null:   # (Emily's wand follows her bolts)
				p.model.attack(p._period())
			p.feel_blow()
		var hp_before: float = p.hp
		_set_stats(p, FAST + REVIVE_STATS, h[6])
		if h[7] != null:
			_set_stats(p, FULL, h[7])
		if p == m.player and p.hp < hp_before - 0.01 and not p.is_dead:   # you got hit
			p.add_trauma(0.45)
			p.damaged.emit()
	for peer in _heroes.keys():
		if not seen.has(peer):
			var p = _heroes[peer]
			_heroes.erase(peer)
			if is_instance_valid(p):
				m.remove_hero(p)

func _set_stats(p: Player, names: Array, values) -> void:
	if not values is Array or values.size() != names.size():
		return
	for i in names.size():
		p.set(names[i], values[i])

var _seen_ids := {}      # enemies seen in snapshot _seen_n so far
var _seen_n := -1
var _seen_parts := 0
func _apply_enemies(a: Array) -> void:
	if a.size() < 5 or not a[4] is PackedByteArray:
		return
	var kinds: PackedStringArray = a[3]
	var b: PackedByteArray = a[4]
	if int(a[0]) != _seen_n:
		_seen_n = a[0]
		_seen_ids = {}
		_seen_parts = 0
	_seen_parts += 1
	for i in b.size() / E_SIZE:
		var o := i * E_SIZE
		var id := b.decode_u16(o)
		_seen_ids[id] = true
		var e = _enemies.get(id)
		var hp := b.decode_half(o + 10)
		var at := _get_pos(b, o + 3)
		var yaw := b.decode_u8(o + 9) / 256.0 * TAU
		var atk := b.decode_u8(o + 15)
		var under := b.decode_u8(o + 16) & 1 != 0
		if e == null or not is_instance_valid(e):
			var k: String = kinds[b.decode_u8(o + 2)]
			e = Enemy.new()
			e.kind = k.get_slice(":", 0)
			if k.contains(":"):
				e.rank = k.get_slice(":", 1).to_int()
				e.affix = k.get_slice(":", 2)
				e.variant = k.get_slice(":", 3)
			e.net_puppet = true
			e.net_id = id
			e.hp = hp
			e.speed = b.decode_u8(o + 14) / 8.0
			main.add_child(e)
			e.global_position = at
			e.rotation.y = yaw
			e.net_attacks = atk
			_enemies[id] = e
		elif e.dead:
			continue
		elif hp < e.hp - 0.0001:
			e.net_hit_flash()
		e.hp = hp
		e.max_hp = b.decode_half(o + 12)
		e.speed = b.decode_u8(o + 14) / 8.0
		if e.kind == "burrower" and under != e.burrowed:
			e.set_burrowed(under)
		e.net_pos = at
		e.net_yaw = yaw
		e.net_climb = (b.decode_u8(o + 16) >> 1) & 3
		e.set_veil(b.decode_u8(o + 16) & 16 != 0)
		if b.decode_u8(o + 16) & 8 and not e.shield_broke:
			e.shield_broke = true
			BuffGrowth.pop(e)
		e.net_missing = 0
		if atk != e.net_attacks & 255:
			if e.kind == "spitter":
				e._spit()   # (the throat puffs up before the shot)
			else:
				e._play_attack()
			e.net_attacks = atk
	if _seen_parts < int(a[2]):   # (a part still to come, or lost: nobody is counted missing)
		return
	for id in _enemies.keys():
		if _seen_ids.has(id):
			continue
		var e = _enemies[id]
		if not is_instance_valid(e) or e.dead:
			_enemies.erase(id)
			continue
		e.net_missing += 1   # gone without a death message (a boss's leftovers, a new map): after a moment
		if e.net_missing >= 4:
			_enemies.erase(id)
			e.vanish()

func _apply_pickups(a: Array) -> void:
	var ids: PackedInt32Array = a[0]
	var kinds: PackedStringArray = a[1]
	var pos: PackedByteArray = a[2]
	var seen := {}
	for i in ids.size():
		var id := ids[i]
		seen[id] = true
		var d = _pickups.get(id)
		if d == null or not is_instance_valid(d):
			d = Pickup.new()
			d.kind = kinds[i]
			d.net_puppet = true
			d.net_id = id
			main.add_child(d)
			d.global_position = _get_pos(pos, i * 6)
			_pickups[id] = d
		d.net_pos = _get_pos(pos, i * 6)
	for id in _pickups.keys():
		if not seen.has(id):
			var d = _pickups[id]
			_pickups.erase(id)
			if is_instance_valid(d):
				d.queue_free()

func _apply_pouches(a: Array) -> void:
	var ids: PackedInt32Array = a[0]
	var pos: PackedVector3Array = a[1]
	var seen := {}
	for i in ids.size():
		var id := ids[i]
		seen[id] = true
		var b = _pouches.get(id)
		if b == null or not is_instance_valid(b):
			b = SporePouch.new()
			b.net_puppet = true
			b.net_id = id
			main.add_child(b)
			_pouches[id] = b
		b.global_position = pos[i]
	for id in _pouches.keys():
		if not seen.has(id):
			var b = _pouches[id]
			_pouches.erase(id)
			if is_instance_valid(b):
				b.remove_from_group("pouches")
				b.queue_free()

## Something happened on the host (net.gd event_all / event_to)
var _names := {}   # joined: peer -> player name, from the host (send_names)

func on_event(kind: String, a: Array) -> void:
	var m = main
	match kind:
		"extra":
			m.proto.on_net(a[0], a[1])
		"feat":   # feats.gd, and the cards and depth of this run
			m.feats.on_net(a)
		"names":
			_names = a[0]
		"omens":   # main.gd OMENS (hero speed, stamina and the dark apply here)
			m.omens_wait = a[1]
			m.set_omens(a[0])
		"rounds":
			m.rounds.on_net(a[0], a[1])
		"fx":
			var f: Array = a[1]
			match a[0]:
				"burst":
					Fx.burst(m, f[0], f[1], f[2], f[3], f[4], f[5] if f.size() > 5 else Vector3.ZERO)
				"popup":
					Fx.popup(m, f[0], f[1], f[2], f[3], f[4])
				"slash":
					Fx.slash(m, f[0], f[1], f[2], f[3], f[4])
				"beam":
					Fx.beam(m, f[0], f[1], f[2])
				"shockwave":
					Fx.shockwave(m, f[0], f[1], f[2])
				"warn":
					Fx.warn(m, f[0], f[1], f[2], f[3])
				"rip":
					Fx.rip(m, f[0], f[1], f[2], f[3], f[4], f[5], f[6])
				"aim":
					Fx.aim(m, f[0], f[1], f[2], f[3], f[4])
				"charge":
					Fx.charge(m, f[0], f[1], f[2], f[3])
				"lob":
					Fx.lob(m, f[0], f[1], f[2], f[3])
		"cast":   # another hero used their ability (or a joined Emily's ward went off)
			var who = m.player if a[0] == Net.my_id() else _heroes.get(a[0])
			if who != null and is_instance_valid(who) and who.model != null:
				who.model.ability()
		"wand":   # an Emily is about to shoot at this enemy
			var caster = m.player if a[0] == Net.my_id() else _heroes.get(a[0])
			if caster != null and is_instance_valid(caster):
				caster._wand_to(_enemies.get(a[1]))
		"move":   # another hero used Shift or Ctrl
			var mover = m.player if a[0] == Net.my_id() else _heroes.get(a[0])
			if mover != null and is_instance_valid(mover):
				mover.moves.show(a[1], a[2], a[3], a[4])
		"sound":
			Sfx.play(a[0], a[1], a[2], a[3] if a.size() > 3 else Vector3.INF)
		"mood":
			Sfx.set_mood(a[0])
		"banner":
			m._banner_local(a[0], a[1])
		"shot":
			var pr := Projectile.new()
			pr.net_ghost = true
			pr.net_id = a[0]
			pr.dir = a[2]
			pr.speed = a[3]
			pr.life = a[4]
			pr.hostile = a[5]
			pr.look = a[6]
			if a[7] != 0 and is_instance_valid(_enemies.get(a[7])):   # (a star curves after the same enemy)
				pr.homing = _enemies[a[7]]
				pr.turn = a[8]
			var from: Vector3 = a[1]
			if not a[5] and a.size() > 9 and a[9] != 0:   # a hero's own shot: from their weapon as it is on this screen
				var by = m.player if a[9] == Net.my_id() else _heroes.get(a[9])
				if by != null and is_instance_valid(by):
					from = by.show_shot(from, pr.dir, pr.homing)
			if a[5] and a.size() > 9 and a[9] != 0:   # (a curse after a hero)
				var h = m.player if a[9] == Net.my_id() else _heroes.get(a[9])
				if h != null and is_instance_valid(h):
					pr.homing_hero = h
					pr.turn = a[8]
			m.add_child(pr)
			pr.global_position = from
			_shots[a[0]] = pr
			if _shots.size() > 400:   # (ends that never arrived)
				for k in _shots.keys():
					if not is_instance_valid(_shots[k]):
						_shots.erase(k)
		"shot_end":
			var pr = _shots.get(a[0])
			_shots.erase(a[0])
			if pr != null and is_instance_valid(pr):
				pr.queue_free()
		"hire":   # a hired sporeling throws (hireling.gd)
			for h in m.players:
				if is_instance_valid(h) and h.net_peer == a[0] and h.has_meta("hireling") and is_instance_valid(h.get_meta("hireling")):
					h.get_meta("hireling").throw(a[1])
		"eact":
			var en = _enemies.get(a[0])
			if en != null and is_instance_valid(en):
				en._play_clip(a[1])
		"edie":
			var e = _enemies.get(a[0])
			_enemies.erase(a[0])
			if e != null and is_instance_valid(e):
				e.net_die()
		"merchant":
			m.wares.stock = a[1]
			m._merchant_at(a[0])
		"merchant_gone":
			m._merchant_leave(false)
		"menu":
			if not m.game_over:
				m._queue_menu(a[0])
		"warp":
			m.player.place_at(a[0])
			m.player.net_warps = a[1]
		"shake":
			m.player.add_trauma(a[0])
		"struck":
			m.player.struck_from = a[0]
		"frost":
			m.player.frost(a[0])
		"weather":
			m.scenery.weather.set_current(a[0])
		"event":   # rising rot, rockfall (round_events.gd)
			m.round_ev.on_net(a[0], a[1])
		"finds":   # ore and blooms (map_finds.gd)
			m.scenery.finds.on_net(a[0])
		"toy":   # playthings.gd
			m.scenery.toys.on_net(a)
		"ling":   # a friend's rotling burst
			var whose = m.player if a[0] == Net.my_id() else _heroes.get(a[0])
			if whose != null and is_instance_valid(whose):
				m.lings.pop(whose)
		"won":
			m.king_fell()
		"over":
			if not m.game_over:
				m._on_died()
