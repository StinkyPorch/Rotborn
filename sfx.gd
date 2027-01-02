extends Node
## Autoload (registered in project.godot). Call Sfx.play("name") from anywhere.
## Sounds are .ogg files in res://sounds/, mixed from recordings (tools/blender/make_sounds2.py). name_1, name_2...
## are takes of the same sound: a different one each time. Replace any file with your own using the same name.
## Press M in game to toggle the music.

const DIR := "res://sounds/"
const POOL_SIZE := 16     # heard "in your head": your own hero, the menus, the round
const POOL_3D := 16       # heard from where it happens (play(..., at))
# Minimum milliseconds between repeats of the same sound, so rapid events don't turn to mush
const MIN_GAP := {"xp": 40, "coin": 40, "hit": 50, "hit_arrow": 50, "hit_blade": 45, "hit_cleave": 60, "hit_hammer": 60, "hit_scythe": 55,
	"hit_magic": 70, "hit_stone": 60, "crit": 90, "bow": 60, "throw": 60, "die_grunt": 60, "die_hound": 45, "die_bug": 45, "die_puff": 60,
	"swish": 30, "spit": 70, "spit_small": 90, "thud": 70, "quake": 90, "growl": 70, "swing_sword": 70, "swing_hammer": 70, "swing_scythe": 70,
	"cast_star": 70, "slab": 70, "boom": 70, "cast": 70, "die_toad": 60, "die_grub": 60, "die_man": 60, "blast": 90, "star_hit": 70,
	"zap": 110, "nova": 120, "lob": 120, "snipe": 90, "hex": 120, "swell": 150, "aim": 150, "lock": 120, "skitter": 220, "chant": 300, "spin": 200,
	"erupt": 120, "rockfall": 110, "tell": 120, "snarl": 120, "splash": 200, "block": 90, "kill_elite": 250, "buy": 60, "vent": 150, "beam": 420, "hurt": 160}
# The crowd (its own bus, held even by a compressor): blows, deaths, small shots. Everything not named here or in BIG is in between.
const CROWD := ["hit", "hit_arrow", "hit_blade", "hit_cleave", "hit_hammer", "hit_scythe", "hit_magic", "hit_stone", "crit", "bow", "throw", "swish",
	"swing_sword", "swing_hammer", "swing_scythe", "cast_star", "spit", "spit_small", "thud", "slab", "boom", "cast", "blast", "star_hit", "zap",
	"nova", "lob", "spin", "skitter", "chant", "erupt", "rockfall", "beam", "vent", "die_grunt", "die_hound", "die_bug", "die_puff", "die_toad", "die_grub", "die_man", "splash"]
# What you must not miss: warnings and big moments. The crowd and the music step back under them by themselves,
# they carry further, and nothing else may take their voice.
const BIG := ["tell", "aim", "lock", "swell", "fuse", "snarl", "pounce", "howl_long", "roar", "roar_deep", "roar_beast", "voice_boss", "voice_boss2", "voice_boss3",
	"voice_king", "boss_die", "die_big", "stagger", "summon", "mark", "curse", "flood", "storm", "rot_rise", "down", "revive", "evolve", "round_clear", "game_over"]
const FAR := ["voice_boss", "voice_boss2", "voice_boss3", "voice_king", "boss_die", "die_big", "roar", "roar_deep", "howl_long", "rot_rise", "rot_end", "down", "revive"]
# Tuned: these keep their pitch (the rest vary a little each time)
const TUNED := ["mush_note", "chime", "levelup", "ready", "bless", "evolve", "merchant", "ward", "tick", "heart", "round_clear", "game_over", "lock", "powerup", "gift"]
const AT_ONCE := 3        # voices of one sound from the crowd (more: the oldest gives way)
const RANGE := 75.0       # metres
# One recording doesn't stretch from a whisper to an earthquake: what the older names mean, by how low or high they
# are asked for (2026-12-27). name -> [up to this pitch, the sound, the pitch at which that one sounds as it is]
const ROUTES := {
	"howl": [[0.5, "roar_deep", 0.45], [0.88, "growl", 0.7], [1.22, "howl_long", 1.05], [9.0, "screech", 1.45]],
	"boss_shoot": [[0.65, "boom", 0.55], [1.0, "cast", 0.8], [1.55, "spit", 1.3], [9.0, "spit_small", 1.8]],
	"boss_roar": [[0.75, "roar_deep", 0.6], [1.1, "roar", 0.95], [9.0, "roar_beast", 1.3]],
	"mega": [[0.65, "quake", 0.55], [0.9, "slam_big", 0.78], [9.0, "mega", 1.0]],
	"slide": [[0.65, "drag", 0.55], [1.2, "whoosh", 0.9], [9.0, "swish", 1.4]],
	"shoot": [[0.8, "bow", 0.75], [9.0, "bow", 1.0]],
	"jump": [[0.9, "land", 0.8], [1.5, "jump", 1.0], [9.0, "blink", 1.8]],
	"hit": [[0.62, "thud", 0.55], [0.95, "slab", 0.78], [1.4, "hit", 1.0], [9.0, "hit_magic", 1.7]],
	"enemy_die": [[0.7, "die_puff", 0.55], [9.0, "die_grunt", 1.0]],
	"hound_die": [[0.7, "roar_beast", 0.5], [9.0, "die_hound", 1.0]],
}

var cache: Dictionary = {}
var last_ms: Dictionary = {}
var pool: Array = []
var pool3: Array = []
var _what := {}           # voice -> [sound, how much it matters, since when]
var _heat := {}           # sound -> [how much of it there was just now, when]
var _sent := {}
var _weight := {}         # sound -> 0 the crowd, 1 in between, 2 big (looked up once)
var music: AudioStreamPlayer
var music_on: bool = true
var music_db: float = -14.0   # set from Settings (music volume)
var fx_db: float = 0.0        # set from Settings (sound effects volume)

# Two buses under Master (2026-12-26), so the music can duck behind a boss's entrance and go dull behind a menu
# while everything else stays clear. The volume sliders still set each player (music_db, fx_db).
var _bus_music := 0
var _bus_fx := 0
var _dull: AudioEffectLowPassFilter
var _duck_tw: Tween
func _buses() -> void:
	for n in ["Music", "Effects", "Crowd", "Big"]:   # (in this order: a bus can only listen to a later one)
		if AudioServer.get_bus_index(n) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, n)
			AudioServer.set_bus_send(AudioServer.bus_count - 1, "Effects" if n in ["Crowd", "Big"] else "Master")
	_bus_music = AudioServer.get_bus_index("Music")
	_bus_fx = AudioServer.get_bus_index("Effects")
	_dull = AudioEffectLowPassFilter.new()
	_dull.cutoff_hz = OPEN_HZ
	AudioServer.add_bus_effect(_bus_music, _dull)
	AudioServer.add_bus_effect(_bus_music, _press(-30.0, 1.3, 30.0, 500.0, "Big"))
	var crowd := AudioServer.get_bus_index("Crowd")
	AudioServer.add_bus_effect(crowd, _press(-14.0, 3.0, 4.0, 160.0, "", 4.0))
	AudioServer.add_bus_effect(crowd, _press(-30.0, 1.28, 15.0, 300.0, "Big"))

## Turns a bus down when it (or the bus it listens to) gets loud
static func _press(from_db: float, ratio: float, attack_ms: float, release_ms: float, listens := "", lift := 0.0) -> AudioEffectCompressor:
	var c := AudioEffectCompressor.new()
	c.threshold = from_db
	c.ratio = ratio
	c.attack_us = attack_ms * 1000.0
	c.release_ms = release_ms
	c.sidechain = listens
	c.gain = lift
	return c

const DUCK_DB := -9.0
const OPEN_HZ := 20000.0
const DULL_HZ := 900.0
## The music steps back (a boss's entrance) and comes up again
func duck(on: bool) -> void:
	if _duck_tw != null:
		_duck_tw.kill()
	_duck_tw = create_tween()
	_duck_tw.tween_method(func(db: float): AudioServer.set_bus_volume_db(_bus_music, db),
		AudioServer.get_bus_volume_db(_bus_music), DUCK_DB if on else 0.0, 0.25 if on else 1.2)

var _is_dull := false
var _dull_tw: Tween
func _process(_delta: float) -> void:
	var want := get_tree().paused and not mood in ["title", "over"] and AudioServer.get_bus_volume_db(_bus_music) > DUCK_DB + 0.5
	if want == _is_dull:
		return
	_is_dull = want
	if _dull_tw != null:
		_dull_tw.kill()
	_dull_tw = create_tween()
	_dull_tw.tween_property(_dull, "cutoff_hz", DULL_HZ if want else OPEN_HZ, 0.35).set_trans(Tween.TRANS_EXPO)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_FOCUS_IN:   # Settings > Audio
		AudioServer.set_bus_mute(0, what == NOTIFICATION_APPLICATION_FOCUS_OUT and bool(Settings.get_value("mute_away")))
	elif what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_EXIT_TREE:
		Settings.flush()

# ---------------- Menus ----------------
## Menu sounds: "move", "press", "back", "open", "no". Only on this screen. Opening a screen picks a button too, and
## pressing one often opens a screen: the first sound within a blink is the one you hear.
var _ui_ms := -999
func ui(what: String) -> void:
	var now := Time.get_ticks_msec()
	if now - _ui_ms < (110 if what == "move" else 30):
		return
	_ui_ms = now
	play("ui_" + what, 0.0)

## One note of the title's thumb piano, by how high it is in the scale its tune is in (0: A4)
const SCALE := [0, 3, 5, 7, 10]
func tone(step: int, vol_db := -12.0) -> void:
	var now := Time.get_ticks_msec()
	if now - _ui_ms < 60:
		return
	_ui_ms = now
	play("mush_note", vol_db, 2.0 ** ((SCALE[posmod(step, 5)] + 12 * floori(step / 5.0)) / 12.0))

## Gives a button its sounds: picked, pressed, and a dull knock when it can't be pressed
func wire(b: BaseButton, press := "press") -> void:
	if b.has_meta("wired"):
		return
	b.set_meta("wired", true)
	b.focus_entered.connect(func():
		if b.has_meta("note"):   # (the title's buttons: each its own, in the key of its tune)
			tone(b.get_meta("note"))
		else:
			ui("move"))
	if press != "":
		b.pressed.connect(ui.bind(press))
	b.gui_input.connect(func(ev: InputEvent):
		if b.disabled and ((ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT) or (b.has_focus() and ev.is_action_pressed("ui_accept"))):
			ui("no"))

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # keep working while the game is paused
	_buses()
	# every sound file peaks at full scale, so a busy fight (16 at once plus music) ran up to 4 dB
	# over and crackled: the limiter catches just those peaks
	var lim := AudioEffectHardLimiter.new()
	lim.ceiling_db = -0.3
	AudioServer.add_bus_effect(0, lim)
	for i in POOL_SIZE:
		var p := AudioStreamPlayer.new()
		p.bus = "Effects"
		add_child(p)
		pool.append(p)
	for i in POOL_3D:
		var p := AudioStreamPlayer3D.new()
		p.max_db = 0.0
		p.panning_strength = 1.3
		p.attenuation_filter_db = -14.0   # (far off: duller too)
		p.area_mask = 0
		add_child(p)
		pool3.append(p)
	music = AudioStreamPlayer.new()
	music.volume_db = music_db
	music.bus = "Music"
	add_child(music)
	music.finished.connect(_loop_music.bind(music))

func _exit_tree() -> void:   # (the game closes: this node lives as long as it runs)
	EnemySkins.clear_pool()

## One of a sound's takes, not the one you heard last
var _took := {}
func _get_stream(sound: String) -> AudioStream:
	if not cache.has(sound):
		var takes: Array = []
		for ext in [".ogg", ".wav"]:
			if takes.is_empty() and ResourceLoader.exists(DIR + sound + ext):
				takes.append(load(DIR + sound + ext))
			for i in range(1, 9):
				if not ResourceLoader.exists(DIR + "%s_%d%s" % [sound, i, ext]):
					break
				takes.append(load(DIR + "%s_%d%s" % [sound, i, ext]))
		if takes.is_empty():
			push_warning("Missing sound: " + sound)
		cache[sound] = takes
	var all: Array = cache[sound]
	if all.size() < 2:
		return null if all.is_empty() else all[0]
	var i: int = (int(_took.get(sound, randi() % all.size())) + 1 + randi() % (all.size() - 1)) % all.size()
	_took[sound] = i
	return all[i]

## Reads the sounds of a fight ahead of time (warmup.gd), so the first of each doesn't stutter
func ready_fight() -> void:
	for id: String in MIN_GAP:
		_get_stream(id)
	for id: String in CROWD + BIG:
		_get_stream(id)
	for id: String in ROUTES:
		for r: Array in ROUTES[id]:
			_get_stream(r[1])

## Menu sounds stay on the screen they were made on (the rest, when hosting, is heard by
## the joined players too: net.gd)
const LOCAL_ONLY := ["mush_note", "pick", "name", "click", "tick", "heart", "ui_move", "ui_press", "ui_back", "ui_open", "ui_no"]

## `at`: where in the world it happens, if that matters: it gets quieter with distance and comes from its side.
## Without it, it is heard in full wherever you are (your own hero, menus, news about the round).
func play(sound: String, vol_db: float = 0.0, pitch: float = 1.0, at := Vector3.INF) -> void:
	if Net.is_host() and not Net.quiet and not sound in LOCAL_ONLY and may_send(sound):
		Net.sound_all(sound, vol_db, pitch, at)
	for r: Array in ROUTES.get(sound, []):
		if pitch <= r[0]:
			sound = r[1]
			pitch = clampf(pitch / float(r[2]), 0.75, 1.3)
			break
	var now := Time.get_ticks_msec()
	if now - int(last_ms.get(sound, -9999)) < int(MIN_GAP.get(sound, 0)):
		return
	var placed := at != Vector3.INF
	var far: bool = placed and sound in FAR
	if placed and not far:
		var cam := get_viewport().get_camera_3d()
		if cam != null and cam.global_position.distance_squared_to(at) > RANGE * RANGE:
			return
	var stream := _get_stream(sound)
	if stream == null:
		return
	if not _weight.has(sound):
		_weight[sound] = 0 if sound in CROWD else (2 if sound in BIG else 1)
	var weight: int = _weight[sound]
	var crowd := weight == 0
	var p: Node = _voice(pool3 if placed else pool, sound, weight, crowd)
	if p == null:
		return
	last_ms[sound] = now
	_what[p] = [sound, weight, now]
	p.stream = stream
	p.bus = ["Crowd", "Effects", "Big"][weight]
	if crowd:   # the same thing over and over: a little different, and quieter the more there is of it
		var h: Array = _heat.get(sound, [0.0, now])
		h = [float(h[0]) * exp((int(h[1]) - now) / 400.0) + 1.0, now]
		_heat[sound] = h
		vol_db -= clampf((float(h[0]) - 2.0) * 0.7, 0.0, 3.5) + randf() * 1.5
	p.volume_db = vol_db + fx_db
	p.pitch_scale = pitch * (1.0 if sound in TUNED else randf_range(0.93, 1.07) if crowd else randf_range(0.97, 1.03))
	if placed:
		p.position = at
		p.unit_size = 30.0 if far else (16.0 if weight == 2 else 10.0)
		p.max_distance = 220.0 if far else RANGE
	p.play()

## Host: the same sound isn't sent more often than it would be heard. `to`: when it goes to one player only
func may_send(sound: String, to := 0) -> bool:
	var gap: int = MIN_GAP.get(sound, 0)
	if gap == 0:
		return true
	var key := sound + str(to)
	var now := Time.get_ticks_msec()
	if now - int(_sent.get(key, -9999)) < gap:
		return false
	_sent[key] = now
	return true

## A free voice; or the oldest of the same sound, when there are enough of it; or the oldest that matters less. Or none
func _voice(from: Array, sound: String, weight: int, crowd: bool) -> Node:
	var free: Node = null
	var same := 0
	var old: Node = null
	var least: Node = null
	for p in from:
		if not p.playing:
			free = p
			continue
		var w: Array = _what[p]
		if w[0] == sound:
			same += 1
			if old == null or w[2] < _what[old][2]:
				old = p
		if w[1] <= weight and (least == null or w[1] < _what[least][1] or (w[1] == _what[least][1] and w[2] < _what[least][2])):
			least = p
	if crowd and same >= AT_ONCE:
		return old
	return free if free != null else least

# ---------------- Music ----------------
# Arcade tunes written for the game (tools/blender/make_tunes.py), picked by mood:
# "title" on the title screen, "run" during a run (a playlist, next track when one
# ends; from round HARD on it's "late"), "boss" during boss rounds, "king" for the Rot King, "over" on the
# end screen. Tracks crossfade.
const MUSIC := {
	"title": ["res://music/title_glowcap_lullaby.ogg"],
	"run": ["res://music/run_spore_hop.ogg", "res://music/run_glowcap_groove.ogg", "res://music/run_root_runner.ogg"],
	"late": ["res://music/late_deep_rush.ogg", "res://music/late_rot_racer.ogg", "res://music/run_root_runner.ogg"],
	"boss": ["res://music/boss_big_cap.ogg"],
	"king": ["res://music/king_rot_crown.ogg"],
	"over": ["res://music/over_last_lantern.ogg"],
}
## So that every track is as loud as the next (they are levelled as they are made; the boss ones a little under the warnings)
const TRIM := {"boss_big_cap": -1.5, "king_rot_crown": -1.5}
func _level() -> float:
	return music_db + (float(TRIM.get(music.stream.resource_path.get_file().get_basename(), 0.0)) if music.stream != null else 0.0)
const HARD := 9
const MUSIC_BASE_DB := -6.0   # the tracks are normalized to about -16 LUFS
const FADE := 1.5
var mood := "run"
var _music_b: AudioStreamPlayer   # second player for crossfades
var _run_i := -1
var _fade: Tween

var waits := false   # the opening plays first (menus.gd)
func start_music() -> void:
	set_mood(mood, true)

## Switch music mood ("title", "run", "boss"). Crossfades unless it's already playing.
func set_mood(m: String, force: bool = false) -> void:
	if Net.is_host() and not Net.quiet:   # joined players hear the boss music too
		Net.event_all("mood", [m])
	if m == mood and not force and (music.playing or not music_on):
		return
	mood = m
	if not music_on or waits:
		return
	var stream := _next_track()
	if stream == null:
		return
	if _music_b == null:
		_music_b = AudioStreamPlayer.new()
		_music_b.bus = "Music"
		add_child(_music_b)
		_music_b.finished.connect(_loop_music.bind(_music_b))
	# the old track fades out on one player while the new one fades in on the other
	var old := music
	music = _music_b
	_music_b = old
	music.stream = stream
	music.volume_db = -40.0
	music.play()
	# (a fade still running would go on to stop the player we just started: pressing Play within
	# 1.5 s of the title music starting left the whole run without music)
	if _fade != null:
		_fade.kill()
	_fade = create_tween().set_parallel(true)
	var tw := _fade
	tw.tween_property(music, "volume_db", _level(), FADE)
	if _music_b.playing:
		tw.tween_property(_music_b, "volume_db", -40.0, FADE)
		tw.chain().tween_callback(_music_b.stop)

func _next_track() -> AudioStream:
	var list: Array = MUSIC.get(mood, [])
	var path := ""
	if mood == "run":
		var main := get_tree().current_scene
		if main != null and int(main.get("round_num") if main.get("round_num") != null else 0) >= HARD:
			list = MUSIC["late"]
	if not list.is_empty():
		if mood == "run":
			_run_i = randi() % list.size() if _run_i < 0 else (_run_i + 1) % list.size()
			path = list[_run_i]
		else:
			path = list[0]
	if path != "" and ResourceLoader.exists(path):
		if not cache.has(path):
			cache[path] = load(path)
			cache[path].loop = mood != "run"   # (over its own seam; the playlist goes on to the next)
		return cache[path]
	return null

func _loop_music(who: AudioStreamPlayer) -> void:
	if not music_on or who != music:   # a track that was fading out just ended
		return
	if mood == "run":   # playlist: next track
		var stream := _next_track()
		if stream != null:
			music.stream = stream
	music.volume_db = _level()
	music.play()

## Called by Settings. Volumes are 0..1.
func apply_settings(on: bool, music_vol: float, fx_vol: float) -> void:
	music_db = MUSIC_BASE_DB + linear_to_db(maxf(music_vol, 0.001))
	fx_db = linear_to_db(maxf(fx_vol, 0.001))
	if _fade != null and _fade.is_running():   # (it would carry on to the old volume)
		_fade.kill()
		_music_b.stop()
	music.volume_db = _level()
	music_on = on and music_vol > 0.001
	if music_on:
		if not music.playing:
			start_music()
	else:
		music.stop()
		if _music_b != null:
			_music_b.stop()

func _unhandled_input(event: InputEvent) -> void:
	if InputMap.has_action("music") and event.is_action_pressed("music"):   # (M; binds.gd)
		Settings.set_value("music_on", not Settings.get_value("music_on"))   # saves and applies
