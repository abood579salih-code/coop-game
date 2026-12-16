class_name ReviveInteractable
extends Interactable
## Child of every Player. Only usable by a teammate while that player is knocked out.

@onready var _player: Player = get_parent() as Player


func _ready() -> void:
	super()
	prompt = "Revive"


## A revive is a hold (docs/design/FUN_AND_DIFFICULTY.md 5b item 8), not a tap.
func get_hold_time(_by: Node3D) -> float:
	return DifficultyRules.revive_hold_s


func can_interact(by: Node3D) -> bool:
	return _player.knocked_out and by != _player


func interact(by: Node3D) -> void:
	_player.revive((by as Player).peer_id)
