extends SceneTree
## Stress test: spawn CombatFx effects 500 times each and check that live node count stays bounded and returns to baseline.
## Run: godot --headless --path game -s tests/test_fx_leak.gd [-- --fx=path/to/combat_fx.gd]

var failures: int = 0

func _check(ok: bool, msg: String) -> void:
	print(("PASS " if ok else "FAIL ") + msg)
	if not ok:
		failures += 1

func _initialize() -> void:
	var path: String = "res://combat/combat_fx.gd"
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--fx="):
			path = a.substr(5)
	var fx: GDScript = load(path)
	var holder := Node3D.new()
	root.add_child(holder)
	current_scene = holder
	await process_frame
	var base_nodes: float = Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	var peak_children: int = 0
	var peak_nodes: float = base_nodes
	for i: int in 500:
		var at := Vector3(float(i % 7), 1.0, float(i % 5))
		fx.tracer(self, at, at + Vector3(0, 0, -10), Color(1, 0.5, 0.1))
		fx.burst(self, at, 2.0, Color(0.3, 0.6, 1.0))
		fx.puddle(self, at, 3.0, 0.2)
		fx.flame_wall(self, at, Vector3.RIGHT, 0.2, 4.0)
		if i % 5 == 0:
			await process_frame
		peak_children = maxi(peak_children, holder.get_child_count())
		peak_nodes = maxf(peak_nodes, Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	# the effects hang on tree.current_scene; let every timer run out
	var t: float = 0.0
	while t < 1.5:
		await process_frame
		t += 0.016
	await create_timer(1.5).timeout
	await process_frame
	await process_frame
	var end_nodes: float = Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	print("children peak=%d end=%d  nodes base=%d peak=%d end=%d" % [peak_children, holder.get_child_count(), int(base_nodes), int(peak_nodes), int(end_nodes)])
	_check(holder.get_child_count() == 0, "parent returns to 0 children")
	_check(end_nodes - base_nodes <= 50.0, "node count grows <= 50 (grew %d)" % int(end_nodes - base_nodes))
	_check(peak_children <= 24 * 3 + 8 * 2 + 8, "live effect nodes capped (peak %d)" % peak_children)
	quit(1 if failures > 0 else 0)
