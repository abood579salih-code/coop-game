class_name PhoneBoothSite
extends Interactable
## The interactable at the Phone Booth prop (level 01 marker `phone_booth`; the mesh, light and decor collision come from the
## art dresser). Host only: a hero presses interact, BoothHub checks the rules and opens the booth for the whole crew.
## A refusal (alarm, already used, wrong phase) is told to the hero who asked as a toast.

var hub: BoothHub


func _init() -> void:
	prompt = "Use the Phone Booth"
	interact_range = 2.2


func _ready() -> void:
	super()
	add_to_group(&"phone_booth_site")


func interact(player: Node3D) -> void:
	if hub == null or not multiplayer.is_server():
		return
	var why: String = hub.host_try_open(player)
	var p: Player = player as Player
	if why != "":
		Log.event("booth_refused", {"id": p.peer_id if p != null else 0, "why": why})
		if p != null and p.powers != null:
			p.powers.rpc_toast.rpc_id(p.peer_id, why)
