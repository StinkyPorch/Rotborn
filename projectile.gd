class_name Projectile
extends Node3D
## Bolts / shards / fireballs. Friendly ones hurt enemies, hostile ones (from the boss) hurt the player.

var dir: Vector3 = Vector3.FORWARD
var speed: float = 28.0
var damage: float = 1.0
var life: float = 2.0
var hostile: bool = false
var crit_chance: float = 0.0
var crit_mult: float = 2.0
var player_ref: Player
var look: String = ""      # "bolt", "knife" or "" (the theme's shot)
var pierce: int = 0        # how many extra enemies it can pass through
var homing = null          # curves toward this enemy (Emily's star bolts)
var homing_hero: Player = null   # a shaman's curse bends toward this hero
var from_enemy = null            # the enemy that fired it (vampiric, frost)
var from_name := ""              # ...and what it's called, should this be your last (it may be gone by then)
var turn: float = 7.0      # how hard it curves (radians per second, roughly)
var on_hit: Callable       # called with the hit position (Emily's split bolts)
var shooter: Player        # the hero who fired it: target-based upgrades (execute, boss damage, lifesteal...)
var from_hand := false     # leaves the shooter's own weapon (not a ring of bolts or a split star)
var _hit_ids: Array = []
# Online co-op: the host tells joined players about each shot when it starts flying; they
# show a copy (net_ghost) that hurts nothing and goes when the host's shot does
var net_id := 0
var net_ghost := false
var _net_sent := false
static var _next_net_id := 0

func _exit_tree() -> void:
	if net_id != 0 and Net.is_host():
		Net.event_all("shot_end", [net_id], hostile)

const Crowd := preload("res://crowd.gd")   # this tick's enemies and heroes

func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON   # drawn smoothly between ticks
	reset_physics_interpolation.call_deferred()   # (once it's been put in place: no streak from the origin)
	var m := ItemKit.shot(self, look, hostile, dir)   # the Blender models (item_kit.gd), else plain shapes
	if m != null:
		_wobble = m if hostile and look != "thorn" and look != "quill" else null
	elif hostile and look == "spore":   # spitter's glob: glowing core in a wobbling membrane
		var col := DungeonTheme.c("enemy_shot")
		m = Gfx.part(Gfx.shared_sphere(0.17), col.lightened(0.45), Vector3.ZERO, true)
		_membrane = MeshInstance3D.new()
		_membrane.mesh = Gfx.shared_sphere(0.34, 12, 6)
		_membrane.material_override = _membrane_mat(col)
		_membrane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_membrane)
		for k in 3:   # motes circling it
			var mote := Gfx.part(Gfx.shared_sphere(0.06, 6, 3), col.lightened(0.6), Vector3(cos(k * TAU / 3.0), 0.3, sin(k * TAU / 3.0)) * 0.42, true)
			mote.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_membrane.add_child(mote)
		add_child(_trail(col, 18, 0.5, -3.0))
	elif hostile and (look == "thorn" or look == "quill"):   # sniper: a long thin thorn
		var col := Color(1.0, 0.35, 0.25)
		m = Gfx.part(Gfx.shared_box(Vector3(0.1, 0.1, 1.5)), col.lightened(0.4), Vector3.ZERO, true)
		m.basis = Basis.looking_at(dir, Vector3.UP if absf(dir.y) < 0.99 else Vector3.RIGHT)
		add_child(_trail(col, 12, 0.25, 0.0))
	elif hostile and look == "mote":   # spinner: small and plain, there are many
		m = Gfx.part(Gfx.shared_sphere(0.26, 8, 4), Color(0.45, 0.8, 1.0), Vector3.ZERO, true)
	elif hostile and look == "curse":   # shaman: a dark orb with a violet shell
		var col := Color(0.72, 0.3, 1.0)
		m = Gfx.part(Gfx.shared_sphere(0.2), Color(0.12, 0.02, 0.18), Vector3.ZERO)
		_membrane = MeshInstance3D.new()
		_membrane.mesh = Gfx.shared_sphere(0.4, 12, 6)
		_membrane.material_override = _membrane_mat(col)
		_membrane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_membrane)
		add_child(_trail(col, 20, 0.6, 0.5))
	elif hostile:
		m = Gfx.part(Gfx.shared_sphere(0.4), DungeonTheme.c("enemy_shot"), Vector3.ZERO, true)
		add_child(_trail(DungeonTheme.c("enemy_shot"), 10, 0.3, -1.0))
	elif look == "star":   # Emily: a little glowing star with a sparkly trail
		var col: Color = Heroes.data("emily").get("color", Color(1.0, 0.7, 0.95))
		m = Gfx.part(Gfx.shared_sphere(0.16), col.lightened(0.4), Vector3.ZERO, true)
		for k in 2:   # four points
			var pt := Gfx.part(Gfx.shared_box(Vector3(0.5, 0.06, 0.06)), col, Vector3.ZERO, true)
			pt.rotation.z = k * PI * 0.5
			m.add_child(pt)
		var trail := CPUParticles3D.new()
		trail.amount = 14
		trail.lifetime = 0.35
		trail.local_coords = false
		trail.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		trail.emission_sphere_radius = 0.08
		trail.gravity = Vector3(0, -1.5, 0)
		trail.initial_velocity_min = 0.2
		trail.initial_velocity_max = 0.8
		trail.scale_amount_min = 0.5
		trail.scale_amount_max = 1.0
		var tm := SphereMesh.new()
		tm.radius = 0.04
		tm.height = 0.08
		tm.radial_segments = 4
		tm.rings = 2
		trail.mesh = tm
		trail.material_override = Gfx.material(col.lightened(0.5), true)
		add_child(trail)
	elif look == "bolt" or look == "knife":
		var col := DungeonTheme.c("shot")
		var sz := Vector3(0.08, 0.08, 0.55) if look == "bolt" else Vector3(0.16, 0.03, 0.42)
		m = Gfx.part(Gfx.shared_box(sz), col, Vector3.ZERO, true)
		m.basis = Basis.looking_at(dir, Vector3.UP if absf(dir.y) < 0.99 else Vector3.RIGHT)
	else:
		var col := DungeonTheme.c("shot")
		# crystal shard
		m = Gfx.part(Gfx.shared_box(Vector3(0.16, 0.16, 0.5)), col, Vector3.ZERO, true)
		m.basis = Basis.looking_at(dir, Vector3.UP if absf(dir.y) < 0.99 else Vector3.RIGHT)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # glowing shot, shadow not needed
	add_child(m)

var _membrane: MeshInstance3D
var _wobble: MeshInstance3D   # a hostile blob: tumbles and swells as it flies
var _t := 0.0
static var _membrane_mats := {}
static func _membrane_mat(col: Color) -> StandardMaterial3D:
	var key := col.to_html()
	if not _membrane_mats.has(key):
		var mm := StandardMaterial3D.new()
		mm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mm.albedo_color = Color(col.r, col.g, col.b, 0.35)
		mm.emission_enabled = true
		mm.emission = col
		mm.emission_energy_multiplier = 0.6
		mm.rim_enabled = true
		mm.rim = 1.0
		mm.roughness = 0.2
		_membrane_mats[key] = mm
	return _membrane_mats[key]

## Small drip trail behind hostile shots
static func _trail(col: Color, amount: int, life: float, grav: float) -> CPUParticles3D:
	var tr := CPUParticles3D.new()
	tr.amount = amount
	tr.lifetime = life
	tr.local_coords = false
	tr.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	tr.emission_sphere_radius = 0.12
	tr.gravity = Vector3(0, grav, 0)
	tr.initial_velocity_min = 0.1
	tr.initial_velocity_max = 0.5
	tr.scale_amount_min = 0.5
	tr.scale_amount_max = 1.2
	tr.mesh = Fx.mote_mesh(0.09, 0.09)
	tr.material_override = Fx.mote_mat(col)
	tr.scale_amount_curve = Fx._shrink()
	tr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return tr

# Walls, pillars, rocks and cover (physics layer 1) stop every shot. The heroes are left out of the check.
static var _ray: PhysicsRayQueryParameters3D
static var _ray_frame: int = -1

const LOOK_AHEAD := 0.25   # seconds
var _clear := 0.0          # metres ahead known to be free
## Something solid within `step` metres? A straight shot looks a quarter of a second ahead and then flies
## on without asking (the scenery stands still); one that bends asks every tick.
func _blocked(from: Vector3, step: float) -> bool:
	if _clear >= step:
		_clear -= step
		return false
	var frame := Engine.get_physics_frames()
	if _ray == null:
		_ray = PhysicsRayQueryParameters3D.new()
		_ray.collision_mask = 1
	if frame != _ray_frame:   # refresh the skip list once per frame
		_ray_frame = frame
		var ex: Array[RID] = Player.hero_rids(get_tree()).duplicate()   # every hero (hostile shots hit them below)
		_ray.exclude = ex
	var far := step if homing != null or homing_hero != null else maxf(step, minf(speed * LOOK_AHEAD, speed * life))
	_ray.from = from
	_ray.to = from + dir * far
	var hit := get_world_3d().direct_space_state.intersect_ray(_ray)
	if not hit.is_empty():
		far = from.distance_to(hit["position"])
		if far <= step:
			return true
	_clear = far - step
	if homing != null or homing_hero != null:
		_clear = 0.0
	return false

func _physics_process(delta: float) -> void:
	if not _net_sent:   # first frame: it has its place and heading now
		_net_sent = true
		if Net.is_host() and not Net.ready_peers.is_empty():
			_next_net_id += 1
			net_id = _next_net_id
			Net.event_all("shot", [net_id, global_position, dir, speed, life, hostile, look,
				homing.net_id if homing != null and is_instance_valid(homing) else 0, turn,
				_shot_peer()], hostile)   # (what can hurt you must not get lost on the way)
	if _wobble != null:
		_t += delta
		_wobble.rotation = Vector3(_t * 3.1, _t * 4.3, 0.0)
		_wobble.scale = Vector3.ONE * (1.0 + 0.08 * sin(_t * 15.0))
	if _membrane != null:   # the glob wobbles and its motes spin
		_t += delta
		_membrane.scale = Vector3(1.0 + 0.12 * sin(_t * 17.0), 1.0 + 0.12 * sin(_t * 17.0 + 2.0), 1.0 + 0.12 * sin(_t * 17.0 + 4.0))
		_membrane.rotation.y += delta * 6.0
	if homing != null:
		if is_instance_valid(homing) and not homing.dead:
			var want: Vector3 = (homing.global_position + Vector3(0, homing.center_y, 0) - global_position).normalized()
			dir = dir.slerp(want, clampf(turn * delta, 0.0, 1.0)).normalized()
			if look == "star":
				rotation.z += delta * 12.0   # spins as it flies
		else:
			homing = null
	if homing_hero != null:
		if is_instance_valid(homing_hero) and not homing_hero.is_dead:
			dir = dir.slerp((homing_hero.global_position + Vector3(0, 1.0, 0) - global_position).normalized(), clampf(turn * delta, 0.0, 1.0)).normalized()
		else:
			homing_hero = null
	var here := global_position
	if _blocked(here, speed * delta):
		if not net_ghost:   # (the host's own shot shows the splash)
			Fx.burst(get_parent(), global_position, DungeonTheme.c("enemy_shot" if hostile else "shot"), 4, 2.5, 0.05)
		queue_free()
		return
	here += dir * speed * delta
	global_position = here
	life -= delta
	if life <= 0.0:
		queue_free()
		return
	if net_ghost:
		return
	if hostile:   # hits whichever hero it reaches, not only the one it was aimed at
		Crowd.refresh(get_tree())
		for i in Crowd.hero_at.size():
			if here.distance_squared_to(Crowd.hero_at[i]) > 9.0:
				continue
			var p = Crowd.heroes[i]
			if not p.is_dead and here.distance_squared_to(p.global_position + Vector3(0, 1.0, 0)) < 0.81:
				var before: float = p.hp
				p._struck_hint = here - dir * 6.0
				p.hurt(damage, null, from_name)
				if p.hp < before and from_enemy != null and is_instance_valid(from_enemy):
					from_enemy._landed(p)
				queue_free()
				return
		return
	Crowd.refresh(get_tree())
	var at := Crowd.at
	var r := Crowd.r
	for i in Crowd.n:
		var p := at[i]
		var ox := here.x - p.x
		if ox > 3.5 or ox < -3.5:   # (nobody is wider)
			continue
		var oz := here.z - p.z
		var wide := r[i] + 0.2
		if ox * ox + oz * oz > wide * wide:
			continue
		var e = Crowd.list[i]
		if not is_instance_valid(e) or e.dead or e.burrowed or e.sunk or e.veiled:   # killed earlier this frame, or under the ground: shots pass over
			continue
		if here.distance_squared_to(e.global_position + Vector3(0, e.center_y, 0)) < e.hit_r * e.hit_r:
			var id: int = e.get_instance_id()
			if id in _hit_ids:
				continue
			var crit := randf() < crit_chance
			var mult := 1.0
			if shooter != null and is_instance_valid(shooter):
				mult = shooter.hit_scale(e)
				e.last_hit_by = shooter
			var hit: float = damage * mult * (crit_mult if crit else 1.0)
			if shooter != null and is_instance_valid(shooter):
				shooter.deal(e, Player.THREAT.blow(shooter, e, hit), crit)
			else:
				e.take_damage(hit, crit)
			if shooter != null and is_instance_valid(shooter):
				shooter.after_hit(e)
			if on_hit.is_valid():
				on_hit.call(here)
			if pierce <= 0:
				queue_free()
				return
			pierce -= 1
			_hit_ids.append(id)

## Slot 9 of the "shot" event: whose hand a hero's shot leaves, or the hero a hostile curse is after
func _shot_peer() -> int:
	var h = homing_hero if hostile else (shooter if from_hand else null)
	return h.net_peer if h != null and is_instance_valid(h) else 0
