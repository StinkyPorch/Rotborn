extends Node
## Boss entrance (2026-12-23), the same alone and in co-op: the game stops for everyone, black
## bars, the camera goes to the boss (or from one mini boss to the next, if several come together),
## its name and a line, then everyone goes on at the same moment. (main.entrance)
##
## The host runs it: "rounds" events "intro" (what to show), "intro_votes" and "intro_end". Joined
## screens stop when told and go on when told, or by themselves LIMIT s after it should have ended.
## The network keeps running while the tree is paused (net.gd, multiplayer). Its clock is not
## slowed by a hitstop. One entrance per round. Pressing jump skips it once everyone has.

const BOSS_SECS := 3.5
const MINI_SECS := 2.0
const MINI_MORE := 1.0       # each mini boss after the first
const SAFE := 1.0            # afterwards nobody can be hurt for this long (player.gd entrance_safe)
const LIMIT := 2.5
const FLY := 0.55            # camera there, and back
const BARS := 66.0
const LINES := {
	"boss": "Mother of the rot. Let her run into a rock",
	"boss2": "Light from every side. Look for the gaps",
	"boss3": "He hides in his lanterns. Break them",
	"king": "No two of his blows are the same. End this",
	"alpha": "Dash as it bites. When it howls, run for the open side",
	"brute": "Slow and heavy. Stay out of its slam",
	"matron": "She spits in fans. Get close",
	"thorn": "Rings of thorns. Jump, or stay clear",
	"bile": "Its bile stays on the ground. Keep moving",
	"maw": "The ground cracks towards you. Step aside",
	"prophet": "He raises the small ones. Take him first",
	"moth": "It bombs from above. Don't stand still",
}

var main: Node
var active := false
var skips := {}          # host: peer id -> true
var _round := -1         # the round that had its entrance
var _t := 0.0             # seconds since it began here
var _secs := 0.0
var _args: Array = []    # what the joined screens were told
var _shots: Array = []   # [net id, name, line, camera, look at, yaw, position]
var _cam: Camera3D
var _was_cam: Camera3D
var _from: Transform3D
var _cut_in := false     # something in between, or far: cut instead of flying there
var _cut_out := false
var _shown := {}         # net id -> the enemy, once this screen has it
var _hud_was := true
var _layer: CanvasLayer
var _strips: Array = []
var _title: Label
var _sub: Label
var _skip: Label
var _black: ColorRect
var _voted := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = -1000   # first, so nothing else runs a frame if a menu lets the tree go
	process_physics_priority = -1000

func _exit_tree() -> void:   # the run ends in the middle of one (the host left, a restart)
	if active:
		active = false
		get_tree().paused = false
	Player.entrance_safe = 0.0

# ---------------- Host ----------------
## Bosses or mini bosses that just came (all together): one entrance
func begin(list: Array, small: bool) -> void:
	if Net.is_client() or active or _round == main.round_num or main.game_over or not main.proto.on("intro"):
		return
	var shots: Array = []
	var hero = main._lead_hero()
	for e in list:
		if e == null or not is_instance_valid(e) or e.dead:
			continue
		if e.burrowed:   # (it comes up for this)
			e.set_burrowed(false)
			e._surface_t = 2.5
		var at: Vector3 = e.global_position
		var look: Vector3 = at + Vector3(0, clampf(e.center_y * 1.25, 1.0, {"king": 5.2, "boss": 3.7}.get(e.kind, 3.2)), 0)
		var far := clampf(3.4 + e.hit_r * 2.4 + e.center_y * 1.2, 6.0, {"king": 13.5, "boss": 11.5}.get(e.kind, 10.5))
		var want: Vector3 = (hero.global_position - at) * Vector3(1, 0, 1)
		want = want.normalized() if want.length() > 0.1 else Vector3.BACK
		var dir := _open_side(at, want, far, e)
		var eye := _clear_view(look, look + dir * far + Vector3(0, -2.6 if e.kind == "king" else far * 0.12, 0), e)   # (up at the King)
		var yaw := atan2(dir.x, dir.z)
		var id: String = e.kind if e.is_boss() else e.variant
		var called: String = e.title if e.rank == 2 and e.title != "" else str(main.boss_title)
		shots.append([e.net_id, called, LINES.get(id, ""), Transform3D(Basis.IDENTITY, eye).looking_at(look, Vector3.UP), look, yaw, at])
	if shots.is_empty():
		return
	_round = main.round_num
	skips.clear()
	_args = [MINI_SECS + MINI_MORE * (shots.size() - 1) if small else BOSS_SECS, shots, 0.0]
	main.rounds._tell("intro", _args)
	_start(_args)

## Host: someone came in while it runs: theirs shows what is left of it
func catch_up(id: int) -> void:
	if active and _left() > 0.4:
		Net.event_to(id, "rounds", ["intro", [_args[0], _args[1], _now()]])

## A player pressed skip (host; 1 is the host)
func vote(id: int) -> void:
	if active and not Net.is_client():
		skips[id] = true
		_count_votes()

func _players() -> Array:
	return [1] + (Net.ready_peers.keys() if Net.is_host() else [])

func _count_votes() -> void:
	var all := _players()
	var n := all.filter(func(id): return skips.has(id)).size()
	if n >= all.size():
		_end_all()
		return
	_show_votes(n, all.size())
	main.rounds._tell("intro_votes", [n, all.size()])

func _end_all() -> void:
	main.rounds._tell("intro_end", [])
	_finish()

# ---------------- Joined ----------------
func on_net(what: String, a: Array) -> void:
	match what:
		"intro":
			_start(a)
		"intro_votes":
			_show_votes(a[0], a[1])
		"intro_end":
			_finish()

# ---------------- Every screen ----------------
func _now() -> float:
	return _t

func _left() -> float:
	return _secs - _now()

func _start(a: Array) -> void:
	if active or main.game_over or main.player == null or not main.is_inside_tree():
		return
	_secs = a[0]
	_shots = a[1]
	_t = a[2]
	_shown.clear()
	_voted = false
	Sfx.duck(true)
	_was_cam = get_viewport().get_camera_3d()
	if _was_cam == null:
		_was_cam = main.player.cam
	_from = _was_cam.global_transform
	_cut_in = float(a[2]) > 0.0 or _blocked(_from.origin, _shots[0][3].origin)
	_cut_out = _blocked(_from.origin, _shots[-1][3].origin)
	_cam = Camera3D.new()
	_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_cam.fov = 58.0
	add_child(_cam)
	_cam.global_transform = _from
	_cam.make_current()
	_hud_was = main.hud.visible
	main.hud.visible = false
	main.menus.visible = false
	_build()
	active = true
	get_tree().paused = true
	for c in main.get_children():   # (dust it came with would hang at its feet as one white lump)
		if c is CPUParticles3D and c.emitting:
			c.process_mode = Node.PROCESS_MODE_ALWAYS
			_puffs.append(c)
	_hide_labels()
	_draw_it()

func _blocked(a: Vector3, b: Vector3) -> bool:
	if a.distance_to(b) > 32.0:
		return true
	return not main.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 1)).is_empty()

func _physics_process(_delta: float) -> void:
	if active:
		get_tree().paused = true

func _process(delta: float) -> void:
	if not active:
		if Player.entrance_safe > 0.0 and not get_tree().paused:
			Player.entrance_safe -= delta
		return
	_t += delta / maxf(Engine.time_scale, 0.01)
	if main.game_over:
		_finish()
		return
	get_tree().paused = true
	if not Net.is_client():
		if _left() <= 0.0:
			_end_all()
			return
		if not skips.is_empty() and Engine.get_process_frames() % 10 == 0:
			_count_votes()   # (someone who hadn't pressed may have left)
			if not active:
				return
	elif _now() > _secs + LIMIT:
		_finish()
		return
	if not _voted and _now() > 0.4 and Input.is_action_just_pressed("jump"):
		press_skip()
		if not active:
			return
	if Engine.get_process_frames() % 10 == 0:
		_hide_labels(true)
	_draw_it()

func press_skip() -> void:
	_voted = true
	if Net.is_client():
		Net.request("skip_intro")
	else:
		vote(1)

## Floating texts (names, damage numbers) would hang in the air over the title: away while it runs
var _labels: Array = []
var _puffs: Array = []
func _hide_labels(new_only := false) -> void:   # new_only: those made since (damage numbers are main's own children)
	for l in main.get_children() if new_only else main.find_children("*", "Label3D", true, false):
		if l is Label3D and l.visible:
			l.visible = false
			_labels.append(l)

func _finish() -> void:
	if not active:
		return
	active = false
	Sfx.duck(false)
	Player.entrance_safe = SAFE
	main.player.hush = 2   # (the skip press is a jump too)
	for id in _shown:
		var e = _shown[id]
		if is_instance_valid(e) and e.visual != null:
			e.visual.process_mode = Node.PROCESS_MODE_INHERIT
			if e._own():
				e._hero_skin.entered()
	if is_instance_valid(_was_cam):
		_was_cam.make_current()
	_cam.queue_free()
	_layer.queue_free()
	for l in _labels:
		if is_instance_valid(l):
			l.visible = true
	_labels.clear()
	for c in _puffs:
		if is_instance_valid(c):
			c.process_mode = Node.PROCESS_MODE_INHERIT
	_puffs.clear()
	main.hud.visible = _hud_was
	main.menus.visible = true
	# a solo menu or a solo card pick still wants the game stopped
	get_tree().paused = main.can_pause() and (main.menu.visible or main.menus.is_open())

# ---------------- The picture ----------------
func _draw_it() -> void:
	var t := clampf(_now(), 0.0, _secs)
	var n := _shots.size()
	var each := (_secs - FLY) / n   # (the last FLY seconds go back)
	var i := clampi(int(t / each), 0, n - 1)
	var s: Array = _shots[i]
	var k := clampf((t - i * each) / each, 0.0, 1.0)
	var view: Transform3D = s[3]
	view.origin = view.origin.lerp(s[4], 0.1 * k)   # a slow push in
	var dark := 0.0
	if t < FLY and i == 0:
		if _cut_in:
			dark = 1.0 - absf(t / FLY * 2.0 - 1.0)
			if t < FLY * 0.5:
				view = _from
		else:
			view = _from.interpolate_with(view, _ease(t / FLY))
	elif t > _secs - FLY:
		var b := (t - (_secs - FLY)) / FLY
		if _cut_out:
			dark = 1.0 - absf(b * 2.0 - 1.0)
			if b > 0.5:
				view = _from
		else:
			view = view.interpolate_with(_from, _ease(b))
	elif i > 0:
		dark = clampf(1.0 - (t - i * each) / 0.18, 0.0, 1.0)
	_cam.global_transform = view
	_black.color.a = clampf(dark, 0.0, 1.0)
	var open := clampf(minf(t / 0.3, (_secs - t) / 0.3), 0.0, 1.0)
	var h := BARS * _ease(open)
	_strips[0].offset_bottom = h
	_strips[1].offset_top = -h
	_title.text = str(s[1]).to_upper()
	_sub.text = s[2]
	var words := clampf(minf((t - i * each - 0.25) / 0.25, (_secs - t - 0.1) / 0.25), 0.0, 1.0)
	_title.modulate.a = words
	_sub.modulate.a = words
	_skip.modulate.a = open * 0.8
	for sh in _shots:   # (a joined screen may get them a moment after the message)
		if _shown.has(sh[0]):
			continue
		var e = _enemy(sh[0])
		if e == null:
			continue
		_shown[sh[0]] = e
		if Net.is_client():
			e.global_position = sh[6]
			e.net_pos = sh[6]
			e.net_yaw = sh[5]
			if e.burrowed:
				e.set_burrowed(false)
		e.rotation.y = sh[5]
		e.reset_physics_interpolation()
		if e.visual != null:   # it breathes while everything else stands still
			e.visual.process_mode = Node.PROCESS_MODE_ALWAYS
			if e._own():
				e._hero_skin.enter(BOSS_SECS)
		if t < 1.0 and e._hero_skin != null and e._hero_skin.has_method("has_pose") and e._hero_skin.has_pose("hello"):   # and shows itself (boss_rig.gd)
			e._hero_skin.pose("hello", 2.0)

func _enemy(id: int):
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.net_id == id and e.is_inside_tree():
			return e
	return null

static func _ease(x: float) -> float:
	return smoothstep(0.0, 1.0, clampf(x, 0.0, 1.0))

func _show_votes(n: int, all: int) -> void:
	if active:
		_skip.text = _skip_text() + ("" if all <= 1 else "   %d of %d" % [n, all])

func _skip_text() -> String:
	return "%s: skip" % main.BINDS.label("jump")

func _build() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 12   # over the HUD and the menus
	add_child(_layer)
	var root := Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_black = _rect(root, Color(0, 0, 0, 0), Control.PRESET_FULL_RECT)
	_strips = [_rect(root, Color(0.01, 0.015, 0.01), Control.PRESET_TOP_WIDE), _rect(root, Color(0.01, 0.015, 0.01), Control.PRESET_BOTTOM_WIDE)]
	_title = _text(root, 46, Color(1.0, 0.9, 0.75), -160.0, -104.0, true)
	_sub = _text(root, 20, Color(0.95, 0.93, 0.88), -102.0, -74.0, false)
	_skip = _text(root, 14, Color(0.8, 0.8, 0.75), -38.0, -16.0, false)
	_skip.text = _skip_text()

func _rect(root: Control, col: Color, where: Control.LayoutPreset) -> ColorRect:
	var r := ColorRect.new()
	r.color = col
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(r)
	r.set_anchors_and_offsets_preset(where)
	return r

func _text(root: Control, size: int, col: Color, top: float, bottom: float, bold: bool) -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", main.hud.bold)
	l.add_theme_font_size_override("font_size", size if bold else size - 1)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	l.add_theme_constant_override("outline_size", 10 if bold else 6)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(l)
	l.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	l.offset_top = top
	l.offset_bottom = bottom
	return l

# ---------------- Where the camera stands (from prototypes.gd) ----------------
## Pull the camera in front of anything solid between it and the boss
func _clear_view(from: Vector3, to: Vector3, boss) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(from, to, 1, [boss.get_rid()])
	var hit: Dictionary = main.get_world_3d().direct_space_state.intersect_ray(q)
	return to if hit.is_empty() else from.lerp(hit["position"], 0.86)

## The side of the boss with the most open ground, as near to the hero's side as possible, so
## the camera doesn't end up behind a rock
func _open_side(at: Vector3, want: Vector3, far: float, boss) -> Vector3:
	var space: PhysicsDirectSpaceState3D = main.get_world_3d().direct_space_state
	var best := want
	var best_score := -INF
	for i in 12:
		var d := want.rotated(Vector3.UP, i * TAU / 12.0)
		var score := d.dot(want) * 2.0
		for off in [-2.2, 0.0, 2.2]:
			var side := d.cross(Vector3.UP) * float(off)
			var q := PhysicsRayQueryParameters3D.create(at + side + Vector3(0, 2.0, 0), at + d * (far + 1.0) + side * 0.6 + Vector3(0, 2.6, 0), 1, [boss.get_rid()])
			var hit: Dictionary = space.intersect_ray(q)
			score += 10.0 if hit.is_empty() else (hit["position"] as Vector3).distance_to(at) * 0.6
		if score > best_score:
			best_score = score
			best = d
	return best
