class_name Sfx
extends RefCounted
## The game's sound API. Every call forwards to the AudioDirector in game/audio/ (buses, 3D pool, adaptive music,
## ambience); the event ids and their files live in game/audio/audio_events.gd and credits in assets/audio/CREDITS.md.
## Does nothing (and loads nothing) in a headless run, so tests stay quick. See game/audio/README.md for every hook.
##   Sfx.play(&"ui_click")                     2D one-shot
##   Sfx.play_at(&"door_open", global_position) 3D one-shot (teammates hear where it happened)
##   Sfx.loop(&"alarm_loop", true)             2D loop on/off
##   Sfx.emitter(node, &"amb_hvac")            3D loop attached to a node
##   Sfx.music(&"chase") / Sfx.ambience("level_01")


static func available() -> bool:
	return AudioDirector.enabled()


static func _d() -> AudioDirector:
	return AudioDirector.get_instance() if AudioDirector.enabled() else null


static func play(id: StringName, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	var d: AudioDirector = _d()
	if d != null:
		d.play(id, volume_db, pitch)


## 3D one-shot at `pos`; pass `follow` to keep it on a moving node (a teammate, a guard).
static func play_at(id: StringName, pos: Vector3, volume_db: float = 0.0, pitch: float = 1.0, follow: Node3D = null) -> void:
	var d: AudioDirector = _d()
	if d != null:
		d.play_at(id, pos, volume_db, pitch, follow)


## A footstep on `surface` (&"wood", &"metal", &"soft" or anything else = concrete). `volume_db` is relative to full scale.
## Pass `at` (the walker) to hear teammates' steps from where they are instead of the old distance-faded 2D step.
static func step(surface: StringName, running: bool, volume_db: float, pitch: float, at: Node3D = null) -> void:
	if not available():
		return
	var id: StringName
	if surface == &"soft":
		id = StringName("fs/step_soft_0%d" % randi_range(0, 4))
	else:
		var kind: String = String(surface) if surface == &"wood" or surface == &"metal" else "concrete"
		id = StringName("fs/%s_%s_0%d" % ["run" if running else "walk", kind, randi_range(1, 3)])
	if at != null and at.is_inside_tree():
		play_at(id, at.global_position, volume_db, pitch)
	else:
		play(id, volume_db, pitch)


## A landing thud on `surface`.
static func land(surface: StringName, volume_db: float, pitch: float, at: Node3D = null) -> void:
	if not available():
		return
	var kind: String = String(surface) if surface == &"wood" or surface == &"metal" else "concrete"
	var id: StringName = StringName("fs/land_%s" % kind)
	if at != null and at.is_inside_tree():
		play_at(id, at.global_position, volume_db, pitch)
	else:
		play(id, volume_db, pitch)


## The power-activation sound for power id `power_id`; 3D when `at` is given.
static func power(power_id: StringName, at: Node3D = null) -> void:
	var id: StringName = StringName("power_%s" % power_id)
	if at != null and at.is_inside_tree():
		play_at(id, at.global_position, 0.0, 1.0, at)
	else:
		play(id)


## Starts or stops a 2D looping event (the lockdown siren).
static func loop(id: StringName, on: bool) -> void:
	var d: AudioDirector = _d()
	if d != null:
		d.set_loop(id, on)


## Adaptive music state: &"menu", &"stealth", &"chase", or &"" for none. Cross-fades; going to the menu also stops
## the level ambience.
static func music(which: StringName) -> void:
	var d: AudioDirector = _d()
	if d == null:
		return
	d.set_music(which)


## Level ambience beds by level name (see AudioEvents.LEVEL_AMBIENCE); "" fades out. Started automatically when the
## heist phase begins, so this is only needed for menus or special rooms.
static func ambience(level: String) -> void:
	var d: AudioDirector = _d()
	if d != null:
		d.set_ambience(level)


## Attaches a looping 3D sound to `node` (laser hum, HVAC, car engine, zipline). Returns null headless.
static func emitter(node: Node3D, id: StringName, volume_db: float = 0.0) -> AudioStreamPlayer3D:
	var d: AudioDirector = _d()
	return d.emitter(node, id, volume_db) if d != null else null


static func remove_emitter(node: Node3D, id: StringName) -> void:
	var d: AudioDirector = _d()
	if d != null:
		d.remove_emitter(node, id)
