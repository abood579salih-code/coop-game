class_name LedgeProbe
extends RefCounted
## Finds a climbable ledge in front of a player: a wall in front at chest height, a flat top within reach, and room
## for the (standing) capsule on top. Rays and one shape query only, run on the owner's physics tick while the
## player is airborne or pressing jump toward a wall. Heights scale with body_scale (a giant mantles taller ledges).


## Returns {} or {"dest": Vector3 (feet position on the ledge), "height": float (top above the feet), "top_y": float}.
static func find(p: Player, dir: Vector3, t: MovementTuning) -> Dictionary:
	var s: float = p.body_scale
	var space: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
	var feet: Vector3 = p.global_position
	var r: float = 0.4 * s
	var ex: Array[RID] = [p.get_rid()]
	var chest: Vector3 = feet + Vector3.UP * (0.9 * s)
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(chest, chest + dir * (r + t.mantle_reach * s), p.collision_mask, ex)
	var hit: Dictionary = space.intersect_ray(q)
	if hit.is_empty() or hit["collider"] is CharacterBody3D:
		return {}
	var n: Vector3 = hit["normal"]
	if absf(n.y) > 0.35:
		return {}
	var inward: Vector3 = -Vector3(n.x, 0.0, n.z).normalized()
	var hp: Vector3 = hit["position"]
	var top_from: Vector3 = Vector3(hp.x + inward.x * 0.25, feet.y + (t.mantle_max_ledge + 0.1) * s, hp.z + inward.z * 0.25)
	# Head-height approach must be free (nothing between the player's column and the point above the ledge).
	var head_q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(Vector3(feet.x, top_from.y, feet.z), top_from, p.collision_mask, ex)
	if not space.intersect_ray(head_q).is_empty():
		return {}
	var down_q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(top_from, top_from + Vector3.DOWN * ((t.mantle_max_ledge + 0.1) * s), p.collision_mask, ex)
	var top: Dictionary = space.intersect_ray(down_q)
	if top.is_empty() or (top["normal"] as Vector3).y < 0.7 or top["collider"] is CharacterBody3D:
		return {}
	var top_y: float = (top["position"] as Vector3).y
	var h: float = top_y - feet.y
	if h < t.mantle_min_ledge * s or h > t.mantle_max_ledge * s:
		return {}
	if top_y - p.ground_y() > t.mantle_max_above_ground * s:
		return {}
	var dest: Vector3 = Vector3(hp.x + inward.x * (r + 0.12), top_y + 0.02, hp.z + inward.z * (r + 0.12))
	var stand_h: float = minf(1.8 * s, Player.MAX_COLLIDER_HEIGHT)
	var cap: CapsuleShape3D = CapsuleShape3D.new()
	cap.radius = r * 0.9
	cap.height = stand_h * 0.95
	var sq: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	sq.shape = cap
	sq.collision_mask = p.collision_mask
	sq.exclude = ex
	for at: Vector3 in [Vector3(feet.x, top_y + 0.02, feet.z), dest]:
		sq.transform = Transform3D(Basis.IDENTITY, at + Vector3.UP * (stand_h * 0.5 + 0.03))
		if not space.intersect_shape(sq, 1).is_empty():
			return {}
	var floor_q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(dest + Vector3.UP * 0.3, dest + Vector3.DOWN * 0.3, p.collision_mask, ex)
	if space.intersect_ray(floor_q).is_empty():
		return {}
	return {"dest": dest, "height": h, "top_y": top_y}
