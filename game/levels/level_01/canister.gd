class_name Level01Canister
extends PowerPedestal
## A power canister in level 01. Behaves like the vault pedestal of the slice, except it only works once the gate in
## front of it (display case, vault door) is open. `gate_id` "" = free for the taking.

var gate_id: String = ""


func can_interact(player: Node3D) -> bool:
	if gate_id != "":
		var level: Level01 = get_parent() as Level01
		if level != null and not level.is_gate_open(gate_id):
			return false
	return super(player)
