extends SceneTree
## Level 00 "Orientation Day" greybox: loads (script-free scene, no autoloads under -s), has every marker the tutorial
## script needs, each spawn stands on floor, and the navmesh connects the course end to end: car park to every
## dispenser, up the stairs to the Mug, and back out to the car park. Also keeps the runtime JSON equal to the design.

const SCENE: String = "res://levels/level_00/level_00_greybox.tscn"

var _failures: int = 0
var _level: Node3D
var _map: RID


func _initialize() -> void:
	var packed: PackedScene = load(SCENE) as PackedScene
	if packed == null:
		print("FAIL test_level_00 (scene missing)")
		quit(1)
		return
	_level = packed.instantiate() as Node3D
	root.add_child(_level)
	_map = root.get_world_3d().navigation_map
	for i: int in 30:
		await physics_frame
		await process_frame
		if NavigationServer3D.map_get_iteration_id(_map) >= 2:
			break

	_check(_level.get_node("SpawnPoints").get_child_count() == 4, "4 spawn points")
	_check(_level.has_node("Players") and _level.has_node("Spawner"), "World base nodes")
	_expect_group("canister", 6)
	_expect_group("prize", 1)
	_expect_group("bank_lever", 5)
	_expect_group("guard_spawn", 3)
	_expect_group("patrol_path", 2)
	_expect_group("fusion_spot", 3)
	_expect_group("room_zone", 10)
	_expect_group("exit_zone", 1)
	for t: int in [5, 15, 22]:
		_check(not _in_group("collapse_t%d" % t).is_empty(), "getaway props for t=%d" % t)
	for id: String in ["plant_cone", "boom_button", "boom_gate", "intercom", "timeout", "trust_monitor", "vent_button",
			"ceiling_handle", "rocket_pad", "buzzer", "buddy", "steve", "art_button", "bigdoor_spot", "mug", "cage"]:
		_check(_level.has_node("Markers/" + id), "marker " + id)
	_check((_level.get_node("Markers/buzzer") as Node3D).global_position.y > 9.0, "buzzer is out of Stretch reach (10 m)")
	_check((_level.get_node("Markers/ceiling_handle") as Node3D).global_position.y > 4.5, "ceiling handle is out of jump reach")

	var space: PhysicsDirectSpaceState3D = root.get_world_3d().direct_space_state
	for sp: Node3D in _level.get_node("SpawnPoints").get_children():
		var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(sp.global_position, sp.global_position + Vector3.DOWN * 3)
		_check(not space.intersect_ray(q).is_empty(), "floor under %s" % sp.name)
	# The vent slot: open at 0.25 m (shrunk heroes), solid at 1 m (everyone else).
	var vb: Vector3 = (_level.get_node("Markers/vent_button") as Node3D).global_position
	_check(space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(vb.x, 0.25, vb.z - 2.0), Vector3(vb.x, 0.25, vb.z - 0.3))).is_empty(), "vent slot is open low down")
	_check(not space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(vb.x, 1.0, vb.z - 2.0), Vector3(vb.x, 1.0, vb.z - 0.3))).is_empty(), "vent is walled above 0.5 m")

	var nav: NavigationRegion3D = _level.get_node("Nav") as NavigationRegion3D
	_check(nav.navigation_mesh != null and nav.navigation_mesh.get_polygon_count() > 100, "baked navmesh")
	var spawn: Vector3 = (_level.get_node("SpawnPoints/S0") as Node3D).global_position
	var mug: Vector3 = (_level.get_node("Markers/mug") as Node3D).global_position
	mug += Vector3(0, -0.8, 2.0) # floor in front of the desk (the desk top is a navmesh island of its own)
	_reach(spawn, mug, "car park to the Mug (stairs)")
	_reach(mug, (_level.get_node("Markers/timeout") as Node3D).global_position, "Mug to Reception (long way)")
	for can: Node3D in _in_group("canister"):
		_reach(spawn, can.global_position, "car park to " + String(can.name))
	for path: Path3D in _in_group("patrol_path"):
		var n: int = path.curve.point_count
		for i: int in n:
			_reach(path.curve.get_point_position(i), path.curve.get_point_position((i + 1) % n), "%s leg %d" % [path.get_parent().name, i])

	# Heroes spawn facing the first waypoint (the jump barrier), not the car park's north wall.
	var bar_pos: Vector3 = (_level.get_node("Nav/Props/Barrier_0") as Node3D).global_position
	for sp: Node3D in _level.get_node("SpawnPoints").get_children():
		var fwd: Vector3 = -sp.global_transform.basis.z
		var to_bar: Vector3 = Vector3(bar_pos.x - sp.global_position.x, 0.0, bar_pos.z - sp.global_position.z).normalized()
		_check(Vector3(fwd.x, 0.0, fwd.z).normalized().dot(to_bar) > 0.99, "%s spawn faces the first waypoint (dot %.3f)" % [sp.name, fwd.dot(to_bar)])
		_check(sp.rotation.y != 0.0 and fwd.dot(Vector3.FORWARD) < 0.6, "%s spawn does not face the north wall" % sp.name)

	var gate_ids: Dictionary = {}
	for g: Node in _in_group("gate"):
		gate_ids[g.get_meta("gate_id")] = int(gate_ids.get(g.get_meta("gate_id"), 0)) + 1
	for id: String in ["front_door", "d_trust_lab", "d_lab_gym", "d_gym_crafts", "d_gym_heavy", "d_gym_rec", "shutter", "fire_exit", "boom_gate"]:
		_check(gate_ids.get(id, 0) == 1, "gate " + id)
	_check(gate_ids.get("cage", 0) == 2, "cage has two barred sides")

	var docs: String = ProjectSettings.globalize_path("res://").path_join("../docs/levels/level_00_orientation_day.json")
	if FileAccess.file_exists(docs):
		_check(FileAccess.get_file_as_string(docs) == FileAccess.get_file_as_string("res://levels/level_00/level_00.json"),
			"res://levels/level_00/level_00.json equals docs/levels/level_00_orientation_day.json")

	_level.queue_free()
	print("PASS test_level_00" if _failures == 0 else "FAIL test_level_00 (%d)" % _failures)
	quit(1 if _failures > 0 else 0)


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failures += 1
		print("  FAIL: ", what)


func _in_group(group: String) -> Array[Node]:
	return _level.get_tree().get_nodes_in_group(group)


func _expect_group(group: String, count: int) -> void:
	var n: int = _in_group(group).size()
	_check(n == count, "group %s: expected %d, got %d" % [group, count, n])


func _reach(from: Vector3, to: Vector3, what: String) -> void:
	var path: PackedVector3Array = NavigationServer3D.map_get_path(_map, from, to, true)
	var target: Vector3 = NavigationServer3D.map_get_closest_point(_map, to)
	var ok: bool = path.size() >= 2 and path[path.size() - 1].distance_to(target) < 0.5 and target.distance_to(to) < 2.5
	_check(ok, "no walkable route: " + what)
