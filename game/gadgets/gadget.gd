class_name Gadget
extends Interactable
## Base for the heist gadgets. Host-authoritative like every Interactable: the host validates in try_interact(), changes
## state, and broadcasts it with an `@rpc("authority", "call_local", "reliable")` function. Late joiners get the state
## through `_sync_to(peer)` (override it), called on the host when a peer registers. Gadgets are created with the same
## node name on every peer (by the level script), so RPC paths match.


func _ready() -> void:
	super()
	if Net.player_joined.is_connected(_on_peer_joined):
		return
	Net.player_joined.connect(_on_peer_joined)


func _on_peer_joined(peer_id: int, _info: Dictionary) -> void:
	if peer_id != 1 and Net.is_online and multiplayer.is_server() and is_inside_tree():
		_sync_to(peer_id)


## Override: send the current state to a late joiner with rpc_id(peer, ...).
func _sync_to(_peer: int) -> void:
	pass


func is_host() -> bool:
	return not Net.is_online or multiplayer.is_server()


func find_player(peer: int) -> Player:
	if peer <= 0 or not is_inside_tree():
		return null
	for n: Node in get_tree().get_nodes_in_group(&"players"):
		var p: Player = n as Player
		if p != null and p.peer_id == peer:
			return p
	return null


## The player this peer controls, or null.
func local_player() -> Player:
	if not is_inside_tree():
		return null
	for n: Node in get_tree().get_nodes_in_group(&"players"):
		var p: Player = n as Player
		if p != null and p.is_multiplayer_authority():
			return p
	return null


## Camera shake for the local player only, scaled down with distance.
func shake_near(pos: Vector3, amount: float, radius: float = 12.0) -> void:
	var me: Player = local_player()
	if me == null:
		return
	var d: float = me.global_position.distance_to(pos)
	if d < radius:
		CameraShake.add(amount * (1.0 - d / radius))


## The sender of the current RPC as a peer id (1 when called locally on the host).
func rpc_sender() -> int:
	var s: int = multiplayer.get_remote_sender_id()
	return 1 if s == 0 else s
