extends SceneTree
## Phone Booth: PerkDeck determinism / no dupes / rarity weights / empty pools, JuiceWallet rules, session close conditions and results format.
## The session is created offline (Net.is_online false), so it runs as a host-only session without any autoload.

var _failures: int = 0


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failures += 1
		print("  FAIL: ", what)


func _flat(table: Dictionary) -> Array:
	var all: Array = []
	for k: Variant in table:
		all.append_array(table[k] as Array)
	return all


func _unique(a: Array) -> bool:
	var seen: Dictionary = {}
	for x: Variant in a:
		if seen.has(x):
			return false
		seen[x] = true
	return true


func _initialize() -> void:
	_test_deck()
	_test_wallet()
	_test_session()
	_test_ui_smoke()
	_test_data_sync()
	print("PASS test_phone_booth" if _failures == 0 else "FAIL test_phone_booth (%d)" % _failures)
	quit(1 if _failures > 0 else 0)


func _test_deck() -> void:
	var deck: PerkDeck = PerkDeck.from_data()
	_check(deck.size() == 24, "24 perks loaded (%d)" % deck.size())
	var peers: Array = [1, 2, 3, 4]
	var t1: Dictionary = deck.offer_table(peers, 1234)
	var t2: Dictionary = deck.offer_table([4, 3, 2, 1], 1234)
	_check(t1 == t2, "same seed + peers = same table (peer order irrelevant)")
	_check(t1 != deck.offer_table(peers, 1235), "different seed differs")
	for p: Variant in peers:
		_check((t1[p] as Array).size() == 3, "3 cards for peer %s" % p)
	_check(_unique(_flat(t1)), "no duplicate card anywhere on the table")
	# Many seeds: still unique, never owned.
	var owned: Dictionary = {1: ["juice_box", "comfy_shoes", "cape_clip"], 2: ["snack_stash"]}
	for s: int in 200:
		var t: Dictionary = deck.offer_table(peers, s, owned)
		_check(_unique(_flat(t)), "table unique, seed %d" % s)
		for o: Variant in owned:
			for id: Variant in (t[o] as Array):
				_check(not (owned[o] as Array).has(id), "owned perk %s not re-offered (seed %d)" % [id, s])
		for p2: Variant in peers:
			for id2: Variant in (t[p2] as Array):
				_check(deck.has_perk(String(id2)), "offered id exists")
	# Rarity weighting: commons dominate, legendaries are rare but exist.
	var counts: Dictionary = {"common": 0, "rare": 0, "legendary": 0}
	for s2: int in 400:
		for id3: Variant in (deck.offer_table([1], s2)[1] as Array):
			counts[deck.rarity_of(String(id3))] += 1
	_check(counts["common"] > counts["rare"] and counts["rare"] > counts["legendary"], "weights ordered: %s" % counts)
	_check(counts["legendary"] > 0, "legendaries do appear: %s" % counts)
	# Empty / tiny pools.
	var empty: PerkDeck = PerkDeck.new([])
	var te: Dictionary = empty.offer_table([1, 2], 5)
	_check((te[1] as Array).is_empty() and (te[2] as Array).is_empty(), "empty pool gives empty hands")
	var tiny: PerkDeck = PerkDeck.new([{"id": "a", "rarity": "common"}, {"id": "b", "rarity": "legendary"}])
	var tt: Dictionary = tiny.offer_table([1, 2], 9)
	_check((tt[1] as Array).size() == 2 and _unique(tt[1] as Array), "tiny pool: hand of 2, no in-hand dupes")
	_check((tt[2] as Array).size() == 2, "tiny pool: table-wide uniqueness relaxed, hand still filled")
	var all_owned: Dictionary = {1: ["a", "b"]}
	_check((tiny.offer_table([1], 3, all_owned)[1] as Array).is_empty(), "everything owned: nothing offered")
	var dirty: PerkDeck = PerkDeck.new([{"id": "x"}, {"id": "x"}, {"nope": 1}, 7])
	_check(dirty.size() == 1, "junk and duplicate ids ignored")


func _test_wallet() -> void:
	var w: JuiceWallet = JuiceWallet.new(100)
	_check(w.spend(40) and w.balance == 60, "spend 40")
	_check(not w.spend(61) and w.balance == 60, "overdraft rejected, untouched")
	_check(not w.spend(-5) and w.balance == 60, "negative spend rejected")
	_check(not w.refund(41), "cannot refund more than spent")
	_check(w.refund(40) and w.balance == 100, "refund restores")
	_check(not w.refund(1), "nothing left to refund")
	_check(w.spend(100) and w.balance == 0, "spend to exactly zero")
	_check(not w.spend(1) and w.balance == 0, "never negative")
	_check(JuiceWallet.new(-10).balance == 0, "negative start clamps to 0")


func _session(juice: int = 200) -> PhoneBoothSession:
	var s: PhoneBoothSession = PhoneBoothSession.new()
	root.add_child(s)
	s.close_grace = 0.0
	var opts: Dictionary = {"juice": {1: juice, 2: juice, 3: 10}, "powers": {1: {"phase": 1, "shrink": 2}, 2: {"phase": 1}, 3: {}}}
	s.open([1, 2, 3], 42, opts)
	return s


func _test_session() -> void:
	var s: PhoneBoothSession = _session()
	var got: Array = []
	s.closed.connect(func(r: Array) -> void: got.append(r))
	_check(s.is_open and s.time_left == 20.0, "opens with a 20 s clock")
	_check((s.offers[1] as Array).size() == 3, "offers dealt")
	# validation
	_check(not s.pick(1, 3) and not s.pick(1, -1) and not s.pick(9, 0), "bad pick rejected")
	_check(s.pick(1, 2) and int(s.state_of(1)["pick"]) == 2, "pick card 3")
	_check(s.pick(1, 1) and int(s.state_of(1)["pick"]) == 1, "can change pick before lock")
	_check(not s.level_power(1, "grow"), "cannot level a power you do not hold")
	_check(s.level_power(1, "phase") and int(s.state_of(1)["juice"]) == 160, "phase L1 -> L2 costs 40")
	_check(s.level_power(1, "phase") and int(s.state_of(1)["juice"]) == 70, "phase L2 -> L3 costs 90")
	_check(not s.level_power(1, "phase"), "no level 4")
	_check(s.unlevel_power(1, "phase") and int(s.state_of(1)["juice"]) == 160, "undo L3 refunds 90")
	_check(not s.unlevel_power(2, "phase"), "cannot un-level what was not bought here")
	_check(not s.level_power(3, "shrink") and s.state_of(3)["juice"] == 10, "peer without the power / juice cannot level")
	_check(s.take_cursed(1, "phase") and int(s.state_of(1)["juice"]) == 160 - BoothData.CURSED_COST, "cursed costs Juice")
	_check(not s.take_cursed(1, "shrink"), "only one cursed variant per visit")
	_check(s.drop_cursed(1, "phase") and int(s.state_of(1)["juice"]) == 160, "dropping the curse refunds")
	_check(s.take_cursed(1, "phase"), "re-take curse")
	# close conditions: not everybody locked, clock runs
	s.tick(5.0)
	_check(is_equal_approx(s.time_left, 15.0) and got.is_empty(), "clock counts down, still open")
	_check(s.confirm(1) and not s.pick(1, 0) and not s.level_power(1, "shrink"), "locked-in peers cannot change anything")
	s.confirm(2)
	s.tick(0.1)
	_check(got.is_empty(), "not closed while peer 3 is out")
	s.confirm(3)
	s.tick(0.01)
	_check(got.size() == 1, "closes early once everyone locked in")
	var res: Array = got[0]
	_check(res.size() == 3, "one result per peer")
	var r1: Dictionary = res[0]
	_check(r1["peer_id"] == 1 and r1["perk_id"] == (s.offers[1] as Array)[1], "peer 1 got picked card (index 1)")
	_check(r1["power_levels"] == {"phase": 2, "shrink": 2} and r1["cursed"] == ["phase"], "levels + cursed reported")
	_check(r1["juice_left"] == 160 - BoothData.CURSED_COST, "juice_left reported")
	_check((res[1] as Dictionary)["perk_id"] == (s.offers[2] as Array)[0], "AFK-ish peer 2 (no pick) auto-gets card 1")
	for r: Variant in res:
		var d: Dictionary = r as Dictionary
		_check(d.keys().size() == 6 and d.has("swapped_with") and d.has("peer_id") and d.has("perk_id") and d.has("power_levels") and d.has("cursed") and d.has("juice_left"), "result keys")
	_check(not s.is_open and not s.pick(1, 0), "closed session rejects actions")
	s.tick(30.0)
	_check(got.size() == 1, "closes exactly once")
	s.queue_free()

	# timeout path
	var s2: PhoneBoothSession = _session()
	s2.auto_pick_on_timeout = false
	var got2: Array = []
	s2.closed.connect(func(r: Array) -> void: got2.append(r))
	s2.pick(2, 1)
	s2.tick(19.9)
	_check(got2.is_empty(), "still open at 19.9 s")
	s2.tick(0.2)
	_check(got2.size() == 1, "closes on timeout")
	var tr: Array = got2[0]
	_check((tr[0] as Dictionary)["perk_id"] == "" and (tr[1] as Dictionary)["perk_id"] == (s2.offers[2] as Array)[1], "timeout: no auto-pick leaves '' , picks kept")
	s2.queue_free()

	# swap powers: only a mutual offer trades; levels and curses go with the powers
	var sw: PhoneBoothSession = _session()
	var gotsw: Array = []
	sw.closed.connect(func(r: Array) -> void: gotsw.append(r))
	_check(not sw.offer_swap(1, 1) and not sw.offer_swap(1, 9) and sw.offer_swap(1, 2), "swap offers: not yourself, not a stranger")
	_check(sw.swap_pairs().is_empty(), "one-sided offer is no swap")
	sw.level_power(1, "phase")
	sw.offer_swap(2, 1)
	_check(sw.swap_pairs() == {1: 2}, "mutual offer makes a pair")
	sw.confirm(1)
	sw.confirm(2)
	sw.confirm(3)
	sw.tick(0.1)
	var swr: Array = gotsw[0] if not gotsw.is_empty() else []
	_check(swr.size() == 3 and (swr[0] as Dictionary)["swapped_with"] == 2 and (swr[1] as Dictionary)["swapped_with"] == 1 and (swr[2] as Dictionary)["swapped_with"] == 0, "results name the swap partner")
	_check(swr.size() == 3 and (swr[1] as Dictionary)["power_levels"] == {"phase": 2, "shrink": 2} and (swr[0] as Dictionary)["power_levels"] == {"phase": 1}, "levels travel with the powers")
	sw.queue_free()
	var sw2: PhoneBoothSession = _session()
	sw2.offer_swap(1, 2)
	sw2.offer_swap(2, 1)
	sw2.offer_swap(2, 0)
	_check(sw2.swap_pairs().is_empty(), "withdrawn offer cancels the swap")
	sw2.queue_free()

	# determinism through the session
	var a: PhoneBoothSession = _session()
	var b: PhoneBoothSession = _session()
	_check(a.offers == b.offers, "same seed, same offers in two sessions")
	a.queue_free()
	b.queue_free()

	# empty pool session: closes with perk_id "" and no crash
	var e: PhoneBoothSession = PhoneBoothSession.new()
	root.add_child(e)
	e.close_grace = 0.0
	e.open([1], 1, {"owned": {1: PerkDeck.from_data()._perks.keys()}})
	_check((e.offers[1] as Array).is_empty(), "owning every perk leaves nothing to offer")
	e.confirm(1)
	var got3: Array = []
	e.closed.connect(func(r: Array) -> void: got3.append(r))
	e.tick(0.1)
	_check(got3.size() == 1 and (got3[0][0] as Dictionary)["perk_id"] == "", "empty hand closes with perk_id ''")
	e.queue_free()


func _test_data_sync() -> void:
	# The shipped copies must match the design data when the repo docs are around.
	for name: String in ["modifiers.json", "powers_upgrades.json"]:
		var src: String = ProjectSettings.globalize_path("res://").path_join("../docs/progression/data/" + name)
		if not FileAccess.file_exists(src):
			continue
		var a: String = FileAccess.get_file_as_string(src)
		var b: String = FileAccess.get_file_as_string("res://phone_booth/data/" + name)
		_check(JSON.parse_string(a) == JSON.parse_string(b), "%s copy matches docs/progression/data" % name)


func _test_ui_smoke() -> void:
	# The UI view builds and renders its state headless (no audio/rendering needed).
	var ui_script: GDScript = load("res://phone_booth/phone_booth_ui.gd") as GDScript
	_check(ui_script != null, "PhoneBoothUI script compiles")
	if ui_script == null:
		return
	var s: PhoneBoothSession = _session()
	var ui: CanvasLayer = ui_script.new() as CanvasLayer
	root.add_child(ui)
	ui.call("bind", s)
	_check(bool(ui.get("_built")) and (ui.get("_root") as Control).visible, "UI visible after open")
	s.request_pick(1)
	s.request_confirm()
	_check(int(s.state_of(1)["pick"]) == 1 and bool(s.state_of(1)["locked"]), "request_* routes through the host path offline")
	s.queue_free()
	ui.queue_free()
