class_name Level03Canister
extends PowerPedestal
## A power canister in level 03. Works once its gate is open (vault pedestals) and, for the trolley canister, once the
## trolley has rolled to the west girder. Powers that are not built yet (Speed, Rewind, Gravity come with level 02's
## work) show a label but cannot be taken.

var gate_id: String = ""
## Extra condition set by Level03 (e.g. trolley at the girder). Empty = none.
var reachable: Callable = Callable()


func can_interact(player: Node3D) -> bool:
	if PowerRegistry.get_def(power_id) == null:
		return false
	var level: Level03 = get_parent() as Level03
	if gate_id != "" and level != null and not level.is_gate_open(gate_id):
		return false
	if reachable.is_valid() and not bool(reachable.call()):
		return false
	return super(player)
