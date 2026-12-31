extends Node3D
## One job with a reward on each of the four ledges (2026-12-23), dealt out with the map's dice:
##   hold     stand in the circle while more enemies come: coins
##   ambush   step in and a ring of tough ones wakes; kill them all: a chest
##   chimes   touch the three crystals within 9 s of each other: a free upgrade for everyone up there
##   run      a trail of coins along the caps; reach the corner in time: quick feet and your ability back
## Then it rests for some rounds. The two big prizes share a rest, so a round never gives both.
## They sleep while the rot or a rockfall is on. The host runs them; joined screens are told what to show.

const Looks := preload("res://ring_looks.gd")
const JOBS := {
	"hold": {"name": "Coin nest", "col": Color(1.0, 0.8, 0.3), "rest": 2},
	"chimes": {"name": "Crystal chimes", "col": Color(0.62, 0.42, 1.0), "rest": 5, "big": true},
	"ambush": {"name": "Old grave", "col": Color(1.0, 0.55, 0.3), "rest": 5, "big": true},
	"run": {"name": "Cap run", "col": Color(0.4, 1.0, 0.7), "rest": 2},
}
const BIG_REST := 3          # after one big prize the other sleeps this many rounds too
const R := 3.6
const HOLD_SECS := 8.0
const HOLD_FOES := 2.5       # one more this often
const CHIME_SECS := 9.0
const CHIME_OUT := 5.5
const RUN_SECS := 18.0
const COINS := 4             # coins of the nest and the trail (each hero)...
const COINS_ROUND := 0.5     # ...and this much more a round
const TELL_EVERY := 0.2

enum { OFF, READY, ON }

var ledge: Ledge
var list: Array = []         # one Dictionary for each side
var _tell_t := 0.0

func build(l: Ledge) -> void:
	ledge = l
	var kinds: Array = JOBS.keys()
	kinds.shuffle()
	for i in 4:
		var at := Ledge.side_point(i, 0.8, 4.4, Ledge.H + 0.05)
		var path: Array = [at, Ledge.side_point(i, 7.0, 4.8, Ledge.H)]
		if ledge.caves != null:   # through the cave and out of its first opening
			path.append_array(ledge.caves.pts[i].slice(1, 6))
		for k in range(Ledge.CHAIN.size() - 1, -1, -1):
			var q: Array = Ledge.CHAIN[k]
			path.append(Ledge.side_point(i, q[0], q[3], q[1]))
		path.append(Ledge.corner_at(i))
		list.append({"kind": kinds[i], "pos": at, "path": path, "state": OFF, "t": 0.0, "more": 0.0, "ready_at": 1,
			"foes": [], "coins": [], "bells": [0.0, 0.0, 0.0], "node": null, "view": [], "sent": []})

static func _bell(k: int, side: int) -> Vector3:   # (the same on every ledge, clear of ledge_marks.gd)
	return Ledge.tangent(side) * [4.6, -3.6, 0.6][k] + Ledge.normal(side) * [-1.6, -3.2, 5.4][k]

func _main():
	var m = ledge.sc.get_parent()
	return m if m != null and m.get("proto") != null and m.get("round_ev") != null and m.player != null else null

func _physics_process(delta: float) -> void:
	var main = _main()
	if main == null or Net.is_client():
		return
	for s in list:
		_tick(main, s, delta)
	_tell_t -= delta
	if _tell_t <= 0.0 and Net.is_host():
		_tell_t = TELL_EVERY
		for i in list.size():
			if list[i]["view"] != list[i]["sent"]:
				list[i]["sent"] = list[i]["view"].duplicate()
				Net.event_all("job", [i, list[i]["sent"]])

## Host: what a new player has missed
func catch_up(id: int) -> void:
	for i in list.size():
		Net.event_to(id, "job", [i, list[i]["view"]])

func on_net(i: int, view: Array) -> void:
	if i >= 0 and i < list.size():
		list[i]["view"] = view

# ---------------- The jobs (host) ----------------
func _near(main, at: Vector3, r: float) -> Array:
	return main.players.filter(func(p): return is_instance_valid(p) and not p.is_dead \
		and Vector2(p.global_position.x - at.x, p.global_position.z - at.z).length() < r and absf(p.global_position.y - at.y) < 3.5)

func _tick(main, s: Dictionary, delta: float) -> void:
	var quiet: bool = not main.round_active or main.game_over or main.round_ev.cur != ""
	if s["state"] == OFF:
		if not quiet and main.round_num >= s["ready_at"]:
			s["state"] = READY
			s["t"] = 0.0
			s["bells"] = [0.0, 0.0, 0.0]
	elif quiet:   # (nothing lost: it's there again next round)
		_clear_trail(s, true)
		if s["kind"] == "ambush" and s["state"] == ON and not main.game_over and main.round_ev.cur == "" and main.round_kind != "boss" \
				and not s["foes"].any(func(e): return is_instance_valid(e) and not e.dead):
			_win(main, s, [])   # (they were the round's last enemies: it ended before this looked, and the chest never came)
		s["state"] = OFF
	var nm: String = JOBS[s["kind"]]["name"]
	if s["state"] == OFF:
		s["view"] = [OFF, 0.0, "", 0]
		return
	var on := _near(main, s["pos"], R)
	var text := ""
	var fill := 1.0
	var extra := 0
	match s["kind"]:
		"hold":
			text = "Stand in the circle" if s["t"] <= 0.0 else "%d%%" % int(100.0 * s["t"] / HOLD_SECS)
			if not on.is_empty():
				s["state"] = ON
				s["t"] += delta
				s["more"] -= delta
				if s["more"] <= 0.0:
					s["more"] = HOLD_FOES
					_foe(main, s, false, randf() * TAU)
			fill = s["t"] / HOLD_SECS
			if s["t"] >= HOLD_SECS:
				_win(main, s, on)
		"ambush":
			var left: int = s["foes"].filter(func(e): return is_instance_valid(e) and not e.dead).size()
			text = "Step in to wake them" if s["state"] == READY else "%d left" % left
			if s["state"] == READY and not on.is_empty():
				s["state"] = ON
				s["foes"] = []
				for k in 5:
					_foe(main, s, k < 2, k * TAU / 5.0)
				Sfx.play("summon", -2.0, 1.0, s["pos"])
			elif s["state"] == ON and left == 0:
				_win(main, s, _near(main, s["pos"], 30.0))
		"chimes":
			var lit := 0
			for k in 3:
				s["bells"][k] = maxf(0.0, s["bells"][k] - delta)
				var at: Vector3 = s["pos"] + _bell(k, list.find(s))
				if not _near(main, at, 2.2).is_empty():
					if s["bells"][k] <= 0.0:
						Sfx.play("chime", -2.0, [1.0, 1.25, 1.5][mini(lit, 2)], at)
						Fx.burst(main, at + Vector3(0, 1.6, 0), JOBS["chimes"]["col"], 14, 5.0, 0.1)
					s["bells"][k] = CHIME_SECS
				if s["bells"][k] > 0.0:
					lit += 1
					extra |= 1 << k
			text = "Ring all three" if lit == 0 else "%d of 3, quick" % lit
			fill = lit / 3.0
			if lit == 3:
				_win(main, s, _near(main, s["pos"], 16.0))
		"run":
			if s["state"] == READY:
				text = "Step in, then follow the coins"
				if not on.is_empty():
					s["state"] = ON
					s["t"] = RUN_SECS
					_lay_trail(main, s)
					Sfx.play("ready", 0.0, 1.0, s["pos"])
			if s["state"] == ON:
				s["t"] -= delta
				extra = 8   # (the circle waits at the other end)
				text = "%d s" % ceili(maxf(0.0, s["t"]))
				var there := _near(main, s["path"][-1], R + 1.0)
				if not there.is_empty():
					_win(main, s, there)
				elif s["t"] <= 0.0:
					_clear_trail(s, true)
					_sleep(main, s)
	s["view"] = [s["state"], snappedf(clampf(fill, 0.0, 1.0), 0.02), "%s\n%s" % [nm, text], extra] if s["state"] != OFF else [OFF, 0.0, "", 0]

func _coins(main) -> int:
	return roundi((COINS + COINS_ROUND * main.round_num) * main.players.size())

func _lay_trail(main, s: Dictionary) -> void:
	s["coins"] = []
	var path: Array = s["path"]
	var n := _coins(main)
	for k in n:
		var f := (k + 1.0) / (n + 1.0) * (path.size() - 1)
		var i := mini(int(f), path.size() - 2)
		var c := Pickup.new()
		c.kind = "coin"
		main.add_child(c)
		c.global_position = (path[i] as Vector3).lerp(path[i + 1], f - i) + Vector3(0, 0.9, 0)
		s["coins"].append(c)

func _clear_trail(s: Dictionary, gone: bool) -> void:
	for c in s["coins"]:
		if is_instance_valid(c) and gone and not c.attracted:
			c.queue_free()
	s["coins"] = []

## One more enemy near the job. It pays nothing: the job does.
func _foe(main, s: Dictionary, tough: bool, ang: float) -> void:
	if get_tree().get_node_count_in_group("enemies") >= main.CROWD_CAP:
		return
	var at: Vector3 = s["pos"] + Vector3(cos(ang), 0, sin(ang)) * (R + 1.2)
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3(0, 2.5, 0), at + Vector3(0, -3, 0), 1))
	if not hit.is_empty():
		at = hit["position"]
	var e = main._spawn_enemy("grunt" if randf() < 0.6 else "hound", 0, at + Vector3(0, 0.2, 0))
	if e == null:
		return
	e.pays = false
	if tough:
		e.hp *= 2.0
		e.max_hp = e.hp
	s["foes"].append(e)
	Fx.burst(main, at + Vector3(0, 0.6, 0), JOBS[s["kind"]]["col"], 12, 5.0, 0.12)

func _sleep(main, s: Dictionary) -> void:
	s["state"] = OFF
	s["ready_at"] = main.round_num + int(JOBS[s["kind"]]["rest"])

func _win(main, s: Dictionary, who: Array) -> void:
	_sleep(main, s)
	var job: Dictionary = JOBS[s["kind"]]
	if job.has("big"):
		for o in list:
			if o != s and JOBS[o["kind"]].has("big"):
				o["ready_at"] = maxi(o["ready_at"], main.round_num + BIG_REST)
				if o["state"] == READY:
					o["state"] = OFF
	var at: Vector3 = s["pos"] if s["kind"] != "run" else s["path"][-1]
	Fx.shockwave(main, at + Vector3(0, 0.2, 0), R + 3.0, job["col"])
	Sfx.play("gift")
	match s["kind"]:
		"hold":
			for k in _coins(main):
				var a := randf() * TAU
				main._spawn_pickup("coin", at + Vector3(cos(a), 1.2, sin(a)) * randf_range(0.4, 2.5))
		"chimes":
			for p in who:
				main._offer(p, "pouch")
		"ambush":
			main._spawn_pickup("chest", at + Vector3(0, 1.5, 0))
		"run":
			_clear_trail(s, false)
			for p in who:
				p.add_spore_buff("haste", SporePouch.BUFF_TIME)
				p.ability_cd = 0.0
				Fx.popup(main, p.global_position + Vector3(0, 2.4, 0), "Quick feet for %d s" % int(SporePouch.BUFF_TIME), job["col"], 48, 0.8)
	Fx.popup(main, at + Vector3(0, 3.0, 0), str(job["name"]).to_upper() + " DONE", job["col"], 56, 0.8)

# ---------------- What every screen shows ----------------
func _process(_delta: float) -> void:
	var main = _main()
	if main == null:
		return
	for s in list:
		if s["node"] == null:
			_show(main, s)
		var v: Array = s["view"]
		var up: bool = v.size() >= 4 and v[0] != OFF
		var n: Node3D = s["node"]
		if n.visible != up:
			n.visible = up
		if up != n.is_in_group("proto_marks"):   # (minimap.gd)
			if up:
				n.add_to_group("proto_marks")
			else:
				n.remove_from_group("proto_marks")
		if not up:
			continue
		n.global_position = s["path"][-1] if v[3] & 8 else s["pos"]
		var k := clampf(v[1], 0.01, 1.0)
		s["disc"].scale = Vector3(k, 1, k)
		var tag: Node3D = s["tag"]
		tag.visible = main.player.global_position.distance_to(n.global_position) < 30.0 and not main._banner_on
		tag.text = v[2]
		tag.k = v[1] if v[1] > 0.0 else -1.0
		for b in s["lamps"].size():
			s["lamps"][b].light_energy = 3.5 if v[3] & (1 << b) else 0.4

func _show(main, s: Dictionary) -> void:
	var col: Color = JOBS[s["kind"]]["col"]
	var n := Node3D.new()
	n.visible = false
	add_child(n)
	n.global_position = s["pos"]
	n.set_meta("map_mark", col)
	s["node"] = n
	s["disc"] = main.proto._ring(n, R, col)
	s["tag"] = main.proto._tag(n, 4.2, col, {"hold": "coin", "chimes": "star", "ambush": "skull", "run": "flag"}[s["kind"]])
	Looks.beam(n, col)
	Looks.Models.job(self, s["kind"], s["pos"], list.find(s), col)   # (looks only)
	s["lamps"] = []
	if s["kind"] != "chimes":
		return
	for k in 3:
		var b := Node3D.new()
		b.position = _bell(k, list.find(s))
		n.add_child(b)
		Looks.chime(b, col)
		var l := OmniLight3D.new()
		l.light_color = col
		l.omni_range = 7.0
		l.light_energy = 0.4
		l.position.y = 1.6
		b.add_child(l)
		s["lamps"].append(l)
