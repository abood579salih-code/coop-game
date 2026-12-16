class_name AudioRooms
extends Node
## Level 1 "Opening Night" room acoustics. Created by AudioDirector only while the level_01 ambience runs.
##
## Tracks which room the LOCAL player stands in (player position against the room rects in level_01.json, floor
## aware: ground y0, upper y6, roof y12) and, when it changes, tweens (0.8 s, data "tween_seconds"):
##   - the SFX bus reverb (room_size / damping / wet) to the room's profile in levels/level_01/audio_rooms.json;
##   - the ambience bed gains (museum + city beds are the director's; hvac, vault hum, rain and wind are owned here);
##   - the Ambience bus low-pass (open outdoors, muffled indoors);
##   - the default footstep surface (PlayerFeel.surface_of falls back to AudioRooms.default_surface()).
## It also spawns the 3D spot emitters (Level01Spot, levels/level_01/audio_emitters.json) and, while the alarm is at
## level 2 (lockdown), ducks the Ambience bus -6 dB and the Music bus -3 dB so the siren cuts through.
## Everything it writes to the buses is a plain effect parameter, so the player's volume sliders are untouched.

const PROFILE_PATH: String = "res://levels/level_01/audio_rooms.json"
const LEVEL_PATH: String = "res://levels/level_01/level_01.json"
const POLL_S: float = 0.2
const OFF_DB: float = -60.0
const KEEP_MARGIN: float = 0.6   ## metres: the current room is kept a little past its edge so doorways do not flicker
const FLOOR_TOLERANCE: float = 3.5 ## metres of height still counted as "on this floor" for the keep rule
const BEDS: Array[StringName] = [&"museum", &"city", &"hvac", &"vault", &"rain", &"wind"]
## What the SFX reverb is set to by AudioBuses (restored when the level ends).
const REVERB_DEFAULT: Dictionary = {"room_size": 0.55, "damping": 0.6, "wet": 0.1}

## Default footstep surface of the room the local player is in; &"concrete" outside the level.
static var current_surface: StringName = &"concrete"


## Used by PlayerFeel.surface_of() when the collider names no surface.
static func default_surface() -> StringName:
	return current_surface


var profile: Dictionary = {}       ## the whole audio_rooms.json
var rooms: Array = []              ## [{id, y, x0, x1, z0, z1}] world metres, from level_01.json
var room_id: StringName = &""
var tween_s: float = 0.8
var spots: Level01Spot

var _director: AudioDirector
var _game: Node
var _val: Dictionary = {}          ## key -> current value
var _tw: Dictionary = {}           ## key -> [from, to, elapsed, duration]
var _own_beds: Dictionary = {}     ## bed id -> AudioStreamPlayer
var _bed_db: Dictionary = {}       ## bed id -> the event's own dB (offset base)
var _poll: float = 0.0
var _duck: bool = false
var _first: bool = true
var _fx: Dictionary = {}           ## "reverb" / "lp" / "amb_amp" / "music_amp" -> effect


## Loads a JSON file into a Dictionary; empty when missing or malformed.
static func load_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return v if v is Dictionary else {}


## Room rects of a level json (`level_01.json` content) in world metres. World x = col * 2 + 1 is a cell centre, so a
## rect [c0, r0, c1, r1] (inclusive cells) spans x 2*c0 .. 2*(c1+1).
static func rooms_from_level(level: Dictionary) -> Array:
	var out: Array = []
	var cell: float = float((level.get("units", {}) as Dictionary).get("cell_m", 2.0))
	var floors: Dictionary = (level.get("units", {}) as Dictionary).get("floors", {"ground": 0.0, "upper": 6.0, "roof": 12.0})
	for r: Dictionary in level.get("rooms", []):
		var rc: Array = r["rect"]
		out.append({"id": StringName(r["id"]), "y": float(floors.get(r.get("floor", "ground"), 0.0)),
			"x0": float(rc[0]) * cell, "x1": float(rc[2] + 1) * cell, "z0": float(rc[1]) * cell, "z1": float(rc[3] + 1) * cell})
	return out


## The room (id) containing world position `pos`; the floor whose height is closest to pos.y wins where rooms stack.
## `current` is kept while pos is still within KEEP_MARGIN of it (no flicker at doorways). &"" when outside every room.
static func room_at(room_list: Array, pos: Vector3, current: StringName = &"") -> StringName:
	var best: StringName = &""
	var best_dy: float = INF
	var best_area: float = INF
	for r: Dictionary in room_list:
		var dy: float = absf(pos.y - float(r["y"]))
		if r["id"] == current and dy <= FLOOR_TOLERANCE \
				and pos.x >= r["x0"] - KEEP_MARGIN and pos.x <= r["x1"] + KEEP_MARGIN \
				and pos.z >= r["z0"] - KEEP_MARGIN and pos.z <= r["z1"] + KEEP_MARGIN:
			return current
		if pos.x < r["x0"] or pos.x > r["x1"] or pos.z < r["z0"] or pos.z > r["z1"]:
			continue
		var area: float = (r["x1"] - r["x0"]) * (r["z1"] - r["z0"])
		if dy < best_dy - 0.01 or (absf(dy - best_dy) <= 0.01 and area < best_area):
			best = r["id"]
			best_dy = dy
			best_area = area
	return best


## The profile of room `id` (the file's "default" when the id is unknown).
func profile_of(id: StringName) -> Dictionary:
	var rs: Dictionary = profile.get("rooms", {})
	return rs.get(String(id), profile.get("default", {}))


func _ready() -> void:
	name = "AudioRooms"
	process_mode = Node.PROCESS_MODE_ALWAYS
	profile = load_json(PROFILE_PATH)
	rooms = rooms_from_level(load_json(LEVEL_PATH))
	tween_s = float(profile.get("tween_seconds", 0.8))
	_director = AudioDirector.get_instance()
	AudioBuses.ensure()
	_find_effects()
	_make_beds()
	spots = Level01Spot.new()
	add_child(spots)
	_game = get_node_or_null(AudioDirector.game_path)
	if _game != null and _game.has_signal(&"alarm_level_changed"):
		_game.connect(&"alarm_level_changed", set_alarm_level)
		var lvl: Variant = _game.get(&"alarm_level")
		if lvl != null:
			set_alarm_level(int(lvl))
	_poll_player()


func _exit_tree() -> void:
	# Hand the mix back the way AudioBuses built it.
	current_surface = &"concrete"
	if _fx.get("reverb") != null:
		var verb: AudioEffectReverb = _fx["reverb"]
		verb.room_size = REVERB_DEFAULT["room_size"]
		verb.damping = REVERB_DEFAULT["damping"]
		verb.wet = REVERB_DEFAULT["wet"]
	if _fx.get("lp") != null:
		(_fx["lp"] as AudioEffectLowPassFilter).cutoff_hz = AudioBuses.MUSIC_LPF_OPEN
	for k: String in ["amb_amp", "music_amp"]:
		if _fx.get(k) != null:
			(_fx[k] as AudioEffectAmplify).volume_db = 0.0


# --- setup --------------------------------------------------------------------------------------------------------

func _find_effects() -> void:
	var sfx: int = AudioServer.get_bus_index(&"SFX")
	for i: int in AudioServer.get_bus_effect_count(sfx):
		if AudioServer.get_bus_effect(sfx, i) is AudioEffectReverb:
			_fx["reverb"] = AudioServer.get_bus_effect(sfx, i)
			break
	_fx["lp"] = _ensure_effect(&"Ambience", "AudioEffectLowPassFilter")
	_fx["amb_amp"] = _ensure_effect(&"Ambience", "AudioEffectAmplify")
	_fx["music_amp"] = _ensure_effect(&"Music", "AudioEffectAmplify")
	(_fx["lp"] as AudioEffectLowPassFilter).cutoff_hz = AudioBuses.MUSIC_LPF_OPEN
	(_fx["lp"] as AudioEffectLowPassFilter).resonance = 0.5


## The first effect of native class `cls` on `bus`, added when missing (appended, so the Music bus keeps its tension
## filter at index 0).
static func _ensure_effect(bus: StringName, cls: String) -> AudioEffect:
	var i: int = AudioServer.get_bus_index(bus)
	if i == -1:
		return null
	for k: int in AudioServer.get_bus_effect_count(i):
		var e: AudioEffect = AudioServer.get_bus_effect(i, k)
		if e.is_class(cls):
			return e
	var fx: AudioEffect = ClassDB.instantiate(cls) as AudioEffect
	AudioServer.add_bus_effect(i, fx)
	return fx


## The beds this node owns (hvac, vault hum, rain, wind) as 2D loops on the Ambience bus, silent until a room asks.
func _make_beds() -> void:
	var defs: Dictionary = profile.get("beds", {})
	for id: StringName in BEDS:
		var d: Dictionary = defs.get(String(id), {})
		var ev: Dictionary = AudioEvents.get_def(StringName(d.get("event", "")))
		if ev.is_empty():
			continue
		_bed_db[id] = float(ev.get("db", 0.0))
		if d.get("source", "own") != "own" or _director == null:
			continue
		var p: AudioStreamPlayer = AudioStreamPlayer.new()
		p.name = "Bed_%s" % id
		p.stream = _director.load_stream(String((ev["files"] as Array)[0]), true)
		p.bus = &"Ambience"
		p.volume_db = OFF_DB
		add_child(p)
		p.play(randf() * 8.0)
		_own_beds[id] = p


# --- tracking -----------------------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	_poll += delta
	if _poll >= POLL_S:
		_poll = 0.0
		_poll_player()
	advance(delta)


## The local player's world position (the body that has multiplayer authority here), or null.
func local_player_position() -> Variant:
	var first: Node3D = null
	for n: Node in get_tree().get_nodes_in_group(&"players"):
		var p: Node3D = n as Node3D
		if p == null or not p.is_inside_tree():
			continue
		if first == null:
			first = p
		if p.is_multiplayer_authority():
			return p.global_position
	return first.global_position if first != null else null


func _poll_player() -> void:
	var pos: Variant = local_player_position()
	if pos == null:
		return
	var id: StringName = room_at(rooms, pos, room_id)
	if id != &"" and id != room_id:
		set_room(id)


## Moves to room `id`: starts the tweens towards its profile.
func set_room(id: StringName) -> void:
	var prof: Dictionary = profile_of(id)
	var changed_from: StringName = room_id
	room_id = id
	current_surface = StringName(prof.get("surface", "concrete"))
	var dur: float = 2.5 if _first else tween_s # the very first room fades in with the beds
	_first = false
	var rv: Dictionary = prof.get("reverb", {})
	_to("room_size", float(rv.get("room_size", 0.55)), dur)
	_to("damping", float(rv.get("damping", 0.6)), dur)
	_to("wet", float(rv.get("wet", 0.1)), dur)
	_to("lp", log(maxf(float(prof.get("ambience_lowpass_hz", 8000.0)), 200.0)), dur)
	var beds: Dictionary = prof.get("beds", {})
	for b: StringName in BEDS:
		_to("bed_%s" % b, float(beds.get(String(b), OFF_DB)), dur)
	if changed_from != id and _director != null:
		AudioDirector.event_log.append("room:" + String(id))


func set_alarm_level(level: int) -> void:
	var on: bool = level >= 2
	if on == _duck and _val.has("duck_amb"):
		return
	_duck = on
	var d: Dictionary = profile.get("alarm_duck", {})
	var dur: float = float(d.get("attack_s", 0.25)) if on else float(d.get("release_s", 1.5))
	_to("duck_amb", float(d.get("ambience_db", -6.0)) if on else 0.0, dur)
	_to("duck_music", float(d.get("music_db", -3.0)) if on else 0.0, dur)


func is_ducking() -> bool:
	return _duck


# --- tweens -------------------------------------------------------------------------------------------------------

func _to(key: String, target: float, dur: float) -> void:
	if not _val.has(key):
		# First sight of a parameter: beds and ducks start silent, the rest from where the bus is now.
		_val[key] = _start_value(key)
	if _tw.has(key) and is_equal_approx(float((_tw[key] as Array)[1]), target):
		return
	_tw[key] = [_val[key], target, 0.0, maxf(dur, 0.001)]


func _start_value(key: String) -> float:
	if key.begins_with("bed_"):
		return OFF_DB
	if key.begins_with("duck_"):
		return 0.0
	var verb: AudioEffectReverb = _fx.get("reverb")
	match key:
		"room_size": return verb.room_size if verb != null else 0.55
		"damping": return verb.damping if verb != null else 0.6
		"wet": return verb.wet if verb != null else 0.1
		"lp": return log(AudioBuses.MUSIC_LPF_OPEN)
	return 0.0


## Moves every running tween on by `dt` seconds (smoothstep) and writes the result to the buses. Called from _process;
## tests call it directly.
func advance(dt: float) -> void:
	for key: String in _tw.keys():
		var e: Array = _tw[key]
		e[2] = float(e[2]) + dt
		var k: float = clampf(float(e[2]) / float(e[3]), 0.0, 1.0)
		k = k * k * (3.0 - 2.0 * k)
		_val[key] = lerpf(float(e[0]), float(e[1]), k)
		if float(e[2]) >= float(e[3]):
			_val[key] = float(e[1])
			_tw.erase(key)
	_apply()


## The current value of a tweened parameter (room_size, damping, wet, lp = ln(Hz), bed_<id>, duck_amb, duck_music).
func value(key: String) -> float:
	return float(_val.get(key, 0.0))


func _apply() -> void:
	var verb: AudioEffectReverb = _fx.get("reverb")
	if verb != null and _val.has("room_size"):
		verb.room_size = clampf(value("room_size"), 0.0, 1.0)
		verb.damping = clampf(value("damping"), 0.0, 1.0)
		verb.wet = clampf(value("wet"), 0.0, 1.0)
	var lp: AudioEffectLowPassFilter = _fx.get("lp")
	if lp != null and _val.has("lp"):
		lp.cutoff_hz = clampf(exp(value("lp")), 200.0, AudioBuses.MUSIC_LPF_OPEN)
	var aa: AudioEffectAmplify = _fx.get("amb_amp")
	if aa != null:
		aa.volume_db = value("duck_amb")
	var ma: AudioEffectAmplify = _fx.get("music_amp")
	if ma != null:
		ma.volume_db = value("duck_music")
	for b: StringName in BEDS:
		if not _val.has("bed_%s" % b):
			continue
		var offset: float = value("bed_%s" % b)
		if _own_beds.has(b):
			(_own_beds[b] as AudioStreamPlayer).volume_db = maxf(OFF_DB, float(_bed_db.get(b, 0.0)) + offset) if offset > OFF_DB + 0.5 else -80.0
	_apply_director_beds()


## The museum and city beds belong to the director: AudioRooms only sets their "trim_db" (the director fades to
## base + trim and, once faded in, leaves volume_db to us).
func _apply_director_beds() -> void:
	if _director == null:
		return
	var defs: Dictionary = profile.get("beds", {})
	for p: AudioStreamPlayer in _director.amb_beds():
		if not is_instance_valid(p):
			continue
		for b: StringName in BEDS:
			if (defs.get(String(b), {}) as Dictionary).get("event", "") == String(p.get_meta(&"bed", &"")) \
					and (defs.get(String(b), {}) as Dictionary).get("source", "") == "director" and _val.has("bed_%s" % b):
				var trim: float = value("bed_%s" % b)
				p.set_meta(&"trim_db", trim)
				if p.get_meta(&"faded", false):
					p.volume_db = float(p.get_meta(&"base_db", 0.0)) + trim if trim > OFF_DB + 0.5 else -80.0
