class_name FusionBehavior
extends PowerBehavior
## Base for fusion behaviors. Instantiated on every peer for each participant when the fusion starts.
## on_start / on_end / physics_tick run on the owning peer; activate() is the owner-side part of the fusion action
## (pressing the actor's slot), host_activate() the host-side part. `role` = the recipe power this player contributed.

var partner_id: int = 0


## True if pressing this player's matching slot triggers the fusion action.
func is_actor() -> bool:
	return false


func on_start() -> void:
	pass


func on_end() -> void:
	pass


func activate() -> void:
	pass


func physics_tick(_delta: float) -> void:
	pass
