extends Node3D
## One great thing on each ledge that helps in a fight (2026-12-30). Stand by it while its light burns:
##   0 bell      rings, and every enemy on its feet stands dazed (bosses don't care)
##   1 ember     the furnace cap spits fire onto five packs of them
##   2 prism     burns the three strongest
##   3 lily      its dew heals every hero, wherever they are
## Then its light goes out and it gathers strength again (CHARGE seconds of a round). Damage is a share of their health,
## little on bosses, so it stays worth the climb and never wins a round by itself. The host runs them; joined
## screens are told how full each is and what one did. Models: models/caverns/marks.glb (tools/blender/ring_marks.py)

const CavernKit := preload("res://cavern_kit.gd")
const Models := preload("res://ring_models.gd")
const AT := [[-5.6, 8.0], [-5.6, 8.2], [-5.6, 8.0], [-6.4, 7.8]]   # along, depth
const SIZE := 0.72
const MESH := ["MarkBell", "MarkEmber", "MarkPrism", "MarkLily"]
const NAMES := ["Old bell", "Ember cap", "Prism", "Dew lily"]
const WHAT := ["Stand here: dazes every enemy", "Stand here: rains fire on them", "Stand here: burns the strongest", "Stand here: heals everyone"]
const COL := [Color(0.62, 1.0, 0.42), Color(1.0, 0.55, 0.2), Color(0.72, 0.5, 1.0), Color(0.45, 0.9, 1.0)]
const TOP := [2.6, 3.4, 2.7, 3.2]     # where its light sits, before SIZE
const CHARGE := 75.0
const REACH := 3.3
const HOLD := 0.7
const DAZE := 3.0
const DAZE_MINI := 1.2
const FIRES := 5
const FIRE_R := 4.5
const FIRE_AFTER := 1.0
const FIRE := [0.30, 0.18, 0.05]      # share of its health: common, elite, mini boss and boss
const BURN := [0.60, 0.35, 0.07]
const HEAL := 0.35
const TELL_EVERY := 0.25

var ledge: Ledge
var list: Array = []       # {pos, full 0..1, on, mat, lamp, tag, swing, shake}
var _tell_t := 0.0
var _sent: Array = []

static func ok() -> bool:
	return CavernKit.has("MarkBell")

func build(l: Ledge) -> void:
	ledge = l
	for i in 4:
		var n := Node3D.new()
		n.position = Ledge.side_point(i, AT[i][0], AT[i][1], Ledge.H)
		n.rotation.y = Models._facing(i)
		n.scale = Vector3.ONE * SIZE
		add_child(n)
		var mat := ShaderMaterial.new()
		mat.shader = load("res://shaders/mini_boss.gdshader")
		mat.set_shader_parameter("noises", load("res://textures/caverns/noises.png"))
		var mi := CavernKit.node(MESH[i], mat, Vector3.ZERO)
		mi.set_meta("fits", true)
		n.add_child(mi)
		var swing: Node3D = null
		if i == 0:   # (the bell hangs from up here)
			swing = Node3D.new()
			swing.position.y = 6.2
			n.add_child(swing)
			var bell := CavernKit.node("MarkBellSwing", mat, Vector3(0, -6.2, 0))
			bell.set_meta("fits", true)
			swing.add_child(bell)
		var body := StaticBody3D.new()   # (not under n: shapes don't like being scaled)
		var cs := CollisionShape3D.new()
		var sh := ConcavePolygonShape3D.new()
		var f := mi.mesh.get_faces()
		for k in f.size():
			f[k] *= SIZE
		sh.set_faces(f)
		cs.shape = sh
		body.add_child(cs)
		body.position = n.position
		body.rotation = n.rotation
		add_child(body)
		var lamp: OmniLight3D = ledge.sc._omni(self, n.position + Vector3(0, TOP[i] * SIZE + 1.0, 0) - Ledge.normal(i) * 1.8, COL[i], 0.0, 9.0)
		lamp.shadow_enabled = false
		lamp.distance_fade_enabled = true
		lamp.distance_fade_begin = 60.0
		lamp.distance_fade_length = 15.0
		list.append({"pos": n.position, "node": n, "full": 1.0, "on": 0.0, "mat": mat, "lamp": lamp, "tag": null, "swing": swing, "shake": 0.0, "glow": -1.0})

func _main():
	var m = ledge.sc.get_parent()
	return m if m != null and m.get("proto") != null and m.get("round_ev") != null and m.player != null else null

# ---------------- Host ----------------
func _physics_process(delta: float) -> void:
	var main = _main()
	if main == null or Net.is_client():
		return
	var busy: bool = main.round_active and not main.game_over
	for i in 4:
		var s: Dictionary = list[i]
		if not busy:
			s["on"] = 0.0
			continue
		if s["full"] < 1.0:
			s["full"] = minf(1.0, s["full"] + delta / CHARGE)
			continue
		var by: Array = main.players.filter(func(p): return is_instance_valid(p) and not p.is_dead and _by(p, s))
		s["on"] = s["on"] + delta if not by.is_empty() else 0.0
		if s["on"] >= HOLD:
			var hit := _targets(main, i)
			if not hit.is_empty():
				s["on"] = 0.0
				s["full"] = 0.0
				_do(main, i, hit)
	_tell_t -= delta
	if _tell_t <= 0.0 and Net.is_host():
		_tell_t = TELL_EVERY
		var now := _state()
		if now != _sent:
			_sent = now
			Net.event_all("mark", [-1, now])

func _by(p, s: Dictionary) -> bool:
	var d: Vector3 = p.global_position - s["pos"]
	return absf(d.y) < 2.5 and Vector2(d.x, d.z).length() < REACH

func _state() -> Array:
	return list.map(func(s): return snappedf(s["full"], 0.02))

## Host: what a new player has missed
func catch_up(id: int) -> void:
	Net.event_to(id, "mark", [-1, _state()])

static func _weight(e) -> int:
	return 2 if e.rank == 2 or e.is_boss() else (1 if e.rank == 1 else 0)

## What it would do now: enemies, places or heroes. Nothing: it waits
func _targets(main, i: int) -> Array:
	if i == 3:
		var alive: Array = main.players.filter(func(p): return is_instance_valid(p) and not p.is_dead)
		return alive if alive.any(func(p): return p.hp < p.max_hp * 0.9) else []
	var foes: Array = get_tree().get_nodes_in_group("enemies").filter(func(e): return not e.dead and not e.burrowed and not e.veiled)
	match i:
		0:
			return foes.filter(func(e): return not e.is_boss() and not e.flyer())
		1:
			foes.shuffle()
			var out: Array = []
			for e in foes:
				if out.size() < FIRES and not out.any(func(o): return o.global_position.distance_to(e.global_position) < FIRE_R * 1.3):
					out.append(e)
			return out
	foes.sort_custom(func(a, b): return a.hp > b.hp)
	return foes.slice(0, 3)

func _do(main, i: int, hit: Array) -> void:
	var from: Vector3 = _mouth(i)
	var at: Array = []
	match i:
		0:
			for e in hit:
				e.daze(DAZE_MINI if e.rank == 2 else DAZE)
				if at.size() < 24:
					at.append(e.global_position + Vector3(0, e.center_y * 2.0, 0))
		1:
			for e in hit:
				var p: Vector3 = e.global_position + Vector3(e.velocity.x, 0, e.velocity.z) * FIRE_AFTER * 0.6
				at.append(p)
			_later(main, at.duplicate())
		2:
			for e in hit:
				at.append(e.global_position + Vector3(0, e.center_y, 0))
				e.take_damage(e.max_hp * BURN[_weight(e)], true)
		3:
			for p in hit:
				p.hp = minf(p.max_hp, p.hp + p.max_hp * HEAL)
				at.append(p.global_position)
	_show(main, i, from, at)
	Net.event_all("mark", [i, at])

func _later(main, at: Array) -> void:
	var tw := create_tween()
	tw.tween_interval(FIRE_AFTER)
	tw.tween_callback(func():
		for p: Vector3 in at:
			for e in get_tree().get_nodes_in_group("enemies"):
				if not e.dead and Vector2(e.global_position.x - p.x, e.global_position.z - p.z).length() < FIRE_R and absf(e.global_position.y - p.y) < 4.0:
					e.take_damage(e.max_hp * FIRE[_weight(e)]))

func _mouth(i: int) -> Vector3:
	return list[i]["pos"] + Vector3(0, TOP[i] * SIZE + 0.3, 0) - Ledge.normal(i) * 1.2

# ---------------- Every screen ----------------
func on_net(i: int, what: Array) -> void:
	var main = _main()
	if main == null:
		return
	if i < 0:
		for k in mini(4, what.size()):
			list[k]["full"] = float(what[k])
	elif i < 4:
		list[i]["full"] = 0.0
		_show(main, i, _mouth(i), what)

func _show(main, i: int, from: Vector3, at: Array) -> void:
	list[i]["shake"] = 1.0
	Fx.shockwave(main, list[i]["pos"] + Vector3(0, 0.3, 0), 6.0, COL[i])
	match i:
		0:
			Sfx.play("chime", 2.0, 0.5, from)
			for p: Vector3 in at:
				Fx.burst(main, p, COL[0], 8, 2.5, 0.1)
		1:
			Sfx.play("cast", 0.0, 0.7, from)
			for p: Vector3 in at:
				Fx.warn(main, Vector3(p.x, p.y + 0.05, p.z), FIRE_R, COL[1], FIRE_AFTER)
				Fx.lob(main, from, p, COL[1], FIRE_AFTER)
			var tw := create_tween()
			tw.tween_interval(FIRE_AFTER)
			tw.tween_callback(func():
				for p: Vector3 in at:
					Fx.shockwave(main, p + Vector3(0, 0.1, 0), FIRE_R, COL[1])
					Fx.burst(main, p + Vector3(0, 0.6, 0), COL[1], 22, 7.0, 0.14)
				if not at.is_empty():
					Sfx.play("blast", -4.0, 0.9, at[0]))
		2:
			Sfx.play("beam", 0.0, 1.2, from)
			for p: Vector3 in at:
				Fx.beam(main, from, p, COL[2])
				Fx.burst(main, p, COL[2], 20, 6.0, 0.12)
		3:
			Sfx.play("ready", 0.0, 0.8)
			for p: Vector3 in at:
				Fx.burst(main, p + Vector3(0, 0.5, 0), COL[3], 22, 4.0, 0.12)

func _process(delta: float) -> void:
	var main = _main()
	if main == null:
		return
	for i in 4:
		var s: Dictionary = list[i]
		var full: float = s["full"]
		var glow := 1.5 if full >= 1.0 else 0.10 + 0.35 * full
		glow = lerpf(glow, 3.0, s["shake"])
		if absf(glow - s["glow"]) > 0.01:
			s["glow"] = move_toward(s["glow"], glow, delta * 4.0) if s["glow"] >= 0.0 else glow
			s["mat"].set_shader_parameter("glow", s["glow"])
			s["lamp"].light_energy = s["glow"] * 1.5
		if s["shake"] > 0.0:
			s["shake"] = maxf(0.0, s["shake"] - delta * 0.4)
			var k: float = s["shake"]
			if s["swing"] != null:
				s["swing"].rotation.x = sin((1.0 - k) * 26.0) * 0.38 * k
			else:
				var by := sin((1.0 - k) * 40.0) * 0.05 * k
				s["node"].scale = Vector3(SIZE * (1.0 - by), SIZE * (1.0 + by * 1.5), SIZE * (1.0 - by))
		var near: bool = _by(main.player, s) or main.player.global_position.distance_to(s["pos"]) < 9.0
		if near and s["tag"] == null:
			s["tag"] = main.proto._tag(self, 0.0, COL[i], ["", "", "", "plus"][i])
			s["tag"].position = s["pos"] + Vector3(0, 2.3, 0) - Ledge.normal(i) * 2.2
		if s["tag"] != null:
			s["tag"].visible = near and main.round_active and not main._banner_on
			s["tag"].text = "%s\n%s" % [NAMES[i], WHAT[i] if full >= 1.0 else "%d s" % ceili((1.0 - full) * CHARGE)]
			s["tag"].k = full if full < 1.0 else -1.0
