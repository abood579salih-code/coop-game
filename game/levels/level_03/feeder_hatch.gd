class_name FeederHatch
extends Interactable
## The feeder chute in the throat: drop the food you carry down to Gerald (FeedingPuzzle.feed).

var puzzle: FeedingPuzzle


func _ready() -> void:
	super()
	interact_range = 2.6
	prompt = "Feed Gerald"


func can_interact(player: Node3D) -> bool:
	var p: Player = player as Player
	return p != null and String(p.carried_id).begins_with("food_") and not puzzle.solved


func interact(player: Node3D) -> void:
	puzzle.feed(player as Player)
