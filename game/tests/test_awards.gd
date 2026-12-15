extends SceneTree
## Caper Awards: RunStats counters, award data validity, AwardPicker determinism / distinctness, and the show's results.

var _failures: int = 0


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failures += 1
		print("  FAIL: ", what)


func _players(n: int) -> Array:
	var names: Array[String] = ["Mabel", "Dexter", "Priya", "Bartholomew"]
	var out: Array = []
	for i: int in n:
		out.append({"peer_id": i + 1, "name": names[i], "color_index": i})
	return out


func _busy_snapshot() -> Dictionary:
	return {
		1: {"prize_dropped": 4.0, "distance_m": 310.0, "times_spotted": 2.0, "times_caught": 1.0},
		2: {"big_guy_head_s": 42.0, "distance_m": 120.0, "falls": 1.0, "times_spotted": 1.0},
		3: {"fusions_ok": 3.0, "falls": 6.0, "distance_m": 240.0, "times_spotted": 4.0},
		4: {"big_guy_legs_s": 60.0, "distance_m": 400.0, "prize_carry_s": 20.0},
	}


func _ids(res: Array[Dictionary]) -> Array:
	return res.map(func(r: Dictionary) -> String: return String(r["award_id"]))


func _initialize() -> void:
	var awards: Array[Dictionary] = AwardPicker.load_awards()

	# --- data ---
	_check(awards.size() >= 24, "24+ awards (%d)" % awards.size())
	var problems: PackedStringArray = AwardPicker.validate(awards)
	_check(problems.is_empty(), "awards.json valid: %s" % ", ".join(problems))
	for a: Dictionary in awards:
		var t: String = String(a["blurb"]).replace("{name}", "X").replace("{value}", "1")
		_check(not "{" in t, "blurb placeholders resolved for %s" % a["id"])
	_check(AwardPicker.validate([{"id": "x"}]).size() > 0, "validate catches junk")

	# --- RunStats ---
	var rs: RunStats = RunStats.new()
	rs.add(1, &"falls")
	rs.add(1, &"falls", 2.0)
	rs.set_max(2, &"longest_unseen_s", 10.0)
	rs.set_max(2, &"longest_unseen_s", 4.0)
	_check(is_equal_approx(rs.get_stat(1, &"falls"), 3.0), "add accumulates")
	_check(is_equal_approx(rs.get_stat(2, &"longest_unseen_s"), 10.0), "set_max keeps the max")
	_check(rs.get_stat(9, &"falls") == 0.0, "unknown peer reads 0")
	var snap: Dictionary = rs.snapshot()
	_check(is_equal_approx(float((snap[1] as Dictionary)["falls"]), 3.0), "snapshot has String keys")
	_check(JSON.stringify(snap).length() > 2, "snapshot is JSON-safe")
	rs.reset()
	_check(rs.snapshot().is_empty(), "reset clears")
	rs.free()

	# --- picker: determinism, distinctness, sizes ---
	for n: int in [1, 2, 3, 4]:
		var a: Array[Dictionary] = AwardPicker.pick(_busy_snapshot(), _players(n), awards, 42)
		var b: Array[Dictionary] = AwardPicker.pick(_busy_snapshot(), _players(n), awards, 42)
		_check(a.size() == n, "%d players -> %d results" % [n, a.size()])
		_check(a == b, "deterministic for seed (%d players)" % n)
		var ids: Array = _ids(a)
		var uniq: Dictionary = {}
		for id: Variant in ids:
			uniq[id] = true
		_check(uniq.size() == n, "distinct awards for %d players: %s" % [n, ids])
		for r: Dictionary in a:
			_check(not String(r["title"]).is_empty() and String(r["blurb"]).contains(String(r["name"])), "result has title and name in blurb")
			_check(not "{" in String(r["blurb"]), "blurb filled in")
	var full: Array[Dictionary] = AwardPicker.pick(_busy_snapshot(), _players(4), awards, 1)
	var by_peer: Dictionary = {}
	for r: Dictionary in full:
		by_peer[r["peer_id"]] = r["award_id"]
	_check(by_peer[1] == "butterfingers", "dropper gets Butterfingers (%s)" % by_peer[1])
	_check(by_peer[2] == "method_actor", "head gets Method Actor (%s)" % by_peer[2])
	_check(by_peer[3] == "professional_distraction", "spotted-never-caught gets Professional Distraction (%s)" % by_peer[3])
	var lava: Array[Dictionary] = AwardPicker.pick({1: {"falls": 5.0}, 2: {"falls": 1.0}}, _players(2), awards, 9)
	_check(lava[0]["award_id"] == "floor_is_lava" and String(lava[0]["blurb"]).contains("5"), "faller gets The Floor Is Lava")
	_check(by_peer[4] == "who_was_legs", "legs gets Who Was Legs? (%s)" % by_peer[4])
	_check(String(full[0]["blurb"]).contains("4"), "{value} formatted")

	# --- all-zero and empty ---
	for n: int in [1, 2, 3, 4]:
		var zero: Dictionary = {}
		for i: int in n:
			zero[i + 1] = {}
		var z: Array[Dictionary] = AwardPicker.pick(zero, _players(n), awards, 5)
		var uniq2: Dictionary = {}
		for id: Variant in _ids(z):
			uniq2[id] = true
		_check(z.size() == n and uniq2.size() == n, "all-zero stats, %d players: distinct participation awards" % n)
	_check(AwardPicker.pick({}, _players(4), awards, 5).size() == 4, "empty snapshot still awards everyone")
	_check(AwardPicker.pick({}, [], awards, 5).is_empty(), "no players -> no results")

	# --- seed changes tie-breaks, but never breaks the rules ---
	var seen_variants: Dictionary = {}
	for s: int in 40:
		var r: Array[Dictionary] = AwardPicker.pick({1: {}, 2: {}, 3: {}, 4: {}}, _players(4), awards, s)
		seen_variants[str(_ids(r))] = true
	_check(seen_variants.size() > 1, "seed varies participation awards")

	# --- unseen / lowest rules ---
	var calm: Dictionary = {1: {"distance_m": 100.0}, 2: {"distance_m": 100.0, "times_spotted": 3.0}}
	var c: Array[Dictionary] = AwardPicker.pick(calm, _players(2), awards, 3)
	_check(c[0]["award_id"] == "unseen" or c[0]["award_id"] == "cat_burglar", "never-spotted player gets a stealth award (%s)" % c[0]["award_id"])
	_check(c[1]["award_id"] == "professional_distraction", "spotted but not caught = Professional Distraction (%s)" % c[1]["award_id"])
	var caught: Dictionary = {1: {"distance_m": 100.0, "times_spotted": 3.0, "times_caught": 1.0}, 2: {"distance_m": 100.0}}
	_check(AwardPicker.pick(caught, _players(2), awards, 3)[0]["award_id"] != "professional_distraction", "caught players are not Professional Distraction")
	_check(AwardPicker.pick({1: {"distance_m": 5.0}, 2: {"distance_m": 5.0}}, _players(2), awards, 3).size() == 2, "equal lowest handled")

	# --- string keys (after JSON / RPC) work too ---
	var strkeys: Dictionary = {}
	for k: Variant in _busy_snapshot():
		strkeys[str(k)] = _busy_snapshot()[k]
	_check(AwardPicker.pick(strkeys, _players(4), awards, 1) == full, "String peer keys give the same result")

	# --- the show scene loads and plays ---
	var show: AwardsShow = AwardsShow.new()
	root.add_child(show)
	var done: Array[bool] = [false]
	show.finished.connect(func() -> void: done[0] = true)
	show.start_local(full)
	_check(show.get_results() == full and show.is_running(), "show starts with results")
	for i: int in 8:
		await process_frame
		show.skip()
		await process_frame
		show._process(1.0)
	for i: int in 12:
		show.skip()
		show._process(1.0)
		show._process(1.0)
	_check(done[0] and not show.is_running(), "show finishes when skipped through")
	show.queue_free()

	print("PASS test_awards" if _failures == 0 else "FAIL test_awards (%d)" % _failures)
	quit(1 if _failures > 0 else 0)
