extends SceneTree
## Cover.nearest / open_side on built nodes, plus the combat + peek bindings. Run: godot --headless --path game -s res://tests/test_cover_lean.gd

var failures: int = 0


func check(ok: bool, msg: String) -> void:
	if ok:
		print("PASS: ", msg)
	else:
		failures += 1
		print("FAIL: ", msg)


func _desk(pos: Vector3, size: Vector3) -> StaticBody3D:
	var b: StaticBody3D = StaticBody3D.new()
	var cs: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	cs.shape = box
	b.add_child(cs)
	b.position = pos
	b.add_to_group(&"cover")
	root.add_child(b)
	return b


func _initialize() -> void:
	await process_frame
	var near: StaticBody3D = _desk(Vector3(0, 0.55, 0), Vector3(4, 1.1, 1))      # x -2..2, z -0.5..0.5
	var far: StaticBody3D = _desk(Vector3(20, 0.55, 0), Vector3(2, 1.1, 1))
	var plain: StaticBody3D = StaticBody3D.new()
	root.add_child(plain)
	await process_frame

	check(Cover.is_cover(near) and not Cover.is_cover(plain) and not Cover.is_cover(null), "is_cover follows group 'cover'")
	check(Cover.nearest(Vector3(0, 0, 5), 1.0, root.get_tree()).is_empty(), "nothing within 1 m of a point 4.5 m away")
	var hit: Dictionary = Cover.nearest(Vector3(0.5, 0, 1.2))
	check(not hit.is_empty() and hit["node"] == near, "nearest picks the close desk (default radius, default tree)")
	check(not hit.is_empty() and (hit["point"] as Vector3).is_equal_approx(Vector3(0.5, 0.0, 0.5)), "closest point on the box edge")
	check(not hit.is_empty() and (hit["normal"] as Vector3).is_equal_approx(Vector3(0, 0, 1)), "normal points from cover toward the player")
	check(Cover.nearest(Vector3(0.5, 0, 2.0), 1.2).is_empty(), "1.5 m from the edge is outside 1.2 m")
	check(Cover.nearest(Vector3(19, 0, 0.9), 1.0)["node"] == far, "picks the other desk when nearer")
	near.remove_from_group(&"cover")
	check(Cover.nearest(Vector3(0.5, 0, 1.2)).is_empty(), "untagged body is ignored")
	near.add_to_group(&"cover")

	# Player at z=+1 facing -Z (yaw 0, right = +X). Desk spans x -2..2, so standing at x=1.5 the right end (x=2) is closer.
	var h_right: Dictionary = Cover.nearest(Vector3(1.5, 0, 1.0))
	check(Cover.open_side(h_right, 0.0) == 1.0, "open edge is on the right near the right end")
	var h_left: Dictionary = Cover.nearest(Vector3(-1.5, 0, 1.0))
	check(Cover.open_side(h_left, 0.0) == -1.0, "open edge is on the left near the left end")
	check(Cover.open_side({}, 0.0) == 1.0, "no cover defaults to +1")

	# Bindings
	Bindings.path = "user://test_cover_lean_tmp.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Bindings.path))
	Bindings.ensure_loaded()
	var ids: Array[StringName] = Bindings.action_ids()
	for a: StringName in [&"fire", &"aim", &"element_1", &"element_2", &"power_1", &"power_2", &"drop_power"]:
		check(ids.has(a) and InputMap.has_action(a), "%s is rebindable and in the InputMap" % a)
	check(Bindings.glyph(&"fire") == "LMB" and Bindings.glyph(&"aim") == "RMB", "fire LMB, aim RMB")
	check(Bindings.glyph(&"element_1") == "Q" and Bindings.glyph(&"element_2") == "R", "elements Q and R")
	check(Bindings.glyph(&"power_1") == "1" and Bindings.glyph(&"power_2") == "2" and Bindings.glyph(&"drop_power") == "G", "powers 1 / 2, drop G")
	check(not ids.has(&"lean_left") and not InputMap.has_action(&"lean_left"), "no Z/X lean actions")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Bindings.path))

	print("test_cover_lean: ", "OK" if failures == 0 else "%d FAILED" % failures)
	quit(1 if failures > 0 else 0)
