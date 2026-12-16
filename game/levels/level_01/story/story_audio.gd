class_name StoryAudio
extends RefCounted
## One-shot story sounds (generated originals in ./audio). Silent and load-free in headless runs, like Sfx.

const DIR: String = "res://levels/level_01/story/audio/"
const JINGLE: String = "ice_cream_jingle.wav"
const CHIME: String = "intercom_chime.wav"
const SQUEAK: String = "plush_squeak.wav"
const COIN: String = "coin_clink.wav"


static func available() -> bool:
	return DisplayServer.get_name() != "headless"


## Non-positional (intercom, UI).
static func play(parent: Node, file: String, volume_db: float = 0.0) -> void:
	if not available() or parent == null or not parent.is_inside_tree():
		return
	var p: AudioStreamPlayer = AudioStreamPlayer.new()
	p.stream = load(DIR + file)
	p.volume_db = volume_db
	parent.add_child(p)
	p.finished.connect(p.queue_free)
	p.play()


## Positional, at `pos` (world space).
static func play_at(parent: Node, file: String, pos: Vector3, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	if not available() or parent == null or not parent.is_inside_tree():
		return
	var p: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
	p.stream = load(DIR + file)
	p.volume_db = volume_db
	p.pitch_scale = pitch
	p.unit_size = 8.0
	p.max_distance = 60.0
	parent.add_child(p)
	p.global_position = pos
	p.finished.connect(p.queue_free)
	p.play()
