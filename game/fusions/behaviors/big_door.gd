class_name BigDoorFusion
extends FusionBehavior
## Doodle + Grow. The Grow player is giant for the fusion; the Doodle player presses their slot to draw a doorway
## 3 m wide and 4 m tall (15 s) on a doodleable wall, big enough for a Grown player.

const W: int = 3
const H: int = 4
const OPEN_TIME: float = 15.0


func is_actor() -> bool:
	return role == &"doodle"


func on_start() -> void:
	if role == &"grow":
		player.set_body_scale(GrowBehavior.SCALE)


func on_end() -> void:
	if role == &"grow":
		player.set_body_scale(1.0)


func host_activate(aim: Dictionary) -> void:
	var h: Dictionary = DoodleBehavior.find_wall(player, aim)
	if h.is_empty():
		Log.event("doodle_miss", {"by": player.peer_id})
		return
	(h["wall"] as DoodleWall).open_at(h["pos"], W, H, OPEN_TIME)
