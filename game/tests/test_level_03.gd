extends SceneTree
## Level 03 greybox loads (the script-free scene, since autoloads do not exist under -s), has every marker the design
## asks for, and its navmesh connects each floor: the pier to the deck by the gangway, the rooms of the deck, hull and
## gut among themselves (floors are joined by ladders, which are climb volumes, not navmesh), and every guard patrol.

const SCENE: String = "res://levels/level_03/level_03_greybox.tscn"
const FLOOR_Y: Dictionary = {"quay": 0.0, "deck": 6.0, "hull": -3.0, "gut": -12.0}

var _failures: int = 0
var _level: Node3D
var _map: RID


func _initialize() -> void:
	var packed: PackedScene = load(SCENE) as PackedScene
	if packed == null:
		print("FAIL test_level_03 (scene missing)")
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
	_expect_group("canister", 9)
	_expect_group("prize", 1)
	_expect_group("exit_zone", 3)
	_expect_group("guard_spawn", 10)
	_expect_group("patrol_path", 7)
	_expect_group("escape_plant", 2)
	_expect_group("ladder", 5)
	_expect_group("noise_prop", 6)
	_expect_group("lullaby_valve", 3)
	_expect_group("stash", 4)
	_expect_group("trait_tell", 6)
	_expect_group("notice", 11)
	_expect_group("loose_object", 8)
	_expect_group("fusion_spot", 3)
	_expect_group("last_stand", 2)
	_expect_group("room_zone", 17)
	_expect_group("acid_pool", 1)
	_expect_group("rising_acid", 1)
	_expect_group("package", 1)
	_expect_group("feeder", 1)

	var space: PhysicsDirectSpaceState3D = root.get_world_3d().direct_space_state
	for sp: Node3D in _level.get_node("SpawnPoints").get_children():
		var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(sp.global_position, sp.global_position + Vector3.DOWN * 3)
		_check(not space.intersect_ray(q).is_empty(), "floor under %s" % sp.name)
	# Ladders really are holes: nothing solid in the shaft between the two floors they join.
	for l: Node3D in _in_group("ladder"):
		var mid: Vector3 = l.global_position
		var lo: float = float(l.get_meta("bottom_y"))
		var hi: float = float(l.get_meta("top_y"))
		var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(Vector3(mid.x, lo + 0.3, mid.z), Vector3(mid.x, hi - 0.1, mid.z))
		_check(space.intersect_ray(q).is_empty(), "%s shaft is open from %.1f to %.1f" % [l.name, lo, hi])

	var nav: NavigationRegion3D = _level.get_node("Nav") as NavigationRegion3D
	_check(nav.navigation_mesh != null and nav.navigation_mesh.get_polygon_count() > 200, "baked navmesh")
	var spawn: Vector3 = (_level.get_node("SpawnPoints/S0") as Node3D).global_position
	_reach(spawn, _cell(6, 13, "deck"), "pier up the gangway to the yard")
	_reach(spawn, _cell(20, 19, "quay"), "pier to the gill slit")
	_reach(_cell(20, 19, "quay"), _cell(20, 15, "hull"), "gill ramp down into the Cargo Hold")
	for p: Array in [[3, 3, "deck"], [20, 5, "deck"], [30, 5, "deck"], [40, 10, "deck"]]:
		_reach(_cell(6, 13, "deck"), _cell(p[0], p[1], p[2]), "yard to deck room %s" % [p])
	for p: Array in [[3, 3, "hull"], [20, 4, "hull"], [30, 3, "hull"], [40, 3, "hull"], [30, 14, "hull"], [40, 14, "hull"]]:
		_reach(_cell(10, 13, "hull"), _cell(p[0], p[1], p[2]), "hold to hull room %s" % [p])
	_reach(_cell(30, 14, "gut"), _cell(30, 5, "gut"), "gullet round the stomach ledge to the vault")
	_check(not _reachable(spawn, _cell(30, 5, "gut")), "the vault is NOT walkable from the pier (floors join by ladders only)")
	for ex: Node3D in _in_group("exit_zone"):
		_reach(spawn, ex.global_position + Vector3.DOWN * 1.0, "pier to %s" % ex.name)
	for path: Path3D in _in_group("patrol_path"):
		var n: int = path.curve.point_count
		_check(n >= 2, "%s has waypoints" % path.get_parent().name)
		for i: int in n:
			_reach(path.curve.get_point_position(i), path.curve.get_point_position((i + 1) % n), "%s leg %d" % [path.get_parent().name, i])
	for g: Node3D in _in_group("guard_spawn"):
		var start: Vector3 = (g.get_node("Start") as Node3D).global_position
		_check(NavigationServer3D.map_get_closest_point(_map, start).distance_to(start) < 0.6, "%s starts on the navmesh" % g.name)

	var gate_ids: Dictionary = {}
	for g: Node in _in_group("gate"):
		gate_ids[g.get_meta("gate_id")] = true
	for id: String in ["vault_door", "d_rib_dental", "d_dental_corr", "gill", "lift_cargo", "holding_cell", "b2_bulkhead"]:
		_check(gate_ids.has(id), "gate %s" % id)

	var docs: String = ProjectSettings.globalize_path("res://").path_join("../docs/levels/level_03_deep_sleeper.json")
	if FileAccess.file_exists(docs):
		_check(FileAccess.get_file_as_string(docs) == FileAccess.get_file_as_string("res://levels/level_03/level_03.json"),
			"res://levels/level_03/level_03.json equals docs/levels/level_03_deep_sleeper.json")

	_level.queue_free()
	print("PASS test_level_03" if _failures == 0 else "FAIL test_level_03 (%d)" % _failures)
	quit(1 if _failures > 0 else 0)


func _cell(col: int, row: int, floor_name: String) -> Vector3:
	return Vector3(col * 2 + 1, FLOOR_Y[floor_name], row * 2 + 1)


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
	_check(_reachable(from, to), "no walkable route: " + what)


func _reachable(from: Vector3, to: Vector3) -> bool:
	var path: PackedVector3Array = NavigationServer3D.map_get_path(_map, from, to, true)
	var target: Vector3 = NavigationServer3D.map_get_closest_point(_map, to)
	return path.size() >= 2 and path[path.size() - 1].distance_to(target) < 0.5 and target.distance_to(to) < 2.5
