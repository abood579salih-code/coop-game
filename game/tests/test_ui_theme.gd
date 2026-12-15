extends SceneTree
## The UI theme and every example scene load and instantiate headless without errors.

const SCENES: Array[String] = ["main_menu", "host_join", "lobby", "hud_example", "pause_menu", "results"]


func _initialize() -> void:
	var failures: int = 0
	var theme: Theme = load("res://ui_theme/capers_theme.tres") as Theme
	if theme == null or theme.get_type_variation_base(&"TitleLabel") != &"Label":
		failures += 1
		print("  FAIL: capers_theme.tres missing or incomplete")
	for s: String in SCENES:
		var ps: PackedScene = load("res://ui_theme/examples/%s.tscn" % s) as PackedScene
		if ps == null:
			failures += 1
			print("  FAIL: cannot load ", s)
			continue
		var node: Control = ps.instantiate() as Control
		if node == null or node.theme == null:
			failures += 1
			print("  FAIL: ", s, " has no themed Control root")
		else:
			root.add_child(node)
			await process_frame
			await process_frame
			node.queue_free()
	print("PASS test_ui_theme" if failures == 0 else "FAIL test_ui_theme (%d)" % failures)
	quit(1 if failures > 0 else 0)
