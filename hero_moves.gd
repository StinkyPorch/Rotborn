extends RefCounted
## Every hero's two movement moves (2026-12-22): Shift (B) and Ctrl or C (RB). They replaced the
## slide and the air dash everyone shared. Names, texts and cooldowns are in heroes.gd ROSTER
## ("shift", "ctrl"); what they do is here. player.gd owns one of these per hero.
##
## Who does what in co-op: the hero's own screen moves it (press, drive, vertical), like all
## walking. Damage, shoving and "can't be hurt" run on the host (_host_start, _host_land): a
## joined player's screen asks with Net.request("move"), checked in from_peer(). The looks
## (show, look) run on every screen: starts and landings are told ("move" event), the rest
## follows the pose name that travels with the hero's position (ANIMS).
##
## Nothing here goes through walls: dashes, leaps and the hook use move_and_slide, teleports
## sweep the hero's whole body along the way (_sweep) or need a clear line and room to stand.

## (2026-12-22, later: real cooldowns, 5-8 s for Shift and 9-12 s for Ctrl, and no stamina cost.
## They were ready again after 1-5 s and got spammed. Each one goes further and does more now.)
const SPEED_MAX := 1.5         # move speed upgrades make moves at most this much faster
const MASK := 1 | Ledge.RIM_LAYER

## Pose names while a move runs (hero_model.gd plays them, snapshots carry them)
const ANIMS := ["roll", "step", "charge", "mist", "hook", "leap", "vault", "float"]

## Straight bursts: [seconds, metres per second at the start, at the end, pose]
const DASH := {
	"delver": [0.5, 16.0, 11.0, "roll"],
	"huntress": [0.22, 34.0, 28.0, "step"],
	"sellsword": [0.7, 18.0, 16.0, "charge"],
	"witch": [0.8, 15.0, 12.0, "mist"],
	"bulwark": [0.9, 13.5, 12.0, "charge"],
	"reaper": [0.22, 26.0, 20.0, "step"],   # (Shadow step with nobody to step behind)
}
## Leaps: [metres per second up, forward, pose]
const LEAP := {
	"huntress": [11.5, 15.0, "leap"],
	"sellsword": [10.5, 14.5, "leap"],
	"bulwark": [8.5, 9.0, "leap"],
	"reaper": [10.5, 14.5, "vault"],
}
const KICK_UP := 13.0          # Wall kick off a wall: higher...
const KICK_OUT := 17.0         # ...and away from it
const KICK_REACH := 1.5        # how near the wall has to be (m)
const BLINK := 10.0            # Star blink (m)
const STEP_RANGE := 15.0       # Shadow step: enemies this near
const HOOK_RANGE := 26.0
const HOOK_SPEED := 30.0
const HOOK_UP := 7.0           # it finds the top of what it hits, up to this far above you
const GLIDE_TIME := 3.5
const FLOAT_TIME := 3.5
# On the host: damage is times the hero's own
const SAFE := [{"sellsword": 0.35, "delver": 0.4, "huntress": 0.25, "witch": 0.8, "emily": 0.4, "reaper": 0.6}, {"delver": 0.6}]   # Shift, Ctrl: seconds you can't be hurt
const RUSH_GUARD := 0.5        # Shield rush: damage taken while it runs
const RAM_REACH := 2.1
const RAM_DMG := {"sellsword": 1.0, "bulwark": 0.7}
const LAND := {"sellsword": [4.5, 2.0, 2.0], "bulwark": [5.5, 1.2, 3.0]}   # [radius, damage, shove in m]
const VAULT := [4.0, 1.5]      # Scythe vault, at the take-off: [radius, damage]
const STRIKE := [2.8, 1.5]     # Shadow step, where it comes out: [radius, damage]
const BLINK_CHILL := [4.0, 2.0]   # Star blink, where it leaves: [radius, seconds slowed]
const KNIVES := 10             # Wall kick: a ring of knives at the take-off
const SPORES := [4.0, 0.6, 0.5]   # Spore glide rains on what's under it: [radius, every s, damage]
const FLOAT_RATE := 0.7        # Star float: seconds between bolts x this

var p                          # the hero (Player)
var cd := [0.0, 0.0]
var act := ""                  # what's running: dash, leap, hook, glide, float
var linger := 0.0              # a teleport counts as moving for a moment, so its pose is seen
var _slot := 0
var _t := 0.0
var _len := 0.0
var _dir := Vector3.FORWARD
var _v0 := 0.0
var _v1 := 0.0
var _up := 0.0                 # push off the ground, given on the next tick
var _pose := ""
var denied := [0.0, 0.0]       # >0 just after a key was pressed too early (the HUD slot shakes)
var _target := Vector3.ZERO
var _stuck := 0
var _was := Vector3.ZERO
# host side
var guard_t := 0.0             # Shield rush: half damage (player.gd hurt)
var _h_cd := [0.0, 0.0]
var _h_ram := 0.0
var _h_hit := {}
var _h_glide := 0.0
var _h_spore := 0.0
var _h_land := 0.0             # a slam may still come within this time

func _init(hero) -> void:
	p = hero

func busy() -> bool:
	return act != "" or linger > 0.0

func pose() -> String:
	return _pose if busy() else ""

func _def(slot: int) -> Dictionary:
	return p.hero.get("shift" if slot == 0 else "ctrl", {})

func _full_cd(slot: int) -> float:
	return float(_def(slot).get("cd", 1.0)) * p.slide_cd_mult

## In the air on a glide or float (told by the pose for a joined player's hero)
func hovering() -> bool:
	return p.net_anim == "float" if p.net_puppet else act == "glide" or act == "float"

## The Shift and Ctrl slots on the HUD
func info(slot: int) -> Dictionary:
	return {"name": _def(slot).get("name", ""), "secs": cd[slot], "full": _full_cd(slot),
		"active": act != "" and _slot == slot, "denied": denied[slot] > 0.0}

## Every physics tick, on every screen
func tick(delta: float) -> void:
	for i in 2:
		cd[i] = maxf(0.0, cd[i] - delta * Player.omen_moves)
		_h_cd[i] = maxf(0.0, _h_cd[i] - delta * Player.omen_moves)
		denied[i] = maxf(0.0, denied[i] - delta)
	linger = maxf(0.0, linger - delta)
	guard_t = maxf(0.0, guard_t - delta)
	_h_land = maxf(0.0, _h_land - delta)
	if p.is_dead:
		stop()
		kept = -1
		_h_ram = 0.0
		_h_glide = 0.0
	elif p.sim_combat:
		if _h_ram > 0.0:
			_h_ram -= delta
			_ram(delta)
		if _h_glide > 0.0:
			_h_glide -= delta
			_rain(delta)

func stop() -> void:
	act = ""
	_up = 0.0

## Pressed a moment too early (still on its cooldown, or in the middle of the other move): it goes off as soon as it can
var kept := -1
var _kept_t := 0.0
func _keep(slot: int, secs: float) -> void:
	kept = slot
	_kept_t = secs

func press_kept(dir: Vector3, delta: float) -> void:
	if kept < 0:
		return
	_kept_t -= delta
	if _kept_t <= 0.0:
		kept = -1
	elif cd[kept] <= 0.0 and act == "" and not p.sliding:
		var slot := kept
		kept = -1
		press(slot, dir)

# ======================= The hero's own screen =======================
## Shift (0) or Ctrl (1) pressed. dir: where you're heading (the camera's way if standing still)
func press(slot: int, dir: Vector3) -> void:
	if act == "glide" or act == "float":   # press again: let go
		var same := _slot == slot
		stop()
		if same:
			return
	if p.hero.is_empty():
		return
	if cd[slot] > 0.0:
		if cd[slot] > 0.3 and p._fall_top - p.global_position.y < p.FALL_SAFE:   # (falling far: that press is a landing roll)
			denied[slot] = 0.2
		elif cd[slot] <= p.PRESS_EARLY and p._fall_top - p.global_position.y < p.FALL_SAFE:
			_keep(slot, cd[slot] + 0.1)
		return
	if act != "" or p.sliding:
		_keep(slot, p.PRESS_EARLY)
		return
	cd[slot] = _full_cd(slot)
	_slot = slot
	_t = 0.0
	_stuck = 0
	_dir = Vector3(dir.x, 0.0, dir.z).normalized()
	p._fall_top = p.global_position.y   # a move breaks the fall: the drop counts from here
	var from: Vector3 = p.global_position
	var id: String = p.hero_id
	if slot == 0:
		match id:
			"emily":
				_teleport(_sweep(_dir, BLINK))
			"reaper":
				var spot := _behind()
				if spot != Vector3.INF:
					_teleport(spot)
				else:
					_dash(id)
			_:
				_dash(id)
	else:
		match id:
			"delver":
				_hook()
			"witch":
				_begin("glide", GLIDE_TIME, "float")
				_up = 9.0
				_v0 = 1.4
			"emily":
				_begin("float", FLOAT_TIME, "float")
				_up = 11.0
				_v0 = 1.0
			_:
				_leap(id)
	var to: Vector3 = _target if act == "hook" else p.global_position
	show(slot, 0, from, to)
	if p.sim_combat:
		Net.event_all("move", [p.net_peer, slot, 0, from, to], false)
		_host_start(slot, from, to)
	else:
		Net.request("move", [slot, 0, from, to])

func _begin(what: String, secs: float, pose_name: String) -> void:
	act = what
	_len = secs
	_pose = pose_name

func _quick() -> float:
	return clampf(p.speed / float(p.hero["speed"]), 1.0, SPEED_MAX) * Player.omen_speed

func _dash(id: String) -> void:
	var d: Array = DASH[id]
	_begin("dash", d[0], d[3])
	_v0 = d[1] * _quick()
	_v1 = d[2] * _quick()

func _leap(id: String) -> void:
	var d: Array = LEAP[id]
	_begin("leap", 2.5, d[2])
	_up = d[0]
	_v0 = d[1] * _quick()
	if id == "huntress":   # a wall close by: kick off it, higher and away
		var n := _wall_near()
		if n != Vector3.ZERO:
			_dir = (n + _dir * 0.35).normalized() if _dir.dot(n) > -0.5 else n
			_up = KICK_UP
			_v0 = KICK_OUT * _quick()

func _teleport(to: Vector3) -> void:
	p.cam_glide(to - p.global_position)
	p.global_position = to
	p.velocity = Vector3(_dir.x, 0.0, _dir.z) * p.speed
	p._fall_top = to.y
	p.reset_physics_interpolation()   # (a jump, not a move)
	_pose = "step"
	linger = 0.25

## Sideways speed while a move runs (after the normal walking has set it)
func drive(walk: Vector3, delta: float) -> void:
	if act == "":
		return
	_t += delta
	match act:
		"dash":
			var k := clampf(_t / _len, 0.0, 1.0)
			var v := lerpf(_v0, _v1, k)
			if _t >= _len:   # back to run speed when it ends
				v = p.speed * Player.omen_speed
				act = ""
			p.velocity.x = _dir.x * v
			p.velocity.z = _dir.z * v
		"leap":
			if walk.length() > 0.5:   # a little steering
				_dir = _dir.slerp(walk.normalized(), minf(1.0, 1.8 * delta)) if _dir.dot(walk.normalized()) > -0.9 else _dir
				_dir = Vector3(_dir.x, 0.0, _dir.z).normalized()
			p.velocity.x = _dir.x * _v0
			p.velocity.z = _dir.z * _v0
			if _t >= _len:
				act = ""
		"glide", "float":
			p.velocity.x = move_toward(p.velocity.x, walk.x * _v0, 45.0 * delta)
			p.velocity.z = move_toward(p.velocity.z, walk.z * _v0, 45.0 * delta)
			if _t >= _len:
				act = ""
				p._fall_top = p.global_position.y
		"hook":
			var to: Vector3 = _target - p.global_position
			_stuck = _stuck + 1 if _t > 0.1 and p.global_position.distance_to(_was) < 0.06 else 0
			_was = p.global_position
			if to.length() < 1.3 or _t > 1.2 or _stuck > 5:   # there (or caught on something): a small hop off the rope
				act = ""
				p._fall_top = p.global_position.y
				var flat := Vector3(to.x, 0.0, to.z)
				flat = flat.normalized() if flat.length() > 0.2 else _dir
				p.velocity = flat * 8.0
				_up = 5.0
			else:
				p.velocity = to.normalized() * HOOK_SPEED

## Up and down while a move runs. True: gravity is taken care of.
func vertical(delta: float) -> bool:
	if _up > 0.0 and act != "hook":
		return true   # (launch() pushes off in a moment)
	match act:
		"hook":
			return true
		"dash":   # hangs in the air
			p.velocity.y = maxf(p.velocity.y - p.gravity * 0.15 * delta, 0.0)
			return true
		"glide":   # drifts down under the cap
			p.velocity.y = maxf(p.velocity.y - p.gravity * 0.8 * delta, -0.8)
			p._fall_top = p.global_position.y
			return true
		"float":
			p.velocity.y = move_toward(p.velocity.y, 0.35 * sin(_t * 4.0), 26.0 * delta)
			p._fall_top = p.global_position.y
			return true
	return false

## After gravity: pushes off, or lands a leap
func launch() -> void:
	if _up > 0.0:
		p.velocity.y = _up
		_up = 0.0
		return
	if not p.is_on_floor():
		return
	if act == "leap" and _t > 0.12:
		act = ""
		if LAND.has(p.hero_id):
			show(1, 1, p.global_position, p.global_position)
			if p.sim_combat:
				Net.event_all("move", [p.net_peer, 1, 1, p.global_position, p.global_position], false)
				_host_land()
			else:
				Net.request("move", [1, 1, p.global_position, p.global_position])
	elif (act == "glide" or act == "float") and _t > 0.3:
		act = ""

## Which way the body should face while a move runs (zero: no opinion)
func facing() -> Vector3:
	if act == "dash" or act == "leap" or act == "hook":
		return _dir
	return Vector3.ZERO

# ---- Room to move ----
static var _cap: CapsuleShape3D
func _query(at: Vector3) -> PhysicsShapeQueryParameters3D:
	if _cap == null:
		_cap = CapsuleShape3D.new()
		_cap.radius = 0.45
		_cap.height = 1.8
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _cap
	q.transform = Transform3D(Basis(), at + Vector3(0, 0.95, 0))
	q.collision_mask = MASK
	q.exclude = [p.get_rid()]
	return q

func _ray(a: Vector3, b: Vector3) -> Dictionary:
	return p.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, MASK, [p.get_rid()]))

## How far (0..1) the hero's body can go along motion from here
func _cast(at: Vector3, motion: Vector3) -> float:
	var q := _query(at)
	q.motion = motion
	return p.get_world_3d().direct_space_state.cast_motion(q)[0]

func _fits(at: Vector3) -> bool:
	return p.get_world_3d().direct_space_state.intersect_shape(_query(at), 1).is_empty()

## Where a blink of dist metres ends: the whole body is swept along a metre at a time, stepping
## up and down with the ground, and stops at anything solid.
func _sweep(d: Vector3, dist: float) -> Vector3:
	var at: Vector3 = p.global_position
	var ground: bool = p.is_on_floor()
	var left := dist
	while left > 0.01:
		var step := minf(1.0, left)
		left -= step
		var up := 0.5 * _cast(at, Vector3(0, 0.5, 0))
		var from := at + Vector3(0, up, 0)
		var k := _cast(from, d * step)
		var next := from + d * maxf(0.0, step * k - 0.03)
		var down := 1.0 if ground else up
		next.y -= maxf(0.0, down * _cast(next, Vector3(0, -down, 0)) - 0.02)
		at = next
		if k < 0.95:
			break
	return at if _fits(at) else p.global_position

## Shadow step: a clear spot behind the nearest enemy you can see, INF if there's none
func _behind() -> Vector3:
	for e in p._visible_nearest(STEP_RANGE, 4):
		var to: Vector3 = e.global_position - p.global_position
		to.y = 0.0
		var d := to.normalized() if to.length() > 0.1 else _dir
		for a in [0.0, 0.7, -0.7, 1.4, -1.4]:
			var at: Vector3 = e.global_position + d.rotated(Vector3.UP, a) * (e.hit_r + 1.3)
			var floor_hit := _ray(at + Vector3(0, 1.0, 0), at - Vector3(0, 2.5, 0))
			if floor_hit.is_empty():
				continue
			at.y = floor_hit["position"].y + 0.05
			if _fits(at) and _ray(p.global_position + Vector3(0, 1.2, 0), at + Vector3(0, 1.2, 0)).is_empty():
				_dir = (e.global_position - at) * Vector3(1, 0, 1)
				_dir = _dir.normalized()
				return at
	return Vector3.INF

## The way out of a wall within reach (its flat normal), zero if there's none
func _wall_near() -> Vector3:
	var best := KICK_REACH
	var out := Vector3.ZERO
	for i in 12:
		var d := Vector3(cos(i * TAU / 12.0), 0.0, sin(i * TAU / 12.0))
		var from: Vector3 = p.global_position + Vector3(0, 0.8, 0)
		var hit := _ray(from, from + d * KICK_REACH)
		if hit.is_empty() or absf(hit["normal"].y) > 0.4:
			continue
		var r := from.distance_to(hit["position"])
		if r < best:
			best = r
			out = Vector3(hit["normal"].x, 0.0, hit["normal"].z).normalized()
	return out

## Grapple hook: flies where you look (a little above the middle of the view, so the usual
## camera angle reaches out ahead). It takes the top of a rock or wall if that's near enough,
## and the ground ahead when it hits nothing.
func _hook() -> void:
	_begin("hook", 1.2, "hook")
	_was = p.global_position
	var from: Vector3 = p.global_position + Vector3(0, 1.4, 0)
	var d := _dir
	if p.is_local:
		d = Basis(Vector3.UP, p.yaw) * Vector3(0, 0, -1)
		var up := clampf(p.pitch + 0.35, -0.6, 0.45)
		d = (d * cos(up) + Vector3.UP * sin(up)).normalized()
	var end := from + d * HOOK_RANGE
	var hit := _ray(from, end)
	if hit.is_empty():
		var g := _ray(end, end - Vector3(0, 9.0, 0))
		_target = g["position"] + Vector3(0, 0.3, 0) if not g.is_empty() and _ray(from, g["position"] + Vector3(0, 0.4, 0)).is_empty() else end
	else:
		_target = hit["position"] + hit["normal"] * 0.6
		if hit["normal"].y < 0.5:   # a side: is there a top to stand on?
			var over: Vector3 = hit["position"] - Vector3(hit["normal"].x, 0, hit["normal"].z).normalized() * 0.9
			var high: float = p.global_position.y + HOOK_UP
			var top := _ray(Vector3(over.x, high, over.z), Vector3(over.x, hit["position"].y - 0.2, over.z))
			if not top.is_empty() and top["normal"].y > 0.6 and _fits(top["position"] + Vector3(0, 0.1, 0)):
				_target = top["position"] + Vector3(0, 0.4, 0)
	_target.y = minf(_target.y, Scenery.CEILING_Y - 4.0)
	_dir = ((_target - p.global_position) * Vector3(1, 0, 1)).normalized()

# ======================= The host: damage, shoves, safety =======================
## A joined player used a move (net_world.gd on_request)
func from_peer(args: Array) -> void:
	if args.size() != 4 or not (args[0] is int and args[1] is int and args[2] is Vector3 and args[3] is Vector3) or p.is_dead:
		return
	var slot: int = args[0]
	var phase: int = args[1]
	if slot < 0 or slot > 1 or phase < 0 or phase > 1:
		return
	for i in [2, 3]:   # (looks only, but nothing silly)
		if not args[i].is_finite() or args[i].distance_to(p.net_pos) > HOOK_RANGE + 12.0:
			args[i] = p.net_pos
	if slot == 0 and p.hero_id == "reaper" and args[3].distance_to(p.net_pos) > STEP_RANGE + 6.0:
		args[3] = p.net_pos   # (it cuts where it comes out)
	if phase == 0:
		if _h_cd[slot] > 0.35:   # (a little slack: messages don't arrive evenly)
			return
		_h_cd[slot] = _full_cd(slot)
		_host_start(slot, args[2], args[3])
	else:
		if _h_land <= 0.0:
			return
		_host_land()
	show(slot, phase, args[2], args[3])
	Net.event_others(p.net_peer, "move", [p.net_peer, slot, phase, args[2], args[3]], false)

func _host_start(slot: int, from: Vector3, to: Vector3) -> void:
	var id: String = p.hero_id
	if SAFE[slot].has(id):
		p.invuln = maxf(p.invuln, SAFE[slot][id])
		p._covered = -99   # (this is a dodge, not the moment after a hit: player.gd no_cover)
	if slot == 0:
		if id == "emily":
			for e in _around(from, BLINK_CHILL[0]):
				e.chill(BLINK_CHILL[1])
		elif id == "reaper" and from.distance_to(to) > 0.5:
			for e in _around(to, STRIKE[0]):
				p._hit(e, p.damage * STRIKE[1])
		if RAM_DMG.has(id):
			_h_ram = DASH[id][0] + 0.05
			_h_hit = {}
			if id == "bulwark":
				guard_t = _h_ram
	elif LAND.has(id):
		_h_land = 3.0
	elif id == "huntress":
		_knives()
	elif id == "witch":
		_h_glide = GLIDE_TIME
		_h_spore = 0.3
	elif id == "reaper":
		for e in p._enemies_in(VAULT[0] * p._area()):
			p._hit(e, p.damage * VAULT[1])

func _around(at: Vector3, r: float) -> Array:
	return p.get_tree().get_nodes_in_group("enemies").filter(
		func(e): return not e.dead and not e.burrowed and e.global_position.distance_to(at) < r + e.hit_r)

## Wall kick: a ring of knives as she goes
func _knives() -> void:
	for i in KNIVES:
		var a := i * TAU / KNIVES
		var pr := Projectile.new()
		pr.shooter = p
		pr.damage = p.damage * p.dmg_mult
		pr.crit_chance = p.crit_chance
		pr.crit_mult = p.crit_mult
		pr.look = "knife"
		pr.pierce = 2 + p.pierce_bonus
		pr.life = 0.5
		pr.dir = Vector3(cos(a), 0.0, sin(a))
		p.get_parent().add_child(pr)
		pr.global_position = p.global_position + Vector3(0, 1.1, 0)

## Spore glide: spores drift down on whoever is under her
func _rain(delta: float) -> void:
	if not hovering():
		return
	_h_spore -= delta
	if _h_spore > 0.0:
		return
	_h_spore = SPORES[1]
	var at: Vector3 = p.global_position
	for e in p.get_tree().get_nodes_in_group("enemies"):
		var d: Vector3 = e.global_position - at
		if not e.dead and not e.burrowed and d.y < 1.5 and d.y > -9.0 and Vector2(d.x, d.z).length() < SPORES[0] + e.hit_r:
			p._hit(e, p.damage * SPORES[2])
			if is_instance_valid(e) and not e.dead:
				e.chill(1.0)
	Fx.burst(p.get_parent(), at, p.hero["color"], 16, 4.0, 0.08)

## Charge and Shield rush: whoever is in front is hit once and carried along
func _ram(delta: float) -> void:
	var v := Vector3(p.velocity.x, 0.0, p.velocity.z).limit_length(20.0)
	if v.length() < 3.0:
		return
	var f := v.normalized()
	for e in p._enemies_in(RAM_REACH, false):
		var to: Vector3 = e.global_position - p.global_position
		if absf(to.y) > 2.0 or Vector3(to.x, 0, to.z).normalized().dot(f) < 0.1:
			continue
		if not _h_hit.has(e.get_instance_id()):
			_h_hit[e.get_instance_id()] = true
			p._hit(e, p.damage * RAM_DMG[p.hero_id])
		var side := f.cross(Vector3.UP) * signf(to.dot(f.cross(Vector3.UP)))
		_shove(e, (v + side * 4.0) * delta)

func _host_land() -> void:
	_h_land = 0.0
	var L: Array = LAND[p.hero_id]
	for e in p._enemies_in(L[0] * p._area()):
		p._hit(e, p.damage * L[1])
		if is_instance_valid(e) and not e.dead:
			_shove(e, ((e.global_position - p.global_position) * Vector3(1, 0, 1)).normalized() * L[2])
			if p.hero_id == "bulwark":
				e.chill(1.0)

## Pushes an enemy; it stops at walls. Bosses don't budge, elites and mini bosses hardly.
func _shove(e, by: Vector3) -> void:
	if not is_instance_valid(e) or e.dead or e.is_boss() or e.collision_mask == 0:
		return
	e.shove(by * (0.3 if e.rank >= 2 else 1.0))

# ======================= Looks, on every screen =======================
## A move starts (phase 0) or lands (1)
func show(slot: int, phase: int, from: Vector3, to: Vector3) -> void:
	var par: Node = p.get_parent()
	if par == null:
		return
	if phase == 0 and p.net_puppet:   # so the HUD is right while you watch this teammate
		cd[slot] = _full_cd(slot)
	var q: bool = Net.quiet   # (each screen shows its own: nothing here is passed on)
	Net.quiet = true
	var col: Color = p.hero.get("color", Color.WHITE)
	var db: float = 0.0 if p.is_local else p.OTHERS_DB
	var where: Vector3 = Vector3.INF if p.is_local else (to if phase == 1 else from)
	if phase == 0:
		var own := ("shift_" if slot == 0 else "ctrl_") + str(p.hero_id)
		Sfx.play("blink" if own == "shift_emily" else own, db - 4.0, 1.0, where)
	var mid := Vector3(0, 1.0, 0)
	var feet := Vector3(0, 0.12, 0)
	var id: String = p.hero_id
	if phase == 1:
		Fx.shockwave(par, to + feet, LAND[id][0] if LAND.has(id) else 3.0, col)
		Fx.burst(par, to + feet, Color(0.7, 0.65, 0.6), 16, 5.0, 0.1)
		Sfx.play("land_slam", db - 4.0, 1.0, where)
		if p.is_local:
			p.add_trauma(0.22)
	elif slot == 0:
		match id:
			"emily":
				Fx.burst(par, from + mid, col, 16, 4.0, 0.07)
				Fx.beam(par, from + mid, to + mid, col.lightened(0.3))
				Fx.burst(par, to + mid, Color(1.0, 0.9, 0.7), 20, 5.0, 0.07)
			"reaper":
				Fx.burst(par, from + mid, Color(0.3, 0.08, 0.2), 24, 3.0, 0.13)
				Fx.burst(par, to + mid, col, 18, 4.0, 0.08)
			"witch":
				Fx.burst(par, from + mid, col, 24, 3.0, 0.12)
			"sellsword", "bulwark":
				Fx.burst(par, from + feet, Color(0.7, 0.65, 0.6), 14, 4.0, 0.1)
			_:
				Fx.burst(par, from + mid * 0.5, col, 8, 3.0, 0.07)
	else:
		match id:
			"delver":
				_rope_to(to)
				Fx.burst(par, to, Color(0.9, 0.85, 0.7), 10, 3.0, 0.07)
			"reaper":
				Fx.slash(par, from + mid, p.body.rotation.y, VAULT[0], TAU, col)
			"witch", "emily":
				Fx.burst(par, from + feet, col, 20, 4.0, 0.08)
			"bulwark":
				Fx.shockwave(par, from + feet, 2.0, col)
			_:
				Fx.burst(par, from + feet, Color(0.75, 0.8, 0.8), 12, 4.0, 0.08)
	Net.quiet = q

var _shown := ""
var _trail: CPUParticles3D
var _prop: Node3D              # the glide's cap, Emily's star ring, Bulwark's shield
var _rope: MeshInstance3D
var _rope_end := Vector3.ZERO
var _rope_t := 0.0
var _echo_t := 0.0

## Every physics tick with the pose the hero is in: trails, see-through, props
func look(anim: String, delta: float) -> void:
	var now := anim if anim in ANIMS else ""
	if now != _shown:
		_shown = now
		_dress(now)
	if now == "step" and p.hero_id == "huntress":   # afterimages
		_echo_t -= delta
		if _echo_t <= 0.0:
			_echo_t = 0.05
			_echo()
	if _prop != null and _prop.visible and p.hero_id == "emily":
		_prop.rotation.y += delta * 3.0
	if p.hero_id == "bulwark":
		_wards(now == "charge", p.ability_time > 0.0 and not p.is_dead, delta)
	elif p.hero_id == "reaper":
		_marked(p.ability_time > 0.0 and not p.is_dead)
	if _rope != null and _rope.visible:
		_rope_t -= delta
		if _rope_t <= 0.0 or (now != "hook" and _rope_t < 0.9):
			_rope.visible = false
		else:
			_draw_rope()

func _dress(now: String) -> void:
	var col: Color = p.hero.get("color", Color.WHITE)
	if _trail == null and now != "":
		_trail = CPUParticles3D.new()
		_trail.amount = 36
		_trail.lifetime = 0.5
		_trail.local_coords = false
		_trail.position.y = 0.8
		_trail.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		_trail.emission_sphere_radius = 0.45
		_trail.gravity = Vector3(0, 0.5, 0)
		_trail.initial_velocity_max = 0.6
		_trail.scale_amount_min = 0.4
		_trail.scale_amount_max = 1.2
		_trail.mesh = Fx.mote_mesh(0.1, 0.1)   # (they were balls: one by the camera was a white disc as big as you)
		_trail.material_override = Fx.mote_mat(col)
		_trail.scale_amount_curve = Fx._shrink()
		_trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		p.add_child(_trail)
	if _trail != null:
		_trail.emitting = now != ""
	if p.model != null:
		p.model.fade(0.7 if now == "mist" else 0.0)
	var wants: bool = (now == "float" and p.hero_id in ["witch", "emily"])
	if wants and _prop == null:
		_prop = _build_prop(col)
	if _prop != null:
		_prop.visible = wants

func _build_prop(col: Color) -> Node3D:
	var root := Node3D.new()
	var glass := StandardMaterial3D.new()
	glass.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	glass.albedo_color = Color(col, 0.35)
	match p.hero_id:
		"witch":   # a glowing mushroom cap overhead
			var dome := SphereMesh.new()
			dome.radius = 1.0
			dome.height = 1.0
			dome.is_hemisphere = true
			var d := MeshInstance3D.new()
			d.mesh = dome
			d.material_override = glass
			d.position.y = 2.2
			root.add_child(d)
			for k in 6:
				var s := Gfx.part(Gfx.shared_sphere(0.1), col.lightened(0.5), Vector3(cos(k * TAU / 6.0) * 0.72, 2.75, sin(k * TAU / 6.0) * 0.72), true)
				root.add_child(s)
			p.add_child(root)
		"emily":   # a ring of little stars under her feet
			for k in 5:
				var s := HeroModel._star_mesh(0.16, col.lightened(0.3))
				s.position = Vector3(cos(k * TAU / 5.0) * 0.7, -0.05, sin(k * TAU / 5.0) * 0.7)
				s.rotation.x = PI * 0.5
				root.add_child(s)
			p.add_child(root)
	for mi in root.find_children("*", "GeometryInstance3D", true, false):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return root

# Bulwark's plates of light: three in front of him in Shield rush, five all round him in Shield wall
const WARDS := 5
var _ward: Array = []
var _ward_root: Node3D
var _ward_k: Array = []
static var _ward_mesh: ArrayMesh
static var _ward_mat: ShaderMaterial
func _wards(rush: bool, wall: bool, delta: float) -> void:
	if _ward_root == null:
		if not rush and not wall:
			return
		_ward_root = Node3D.new()
		p.body.add_child(_ward_root)
		if _ward_mesh == null:
			_ward_mesh = _plate(1.32, 1.95, TAU / WARDS * 0.94)
			_ward_mat = ShaderMaterial.new()
			_ward_mat.shader = load("res://shaders/ward.gdshader")
			_ward_mat.set_shader_parameter("color", p.hero.get("color", Color.WHITE))
		for i in WARDS:
			var mi := MeshInstance3D.new()
			mi.mesh = _ward_mesh
			mi.material_override = _ward_mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.rotation.y = i * TAU / WARDS
			_ward_root.add_child(mi)
			_ward.append(mi)
			_ward_k.append(0.0)
	if wall:
		_ward_root.rotation.y += delta * 0.9
	elif rush:
		_ward_root.rotation.y = lerp_angle(_ward_root.rotation.y, 0.0, 1.0 - exp(-20.0 * delta))
	for i in WARDS:
		var on: bool = wall or (rush and i in [0, 1, WARDS - 1])
		_ward_k[i] = move_toward(_ward_k[i], 1.0 if on else 0.0, delta * (9.0 - i if on else 4.0))   # (one after the other)
		var k: float = _ward_k[i]
		var mi: MeshInstance3D = _ward[i]
		mi.visible = k > 0.0
		if k > 0.0:
			mi.layers = p.HIDDEN_LAYER if p._aside else 1
			mi.set_instance_shader_parameter("power", k)
			mi.scale = Vector3(1.0 + 0.25 * (1.0 - k), 0.7 + 0.3 * k, 1.0 + 0.25 * (1.0 - k))

## A curved plate standing on the ground, its middle ahead (+Z)
static func _plate(r: float, h: float, arc: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 8:
		for c: Array in [[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]]:
			var u := float(i + c[0]) / 8.0
			var a := (u - 0.5) * arc
			st.set_uv(Vector2(u, 1.0 - c[1]))
			st.set_normal(Vector3(sin(a), 0, cos(a)))
			st.add_vertex(Vector3(sin(a) * r, 0.05 + h * c[1], cos(a) * r))
	return st.commit()

# Reaper's Death mark: embers rise off her as long as it lasts (nothing showed that she hit twice as hard)
var _mark: CPUParticles3D
func _marked(on: bool) -> void:
	if _mark == null:
		if not on:
			return
		_mark = CPUParticles3D.new()
		_mark.amount = 26
		_mark.lifetime = 0.8
		_mark.local_coords = false
		_mark.position.y = 0.15
		_mark.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
		_mark.emission_ring_axis = Vector3.UP
		_mark.emission_ring_radius = 0.62
		_mark.emission_ring_inner_radius = 0.35
		_mark.emission_ring_height = 0.3
		_mark.direction = Vector3.UP
		_mark.spread = 12.0
		_mark.gravity = Vector3(0, 1.5, 0)
		_mark.initial_velocity_min = 1.0
		_mark.initial_velocity_max = 2.4
		_mark.scale_amount_min = 0.5
		_mark.scale_amount_max = 1.3
		_mark.mesh = Fx.mote_mesh(0.07, 0.18)
		_mark.material_override = Fx.mote_mat(Color(1.0, 0.25, 0.4))
		_mark.scale_amount_curve = Fx._shrink()
		_mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_mark.emitting = false
		p.add_child(_mark)
	if _mark.emitting != on:
		_mark.emitting = on

func _rope_to(to: Vector3) -> void:
	if _rope == null:
		_rope = MeshInstance3D.new()
		_rope.mesh = Gfx.shared_box(Vector3(0.05, 0.05, 1.0))
		_rope.material_override = Gfx.material(Color(0.85, 0.7, 0.45), true)
		_rope.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_rope.top_level = true
		_rope.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		p.add_child(_rope)
	_rope_end = to
	_rope_t = 1.3
	_rope.visible = true
	_draw_rope()

func _draw_rope() -> void:
	var a: Vector3 = p.global_position + Vector3(0, 1.3, 0)
	var len := a.distance_to(_rope_end)
	if len < 0.3:
		_rope.visible = false
		return
	var up := Vector3.UP if absf((_rope_end - a).normalized().y) < 0.99 else Vector3.RIGHT
	_rope.global_transform = Transform3D(Basis.looking_at(_rope_end - a, up).scaled_local(Vector3(1, 1, len)), (a + _rope_end) * 0.5)

## A see-through copy of the hero as they stand, fading out. It is the same mesh on a skeleton that
## keeps still: baking the pose into a new mesh took 5 ms for each part, 20 times a second.
class Ghost extends MeshInstance3D:
	var bones: RID
	var many := 0
	func stand_like(mi: MeshInstance3D) -> void:
		mesh = mi.mesh
		var from := mi.get_skin_reference().get_skeleton()
		var n := RenderingServer.skeleton_get_bone_count(from)
		if not bones.is_valid():
			bones = RenderingServer.skeleton_create()
		if n != many:
			many = n
			RenderingServer.skeleton_allocate_data(bones, n)
		for i in n:
			RenderingServer.skeleton_bone_set_transform(bones, i, RenderingServer.skeleton_bone_get_transform(from, i))
		RenderingServer.instance_attach_skeleton(get_instance(), bones)
	func _notification(what: int) -> void:
		if what == NOTIFICATION_PREDELETE and bones.is_valid():
			RenderingServer.free_rid(bones)
var _ghosts: Array = []      # those that have faded, for the next ones
static var _echo_mats := {}
func _echo() -> void:
	if p.model == null or p.model.skeleton == null or DisplayServer.get_name() == "headless":
		return
	var col: Color = p.hero.get("color", Color.WHITE)
	if not _echo_mats.has(p.hero_id):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.albedo_color = Color(col, 0.35)
		_echo_mats[p.hero_id] = m
	for mi in p.model.skeleton.find_children("*", "MeshInstance3D", false, false):
		if mi.skin == null or not mi.visible or mi.get_skin_reference() == null:
			continue
		var g: Ghost = null
		while g == null and not _ghosts.is_empty():
			g = _ghosts.pop_back() if is_instance_valid(_ghosts.back()) else null
			if g == null:
				_ghosts.pop_back()
		if g == null:
			g = Ghost.new()
			g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			p.get_parent().add_child(g)
		g.material_override = _echo_mats[p.hero_id]
		g.layers = p.HIDDEN_LAYER if p._aside else 1   # (not in your own face)
		g.stand_like(mi)
		g.transparency = 0.0
		g.visible = true
		g.global_transform = mi.global_transform
		g.reset_physics_interpolation()
		var tw := g.create_tween()
		tw.tween_property(g, "transparency", 1.0, 0.35)
		var home := _ghosts   # (the hero may be gone by then)
		tw.tween_callback(func():
			g.visible = false
			home.append(g))
