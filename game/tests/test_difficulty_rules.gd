extends SceneTree
## DifficultyRules (docs/design/FUN_AND_DIFFICULTY.md 5b): the heavy-prize speed table, the carry mode pick, and that the defaults
## equal the `difficulty` block of the level 01 JSON.

var _failures: int = 0


func _initialize() -> void:
	var d: Dictionary = (JSON.parse_string(FileAccess.get_file_as_string("res://levels/level_01/level_01.json")) as Dictionary)["difficulty"]
	DifficultyRules.reset()
	var defaults: Array = [DifficultyRules.solo_speed_mult, DifficultyRules.duo_speed_mult, DifficultyRules.duo_max_gap_m, DifficultyRules.rescue_hold_s,
		DifficultyRules.revive_hold_s, DifficultyRules.alarm_cooldown_s, float(DifficultyRules.alarm_floor_after_catch), DifficultyRules.window_smash_hold_s]
	DifficultyRules.configure(d)
	var loaded: Array = [DifficultyRules.solo_speed_mult, DifficultyRules.duo_speed_mult, DifficultyRules.duo_max_gap_m, DifficultyRules.rescue_hold_s,
		DifficultyRules.revive_hold_s, DifficultyRules.alarm_cooldown_s, float(DifficultyRules.alarm_floor_after_catch), DifficultyRules.window_smash_hold_s]
	_check(defaults == loaded, "defaults equal the JSON difficulty block (%s vs %s)" % [defaults, loaded])
	_check(DifficultyRules.heavy_prize, "configure turns the heavy prize on")
	var walk: float = 6.0
	var sprint: float = 9.0
	var C: Dictionary = DifficultyRules.Carry
	_check(is_equal_approx(DifficultyRules.carry_top_speed(C.SOLO, true, walk, sprint), 3.6), "one holder: 3.6 m/s even when sprinting")
	_check(is_equal_approx(DifficultyRules.carry_top_speed(C.SOLO, false, walk, sprint), 3.6), "one holder walking: 3.6 m/s")
	_check(is_equal_approx(DifficultyRules.carry_top_speed(C.DUO, true, walk, sprint), 6.0), "two holders: walk speed, no sprint")
	_check(is_equal_approx(DifficultyRules.carry_top_speed(C.GROWN, true, walk, sprint), 9.0), "Grown holder: full sprint")
	_check(is_equal_approx(DifficultyRules.carry_top_speed(C.GROWN, false, walk, sprint), 6.0), "Grown holder walking: walk speed")
	_check(is_equal_approx(DifficultyRules.carry_top_speed(C.NONE, true, walk, sprint), 9.0), "no prize: unchanged")
	_check(DifficultyRules.carry_mode_for(false, -1.0) == C.SOLO, "no helper = solo")
	_check(DifficultyRules.carry_mode_for(false, 1.9) == C.DUO, "helper at 1.9 m = duo")
	_check(DifficultyRules.carry_mode_for(false, 2.1) == C.SOLO, "helper at 2.1 m = solo")
	_check(DifficultyRules.carry_mode_for(true, 1.0) == C.GROWN, "Grown wins over a helper")
	DifficultyRules.reset()
	_check(not DifficultyRules.heavy_prize, "reset turns it off again")
	print("PASS test_difficulty_rules" if _failures == 0 else "FAIL test_difficulty_rules (%d)" % _failures)
	quit(1 if _failures > 0 else 0)


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failures += 1
		print("  FAIL: ", what)
