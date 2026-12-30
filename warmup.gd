extends RefCounted
## Getting ready before play (2026-12-23): whatever a fight needs is loaded while the map is being
## built, so nothing is read from disk (up to 100 ms each) in the middle of a round.
## Called from main.gd _ready. Once per start of the game: a restart finds it all still here.

## Bodies ready to wear per kind (enemy_skins.gd); more are made when a crowd needs them
const BODIES := {"grunt": 60, "hound": 60, "bug": 50, "spitter": 14, "bloater": 10, "burrower": 6,
	"shaman": 4, "sniper": 6, "mortar": 5, "spinner": 5, "spitfly": 5}

static var _asked: Array = []
static var _kept: Array = []     # (loaded files stay loaded while something holds them)
static var _done := false

## Starts reading the files, on other threads. The first time from save_migrate.gd, before the game's scene is there
static var _begun := false
static var _soon: Array = []     # asked for as well, but whoever needs one first waits for it
static func begin() -> void:
	if _begun:
		return
	_begun = true
	for dir in ["res://models/caverns/", "res://models/altar/", "res://models/tunnel/"]:   # (what the map is made of)
		for file in ResourceLoader.list_directory(dir):
			if file.ends_with(".glb") and ResourceLoader.load_threaded_request(dir + file) == OK:
				_soon.append(dir + file)
	var hero := "res://models/heroes/forged/%s.glb" % Heroes.current()
	if ResourceLoader.exists(hero) and ResourceLoader.load_threaded_request(hero) == OK:
		_soon.append(hero)
	for kind in EnemySkins.OPTIONS:
		var o: Array = EnemySkins.OPTIONS[kind][0]
		for file: String in [o[2]] + ([o[4]] if o.size() > 4 else []):
			if not file.is_empty() and (not file.begins_with("@") or file.begins_with("@rig:")):
				_ask(EnemySkins.DIR + file.trim_prefix("@rig:") + ".glb")
	for file in ["models/enemies/matriarch.glb", "models/enemies/rot_king_2.glb", "textures/boss_detail.png", "textures/boss_crust.png"]:   # (boss_rig.gd)
		_ask("res://" + file)
	_ask("res://models/enemies/pack_leader.glb")
	_ask(Enemy.Moves.WEAR)
	for s in MeshyRig.SPECS:
		_ask(MeshyRig.SPECS[s]["file"])
	for file in ResourceLoader.list_directory("res://shaders/"):   # (reading and compiling one: 3-7 ms)
		if file.ends_with(".gdshader"):
			_ask("res://shaders/" + file)
	_ask(ItemKit.FILE)
	for boss in ["crystal_warden", "lantern_keeper"]:
		for path in preload("res://boss_motion.gd").ready_files(boss) + [preload("res://crystal_fx.gd").FILE]:
			_ask(path)
	_ask(ItemKit.SHIELD)
	for path in ["res://models/merchant/Cart.glb", "res://models/merchant/Keeper.glb"]:
		_ask(path)
	for file in ResourceLoader.list_directory(Sfx.DIR):
		if file.ends_with(".ogg"):
			_ask(Sfx.DIR + file)
	for mood in Sfx.MUSIC:
		for path in Sfx.MUSIC[mood]:
			_ask(path)

static func _ask(path: String) -> void:
	if not path in _asked and ResourceLoader.exists(path) and ResourceLoader.load_threaded_request(path) == OK:
		_asked.append(path)

## Waits for them and makes the first bodies
static func finish() -> void:
	if _done:
		return
	_done = true
	for path in _asked:
		_kept.append(ResourceLoader.load_threaded_get(path))
	for kind in Enemy.BOSSES:
		var b := EnemySkins.build(kind)
		if b != null:
			b.free()
	for kind in BODIES:
		EnemySkins.stock(kind, BODIES[kind])

# ---------------- Drawing everything once ----------------
# The first time something is drawn the graphics card has to compile how (2-90 ms, on a new PC
# more). So one of everything a run can bring stands in front of the camera for a few frames, behind
# a cover the colour of the loading screen.
const FRAMES := 5
static var _drawn := false
static var covering: CanvasLayer   # while it is there (the intro waits for it)

static func draw_all(main: Node3D) -> void:
	for path in _soon:
		_kept.append(ResourceLoader.load_threaded_get(path))
	_soon.clear()
	if _drawn or DisplayServer.get_name() == "headless":
		return
	_drawn = true
	var cover := CanvasLayer.new()
	cover.layer = 120
	for font_size in [12, 13, 16]:   # (the list of the round's rules, under the cover)
		cover.add_child(main.warn._label("ABCDEFGHIJKLMNOPQRSTUVWXYZ abcdefghijklmnopqrstuvwxyz 0123456789 .,:%+-'", font_size, Color.WHITE))
	var intro = main.warn.INTRO.new()   # and the round intro, as it stands with everything on it
	intro.title = "ROUND 0123456789"
	intro.sub = "CLEARED"
	intro.foe = {"id": "alpha", "count": 1}
	intro.mods = ["good", "bad", "curse"].map(func(h): return {"id": h, "name": "Abcdefghijklmnopqr", "line": "stuvwxyz .,", "how": h})
	intro.t = 3.0
	cover.add_child(intro)
	cover.add_child(preload("res://rot_logo.gd").cover())   # the loading screen's last picture stays up until the title is there
	main.add_child(cover)
	covering = cover
	await main.get_tree().process_frame   # (the title's camera is in place)
	var cam := main.get_viewport().get_camera_3d()
	if cam == null:
		cover.queue_free()
		return
	var stage := Node3D.new()
	stage.process_mode = Node.PROCESS_MODE_ALWAYS   # (the title stops the game)
	main.add_child(stage)
	stage.global_transform = cam.global_transform.translated_local(Vector3(0, 0, -11))
	var quiet: bool = Net.quiet
	Net.quiet = true
	var bodies := _fill(main, stage)
	Net.quiet = quiet
	var looks := [Enemy.outline_mat(), Enemy.outline_mat(false, false, true), Enemy.flash_mat(), null]
	for i in FRAMES:
		for b in bodies:
			for g in b.find_children("*", "GeometryInstance3D", true, false):
				g.material_overlay = looks[mini(i, looks.size() - 1)]
		await RenderingServer.frame_post_draw
		if not is_instance_valid(main) or not main.is_inside_tree():
			return
	for b in bodies:
		if b.has_meta("pool"):
			EnemySkins.give_back(b)
	stage.queue_free()
	cover.queue_free()

static func _fill(main: Node3D, stage: Node3D) -> Array:
	var n := [0]
	var place := func(what: Node3D) -> void:   # side by side in rows, all in view
		stage.add_child(what)
		what.position = Vector3((n[0] % 12) * 1.1 - 6.0, (n[0] / 12) * 1.1 - 3.0, 0.0)
		n[0] += 1
	var bodies: Array = []
	for kind in EnemySkins.OPTIONS:
		var b := EnemySkins.build(kind) if Enemy.BOSSES.has(kind) else EnemySkins.take(kind)
		if b != null:
			place.call(b)
			CharLight.mark(b)
			bodies.append(b)
	var beam := preload("res://boss_beam.gd").new()   # (its light, before a boss needs it)
	beam.main = main
	beam.o = {"at": Vector3.ZERO, "y": 0.5, "yaw": 0.0, "sweep": 0.0, "n": 2, "delay": 0.01, "secs": 9.0, "len": 3.0, "w": 0.3, "col": Color(1, 0.4, 0.2)}
	place.call(beam)
	var bits := Node3D.new()
	place.call(bits)
	preload("res://crystal_fx.gd").warm(bits)
	var rock := MeshInstance3D.new()   # (a rockfall, and what flies off where one lands)
	rock.mesh = preload("res://ring_models.gd").spike()
	rock.material_override = preload("res://ring_models.gd").stone()
	place.call(rock)
	preload("res://ring_looks.gd").crumble(bits.global_position)
	for item in ItemKit.names():
		place.call(ItemKit.make(item))
	for glow in [false, true]:
		for mesh: Mesh in [Gfx.shared_box(Vector3.ONE * 0.3), Gfx.shared_sphere(0.2), Gfx.shared_cyl(0.2, 0.3)]:
			place.call(Gfx.part(mesh, Color(0.9, 0.5, 0.3), Vector3.ZERO, glow))
			place.call(Gfx.actor(mesh, Color(0.9, 0.5, 0.3), Vector3.ZERO, glow))
	for kind in Pickup.REST_H:
		var p := Pickup.new()
		p.kind = kind
		p.net_puppet = true
		p.set_process(false)
		place.call(p)
	var pouch := SporePouch.new()
	pouch.net_puppet = true
	place.call(pouch)
	for file in ["Cart", "Keeper"]:
		var ps := load("res://models/merchant/%s.glb" % file) as PackedScene
		if ps != null:
			place.call(ps.instantiate())
	var heart := Node3D.new()   # (the Rot Heart, a cloud of gas and the rising rot: 40 to 100 ms each the first time)
	place.call(heart)
	ItemKit.rot_heart(heart, heart)
	heart.scale = Vector3.ONE * 0.3
	var gas := preload("res://ring_looks.gd").gas_cloud()
	gas.preprocess = 1.0
	place.call(gas)
	var rot: MeshInstance3D = preload("res://ring_looks.gd").rot_surface()
	place.call(rot)
	rot.scale = Vector3.ONE * 0.01
	var spots := Node3D.new()
	place.call(spots)
	main.proto._ring(spots, 1.0, Color.RED)
	stage.add_child(Projectile._trail(Color(1.0, 0.4, 0.3), 10, 0.5, 0.0))
	# a hero who is down, and what they hold while floating or charging (hero_moves.gd)
	place.call(Player.down_ring())
	place.call(HeroModel._star_mesh(0.16, Color.WHITE))
	var glass := StandardMaterial3D.new()
	glass.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	var dome := MeshInstance3D.new()
	dome.mesh = SphereMesh.new()
	dome.material_override = glass
	dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	place.call(dome)
	# the hero, see-through and as an afterimage (hero_moves.gd)
	var ghost := StandardMaterial3D.new()
	ghost.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ghost.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ghost.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	if main.player != null and main.player.model != null:
		for mi in main.player.model.find_children("*", "MeshInstance3D", true, false):
			for mat in [ghost, null]:
				var g := MeshInstance3D.new()
				g.mesh = mi.mesh
				g.material_override = mat if mat != null else mi.material_override
				if g.material_override == null:   # (the heroes wear their own shader: hero_growth.gd)
					for i in mi.mesh.get_surface_count():
						g.set_surface_override_material(i, mi.get_active_material(i))
				g.transparency = 0.0 if mat != null else 0.6
				stage.add_child(g)
	var streak := MeshInstance3D.new()   # (the Rot King's cleaver)
	var strip := ImmediateMesh.new()   # (made the way he makes it, or it has to be compiled again)
	strip.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for v in [Vector2(0, 0), Vector2(0, 1), Vector2(1, 0), Vector2(1, 1)]:
		strip.surface_set_uv(v)
		strip.surface_add_vertex(Vector3(v.x, v.y, 0))
	strip.surface_end()
	streak.mesh = strip
	streak.material_override = preload("res://boss_motion_king.gd").trail_mat()
	place.call(streak)
	for m in main.rounds.haven_mats():   # (the Rot King's decree)
		var disc := Gfx.part(Gfx.shared_cyl(0.2, 0.3), Color.WHITE)
		disc.material_override = m
		place.call(disc)
	# effects: they need a place in the world
	var at := stage.global_position
	var side := stage.global_basis.x
	Fx.burst(stage, at, Color(1.0, 0.5, 0.2), 10)
	Fx.burst(stage, at + side, Color(0.4, 0.35, 0.3), 10)
	Fx.popup(stage, at, "0123456789!", Color.WHITE)
	Fx.popup(stage, at + side, "0123456789!", Color.WHITE, 64)
	Fx.slash(stage, at, 0.0, 2.0, 2.0, Color.WHITE)
	Fx.beam(stage, at, at + side * 2.0, Color.WHITE)
	Fx.warn(stage, at - side, 1.0, Color.RED, 1.0)
	Fx.aim(stage, at, at - side * 3.0, Color.RED, 1.0, 0.05)
	Fx.charge(stage, at, 0.5, Color.RED, 1.0)
	Fx.lob(stage, at, at + side, Color.RED, 1.0)
	Fx.shockwave(stage, at, 2.0, Color.RED)
	return bodies
