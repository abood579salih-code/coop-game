class_name Interactable
extends Node3D
## Base for anything a player can interact with. Players request interaction via RPC; the host validates
## (can_interact + range) in try_interact() and then calls interact(player) on the host only.
## Subclasses override interact() and optionally can_interact(). Replicate results yourself (RPC or synchronizer).

const GROUP: StringName = &"interactable"
const RANGE_SLACK: float = 0.75 ## host tolerance for owner-authoritative position lag

@export var interact_range: float = 2.5
@export var prompt: String = "Interact"


func _ready() -> void:
	add_to_group(GROUP)


## Override: extra conditions (state, who is asking). Runs locally for prompts and on the host for validation.
func can_interact(_player: Node3D) -> bool:
	return true


## Override: runs on the host only, after validation.
func interact(_player: Node3D) -> void:
	pass


func in_range(player: Node3D, slack: float = 0.0) -> bool:
	return player.global_position.distance_to(global_position) <= interact_range + slack


## Host entry point. Returns true if the interaction happened.
func try_interact(player: Node3D) -> bool:
	if not can_interact(player) or not in_range(player, RANGE_SLACK):
		return false
	interact(player)
	return true
