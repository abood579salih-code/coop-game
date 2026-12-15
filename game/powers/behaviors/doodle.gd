class_name DoodleBehavior
extends PowerBehavior
## Draw a door (or, looking up, a ladder) on a `doodleable` wall; it is real for guards too (see DoodleWall).

const REACH: float = 6.0
const DOOR_W: int = 1
const DOOR_H: int = 2
const DOOR_TIME: float = 10.0
const LADDER_PITCH: float = 0.35


## Ray from chest height along the horizontal aim; returns {"wall": DoodleWall, "pos": Vector3, "normal": Vector3} or {}.
static func find_wall(user: Player, aim: Dictionary) -> Dictionary:
	var origin: Vector3 = user.global_position + Vector3.UP * (0.9 * user.body_scale)
	var hit: Dictionary = ray(user, origin, origin + flat_dir(aim) * REACH)
	if hit.is_empty() or not (hit["collider"] as Node).is_in_group(&"doodleable"):
		return {}
	return {"wall": hit["collider"], "pos": hit["position"], "normal": hit["normal"]}


func host_activate(aim: Dictionary) -> void:
	var h: Dictionary = find_wall(player, aim)
	if h.is_empty():
		Log.event("doodle_miss", {"by": player.peer_id})
		player.powers.host_miss(&"doodle", "No wall to doodle on")
		return
	var wall: DoodleWall = h["wall"] as DoodleWall
	player.powers.rpc_fx.rpc(&"doodle_vfx", h["pos"], h["normal"])
	if float(aim.get("pitch", 0.0)) <= LADDER_PITCH: # guards come to stare at a door that was not there
		player.get_tree().call_group(GuardSetup.GROUP, "add_lure", h["pos"], &"door", 6.0)
	if float(aim.get("pitch", 0.0)) > LADDER_PITCH:
		wall.ladder_at(h["pos"], h["normal"], DOOR_TIME)
	else:
		wall.open_at(h["pos"], DOOR_W, DOOR_H, DOOR_TIME)
