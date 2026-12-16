class_name StretchBehavior
extends PowerBehavior
## Grab a teammate (or a `stretchable` object) up to 12 m away and yank it to you.
## Quirk: two active stretchers within 3 m tangle their limbs and are both rooted for 2 s.

const RANGE: float = 12.0
const PULL_SPEED: float = 22.0
const TANGLE_DIST: float = 3.0
const TANGLE_ROOT: float = 2.0


func host_activate(aim: Dictionary) -> void:
	host_time_left = float(def.get("duration"))
	var t: Node3D = pick_target(player, aim, RANGE, &"stretchable")
	if t == null:
		Log.event("stretch_miss", {"by": player.peer_id})
		player.powers.host_miss(&"stretch")
		return
	player.powers.rpc_fx.rpc(&"stretch_vfx", player.global_position + Vector3.UP * 1.2, t.global_position + Vector3.UP * 0.9)
	var to_me: Vector3 = player.global_position - t.global_position
	var dist: float = to_me.length()
	if t is Player:
		var tp: Player = t as Player
		var travel: float = clampf((dist - 1.5) / PULL_SPEED, 0.1, 0.6)
		tp.powers.rpc_launch.rpc_id(tp.peer_id, to_me.normalized() * PULL_SPEED + Vector3.UP * 2.0, travel)
		Log.event("stretch_pull", {"by": player.peer_id, "target": tp.peer_id, "dist": snappedf(dist, 0.1)})
	elif t is RigidBody3D:
		(t as RigidBody3D).apply_central_impulse(to_me.normalized() * (t as RigidBody3D).mass * 12.0 + Vector3.UP * (t as RigidBody3D).mass * 2.0)
		Log.event("stretch_pull", {"by": player.peer_id, "target": String(t.name), "dist": snappedf(dist, 0.1)})


func host_tick(delta: float) -> void:
	super(delta)
	if host_time_left <= 0.0:
		return
	for n: Node in player.get_tree().get_nodes_in_group(&"players"):
		var q: Player = n as Player
		if q == null or q == player:
			continue
		var qb: PowerBehavior = q.powers.behaviors.get(&"stretch")
		if qb == null or qb.host_time_left <= 0.0:
			continue
		if q.global_position.distance_to(player.global_position) <= TANGLE_DIST:
			if BoothLoadout.consume_quirk_skip(player.get_tree(), player.peer_id):
				host_time_left = 0.0 # quirk_polish (Phone Booth): the limbs miss each other this once
				return
			host_time_left = 0.0
			qb.host_time_left = 0.0
			player.powers.rpc_root.rpc_id(player.peer_id, TANGLE_ROOT)
			q.powers.rpc_root.rpc_id(q.peer_id, TANGLE_ROOT)
			Log.event("limbs_tangled", {"a": player.peer_id, "b": q.peer_id})
			return
