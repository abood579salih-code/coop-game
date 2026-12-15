class_name HazardPad
extends Area3D
## Test hazard: the host knocks out any player who steps on it.


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node3D) -> void:
	if not multiplayer.is_server():
		return
	var p: Player = body as Player
	if p != null:
		p.knock_out()
