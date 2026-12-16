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
const LPF_CALM: float = 5000.0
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


## &"menu", &"stealth", &"chase" or &"" for none.
func set_state(s: StringName) -> void:
	if s == state:
		return
	state = s
	var p: AudioStreamPlayer = _players.get(s) as AudioStreamPlayer
	if p == null:
		return
	if p.stream == null:
		var def: Dictionary = AudioEvents.get_def(StringName("music_%s" % s))
		p.stream = (_host as AudioDirector).load_stream(String((def["files"] as Array)[0]), true)
	if s != &"chase" and p.stream_paused:
		p.stream_paused = false # resume where it left off
	else:
		p.stream_paused = false
		p.play() # chase always starts on bar one
	AudioDirector.event_log.append("music:" + String(s))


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


func weight(s: StringName) -> float:
	return float(_weight.get(s, 0.0))


## Called every frame by the director. `phase` is Game.Phase as int, `collapse_left` the getaway timer.
func tick(delta: float, guard_tension: float, phase: int, collapse_left: float) -> void:
	tension = move_toward(tension, guard_tension, delta * (1.5 if guard_tension > tension else 0.35))
	duck_db = minf(duck_db + DUCK_RELEASE_DB_PER_S * delta, 0.0)
	wobble_left = maxf(wobble_left - delta, 0.0)
	var wob: float = wobble_pitch(wobble_left, WOBBLE_SECONDS)
	for s: StringName in STATES:
		var p: AudioStreamPlayer = _players[s]
		var target: float = 1.0 if s == state else 0.0
		var rate: float = 1.0 / (float(FADE_IN[s]) if target > 0.5 else FADE_OUT)
		var w: float = move_toward(float(_weight[s]), target, delta * rate)
		_weight[s] = w
		if w <= 0.0:
			if p.playing and not p.stream_paused:
				p.stream_paused = true # keeps the position for a later resume
			continue
		var lift: float = 2.0 * tension if s == &"stealth" else 0.0
		# Equal-power-ish fade: sqrt keeps the cross-fade from dipping in the middle.
		p.volume_db = linear_to_db(sqrt(w)) + duck_db + lift
		p.pitch_scale = (1.06 if (s == &"chase" and phase == 2 and collapse_left < 20.0) else 1.0) * wob
	var lpf: AudioEffectLowPassFilter = AudioBuses.music_filter()
	if lpf != null:
		var open: float = tension if state == &"stealth" else 1.0
		# Interpolate in log-frequency so the sweep sounds even.
		lpf.cutoff_hz = exp(lerpf(log(LPF_CALM), log(AudioBuses.MUSIC_LPF_OPEN), open))
