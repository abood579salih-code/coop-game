class_name AudioDirector
extends Node
## The one node that makes every sound. Created on first use under the scene root (no autoload needed); game code talks
## to it through the static Sfx API (core/sfx.gd). It:
##   - plays events from AudioEvents (2D pool + 3D pool, random file and pitch, cooldowns, voice limits, music ducking);
##   - runs adaptive music: menu / stealth / chase with cross-fades, a tension filter that opens as guards get suspicious,
##     and a faster chase when the collapse timer runs low (AudioMusic below);
##   - runs level ambience beds and attaches 3D loops to laser grids, the vault and any node with meta "audio_loop";
##   - listens to the game on its own (Game autoload, Player and GuardManager signals) for guard voices in 3D, guard
##     footsteps, suspicion stings, knock-out / revive / mantle / slide, and the last-ten-seconds countdown ticks.
## Silent and nearly free in a headless run unless a test sets AudioDirector.force_enabled.

const POOL_2D: int = 16
const POOL_3D: int = 24
const PREFER_3D_WINDOW_MS: int = 250
const GUARD_STRIDE: float = 0.85     ## metres a guard walks per footstep
const GUARD_STEP_HEAR: float = 22.0  ## guard footsteps further than this from the camera are skipped
const LOG_SIZE: int = 128

static var force_enabled: bool = false
## Where the Game autoload lives (tests point this at a stand-in).
static var game_path: NodePath = ^"/root/Game"
## Recent events as "id" (2D) or "id@3d" strings, newest last. Used by tests and the debug overlay.
static var event_log: PackedStringArray = PackedStringArray()
static var _instance: AudioDirector

var music: AudioMusic
var _pool2d: Array[AudioStreamPlayer] = []
var _pool3d: Array[AudioStreamPlayer3D] = []
var _streams: Dictionary = {}       # path -> AudioStream
var _last_play: Dictionary = {}     # id -> msec
var _last_3d: Dictionary = {}       # id -> msec
var _last_file: Dictionary = {}     # id -> index
var _pending2d: Array = []          # [id, db, pitch, msec]
var _queued: Array = []             # calls made before the node entered the tree
var _loops: Dictionary = {}         # id -> AudioStreamPlayer (2D loops: siren)
var _follow: Dictionary = {}        # AudioStreamPlayer3D -> Node3D it tracks
var _amb_players: Array[AudioStreamPlayer] = []
var _amb_level: String = ""
var _managers: Array[Node] = []
var _cue_player: AudioStreamPlayer
var _guard_state: Dictionary = {}   # "<mgr id>/<guard id>" -> state int
var _guard_steps: Dictionary = {}   # agent instance id -> [last pos, distance walked]
var _last_tick_second: int = -1
var _alarm_seen: int = 0            ## last alarm level heard, so the lockdown sting plays once per rise


static func enabled() -> bool:
	return force_enabled or DisplayServer.get_name() != "headless"


## The director, created on first call. Null in a headless run without force_enabled.
static func get_instance() -> AudioDirector:
	if _instance != null and is_instance_valid(_instance):
		return _instance
	if not enabled():
		return null
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return null
	AudioBuses.ensure()
	_instance = AudioDirector.new()
	_instance.name = "AudioDirector"
	tree.root.add_child.call_deferred(_instance)
	return _instance


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS # menus pause the tree; music and UI clicks must keep going
	for i: int in POOL_2D:
		var p: AudioStreamPlayer = AudioStreamPlayer.new()
		add_child(p)
		_pool2d.append(p)
	for i: int in POOL_3D:
		var p3: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
		p3.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		p3.attenuation_filter_cutoff_hz = 6000.0 # far sounds get duller
		p3.attenuation_filter_db = -12.0
		p3.max_db = 3.0
		p3.panning_strength = 1.0
		add_child(p3)
		_pool3d.append(p3)
	music = AudioMusic.new(self)


func _ready() -> void:
	get_tree().node_added.connect(_on_node_added)
	var game: Node = get_node_or_null(game_path)
	if game != null:
		game.connect(&"phase_changed", _on_phase)
		if game.has_signal(&"alarm_level_changed"):
			game.connect(&"alarm_level_changed", _on_alarm_level)
	# Anything already in the scene (the director can be created after the level loaded).
	_scan(get_tree().root)
	for call: Callable in _queued:
		call.call()
	_queued.clear()


func _scan(n: Node) -> void:
	_on_node_added(n)
	for c: Node in n.get_children():
		_scan(c)


# --- playing events ---------------------------------------------------------------------------------------------

## Plays `id` without position. Returns the player used, or null (unknown id, cooldown, or held for a 3D twin).
func play(id: StringName, volume_db: float = 0.0, pitch: float = 1.0) -> AudioStreamPlayer:
	if not is_inside_tree():
		_queued.append(play.bind(id, volume_db, pitch))
		return null
	var def: Dictionary = AudioEvents.get_def(id)
	if def.is_empty():
		push_warning("AudioDirector: unknown sound event %s" % id)
		return null
	if def.get("prefer_3d", false):
		_pending2d.append([id, volume_db, pitch, Time.get_ticks_msec()])
		return null
	return _play_2d(id, def, volume_db, pitch)


## Plays `id` at a world position (and keeps it on `follow` if given, e.g. a moving teammate).
func play_at(id: StringName, pos: Vector3, volume_db: float = 0.0, pitch: float = 1.0, follow: Node3D = null) -> AudioStreamPlayer3D:
	if not is_inside_tree():
		_queued.append(play_at.bind(id, pos, volume_db, pitch, follow))
		return null
	var def: Dictionary = AudioEvents.get_def(id)
	if def.is_empty():
		push_warning("AudioDirector: unknown sound event %s" % id)
		return null
	if not _cooldown_ok(id, def):
		return null
	var stream: AudioStream = _pick_stream(id, def)
	if stream == null:
		return null
	if id == &"vault_open":
		vault_opened()
	var p: AudioStreamPlayer3D = _grab_3d(id, int(def.get("max", 4)))
	var rng: float = float(def.get("range", 30.0))
	p.stream = stream
	p.bus = def.get("bus", &"SFX")
	p.volume_db = float(def.get("db", 0.0)) + volume_db
	p.pitch_scale = pitch * _rand_pitch(def)
	p.max_distance = rng
	p.unit_size = rng / 16.0 # about -24 dB at max_distance, so the hard cut-off is inaudible
	p.global_position = pos
	p.set_meta(&"event", id)
	p.set_meta(&"started", Time.get_ticks_msec())
	if follow != null:
		_follow[p] = follow
	else:
		_follow.erase(p)
	p.play()
	_note(id, def, true)
	return p


func _play_2d(id: StringName, def: Dictionary, volume_db: float, pitch: float) -> AudioStreamPlayer:
	if not _cooldown_ok(id, def):
		return null
	var stream: AudioStream = _pick_stream(id, def)
	if stream == null:
		return null
	var p: AudioStreamPlayer = _grab_2d(id, int(def.get("max", 4)))
	p.stream = stream
	p.bus = def.get("bus", &"SFX")
	p.volume_db = float(def.get("db", 0.0)) + volume_db
	p.pitch_scale = pitch * _rand_pitch(def)
	p.set_meta(&"event", id)
	p.set_meta(&"started", Time.get_ticks_msec())
	p.play()
	_note(id, def, false)
	return p


func _cooldown_ok(id: StringName, def: Dictionary) -> bool:
	var now: int = Time.get_ticks_msec()
	var cd: int = int(float(def.get("cooldown", 0.03)) * 1000.0)
	if cd > 0 and now - int(_last_play.get(id, -1000000)) < cd:
		return false
	_last_play[id] = now
	return true


func _note(id: StringName, def: Dictionary, is_3d: bool) -> void:
	if is_3d:
		_last_3d[id] = Time.get_ticks_msec()
	if def.has("duck"):
		music.duck(float(def["duck"]))
	event_log.append(String(id) + ("@3d" if is_3d else ""))
	if event_log.size() > LOG_SIZE:
		event_log = event_log.slice(event_log.size() - LOG_SIZE)


func _rand_pitch(def: Dictionary) -> float:
	var r: Array = def.get("pitch", [1.0, 1.0])
	return randf_range(float(r[0]), float(r[1]))


## A random file of the event, never the same one twice running.
func _pick_stream(id: StringName, def: Dictionary) -> AudioStream:
	var files: Array = def.get("files", [])
	if files.is_empty():
		return null
	var i: int = 0
	if files.size() > 1:
		i = randi() % files.size()
		if i == int(_last_file.get(id, -1)):
			i = (i + 1) % files.size()
	_last_file[id] = i
	return load_stream(String(files[i]), bool(def.get("loop", false)))


func load_stream(file: String, looped: bool = false) -> AudioStream:
	var key: String = file + ("#loop" if looped else "")
	if _streams.has(key):
		return _streams[key]
	var path: String = AudioEvents.BASE + file
	var stream: AudioStream = null
	if ResourceLoader.exists(path):
		stream = load(path) as AudioStream
		if looped and stream is AudioStreamOggVorbis:
			stream = (stream as AudioStreamOggVorbis).duplicate()
			(stream as AudioStreamOggVorbis).loop = true
	else:
		push_warning("AudioDirector: missing %s" % path)
	_streams[key] = stream
	return stream


# Free player, else cut the oldest copy of this event if it is at its limit, else cut the oldest player.
func _grab_2d(id: StringName, limit: int) -> AudioStreamPlayer:
	return _grab(_pool2d, id, limit) as AudioStreamPlayer


func _grab_3d(id: StringName, limit: int) -> AudioStreamPlayer3D:
	return _grab(_pool3d, id, limit) as AudioStreamPlayer3D


func _grab(pool: Array, id: StringName, limit: int) -> Node:
	var same: Array = []
	var free: Node = null
	var oldest: Node = null
	for p: Node in pool:
		var playing: bool = p.get(&"playing")
		if not playing:
			if free == null:
				free = p
			continue
		if p.get_meta(&"event", &"") == id:
			same.append(p)
		if oldest == null or int(p.get_meta(&"started", 0)) < int(oldest.get_meta(&"started", 0)):
			oldest = p
	if same.size() >= limit:
		var o: Node = same[0]
		for s: Node in same:
			if int(s.get_meta(&"started", 0)) < int(o.get_meta(&"started", 0)):
				o = s
		o.call(&"stop")
		return o
	if free != null:
		return free
	oldest.call(&"stop")
	return oldest


# --- loops, emitters, ambience ------------------------------------------------------------------------------------

## Adaptive music state (see AudioMusic); going to the menu also fades out the level ambience.
func set_music(which: StringName) -> void:
	if not is_inside_tree():
		_queued.append(set_music.bind(which))
		return
	if which == &"chase" and int(_game_value(&"phase", 1)) == 2:
		which = &"collapse" # the getaway has its own loop (ost_collapse); Game._pick_music still asks for chase
	music.set_state(which)
	if which == &"menu":
		set_ambience("")


## An ending-card music cue (EndingCards.music_cue). The heist music is already silent after a win / loss; a new cue
## replaces the one still playing. "silence" (and any unknown id) plays nothing. Returns the player or null.
func play_cue(cue_id: String) -> AudioStreamPlayer:
	if _cue_player != null and is_instance_valid(_cue_player) and _cue_player.playing:
		_cue_player.stop()
	_cue_player = null
	set_music(&"")
	var ev: StringName = AudioEvents.CUE_EVENTS.get(cue_id, &"")
	if ev == &"":
		return null
	_cue_player = play(ev)
	return _cue_player


## Hook for the vault door: the stealth stems duck to near silence behind a low-pass for about 11 s, then come back
## (LEVEL_01_MOMENTS A2). Called automatically when the `vault_open` sound plays (CodeKeypad._unlock does that on every
## peer); call it yourself from a different vault door.
func vault_opened() -> void:
	music.vault_drop()


## Hook for the prize lift: starts the collapse loop (ost_collapse) after half a second of muffled silence. Called
## automatically on Game.phase_changed(GETAWAY), which VaultPrize.interact() sets on the grab; public so a level that
## lifts its centerpiece some other way can call it.
func prize_taken() -> void:
	music.set_state(&"collapse")


## Starts or stops a 2D loop event (the lockdown siren).
func set_loop(id: StringName, on: bool) -> void:
	if not is_inside_tree():
		_queued.append(set_loop.bind(id, on))
		return
	var p: AudioStreamPlayer = _loops.get(id) as AudioStreamPlayer
	if not on:
		if p != null:
			p.stop()
		return
	if p != null and p.playing:
		return
	var def: Dictionary = AudioEvents.get_def(id)
	if def.is_empty():
		return
	if p == null:
		p = AudioStreamPlayer.new()
		add_child(p)
		_loops[id] = p
	p.stream = load_stream(String((def["files"] as Array)[0]), true)
	p.bus = def.get("bus", &"SFX")
	p.volume_db = float(def.get("db", 0.0))
	p.play()
	event_log.append(String(id) + "@loop")


func is_loop_playing(id: StringName) -> bool:
	var p: AudioStreamPlayer = _loops.get(id) as AudioStreamPlayer
	return p != null and p.playing


## Attaches a looping 3D sound of event `id` to `node` (child "Audio_<id>"); returns it. Idempotent.
func emitter(node: Node3D, id: StringName, volume_db: float = 0.0) -> AudioStreamPlayer3D:
	var nm: String = "Audio_%s" % id
	var existing: AudioStreamPlayer3D = node.get_node_or_null(nm) as AudioStreamPlayer3D
	if existing != null:
		return existing
	var def: Dictionary = AudioEvents.get_def(id)
	if def.is_empty():
		push_warning("AudioDirector: unknown emitter event %s" % id)
		return null
	var p: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
	p.name = nm
	p.stream = load_stream(String((def["files"] as Array)[0]), true)
	p.bus = def.get("bus", &"SFX")
	p.volume_db = float(def.get("db", 0.0)) + volume_db
	var rng: float = float(def.get("range", 15.0))
	p.max_distance = rng
	p.unit_size = rng / 16.0
	p.attenuation_filter_cutoff_hz = 6000.0
	p.autoplay = true
	node.add_child(p)
	event_log.append(String(id) + "@emitter")
	return p


func remove_emitter(node: Node3D, id: StringName) -> void:
	var p: Node = node.get_node_or_null("Audio_%s" % id)
	if p != null:
		p.queue_free()


## Starts the ambience beds for `level` (keys of AudioEvents.LEVEL_AMBIENCE, unknown = default); "" fades them out.
func set_ambience(level: String) -> void:
	if not is_inside_tree():
		_queued.append(set_ambience.bind(level))
		return
	if level == _amb_level:
		return
	_amb_level = level
	_sync_rooms(level)
	for p: AudioStreamPlayer in _amb_players:
		var t: Tween = create_tween()
		t.tween_property(p, "volume_db", -60.0, 1.5)
		t.tween_callback(p.queue_free)
	_amb_players.clear()
	if level == "":
		return
	var beds: Array = AudioEvents.LEVEL_AMBIENCE.get(level, AudioEvents.LEVEL_AMBIENCE["default"])
	for bed: Array in beds:
		var def: Dictionary = AudioEvents.get_def(bed[0])
		var p: AudioStreamPlayer = AudioStreamPlayer.new()
		p.stream = load_stream(String((def["files"] as Array)[0]), true)
		p.bus = &"Ambience"
		p.volume_db = -60.0
		add_child(p)
		p.play(randf() * 10.0) # start the beds at different points so they never phase against each other
		var base_db: float = float(def.get("db", 0.0)) + float(bed[1])
		p.set_meta(&"bed", bed[0])
		p.set_meta(&"base_db", base_db)
		var t2: Tween = p.create_tween() # (dies with the bed) fades to base + the room trim AudioRooms may have set (level_01)
		t2.tween_method(func(k: float) -> void:
			if is_instance_valid(p):
				p.volume_db = lerpf(-60.0, base_db + float(p.get_meta(&"trim_db", 0.0)), k), 0.0, 1.0, 2.5)
		t2.tween_callback(func() -> void:
			if is_instance_valid(p):
				p.set_meta(&"faded", true))
		_amb_players.append(p)
	event_log.append("ambience:" + level)


## The level's 2D ambience bed players (meta "bed" = event id, "base_db", "trim_db", "faded"), for AudioRooms.
func amb_beds() -> Array[AudioStreamPlayer]:
	return _amb_players


## Level 1 only: the room acoustics node (AudioRooms) lives exactly as long as the level_01 ambience.
func _sync_rooms(level: String) -> void:
	var rooms: Node = get_node_or_null("AudioRooms")
	if level == "level_01" and rooms == null:
		add_child(AudioRooms.new())
	elif level != "level_01" and rooms != null:
		rooms.name = "AudioRooms_gone" # free the name now, the node leaves at the end of the frame
		rooms.queue_free()


func ambience_level() -> String:
	return _amb_level


# --- automatic wiring ---------------------------------------------------------------------------------------------

func _on_node_added(n: Node) -> void:
	var cls: StringName = _class_of(n)
	if cls == &"Player":
		_wire_player(n)
	elif cls == &"GuardManager":
		_wire_guards(n)
	elif cls == &"BigGuy":
		_wire_big_guy(n)
	var auto: StringName = AudioEvents.AUTO_EMITTERS.get(cls, &"")
	if n.has_meta(&"audio_loop"):
		auto = n.get_meta(&"audio_loop")
	if auto != &"" and n is Node3D:
		emitter.call_deferred(n, auto)


static func _class_of(n: Node) -> StringName:
	var s: Script = n.get_script() as Script
	while s != null:
		var g: StringName = s.get_global_name()
		if g != &"":
			return g
		s = s.get_base_script()
	return &""


## The Wobble: when the suit starts to wobble, an out-of-tune tuba sting at the suit (everyone hears where) and the stealth
## music sags out of tune for a few seconds (AudioMusic.wobble).
func _wire_big_guy(bg: Node) -> void:
	if bg.has_meta(&"_audio_wired"):
		return
	bg.set_meta(&"_audio_wired", true)
	var n3: Node3D = bg as Node3D
	bg.connect(&"wobble_changed", func(on: bool) -> void:
		if not on or not is_instance_valid(n3):
			return
		if n3.is_inside_tree():
			play_at(&"big_guy_wobble", n3.global_position, 0.0, 1.0, n3)
		music.wobble(AudioMusic.WOBBLE_SECONDS))


func _wire_player(p: Node) -> void:
	if p.has_meta(&"_audio_wired"):
		return
	p.set_meta(&"_audio_wired", true)
	var n3: Node3D = p as Node3D
	p.connect(&"knocked_out_changed", func(down: bool) -> void:
		if is_instance_valid(n3) and n3.is_inside_tree():
			play_at(&"knockout" if down else &"revive", n3.global_position, 0.0, 1.0, n3))
	p.connect(&"mantle_started", func(_h: float) -> void:
		if is_instance_valid(n3):
			play_at(&"mantle", n3.global_position, 0.0, _scale_pitch(n3), n3))
	p.connect(&"slide_started", func() -> void:
		if is_instance_valid(n3):
			play_at(&"slide", n3.global_position, 0.0, _scale_pitch(n3), n3))


## Shrunk heroes sound higher, Grown ones lower (same curve as footsteps).
static func _scale_pitch(p: Node) -> float:
	var sc: float = float(p.get(&"body_scale")) if p.get(&"body_scale") != null else 1.0
	return clampf(pow(maxf(sc, 0.2), -0.4), 0.6, 1.5)


func _wire_guards(m: Node) -> void:
	if _managers.has(m):
		return
	_managers.append(m)
	m.connect(&"bark", _on_guard_bark.bind(m))
	m.connect(&"guard_state_changed", _on_guard_state.bind(m))
	m.tree_exiting.connect(func() -> void:
		_managers.erase(m)
		for k: String in _guard_state.keys():
			if k.begins_with(str(m.get_instance_id()) + "/"):
				_guard_state.erase(k))


func guard_position(m: Node, guard_id: StringName) -> Vector3:
	var brains: Array = m.get(&"brains")
	var agents: Array = m.get(&"agents")
	for i: int in brains.size():
		if brains[i].id == guard_id:
			if i < agents.size() and is_instance_valid(agents[i]) and (agents[i] as Node3D).is_inside_tree():
				return (agents[i] as Node3D).global_position
			return brains[i].pos
	return Vector3.ZERO


func _on_guard_bark(guard_id: StringName, bark_id: StringName, _line: String, m: Node) -> void:
	var id: String = String(bark_id)
	var pos: Vector3 = guard_position(m, guard_id) + Vector3.UP * 1.6
	if id.begins_with("spotted") or id == "caught":
		play_at(&"guard_hey", pos)
	elif id in ["huh", "heard", "heard_noise", "lure", "lure_snack", "lure_door"]:
		play_at(&"guard_huh", pos)
	elif id.begins_with("search") or id.begins_with("lost"):
		play_at(&"guard_search", pos)


# GuardBrain.State: PATROL, INVESTIGATE, CHASE, SEARCH, RETURN, STUNNED
func _on_guard_state(guard_id: StringName, state: int, m: Node) -> void:
	var key: String = "%d/%s" % [m.get_instance_id(), guard_id]
	var prev: int = int(_guard_state.get(key, 0))
	_guard_state[key] = state
	var pos: Vector3 = guard_position(m, guard_id) + Vector3.UP * 1.6
	match state:
		1: # INVESTIGATE: the "hm?" sting tells every player someone is onto them
			play(&"guard_suspicious")
		2: # CHASE: radio click as they call it in
			play_at(&"guard_radio", pos)
		3: # SEARCH
			play_at(&"guard_search", pos)
		4: # RETURN: gave up
			if prev == 3 or prev == 1:
				play_at(&"guard_all_clear", pos)


## 0 (all calm) .. 1 (someone is chasing). Drives the music filter.
func guard_tension() -> float:
	var t: float = 0.0
	for s: int in _guard_state.values():
		match s:
			1: t = maxf(t, 0.65)
			3: t = maxf(t, 0.5)
			2: t = 1.0
	return t


## Facts for the stealth stems (AudioMusicLayers): closest guard to the listener, anyone suspicious / chasing, lockdown.
func _push_layer_inputs() -> void:
	var susp: bool = int(_game_value(&"alarm_level", 0)) == 1
	var chase: bool = false
	for st: int in _guard_state.values():
		match st:
			1, 3: susp = true
			2: chase = true
	var lock: bool = int(_game_value(&"alarm_level", 0)) >= 2 or int(_game_value(&"phase", 1)) == 2
	music.set_layer_inputs(nearest_guard_distance(), susp, chase, lock)


## Metres from the listener (camera) to the closest guard; INF with no guards or no camera.
func nearest_guard_distance() -> float:
	var ear: Variant = _listener()
	var best: float = INF
	if ear == null:
		return best
	for m: Node in _managers:
		for a: Variant in m.get(&"agents"):
			var agent: Node3D = a as Node3D
			if agent != null and is_instance_valid(agent) and agent.is_inside_tree():
				best = minf(best, agent.global_position.distance_to(ear))
	return best


## Alarm level 2 (lockdown) while the heist is still quiet: the Collector sting plays once over the chase hand-over and
## the music ducks 6 dB under it for 4 s (LEVEL_01_MOMENTS rung 5). Not once the prize is lifted: the collapse owns that.
func _on_alarm_level(level: int) -> void:
	if level >= 2 and _alarm_seen < 2 and int(_game_value(&"phase", 1)) == 1:
		if play(&"sting_collector") != null:
			music.duck_hold(6.0, 4.0)
	_alarm_seen = level


func _on_phase(p: int) -> void:
	var game: Node = get_node_or_null(game_path)
	if p == 2:
		prize_taken()
	elif p == 0 or p == 1:
		_alarm_seen = 0
	# Game.Phase: RIDE_IN, CAPER, GETAWAY, WON, LOST
	if (p == 0 or p == 1) and game != null:
		set_ambience(String(game.get(&"level_name")))
	_last_tick_second = -1


# --- per frame ----------------------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	_flush_pending()
	for p: AudioStreamPlayer3D in _follow.keys():
		var fv: Variant = _follow[p] # may be a freed node (a suit or hero that left): never assign it to a typed var
		if not p.playing or not is_instance_valid(fv) or not (fv as Node3D).is_inside_tree():
			_follow.erase(p)
		else:
			p.global_position = (fv as Node3D).global_position
	_guard_footsteps()
	_countdown()
	# The heist music started before the director heard the phase change: start the level ambience now.
	if _amb_level == "" and (music.state == &"stealth" or music.state == &"chase"):
		set_ambience(String(_game_value(&"level_name", "default")))
	_push_layer_inputs()
	music.tick(delta, guard_tension(), _game_value(&"phase", 1), float(_game_value(&"collapse_time_left", 999.0)))


func _game_value(prop: StringName, fallback: Variant) -> Variant:
	var game: Node = get_node_or_null(game_path)
	if game == null:
		return fallback
	var v: Variant = game.get(prop)
	return fallback if v == null else v


func _flush_pending() -> void:
	if _pending2d.is_empty():
		return
	var now: int = Time.get_ticks_msec()
	var keep: Array = []
	for e: Array in _pending2d:
		if now - int(e[3]) < 16: # wait one frame for a 3D twin
			keep.append(e)
			continue
		if now - int(_last_3d.get(e[0], -1000000)) > PREFER_3D_WINDOW_MS:
			_play_2d(e[0], AudioEvents.get_def(e[0]), e[1], e[2])
	_pending2d = keep


func _listener() -> Variant:
	var cam: Camera3D = get_viewport().get_camera_3d()
	return cam.global_position if cam != null else null


func _guard_footsteps() -> void:
	if _managers.is_empty():
		return
	var ear: Variant = _listener()
	for m: Node in _managers:
		for a: Variant in m.get(&"agents"):
			var agent: Node3D = a as Node3D
			if agent == null or not is_instance_valid(agent) or not agent.is_inside_tree():
				continue
			var pos: Vector3 = agent.global_position
			var k: int = agent.get_instance_id()
			var rec: Array = _guard_steps.get(k, [pos, 0.0])
			var walked: float = float(rec[1]) + Vector2(pos.x - rec[0].x, pos.z - rec[0].z).length()
			if walked >= GUARD_STRIDE:
				walked = 0.0
				if ear != null and pos.distance_to(ear) < GUARD_STEP_HEAR:
					play_at(&"guard_step", pos)
			_guard_steps[k] = [pos, walked]


## One tick per second for the last ten seconds of the collapse.
func _countdown() -> void:
	if int(_game_value(&"phase", 0)) != 2:
		return
	var t: float = float(_game_value(&"collapse_time_left", 999.0))
	if t <= 0.0 or t > 10.0:
		return
	var s: int = ceili(t)
	if s != _last_tick_second:
		_last_tick_second = s
		play(&"countdown_tick", 0.0, 1.25 if s <= 3 else 1.0)
