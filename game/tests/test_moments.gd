extends SceneTree
## Moment framing (game/moments): data validity, text filling, resolve rules, planted-payoff rule, priority / once
## handling in the Moments autoload, and the Fusion Book (discover once, caption, survives a JSON round trip).

var _failures: int = 0


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failures += 1
		print("  FAIL: ", what)


func _initialize() -> void:
	var data: Dictionary = MomentRules.load_data()
	var problems: PackedStringArray = MomentRules.validate(data)
	_check(problems.is_empty(), "moments.json valid: %s" % ", ".join(problems))
	_check(MomentRules.validate({"moments": {"x": {"title": "A", "color": "nothex"}}}).size() >= 6, "validate catches junk")
	for id: String in ["fusion", "fusion_fail", "wobble", "vault", "planted"]:
		_check(not MomentRules.resolve(data, id, {}).is_empty(), "moment %s resolves" % id)
	_check(MomentRules.resolve(data, "nope", {}).is_empty(), "unknown id -> {}")

	# --- text ---
	_check(MomentRules.fill("{a} + {b}", {"a": "Red", "b": "Gold"}) == "Red + Gold", "fill replaces vars")
	_check(MomentRules.fill("{a} + {zz}", {"a": "Red"}) == "Red + {zz}", "unknown var is left alone, no crash")
	var f: Dictionary = MomentRules.resolve(data, "fusion", {"a": "Red", "b": "Gold", "fusion": "ELEVATOR"})
	_check(f["sub"] == "Red + Gold = ELEVATOR" and f["title"] == "SLAP!", "fusion card text")
	var fn: Dictionary = MomentRules.resolve(data, "fusion", {"a": "Red", "b": "Gold", "fusion": "ELEVATOR"}, true)
	_check(String(fn["sub"]).begins_with("FIRST EVER!") and fn["sfx"] == "fusion_discovered", "new fusion: first-ever text and sting")
	var v1: Dictionary = MomentRules.resolve(data, "vault", {}, false, "level_01")
	_check(v1["title"] == "THE SNOW GLOBE!", "level 01 vault card names the snow globe")
	_check(MomentRules.resolve(data, "vault", {}, false, "level_02")["title"] == "GOT IT!", "other levels fall back")

	# --- rules ---
	var won: Dictionary = {"result": "won", "planted": "zipline", "exit": "zipline"}
	_check(MomentRules.planted_payoff(won), "planted exit used -> payoff")
	_check(not MomentRules.planted_payoff({"result": "won", "planted": "zipline", "exit": "getaway_car"}), "other exit -> none")
	_check(MomentRules.planted_payoff({"result": "won", "planted": "car", "exit": "getaway_car"}), "planted car, left by the getaway car -> payoff")
	_check(not MomentRules.planted_payoff({"result": "won", "planted": "none", "exit": "none"}), "nothing planted -> none")
	_check(not MomentRules.planted_payoff({"result": "collapsed", "planted": "zipline", "exit": "zipline"}), "a loss never pays off")
	_check(MomentRules.replaces(3, 1.0, 3) and not MomentRules.replaces(3, 1.0, 1) and MomentRules.replaces(3, 0.0, 1), "priority: equal/higher wins, expired never blocks")
	_check(MomentRules.is_pair_leader(1, 2) != MomentRules.is_pair_leader(2, 1), "exactly one of a pair leads")

	# --- Fusion Book ---
	var p: Dictionary = MetaProfile.fresh(1000)
	_check(FusionBook.found_count(p) == 0 and FusionBook.caption(p, "elevator") == "", "empty book")
	_check(FusionBook.discover(p, "elevator", ["Red", "Gold"], 1234), "first time is a discovery")
	_check(not FusionBook.discover(p, "elevator", ["Blue", "Green"], 1300), "second time is not")
	_check(int(FusionBook.book(p)["elevator"]["count"]) == 2 and FusionBook.caption(p, "elevator") == "Discovered by Red & Gold", "count and credit stay with the first crew")
	_check(not FusionBook.discover(p, "", ["x"], 1), "empty id ignored")
	var back: Dictionary = MetaProfile.sanitize(JSON.parse_string(JSON.stringify(p)), 2000)
	_check(FusionBook.found_count(back) == 1 and FusionBook.caption(back, "elevator") == "Discovered by Red & Gold", "survives save / load")
	_check(FusionBook.found_count(MetaProfile.sanitize({"fusion_book": "junk"}, 1)) == 0, "junk in the save is repaired")

	# --- the autoload ---
	var m: Node = root.get_node_or_null("Moments")
	_check(m != null, "Moments autoload exists")
	if m != null:
		m.data = MomentRules.load_data()
		var r: Dictionary = m.play(&"vault", {})
		_check(not r.is_empty() and m.shown_id == "vault", "vault card shows")
		_check(m.play(&"vault", {}).is_empty(), "once-per-run: second vault card refused")
		_check(m.play(&"wobble", {"legs": "Red"}).is_empty(), "lower priority does not interrupt a higher card")
		_check(not m.play(&"planted", {}).is_empty(), "equal priority replaces")
		m._fired.clear()
	print("%s test_moments" % ("PASS" if _failures == 0 else "FAIL"))
	quit(1 if _failures > 0 else 0)
