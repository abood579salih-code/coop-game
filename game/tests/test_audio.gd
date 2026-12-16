extends SceneTree
## Audio system QA (headless, with AudioDirector.force_enabled): every mapped file exists and is credited, every game
## action has an event, buses and volume settings, voice limits, cooldowns, 2D/3D de-duplication, adaptive music
## states and filter, ambience, emitters, guard and player auto-wiring, collapse countdown ticks.

var failures: int = 0

const FAKE_GAME: String = """extends Node
signal phase_changed(p: int)
var phase: int = 1
var collapse_time_left: float = 999.0
var level_name: String = "level_01"
"""
const FAKE_GUARDS: String = """extends Node
signal bark(guard_id: StringName, bark_id: StringName, line: String)
signal guard_state_changed(guard_id: StringName, state: int)
class B:
	var id: StringName = &"g1"
	var pos: Vector3 = Vector3(5, 0, 0)
var brains: Array = [B.new()]
var agents: Array = []
"""
const FAKE_BIG_GUY: String = """extends Node3D
signal wobble_changed(on: bool)
"""
const FAKE_PLAYER: String = """extends Node3D
signal knocked_out_changed(down: bool)
signal mantle_started(h: float)
signal slide_started
var body_scale: float = 1.0
"""


func check(ok: bool, msg: String) -> void:
	if not ok:
		failures += 1
		print("  FAIL: ", msg)


func _script(src: String) -> GDScript:
	var s: GDScript = GDScript.new()
	s.source_code = src
	s.reload()
	return s


func _count(id: String) -> int:
	var n: int = 0
	for e: String in AudioDirector.event_log:
		if e == id:
			n += 1
	return n


func _frames(n: int) -> void:
	for i: int in n:
		await process_frame


func _initialize() -> void:
	_files_and_credits()
	_coverage()
	await _runtime()
	# Release the director (and its music streams) so the engine exits without "resources still in use" errors.
	var d: AudioDirector = AudioDirector._instance
	if d != null and is_instance_valid(d):
		for c: Node in d.find_children("*", "AudioStreamPlayer", true, false):
			(c as AudioStreamPlayer).stop()
		for c: Node in d.find_children("*", "AudioStreamPlayer3D", true, false):
			(c as AudioStreamPlayer3D).stop()
		d.music = null
		d._streams.clear()
		d.get_parent().remove_child(d)
		d.free()
	AudioDirector._instance = null
	await create_timer(0.3).timeout # let the audio thread drop the stopped playbacks
	print("%s test_audio%s" % ["PASS" if failures == 0 else "FAIL", "" if failures == 0 else " (%d)" % failures])
	quit(1 if failures > 0 else 0)


func _files_and_credits() -> void:
	var credits: String = FileAccess.get_file_as_string("res://assets/audio/CREDITS.md")
	for f: String in AudioEvents.all_files():
		check(ResourceLoader.exists(AudioEvents.BASE + f), "mapped file exists: " + f)
		check(load(AudioEvents.BASE + f) is AudioStream, "mapped file loads as audio: " + f)
	# Every footstep id Sfx.step can build.
	for kind: String in ["concrete", "metal", "wood"]:
		for gait: String in ["walk", "run"]:
			for i: int in [1, 2, 3]:
				check(ResourceLoader.exists("res://assets/audio/footsteps/%s_%s_0%d.ogg" % [gait, kind, i]), "footstep %s %s %d" % [gait, kind, i])
		check(ResourceLoader.exists("res://assets/audio/footsteps/land_%s.ogg" % kind), "landing " + kind)
	# Every sound file on disk is credited (CC BY needs it).
	var dirs: Array = ["alarms", "ambience", "footsteps", "fusion", "guards", "interact", "movement", "music", "powers", "stingers", "ui"]
	for d: String in dirs:
		for f: String in DirAccess.get_files_at("res://assets/audio/" + d):
			if f.ends_with(".ogg") or f.ends_with(".wav"):
				check(credits.contains("`%s/%s`" % [d, f]) or credits.contains("`%s/*.ogg`" % d), "credited in CREDITS.md: %s/%s" % [d, f])


func _coverage() -> void:
	var required: Array[StringName] = [
		&"ui_click", &"ui_hover", &"ui_back", &"ui_confirm", &"ui_error", &"ui_slider", &"ping",
		&"pickup", &"canister_pickup", &"prize_grab",
		&"power_ready", &"power_denied", &"high_five", &"fusion", &"fusion_fail", &"fusion_discovered",
		&"jump", &"slide", &"mantle",
		&"guard_suspicious", &"guard_huh", &"guard_alert", &"guard_hey", &"guard_search", &"guard_all_clear", &"guard_step",
		&"alarm", &"alarm_loop", &"collapse", &"countdown_tick",
		&"door_open", &"door_close", &"lever", &"laser_zap", &"laser_hum", &"vault_open", &"revive", &"knockout",
		&"car_start", &"car_loop", &"zipline_loop", &"thud", &"win", &"lose",
		&"music_menu", &"music_stealth", &"music_chase", &"amb_museum", &"amb_hvac", &"amb_city", &"amb_vault"]
	for id: StringName in required:
		check(AudioEvents.EVENTS.has(id), "event exists: %s" % id)
	# Each power and each fusion in the data has its own sound.
	for f: String in DirAccess.get_files_at("res://powers/defs"):
		if f.ends_with(".tres"):
			check(AudioEvents.EVENTS.has(StringName("power_" + f.get_basename())), "power sound: " + f.get_basename())
	for f: String in DirAccess.get_files_at("res://fusions/defs"):
		if f.ends_with(".tres"):
			check(AudioEvents.EVENTS.has(StringName("fusion_" + f.get_basename())), "fusion sound: " + f.get_basename())
	for id: StringName in AudioEvents.EVENTS:
		var bus: StringName = (AudioEvents.EVENTS[id] as Dictionary).get("bus", &"SFX")
		check(bus in [&"SFX", &"UI", &"Voice", &"Music", &"Ambience"], "%s has a known bus" % id)
	for lvl: String in AudioEvents.LEVEL_AMBIENCE:
		for bed: Array in AudioEvents.LEVEL_AMBIENCE[lvl]:
			check(AudioEvents.EVENTS.has(bed[0]), "ambience bed exists: %s" % bed[0])


func _runtime() -> void:
	await process_frame # the root is not in the tree during _initialize
	# Fake Game autoload so phase/collapse wiring can be exercised without the real one.
	var game: Node = Node.new()
	game.set_script(_script(FAKE_GAME))
	game.name = "Game"
	root.add_child(game)
	AudioDirector.game_path = game.get_path()
	AudioDirector.force_enabled = true
	check(Sfx.available(), "force_enabled turns audio on headless")

	# Buses and the mix.
	AudioBuses.ensure()
	for bus: StringName in [&"Music", &"SFX", &"Voice", &"UI", &"Ambience"]:
		check(AudioServer.get_bus_index(bus) != -1, "bus exists: %s" % bus)
	check(AudioServer.get_bus_send(AudioServer.get_bus_index(&"Voice")) == &"SFX", "Voice sends into SFX")
	check(AudioServer.get_bus_send(AudioServer.get_bus_index(&"Music")) == &"Master", "Music sends into Master")
	check(AudioBuses.music_filter() != null, "Music bus has the tension low-pass")
	AudioBuses.ensure()
	check(AudioServer.bus_count == 6, "ensure() is idempotent (6 buses, got %d)" % AudioServer.bus_count)

	# Volumes: apply, mute at zero, persist.
	var old: Dictionary = AudioBuses.volumes.duplicate()
	AudioBuses.set_volume("music", 0.5, false)
	var mdb: float = AudioServer.get_bus_volume_db(AudioServer.get_bus_index(&"Music"))
	check(absf(mdb - (-5.0 + linear_to_db(0.25))) < 0.01, "music 50%% = base -5 dB + -12 dB (got %.2f)" % mdb)
	AudioBuses.set_volume("sfx", 0.0, false)
	check(AudioServer.is_bus_mute(AudioServer.get_bus_index(&"SFX")), "sfx 0% mutes the bus")
	AudioBuses.set_volume("ui", 0.3, true)
	AudioBuses.volumes.clear()
	AudioBuses.load_settings()
	check(is_equal_approx(AudioBuses.get_volume("ui"), 0.3), "volume saved and loaded back")
	for k: String in old:
		AudioBuses.set_volume(k, old[k], false)
	AudioBuses.save_settings()

	# Director comes up on first use.
	Sfx.play(&"ui_click")
	await _frames(3)
	var d: AudioDirector = AudioDirector.get_instance()
	check(d != null and d.is_inside_tree(), "director created under the root")
	check(_count("ui_click") == 1, "a call made before the director was ready still plays")

	# Cooldown.
	Sfx.play(&"guard_suspicious")
	Sfx.play(&"guard_suspicious")
	check(_count("guard_suspicious") == 1, "cooldown stops a double sting")
	# Unknown ids are ignored (warning only).
	Sfx.play(&"no_such_sound")

	# Voice limit: guard_step max 8 at once.
	for i: int in 12:
		Sfx.play_at(&"guard_step", Vector3(i, 0, 0))
	var steps: int = 0
	for c: Node in d.get_children():
		if c is AudioStreamPlayer3D and (c as AudioStreamPlayer3D).playing and c.get_meta(&"event", &"") == &"guard_step":
			steps += 1
	check(steps <= 8, "guard_step limited to 8 voices (got %d)" % steps)

	# 2D call + 3D twin = one sound (3D); 2D alone still plays after a frame.
	AudioDirector.event_log.clear()
	Sfx.play(&"guard_huh")
	Sfx.play_at(&"guard_huh", Vector3(3, 0, 0))
	await _frames(4)
	check(_count("guard_huh@3d") == 1 and _count("guard_huh") == 0, "2D guard_huh dropped when its 3D twin played: %s" % [AudioDirector.event_log])
	await create_timer(0.7).timeout
	Sfx.play(&"guard_hey")
	await _frames(4)
	check(_count("guard_hey") == 1, "2D guard_hey with no 3D twin plays")

	# 3D player setup.
	var p3: AudioStreamPlayer3D = d.play_at(&"door_open", Vector3(1, 2, 3))
	check(p3 != null and p3.global_position.is_equal_approx(Vector3(1, 2, 3)), "3D sound placed at its position")
	check(p3 != null and is_equal_approx(p3.max_distance, 25.0), "3D range from the event map")

	# Siren loop.
	Sfx.loop(&"alarm_loop", true)
	check(d.is_loop_playing(&"alarm_loop"), "siren loop on")
	Sfx.loop(&"alarm_loop", false)
	check(not d.is_loop_playing(&"alarm_loop"), "siren loop off")

	# Adaptive music.
	Sfx.music(&"stealth")
	await create_timer(0.3).timeout
	for i: int in 40:
		d.music.tick(0.1, 0.0, 1, 999.0)
	check(d.music.weight(&"stealth") > 0.99, "stealth fades in")
	var lpf: AudioEffectLowPassFilter = AudioBuses.music_filter()
	check(absf(lpf.cutoff_hz - AudioMusic.LPF_CALM) < 1.0, "calm stealth music is filtered (%.0f Hz)" % lpf.cutoff_hz)
	for i: int in 30:
		d.music.tick(0.1, 1.0, 1, 999.0)
	check(lpf.cutoff_hz > 19000.0, "guard tension opens the filter (%.0f Hz)" % lpf.cutoff_hz)
	Sfx.music(&"chase")
	for i: int in 8:
		d.music.tick(0.1, 1.0, 1, 999.0)
	check(d.music.weight(&"chase") > 0.99, "chase fades in within 0.5 s")
	check(d.music.weight(&"stealth") < 0.7, "stealth fading out under chase")
	for i: int in 30:
		d.music.tick(0.1, 1.0, 2, 15.0)
	check(d.music.weight(&"stealth") == 0.0 and d.music.player(&"stealth").stream_paused, "stealth paused (keeps its place)")
	check(is_equal_approx(d.music.player(&"chase").pitch_scale, 1.06), "getaway under 20 s speeds the chase up")
	d.play(&"alarm")
	check(d.music.duck_db <= -7.9, "alarm ducks the music")
	for i: int in 30:
		d.music.tick(0.1, 0.0, 1, 999.0)
	check(d.music.duck_db == 0.0, "duck recovers")
	Sfx.music(&"stealth")
	await _frames(2)
	check(not d.music.player(&"stealth").stream_paused, "stealth resumes after the chase")

	# Ambience: phase change starts the level beds; menu music fades them.
	game.emit_signal(&"phase_changed", 1)
	check(d.ambience_level() == "level_01", "CAPER phase starts level_01 ambience")
	var beds: int = 0
	for c: Node in d.get_children():
		if c is AudioStreamPlayer and (c as AudioStreamPlayer).bus == &"Ambience":
			beds += 1
	check(beds == 2, "level_01 has 2 ambience beds (got %d)" % beds)
	Sfx.music(&"menu")
	await _frames(2)
	check(d.ambience_level() == "", "menu music fades out the ambience")

	# Emitters: opt-in by meta.
	var duct: Node3D = Node3D.new()
	duct.set_meta(&"audio_loop", &"amb_hvac")
	root.add_child(duct)
	await _frames(2)
	check(duct.get_node_or_null("Audio_amb_hvac") is AudioStreamPlayer3D, "meta audio_loop attaches a 3D loop")
	Sfx.remove_emitter(duct, &"amb_hvac")

	# Guard wiring: suspicious sting, 3D voices, search / all-clear, tension.
	var guards: Node = Node.new()
	guards.set_script(_script(FAKE_GUARDS))
	d._wire_guards(guards)
	AudioDirector.event_log.clear()
	await create_timer(3.1).timeout # guard_suspicious cooldown from earlier
	guards.emit_signal(&"guard_state_changed", &"g1", 1)
	check(_count("guard_suspicious") == 1, "INVESTIGATE plays the suspicion sting")
	check(d.guard_tension() > 0.6, "INVESTIGATE raises tension")
	guards.emit_signal(&"bark", &"g1", &"huh", "")
	check(_count("guard_huh@3d") == 1, "guard 'huh' bark is 3D")
	guards.emit_signal(&"guard_state_changed", &"g1", 3)
	check(_count("guard_search@3d") == 1, "SEARCH plays radio search at the guard")
	guards.emit_signal(&"guard_state_changed", &"g1", 4)
	check(_count("guard_all_clear@3d") == 1, "RETURN after SEARCH plays all-clear")
	guards.emit_signal(&"guard_state_changed", &"g1", 0)
	check(d.guard_tension() == 0.0, "back on patrol = no tension")

	# Player wiring.
	var pl: Node3D = Node3D.new()
	pl.set_script(_script(FAKE_PLAYER))
	root.add_child(pl)
	d._wire_player(pl)
	pl.emit_signal(&"knocked_out_changed", true)
	pl.emit_signal(&"knocked_out_changed", false)
	pl.emit_signal(&"slide_started")
	pl.emit_signal(&"mantle_started", 1.0)
	check(_count("knockout@3d") == 1 and _count("revive@3d") == 1, "knock-out and revive are 3D at the player")
	check(_count("slide@3d") == 1 and _count("mantle@3d") == 1, "slide and mantle are 3D at the player")

	# The Wobble: the suit starts wobbling = tuba sting at the suit + the music sags out of tune, then recovers.
	check(AudioEvents.EVENTS.has(&"big_guy_wobble") and AudioEvents.all_files().has("stingers/wobble_tuba.ogg"), "The Wobble event maps the tuba sting")
	check(AudioMusic.wobble_pitch(0.0, 3.0) == 1.0 and AudioMusic.wobble_pitch(3.0, 3.0) == 1.0, "no wobble at rest or at its very start")
	var lowest: float = 1.0
	var highest: float = 1.0
	for i: int in 61:
		var wp: float = AudioMusic.wobble_pitch(3.0 - 3.0 * float(i) / 60.0, 3.0)
		lowest = minf(lowest, wp)
		highest = maxf(highest, wp)
	check(lowest < 0.96 and lowest > 0.92 and highest < 1.03, "the wobble sags the pitch 4 to 8 percent (min %.3f max %.3f)" % [lowest, highest])
	var bg: Node3D = Node3D.new()
	bg.set_script(_script(FAKE_BIG_GUY))
	root.add_child(bg)
	AudioDirector.event_log.clear()
	d._wire_big_guy(bg)
	bg.emit_signal(&"wobble_changed", false)
	check(_count("big_guy_wobble@3d") == 0 and d.music.wobble_left == 0.0, "wobble ending plays nothing")
	bg.emit_signal(&"wobble_changed", true)
	check(_count("big_guy_wobble@3d") == 1, "wobbling plays the tuba sting in 3D at the suit")
	check(d.music.wobble_left > 2.5 and _count("music:wobble") == 1, "the music starts to sag out of tune")
	d.music.tick(1.5, 0.0, 1, 999.0)
	check(d.music.wobble_left > 1.0 and d.music.wobble_left < 2.0, "the wobble runs down with time")
	d.music.tick(3.0, 0.0, 1, 999.0)
	check(d.music.wobble_left == 0.0, "and ends")
	bg.queue_free()
	var bg_src: String = FileAccess.get_file_as_string("res://big_guy/big_guy.gd") # BigGuy needs the autoloads, so check the hook in source
	check(bg_src.contains("signal wobble_changed(on: bool)") and bg_src.contains("wobble_changed.emit(v)"), "BigGuy emits wobble_changed when `wobbling` flips")

	# Collapse countdown: one tick per second in the last ten.
	game.set(&"phase", 2)
	AudioDirector.event_log.clear()
	for t: float in [12.0, 10.0, 9.6, 9.0, 8.4, 3.0]:
		game.set(&"collapse_time_left", t)
		await _frames(1)
		await create_timer(0.35).timeout
	check(_count("countdown_tick") == 3, "countdown ticks once per whole second: 10, 9, 3 (got %d)" % _count("countdown_tick"))
	AudioDirector.force_enabled = false
