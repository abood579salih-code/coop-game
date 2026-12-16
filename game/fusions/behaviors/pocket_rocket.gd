class_name PocketRocketFusion
extends FusionBehavior
## Shrink + Stretch. The Shrink player is mouse-sized for the fusion; the Stretch player presses their slot to
## fire them along their aim as a fast projectile. Rockets pass `laser_grid` areas without setting them off.

const SPEED: float = 32.0
const FLIGHT: float = 0.85
const IMMUNE_MS: int = 1500
const MAX_DIST: float = 12.0


func is_actor() -> bool:
	return role == &"stretch"


func on_start() -> void:
	if role == &"shrink":
		player.set_body_scale(ShrinkBehavior.SCALE)
		player.speed_mult = ShrinkBehavior.SPEED_MULT


func on_end() -> void:
	if role == &"shrink":
		player.set_body_scale(1.0)
		player.speed_mult = 1.0


func host_activate(aim: Dictionary) -> void:
	var partner: Player = null
	for n: Node in player.get_tree().get_nodes_in_group(&"players"):
		if (n as Player).peer_id == partner_id:
			partner = n as Player
	if partner == null or partner.global_position.distance_to(player.global_position) > MAX_DIST or partner.powers.fusion_def == null:
		Log.event("rocket_miss", {"by": player.peer_id})
		player.powers.host_miss(&"", "No target: your partner is out of reach")
		return
	var dir: Vector3 = flat_dir(aim)
	partner.laser_immune_until_msec = Time.get_ticks_msec() + IMMUNE_MS
	partner.powers.rpc_launch.rpc_id(partner.peer_id, dir * SPEED, FLIGHT)
	Log.event("rocket_launched", {"by": player.peer_id, "target": partner.peer_id})
