class_name WindowSmash
extends Interactable
## The gift shop window (JSON `giftshop_window`): the way out the back once the front door shutter drops. Smashing takes a
## HOLD of DifficultyRules.window_smash_hold_s (instant for a Grown hero) and is loud. Opens the level gate for everyone.

const GATE_ID: String = "giftshop_window"


func _ready() -> void:
	super()
	prompt = "Smash the window"
	interact_range = 2.6


func get_hold_time(player: Node3D) -> float:
	var p: Player = player as Player
	if p != null and p.body_scale > 1.5:
		return 0.0 # Grown: just walk through it
	return DifficultyRules.window_smash_hold_s


func can_interact(player: Node3D) -> bool:
	var p: Player = player as Player
	var level: Level01 = get_parent() as Level01
	return p != null and not p.knocked_out and not p.caged and level != null and not level.is_gate_open(GATE_ID)


func interact(player: Node3D) -> void:
	Log.event("window_smashed", {"by": (player as Player).peer_id})
	_smash.rpc()
	Game.report_noise.rpc_id(1, global_position, DifficultyRules.window_noise_radius_m)


@rpc("authority", "call_local", "reliable")
func _smash() -> void:
	var level: Level01 = get_parent() as Level01
	if level != null:
		level.set_gate_open(GATE_ID, true)
	GadgetFx.play_at(self, &"glass_smash", global_position, 3.0)
	GadgetFx.burst(self, global_position, Color(0.75, 0.95, 1.0, 0.85), 40, 5.0, 0.12, 1.0, 180.0, -12.0)
