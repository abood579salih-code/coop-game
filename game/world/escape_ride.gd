class_name EscapeRide
extends Interactable
## Base for the two planted escapes' pay-off. The host validates the interaction and tells everyone to start a ride;
## the riding player's own peer moves its player along the path (owner authority), the host judges arrival by position.
## Optional `vehicle` (the car) is tweened to the destination and back on every peer.

@export var kind: String = "zipline"
var ride_from: Vector3 = Vector3.ZERO
var ride_to: Vector3 = Vector3.ZERO
var ride_time: float = 4.0
var hump: float = 0.0 ## extra height in the middle of the path
var vehicle: Node3D

var _rider: Player
var _t: float = 0.0
var _busy_until_msec: int = 0
var _single_use_at_a_time: bool = false


func can_interact(_player: Node3D) -> bool:
	if Game.phase != Game.Phase.GETAWAY or Game.planted_escape != kind:
		return false
	return not _single_use_at_a_time or Time.get_ticks_msec() >= _busy_until_msec


func interact(player: Node3D) -> void:
	var p: Player = player as Player
	if p.knocked_out:
		return
	Log.event("ride_started", {"kind": kind, "id": p.peer_id})
	_begin.rpc(p.peer_id)


@rpc("authority", "call_local", "reliable")
func _begin(peer: int) -> void:
	_busy_until_msec = Time.get_ticks_msec() + int((ride_time + 1.5) * 1000.0)
	if vehicle != null:
		Sfx.play_at(&"car_start", vehicle.global_position)
		var loop: Node3D = vehicle
		Sfx.emitter(loop, &"car_loop")
		get_tree().create_timer(ride_time + 1.5).timeout.connect(func() -> void:
			if is_instance_valid(loop):
				Sfx.remove_emitter(loop, &"car_loop"))
	if vehicle != null:
		var home: Vector3 = vehicle.global_position
		var tw: Tween = vehicle.create_tween()
		tw.tween_property(vehicle, "global_position", Vector3(ride_to.x, home.y, ride_to.z), ride_time)
		tw.tween_interval(1.0)
		tw.tween_property(vehicle, "global_position", home, 0.5)
	if peer != multiplayer.get_unique_id():
		return
	for n: Node in get_tree().get_nodes_in_group(&"players"):
		var p: Player = n as Player
		if p != null and p.peer_id == peer:
			_rider = p
			_t = 0.0
			if vehicle == null:
				Sfx.emitter(p, &"zipline_loop")


func _physics_process(delta: float) -> void:
	if _rider == null:
		return
	_t += delta
	var s: float = clampf(_t / ride_time, 0.0, 1.0)
	_rider.global_position = ride_from.lerp(ride_to, s) + Vector3.UP * hump * sin(PI * s)
	_rider.velocity = Vector3.ZERO
	if s >= 1.0:
		Log.event("ride_arrived", {"kind": kind, "id": _rider.peer_id})
		Sfx.remove_emitter(_rider, &"zipline_loop")
		_rider = null
