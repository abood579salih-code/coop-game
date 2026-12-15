class_name SwapBehavior
extends PowerBehavior
## Trade places with the player (or `swappable` object) you are looking at, up to 25 m away.
## Quirk: only positions swap. Velocity is kept, so swapping mid-fall means you keep falling.

const RANGE: float = 25.0


func host_activate(aim: Dictionary) -> void:
	var t: Node3D = pick_target(player, aim, RANGE, &"swappable")
	if t == null:
		Log.event("swap_miss", {"by": player.peer_id})
		player.powers.host_miss(&"swap")
		return
	var mine: Vector3 = player.global_position
	var theirs: Vector3 = t.global_position
	player.powers.rpc_fx.rpc(&"swap_vfx", mine, theirs)
	if t is Player:
		player.get_tree().call_group(GuardSetup.GROUP, "notify_swap", player.peer_id, (t as Player).peer_id)
	player.powers.rpc_teleport.rpc_id(player.peer_id, theirs + Vector3.UP * 0.05)
	if t is Player:
		var tp: Player = t as Player
		tp.powers.rpc_teleport.rpc_id(tp.peer_id, mine + Vector3.UP * 0.05)
		Log.event("swap", {"a": player.peer_id, "b": tp.peer_id, "ax": snappedf(mine.x, 0.01), "az": snappedf(mine.z, 0.01), "bx": snappedf(theirs.x, 0.01), "bz": snappedf(theirs.z, 0.01)})
	else:
		t.global_position = mine
		Log.event("swap", {"a": player.peer_id, "b": String(t.name)})
