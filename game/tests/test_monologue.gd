extends SceneTree
## THE MONOLOGUE: meter maths, pick outcomes, traits, json validity, stop/rescue (offline, through the real node).

var failures: int = 0
var _ended: Array = []
var _outcomes: Array = []


func check(ok: bool, msg: String) -> void:
	if not ok:
		failures += 1
		print("  FAIL: ", msg)


func _initialize() -> void:
	await process_frame
	_test_meter()
	_test_data()
	_test_strip_text()
	await _test_node()
	print("PASS test_monologue" if failures == 0 else "FAIL test_monologue (%d)" % failures)
	quit(1 if failures > 0 else 0)


func _test_meter() -> void:
	var m: MonologueMeter = MonologueMeter.new()
	check(is_equal_approx(m.patience, MonologueMeter.START_PATIENCE), "starts at START_PATIENCE")
	var before: float = m.patience
	m.tick(1.0)
	check(is_equal_approx(m.patience, before - MonologueMeter.DRAIN_PER_SEC), "drains per second")
	m.patience = 50.0
	check(is_equal_approx(m.apply_pick(MonologueMeter.Kind.GREAT, false), MonologueMeter.DELTA_GREAT), "great adds")
	check(is_equal_approx(m.patience, 50.0 + MonologueMeter.DELTA_GREAT), "great patience value")
	m.patience = 50.0
	m.apply_pick(MonologueMeter.Kind.OKAY, false)
	check(is_equal_approx(m.patience, 50.0 + MonologueMeter.DELTA_OKAY), "okay adds a little")
	m.patience = 50.0
	m.apply_pick(MonologueMeter.Kind.BAD, false)
	check(is_equal_approx(m.patience, 50.0 + MonologueMeter.DELTA_BAD), "bad subtracts")
	m.patience = 50.0
	m.apply_pick(MonologueMeter.Kind.TIMEOUT, false)
	check(is_equal_approx(m.patience, 50.0 + MonologueMeter.DELTA_BAD), "timeout counts as a bad pick")
	m.patience = 95.0
	m.apply_pick(MonologueMeter.Kind.GREAT, false)
	check(is_equal_approx(m.patience, MonologueMeter.MAX_PATIENCE), "clamped at max")
	m.patience = 10.0
	m.apply_pick(MonologueMeter.Kind.BAD, false)
	check(m.is_out() and m.patience == 0.0, "clamped at zero and out")
	check(not m.tick(0.1), "tick reports out")
	# Vain: looks flattery counts double (gains only), non-looks unchanged.
	var v: MonologueMeter = MonologueMeter.new()
	v.looks_multiplier = 2.0
	v.patience = 40.0
	v.apply_pick(MonologueMeter.Kind.GREAT, true)
	check(is_equal_approx(v.patience, 40.0 + MonologueMeter.DELTA_GREAT * 2.0), "vain doubles looks great")
	v.patience = 40.0
	v.apply_pick(MonologueMeter.Kind.GREAT, false)
	check(is_equal_approx(v.patience, 40.0 + MonologueMeter.DELTA_GREAT), "vain: non-looks not doubled")
	v.patience = 40.0
	v.apply_pick(MonologueMeter.Kind.BAD, true)
	check(is_equal_approx(v.patience, 40.0 + MonologueMeter.DELTA_BAD), "vain does not double penalties")
	# A perfect player gains ground, a never-picking player loses it.
	var round_drain: float = MonologueMeter.DRAIN_PER_SEC * (MonologueMeter.CHOICE_TIME + MonologueMeter.REACT_TIME)
	check(MonologueMeter.DELTA_GREAT > round_drain, "tuning: great pick beats one round of drain")
	check(MonologueMeter.DELTA_OKAY < round_drain, "tuning: okay picks alone do not sustain him")


func _test_data() -> void:
	var errs: PackedStringArray = MonologueData.validate()
	for e: String in errs:
		check(false, "json: " + e)
	check(MonologueData.is_immune(["insomniac"]), "insomniac is immune")
	check(not MonologueData.is_immune(["vain", "paranoid"]), "vain is not immune")
	check(is_equal_approx(MonologueData.looks_multiplier(["vain"]), 2.0), "vain multiplier 2")
	check(is_equal_approx(MonologueData.looks_multiplier([]), 1.0), "no traits multiplier 1")
	check(MonologueData.villain("collector").get("choices", []).size() >= 15, "collector has 15+ sets")
	check(bool(MonologueData.villain("the_mime").get("silent", false)), "mime is silent")


func _test_strip_text() -> void:
	check(MonologueStrip.bar_text(1.0) == "██████████", "full bar")
	check(MonologueStrip.bar_text(0.0) == "░░░░░░░░░░", "empty bar")
	check(MonologueStrip.bar_text(0.3) == "███░░░░░░░", "30 percent bar")


func _new_monologue() -> Monologue:
	var m: Monologue = Monologue.new()
	m.auto_ui = false
	m.outcome = func(pid: int, reason: String) -> void: _outcomes.append([pid, reason])
	m.ended.connect(func(pid: int, reason: String) -> void: _ended.append([pid, reason]))
	root.add_child(m)
	return m


func _slot_of(m: Monologue, kind: int) -> int:
	# Test peeks at the data to find which slot holds the wanted kind.
	var key: String = ["great", "okay", "bad"][kind]
	for c: Dictionary in MonologueData.villain(m.villain_id).get("choices", []):
		for i: int in m.options.size():
			if c.get(key, "") == m.options[i]:
				return i
	return -1


func _test_node() -> void:
	var m: Monologue = _new_monologue()
	var dist: Array = []
	m.distracted_changed.connect(func(on: bool) -> void: dist.append(on))
	check(not m.is_distracted(), "idle: not distracted")
	check(m.start(1, "collector"), "start returns true")
	check(m.active and m.is_distracted() and dist == [true], "active + distracted signal")
	check(m.options.size() == 3 and m.phase == Monologue.Phase.PICKING, "round has 3 options")
	check(m.distracted_near(Vector3(5, 0, 5)), "no stage position: everyone near")
	m.stage_position = Vector3.ZERO
	check(m.distracted_near(Vector3(3, 0, 0)) and not m.distracted_near(Vector3(80, 0, 0)), "distraction radius")
	check(not m.start(2, "gardener"), "second start while busy refused")
	check(_outcomes.size() == 1 and _outcomes[0][1] == "busy", "busy goes to outcome")
	_outcomes.clear()
	_ended.clear()
	# Great pick raises patience, bad pick lowers it, host validates round and slot.
	m._meter.patience = 50.0
	m.patience = 50.0
	var g: int = _slot_of(m, MonologueMeter.Kind.GREAT)
	check(g >= 0, "found the great option")
	m.submit_pick(g)
	check(m.phase == Monologue.Phase.REACT and m.last_kind == MonologueMeter.Kind.GREAT, "great resolved")
	check(m.patience > 55.0, "great pick raised patience (%f)" % m.patience)
	m.submit_pick(0) # ignored during REACT
	check(m.last_kind == MonologueMeter.Kind.GREAT, "pick during react ignored")
	m._begin_round()
	var stale: int = m.round_id - 1
	var p_before: float = m._meter.patience
	m._srv_pick(stale, 0)
	check(m._meter.patience == p_before and m.phase == Monologue.Phase.PICKING, "stale round pick rejected")
	var b: int = _slot_of(m, MonologueMeter.Kind.BAD)
	m.submit_pick(b)
	check(m.last_kind == MonologueMeter.Kind.BAD and m._meter.patience < p_before, "bad pick lowers patience")
	# Timeout counts as a bad pick.
	m._begin_round()
	var p2: float = m._meter.patience
	m.round_left = 0.0
	m._process(0.01)
	check(m.last_kind == MonologueMeter.Kind.TIMEOUT and m._meter.patience < p2, "timeout counts as bad")
	# Patience out -> outcome runs, distraction ends.
	m._meter.patience = 0.5
	m._process(0.5)
	check(not m.active and _ended.size() == 1 and _ended[0][1] == "patience", "ended on patience")
	check(_outcomes.size() == 1 and _outcomes[0] == [1, "patience"], "outcome callback ran")
	check(dist == [true, false] and not m.is_distracted(), "distracted_changed false at end")
	# Rescue ends it without the outcome.
	_outcomes.clear()
	_ended.clear()
	check(m.start(1, "leviathan"), "restart")
	check(m.rescue(2) and not m.active, "rescue ends it")
	check(_ended == [[1, "rescued"]] and _outcomes.is_empty(), "rescued: no outcome")
	check(m.start(1, "the_mime") and m.silent, "mime starts silent")
	m.stop("stopped")
	check(_ended.back() == [1, "stopped"] and _outcomes.is_empty(), "stop(): no outcome")
	m.stop("again") # no-op when idle
	# Insomniac: refused, straight to outcome.
	_outcomes.clear()
	_ended.clear()
	var refused: Array = []
	m.refused.connect(func(pid: int) -> void: refused.append(pid))
	check(not m.start(3, "collector", ["insomniac"]), "insomniac refuses")
	check(not m.active and refused == [3] and _outcomes == [[3, "refused"]], "insomniac straight to capture")
	# Vain wiring: looks multiplier lands in the meter.
	check(m.start(1, "count_mirror", ["vain"]) and is_equal_approx(m._meter.looks_multiplier, 2.0), "vain wired")
	m.stop()
	# Unknown villain goes to outcome rather than hanging.
	_outcomes.clear()
	check(not m.start(1, "nobody") and _outcomes.size() == 1, "unknown villain -> outcome")
	# Rescue prop validation.
	check(m.start(1, "collector"), "start for prop")
	var prop: MonologueRescueProp = MonologueRescueProp.new()
	prop.monologue = m
	root.add_child(prop)
	var scr: GDScript = GDScript.new()
	scr.source_code = "extends Node3D\nvar peer_id: int = 0\n"
	scr.reload()
	var hero: Node3D = Node3D.new()
	hero.set_script(scr)
	hero.set("peer_id", 1) # the caught hero
	var mate: Node3D = Node3D.new()
	mate.set_script(scr)
	mate.set("peer_id", 2)
	root.add_child(hero)
	root.add_child(mate)
	check(not prop.can_interact(hero), "caught hero cannot free themselves")
	check(prop.can_interact(mate), "teammate can free the hero")
	prop.interact(mate)
	check(not m.active and _ended.back() == [1, "rescued"], "prop interact rescues")
	check(not prop.can_interact(mate), "prop idle when nothing is happening")
	prop.free()
	hero.free()
	mate.free()
	m.queue_free()
