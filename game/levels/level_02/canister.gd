class_name Level02Canister
extends PowerPedestal
## A power canister in level 02. Works like the slice pedestal, except it only works once the gate in front of it
## (the Midnight Door for Grow and Phase) is open. `gate_id` "" = free for the taking.

var gate_id: String = ""


func can_interact(player: Node3D) -> bool:
	if gate_id != "":
		var level: Level02 = get_parent() as Level02
		if level != null and not level.is_gate_open(gate_id):
			return false
	return super(player)
