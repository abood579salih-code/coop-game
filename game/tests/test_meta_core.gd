extends SceneTree
## Meta profile: save/load round trip, unlock rules, run submission (win and busted), trophies, records. No autoloads.

var failures: int = 0


func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		print("  FAIL: ", what)


func _report(id: String, won: bool, extra: Dictionary = {}) -> Dictionary:
	var r: Dictionary = {
		"run_id": id, "ended_unix": 1800000000, "level": "level_01", "villain": "collector", "won": won, "rank": "B", "score": 7000,
		"cash": 4200, "prize": "The Collector's Display Jar", "loot": ["gold_rubber_duck"],
		"stats": {"duration_s": 247, "alarms": 0, "collapse_left_s": 12},
		"players": [
			{"name": "Ann", "extracted": true, "stats": {"busted": 0, "high_fives": 3, "revives": 1}},
			{"name": "Bob", "extracted": won, "stats": {"busted": 4, "high_fives": 5, "noise": 9}},
		],
	}
	r.merge(extra, true)
	return r


func _initialize() -> void:
	var path: String = "user://test_meta/profile.json"
	DirAccess.make_dir_recursive_absolute("user://test_meta")
	for f: String in [path, path + ".bak", path + ".tmp"]:
		DirAccess.remove_absolute(f)

	# --- save / load round trip ---
	Meta.save_path = path
	Meta.set_profile(MetaProfile.fresh(1700000000))
	var p: Dictionary = Meta.profile()
	p["fame"] = 123
	p["fame_total"] = 456
	p["flags"]["rescued_telepath"] = true
	p["pages"].append({"headline": "HELLO", "n": 1})
	p["cosmetics"]["owned"].append("hat_traffic_cone")
	check(Meta.save_profile() == OK, "save_profile returns OK")
	check(FileAccess.file_exists(path), "profile file written")
	var back: Dictionary = Meta.load_profile()
	check(int(back["fame"]) == 123 and int(back["fame_total"]) == 456, "fame survives round trip")
	check(bool(back["flags"].get("rescued_telepath", false)), "flags survive round trip")
	check(back["pages"].size() == 1 and back["pages"][0]["headline"] == "HELLO", "scrapbook page survives round trip")
	check((back["cosmetics"]["owned"] as Array).has("hat_traffic_cone"), "owned cosmetics survive round trip")
	Meta.save_profile()
	check(FileAccess.file_exists(path + ".bak"), "second save keeps a .bak")
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	f.store_string("{not json")
	f.close()
	var recovered: Dictionary = Meta.load_profile()
	check(int(recovered["fame"]) == 123, "corrupt save falls back to .bak")
	var junk: Dictionary = MetaProfile.sanitize({"fame": "lots", "pages": 5, "cosmetics": 7, "extra_key": 1}, 5)
	check(int(junk["fame"]) == 0 and junk["pages"] is Array and junk["cosmetics"]["owned"] is Array and junk["extra_key"] == 1, "sanitize repairs junk and keeps unknown keys")
	check(MetaProfile.sanitize(null, 5)["version"] == MetaProfile.VERSION, "sanitize(null) gives a fresh profile")

	# --- unlock rules ---
	var q: Dictionary = MetaProfile.fresh(1700000000)
	check(MetaRules.passes({"type": "starter"}, q), "starter always passes")
	check(not MetaRules.passes({"type": "runs", "value": 1}, q), "runs rule fails at 0 runs")
	q["runs_played"] = 3
	check(MetaRules.passes({"type": "runs", "value": 3}, q), "runs rule passes at 3")
	q["stats"]["busted"] = 25.0
	check(MetaRules.passes({"type": "stat", "key": "busted", "value": 25}, q), "stat rule passes")
	check(not MetaRules.passes({"type": "nonsense"}, q), "unknown rule type fails closed")
	check(MetaRules.years_since(1700000000, 1700000000 + 400 * 86400) == 1, "years_since counts a year after 400 days")
	check(MetaRules.passes({"type": "anniversary", "years": 1}, q, 1700000000 + 400 * 86400), "anniversary rule passes after a year")
	check(MetaRules.hint({"type": "fame_total", "value": 500}) == "Earn 500 Fame in total", "hint text")
	check(MetaRules.hint({"type": "runs", "value": 50, "secret": true}) == "???", "secret hint hidden")
	check(Cosmetics.is_unlocked(q, "hat_laundry_basket"), "starter hat unlocked on day one")
	var locked: Array = Cosmetics.by_slot("hat").filter(func(it: Dictionary) -> bool: return not Cosmetics.is_unlocked(q, it["id"]))
	check(locked.size() > 0, "some hats start locked")

	# --- run submission: win ---
	Meta.set_profile(MetaProfile.fresh(1700000000))
	var win: Dictionary = Meta.submit_run(_report("run-win-1", true))
	var wp: Dictionary = Meta.profile()
	check(bool(win["counted"]), "win counted")
	check(int(win["fame_earned"]) == int(round((320 + 70) * 1.0)), "win Fame = rank B 320 + score/100 (got %s)" % win["fame_earned"])
	check(int(wp["runs_played"]) == 1 and int(wp["runs_won"]) == 1 and int(wp["wipes"]) == 0, "win bumps runs_played and runs_won only")
	check(int(wp["fame"]) == int(win["fame_earned"]) and int(wp["fame_total"]) == int(win["fame_earned"]), "win adds Fame")
	check(int(wp["villains_beaten"].get("collector", 0)) == 1, "villain beaten recorded")
	check(wp["crew"].has("Ann") and wp["crew"].has("Bob"), "crew members recorded")
	check(wp["pages"].size() == 1 and win["page"]["outcome"] == "WIN", "win appends a WIN page")
	check((win["new_trophies"] as Array).has("prize_collector") and (win["new_trophies"] as Array).has("gold_rubber_duck"), "win awards prize and loot trophies")
	check((win["new_trophies"] as Array).has("special_first_heist") and (win["new_trophies"] as Array).has("special_silent_night"), "win awards first-heist and silent-night specials")
	check(not (win["new_trophies"] as Array).has("special_participation"), "win does not award the Participation Trophy")
	check((win["records"] as Array).has("fastest_win"), "win sets the fastest_win record")
	check(float(wp["records"]["fastest_win"]["value"]) == 247.0, "record value is the duration")
	check(wp["records"]["busted_run"]["holder"] == "Bob", "busted record holder is Bob")
	check(not (win["unlocks"] as Array).is_empty(), "first win unlocks at least one cosmetic")
	check(FileAccess.file_exists(path), "submit_run saved the profile")
	var again: Dictionary = Meta.submit_run(_report("run-win-1", true))
	check(not bool(again["counted"]) and int(Meta.profile()["runs_played"]) == 1, "same run_id is not counted twice")
	check(Meta.load_profile()["pages"].size() == 1, "page persisted on disk after submit_run")

	# --- run submission: busted ---
	var lose: Dictionary = Meta.submit_run(_report("run-lose-1", false, {"loot": ["gold_rubber_duck"], "prize": "", "rank": "D", "score": 100, "stats": {"duration_s": 90, "alarms": 3}}))
	var lp: Dictionary = Meta.profile()
	check(bool(lose["counted"]) and lose["outcome"] == "BUSTED", "busted run counted with outcome BUSTED")
	check(int(lp["wipes"]) == 1 and int(lp["runs_won"]) == 1 and int(lp["runs_played"]) == 2, "busted run counts a wipe, not a win")
	check(int(lose["fame_earned"]) == Meta.WIPE_FAME_MIN, "wipe pays the minimum 30 Fame (got %s)" % lose["fame_earned"])
	check((lose["new_trophies"] as Array).has("special_participation"), "wipe awards the Participation Trophy")
	check(not (lose["new_trophies"] as Array).has("prize_collector"), "busted run earns no villain prize")
	check(int(lp["trophies"]["gold_rubber_duck"]["count"]) == 2, "repeat loot trophy bumps its count")
	check(lp["pages"].size() == 2 and lp["pages"][1]["outcome"] == "BUSTED", "busted run appends a BUSTED page")
	var big: Dictionary = {"won": true, "rank": "S", "score": 20000, "heat": 5}
	check(Meta.fame_for(big) == int(round((800 + 200) * 1.4)), "fame_for applies heat bonus (got %s)" % Meta.fame_for(big))
	check(Meta.fame_for({"won": true, "fame": 77}) == 77, "report's own fame wins")
	var ab: Dictionary = Meta.apply_run(MetaProfile.fresh(1), {"run_id": "ab1", "abandoned": true, "won": false})
	check(ab["outcome"] == "ABANDONED", "abandoned outcome")

	# --- trophies catalog ---
	var room: Array = Trophies.room(lp)
	check(room.size() == Trophies.catalog().size(), "trophy room has one slot per catalog item")
	check(room[0]["slot"] == "slot_00" and room[0]["kind"] == "prize", "room slot_00 is a prize")
	var earned_rows: int = room.filter(func(r: Dictionary) -> bool: return r["earned"]).size()
	check(earned_rows == Trophies.earned_count(lp), "room earned rows match profile (%d)" % earned_rows)
	check(Trophies.rarity("gold_rubber_duck") == "common" and Trophies.rarity("prize_collector") == "legendary", "rarity from catalog")
	var secret_row: Dictionary = room.filter(func(r: Dictionary) -> bool: return r["id"] == "special_lost_sock")[0]
	check(secret_row["name"] == "???", "locked secret trophy hides its name")
	check(Trophies.slot_of("prize_collector") == "slot_00", "slot_of")

	# --- cosmetics equip ---
	var cp: Dictionary = MetaProfile.fresh(1700000000)
	check(Cosmetics.equip(cp, "hat_laundry_basket") and Cosmetics.equipped(cp)["hat"] == "hat_laundry_basket", "equip starter hat")
	check(not Cosmetics.equip(cp, locked[0]["id"]), "cannot equip a locked hat")
	Cosmetics.unequip(cp, "hat")
	check(Cosmetics.equipped(cp)["hat"] == "", "unequip hat")
	var emotes: Array = Cosmetics.by_slot("emote").filter(func(it: Dictionary) -> bool: return Cosmetics.is_unlocked(cp, it["id"]))
	var placed: int = 0
	for e: Dictionary in emotes:
		if Cosmetics.equip(cp, e["id"]):
			placed += 1
	check(placed == MetaProfile.EMOTE_SLOTS and (Cosmetics.equipped(cp)["emotes"] as Array).size() == MetaProfile.EMOTE_SLOTS, "emote wheel holds exactly %d" % MetaProfile.EMOTE_SLOTS)

	# --- catalog sanity ---
	check(Cosmetics.catalog().size() == 36 and Trophies.catalog().size() == 34, "catalogs loaded (36 cosmetics, 34 trophies)")
	for it: Dictionary in Cosmetics.catalog():
		check(Cosmetics.SLOTS.has(it["kind"]) and it.has("unlock"), "cosmetic %s has slot and unlock" % it["id"])

	for fn: String in [path, path + ".bak", path + ".tmp"]:
		DirAccess.remove_absolute(fn)
	print("PASS test_meta_core" if failures == 0 else "FAIL test_meta_core (%d)" % failures)
	quit(1 if failures > 0 else 0)
