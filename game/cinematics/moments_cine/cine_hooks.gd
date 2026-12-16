class_name CineHooks
extends Node
## Plays the signature cinematics (README.md in this folder) at the run's big beats: van_arrival when a level opens,
## collapse_cine when the run is lost to the collapse, escape_cine on a win. Stand-alone stages, local to each peer,
## engine time scale untouched (the host simulation never stutters). Only attached for real front-end launches
## (main.gd), never headless, never with --no-cines, so bots and tests are not delayed. vault_reveal and
## highfive_fusion_cine need level-side hooks (the vault door, PowerController.fusion_begin) and are not wired yet.

const VAN: PackedScene = preload("res://cinematics/moments_cine/van_arrival.tscn")
const COLLAPSE: PackedScene = preload("res://cinematics/moments_cine/collapse_cine.tscn")
const ESCAPE: PackedScene = preload("res://cinematics/moments_cine/escape_cine.tscn")

signal caption(text: String)

## Seconds the results screen should wait after a win or loss so the cinematic can play (FrontEndFlow.results_delay).
const RESULTS_DELAY: float = 11.0

var _current: CineMoment


static func enabled() -> bool:
	return DisplayServer.get_name() != "headless" and not Cli.has("no-cines") and not Cli.has("bot")


func _ready() -> void:
	Game.phase_changed.connect(_on_phase)


func play_van() -> void:
	if Game.phase == Game.Phase.RIDE_IN:
		_play(VAN)


func _on_phase(p: Game.Phase) -> void:
	if p == Game.Phase.WON:
		_play(ESCAPE)
	elif p == Game.Phase.LOST and Game.lost_reason == "collapsed":
		_play(COLLAPSE)


func _play(scene: PackedScene) -> void:
	if _current != null and is_instance_valid(_current):
		_current.skip()
	var c: CineMoment = scene.instantiate() as CineMoment
	c.use_engine_time_scale = false
	add_child(c)
	c.caption.connect(func(t: String) -> void: caption.emit(t))
	# LookPass (game/look/) grades cinematics only; in-level post (exposure, grade, fog, glow) belongs to LevelLighting
	var look: LookPass = LookPass.attach(self, &"street_night")
	c.finished.connect(func() -> void:
		c.queue_free()
		look.queue_free())
	_current = c
	c.play({})
