extends SceneTree
## Newspaper front page determinism and wording, plus the 50-page scrapbook cap and its save/load round trip.

var failures: int = 0


func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		print("  FAIL: ", what)


func _report(id: String, won: bool = true) -> Dictionary:
	return {
		"run_id": id, "ended_unix": 1800000000, "level": "level_02", "villain": "gardener", "won": won, "rank": "A", "score": 9000,
		"prize": "Smug Potted Flytrap", "stats": {"duration_s": 305, "alarms": 2},
		"awards": [{"title": "Sneakiest Sneaker", "who": "Ann"}],
		"players": [{"name": "Ann", "stats": {"busted": 0}}, {"name": "Bob", "stats": {"busted": 2}}],
	}


func _initialize() -> void:
	var r: Dictionary = _report("same-run")
	var a: Dictionary = Newspaper.make_front_page(r)
	var b: Dictionary = Newspaper.make_front_page(r.duplicate(true))
	check(a == b, "same report gives an identical page")
	for k: String in ["masthead", "headline", "subhead", "byline", "blurb", "outcome", "stamp", "date"]:
		check(a.has(k) and a[k] is String and a[k] != "", "page has non-empty %s" % k)
	check(a["outcome"] == "WIN", "win outcome")
	check(a["date"] == "Friday 15 January 2027", "date from ended_unix (got %s)" % a["date"])
	check(a["headline"].contains("ANN") and a["headline"].contains("BOB") or a["headline"].contains("SMUG POTTED FLYTRAP") or a["headline"].contains("BORROWED TIME"), "headline uses run data (%s)" % a["headline"])
	check(a["blurb"].contains("5:05"), "blurb carries the run time (%s)" % a["blurb"])
	check(a["blurb"].contains("Bob") and a["blurb"].contains("twice") == false and a["blurb"].contains("2 times"), "blurb names who got caught (%s)" % a["blurb"])
	check(a["blurb"].contains("Sneakiest Sneaker") and a["blurb"].contains("Ann"), "blurb names the caper award")
	var heads: Dictionary = {}
	for i: int in 40:
		heads[Newspaper.make_front_page(_report("run-%d" % i))["headline"]] = true
	check(heads.size() >= 5, "headlines vary across seeds (%d distinct of 40)" % heads.size())
	var other: Dictionary = Newspaper.make_front_page(_report("other-run"))
	check(other["seed"] != a["seed"], "different runs get different seeds")
	var busted: Dictionary = Newspaper.make_front_page(_report("x1", false))
	check(busted["outcome"] == "BUSTED" and Newspaper.BUSTED_STAMPS.has(busted["stamp"]), "busted page stamp")
	var abandoned: Dictionary = Newspaper.make_front_page({"run_id": "q", "abandoned": true, "level": "level_00"})
	check(abandoned["outcome"] == "ABANDONED" and Newspaper.ABANDONED_STAMPS.has(abandoned["stamp"]), "abandoned page")
	var bare: Dictionary = Newspaper.make_front_page({})
	check(bare["headline"] != "" and bare["outcome"] == "BUSTED", "empty report still prints a page")
	check(Newspaper.crew_phrase(["A", "B", "C"]) == "A, B and C" and Newspaper.crew_phrase([]) == "The Crew", "crew_phrase")
	check(Newspaper.hash_str("capers") == Newspaper.hash_str("capers") and Newspaper.hash_str("a") != Newspaper.hash_str("b"), "hash_str stable")

	# --- scrapbook cap and round trip ---
	var path: String = "user://test_meta/news_profile.json"
	DirAccess.make_dir_recursive_absolute("user://test_meta")
	for f: String in [path, path + ".bak", path + ".tmp"]:
		DirAccess.remove_absolute(f)
	Meta.save_path = path
	Meta.set_profile(MetaProfile.fresh(1700000000))
	for i: int in 60:
		Meta.apply_run(Meta.profile(), _report("book-%d" % i, i % 3 != 0))
	var pages: Array = Meta.scrapbook()
	check(pages.size() == 50, "scrapbook capped at 50 pages (got %d)" % pages.size())
	check(pages[0]["run_id"] == "book-10" and pages[49]["run_id"] == "book-59", "oldest 10 pages dropped, newest kept")
	check(Meta.MAX_SCRAPBOOK == 50 and MetaProfile.MAX_PAGES == 50, "cap constants are 50")
	check(Meta.save_profile() == OK, "save with full scrapbook")
	var loaded: Dictionary = Meta.load_profile()
	check(loaded["pages"].size() == 50 and loaded["pages"][0] == pages[0] and loaded["pages"][49]["headline"] == pages[49]["headline"], "scrapbook survives save/load round trip")
	check(loaded["pages"][49]["seed"] == pages[49]["seed"], "page seed survives (int round trip)")
	var rebuilt: Dictionary = Newspaper.make_front_page(_report("book-59"))
	check(rebuilt["headline"] == loaded["pages"][49]["headline"], "a stored page can be rebuilt from its report")
	var oversized: Dictionary = MetaProfile.fresh(1)
	for i: int in 80:
		oversized["pages"].append({"run_id": str(i)})
	check(MetaProfile.sanitize(oversized, 1)["pages"].size() == 50, "sanitize trims an oversized scrapbook to 50")
	for fn: String in [path, path + ".bak", path + ".tmp"]:
		DirAccess.remove_absolute(fn)
	print("PASS test_meta_news" if failures == 0 else "FAIL test_meta_news (%d)" % failures)
	quit(1 if failures > 0 else 0)
