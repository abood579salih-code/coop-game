class_name CarryGrabInteractable
extends Interactable
## Child of every Player. While that player carries the heavy prize, a teammate standing close can grab on (a second holder:
## both walk at full walk speed, see DifficultyRules). The same key lets go again.

@onready var _player: Player = get_parent() as Player


func _ready() -> void:
	super()
	prompt = "Grab on"
	interact_range = 2.0


func _prize() -> VaultPrize:
	return get_tree().get_first_node_in_group(VaultPrize.PRIZE_GROUP) as VaultPrize


func can_interact(by: Node3D) -> bool:
	var b: Player = by as Player
	var prize: VaultPrize = _prize()
	if b == null or b == _player or prize == null or not DifficultyRules.heavy_prize or b.knocked_out or b.caged:
		return false
	if prize.carrier != _player.peer_id or _player.carried_id != VaultPrize.CARRY_ID:
		return false
	if prize.helper == b.peer_id:
		prompt = "Let go of the prize"
		return true
	prompt = "Grab on (carry it together)"
	return prize.helper == 0 and b.carried_id == &"" and VaultPrize._flat_gap(b, _player) <= DifficultyRules.duo_max_gap_m


func interact(by: Node3D) -> void:
	var prize: VaultPrize = _prize()
	if prize != null:
		prize.toggle_helper((by as Player).peer_id)
