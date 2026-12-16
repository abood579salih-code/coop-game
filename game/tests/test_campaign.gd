extends SceneTree
## Campaign director: run order, the Mime unlock, all four ending branches, placeholder filling, beats.json and
## endings.json validity, determinism, and a headless smoke of the EndingCards player.

var _failures: int = 0


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failures += 1
		print("  FAIL: ", what)


func _profile(beaten: Array = [], history: Array = [], flags: Dictionary = {}) -> Dictionary:
	var p: Dictionary = MetaProfile.fresh(1_765_000_000)
	for v: String in beaten:
		p["villains_beaten"][v] = 1
	p["history"] = history
	p["flags"] = flags
	p["runs_played"] = history.size()
	return p


func _row(villain: String, won: bool, i: int = 0) -> Dictionary:
	return {"run_id": "r%s%d" % [villain, i], "unix": 1_765_000_000 + i * 100, "villain": villain, "won": won}


func _five_rows(wipe_on_last: bool) -> Array:
	var rows: Array = []
	for i: int in 4:
		rows.append(_row(CampaignState.VILLAINS[i], true, i))
	if wipe_on_last:
		rows.append(_row("leviathan", false, 4))
	rows.append(_row("leviathan", true, 5))
	return rows


func _tips(runs: Array) -> Dictionary:
	var f: Dictionary = {}
	for r: int in runs:
		f["mime_tipped_" + CampaignState.VILLAINS[r - 1]] = true
	return f


func _initialize() -> void:
	_run_order()
	_mime_unlock()
	_endings()
	_tips_and_context()
	_beats_data()
	_beats_selection()
	_endings_data()
	_ending_cards_smoke()
	if _failures == 0:
		print("PASS test_campaign (all checks passed)")
		quit(0)
	else:
		print("test_campaign: %d failures" % _failures)
		quit(1)


func _run_order() -> void:
	var fresh: Dictionary = _profile()
	var n: Dictionary = CampaignState.next_run(fresh)
	_check(n["run"] == 1 and n["villain"] == "collector" and n["phase"] == "campaign", "fresh profile -> run 1 Collector")
	for i: int in 5:
		var beaten: Array = CampaignState.VILLAINS.slice(0, i)
		var nx: Dictionary = CampaignState.next_run(_profile(beaten))
		_check(nx["run"] == i + 1 and nx["villain"] == CampaignState.VILLAINS[i], "after %d beaten -> run %d" % [i, i + 1])
	# a skipped villain (shuffled campaigns) is still the lowest unbeaten
	_check(CampaignState.next_run(_profile(["collector", "count_mirror"]))["run"] == 2, "gap: lowest unbeaten run")
	_check(CampaignState.villain_for_run(6) == "the_mime" and CampaignState.villain_for_run(0) == "" and CampaignState.villain_for_run(7) == "", "villain_for_run bounds")
	_check(CampaignState.run_for_villain("madame_minute") == 4 and CampaignState.run_for_villain("the_mime") == 6 and CampaignState.run_for_villain("nobody") == 0, "run_for_villain")
	_check(CampaignState.beaten_count(_profile(["collector", "gardener", "the_mime"])) == 2, "the Mime is not one of the five")
	_check(CampaignState.next_run(_profile(["collector"]))["secret"] == false, "run 2 is not secret")


func _mime_unlock() -> void:
	var all5: Array = CampaignState.VILLAINS.duplicate()
	_check(not CampaignState.mime_unlocked(_profile()), "fresh: mime locked")
	_check(not CampaignState.mime_unlocked(_profile(all5.slice(0, 4))), "four beaten: mime locked")
	var clean: Dictionary = _profile(all5, _five_rows(false))
	_check(CampaignState.mime_unlocked(clean), "all five, clean last run: unlocked")
	var n: Dictionary = CampaignState.next_run(clean)
	_check(n["run"] == 6 and n["secret"] == true and n["phase"] == "secret", "next run is the secret run 6")
	var wiped: Dictionary = _profile(all5, _five_rows(true))
	_check(not CampaignState.mime_unlocked(wiped), "wiped on the last run: still locked")
	var nw: Dictionary = CampaignState.next_run(wiped)
	_check(nw["run"] == 5 and nw["replay"] == true and nw["phase"] == "replay_last", "locked + all beaten -> replay run 5")
	# replaying Leviathan cleanly afterwards unlocks it
	var rows: Array = _five_rows(true)
	rows.append(_row("leviathan", true, 9))
	_check(CampaignState.mime_unlocked(_profile(all5, rows)), "a later clean win of the last run unlocks the Mime")
	# old profile without history rows: flag decides
	_check(CampaignState.mime_unlocked(_profile(all5)), "no history, no wipe flag: unlocked")
	_check(not CampaignState.mime_unlocked(_profile(all5, [], {"campaign_last_run_wiped": true})), "no history, wipe flag: locked")
	_check(CampaignState.mime_unlocked(_profile([], [], {"mime_unlocked": true})), "explicit flag unlocks")
	var done: Dictionary = _profile(all5 + ["the_mime"], _five_rows(false))
	var ne: Dictionary = CampaignState.next_run(done)
	_check(ne["phase"] == "encore" and ne["run"] == 1 and ne["encore"] == true, "Mime beaten -> encore from run 1")
	_check(CampaignState.losses_before_first_win(wiped, "leviathan") == 1, "one loss before the first Leviathan win")
	_check(CampaignState.losses_before_first_win(_profile(), "leviathan") == -1, "no win: -1")


func _endings() -> void:
	var all5: Array = CampaignState.VILLAINS.duplicate()
	var cake: Dictionary = _profile(all5, _five_rows(true))
	_check(CampaignState.ending_for(cake, "leviathan") == "cake", "wipe on the last run -> cake")
	var shush: Dictionary = _profile(all5, _five_rows(false))
	_check(CampaignState.ending_for(shush, "leviathan") == "big_shush", "clean last run -> big shush")
	# wipes on EARLIER runs do not matter
	var early: Array = [_row("collector", false, 0), _row("collector", true, 1), _row("gardener", false, 2), _row("gardener", true, 3), _row("count_mirror", true, 4), _row("madame_minute", true, 5), _row("leviathan", true, 6)]
	_check(CampaignState.ending_for(_profile(all5, early), "leviathan") == "big_shush", "earlier wipes do not block the big shush")
	# cake, then a clean replay: the latest win decides
	var rows: Array = _five_rows(true)
	rows.append(_row("leviathan", true, 9))
	_check(CampaignState.ending_for(_profile(all5, rows), "leviathan") == "big_shush", "clean replay after cake -> big shush")
	var mime_p: Dictionary = _profile(all5 + ["the_mime"], _five_rows(false) + [_row("the_mime", true, 20)])
	_check(CampaignState.ending_for(mime_p, "the_mime") == "thank_you", "mime beaten, no/partial tips -> thank you")
	var part: Dictionary = _profile(all5 + ["the_mime"], _five_rows(false) + [_row("the_mime", true, 20)], _tips([1, 2, 3, 4]))
	_check(CampaignState.ending_for(part, "the_mime") == "thank_you", "four of five tips -> thank you")
	var ovation: Dictionary = _profile(all5 + ["the_mime"], _five_rows(false) + [_row("the_mime", true, 20)], _tips([1, 2, 3, 4, 5]))
	_check(CampaignState.ending_for(ovation, "the_mime") == "standing_ovation", "five tips + mime beaten -> standing ovation")
	_check(CampaignState.ending_for(_profile(all5, _five_rows(false)), "the_mime") == "", "mime not beaten: no ending")
	_check(CampaignState.ending_for(shush, "collector") == "", "other villains have no ending")
	# old profile, no history
	_check(CampaignState.ending_for(_profile(all5), "leviathan") == "big_shush", "no history: big shush by default")
	_check(CampaignState.ending_for(_profile(all5, [], {"campaign_last_run_wiped": true}), "leviathan") == "cake", "no history + wipe flag: cake")
	# pending_ending follows the last history row and the seen flag
	_check(CampaignState.pending_ending(shush) == "big_shush", "pending: just beat Leviathan clean")
	CampaignState.mark_ending_seen(shush, "big_shush")
	_check(CampaignState.pending_ending(shush) == "", "pending: already seen")
	_check(CampaignState.ending_seen(shush, "big_shush") and not CampaignState.ending_seen(shush, "cake"), "ending_seen flags")
	var lost: Dictionary = _profile(all5, _five_rows(false) + [_row("collector", false, 30)])
	_check(CampaignState.pending_ending(lost) == "", "pending: last run was a loss")
	_check(CampaignState.pending_ending(_profile(["collector"], [_row("collector", true)])) == "", "pending: ordinary win has no ending")
	_check(CampaignState.pending_ending(_profile()) == "", "pending: empty profile")
	_check(CampaignState.ENDINGS.size() == 4, "four endings")


func _tips_and_context() -> void:
	var p: Dictionary = _profile(["collector"], [_row("collector", true, 0)])
	_check(not CampaignState.mime_tipped(p, 1), "no tip yet")
	CampaignState.set_mime_tipped(p, 1)
	_check(CampaignState.mime_tipped(p, 1) and CampaignState.mime_tip_count(p) == 1, "set_mime_tipped")
	var alt: Dictionary = _profile([], [], {"mime_tipped_level_02": true, "mime_tip_3": true})
	_check(CampaignState.mime_tipped(alt, 2) and CampaignState.mime_tipped(alt, 3) and not CampaignState.mime_tipped(alt, 1), "alternate flag spellings")
	_check(not CampaignState.mime_tipped(alt, 0) and not CampaignState.mime_tipped(alt, 6), "tips only exist for runs 1-5")
	# crew nostalgia
	var names: Array = ["Mabel", "Dexter", "Priya", "Bartholomew"]
	var q: Dictionary = _profile(["collector"], [_row("collector", true, 0), _row("collector", true, 1)])
	q["last_played_unix"] = 1_000_000
	for n: String in names:
		q["crew"][n] = {"runs": 7}
	q["crew"]["Priya"]["runs"] = 5
	q["crew_name"] = "The Marigold Mob"
	var now: int = 1_000_000 + 2 * 86400
	_check(CampaignState.returning_crew(q, names, now), "returning crew after two days")
	_check(not CampaignState.returning_crew(q, names, 1_000_000 + 600), "same evening is not a previous night")
	_check(not CampaignState.returning_crew(q, names.slice(0, 3), now), "three players is not the whole crew")
	_check(not CampaignState.returning_crew(q, ["Mabel", "Dexter", "Priya", "Stranger"], now), "a stranger breaks the reunion")
	_check(CampaignState.runs_together(q, names) == 5, "runs together = the smallest personal count")
	_check(CampaignState.crew_name(q) == "The Marigold Mob" and CampaignState.crew_name(_profile()) == "the Capers", "crew name and fallback")
	var ctx: Dictionary = CampaignState.context(q, 2, names, now)
	_check(ctx["returning_crew"] and ctx["runs"] == 5 and ctx["crew"] == "The Marigold Mob" and ctx["villain"] == "gardener" and ctx["next_villain_name"] == "Count Mirror", "context fields")
	_check(not ctx["first_time"] and not ctx["after_wipe"], "context: not first time, not after wipe")
	_check(CampaignState.context(_profile(), 1)["first_time"], "context: first time on a fresh profile")
	_check(CampaignState.context(_profile([], [_row("collector", false)]), 1)["after_wipe"], "context: after a wipe")
	var tipped: Dictionary = _profile([], [], _tips([1]))
	_check(CampaignState.context(tipped, 2)["tipped_prev"] and CampaignState.context(tipped, 1)["tipped_this"], "context: tipped_prev / tipped_this")
	_check(CampaignState.context(_profile([], [], _tips([1, 2, 3, 4, 5])), 6)["tipped_all"], "context: tipped_all")
	_check(CampaignState.context(_profile(), 5)["next_villain"] == "", "run 5 has no next lair villain")
	_check(CampaignState.summary(q)["runs"] == 2, "summary runs")


func _beats_data() -> void:
	var data: Dictionary = RunBeats.load_data()
	_check(not data.is_empty(), "beats.json loads")
	var problems: PackedStringArray = RunBeats.validate(data)
	_check(problems.is_empty(), "beats.json valid: %s" % "; ".join(problems))
	for r: int in range(1, 7):
		var e: Dictionary = data["runs"][str(r)]
		for slot: String in ["briefing", "tip", "receipt"]:
			_check((e[slot] as Array).size() >= 6, "run %d %s has 6+ lines" % [r, slot])
	for slot: String in ["first_time", "returning_crew", "after_wipe", "tipped_mime", "tipped_all", "receipt_wipe", "tipped_receipt"]:
		_check((data["variants"][slot] as Array).size() >= 6, "variant %s has 6+ lines" % slot)
	# the returning-friends variants really use the placeholders
	var uses_crew: int = 0
	var uses_runs: int = 0
	for t: String in data["variants"]["returning_crew"]:
		uses_crew += 1 if "{crew}" in t else 0
		uses_runs += 1 if "{runs}" in t else 0
	_check(uses_crew >= 3 and uses_runs >= 3, "returning_crew lines reference {crew} and {runs}")
	_check(RunBeats.validate({"runs": {"1": {"briefing": ["{oops}"]}}}).size() > 0, "validate catches junk")
	# every placeholder filled in every pool for every run's real context: no braces survive
	var p: Dictionary = _profile(["collector"], [_row("collector", true)])
	for r: int in range(1, 7):
		var ctx: Dictionary = CampaignState.context(p, r, ["A", "B", "C", "D"], 5_000_000_000)
		ctx["returning_crew"] = true
		ctx["after_wipe"] = true
		ctx["tipped_prev"] = true
		ctx["tipped_this"] = true
		ctx["tipped_all"] = true
		for s: int in 30:
			for line: Dictionary in RunBeats.briefing(ctx, s) + RunBeats.receipt(ctx, true, s) + RunBeats.receipt(ctx, false, s) + [RunBeats.tip(ctx, ["vain", "insomniac", "", "paranoid"][s % 4], s)]:
				_check(not "{" in String(line["text"]) and not "}" in String(line["text"]) and String(line["text"]) != "", "run %d seed %d: no braces, not empty: '%s'" % [r, s, line["text"]])
				_check(String(line["text"]).length() <= (RunBeats.MAX_TIP_LEN if line["speaker"] == "benchley" else RunBeats.MAX_LEN), "run %d line short enough: '%s'" % [r, line["text"]])


func _beats_selection() -> void:
	_check(RunBeats.fill("{crew} did {runs} runs", {"crew": "The Mob", "runs": 12}) == "The Mob did 12 runs", "fill substitutes")
	_check(RunBeats.fill("{nothing}", {"crew": "x"}) == "{nothing}", "fill leaves unknown placeholders")
	_check(RunBeats.placeholders_in("{crew} and {runs} and {crew}") == ["crew", "runs"], "placeholders_in")
	var base: Dictionary = {"run": 3, "villain_name": "Count Mirror", "next_villain_name": "Madame Minute", "crew": "The Mob", "runs": 9}
	var a: Array[Dictionary] = RunBeats.briefing(base, 42)
	var b: Array[Dictionary] = RunBeats.briefing(base, 42)
	_check(a == b, "briefing is deterministic for a seed")
	_check(a.size() == 2 and a[0]["text"] != a[1]["text"], "plain briefing = 2 distinct lines")
	_check(a[0]["speaker"] == "static" and not a[0]["card"], "briefing speaker and card flag")
	var variety: Dictionary = {}
	for s: int in 40:
		variety[RunBeats.briefing(base, s)[0]["text"]] = true
	_check(variety.size() >= 4, "seeds give variety (%d distinct first lines)" % variety.size())
	var pool: Array = RunBeats.load_data()["runs"]["3"]["briefing"]
	_check(pool.has(a[0]["text"]) and pool.has(a[1]["text"]), "plain briefing lines come from the run's pool")
	# variants
	var first: Dictionary = base.duplicate()
	first["run"] = 1
	first["first_time"] = true
	var fv: Array[Dictionary] = RunBeats.briefing(first, 1)
	_check(fv.size() == 3 and RunBeats.load_data()["variants"]["first_time"].has(fv[0]["text"]), "first time: opener from first_time")
	var wipe: Dictionary = base.duplicate()
	wipe["after_wipe"] = true
	_check(RunBeats.load_data()["variants"]["after_wipe"].has(RunBeats.briefing(wipe, 2)[0]["text"]), "after wipe: opener from after_wipe")
	var ret: Dictionary = base.duplicate()
	ret["returning_crew"] = true
	ret["after_wipe"] = true
	var rl: Array[Dictionary] = RunBeats.briefing(ret, 3)
	_check(rl.size() == 3, "returning: opener plus two lines")
	var any_crew: bool = false
	for s: int in 30:
		var t: String = String(RunBeats.briefing(ret, s)[0]["text"])
		any_crew = any_crew or "The Mob" in t
		_check(not "{" in t, "returning opener filled")
	_check(any_crew, "returning opener mentions the crew name")
	var returning_nine: bool = false
	for s: int in 40:
		returning_nine = returning_nine or "9" in String(RunBeats.briefing(ret, s)[0]["text"])
	_check(returning_nine, "returning opener mentions the run count")
	var tip_ctx: Dictionary = base.duplicate()
	tip_ctx["tipped_prev"] = true
	_check(RunBeats.load_data()["variants"]["tipped_mime"].has(RunBeats.briefing(tip_ctx, 4)[0]["text"]), "tipped hat: opener from tipped_mime")
	# run 6 is cards
	var six: Dictionary = {"run": 6, "crew": "The Mob", "runs": 9, "villain_name": "The Mime"}
	for line: Dictionary in RunBeats.briefing(six, 5):
		_check(line["card"] == true, "run 6 briefing is cards")
	six["tipped_all"] = true
	_check(RunBeats.briefing(six, 5)[0]["card"] == true and RunBeats.load_data()["variants"]["tipped_all"].has("[CARD] " + String(RunBeats.briefing(six, 5)[0]["text"])), "run 6 all tips: tipped_all opener")
	_check(RunBeats.tip(six, "vain", 3)["card"] == true, "run 6 tip is a card")
	# tip carries the trait id for the traits module
	var tp: Dictionary = RunBeats.tip(base, "vain", 8)
	_check(tp["trait"] == "vain" and tp["speaker"] == "benchley" and not "{" in String(tp["text"]), "tip returns the trait id")
	var clue_ok: bool = false
	for h: String in RunBeats.load_data()["trait_hints"]["vain"]["say"]:
		clue_ok = clue_ok or h in String(tp["text"])
	_check(clue_ok, "tip text contains a vain clue")
	_check(RunBeats.tip(base, "", 8)["trait"] == "", "no trait known: empty trait id")
	_check(RunBeats.tip(base, "not_a_trait", 8)["trait"] == "", "unknown trait: empty trait id")
	for t: String in ["paranoid", "night_owl", "show_off", "pet_lover", "vain", "insomniac"]:
		_check(RunBeats.tip(base, t, 1)["trait"] == t, "tip for %s" % t)
	# receipts
	var win: Array[Dictionary] = RunBeats.receipt(base, true, 5)
	_check(win.size() == 1 and RunBeats.load_data()["runs"]["3"]["receipt"].size() >= 6, "receipt: one line on a win")
	var seen_next: bool = false
	for s: int in 30:
		seen_next = seen_next or "Madame Minute" in String(RunBeats.receipt(base, true, s)[0]["text"])
	_check(seen_next, "win receipt points at the next villain")
	var lose: Array[Dictionary] = RunBeats.receipt(base, false, 5)
	_check(lose.size() == 1, "receipt after a wipe: one line")
	var seen_same: bool = false
	for s: int in 30:
		seen_same = seen_same or "Count Mirror" in String(RunBeats.receipt(base, false, s)[0]["text"])
	_check(seen_same, "wipe receipt names the same villain again")
	var tipped: Dictionary = base.duplicate()
	tipped["tipped_this"] = true
	_check(RunBeats.receipt(tipped, true, 5).size() == 2, "tipped hat adds a receipt line")
	_check(RunBeats.make_seed(_profile(), 2) != RunBeats.make_seed(_profile(), 3), "make_seed differs per run")


func _endings_data() -> void:
	var data: Dictionary = EndingSequence.load_data()
	_check(not data.is_empty(), "endings.json loads")
	var problems: PackedStringArray = EndingSequence.validate(data)
	_check(problems.is_empty(), "endings.json valid: %s" % "; ".join(problems))
	_check(EndingSequence.ending_ids().size() == 4, "four endings in the data")
	for id: String in CampaignState.ENDINGS:
		_check(EndingSequence.ending_ids().has(id), "ending %s present" % id)
	var p: Dictionary = _credits_profile(5)
	var names: Array = ["Mabel", "Dexter", "Priya", "Bartholomew"]
	for id: String in CampaignState.ENDINGS:
		var cards: Array[Dictionary] = EndingSequence.cards(id, p, names)
		_check(cards.size() >= 8, "%s has cards (%d)" % [id, cards.size()])
		var kinds: Array = cards.map(func(c: Dictionary) -> String: return c["kind"])
		_check(kinds.count("photo") == 5, "%s: one photo card per run" % id)
		_check(kinds.has("dev") and kinds[kinds.size() - 1] == "end", "%s: dev card then end card" % id)
		for c: Dictionary in cards:
			var t: String = String(c.get("text", "")) + String(c.get("title", "")) + String(c.get("caption", ""))
			_check(not "{" in t, "%s: no unresolved placeholders in '%s'" % [id, t])
			_check(EndingSequence.hold_for(c) >= EndingSequence.MIN_HOLD - 0.001 and EndingSequence.hold_for(c) <= EndingSequence.MAX_HOLD + 3.0, "%s: sane hold time" % id)
		var dev: Dictionary = cards[cards.size() - 2]
		_check(dev["crew"] == names and (dev["developers"] as Array).size() >= 1, "%s: crew names sit under the developer names" % id)
		_check(JSON.stringify(cards).length() > 100, "%s: cards are JSON-safe" % id)
	var shush: Array[Dictionary] = EndingSequence.cards("big_shush", p, names)
	_check(shush.all(func(c: Dictionary) -> bool: return c["kind"] == "title" or c["kind"] == "end" or c["silent"] or c["kind"] == "text") and EndingSequence.credits_music("big_shush") == "silence", "big shush runs silent")
	var photos: Array[Dictionary] = EndingSequence.cards("thank_you", p, names).filter(func(c: Dictionary) -> bool: return c["kind"] == "photo")
	_check(photos[0]["title"] == "HEIST 1: THE COLLECTOR" and photos[4]["title"] == "HEIST 5: LEVIATHAN", "photo cards run by run in order")
	_check(String(photos[0]["text"]) == "Mabel, Dexter, Priya & Bartholomew", "photo card lists the crew's names")
	_check(not (photos[0]["photo"] as Dictionary).is_empty() and photos[0]["photo"]["file"] == "user://x_0.png", "photo card carries the photo info")
	_check(String(photos[0]["sub"]) != "", "photo card has a date")
	var cake: Array[Dictionary] = EndingSequence.cards("cake", p, names)
	var latest: Array[Dictionary] = cake.filter(func(c: Dictionary) -> bool: return c["kind"] != "photo" and not (c.get("photo", {}) as Dictionary).is_empty())
	_check(latest.size() == 1 and latest[0]["photo"]["run_id"] == "run4", "the 'latest' slot is the newest photo")
	# thinning: 30 heists -> at most max_photos, first and last kept
	var big: Dictionary = _credits_profile(30)
	var long_roll: Array[Dictionary] = EndingSequence.credits_cards(big, names)
	var pc: Array = long_roll.filter(func(c: Dictionary) -> bool: return c["kind"] == "photo")
	_check(pc.size() == 16 and pc[0]["photo"]["run_id"] == "run0" and pc[15]["photo"]["run_id"] == "run29", "credits are thinned to 16, keeping first and last")
	# no photos: a joke card and the dev card, never an empty roll
	var empty: Array[Dictionary] = EndingSequence.cards("cake", _profile(), [])
	_check(empty[empty.size() - 2]["kind"] == "dev" and empty[empty.size() - 3]["kind"] == "text", "empty scrapbook: joke card then dev card")
	_check(EndingSequence.cards("not_an_ending", p).is_empty(), "unknown ending gives no cards")
	_check(EndingSequence.resolve_photo("run:2", p)["run_id"] == "run1" and EndingSequence.resolve_photo("run:99", p).is_empty(), "photo slot run:N")
	_check(EndingSequence.crew_names({"crew": {"A": {"runs": 2}, "B": {"runs": 9}}}) == ["B", "A"], "crew names by heists played")
	_check(EndingSequence.date_text(1_765_000_000) == "6 Dec 2025", "date_text (%s)" % EndingSequence.date_text(1_765_000_000))


func _credits_profile(n: int) -> Dictionary:
	var p: Dictionary = _profile()
	p["crew_name"] = "The Marigold Mob"
	var names: Array = ["Mabel", "Dexter", "Priya", "Bartholomew"]
	for who: String in names:
		p["crew"][who] = {"runs": n}
	p["runs_played"] = n
	for i: int in n:
		var rid: String = "run%d" % i
		var v: String = CampaignState.VILLAINS[i % 5]
		p["history"].append({"run_id": rid, "unix": 1_765_000_000 + i * 86400, "villain": v, "won": true})
		p["pages"].append({"run_id": rid, "headline": "HEADLINE %d" % i, "crew": names})
		p["photos"].append({"file": "user://x_%d.png" % i, "thumb": "", "unix": 1_765_000_000 + i * 86400, "level": "level_01", "crew": names, "run_id": rid})
	return p


func _ending_cards_smoke() -> void:
	var cards: Array[Dictionary] = EndingSequence.cards("thank_you", _credits_profile(3), ["Mabel", "Dexter", "Priya", "Bartholomew"])
	var ec: EndingCards = EndingCards.new()
	root.add_child(ec)
	var state: Dictionary = {"finished": 0, "shown": 0, "cues": 0}
	ec.finished.connect(func() -> void: state["finished"] += 1)
	ec.card_shown.connect(func(_i: int, _c: Dictionary) -> void: state["shown"] += 1)
	ec.music_cue.connect(func(_id: String) -> void: state["cues"] += 1)
	ec.auto_advance = false
	ec.play(cards)
	_check(ec.is_running() and ec.current_index() == 0 and ec.card_count() == cards.size(), "EndingCards starts on card 0")
	for i: int in cards.size() - 1:
		ec.next()
	_check(ec.current_index() == cards.size() - 1 and ec.is_running(), "EndingCards reaches the last card")
	ec.next()
	_check(not ec.is_running() and state["finished"] == 1 and state["shown"] == cards.size(), "EndingCards finishes once after the last card")
	_check(state["cues"] >= 3, "EndingCards emits music cues (%d)" % state["cues"])
	ec.play(cards)
	ec.skip_all()
	_check(state["finished"] == 2 and not ec.is_running(), "skip_all finishes")
	ec.play([])
	_check(state["finished"] == 3, "empty card list finishes at once")
	ec.free()
