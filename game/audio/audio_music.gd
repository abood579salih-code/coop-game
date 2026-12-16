class_name AudioMusic
extends RefCounted
## Adaptive music, owned by AudioDirector. One player per state so a track can pause and pick up where it left off:
##   menu     menu theme
##   stealth  stealth loop. Calm = Music-bus low-pass closed to ~5 kHz (soft, "sneaky"); as guards grow suspicious the
##            filter opens and the track lifts 2 dB, so the player feels the room turn before anything is said.
##            Resumes where it paused when a chase ends (no jarring restart).
##   chase    chase loop, fades in fast (0.5 s) from bar one. During the getaway, under 20 s left on the collapse,
##            it speeds up 6% (pitch) for the final dash.
##   ""       silence (heist over; the win / lose stinger plays on its own).
## Stingers and alarms duck all music by their "duck" dB and it swells back over ~1.5 s.

const STATES: Array[StringName] = [&"menu", &"hq", &"stealth", &"chase"]
const FADE_IN: Dictionary = {&"menu": 1.5, &"hq": 1.5, &"stealth": 2.5, &"chase": 0.5}
const FADE_OUT: float = 1.8
const FADE_OUT_BY: Dictionary = {&"stealth": 1.2} ## stealth hands over to the chase over ~1.2 s
const FADE_OUT_SILENCE: float = 0.6 ## state "" (win / lose): the heist music goes quiet fast, then the stinger plays alone
const LPF_CALM: float = 8000.0 ## calm stealth is only softened (the base stem would be mud at 5 kHz)
const RECOVER_CALM_S: float = 8.0 ## after a lockdown chase: guards on RETURN / PATROL this long before stealth comes back
const BEAT_S: float = 60.0 / 108.0 ## the stealth stems are 108 bpm; the chase enters on the next beat
const DUCK_RELEASE_DB_PER_S: float = 6.0
const SILENT_DB: float = -60.0
const WOBBLE_SECONDS: float = 3.0 ## The Wobble: how long the music sags out of tune (Big Guy suit wobbling)
const WOBBLE_SAG: float = 0.05 ## deepest pitch loss (about -85 cents) at the middle of the wobble
const WOBBLE_SHAKE: float = 0.02 ## extra wavering on top

var state: StringName = &""
var tension: float = 0.0       ## smoothed 0..1
var duck_db: float = 0.0       ## current dip (negative or 0)
var wobble_left: float = 0.0   ## > 0 while The Wobble plays: the music is pitched down and waving
var _players: Dictionary = {}  # state -> AudioStreamPlayer
var _weight: Dictionary = {}   # state -> 0..1 current loudness
var _host: Node
var layers: AudioMusicLayers   ## the four stealth stems (base is the "stealth" player)
var _recover_pending: bool = false ## a lockdown chase is playing and stealth waits for RECOVER_CALM_S of calm
var _calm_time: float = 0.0
var _lockdown_seen: bool = false
var _chase_delay: float = 0.0  ## beat quantize: the chase player starts this many seconds from now


func _init(host: Node) -> void:
	_host = host
	for s: StringName in STATES:
		var p: AudioStreamPlayer = AudioStreamPlayer.new()
		p.name = "Music_%s" % s
		p.bus = &"Music"
		p.volume_db = SILENT_DB
		host.add_child(p)
		_players[s] = p
		_weight[s] = 0.0
	layers = AudioMusicLayers.new(host, _players[&"stealth"])


## &"menu", &"stealth", &"chase" or &"" for none. Going back to stealth right after a lockdown chase waits until the
## guards have been calm for RECOVER_CALM_S (see tick); every other change is immediate.
func set_state(s: StringName) -> void:
	if s != &"stealth" or state != &"chase":
		_recover_pending = false
	if s == state:
		return
	if s == &"stealth" and state == &"chase" and _lockdown_seen:
		if not _recover_pending:
			_recover_pending = true
			_calm_time = 0.0
		if _calm_time < RECOVER_CALM_S:
			return
	_recover_pending = false
	var prev: StringName = state
	state = s
	_calm_time = 0.0
	var p: AudioStreamPlayer = _players.get(s) as AudioStreamPlayer
	if p == null:
		return
	if s == &"stealth":
		layers.load_streams(_host as AudioDirector)
	elif p.stream == null:
		var def: Dictionary = AudioEvents.get_def(StringName("music_%s" % s))
		p.stream = (_host as AudioDirector).load_stream(String((def["files"] as Array)[0]), true)
	if s == &"stealth":
		if prev == &"chase" or not p.playing:
			layers.restart() # back from a chase (or first time): every stem from bar one, base only
		else:
			p.stream_paused = false # resume where it left off
			layers.set_paused(false)
		_lockdown_seen = false
	elif s == &"chase":
		_chase_delay = 0.0
		_lockdown_seen = layers.lockdown
		var base: AudioStreamPlayer = _players[&"stealth"]
		if prev == &"stealth" and base.playing and not base.stream_paused:
			# Quantized-ish: enter on the next beat of the stealth loop (at most one beat, 0.56 s, away).
			var into: float = fmod(base.get_playback_position(), BEAT_S)
			_chase_delay = 0.0 if into < 0.02 else BEAT_S - into
		p.stream_paused = false
		if _chase_delay <= 0.0:
			p.play() # chase always starts on bar one
		else:
			p.stop()
	else:
		p.stream_paused = false
		p.play()
	AudioDirector.event_log.append("music:" + String(s))


## Guard and alarm facts for the stealth layers, pushed by AudioDirector every frame.
## `nearest_dist`: metres to the closest guard (INF when none); `suspicious`: any guard INVESTIGATE / SEARCH or alarm 1;
## `chase`: any guard in CHASE; `lockdown`: alarm level 2 or the getaway.
func set_layer_inputs(nearest_dist: float, suspicious: bool, chase: bool, lockdown: bool = false) -> void:
	layers.set_inputs(nearest_dist, suspicious, chase, lockdown)
	if lockdown and state == &"chase":
		_lockdown_seen = true


## Starts (or restarts) The Wobble: the playing music goes out of tune for `seconds`.
func wobble(seconds: float) -> void:
	wobble_left = seconds
	AudioDirector.event_log.append("music:wobble")


## Pitch multiplier of The Wobble: 1.0 when it is not running, otherwise a sag that eases in and out over `total` seconds
## (up to -5%) with a few waves on top. Pure, so tests can sample it.
static func wobble_pitch(left: float, total: float) -> float:
	if left <= 0.0 or total <= 0.0:
		return 1.0
	var u: float = clampf(1.0 - left / total, 0.0, 1.0)
	var env: float = sin(PI * u)
	return 1.0 - WOBBLE_SAG * env + WOBBLE_SHAKE * env * sin(u * total * TAU * 1.7)


func duck(db: float) -> void:
	duck_db = minf(duck_db, -absf(db))


func player(s: StringName) -> AudioStreamPlayer:
	return _players.get(s) as AudioStreamPlayer


func layer(l: StringName) -> AudioStreamPlayer:
	return layers.player(l)


func weight(s: StringName) -> float:
	return float(_weight.get(s, 0.0))


## Called every frame by the director. `phase` is Game.Phase as int, `collapse_left` the getaway timer.
func tick(delta: float, guard_tension: float, phase: int, collapse_left: float) -> void:
	tension = move_toward(tension, guard_tension, delta * (1.5 if guard_tension > tension else 0.35))
	duck_db = minf(duck_db + DUCK_RELEASE_DB_PER_S * delta, 0.0)
	wobble_left = maxf(wobble_left - delta, 0.0)
	var wob: float = wobble_pitch(wobble_left, WOBBLE_SECONDS)
	if _recover_pending:
		var calm: bool = not layers.any_suspicious and not layers.any_chase
		_calm_time = _calm_time + delta if calm else 0.0
		if _calm_time >= RECOVER_CALM_S:
			set_state(&"stealth")
	if _chase_delay > 0.0:
		_chase_delay -= delta
		if _chase_delay <= 0.0 and state == &"chase":
			(_players[&"chase"] as AudioStreamPlayer).play()
	var stealth_db: float = SILENT_DB
	for s: StringName in STATES:
		var p: AudioStreamPlayer = _players[s]
		var target: float = 1.0 if s == state else 0.0
		var fade_out: float = FADE_OUT_SILENCE if state == &"" else float(FADE_OUT_BY.get(s, FADE_OUT))
		var rate: float = 1.0 / (float(FADE_IN[s]) if target > 0.5 else fade_out)
		var w: float = move_toward(float(_weight[s]), target, delta * rate)
		_weight[s] = w
		if w <= 0.0:
			if p.playing and not p.stream_paused:
				p.stream_paused = true # keeps the position for a later resume
				if s == &"stealth":
					layers.set_paused(true)
			continue
		var lift: float = 2.0 * tension if s == &"stealth" else 0.0
		# Equal-power-ish fade: sqrt keeps the cross-fade from dipping in the middle.
		p.volume_db = linear_to_db(sqrt(w)) + duck_db + lift
		p.pitch_scale = (1.06 if (s == &"chase" and phase == 2 and collapse_left < 20.0) else 1.0) * wob
		if s == &"stealth":
			stealth_db = p.volume_db
	layers.tick(delta, stealth_db, wob, state == &"stealth" or float(_weight[&"stealth"]) > 0.0)
	var lpf: AudioEffectLowPassFilter = AudioBuses.music_filter()
	if lpf != null:
		var open: float = tension if state == &"stealth" else 1.0
		# Interpolate in log-frequency so the sweep sounds even.
		lpf.cutoff_hz = exp(lerpf(log(LPF_CALM), log(AudioBuses.MUSIC_LPF_OPEN), open))
