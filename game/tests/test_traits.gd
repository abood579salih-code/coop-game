extends SceneTree
## Villain traits: clues.json validity, TraitRoller determinism / contradictions / heat counts, reveal-one-free,
## TraitEffects, JournalState deduction narrowing, host merge, and the late-join snapshot.

var _failures: int = 0


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failures += 1
		print("  FAIL: ", what)


func _initialize() -> void:
	# --- data ---
	var problems: PackedStringArray = TraitClues.validate()
	_check(problems.is_empty(), "clues.json valid: %s" % ", ".join(problems))
	_check(TraitClues.validate().size() == 0 and TraitClues.trait_ids().size() == 6, "six traits")
	var f: FileAccess = FileAccess.open("res://../docs/progression/data/modifiers.json", FileAccess.READ)
	if f != null: ## ids and params stay in sync with the design data
		var mod: Dictionary = JSON.parse_string(f.get_as_text())
		var doc_ids: Array = (mod["villain_traits"] as Array).map(func(t: Dictionary) -> String: return String(t["id"]))
		var ids: Array = TraitClues.trait_ids().map(func(s: StringName) -> String: return String(s))
		doc_ids.sort()
		ids.sort()
		_check(doc_ids == ids, "trait ids match modifiers.json (%s vs %s)" % [doc_ids, ids])
		for t: Dictionary in mod["villain_traits"]:
			var fx: Dictionary = TraitClues.get_trait(StringName(t["id"])).get("effects", {})
			for k: String in (t["params"] as Dictionary):
				if k in ["patrol_gap_mult", "loot_in_open"]: ## loot_in_open is exposed as loot_in_view
					continue
				_check(fx.has(k) and is_equal_approx(float(fx[k]) if not fx[k] is bool else 1.0, float(t["params"][k]) if not t["params"][k] is bool else 1.0), "%s.%s matches modifiers.json" % [t["id"], k])

	# --- heat counts ---
	_check(TraitClues.count_for_heat(0) == 1 and TraitClues.count_for_heat(1) == 1, "heat 0-1 -> 1 trait")
	_check(TraitClues.count_for_heat(2) == 2 and TraitClues.count_for_heat(3) == 2, "heat 2-3 -> 2 traits")
	_check(TraitClues.count_for_heat(4) == 3 and TraitClues.count_for_heat(9) == 3, "heat 4+ -> 3 traits")
	for heat: int in [0, 2, 5]:
		for s: int in 40:
			_check(TraitRoller.roll(&"collector", heat, s).size() == TraitClues.count_for_heat(heat), "roll size at heat %d seed %d" % [heat, s])

	# --- determinism and contradictions ---
	_check(TraitRoller.roll(&"collector", 4, 99) == TraitRoller.roll(&"collector", 4, 99), "same seed, same traits")
	var varied: Dictionary = {}
	for s: int in 60:
		varied[TraitRoller.roll(&"collector", 4, s)] = true
	_check(varied.size() > 5, "different seeds give variety (%d)" % varied.size())
	for s: int in 500:
		var r: Array[StringName] = TraitRoller.roll(&"leviathan", 5, s)
		_check(not (r.has(&"insomniac") and r.has(&"night_owl")), "no insomniac+night_owl (seed %d)" % s)
		_check(not (r.has(&"paranoid") and r.has(&"show_off")), "no paranoid+show_off (seed %d)" % s)
		var uniq: Dictionary = {}
		for t: StringName in r:
			uniq[t] = true
		_check(uniq.size() == r.size(), "no duplicate traits (seed %d)" % s)
	# --- villain rules ---
	for s: int in 80:
		_check(TraitRoller.roll(&"count_mirror", 0, s)[0] == &"vain", "count_mirror always vain")
		_check(TraitRoller.roll(&"gardener", 2, s).has(&"pet_lover"), "gardener always pet lover")
		_check(not TraitRoller.roll(&"madame_minute", 5, s).has(&"night_owl"), "madame_minute never night owl")
		_check(not TraitRoller.roll(&"the_mime", 5, s).has(&"paranoid"), "mime never paranoid")
	_check(TraitRoller.roll(&"collector", 0, 1, 0).is_empty(), "count_override 0")
	_check(TraitRoller.roll(&"collector", 0, 1, 99).size() >= 3, "override clamps to what can fit without clashes")

	# --- reveal free ---
	var rolled: Array[StringName] = TraitRoller.roll(&"collector", 4, 7)
	var rev: StringName = TraitRoller.reveal_free(rolled, 7)
	_check(rolled.has(rev), "reveal is one of the rolled traits")
	_check(rev == TraitRoller.reveal_free(rolled, 7), "reveal deterministic")
	_check(TraitRoller.reveal_free([] as Array[StringName], 1) == &"", "reveal on empty")

	# --- effects ---
	var none: Dictionary = TraitEffects.for_traits([])
	_check(is_equal_approx(none["detect_mult"], 1.0) and not none["monologue_immune"] and not none["loot_in_view"], "no traits = neutral")
	var ins: Dictionary = TraitEffects.for_traits([&"insomniac"])
	_check(ins["monologue_immune"] == true and is_equal_approx(ins["guard_react_mult"], 1.3) and is_equal_approx(ins["patrol_gap_mult"], 0.0), "insomniac effects")
	var combo: Dictionary = TraitEffects.for_traits([&"night_owl", &"paranoid"])
	_check(is_equal_approx(combo["detect_mult"], 1.15 * 1.1), "detect_mult multiplies")
	_check(combo["extra_cameras"] is int and combo["extra_cameras"] == 6, "ints stay ints")
	_check(TraitEffects.for_traits([&"show_off"])["loot_in_view"] == true, "show_off loot_in_view")
	_check(is_equal_approx(TraitEffects.for_traits([&"vain"])["monologue_bonus_s"], 15.0), "vain monologue bonus")

	# --- journal: deduction narrowing ---
	var j: JournalState = JournalState.new()
	var toasts: Array = []
	j.clue_reported.connect(func(t: StringName, c: StringName, p: int, n: bool) -> void: toasts.append([t, c, p, n]))
	j.setup(&"collector", [&"vain", &"pet_lover"] as Array[StringName])
	var d: Dictionary = j.deduction()
	_check((d["candidates"] as Array).size() == 6 and j.trait_count == 2, "fresh journal: 6 candidates, 2 traits")
	_check(not j.mark_clue(&"vain", &"nope", 1) and not j.report_clue(&"nope", &"x", 1), "unknown clue refused")
	_check(j.mark_clue(&"insomniac", &"coffee_mugs", 2) == true, "mark new clue")
	_check(j.mark_clue(&"insomniac", &"coffee_mugs", 3) == false, "same clue again is not new")
	_check(j.clues["insomniac.coffee_mugs"]["peers"] == [2, 3], "two peers merged on one clue")
	d = j.deduction()
	_check(d["candidates"][0] == &"insomniac", "insomniac floats to the top")
	_check((d["candidates"] as Array).size() == 6, "a medium manual mark eliminates nothing")
	j.report_clue(&"insomniac", &"monologue_immune", 1) ## verified high clue locks insomniac
	d = j.deduction()
	_check((d["eliminated"] as Array).has(&"night_owl") and not (d["candidates"] as Array).has(&"night_owl"), "verified high clue eliminates contradiction")
	j.rule_out(&"paranoid")
	_check(not (j.deduction()["candidates"] as Array).has(&"paranoid"), "manual rule out")
	j.rule_out(&"paranoid", false)
	_check((j.deduction()["candidates"] as Array).has(&"paranoid"), "rule out can be undone")
	# wrong confirm is roasted (host knows the truth)
	var wrong: Array = []
	j.guess_wrong.connect(func(t: StringName) -> void: wrong.append(t))
	_check(j.confirm_trait(&"insomniac") == false and wrong == [&"insomniac"], "wrong confirm rejected and signalled")
	_check((j.deduction()["eliminated"] as Array).has(&"insomniac"), "wrong guess rules the trait out")
	_check(j.confirm_trait(&"vain") == true and j.is_confirmed(&"vain"), "right confirm")
	d = j.deduction()
	_check(not bool(d["solved"]) and (d["candidates"] as Array).size() >= 1, "1 of 2 confirmed: not solved")
	j.reveal_free(&"pet_lover")
	d = j.deduction()
	_check(bool(d["solved"]) and (d["candidates"] as Array).is_empty(), "all N confirmed: everything else eliminated")
	_check(j.tipped == [&"pet_lover"], "informant tip recorded")
	_check(j.status_line().begins_with("CASE CLOSED"), "status line when solved")
	_check(toasts.size() >= 3 and toasts[0][3] == true and toasts[1][3] == false, "clue_reported fires with is_new")

	# villain exclusions narrow from the start
	var j2: JournalState = JournalState.new()
	j2.setup(&"madame_minute", [&"vain"] as Array[StringName])
	_check(not (j2.deduction()["candidates"] as Array).has(&"night_owl"), "excluded trait never a candidate")

	# --- late-join snapshot ---
	var snap: Dictionary = j.snapshot()
	_check(not snap.has("truth") and not JSON.stringify(snap).contains("\"truth\""), "snapshot never carries the secret traits")
	var late: JournalState = JournalState.new()
	var late_toasts: Array = []
	late.clue_reported.connect(func(t: StringName, c: StringName, p: int, n: bool) -> void: late_toasts.append(c))
	var changes: Array = [0]
	late.changed.connect(func() -> void: changes[0] += 1)
	late.apply_snapshot(snap)
	_check(late.clues.size() == j.clues.size() and late.confirmed == j.confirmed and late.ruled_out == j.ruled_out, "late joiner has the same journal")
	_check(late.trait_count == 2 and late.villain_id == &"collector" and late.tipped == j.tipped, "late joiner count, villain, tips")
	_check(late_toasts.is_empty() and changes[0] == 1, "first snapshot: changed, but no toast spam")
	_check(JSON.stringify(late.deduction()["candidates"]) == JSON.stringify(j.deduction()["candidates"]), "late joiner deduces the same")
	_check(late.clues["insomniac.coffee_mugs"]["peers"] == [2, 3], "peer arrays keep int type after the trip")
	var snap2: Dictionary = JSON.parse_string(JSON.stringify(snap)) ## simulate wire/JSON float conversion
	var late2: JournalState = JournalState.new()
	late2.apply_snapshot(snap2)
	_check(late2.is_confirmed(&"vain") and late2.clues["insomniac.coffee_mugs"]["peers"] == [2, 3], "snapshot survives JSON")
	var j3: JournalState = JournalState.new()
	j3.setup(&"collector", [&"vain"] as Array[StringName])
	j3.report_clue(&"vain", &"mirrors", 4)
	late.apply_snapshot(j3.snapshot()) ## a second snapshot does toast
	_check(late_toasts == [&"mirrors"], "later snapshots announce new clues once (%s)" % [late_toasts])

	for n: Node in [j, j2, j3, late, late2]:
		n.free()
	if _failures == 0:
		print("PASS test_traits")
	quit(1 if _failures > 0 else 0)
