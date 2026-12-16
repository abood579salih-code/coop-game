extends Node
## Objectives contract (game/objectives/objectives.gd), Orientation Day's 8 steps and Brenda's lines, and the
## first-launch menu card. Runs as a scene (autoloads needed; -s cannot compile them): see run_objective_tests.sh. Level-driven objective lines are covered by the ob_* scenarios (objectives/tests).

var _failures: int = 0


func _ready() -> void:
	await get_tree().process_frame
	_contract()
	_tutorial_text()
	_first_launch_card()
	_help_route_and_alarm()
	print("PASS unit_objectives" if _failures == 0 else "FAIL unit_objectives (%d)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failures += 1
		print("  FAIL: ", what)


func _contract() -> void:
	var o: Objectives = Objectives.new()
	add_child(o)
	var changed: Array = [0]
	var completed: Array = []
	var hints: Array = [0]
	o.changed.connect(func() -> void: changed[0] += 1)
	o.primary_completed.connect(func(old: String) -> void: completed.append(old))
	o.hint_changed.connect(func() -> void: hints[0] += 1)
	var target: Node3D = Node3D.new()
	add_child(target)
	o.set_primary("Reach the STAFF door", target)
	_check(o.primary_text == "Reach the STAFF door" and o.primary_target == target, "primary stored")
	_check(completed.is_empty(), "no completion stamp for the first line")
	o.set_primary("Reach the STAFF door", target)
	_check(changed[0] == 1, "same line + same target does not re-emit (%d)" % changed[0])
	o.set_primary("Hop the barrier", target)
	_check(completed == ["Reach the STAFF door"], "replacing the line reports the finished one")
	o.set_optional("cone", "Wedge the fire exit", false)
	o.set_optional("cone", "Wedge the fire exit", true)
	_check(o.optional["cone"]["done"] == true, "optional line can be completed")
	o.remove_optional("cone")
	_check(o.optional.is_empty(), "optional line removed")
	o.hint(&"jump", "JUMP")
	o.hint(&"jump", "JUMP")
	_check(hints[0] == 1 and o.hint_action == &"jump", "one hint chip, not re-emitted")
	o.finish_hint()
	_check(o.hint_is_done, "hint ticks green")
	o.clear_hint()
	_check(o.hint_action == &"" and not o.hint_is_done, "hint cleared")
	o.set_note("UPSTAIRS")
	_check(o.primary_note == "UPSTAIRS", "waypoint note stored")
	o.set_rescue_tier(2)
	_check(o.rescue_tier == 2, "rescue tier stored")
	o.queue_free()
	target.queue_free()


func _tutorial_text() -> void:
	_check(TutorialDirector.STEP_IDS.size() == 8, "Orientation Day has 8 steps")
	_check(TutorialDirector.BRENDA.size() == 8, "one Brenda line per step")
	_check(is_equal_approx(TutorialDirector.WALK_DONE_M, 10.0), "the walk step is 10 m (as designed)")
	_check(TutorialDirector.SPRINT_SPEED_MIN > 5.5 and TutorialDirector.SPRINT_SPEED_MIN < 8.0, "sprint threshold sits between a jog (5) and a sprint (8)")
	_check(TutorialDirector.RESCUE_NUDGE == 10.0 and TutorialDirector.RESCUE_PLAIN == 25.0 and TutorialDirector.RESCUE_ROUTE == 45.0, "rescue ladder is 10 / 25 / 45 s")
	for id: String in TutorialDirector.STEP_IDS:
		_check(TutorialDirector.PLAIN.has(id), "plain rescue line for step %s" % id)
	_check(Level00.BOOM_OPEN > 3.1 and Level00.BOOM_OPEN < 4.2, "the boom gate window beats a sprint but not a jog (%.1f s)" % Level00.BOOM_OPEN)
	for line: String in TutorialDirector.BRENDA:
		var low: String = line.to_lower()
		for banned: String in ["shift", "space", "press", "hold", "do not sprint", "henchmen do not"]:
			_check(not low.contains(banned), "Brenda never carries or contradicts an instruction: '%s' in '%s'" % [banned, line])
		_check(line.length() <= 90, "Brenda line fits two caption lines: %s" % line)
	for words: String in ["HOLD TO SPRINT", "JUMP", "HOLD TO SCAN", "CROUCH TO HIDE", "HIGH-FIVE A PARTNER"]:
		_check(words.length() <= 24, "chip words are short: " + words)


func _first_launch_card() -> void:
	var cf_path: String = Onboarding.PATH
	var had: bool = FileAccess.file_exists(cf_path)
	if had:
		return # a real install: do not touch its onboarding state
	_check(Onboarding.is_first_launch(), "fresh profile counts as first launch")
	var m: Menu = Menu.new()
	add_child(m)
	var found: Array = []
	_collect(m, found)
	_check(found.any(func(b: Button) -> bool: return b.text.begins_with("Orientation Day")), "first launch offers Orientation Day")
	_check(found.any(func(b: Button) -> bool: return b.text.begins_with("Skip to the heist")), "first launch offers Skip to the heist")
	m.queue_free()


## Hold H (help_route): bound, listed on the Controls screen, shows the route after 1 s and again only after a release;
## alarm level 1 does not make Trevor faster or longer-sighted in Level 00.
func _help_route_and_alarm() -> void:
	_check(InputMap.has_action(&"help_route"), "help_route action exists")
	var key_h: bool = false
	for ev: InputEvent in InputMap.action_get_events(&"help_route"):
		key_h = key_h or (ev is InputEventKey and (ev as InputEventKey).physical_keycode == KEY_H)
	_check(key_h, "help_route is bound to H")
	_check(Bindings.ACTIONS.any(func(a: Array) -> bool: return a[0] == &"help_route"), "help_route is on the Controls list")
	var d: TutorialDirector = TutorialDirector.new()
	var fired: int = 0
	for i: int in 9: # 0.9 s: not yet
		fired += 1 if d.feed_help_hold(true, 0.1) else 0
	_check(fired == 0, "holding H for 0.9 s shows nothing")
	for i: int in 5:
		fired += 1 if d.feed_help_hold(true, 0.1) else 0
	_check(fired == 1, "holding H for 1.4 s fires the route exactly once (%d)" % fired)
	d.feed_help_hold(false, 0.1)
	var again: bool = false
	for i: int in 11:
		again = d.feed_help_hold(true, 0.1) or again
	_check(again, "release and hold again fires again")
	d.free()
	_check(is_equal_approx(Level00.boom_window(47.0, 26.0, 47.0), Level00.BOOM_OPEN), "boom window is the full BOOM_OPEN at the lane start")
	_check(Level00.boom_window(36.0, 26.0, 47.0) < Level00.BOOM_OPEN and Level00.boom_window(26.5, 26.0, 47.0) >= 0.3 * Level00.BOOM_OPEN - 0.001, "boom window shrinks part way down the lane, never below 30%")
	# sprint (8 m/s) and jog (5 m/s) from 36 m: the sprint makes it, the jog does not
	var left: float = 36.0 - 26.0 + 1.0
	_check(left / 8.0 < Level00.boom_window(36.0, 26.0, 47.0) and left / 5.0 > Level00.boom_window(36.0, 26.0, 47.0), "part way down the lane a sprint still makes the gate and a jog still misses")
	var brain: GuardBrain = GuardBrain.new()
	_check(brain.cfg.alarm_range_mult > 1.0 and brain.cfg.alarm_speed_mult > 1.0, "default guards are boosted by alarm 1")
	Level00.make_alarm_cosmetic([brain])
	_check(is_equal_approx(brain.cfg.alarm_range_mult, 1.0) and is_equal_approx(brain.cfg.alarm_speed_mult, 1.0), "Level 00 alarm 1 is cosmetic (multipliers 1.0)")
	_check(not GuardPerception.sees_point(brain.cfg, Vector3.ZERO, 0.0, Vector3(0, 0, -15.0), 1), "alarm 1 does not stretch Trevor's view range past 14 m")


func _collect(n: Node, out: Array) -> void:
	if n is Button:
		out.append(n)
	for c: Node in n.get_children():
		_collect(c, out)
