extends SceneTree
## Level 01 greybox loads (the script-free scene, since autoloads do not exist under -s), has every marker the design asks for, and its navmesh connects the whole caper:
## spawn to the Centerpiece, to all three exits, and along every guard patrol.

const SCENE: String = "res://levels/level_01/level_01_greybox.tscn"

var _failures: int = 0
var _level: Node3D
var _map: RID


func _initialize() -> void:
	var packed: PackedScene = load(SCENE) as PackedScene
	if packed == null:
		print("FAIL test_level_01 (scene missing)")
		quit(1)
		return
	_level = packed.instantiate() as Node3D
	root.add_child(_level)
	_map = root.get_world_3d().navigation_map
	for i: int in 30: # the navigation map syncs a few frames after the region enters the tree
		await physics_frame
		await process_frame
		if NavigationServer3D.map_get_iteration_id(_map) >= 2:
			break

	_check(_level.get_node("SpawnPoints").get_child_count() == 4, "4 spawn points")
	_check(_level.has_node("Players") and _level.has_node("Spawner"), "World base nodes")
	_expect_group("canister", 6)
	_expect_group("prize", 1)
	_expect_group("exit_zone", 3)
	_expect_group("collapse_zone", 10)
	_expect_group("guard_spawn", 6)
	_expect_group("patrol_path", 4)
	_expect_group("escape_plant", 2)
	_expect_group("lever", 2)
	_expect_group("ladder", 3)
	_expect_group("laser_grid", 1)
	_expect_group("fusion_spot", 3)
	_expect_group("room_zone", 13)
	for t: int in [10, 25, 40, 50, 70]:
		_check(not _in_group("collapse_floor_t%d" % t).is_empty(), "collapse floors for t=%d" % t)

	# Every spawn point stands on solid floor.
	var space: PhysicsDirectSpaceState3D = root.get_world_3d().direct_space_state
	for sp: Node3D in _level.get_node("SpawnPoints").get_children():
		var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(sp.global_position, sp.global_position + Vector3.DOWN * 3)
		_check(not space.intersect_ray(q).is_empty(), "floor under %s" % sp.name)

	# Navmesh: the caper is walkable end to end (gates are not baked in, so this is the "everything open" graph).
	var nav: NavigationRegion3D = _level.get_node("Nav") as NavigationRegion3D
	_check(nav.navigation_mesh != null and nav.navigation_mesh.get_polygon_count() > 100, "baked navmesh")
	var spawn: Vector3 = (_level.get_node("SpawnPoints/S0") as Node3D).global_position
	var prize: Vector3 = (_level.get_tree().get_first_node_in_group("prize") as Node3D).global_position
	_reach(spawn, prize, "spawn to Centerpiece")
	for ex: Node3D in _in_group("exit_zone"):
		_reach(prize, ex.global_position + Vector3.DOWN * 1.5, "Centerpiece to %s" % ex.name) # zone boxes are 3 m tall
	for can: Node3D in _in_group("canister"):
		if can.get_meta("power") != "swap": # Swap sits 10.5 m up on the statue
			var at_floor: Vector3 = can.global_position
			at_floor.y = 6.0 if can.get_meta("floor") == "upper" else 0.0
			_reach(spawn, at_floor, "spawn to %s" % can.name)
	# The street Big Guy suit (Level01.SUIT_OFFSET from the van marker: 4.5 m south of it) is on the navmesh and reachable from spawn.
	var van_marker: Vector3 = (_level.get_node("Markers/van") as Node3D).global_position
	var suit_at: Vector3 = Vector3(van_marker.x, 0.0, van_marker.z + 4.5)
	_check(NavigationServer3D.map_get_closest_point(_map, suit_at).distance_to(suit_at) < 0.6, "Big Guy suit spot is on the navmesh")
	_reach(spawn, suit_at, "spawn to Big Guy suit")
	_reach(suit_at, Vector3(67.0, 0.3, 47.0), "Big Guy suit to Doorman Dale's door (street side)")
	_reach(spawn, (_level.get_node("Markers/holding_cell") as Node3D).global_position, "spawn to holding cell")
	for path: Path3D in _in_group("patrol_path"):
		var n: int = path.curve.point_count
		_check(n >= 2, "%s has waypoints" % path.get_parent().name)
		for i: int in n:
			_reach(path.curve.get_point_position(i), path.curve.get_point_position((i + 1) % n),
				"%s leg %d" % [path.get_parent().name, i])
	for g: Node3D in _in_group("guard_spawn"):
		var start: Vector3 = (g.get_node("Start") as Node3D).global_position
		_check(NavigationServer3D.map_get_closest_point(_map, start).distance_to(start) < 0.6, "%s starts on the navmesh" % g.name)

	# Gates: every closed thing the core game opens, findable by id.
	var gate_ids: Dictionary = {}
	for g: Node in _in_group("gate"):
		gate_ids[g.get_meta("gate_id")] = int(gate_ids.get(g.get_meta("gate_id"), 0)) + 1
	for id: String in ["dock_shutter", "vault_door", "d_lob_cells", "turnstile", "skylight", "giftshop_window"]:
		_check(gate_ids.get(id, 0) == 1, "gate %s" % id)
	_check(gate_ids.get("gallery_cases", 0) == 2, "both display cases share one gate id")

	# The runtime copy of the level data (res://) must equal the design JSON the generator reads.
	var docs: String = ProjectSettings.globalize_path("res://").path_join("../docs/levels/level_01_opening_night.json")
	if FileAccess.file_exists(docs):
		_check(FileAccess.get_file_as_string(docs) == FileAccess.get_file_as_string("res://levels/level_01/level_01.json"),
			"res://levels/level_01/level_01.json equals docs/levels/level_01_opening_night.json")

	# The collapse length is data driven: difficulty.collapse_seconds (48 s after the 2026-12-16 playtest).
	var jd: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://levels/level_01/level_01.json"))
	_check(jd is Dictionary and is_equal_approx(float((jd as Dictionary).get("difficulty", {}).get("collapse_seconds", 0)), 48.0), "level_01.json difficulty.collapse_seconds is 48")

	_level.queue_free()
	print("PASS test_level_01" if _failures == 0 else "FAIL test_level_01 (%d)" % _failures)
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
