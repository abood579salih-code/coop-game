class_name PhaseBehavior
extends PowerBehavior
## Walk through `phaseable` walls for a few seconds. Quirk: you drop whatever you are carrying.
## If the timer runs out while you are inside a wall, the power lingers (up to 3 s) until you are clear.

const MAX_LINGER: float = 3.0

var _ending: bool = false
var _linger: float = 0.0


func _init() -> void:
	toggleable = true


func activate() -> void:
	super()
	_ending = false
	_linger = 0.0
	player.phasing = true
	_set_exceptions(true)


func deactivate() -> void:
	if active:
		_ending = true


func physics_tick(delta: float) -> void:
	if active and not _ending:
		super(delta)
	if active and _ending:
		_set_exceptions(false)
		if _linger < MAX_LINGER and player.test_move(player.global_transform, Vector3.ZERO):
			_set_exceptions(true)
			_linger += delta
		else:
			player.phasing = false
			_end()


func host_activate(_aim: Dictionary) -> void:
	if player.carried_id != &"" and BoothLoadout.consume_quirk_skip(player.get_tree(), player.peer_id):
		return # quirk_polish (Phone Booth): this time the hero keeps their grip
	if player.carried_id != &"":
		Log.event("dropped_carried", {"id": player.peer_id, "what": String(player.carried_id)})
		player.set_carried(&"")


func _set_exceptions(on: bool) -> void:
	for n: Node in player.get_tree().get_nodes_in_group(&"phaseable"):
		var b: PhysicsBody3D = n as PhysicsBody3D
		if b == null:
			continue
		if on:
			player.add_collision_exception_with(b)
		else:
			player.remove_collision_exception_with(b)
