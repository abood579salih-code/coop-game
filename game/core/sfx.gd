class_name Sfx
extends RefCounted
## Fire-and-forget sound effects from the CC0 / CC BY 4.0 pack in assets/audio (see its CREDITS.md). Non-positional,
## a pool of 8 players under one node on the scene root. Does nothing (and loads nothing) in a headless run, so tests
## stay quick. Usage: Sfx.play(&"ui_click"), Sfx.power(&"shrink"), Sfx.loop(&"alarm", true).

const BASE: String = "res://assets/audio/"
const POOL: int = 12
const FILES: Dictionary = {
	&"ui_click": "ui/click.ogg", &"ui_hover": "ui/hover.ogg", &"ui_back": "ui/back.ogg", &"ui_confirm": "ui/confirm.ogg",
	&"ui_error": "ui/error.ogg", &"pickup": "ui/loot.ogg", &"ui_open": "ui/open.ogg",
	&"power_shrink": "powers/shrink.ogg", &"power_grow": "powers/grow.ogg", &"power_phase": "powers/phase_in.ogg",
	&"power_stretch": "powers/stretch.ogg", &"power_swap": "powers/swap.ogg", &"power_doodle": "powers/doodle_pop.ogg",
	&"power_ready": "powers/power_ready.ogg",
	&"high_five": "fusion/high_five_slap.ogg", &"fusion": "fusion/fusion_burst.ogg", &"fusion_fail": "stingers/oops_banjo.ogg",
	&"guard_alert": "guards/spotted_sting.ogg", &"guard_huh": "guards/guard_huh.ogg", &"guard_hey": "guards/guard_hey.ogg",
	&"alarm": "alarms/alarm_hit.ogg", &"alarm_loop": "alarms/alarm_loop.ogg", &"collapse": "alarms/alarm_hit.ogg",
	&"win": "music/victory_sting.ogg", &"lose": "music/fail_sting.ogg",
	&"music_menu": "music/menu_theme.ogg", &"music_stealth": "music/stealth_loop.ogg", &"music_chase": "music/chase_loop.ogg",
}
const LOOPS: Array[StringName] = [&"alarm_loop", &"music_menu", &"music_stealth", &"music_chase"]
const MUSIC: Array[StringName] = [&"music_menu", &"music_stealth", &"music_chase"]

static var _streams: Dictionary = {}
static var _host: Node
static var _loops: Dictionary = {}


static func available() -> bool:
	return DisplayServer.get_name() != "headless"


static func play(id: StringName, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	if not available():
		return
	var stream: AudioStream = _stream(id)
	var host: Node = _get_host()
	if stream == null or host == null or not host.is_inside_tree():
		return
	for p: Node in host.get_children():
		var player: AudioStreamPlayer = p as AudioStreamPlayer
		if player != null and not player.playing and not _loops.values().has(player):
			player.stream = stream
			player.volume_db = volume_db
			player.pitch_scale = pitch
			player.play()
			return


## A footstep on `surface` (&"wood", &"metal", &"soft" or anything else = concrete). `volume_db` is relative to full scale.
static func step(surface: StringName, running: bool, volume_db: float, pitch: float) -> void:
	if not available():
		return
	if surface == &"soft":
		play(StringName("fs/step_soft_0%d" % randi_range(0, 4)), volume_db, pitch)
		return
	var kind: String = String(surface) if surface == &"wood" or surface == &"metal" else "concrete"
	play(StringName("fs/%s_%s_0%d" % ["run" if running else "walk", kind, randi_range(1, 3)]), volume_db, pitch)


## A landing thud on `surface`.
static func land(surface: StringName, volume_db: float, pitch: float) -> void:
	if not available():
		return
	var kind: String = String(surface) if surface == &"wood" or surface == &"metal" else "concrete"
	play(StringName("fs/land_%s" % kind), volume_db, pitch)


## The power-activation sound for power id `power_id` (Shrink and Grow are pitched so they sound small and big).
static func power(power_id: StringName) -> void:
	play(StringName("power_%s" % power_id), 0.0, 1.0)


## Starts or stops a looping sound (the lockdown siren).
static func loop(id: StringName, on: bool) -> void:
	if not available():
		return
	var host: Node = _get_host()
	if host == null or not host.is_inside_tree():
		return
	var existing: AudioStreamPlayer = _loops.get(id) as AudioStreamPlayer
	if not on:
		if existing != null and is_instance_valid(existing):
			existing.stop()
		return
	if existing != null and is_instance_valid(existing) and existing.playing:
		return
	var stream: AudioStream = _stream(id)
	if stream == null:
		return
	if existing == null or not is_instance_valid(existing):
		existing = AudioStreamPlayer.new()
		existing.volume_db = -8.0
		host.add_child(existing)
		_loops[id] = existing
	existing.stream = stream
	existing.play()


## Plays one of &"menu", &"stealth", &"chase" (cross-fade is left for later) or stops the music with &"".
static func music(which: StringName) -> void:
	for id: StringName in MUSIC:
		loop(id, StringName("music_%s" % which) == id)


static func _stream(id: StringName) -> AudioStream:
	if _streams.has(id):
		return _streams[id]
	var file: String = FILES.get(id, "")
	if file == "" and String(id).begins_with("fs/"):
		file = "footsteps/%s.ogg" % String(id).substr(3)
	var stream: AudioStream = null
	if file != "" and ResourceLoader.exists(BASE + file):
		stream = load(BASE + file) as AudioStream
		if stream is AudioStreamOggVorbis and LOOPS.has(id):
			stream = (stream as AudioStreamOggVorbis).duplicate()
			(stream as AudioStreamOggVorbis).loop = true
	_streams[id] = stream
	return stream


static func _get_host() -> Node:
	if _host != null and is_instance_valid(_host):
		return _host
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return null
	_host = Node.new()
	_host.name = "Sfx"
	for i: int in POOL:
		_host.add_child(AudioStreamPlayer.new())
	tree.root.add_child.call_deferred(_host)
	return _host
