extends SceneTree
## BotInput plays a step file correctly.

var failures: int = 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		failures += 1
		print("  FAIL: ", msg)


func _initialize() -> void:
	var bot: BotInput = BotInput.new()
	bot.set_steps([
		{"t": 1.0, "move": [0, 1], "look_yaw": 90},
		{"t": 0.5, "move": [1, 0], "hold": ["sprint"]},
		{"t": 2.0, "press": ["interact"]},
		{"t": 3.0, "move": [0, 0], "hold": [], "face_peer": -1},
	])
	var dt: float = 1.0 / 60.0
	check(bot.get_move() == Vector2.ZERO, "starts idle")
	check(not bot.has_look_yaw(), "no yaw before any step")
	_advance(bot, 0.6, dt)
	check(bot.get_move() == Vector2(1, 0), "steps sorted by t, first step at 0.5 (got %s)" % bot.get_move())
	check(bot.is_pressed(&"sprint"), "sprint held")
	_advance(bot, 0.5, dt)
	check(bot.get_move() == Vector2(0, 1), "move changes at t=1.0")
	check(bot.has_look_yaw() and is_equal_approx(bot.get_look_yaw(), PI / 2.0), "look_yaw 90 deg = PI/2")
	check(bot.is_pressed(&"sprint"), "hold persists when step omits it")
	# interact fires exactly one tick, at t=2.0
	var fired: int = 0
	var steps_n: int = int(2.5 / dt)
	for i: int in steps_n:
		bot.poll(dt)
		if bot.just_pressed(&"interact"):
			fired += 1
			check(absf(bot.time - 2.0) < dt * 1.5, "interact fires at t=2.0 (time %f)" % bot.time)
	check(fired == 1, "interact fires exactly once (got %d)" % fired)
	check(bot.get_move() == Vector2(0, 0) and not bot.is_pressed(&"sprint"), "t=3.0 step stops and releases")
	check(bot.get_face_peer() == -1, "face_peer parsed")
	check(bot.finished, "finished after last step")

	var file_bot: BotInput = BotInput.from_file("res://tests/bots/walk_south.json")
	check(file_bot.steps.size() == 2, "walk_south.json loads 2 steps")
	_advance(file_bot, 7.0, dt)
	check(file_bot.get_move() == Vector2(0, -1) and is_equal_approx(absf(file_bot.get_look_yaw()), PI), "file bot walks (yaw 180)")
	_advance(file_bot, 2.0, dt) # t=9, past the stop step
	check(file_bot.get_move() == Vector2.ZERO, "file bot stops")

	bot.free()
	file_bot.free()
	print("PASS test_input_bot" if failures == 0 else "FAIL test_input_bot (%d)" % failures)
	quit(1 if failures > 0 else 0)


func _advance(bot: BotInput, seconds: float, dt: float) -> void:
	for i: int in int(seconds / dt):
		bot.poll(dt)
