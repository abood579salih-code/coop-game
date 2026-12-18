extends SceneTree
## EventDirector scheduler (pure statics). Run: godot --headless --path game -s res://tests/test_event_director.gd

var failures: int = 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		failures += 1
		print("FAIL: ", msg)


func _initialize() -> void:
	var none: StringName = &""
	check(EventDirector.next_event(1, 30.0, -1000.0, 0, []) == none, "no event before 60 s")
	check(EventDirector.next_event(1, 59.9, -1000.0, 0, []) == none, "no event at 59.9 s")
	check(EventDirector.next_event(1, 60.0, -1000.0, 0, []) != none, "an event at 60 s")
	for a: int in [1, 2]:
		check(EventDirector.next_event(3, 500.0, -1000.0, a, []) == none, "never at alarm %d" % a)
	check(EventDirector.next_event(3, 500.0, -1000.0, 0, []) != none, "allowed at alarm 0")
	check(EventDirector.next_event(3, 100.0, 80.0, 0, []) == none, "within 25 s of the last end: none")
	check(EventDirector.next_event(3, 105.0, 80.0, 0, []) != none, "25 s after the last end: allowed")

	# determinism + no repeats + cap
	for s: int in 40:
		check(EventDirector.next_event(s, 200.0, 0.0, 0, []) == EventDirector.next_event(s, 200.0, 0.0, 0, []), "deterministic seed %d" % s)
		var used: Array[StringName] = []
		for _i: int in 3:
			var e: StringName = EventDirector.next_event(s, 200.0, 0.0, 0, used)
			check(e != none and EventDirector.POOL.has(e) and not used.has(e), "seed %d: fresh pool event" % s)
			used.append(e)
		check(EventDirector.next_event(s, 200.0, 0.0, 0, used) == none, "seed %d: capped at 3 events" % s)
	var firsts: Dictionary = {}
	for s: int in 60:
		firsts[EventDirector.next_event(s, 200.0, 0.0, 0, [])] = true
	check(firsts.size() >= 3, "different seeds give variety (%d kinds)" % firsts.size())
	var all_used: Array[StringName] = EventDirector.POOL.duplicate()
	check(EventDirector.next_event(1, 900.0, 0.0, 0, all_used) == none, "exhausted pool gives none")
	# banner text
	for id: StringName in EventDirector.POOL:
		var line: String = EventDirector.warning_line(id)
		check(line != "" and EventDirector.word_count(line) <= 8, "%s warning is 1-8 words: '%s'" % [id, line])
		check(EventDirector.DURATIONS.has(id), "%s has a duration" % id)
	for id: Variant in EventDirector.START_LINES:
		check(EventDirector.word_count(String(EventDirector.START_LINES[id])) <= 8, "start line short")
	check(EventDirector.word_count(EventDirector.ALL_CLEAR) <= 8, "all clear short")
	# VIP sight
	var p: Node3D = Node3D.new()
	root.add_child(p)
	await process_frame
	p.global_position = Vector3(5, 0, 0)
	check(EventDirector.sees_player(Vector3.ZERO, Vector3.RIGHT, [p]), "player ahead within 10 m is seen")
	check(not EventDirector.sees_player(Vector3.ZERO, Vector3.LEFT, [p]), "player behind is not seen")
	p.global_position = Vector3(12, 0, 0)
	check(not EventDirector.sees_player(Vector3.ZERO, Vector3.RIGHT, [p]), "player beyond 10 m is not seen")
	p.global_position = Vector3(5, 6, 0)
	check(not EventDirector.sees_player(Vector3.ZERO, Vector3.RIGHT, [p]), "player on another floor is not seen")
	p.free()
	print("PASS test_event_director" if failures == 0 else "FAIL test_event_director: %d" % failures)
	quit(1 if failures > 0 else 0)
