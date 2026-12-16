class_name CellBars
extends Interactable
## The holding-cell bars (JSON door `d_lob_cells`). Caught heroes are put behind them (GuardSetup closes them); any free
## teammate who HOLDS interact for DifficultyRules.rescue_hold_s opens them and frees everyone inside.
## Host validates and times the hold (Player._request_hold); the open/close state replicates through the level's gate.

const GATE_ID: String = "d_lob_cells"

var is_open: bool = false


func _ready() -> void:
	super()
	add_to_group(HoldingCells.BARS_GROUP)
	prompt = "Open the cell bars"


func get_hold_time(_player: Node3D) -> float:
	return DifficultyRules.rescue_hold_s


func can_interact(player: Node3D) -> bool:
	var p: Player = player as Player
	return p != null and not p.caged and not p.knocked_out and not is_open and HoldingCells.caged_count(get_tree()) > 0


func interact(player: Node3D) -> void:
	var by: int = (player as Player).peer_id
	var freed: int = 0
	for p: Player in HoldingCells.caged_players(get_tree()):
		p.free_from_cell(by)
		freed += 1
	Log.event("cell_bars_opened", {"by": by, "freed": freed})
	_set_open.rpc(true)


## Host (call_group from GuardSetup): a new hero was put inside, shut the bars again.
func close_bars() -> void:
	if is_open and (not Net.is_online or multiplayer.is_server()):
		_set_open.rpc(false)


@rpc("authority", "call_local", "reliable")
func _set_open(v: bool) -> void:
	is_open = v
	var level: Level01 = get_parent() as Level01
	if level != null:
		level.set_gate_open(GATE_ID, v)
