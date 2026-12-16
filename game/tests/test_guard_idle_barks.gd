extends SceneTree
## Idle barks: a patrolling guard speaks about every 25 s, staggered per guard, through the normal bark path.
## No-op while GuardBarks has no personal_line (PR 53); a stub stands in for it here.

const DT: float = 0.25

var failures: int = 0
var real: GDScript = load("res://ai/guard_barks.gd")

func check(cond: bool, what: String) -> void:
	if not cond:
		failures += 1
		print("  FAIL: ", what)

func lvl() -> Dictionary:
	return {
		"units": {"cell_m": 2.0, "grid": [12, 6], "floors": {"ground": 0.0}},
		"rooms": [{"id": "a", "floor": "ground", "rect": [0, 0, 11, 5]}],
		"connections": [],
		"guards": [
			{"id": "g1", "name": "Doorman Dale", "floor": "ground", "start": [1, 1], "route": []},
			{"id": "g2", "name": "Desk Darlene", "floor": "ground", "start": [9, 4], "route": []},
		],
	}

func make_manager() -> GuardManager:
	var m := GuardManager.new()
	m.spawn_agents = false
	m.target_provider = func() -> Array: return []
	root.add_child(m)
	m.setup_from_level(lvl())
	return m

func _initialize() -> void:
	await process_frame
	check(real.has_method(&"line"), "has_method detects static methods on GuardBarks")
	check(not real.has_method(&"nope_not_here"), "has_method is false for a missing method")

	var m: GuardManager = make_manager()
	check(m.guard_key(0) == &"dale" and m.guard_key(1) == &"darlene", "guard key is last word lowercased (%s, %s)" % [m.guard_key(0), m.guard_key(1)])
	check(m._idle_t[0] != m._idle_t[1], "idle timers are staggered by guard index")

	# Without personal_line (current branch) it is a silent no-op.
	var has_real: bool = real.has_method(&"personal_line")
	var got: Array = []
	m.bark.connect(func(gid: StringName, bid: StringName, line: String) -> void: got.append([gid, bid, line]))
	if not has_real:
		for i: int in int(60.0 / DT):
			m.step(DT)
		check(got.is_empty(), "no idle barks while personal_line is missing (%s)" % [got])

	# With a stub personal_line, idle barks fire on schedule, one guard at a time.
	var stub := GDScript.new()
	stub.source_code = "extends RefCounted\nstatic func personal_line(key: StringName, kind: StringName, i: int) -> String:\n\treturn \"%s:%s:%d\" % [key, kind, i]\n"
	check(stub.reload() == OK, "stub script compiles")
	var m2: GuardManager = make_manager()
	m2.bark_lines = stub
	var times: Dictionary = {}
	var clock: Array = [0.0]
	m2.bark.connect(func(gid: StringName, bid: StringName, line: String) -> void:
		check(bid == &"idle" and line.begins_with(("dale" if gid == &"g1" else "darlene") + ":idle:"), "idle line comes from personal_line with the guard key (%s)" % line)
		if not times.has(gid):
			times[gid] = []
		(times[gid] as Array).append(clock[0]))
	for i: int in int(80.0 / DT):
		clock[0] += DT
		m2.step(DT)
	var d: Array = times.get(&"g1", [])
	var l: Array = times.get(&"g2", [])
	check(d.size() >= 2 and absf(float(d[0]) - 25.0) < 0.6 and absf(float(d[1]) - float(d[0]) - 28.0) < 3.1, "Dale idles at ~25 s then every ~25-28 s (%s)" % [d])
	check(l.size() >= 1 and absf(float(l[0]) - 29.0) < 0.6, "Darlene starts staggered at ~29 s (%s)" % [l])

	# Not while a bark is showing or while the guard is not patrolling.
	var m3: GuardManager = make_manager()
	m3.bark_lines = stub
	var n3: Array = []
	m3.bark.connect(func(gid: StringName, bid: StringName, _line: String) -> void: n3.append([gid, bid]))
	m3.brains[0].state = GuardBrain.State.INVESTIGATE
	m3._idle_t[0] = 0.0
	m3._idle_t[1] = 99.0
	m3.step(DT)
	check(n3.is_empty(), "no idle bark outside PATROL")
	m3.brains[0].state = GuardBrain.State.PATROL
	m3._bark_hold[0] = 2.0
	m3.step(DT)
	check(n3.is_empty(), "no idle bark while a bark is showing")
	m3._bark_hold[0] = 0.0
	m3.step(DT)
	check(n3 == [[&"g1", &"idle"]], "idle bark fires once patrolling and quiet (%s)" % [n3])

	print("PASS test_guard_idle_barks" if failures == 0 else "FAIL test_guard_idle_barks (%d)" % failures)
	quit(1 if failures > 0 else 0)
