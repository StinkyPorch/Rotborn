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
	"blessings", "trades", "rerolls"]   # (what your next blessing, ware or reroll costs)
const FULL := ["speed", "jump_speed", "max_jumps", "damage", "fire_delay", "projectiles", "pickup_range",
	"attack_range", "crit_chance", "crit_mult", "shield_every", "ability_cd_mult", "blades", "coin_mult",
	"coin_luck", "slide_cd_mult", "nova_every", "blossom", "pierce_bonus", "execute_bonus", "boss_dmg",
	"lifesteal_chance", "chill_chance", "frenzy", "flat_armor", "second_wind", "drop_luck", "xp_mult",
	"aura_dmg", "chain_every", "thorns", "dmg_taken", "regen", "heal_per_kill"]
const REVIVE_STATS := ["revive_tier", "revive_progress"]   # sent with FAST: the revive ring over a downed hero
const FULL_EVERY := 15     # snapshots
const STATE_EVERY := 1.0 / 20.0   # joined: how often your hero's position goes to the host
const PICKS := ["level", "milestone", "chest", "relic", "pouch", "blessing"]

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
		Net.client_loaded(main.player.hero_id, Meta.my_levels(), main.player.player_name)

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
	p.place_at(lead.global_position + Vector3(2.0, 0.5, 1.5))
	p.invuln = 2.0
	p.player_name = pname if pname != "" else "Player %d" % main.players.size()
	_heroes[id] = p
	if _restore(p):
		main._banner("%s is back, level %d." % [p.display_name(), p.level], 3.0)
	else:
		main._banner("%s joined the run as %s." % [p.display_name(), p.hero_name], 3.0)
	send_names()
	_catch_up(id)

## Host: things told once, as they happen, that this player missed: before they joined, or
## while their game was still building the map. (A new map they missed is in the snapshots.)
func _catch_up(id: int) -> void:
	Net.event_to(id, "weather", [main.scenery.weather.current])
	Net.event_to(id, "omen", [main.omen, main.omen_rounds])
	Net.event_to(id, "mood", [Sfx.mood])
	main.proto.catch_up(id)
	if main.merchant != null and is_instance_valid(main.merchant):
		Net.event_to(id, "merchant", [main.merchant.global_position])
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
	_kept[p.player_name + "|" + p.hero_id] = s

func _restore(p: Player) -> bool:
	var key := p.player_name + "|" + p.hero_id
	if not _kept.has(key):
		return false
	var s: Dictionary = _kept[key]
	_kept.erase(key)
	main.proto.set_state(p, s["_evo"])
	s.erase("_evo")
	for n in s:
		if not n in ["is_dead", "dmg_mult", "ability_time", "rush_time", "revive_progress"]:   # (nothing half-finished)
			p.set(n, s[n])
	p.hp = clampf(p.hp, p.max_hp * 0.4, p.max_hp)
	return true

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
	p.net_pos = data[0]
	p.velocity = data[1]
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
			if args.size() == 2 and args[0] in PICKS:
				var k: String = "level" if args[0] == "blessing" or args[0] == "pouch" else args[0]
				if not main._apply_pick(p, k, str(args[1])):
					main._auto_pick(p, k)   # their list was a little out of date: one at random
		"reroll":
			main.reroll_for(p)
		"buy":
			if args.size() == 1 and not p.is_dead:
				main.buy_for(p, str(args[0]))
		"fall":
			if args.size() == 1 and args[0] is float and is_finite(args[0]) and not p.is_dead:
				var dmg := clampf(args[0], 0.0, 500.0)
				p._fall_hurt(dmg)

## The run as it is now (the same for every joined player)
func build_snapshot() -> Array:
	_snap_n += 1
	var full := _snap_n % FULL_EVERY == 1
	var m = main
	var s: Sanctum = m.scenery.sanctum
	var lg = m.scenery.ledge
	var boss_id: int = m.boss.net_id if m.boss != null and is_instance_valid(m.boss) and not m.boss.dead else 0
	var state := [m.round_num, m.round_kind, m.round_active, m.intermission, m.to_spawn, m.clock, m.day_num,
		m.is_night, m.elapsed, m.map_tier, m.boss_title, boss_id, m.blessings_bought,
		s.sealed, s.boss_lock, s.gate_down, s.gate_hp, s.gate_max, lg != null and lg.unlocked]
	var heroes := []
	for p in m.players:
		if not is_instance_valid(p):
			continue
		heroes.append([p.net_peer, p.hero_id, p.global_position, p.body.rotation.y,
			p.net_anim if p.net_puppet else p.anim_now(), p.net_attacks, _stats(p, FAST + REVIVE_STATS), _stats(p, FULL) if full else null])
	var e_ids := PackedInt32Array()
	var e_kinds := PackedStringArray()
	var e_pos := PackedVector3Array()
	var e_num := PackedFloat32Array()   # yaw, hp, max hp, speed per enemy
	var e_atk := PackedInt32Array()
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.dead or e.net_puppet:
			continue
		e_ids.append(e.net_id)
		e_kinds.append(e.kind if e.rank == 0 else ("%s:%d" % [e.kind, e.rank] + (":" + e.affix if e.affix != "" else "")))   # "grunt:2", "grunt:1:fast"
		e_pos.append(e.global_position)
		e_num.append_array([e.rotation.y, e.hp, e.max_hp, -e.speed if e.burrowed else e.speed])   # (negative speed: a burrower under the ground)
		e_atk.append(e.net_attacks)
	var d_ids := PackedInt32Array()
	var d_kinds := PackedStringArray()
	var d_pos := PackedVector3Array()
	for d in get_tree().get_nodes_in_group("pickups"):
		if d.net_puppet or d.is_queued_for_deletion():
			continue
		d_ids.append(d.net_id)
		d_kinds.append(d.kind)
		d_pos.append(d.global_position)
	var b_ids := PackedInt32Array()
	var b_pos := PackedVector3Array()
	for b in get_tree().get_nodes_in_group("pouches"):
		if b.net_puppet or b.opened:
			continue
		b_ids.append(b.net_id)
		b_pos.append(b.global_position)
	return [state, heroes, [e_ids, e_kinds, e_pos, e_num, e_atk], [d_ids, d_kinds, d_pos], [b_ids, b_pos]]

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
		Net.send_hero_state([p.global_position, p.velocity, p.body.rotation.y, p.anim_now(), p.yaw])

func apply_snapshot(data: Array) -> void:
	if data.size() < 5 or main.scenery == null:
		return
	var m = main
	var st: Array = data[0]
	if int(st[9]) > m.map_tier:   # the run moved on while we were still building the last map
		on_event("teleport", [st[9]])
		return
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
	var s: Sanctum = m.scenery.sanctum
	if s != null:
		s.net_sync(st[13], st[14], st[15], st[16], st[17])
	if st[18] and m.scenery.ledge != null and not m.scenery.ledge.unlocked:
		m.scenery.ledge.unlock()
	_apply_heroes(data[1])
	_apply_enemies(data[2])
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
		if int(h[5]) != p.net_attacks:   # it attacked: play the swing or shot pose
			p.net_attacks = int(h[5])
			if p.model != null:
				p.model.attack(p._period())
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

func _apply_enemies(a: Array) -> void:
	var ids: PackedInt32Array = a[0]
	var kinds: PackedStringArray = a[1]
	var pos: PackedVector3Array = a[2]
	var num: PackedFloat32Array = a[3]
	var atk: PackedInt32Array = a[4]
	var seen := {}
	for i in ids.size():
		var id := ids[i]
		seen[id] = true
		var e = _enemies.get(id)
		var hp := num[i * 4 + 1]
		if e == null or not is_instance_valid(e):
			e = Enemy.new()
			e.kind = kinds[i].get_slice(":", 0)
			e.rank = kinds[i].get_slice(":", 1).to_int() if kinds[i].contains(":") else 0
			e.affix = kinds[i].get_slice(":", 2) if kinds[i].count(":") >= 2 else ""
			e.net_puppet = true
			e.net_id = id
			e.hp = hp
			e.speed = absf(num[i * 4 + 3])
			main.add_child(e)
			e.global_position = pos[i]
			e.rotation.y = num[i * 4]
			e.net_attacks = atk[i]
			_enemies[id] = e
		elif e.dead:
			continue
		elif hp < e.hp - 0.0001:
			e.net_hit_flash()
		e.hp = hp
		e.max_hp = num[i * 4 + 2]
		e.speed = absf(num[i * 4 + 3])
		if e.kind == "burrower" and (num[i * 4 + 3] < 0.0) != e.burrowed:
			e.set_burrowed(num[i * 4 + 3] < 0.0)
		e.net_pos = pos[i]
		e.net_yaw = num[i * 4]
		e.net_missing = 0
		if atk[i] != e.net_attacks:
			if e.kind == "spitter":
				e._spit()   # (the throat puffs up before the shot)
			else:
				e._play_attack()
			e.net_attacks = atk[i]
	for id in _enemies.keys():
		if seen.has(id):
			continue
		var e = _enemies[id]
		if not is_instance_valid(e) or e.dead:
			_enemies.erase(id)
			continue
		e.net_missing += 1   # gone without a death message (a boss's leftovers, a new map): after a moment
		if e.net_missing >= 4:
			_enemies.erase(id)
			e.queue_free()

func _apply_pickups(a: Array) -> void:
	var ids: PackedInt32Array = a[0]
	var kinds: PackedStringArray = a[1]
	var pos: PackedVector3Array = a[2]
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
			d.global_position = pos[i]
			_pickups[id] = d
		d.net_pos = pos[i]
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
		"names":
			_names = a[0]
		"omen":   # main.gd OMENS: a rare event for 1 or 2 rounds (hero speed applies here)
			m.set_omen(str(a[0]), int(a[1]))
		"fx":
			var f: Array = a[1]
			match a[0]:
				"burst":
					Fx.burst(m, f[0], f[1], f[2], f[3], f[4])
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
		"sound":
			Sfx.play(a[0], a[1], a[2])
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
			m.add_child(pr)
			pr.global_position = a[1]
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
		"edie":
			var e = _enemies.get(a[0])
			_enemies.erase(a[0])
			if e != null and is_instance_valid(e):
				e.net_die()
		"merchant":
			m._merchant_at(a[0])
		"merchant_gone":
			m._merchant_leave(false)
		"menu":
			if not m.game_over:
				m._queue_menu(a[0])
		"warp":
			m.player.place_at(a[0])
		"shake":
			m.player.add_trauma(a[0])
		"weather":
			m.scenery.weather.set_current(a[0])
		"ledge":
			if m.scenery.ledge != null and not m.scenery.ledge.unlocked:
				m.scenery.ledge.unlock()
		"teleport":
			if int(a[0]) <= m.map_tier:   # (already there: a snapshot said so first)
				return
			_enemies.clear()
			_pickups.clear()
			_pouches.clear()
			_shots.clear()
			m.map_tier = int(a[0]) - 1
			m._teleport()
		"over":
			if not m.game_over:
				m._on_died()
