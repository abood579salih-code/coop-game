class_name AudioBuses
extends RefCounted
## The mix. Builds the bus layout at runtime (no project.godot change needed) and owns the player's volume settings.
##
##   Master  (hard limiter at -1 dB so a pile-up of alarms never clips)
##   ├─ Music     low-pass filter the music director opens with tension; ducked under stingers
##   ├─ SFX       short hall reverb (the museum); everything in the world
##   │   └─ Voice guard barks and radio (sends into SFX so it shares the room)
##   ├─ UI        menus, HUD, pings: dry, never ducked
##   └─ Ambience  room tone, city, hums
##
## Player volumes are 0..1 per bus and saved in user://settings.cfg under [audio] (the graphics settings share the file).

const SETTINGS_PATH: String = "user://settings.cfg"
const SECTION: String = "audio"
## Bus name -> [parent bus, base dB]. Base dB is the designer mix; the player's slider multiplies on top.
const LAYOUT: Dictionary = {
	&"Music": [&"Master", -5.0],
	&"SFX": [&"Master", 0.0],
	&"Voice": [&"SFX", 0.0],
	&"UI": [&"Master", -3.0],
	&"Ambience": [&"Master", -8.0],
}
## Settings key -> bus, in the order the sliders show them.
const SLIDERS: Array = [["master", &"Master", "Master"], ["music", &"Music", "Music"], ["sfx", &"SFX", "Sound effects"],
	["voice", &"Voice", "Voices"], ["ambience", &"Ambience", "Ambience"], ["ui", &"UI", "Menus and HUD"]]
const DEFAULT_VOLUME: float = 0.8
const MUSIC_LPF_OPEN: float = 20000.0

static var volumes: Dictionary = {} ## settings key -> 0..1
static var _built: bool = false


## Creates the buses and effects once, then applies saved volumes. Safe to call many times.
static func ensure() -> void:
	if _built and AudioServer.get_bus_index(&"Ambience") != -1:
		return
	_built = true
	for bus: StringName in LAYOUT:
		if AudioServer.get_bus_index(bus) == -1:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
	for bus: StringName in LAYOUT:
		AudioServer.set_bus_send(AudioServer.get_bus_index(bus), (LAYOUT[bus] as Array)[0])
	_add_effects()
	load_settings()


static func _add_effects() -> void:
	var master: int = AudioServer.get_bus_index(&"Master")
	if AudioServer.get_bus_effect_count(master) == 0:
		var lim: AudioEffectHardLimiter = AudioEffectHardLimiter.new()
		lim.ceiling_db = -1.0
		lim.pre_gain_db = 0.0
		AudioServer.add_bus_effect(master, lim)
	var music: int = AudioServer.get_bus_index(&"Music")
	if AudioServer.get_bus_effect_count(music) == 0:
		var lpf: AudioEffectLowPassFilter = AudioEffectLowPassFilter.new()
		lpf.cutoff_hz = MUSIC_LPF_OPEN
		lpf.resonance = 0.5
		AudioServer.add_bus_effect(music, lpf)
	var sfx: int = AudioServer.get_bus_index(&"SFX")
	if AudioServer.get_bus_effect_count(sfx) == 0:
		var verb: AudioEffectReverb = AudioEffectReverb.new()
		verb.room_size = 0.55
		verb.damping = 0.6
		verb.spread = 0.8
		verb.hipass = 0.2
		verb.dry = 1.0
		verb.wet = 0.1
		AudioServer.add_bus_effect(sfx, verb)


## The Music bus low-pass (index 0), for the music director.
static func music_filter() -> AudioEffectLowPassFilter:
	var i: int = AudioServer.get_bus_index(&"Music")
	if i == -1 or AudioServer.get_bus_effect_count(i) == 0:
		return null
	return AudioServer.get_bus_effect(i, 0) as AudioEffectLowPassFilter


## The player's volume (0..1) for settings key `key` ("master", "music", "sfx", "voice", "ambience", "ui").
static func get_volume(key: String) -> float:
	return float(volumes.get(key, DEFAULT_VOLUME))


## Sets and applies a volume; pass save=false while a slider is being dragged and save once at the end.
static func set_volume(key: String, value: float, save: bool = true) -> void:
	volumes[key] = clampf(value, 0.0, 1.0)
	_apply(key)
	if save:
		save_settings()


static func bus_for(key: String) -> StringName:
	for row: Array in SLIDERS:
		if row[0] == key:
			return row[1]
	return &""


static func _apply(key: String) -> void:
	var bus: StringName = bus_for(key)
	var i: int = AudioServer.get_bus_index(bus)
	if i == -1:
		return
	var v: float = get_volume(key)
	var base: float = (LAYOUT[bus] as Array)[1] if LAYOUT.has(bus) else 0.0
	# Perceptual curve: slider 0.5 is about -12 dB, not -6 dB, which feels like "half as loud".
	AudioServer.set_bus_volume_db(i, base + linear_to_db(maxf(v * v, 0.0001)))
	AudioServer.set_bus_mute(i, v <= 0.001)


static func load_settings() -> void:
	var cfg: ConfigFile = ConfigFile.new()
	cfg.load(SETTINGS_PATH) # a missing file just leaves defaults
	for row: Array in SLIDERS:
		volumes[row[0]] = clampf(float(cfg.get_value(SECTION, row[0], DEFAULT_VOLUME)), 0.0, 1.0)
		_apply(row[0])


static func save_settings() -> void:
	var cfg: ConfigFile = ConfigFile.new()
	cfg.load(SETTINGS_PATH) # keep the other sections (graphics)
	for row: Array in SLIDERS:
		cfg.set_value(SECTION, row[0], get_volume(row[0]))
	cfg.save(SETTINGS_PATH)
