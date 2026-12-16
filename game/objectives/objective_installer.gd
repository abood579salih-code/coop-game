extends Node
## Swaps the local player's InputSource for an ObjectiveBot once the player exists (test only, see ObjectiveBot).


func _physics_process(_delta: float) -> void:
	for n: Node in get_tree().get_nodes_in_group(&"players"):
		var p: Player = n as Player
		if p == null or not p.is_multiplayer_authority() or p.input_source == null:
			continue
		var bot: ObjectiveBot = ObjectiveBot.new()
		bot.name = "ObjectiveBot"
		bot.player = p
		p.add_child(bot)
		var old: InputSource = p.input_source
		p.input_source = bot
		old.queue_free()
		Log.event("objective_bot", {"peer": p.peer_id})
		set_physics_process(false)
		return
