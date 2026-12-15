class_name FoodHandle
extends Interactable
## "Pick up" on a food crate (child of a LooseObject). The hero carries it in one hand (carried_id "food_<id>");
## Level03 puts it back down where they stand if they lose it (Phase, knocked out).

var crate: LooseObject


func _ready() -> void:
	super()
	interact_range = 2.2
	prompt = "Pick up the %s" % crate.object_id.trim_prefix("food_")


func _process(_delta: float) -> void:
	if crate != null:
		global_position = crate.global_position + Vector3(0, 0.5, 0)


func can_interact(player: Node3D) -> bool:
	var p: Player = player as Player
	return p != null and crate.visible and p.carried_id == &"" and not p.knocked_out


func interact(player: Node3D) -> void:
	var level: Level03 = crate.get_parent() as Level03
	if level != null:
		level.feeding.pick_up(player as Player, crate)
