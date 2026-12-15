extends SceneTree
## Game state setters work offline (host-only rule must not block a solo player) and emit signals.

func _initialize() -> void:
	var failures: int = 0
	await process_frame
	var game: Node = root.get_node("Game")
	var got: Array = []
	game.phase_changed.connect(func(p: int) -> void: got.append(p))
	game.set_phase(1) # CAPER
	game.set_planted_escape("zipline")
	game.set_alarm_level(2)
	if game.phase != 1 or got != [1]:
		failures += 1
		print("  FAIL: phase not applied (", game.phase, " ", got, ")")
	if game.planted_escape != "zipline" or game.alarm_level != 2:
		failures += 1
		print("  FAIL: escape/alarm not applied")
	print("PASS test_game_state" if failures == 0 else "FAIL test_game_state (%d)" % failures)
	quit(1 if failures > 0 else 0)
