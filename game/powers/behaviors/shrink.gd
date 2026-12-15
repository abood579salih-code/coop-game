class_name ShrinkBehavior
extends PowerBehavior
## Mouse-sized (0.2), slower, fits vents. Quirk: a full-size player standing on you knocks you out for 3 s.

const SCALE: float = 0.2
const SPEED_MULT: float = 0.5
const STEPPED_ON_KO: float = 3.0


func _init() -> void:
	toggleable = true


func activate() -> void:
	super()
	player.set_body_scale(SCALE)
	player.speed_mult = SPEED_MULT


func _end() -> void:
	player.set_body_scale(1.0)
	player.speed_mult = 1.0
	super()


## Host: called every tick for every player; knocks out `victim` if it is shrunk and someone full-size is on its head.
static func host_step_check(victim: Player) -> void:
	if victim.knocked_out or victim.body_scale > 0.5:
		return
	for n: Node in victim.get_tree().get_nodes_in_group(&"players"):
		var q: Player = n as Player
		if q == null or q == victim or q.body_scale < 0.8:
			continue
		var d: Vector3 = q.global_position - victim.global_position
		if Vector2(d.x, d.z).length() < 0.4 * q.body_scale + 0.1 and d.y > 0.1 and d.y < 0.8:
			victim.knock_out(STEPPED_ON_KO)
			Log.event("stepped_on", {"victim": victim.peer_id, "by": q.peer_id})
			return
