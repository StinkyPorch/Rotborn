extends Node3D
## Wake the giant (2026-12-31): stand in the skull at the end of the bone giant's back while a few enemies come for
## you. Its eyes burn brighter; then it roars once, and every ordinary enemy on the map runs from the heroes (enemy.gd
## scare). Elites half as long, bosses and mini bosses don't care. It hurts nobody. Then it rests for REST rounds.
## Asleep between rounds, while the rot or a rockfall is on and during a boss's entrance. The host runs it; joined
## screens are told how far it is (net_world.gd "lair"). Built by bone_giant.gd.

const COL := Color(0.49, 1.0, 0.69)
const R := 3.0
const SECS := 5.0
const MORE := 1.5            # one more enemy this often while somebody stands there
const SCARE := 5.0
const SCARE_ELITE := 2.5
const REST := 2
const OUT := [Vector3(7.0, 0.4, -2.5), Vector3(-7.5, -0.8, 2.6)]   # the neck and the mouth, from the chamber
const DIM := 0.35            # its eyes: asleep, waiting, about to roar, roaring
const IDLE := 0.8
const HOT := 2.6
const FLARE := 6.0
const TELL_EVERY := 0.2

enum { OFF, READY, ON }

var giant: Node3D
var at := Vector3.ZERO
var state := OFF
var t := 0.0
var ready_at := 1
var _more := 0.0
var _way := 0
var _tell_t := 0.0
var _sent: Array = []
var _flare := 0.0
var _glow := DIM
var _shown := -1.0
var _mat: Material
var _lamp: OmniLight3D
var _spot: Node3D            # (the minimap's mark, and the ring to stand in)
var _disc: MeshInstance3D

func build(g) -> void:
	giant = g
	at = g.chamber
	var eyes: MeshInstance3D = g.eyes
	if eyes == null:
		return
	var m: Material = eyes.material_override if eyes.material_override != null else eyes.get_active_material(0)
	if m is ShaderMaterial:
		_mat = m.duplicate()   # (its own: nothing else lights up with it)
	else:
		_mat = StandardMaterial3D.new()
		_mat.albedo_color = Color.BLACK
		_mat.emission_enabled = true
		_mat.emission = COL
	eyes.material_override = _mat
	_lamp = OmniLight3D.new()   # its light falls into the skull
	_lamp.light_color = COL
	_lamp.omni_range = 9.0
	_lamp.shadow_enabled = false
	_lamp.distance_fade_enabled = true
	_lamp.distance_fade_begin = 60.0
	_lamp.distance_fade_length = 15.0
	add_child(_lamp)
	_lamp.global_position = at + Vector3(0, 3.0, 0)

func _main():
	var m = get_tree().current_scene
	return m if m != null and m.get("proto") != null and m.get("round_ev") != null and m.get("player") != null else null

# ---------------- Host ----------------
func _inside(p) -> bool:
	var d: Vector3 = p.global_position - at
	return not p.is_dead and absf(d.y) < 2.5 and Vector2(d.x, d.z).length() < R

func _physics_process(delta: float) -> void:
	var main = _main()
	if main == null or giant == null or Net.is_client():
		return
	_tick(main, delta)
	_tell_t -= delta
	if _tell_t <= 0.0 and Net.is_host():
		_tell_t = TELL_EVERY
		var now := _view()
		if now != _sent:
			_sent = now
			Net.event_all("lair", now)

func _view() -> Array:
	return [state, snappedf(clampf(t / SECS, 0.0, 1.0), 0.02), 0]

## Host: what a new player has missed
func catch_up(id: int) -> void:
	Net.event_to(id, "lair", _view())

func _tick(main, delta: float) -> void:
	var quiet: bool = not main.round_active or main.game_over or main.round_ev.cur != "" or main.entrance.active
	if quiet or main.round_num < ready_at:
		state = OFF
		t = 0.0
		return
	if state == OFF:
		state = READY
		_more = 0.0
	var on: bool = main.players.any(func(p): return is_instance_valid(p) and _inside(p))
	if not on:
		state = READY
		t = maxf(0.0, t - delta)   # (it dozes off again)
		return
	if state != ON:
		state = ON
		Sfx.play("growl", 0.0, 0.8, at)
	t += delta
	_more -= delta
	if _more <= 0.0:
		_more = MORE
		_foe(main)
	if t >= SECS:
		_roar(main)

## One more comes in by the neck or the mouth. It pays nothing
func _foe(main) -> void:
	if get_tree().get_node_count_in_group("enemies") >= main.CROWD_CAP:
		return
	_way = 1 - _way
	var p: Vector3 = at + OUT[_way]
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3(0, 2.0, 0), p + Vector3(0, -4, 0), 1))
	p = hit["position"] if not hit.is_empty() else at + Vector3(OUT[_way].x, 0, OUT[_way].z).normalized() * (R - 0.4)
	var e = main._spawn_enemy("grunt" if randf() < 0.6 else "hound", 0, p + Vector3(0, 0.2, 0))
	if e != null:
		e.pays = false
		Fx.burst(main, p + Vector3(0, 0.6, 0), COL, 10, 4.0, 0.1)

func _roar(main) -> void:
	state = OFF
	t = 0.0
	ready_at = main.round_num + REST + 1
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.dead or e.rank == 2 or e.is_boss():
			continue
		e.scare(SCARE_ELITE if e.rank == 1 else SCARE)
	Sfx.play("boss_roar", 2.0, 0.6)   # (heard everywhere; the host's sounds and sparks reach every screen)
	Fx.shockwave(main, at + Vector3(0, 0.3, 0), 14.0, COL)
	for p in main.players:
		if is_instance_valid(p) and not p.is_dead:
			p.add_trauma(0.35 if p.global_position.distance_to(at) < 12.0 else 0.15)
			Fx.popup(main, p.global_position + Vector3(0, 2.4, 0), "Enemies flee", COL, 48, 0.8)
	_flare = 1.0
	main.scenery.watcher.startle(at)
	_sent = _view()
	Net.event_all("lair", [state, 0.0, 1])

# ---------------- Every screen ----------------
func on_net(a: Array) -> void:
	if a.size() < 3:
		return
	state = a[0]
	t = float(a[1]) * SECS
	if a[2] == 1:
		_flare = 1.0
		var main = _main()
		if main != null:
			main.scenery.watcher.startle(at)

func _process(delta: float) -> void:
	var main = _main()
	if main == null or giant == null:
		return
	if _spot == null:
		_spot = Node3D.new()
		_spot.visible = false
		_spot.set_meta("map_mark", COL)
		add_child(_spot)
		_spot.global_position = at
		_disc = main.proto._ring(_spot, R, COL)
	var up := state != OFF
	if up != _spot.is_in_group("proto_marks"):   # (minimap.gd)
		if up:
			_spot.add_to_group("proto_marks")
		else:
			_spot.remove_from_group("proto_marks")
	var k := clampf(t / SECS, 0.0, 1.0)
	_spot.visible = up and main.player.global_position.distance_to(at) < 16.0
	var s := maxf(0.01, k)
	_disc.scale = Vector3(s, 1, s)
	if up and main.player.global_position.distance_to(at) < 9.0 and giant.is_inside_tree():
		var rides = main.scenery.rides
		if rides != null:
			rides._hint(main, main.player, "lair", "Stand here to scare every enemy away")
	var want := DIM
	if up:
		want = lerpf(IDLE, HOT, k * k)
		if k > 0.0:
			want *= 1.0 + 0.12 * k * sin(Time.get_ticks_msec() * 0.012)
	_glow = move_toward(_glow, want, delta * 3.0)
	_flare = maxf(0.0, _flare - delta * 0.35)
	var g := lerpf(_glow, FLARE, _flare * _flare)
	if _mat != null and absf(g - _shown) > 0.01:
		_shown = g
		if _mat is ShaderMaterial:
			_mat.set_shader_parameter("glow", g)
		else:
			_mat.emission_energy_multiplier = g
		_lamp.light_energy = g * 0.9
