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
		var c: CineMoment = _current
		if c != null and c.has_method(&"hero_spot"):
			_hide_players()
			c.finished.connect(func() -> void: hand_off(c, get_tree()))


## The real heroes wait at the spawn points; the cinematic's actors stand elsewhere, so the spawn area is cleared out of
## the frame while it plays (visual only: nothing moves, every peer does this to itself).
func _hide_players() -> void:
	for n: Node in get_tree().get_nodes_in_group(&"players"):
		if n is Node3D:
			(n as Node3D).visible = false


## Cinematic over: the local hero (the one this peer owns) steps into the spot its actor ended on, facing the building,
## on the real ground clear of the others (van_arrival nudges the four spots apart), then every hero shows again.
## The camera hands back to the player camera, which looks the same way, so the cut is nearly invisible.
static func hand_off(c: CineMoment, tree: SceneTree) -> void:
	for n: Node in tree.get_nodes_in_group(&"players"):
		var p: Player = n as Player
		if p == null or not is_instance_valid(c):
			continue
		p.visible = true
		if not p.is_multiplayer_authority():
			continue
		var spot: Dictionary = c.call(&"hero_spot", p.color_index)
		p.global_position = (spot["pos"] as Vector3) + Vector3(0, 0.05, 0)
		p.velocity = Vector3.ZERO
		p.rotation.y = float(spot["yaw"])
		p.look_yaw = float(spot["yaw"])
		p.face_yaw_target = float(spot["yaw"])
		p.announce_teleport()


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
