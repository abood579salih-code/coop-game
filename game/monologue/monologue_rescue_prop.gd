class_name MonologueRescueProp
extends Interactable
## Drop one near where the caught hero is shown (the villain's TV / intercom / throne). A teammate who interacts
## with it ends the monologue early = rescue. Host-validated like every Interactable.

@export var monologue_path: NodePath = ^"" ## the Monologue node; or set `monologue` from code
var monologue: Monologue = null


func _ready() -> void:
	super()
	prompt = "Free them!"
	interact_range = 3.0
	if monologue == null and not monologue_path.is_empty():
		monologue = get_node_or_null(monologue_path) as Monologue


func can_interact(player: Node3D) -> bool:
	if monologue == null or not monologue.active:
		return false
	var pid: Variant = player.get("peer_id")
	return pid == null or int(pid) != monologue.peer_id ## the caught hero cannot free themselves


func interact(player: Node3D) -> void:
	if monologue != null:
		var pid: Variant = player.get("peer_id")
		monologue.rescue(int(pid) if pid != null else 0)
