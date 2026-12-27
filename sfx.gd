extends Node
## Autoload (registered in project.godot). Call Sfx.play("name") from anywhere.
## Sounds are .wav files in res://sounds/. Replace any file with your own using the same name.
## Press M in game to toggle the music.

const DIR := "res://sounds/"
const POOL_SIZE := 16
# Minimum milliseconds between repeats of the same sound, so rapid events don't turn to mush
const MIN_GAP := {"xp": 40, "coin": 40, "hit": 50, "shoot": 60, "enemy_die": 60, "hound_die": 40}

var cache: Dictionary = {}
var last_ms: Dictionary = {}
var pool: Array = []
var _steal := 0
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
	for n in ["Music", "Effects"]:
		if AudioServer.get_bus_index(n) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, n)
			AudioServer.set_bus_send(AudioServer.bus_count - 1, "Master")
	_bus_music = AudioServer.get_bus_index("Music")
	_bus_fx = AudioServer.get_bus_index("Effects")
	_dull = AudioEffectLowPassFilter.new()
	_dull.cutoff_hz = OPEN_HZ
	AudioServer.add_bus_effect(_bus_music, _dull)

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
	var want := get_tree().paused and mood != "title" and AudioServer.get_bus_volume_db(_bus_music) > DUCK_DB + 0.5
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

## Gives a button its sounds: picked, pressed, and a dull knock when it can't be pressed
func wire(b: BaseButton, press := "press") -> void:
	if b.has_meta("wired"):
		return
	b.set_meta("wired", true)
	b.focus_entered.connect(ui.bind("move"))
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
	music = AudioStreamPlayer.new()
	music.volume_db = music_db
	music.bus = "Music"
	add_child(music)
	music.finished.connect(_loop_music.bind(music))

func _exit_tree() -> void:   # (the game closes: this node lives as long as it runs)
	EnemySkins.clear_pool()

func _get_stream(sound: String) -> AudioStream:
	if not cache.has(sound):
		var path := DIR + sound + ".wav"
		if ResourceLoader.exists(path):
			cache[sound] = load(path)
		else:
			push_warning("Missing sound: " + path)
			cache[sound] = null
	return cache[sound]

## Menu sounds stay on the screen they were made on (the rest, when hosting, is heard by
## the joined players too: net.gd)
const LOCAL_ONLY := ["pick", "name", "click", "tick", "heart", "ui_move", "ui_press", "ui_back", "ui_open", "ui_no"]

func play(sound: String, vol_db: float = 0.0, pitch: float = 1.0) -> void:
	if Net.is_host() and not Net.quiet and not sound in LOCAL_ONLY:
		Net.sound_all(sound, vol_db, pitch)
	var now := Time.get_ticks_msec()
	if now - int(last_ms.get(sound, -9999)) < int(MIN_GAP.get(sound, 0)):
		return
	var stream := _get_stream(sound)
	if stream == null:
		return
	last_ms[sound] = now
	var chosen: AudioStreamPlayer = null
	for p in pool:
		if not p.playing:
			chosen = p
			break
	if chosen == null:   # all busy: cut a different one each time, not always the first
		_steal = (_steal + 1) % pool.size()
		chosen = pool[_steal]
	chosen.stream = stream
	chosen.volume_db = vol_db + fx_db
	chosen.pitch_scale = pitch * randf_range(0.95, 1.05)
	chosen.play()

# ---------------- Music ----------------
# Real tracks (CC0, OpenGameArt; credits in music/CREDITS.txt) picked by mood:
# "title" on the title screen, "run" during a run (a playlist, next track when one
# ends), "boss" during boss rounds. Tracks crossfade. If the music folder is missing,
# the old generated sounds/music.wav loops instead.
const MUSIC := {
	"title": ["res://music/title_mossy_grotto.ogg"],
	"run": ["res://music/run_cave_theme.ogg", "res://music/run_deeper_caverns.ogg", "res://music/run_into_the_caves.ogg"],
	"boss": ["res://music/boss_cavern_and_blade.ogg"],
}
const MUSIC_BASE_DB := -6.0   # the tracks are normalized to about -16 LUFS
const FADE := 1.5
var mood := "run"
var _music_b: AudioStreamPlayer   # second player for crossfades
var _run_i := -1
var _fade: Tween

func start_music() -> void:
	set_mood(mood, true)

## Switch music mood ("title", "run", "boss"). Crossfades unless it's already playing.
func set_mood(m: String, force: bool = false) -> void:
	if Net.is_host() and not Net.quiet:   # joined players hear the boss music too
		Net.event_all("mood", [m])
	if m == mood and not force and (music.playing or not music_on):
		return
	mood = m
	if not music_on:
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
	tw.tween_property(music, "volume_db", music_db, FADE)
	if _music_b.playing:
		tw.tween_property(_music_b, "volume_db", -40.0, FADE)
		tw.chain().tween_callback(_music_b.stop)

func _next_track() -> AudioStream:
	var list: Array = MUSIC.get(mood, [])
	var path := ""
	if not list.is_empty():
		if mood == "run":
			_run_i = randi() % list.size() if _run_i < 0 else (_run_i + 1) % list.size()
			path = list[_run_i]
		else:
			path = list[0]
	if path != "" and ResourceLoader.exists(path):
		if not cache.has(path):
			cache[path] = load(path)
		return cache[path]
	return _get_stream("music")

func _loop_music(who: AudioStreamPlayer) -> void:
	if not music_on or who != music:   # a track that was fading out just ended
		return
	if mood == "run":   # playlist: next track
		var stream := _next_track()
		if stream != null:
			music.stream = stream
	music.volume_db = music_db
	music.play()

## Called by Settings. Volumes are 0..1.
func apply_settings(on: bool, music_vol: float, fx_vol: float) -> void:
	var base := MUSIC_BASE_DB if ResourceLoader.exists(MUSIC["run"][0]) else -14.0
	music_db = base + linear_to_db(maxf(music_vol, 0.001))
	fx_db = linear_to_db(maxf(fx_vol, 0.001))
	if _fade != null and _fade.is_running():   # (it would carry on to the old volume)
		_fade.kill()
		_music_b.stop()
	music.volume_db = music_db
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
