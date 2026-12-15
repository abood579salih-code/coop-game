extends SceneTree
## LevelBuilder turns data into static bodies with shared materials.

func _initialize() -> void:
	var failures: int = 0
	var root: Node3D = Node3D.new()
	var boxes: Array[Dictionary] = [
		{"pos": Vector3(0, 0, 0), "size": Vector3(2, 1, 2), "color_name": "gold"},
		{"pos": Vector3(5, 0, 0), "size": Vector3(2, 1, 2), "color_name": "gold", "name": "Named"},
		{"pos": Vector3(9, 0, 0), "size": Vector3(1, 1, 1), "color_name": "red", "rot": Vector3(0, 45, 0)},
	]
	var geo: Node3D = LevelBuilder.build(root, boxes)
	if geo.get_child_count() != 3:
		failures += 1
		print("  FAIL: expected 3 bodies, got ", geo.get_child_count())
	if not geo.has_node("Named"):
		failures += 1
		print("  FAIL: named box missing")
	var m0: Material = (geo.get_child(0).get_child(0) as MeshInstance3D).material_override
	var m1: Material = (geo.get_child(1).get_child(0) as MeshInstance3D).material_override
	if m0 != m1:
		failures += 1
		print("  FAIL: same color should share one material")
	if not is_equal_approx((geo.get_child(2) as Node3D).rotation_degrees.y, 45.0):
		failures += 1
		print("  FAIL: rotation not applied")
	root.free()
	print("PASS test_level_builder" if failures == 0 else "FAIL test_level_builder (%d)" % failures)
	quit(1 if failures > 0 else 0)
