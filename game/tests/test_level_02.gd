extends SceneTree
## Level 02 greybox loads (the script-free scene, since autoloads do not exist under -s), carries every marker, zone and
## time zone the design asks for, and its navmesh connects the whole heist: street to the Hour Safe, to every canister,
## to all three exits, and along every guard patrol. Also checks the Level02TimeZones helper against the greybox.

const SCENE: String = "res://levels/level_02/level_02_greybox.tscn"
const DOCS_JSON: String = "../docs/levels/level_02_borrowed_time.json"

var _failures: int = 0
var _level: Node3D
var _map: RID
var _data: Dictionary


func _initialize() -> void:
	var packed: PackedScene = load(SCENE) as PackedScene
	if packed == null:
		print("FAIL test_level_02 (scene missing)")
		quit(1)
		return
	_data = JSON.parse_string(FileAccess.get_file_as_string("res://levels/level_02/level_02.json"))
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
	_expect_group("canister", 8)
	_expect_group("prize", 1)
	_expect_group("exit_zone", 3)
	_expect_group("guard_spawn", 8)
	_expect_group("patrol_path", 6) # g1 (static) and g5 (frozen) have no route
	_expect_group("escape_plant", 2)
	_expect_group("lever", 1)
	_expect_group("keypad", 1)
	_expect_group("ladder", 1)
	_expect_group("fusion_spot", 3)
	_expect_group("eta_tv", 9)
	_expect_group("regulator_cradle", 4)
	_expect_group("mantle_clock", 3)
	_expect_group("gear_brake", 3)
	_expect_group("sweeper", 1)
	_expect_group("room_zone", (_data["rooms"] as Array).size())
	_expect_group("time_zone", (_data["rooms"] as Array).size())
	for t: int in [10, 25, 40, 50]:
		_check(not _in_group("collapse_floor_t%d" % t).is_empty(), "collapse floors for t=%d" % t)

	# Canisters: one per power, colour-coded by the generator.
	var powers: Dictionary = {}
	for can: Node in _in_group("canister"):
		powers[String(can.get_meta("power"))] = true
	for p: String in ["doodle", "shrink", "stretch", "swap", "grow", "phase", "speed", "rewind"]:
		_check(powers.has(p), "canister %s" % p)

	# Every collapse entry has a zone, and the ones with time_scales carry them.
	var zone_ts: Dictionary = {}
	for z: Node in _in_group("collapse_zone"):
		zone_ts[int(z.get_meta("t"))] = z.get_meta("time_scales", {})
	for ev: Dictionary in _data["collapse"]:
		_check(zone_ts.has(int(ev["t"])), "collapse zone for t=%d" % int(ev["t"]))
		if ev.has("time_scales"):
			_check((zone_ts.get(int(ev["t"]), {}) as Dictionary) == (ev["time_scales"] as Dictionary), "time_scales on collapse t=%d" % int(ev["t"]))

	# Time zones: one per room, with the JSON speed (default 1.0).
	var tz_by_room: Dictionary = {}
	for z: Node in _in_group("time_zone"):
		tz_by_room[String(z.get_meta("room_id"))] = float(z.get_meta("time_scale"))
	for r: Dictionary in _data["rooms"]:
		_check(tz_by_room.has(r["id"]), "time zone for %s" % r["id"])
		_check(is_equal_approx(float(tz_by_room.get(r["id"], -1.0)), float(r.get("time_scale", 1.0))), "time scale of %s" % r["id"])
	_check_time_zones_helper()

	# Every spawn point stands on solid floor.
	var space: PhysicsDirectSpaceState3D = root.get_world_3d().direct_space_state
	for sp: Node3D in _level.get_node("SpawnPoints").get_children():
		var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(sp.global_position, sp.global_position + Vector3.DOWN * 3)
		_check(not space.intersect_ray(q).is_empty(), "floor under %s" % sp.name)

	# Navmesh: the heist is walkable end to end (gates are not baked in, so this is the "everything open" graph).
	var nav: NavigationRegion3D = _level.get_node("Nav") as NavigationRegion3D
	_check(nav.navigation_mesh != null and nav.navigation_mesh.get_polygon_count() > 100, "baked navmesh")
	var spawn: Vector3 = (_level.get_node("SpawnPoints/S0") as Node3D).global_position
	var prize: Vector3 = (_level.get_tree().get_first_node_in_group("prize") as Node3D).global_position
	_reach(spawn, prize, "spawn to the Spare Minute (inner safe)")
	_reach(spawn, (_level.get_node("Markers/vault_clock") as Node3D).global_position, "spawn to the vault clock room")
	for ex: Node3D in _in_group("exit_zone"):
		_reach(prize, ex.global_position + Vector3.DOWN * 1.5, "Spare Minute to %s" % ex.name) # zone boxes are 3 m tall
	for can: Node3D in _in_group("canister"):
		var at_floor: Vector3 = can.global_position
		at_floor.y = 6.0 if can.get_meta("floor") == "upper" else 0.0
		_reach(spawn, at_floor, "spawn to %s" % can.name)
	for id: String in ["brake_1", "brake_2", "brake_3", "echo_pad", "plant_balloon", "plant_tram", "cone_spot", "stall_cake", "stall_phone"]:
		var m: Node3D = _level.get_node("Markers/" + id) as Node3D
		var at_floor: Vector3 = m.global_position
		at_floor.y = {"ground": 0.0, "upper": 6.0, "roof": 12.0}[String(m.get_meta("floor"))]
		_reach(spawn, at_floor, "spawn to %s" % id)
	_reach(spawn, (_level.get_node("Markers/holding_cell") as Node3D).global_position, "spawn to holding cell")
	for path: Path3D in _in_group("patrol_path"):
		var n: int = path.curve.point_count
		_check(n >= 2, "%s has waypoints" % path.get_parent().name)
		for i: int in n:
			var wp: Vector3 = path.curve.get_point_position(i)
			_check(NavigationServer3D.map_get_closest_point(_map, wp).distance_to(wp) < 0.6, "%s waypoint %d on the navmesh" % [path.get_parent().name, i])
			_reach(wp, path.curve.get_point_position((i + 1) % n), "%s leg %d" % [path.get_parent().name, i])
	for g: Node3D in _in_group("guard_spawn"):
		var start: Vector3 = (g.get_node("Start") as Node3D).global_position
		_check(NavigationServer3D.map_get_closest_point(_map, start).distance_to(start) < 0.6, "%s starts on the navmesh" % g.name)
		_check(g.has_meta("behavior"), "%s carries its behaviour" % g.name)

	# Gates: every closed thing the game opens, findable by id.
	var gate_ids: Dictionary = {}
	for g: Node in _in_group("gate"):
		gate_ids[g.get_meta("gate_id")] = int(gate_ids.get(g.get_meta("gate_id"), 0)) + 1
	for id: String in ["front_door", "lobby_window", "d_lobby_cells", "vault_door", "inner_door", "exit_door", "platform_gate", "yard_fence"]:
		_check(gate_ids.get(id, 0) == 1, "gate %s" % id)

	# The runtime copy of the level data (res://) must equal the design JSON the generator reads.
	var docs: String = ProjectSettings.globalize_path("res://").path_join(DOCS_JSON)
	if FileAccess.file_exists(docs):
		_check(FileAccess.get_file_as_string(docs) == FileAccess.get_file_as_string("res://levels/level_02/level_02.json"),
			"res://levels/level_02/level_02.json equals docs/levels/level_02_borrowed_time.json")

	_level.queue_free()
	print("PASS test_level_02" if _failures == 0 else "FAIL test_level_02 (%d)" % _failures)
	quit(1 if _failures > 0 else 0)


func _check_time_zones_helper() -> void:
	var tz: Level02TimeZones = Level02TimeZones.new()
	_level.add_child(tz)
	_check(tz.setup(_level) == (_data["rooms"] as Array).size(), "Level02TimeZones reads one zone per room")
	var spots: Dictionary = {
		"slow_parlour": [Vector3(11, 1, 11), 0.5], "ballroom": [Vector3(11, 1, 37), 0.0], "sprint_hall": [Vector3(75, 1, 11), 2.0],
		"grand_hall": [Vector3(44, 1, 6), 1.0], "mail_room": [Vector3(75, 1, 40), 1.0], "street": [Vector3(30, 1, 54), 1.0],
		"study": [Vector3(11, 7, 11), 1.0],
	}
	for room: String in spots:
		var pos: Vector3 = (spots[room] as Array)[0]
		_check(tz.room_at(pos) == room, "room_at finds %s" % room)
		_check(is_equal_approx(tz.scale_at(pos), float((spots[room] as Array)[1])), "scale_at in %s" % room)
	_check(tz.room_at(Vector3(44, 9, 14)) == "mezzanine" or tz.room_at(Vector3(44, 9, 14)) == "grand_hall", "shaft column belongs to the hall or mezzanine")
	_check(is_inf(tz.duration_for(Vector3(11, 1, 37), 5.0)) and is_equal_approx(tz.duration_for(Vector3(11, 1, 11), 20.0), 40.0),
		"duration_for stretches in slow rooms and never ends in the stopped one")
	var seen: Array[float] = []
	tz.scale_changed.connect(func(_id: String, s: float) -> void: seen.append(s))
	tz.set_room_scale("ballroom", 1.0)
	tz.set_room_scale("ballroom", 1.0) # no change, no signal
	_check(seen.size() == 1 and is_equal_approx(tz.scale_at(Vector3(11, 1, 37)), 1.0), "set_room_scale changes the zone and signals once")
	tz.reset()
	_check(is_equal_approx(tz.scale_at(Vector3(11, 1, 37)), 0.0), "reset restores the design speed")
	var dummy: Node3D = Node3D.new()
	dummy.add_to_group(&"players")
	_level.add_child(dummy)
	dummy.global_position = Vector3(11, 1, 37)
	_check(is_equal_approx(tz.scale_for_node(dummy), 1.0), "players are exempt from time zones")
	dummy.queue_free()
	tz.queue_free()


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
