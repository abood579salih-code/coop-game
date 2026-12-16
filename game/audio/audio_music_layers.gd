class_name AudioMusicLayers
extends RefCounted
## The four Level 1 stealth stems (base / near / suspicion / spotted), owned by AudioMusic. They start on the same frame
## and loop together (same length, checked with ffprobe: 17.778 s each), so only their volume ever changes and they can't
## drift. The base stem is the AudioMusic "stealth" player itself; this class adds the other three.
##
##   base       always, whenever stealth plays
##   near       the closest guard is within NEAR_RANGE (fully in at NEAR_FULL), smooth
##   suspicion  any guard INVESTIGATE / SEARCH, or alarm level 1
##   spotted    a guard is chasing but the alarm is not a lockdown yet: a swell for SPOTTED_SWELL s, then a low bed
##
## Inputs come from AudioDirector once a frame through AudioMusic.set_layer_inputs().

const LAYERS: Array[StringName] = [&"base", &"near", &"suspicion", &"spotted"]
const EVENTS: Dictionary = {
	&"base": &"music_stealth_museum_base", &"near": &"music_stealth_museum_near",
	&"suspicion": &"music_stealth_museum_suspicion", &"spotted": &"music_stealth_museum_spotted"}
## Per-layer trim in dB (the stems are not level matched; LEVEL_01_MOMENTS rule 2).
const GAIN_DB: Dictionary = {&"base": 0.0, &"near": -4.0, &"suspicion": -4.0, &"spotted": -3.0}
const NEAR_RANGE: float = 14.0 ## metres: the near layer starts to come in
const NEAR_FULL: float = 8.0   ## metres: the near layer is fully in
const FADE_UP: float = 0.8     ## seconds to fade a layer in
const FADE_DOWN: float = 1.5   ## seconds to fade a layer out
const SPOTTED_SWELL: float = 4.0 ## seconds the spotted layer stays full after a guard starts a chase
const SPOTTED_BED: float = 0.35  ## what is left of it while the chase goes on
const RESYNC_DRIFT: float = 0.08 ## seconds of drift between stems before one is seeked back

var nearest_dist: float = INF
var any_suspicious: bool = false
var any_chase: bool = false
var lockdown: bool = false     ## alarm level 2 or the getaway: the chase track takes over, no spotted swell
var _weight: Dictionary = {}   # layer -> 0..1
var _players: Dictionary = {}  # layer -> AudioStreamPlayer
var _swell_left: float = 0.0
var _was_chase: bool = false


func _init(host: Node, base_player: AudioStreamPlayer) -> void:
	_players[&"base"] = base_player
	for l: StringName in LAYERS:
		_weight[l] = 0.0
		if l == &"base":
			continue
		var p: AudioStreamPlayer = AudioStreamPlayer.new()
		p.name = "Music_stealth_%s" % l
		p.bus = &"Music"
		p.volume_db = AudioMusic.SILENT_DB
		host.add_child(p)
		_players[l] = p


func player(l: StringName) -> AudioStreamPlayer:
	return _players.get(l) as AudioStreamPlayer


func weight(l: StringName) -> float:
	return float(_weight.get(l, 0.0))


func set_inputs(dist: float, suspicious: bool, chase: bool, lock: bool) -> void:
	nearest_dist = dist
	any_suspicious = suspicious
	any_chase = chase
	lockdown = lock


## Where each layer wants to be (0..1). Pure given the inputs, so tests can read it.
func target(l: StringName) -> float:
	match l:
		&"base":
			return 1.0
		&"near":
			if is_inf(nearest_dist):
				return 0.0
			return 1.0 - smoothstep(NEAR_FULL, NEAR_RANGE, nearest_dist)
		&"suspicion":
			return 1.0 if any_suspicious else 0.0
		&"spotted":
			if not any_chase or lockdown:
				return 0.0
			return 1.0 if _swell_left > 0.0 else SPOTTED_BED
	return 0.0


## Loads the stems into their players (once).
func load_streams(host: AudioDirector) -> void:
	for l: StringName in LAYERS:
		var p: AudioStreamPlayer = _players[l]
		if p.stream == null:
			var def: Dictionary = AudioEvents.get_def(EVENTS[l])
			p.stream = host.load_stream(String((def["files"] as Array)[0]), true)


## Starts every stem on the same frame from bar one; only base is audible until the inputs say otherwise.
func restart() -> void:
	for l: StringName in LAYERS:
		_weight[l] = 0.0
		var p: AudioStreamPlayer = _players[l]
		if l != &"base":
			p.volume_db = AudioMusic.SILENT_DB
		p.stream_paused = false
		p.play()
	_swell_left = 0.0
	_was_chase = false


func set_paused(paused: bool) -> void:
	for l: StringName in LAYERS:
		if l != &"base":
			(_players[l] as AudioStreamPlayer).stream_paused = paused


## `master_db` is the stealth player's level (fade, duck, lift) so the stems ride along with it. Base is handled by
## AudioMusic itself (it is its stealth player) and only gets the trim here.
func tick(delta: float, master_db: float, pitch: float, active: bool) -> void:
	if any_chase and not _was_chase:
		_swell_left = SPOTTED_SWELL
	_was_chase = any_chase
	_swell_left = maxf(_swell_left - delta, 0.0)
	var base: AudioStreamPlayer = _players[&"base"]
	for l: StringName in LAYERS:
		var tgt: float = target(l) if active else 0.0
		var cur: float = float(_weight[l])
		var rate: float = 1.0 / (FADE_UP if tgt > cur else FADE_DOWN)
		cur = move_toward(cur, tgt, delta * rate)
		if l == &"base":
			cur = 1.0 if active else cur
		_weight[l] = cur
		var p: AudioStreamPlayer = _players[l]
		if l != &"base":
			p.pitch_scale = pitch
			p.volume_db = AudioMusic.SILENT_DB if cur <= 0.001 else master_db + linear_to_db(cur) + float(GAIN_DB[l])
		else:
			p.volume_db = p.volume_db + float(GAIN_DB[l])
	_resync(base)


## Equal-length stems started together stay locked; this only catches a stem that was paused or stalled on its own.
func _resync(base: AudioStreamPlayer) -> void:
	if not base.playing or base.stream_paused or base.stream == null:
		return
	var len: float = base.stream.get_length()
	if len <= 0.0:
		return
	var pos: float = base.get_playback_position()
	for l: StringName in LAYERS:
		if l == &"base":
			continue
		var p: AudioStreamPlayer = _players[l]
		if not p.playing or p.stream_paused:
			continue
		var d: float = absf(p.get_playback_position() - pos)
		d = minf(d, len - d)
		if d > RESYNC_DRIFT:
			p.seek(pos)
