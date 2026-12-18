class_name Cover
extends RefCounted
## Waist-high cover: StaticBody3D nodes in group "cover". Pure geometry queries (no physics): the closest point on each
## body's collision boxes, so it works headless and on every peer. Used by Player (in_cover, peek side) and guards (vis).

const GROUP: StringName = &"cover"


static func is_cover(node: Node) -> bool:
	return node != null and is_instance_valid(node) and node.is_in_group(GROUP)


## Closest cover to `world_pos` within `radius` metres (horizontal distance to the box edge).
## {} when none, else {node: StaticBody3D, point: Vector3 (closest point on the cover), normal: Vector3 (horizontal, from cover toward world_pos)}.
static func nearest(world_pos: Vector3, radius: float = 1.2, tree: SceneTree = null) -> Dictionary:
	if tree == null:
		tree = Engine.get_main_loop() as SceneTree
	if tree == null:
		return {}
	var best: Dictionary = {}
	var best_d: float = radius
	for n: Node in tree.get_nodes_in_group(GROUP):
		var body: StaticBody3D = n as StaticBody3D
		if body == null or not body.is_inside_tree():
			continue
		for c: Node in body.get_children():
			var cs: CollisionShape3D = c as CollisionShape3D
			if cs == null or cs.disabled or not (cs.shape is BoxShape3D):
				continue
			var box: BoxShape3D = cs.shape as BoxShape3D
			var xf: Transform3D = cs.global_transform
			var local: Vector3 = xf.affine_inverse() * world_pos
			var half: Vector3 = box.size * 0.5
			var clamped: Vector3 = Vector3(clampf(local.x, -half.x, half.x), clampf(local.y, -half.y, half.y), clampf(local.z, -half.z, half.z))
			var point: Vector3 = xf * clamped
			var flat: Vector3 = world_pos - point
			flat.y = 0.0
			var d: float = flat.length()
			if d < best_d or (best.is_empty() and d <= radius):
				best_d = d
				var nrm: Vector3 = flat.normalized() if d > 0.001 else Vector3.ZERO
				best = {"node": body, "point": point, "normal": nrm}
	return best


## Which side (+1 right of `yaw`, -1 left) has the open edge of the cover in `hit` (a nearest() result): walk along the
## cover face both ways and take the side whose end is closer. Defaults to +1.
static func open_side(hit: Dictionary, yaw: float, tree: SceneTree = null) -> float:
	if hit.is_empty():
		return 1.0
	var nrm: Vector3 = hit["normal"] as Vector3
	if nrm == Vector3.ZERO:
		return 1.0
	var right: Vector3 = Basis(Vector3.UP, yaw) * Vector3.RIGHT
	var along: Vector3 = nrm.cross(Vector3.UP).normalized()
	if along.dot(right) < 0.0:
		along = -along # along now points to the player's right
	var base: Vector3 = (hit["point"] as Vector3) + nrm * 0.03
	var free: Array[float] = [99.0, 99.0] # right, left
	for side: int in 2:
		var dir: Vector3 = along if side == 0 else -along
		for i: int in range(1, 41):
			if Cover.nearest(base + dir * (0.1 * i), 0.06, tree).is_empty():
				free[side] = 0.1 * i
				break
	return -1.0 if free[1] < free[0] - 0.01 else 1.0
