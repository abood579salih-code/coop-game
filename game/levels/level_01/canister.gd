class_name Level01Canister
extends PowerPedestal
## A power canister in level 01. Behaves like the vault pedestal of the slice, except it only works once the gate in
## front of it (display case, vault door) is open. `gate_id` "" = free for the taking.

var gate_id: String = ""
## Feet must be at least this high (the Swap canister in the statue's crown: nobody grabs it from the plinth or the floor).
var min_feet_y: float = -INF


func can_interact(player: Node3D) -> bool:
	if player.global_position.y < min_feet_y:
		return false
	if gate_id != "":
		var level: Level01 = get_parent() as Level01
		if level != null and not level.is_gate_open(gate_id):
			return false
	return super(player)
