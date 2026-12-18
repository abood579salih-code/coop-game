extends SceneTree
## SecurityTerminal pure logic: pip regen and spend, camera-radius visibility filter, state colours, nearest guard/door.
## Run: godot --headless --path game -s res://tests/test_security_terminal.gd

var failures: int = 0


func check(ok: bool, msg: String) -> void:
	if ok:
		print("PASS: ", msg)
	else:
		failures += 1
		print("FAIL: ", msg)


func _initialize() -> void:
	await process_frame
	# pips
	check(is_equal_approx(SecurityTerminal.regen(0.0, 20.0), 1.0), "1 pip per 20 s")
	check(is_equal_approx(SecurityTerminal.regen(1.5, 10.0), 2.0), "half a pip per 10 s")
	check(is_equal_approx(SecurityTerminal.regen(2.9, 100.0), 3.0), "regen caps at 3")
	check(SecurityTerminal.can_spend(1.0) and not SecurityTerminal.can_spend(0.99), "needs a whole pip")
	check(is_equal_approx(SecurityTerminal.spend(3.0), 2.0), "spend takes one")
	check(SecurityTerminal.spend(0.5) < 0.0, "spend refused below one pip")
	var p: float = 3.0
	for i: int in 3:
		p = SecurityTerminal.spend(p)
	check(p == 0.0 and SecurityTerminal.spend(p) < 0.0, "three spends empty the bar")
	p = 0.0
	for i: int in 1200: # 60 s at 20 Hz
		p = SecurityTerminal.regen(p, 0.05)
	check(absf(p - 3.0) < 0.01, "60 s refills three pips (%.2f)" % p)
	# visibility
	var spots: Array = [Vector3(0, 0, 0), Vector3(50, 0, 0)]
	var g: Array = [Vector3(5, 0, 5), Vector3(30, 0, 0), Vector3(45, 0, 8), Vector3(0, 6, 12.1), Vector3(0, 0, 12.0)]
	var vis: PackedInt32Array = SecurityTerminal.visible_guards(g, spots, 12.0)
	check(Array(vis) == [0, 2, 4], "only guards inside a radius show: %s" % str(Array(vis)))
	check(SecurityTerminal.visible_guards([], spots, 12.0).is_empty(), "no guards, nothing shown")
	check(SecurityTerminal.visible_guards(g, [], 12.0).is_empty(), "no cameras, nothing shown")
	var real: Array = SecurityTerminal.CAM_SPOTS
	check(real.size() == 4 and SecurityTerminal.CAM_NAMES.size() == 4, "four camera spots")
	# state colours
	check(SecurityTerminal.state_class(0) == 0 and SecurityTerminal.state_class(4) == 0 and SecurityTerminal.state_class(5) == 0, "patrol/return/stunned grey")
	check(SecurityTerminal.state_class(1) == 1 and SecurityTerminal.state_class(3) == 1, "investigate/search amber")
	check(SecurityTerminal.state_class(2) == 2, "chase red")
	# nearest guard / door
	check(SecurityTerminal.nearest_guard(g, Vector3(44, 0, 0), 2.0) == 2, "nearest guard to the spot")
	check(SecurityTerminal.nearest_guard([Vector3(0, 6, 0)], Vector3.ZERO, 2.0) == -1, "other floor ignored")
	var doors: Dictionary = {"a": Vector3(10, 0, 0), "b": Vector3(30, 0, 0)}
	check(SecurityTerminal.nearest_door(Vector3(12, 0, 3), doors, 16.0) == "a", "nearest door")
	check(SecurityTerminal.nearest_door(Vector3(100, 0, 0), doors, 16.0) == "", "no door in range")
	print("FAILURES: %d" % failures)
	quit(1 if failures > 0 else 0)
