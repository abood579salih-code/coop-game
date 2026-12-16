extends SceneTree
## Floor drop: a hero-sized capsule dropped from y=2 over a grid covering the street, the building and its surroundings must land
## near ground (y=0) or upper floor (y=6) and never go below -0.5. Includes the two points where explore bots fell out.
## Runs under -s (no autoloads); loads the level the way test_decor_collision.gd does.

const SCENE: String = "res://levels/level_01/level_01_greybox.tscn"
const EXTRA: Array[Vector2] = [Vector2(6.4, 56.5), Vector2(60.9, -5.7), Vector2(6.4, 57.5), Vector2(60.9, -6.5)]

var _failures: int = 0


func _initialize() -> void:
	var level: Node3D = (load(SCENE) as PackedScene).instantiate() as Node3D
	root.add_child(level)
	for i: int in 5:
		await physics_frame
	var profile: RefCounted = DressProfiles.make("level_01", level)
	SurfaceTags.apply(level, profile)
	DecorCollision.begin(false)
	Level01Dresser.apply(level)
	DecorCollision.build(level)
	for i: int in 3:
		await physics_frame
	var pts: Array[Vector2] = []
	for x: int in range(-4, 85, 4):
		for z: int in range(-8, 60, 4):
			pts.append(Vector2(x + 0.4, z + 0.5))
	pts.append_array(EXTRA)
	var space: PhysicsDirectSpaceState3D = root.get_world_3d().direct_space_state
	var bad: int = 0
	for p: Vector2 in pts:
		var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, 2.0, p.y), Vector3(p.x, -30.0, p.y))
		q.collision_mask = 0xFFFFFFFF
		var hit: Dictionary = space.intersect_ray(q)
		if hit.is_empty():
			# Beyond the floor edge: must be sealed off by the boundary wall (ray from the nearest floor point).
			var edge := Vector3(clampf(p.x, 0.5, 83.5), 1.0, clampf(p.y, -3.5, 55.5))
			var side := PhysicsRayQueryParameters3D.create(edge, Vector3(p.x, 1.0, p.y))
			var wall: Dictionary = space.intersect_ray(side)
			if wall.is_empty() or not str((wall["collider"] as Node).get_path()).contains("Boundary"):
				bad += 1
				print("OPEN VOID at (%.1f, %.1f)" % [p.x, p.y])
			continue
		var y: float = (hit["position"] as Vector3).y
		if y < -0.5:
			bad += 1
			print("LOW %.2f under (%.1f, %.1f) %s" % [y, p.x, p.y, (hit["collider"] as Node).get_path()])
	# The two bot fall-through points: a body dropped there must land at y~0 (or be sealed off by the boundary), never fall through.
	for p: Vector2 in EXTRA:
		var drop := PhysicsRayQueryParameters3D.create(Vector3(p.x, 2.0, p.y), Vector3(p.x, -30.0, p.y))
		drop.collision_mask = 0xFFFFFFFF
		var h: Dictionary = space.intersect_ray(drop)
		print("drop at (%.1f, %.1f): %s" % [p.x, p.y, "no ground (sealed by wall)" if h.is_empty() else "lands y=%.2f" % (h["position"] as Vector3).y])
		if not h.is_empty():
			_check(absf((h["position"] as Vector3).y) < 0.3, "drop at (%.1f, %.1f) lands at y~0, got %.2f" % [p.x, p.y, (h["position"] as Vector3).y])
	_check(bad == 0, "every probe point has ground at or above -0.5 (%d of %d bad)" % [bad, pts.size()])
	# A capsule walking off each edge is stopped by the boundary before leaving the floor.
	var shape := CapsuleShape3D.new()
	shape.radius = 0.4
	shape.height = 1.8
	for p: Vector2 in EXTRA:
		var from := Vector3(clampf(p.x, 0.5, 83.5), 1.0, clampf(p.y, -3.5, 55.5))
		var params := PhysicsShapeQueryParameters3D.new()
		params.shape = shape
		params.transform = Transform3D(Basis(), from)
		params.motion = Vector3(p.x, 1.0, p.y) - from + (Vector3(p.x, 1.0, p.y) - from).normalized() * 3.0
		var rest: PackedFloat32Array = space.cast_motion(params)
		print("capsule toward (%.1f,%.1f) stops at fraction %.2f" % [p.x, p.y, rest[0]])
		_check(rest[0] < 1.0, "capsule blocked before leaving the map toward (%.1f, %.1f)" % [p.x, p.y])
	print("FAIL" if _failures > 0 else "PASS", " test_floor_drop")
	quit(1 if _failures > 0 else 0)


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failures += 1
		print("FAIL: ", what)
