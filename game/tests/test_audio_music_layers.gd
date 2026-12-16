extends SceneTree
## Level 1 adaptive music QA (headless, AudioDirector.force_enabled): stealth stems are bar-synced, their volume targets
## follow guards and alarms, layer changes never restart the stream, stealth hands over to the chase on lockdown / getaway
## and comes back after 8 s of calm.

var failures: int = 0

const FAKE_GAME: String = """extends Node
signal phase_changed(p: int)
signal alarm_level_changed(level: int)
var phase: int = 1
var collapse_time_left: float = 999.0
var level_name: String = "level_01"
var alarm_level: int = 0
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


func _run(m: AudioMusic, seconds: float, step: float = 0.1, phase: int = 1, left: float = 999.0) -> void:
	for i: int in int(seconds / step):
		m.tick(step, 0.0, phase, left)


func _initialize() -> void:
	await process_frame
	var game: Node = Node.new()
	game.set_script(_script(FAKE_GAME))
	game.name = "Game"
	root.add_child(game)
	AudioDirector.game_path = game.get_path()
	AudioDirector.force_enabled = true
	Sfx.music(&"")
	await process_frame
	var d: AudioDirector = AudioDirector.get_instance()
	check(d != null, "director up")
	var m: AudioMusic = d.music
	var L: AudioMusicLayers = m.layers

	# Files: four stems, same length, all mapped.
	var lens: Array[float] = []
	for l: StringName in AudioMusicLayers.LAYERS:
		var def: Dictionary = AudioEvents.get_def(AudioMusicLayers.EVENTS[l])
		check(not def.is_empty() and bool(def.get("loop", false)), "event for layer %s exists and loops" % l)
		var st: AudioStream = d.load_stream(String((def["files"] as Array)[0]), true)
		check(st != null, "stem %s loads" % l)
		if st != null:
			lens.append(st.get_length())
	check(lens.size() == 4 and absf(lens.max() - lens.min()) < 0.001, "all four stems have the same length %s" % [lens])

	# Idle stealth: base only.
	Sfx.music(&"stealth")
	await process_frame
	m.set_layer_inputs(INF, false, false, false)
	_run(m, 3.0)
	check(m.state == &"stealth" and L.weight(&"base") == 1.0, "idle: base on")
	check(L.weight(&"near") == 0.0 and L.weight(&"suspicion") == 0.0 and L.weight(&"spotted") == 0.0, "idle: no other layer")
	for l: StringName in AudioMusicLayers.LAYERS:
		check(L.player(l).playing, "stem %s is playing from the start together" % l)
	check(m.layer(&"near").volume_db <= -59.0, "idle: near is silent")
	check(m.player(&"stealth") == L.player(&"base"), "base stem is the stealth player (API compatible)")

	# Near guard: target scales with distance, fades smoothly (no jump).
	check(is_equal_approx(L.target(&"near"), 0.0), "no guard: near target 0")
	m.set_layer_inputs(20.0, false, false, false)
	check(L.target(&"near") == 0.0, "guard at 20 m: near 0")
	m.set_layer_inputs(14.0, false, false, false)
	check(L.target(&"near") < 0.01, "guard at 14 m: near just starting")
	m.set_layer_inputs(11.0, false, false, false)
	check(L.target(&"near") > 0.3 and L.target(&"near") < 0.7, "guard at 11 m: near about half (%.2f)" % L.target(&"near"))
	m.set_layer_inputs(5.0, false, false, false)
	check(L.target(&"near") == 1.0, "guard at 5 m: near full")
	var pos_before: float = L.player(&"base").get_playback_position()
	m.tick(0.1, 0.0, 1, 999.0)
	check(L.weight(&"near") < 0.2 and L.weight(&"near") > 0.0, "near fades in over ~0.8 s, not a jump (%.2f)" % L.weight(&"near"))
	_run(m, 1.0)
	check(L.weight(&"near") == 1.0, "near fully in after 1 s")
	check(m.layer(&"near").volume_db > -20.0, "near audible (%.1f dB)" % m.layer(&"near").volume_db)
	check(L.player(&"near").playing and L.player(&"base").playing, "layer change did not stop any stem")
	# No restart: playback positions only move forward, base and near stay locked.
	await create_timer(0.3).timeout
	var pos_after: float = L.player(&"base").get_playback_position()
	check(pos_after >= pos_before - 0.001 or pos_after < 0.5, "base position not rewound by a layer change (%.2f -> %.2f)" % [pos_before, pos_after])
	var dn: float = absf(L.player(&"near").get_playback_position() - pos_after)
	check(dn < 0.5 or dn > 17.0, "near and base stay in sync (diff %.3f)" % dn)

	# Suspicion: guard INVESTIGATE (state 1) via the director.
	d._guard_state = {"a/g1": 1}
	d._push_layer_inputs()
	check(L.any_suspicious, "INVESTIGATE guard => suspicious input")
	_run(m, 2.0)
	check(L.weight(&"suspicion") == 1.0 and L.weight(&"spotted") == 0.0, "suspicion layer in, spotted not")
	d._guard_state = {"a/g1": 3}
	d._push_layer_inputs()
	check(L.any_suspicious, "SEARCH guard => suspicious input")
	d._guard_state = {"a/g1": 0}
	game.set(&"alarm_level", 1)
	d._push_layer_inputs()
	check(L.any_suspicious and not L.lockdown, "alarm level 1 => suspicious, no lockdown")
	check(m.state == &"stealth", "alarm 1 keeps stealth state")
	game.set(&"alarm_level", 0)
	d._push_layer_inputs()
	_run(m, 2.0)
	check(L.weight(&"suspicion") == 0.0, "suspicion fades out after the guard calms down")
	check(m.layer(&"suspicion").volume_db <= -59.0, "suspicion silent again")

	# Spotted: a guard in CHASE, no lockdown.
	d._guard_state = {"a/g1": 2}
	d._push_layer_inputs()
	check(L.any_chase and not L.lockdown, "CHASE guard => chase input, no lockdown")
	m.tick(0.1, 0.0, 1, 999.0)
	check(L.target(&"spotted") == 1.0, "spotted swell at full")
	_run(m, 1.5)
	check(L.weight(&"spotted") == 1.0, "spotted fully in")
	_run(m, 5.0)
	check(is_equal_approx(L.target(&"spotted"), AudioMusicLayers.SPOTTED_BED), "swell settles to a low bed")
	check(m.state == &"stealth", "a chasing guard alone does not leave stealth")

	# Lockdown: alarm 2 -> chase handover.
	game.set(&"alarm_level", 2)
	d._push_layer_inputs()
	check(L.lockdown and L.target(&"spotted") == 0.0, "lockdown input; spotted layer gives way")
	var stealth_pos: float = L.player(&"base").get_playback_position()
	Sfx.music(&"chase") # what Game._pick_music does for alarm >= 2
	await process_frame
	check(m.state == &"chase", "lockdown: chase state")
	m.tick(0.6, 0.0, 1, 999.0)
	check(m.weight(&"stealth") < 0.6 and m.weight(&"stealth") > 0.3, "stealth fades out over ~1.2 s (%.2f)" % m.weight(&"stealth"))
	check(m.weight(&"chase") == 1.0, "chase in within 0.5 s (%.2f)" % m.weight(&"chase"))
	_run(m, 1.5)
	check(m.weight(&"stealth") == 0.0, "stealth gone after 1.2 s")
	check(L.player(&"base").stream_paused and L.player(&"near").stream_paused, "stealth stems paused together")
	check(m.player(&"chase").playing, "chase playing")
	_run(m, 1.0, 0.1, 2, 10.0)
	check(is_equal_approx(m.player(&"chase").pitch_scale, 1.06), "getaway speed-up under 20 s still applies")

	# Recovery: Game says stealth again; chase holds until 8 s of calm.
	game.set(&"alarm_level", 0)
	d._guard_state = {"a/g1": 4}
	d._push_layer_inputs()
	Sfx.music(&"stealth")
	await process_frame
	check(m.state == &"chase", "alarm dropped: chase is held for the calm-down")
	_run(m, 6.0)
	check(m.state == &"chase", "still chase after 6 s of calm")
	d._guard_state = {"a/g1": 1} # someone gets suspicious again: timer restarts
	d._push_layer_inputs()
	_run(m, 3.0)
	d._guard_state = {"a/g1": 0}
	d._push_layer_inputs()
	_run(m, 7.0)
	check(m.state == &"chase", "calm timer restarted after the interruption")
	_run(m, 1.5)
	check(m.state == &"stealth", "after 8 s of RETURN / PATROL the stealth stems are back")
	check(L.weight(&"near") == 0.0 and L.weight(&"suspicion") == 0.0 and L.weight(&"spotted") == 0.0, "back at base only")
	for l: StringName in AudioMusicLayers.LAYERS:
		check(L.player(l).playing and not L.player(l).stream_paused, "stem %s restarted together" % l)
	_run(m, 3.0)
	check(m.weight(&"chase") == 0.0 and L.weight(&"base") == 1.0, "chase out, base in")

	# Alarm back up during recovery wait cancels it.
	Sfx.music(&"chase")
	m._lockdown_seen = true
	await process_frame
	Sfx.music(&"stealth")
	check(m._recover_pending, "recovery pending")
	Sfx.music(&"chase")
	check(not m._recover_pending, "chase again cancels the pending return")

	# Getaway phase also drives the lockdown input.
	game.set(&"phase", 2)
	d._guard_state = {}
	d._push_layer_inputs()
	check(L.lockdown, "phase GETAWAY => lockdown input")
	game.set(&"phase", 1)

	# Win / lose: music silenced fast, once, before the stinger.
	Sfx.music(&"stealth")
	m._recover_pending = false
	m.state = &"chase"
	Sfx.music(&"")
	_run(m, 0.7)
	check(m.state == &"" and m.weight(&"chase") == 0.0 and m.weight(&"stealth") == 0.0, "music silenced within ~0.6 s for win / lose")

	# Vault-door drop: stems to near silence + low-pass, hold, creep back (rung 5, LEVEL_01_MOMENTS A2).
	check(is_equal_approx(AudioMusic.vault_drop_db(-1.0), 0.0) and is_equal_approx(AudioMusic.vault_drop_db(AudioMusic.VAULT_TOTAL_S), 0.0), "vault drop curve is 0 dB outside the drop")
	check(AudioMusic.vault_drop_db(AudioMusic.VAULT_DOWN_S + 1.0) <= -39.0, "vault drop holds near silence (%.1f dB)" % AudioMusic.vault_drop_db(1.0))
	check(is_equal_approx(AudioMusic.vault_drop_db(AudioMusic.VAULT_DOWN_S + AudioMusic.VAULT_HOLD_S + AudioMusic.VAULT_BACK_S), AudioMusic.VAULT_CREEP_DB), "vault drop creeps back at -6 dB")
	Sfx.music(&"stealth")
	m.set_layer_inputs(5.0, true, false, false)
	_run(m, 3.0)
	var calm_db: float = m.player(&"stealth").volume_db
	check(m.vault_t < 0.0, "no vault drop before the door opens")
	d.play_at(&"vault_open", Vector3.ZERO) # what CodeKeypad._unlock does on every peer
	check(m.vault_t >= 0.0, "the vault_open sound starts the drop")
	_run(m, 0.6)
	check(m.player(&"stealth").volume_db < calm_db - 30.0, "base is near silent 0.6 s into the drop (%.1f dB vs %.1f)" % [m.player(&"stealth").volume_db, calm_db])
	check(m.layer(&"near").volume_db < -30.0 and m.layer(&"suspicion").volume_db < -30.0, "near and suspicion ride the drop down")
	var lpf: AudioEffectLowPassFilter = AudioBuses.music_filter()
	check(lpf != null and lpf.cutoff_hz <= 800.0, "Music-bus low-pass closes for the hush (%.0f Hz)" % lpf.cutoff_hz)
	check(L.player(&"base").playing and L.player(&"near").playing, "the stems keep playing (only the volume drops)")
	_run(m, 4.0)
	check(m.player(&"stealth").volume_db < calm_db - 30.0, "still hushed 4.6 s in")
	_run(m, 3.0)
	check(m.player(&"stealth").volume_db > calm_db - 12.0, "creeping back 7.6 s in (%.1f dB)" % m.player(&"stealth").volume_db)
	d.vault_opened()
	check(m.vault_t > 7.0, "a second vault_opened during the drop does not restart it")
	_run(m, 5.0)
	check(m.vault_t < 0.0 and absf(m.player(&"stealth").volume_db - calm_db) < 0.5, "drop over, level back (%.1f dB)" % m.player(&"stealth").volume_db)
	check(lpf.cutoff_hz > 7000.0, "low-pass open again (%.0f Hz)" % lpf.cutoff_hz)

	# Collector sting at lockdown (rung 5): once, ducks the music for a few seconds.
	check(AudioEvents.has(&"sting_collector"), "sting_collector event exists")
	AudioDirector.event_log.clear()
	d._on_alarm_level(1)
	check(not AudioDirector.event_log.has("sting_collector"), "alarm 1 has no Collector sting")
	d._on_alarm_level(2)
	check(AudioDirector.event_log.has("sting_collector"), "alarm 2 plays the Collector sting")
	check(m.duck_db <= -5.9, "music ducked under the sting (%.1f dB)" % m.duck_db)
	_run(m, 3.0)
	check(m.duck_db <= -5.9, "duck held 3 s in (%.1f dB)" % m.duck_db)
	_run(m, 4.0)
	check(m.duck_db > -5.9, "duck released after the sting (%.1f dB)" % m.duck_db)
	AudioDirector.event_log.clear()
	d._on_alarm_level(2)
	check(not AudioDirector.event_log.has("sting_collector"), "no second sting while the alarm stays at 2")
	d._on_alarm_level(0)
	game.set(&"phase", 2)
	d._on_alarm_level(2)
	check(not AudioDirector.event_log.has("sting_collector"), "no Collector sting once the prize is lifted")
	game.set(&"phase", 1)
	d._on_alarm_level(0)

	# Prize lifted (rung 6): ost_collapse takes over after half a second of muffled quiet.
	check(AudioEvents.has(&"music_collapse"), "music_collapse event exists")
	check(is_equal_approx(AudioMusic.collapse_pitch(30.0), 1.0) and is_equal_approx(AudioMusic.collapse_pitch(10.0), 1.03) and is_equal_approx(AudioMusic.collapse_pitch(0.0), 1.0), "collapse speeds up 3% only in the last 10 s")
	Sfx.music(&"stealth")
	_run(m, 1.0)
	d.vault_opened()
	game.set(&"phase", 2)
	Sfx.music(&"chase") # what Game._pick_music asks for on GETAWAY
	await process_frame
	check(m.state == &"collapse", "GETAWAY maps the chase request to the collapse state")
	check(m.vault_t < 0.0, "the lift cancels the vault drop")
	m.tick(0.1, 0.0, 2, 48.0)
	check(not m.player(&"collapse").playing, "collapse loop waits for the lift's half second of quiet")
	check(lpf.cutoff_hz <= 800.0, "muffled during the quiet (%.0f Hz)" % lpf.cutoff_hz)
	_run(m, 0.6, 0.1, 2, 48.0)
	check(m.player(&"collapse").playing and m.player(&"collapse").bus == &"Music", "ost_collapse playing on the Music bus")
	check(m.weight(&"collapse") == 1.0, "collapse faded in")
	check(is_equal_approx(m.player(&"collapse").pitch_scale, 1.0), "collapse at full speed early in the clock")
	_run(m, 1.5, 0.1, 2, 47.0)
	check(m.weight(&"stealth") == 0.0 and L.player(&"base").stream_paused, "stealth stems gone under the collapse")
	check(lpf.cutoff_hz > 7000.0, "low-pass open again for the collapse (%.0f Hz)" % lpf.cutoff_hz)
	_run(m, 0.2, 0.1, 2, 9.0)
	check(is_equal_approx(m.player(&"collapse").pitch_scale, 1.03), "collapse 3% faster for the last 10 s")
	d.prize_taken()
	check(m.state == &"collapse", "prize_taken twice is harmless")
	game.set(&"phase", 1)
	Sfx.music(&"")
	_run(m, 1.0)

	# Menu <-> stealth resume keeps the stems paused and resumed together.
	Sfx.music(&"stealth")
	_run(m, 3.0)
	Sfx.music(&"menu")
	_run(m, 3.0)
	check(L.player(&"near").stream_paused == L.player(&"base").stream_paused, "stems pause together")
	Sfx.music(&"stealth")
	check(not L.player(&"base").stream_paused and not L.player(&"near").stream_paused, "stems resume together")

	# Ending-card cues map to existing files; "silence" plays nothing.
	for cue: String in ["party_waltz", "silence", "sting_beret", "coin_clink", "theme_soft_piano", "city_roar", "sting_encore", "slow_clap", "theme_full_band"]:
		check(AudioEvents.CUE_EVENTS.has(cue), "cue %s is mapped" % cue)
		var ev: StringName = AudioEvents.CUE_EVENTS.get(cue, &"")
		check(ev == &"" or AudioEvents.has(ev), "cue %s event exists" % cue)
	check(d.play_cue("silence") == null and m.state == &"", "silence cue plays nothing and stops the heist music")
	var cp: AudioStreamPlayer = d.play_cue("theme_full_band")
	check(cp != null and cp.playing and cp.bus == &"Music", "full band cue plays on the Music bus")
	d.play_cue("silence")
	check(not cp.playing, "silence cue stops the previous cue")

	# Cleanup like test_audio.
	for c: Node in d.find_children("*", "AudioStreamPlayer", true, false):
		(c as AudioStreamPlayer).stop()
		(c as AudioStreamPlayer).stream = null
	d.music.layers = null
	m = null
	L = null
	d.music = null
	d._cue_player = null
	d._guard_state.clear()
	d._streams.clear()
	d.get_parent().remove_child(d)
	d.free()
	AudioDirector._instance = null
	root.remove_child(game)
	game.free()
	AudioDirector.force_enabled = false
	if failures == 0:
		print("PASS test_audio_music_layers (all checks passed)")
		call_deferred("quit", 0) # after the locals (streams) are released, so no leak ERROR at exit
	else:
		print("AUDIO MUSIC LAYERS: %d FAILED" % failures)
		quit(1)
