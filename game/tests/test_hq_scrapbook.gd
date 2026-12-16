extends SceneTree
## HQ ledger and display state: page-turn index clamp, riffle timing, 0.4 s turn, stamps by outcome, the drying line, HqState,
## delighter helpers (mug tally marks, anniversary, radio sting).

var _failures: int = 0


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failures += 1
		print("  FAIL: ", what)


func _page(outcome: String, n: int) -> Dictionary:
	return {"masthead": "THE DAILY CAPER", "headline": "Issue %d" % n, "subhead": "sub", "byline": "by A", "blurb": "blurb", "outcome": outcome,
		"stamp": "", "date": "2027-01-%02d" % n, "level": "level_01", "prize": "x", "villain": "v", "crew": ["Ann", "Bob"], "unix": 1700000000 + n, "run_id": "r%d" % n}


func _initialize() -> void:
	# index clamp
	_check(Scrapbook.clamp_index(-3, 5) == 0 and Scrapbook.clamp_index(9, 5) == 4 and Scrapbook.clamp_index(2, 5) == 2, "clamp_index 0..count-1")
	_check(Scrapbook.clamp_index(3, 0) == 0, "empty book clamps to 0")
	_check(Scrapbook.step_index(0, -1, 5) == 0, "cannot go before the first page")
	_check(Scrapbook.step_index(4, 1, 5) == 4, "cannot go past the last page")
	_check(Scrapbook.step_index(2, 1, 5) == 3 and Scrapbook.step_index(2, -1, 5) == 1, "A/D step by one page")
	_check(is_equal_approx(Scrapbook.TURN_SECONDS, 0.4), "a page turn takes 0.4 s")
	# riffle: nothing before the delay, then one flip per interval
	var r: Array = Scrapbook.riffle_steps(0.0, 0.1, 0.0)
	_check(int(r[0]) == 0, "no riffle in the first 0.1 s")
	r = Scrapbook.riffle_steps(Scrapbook.RIFFLE_DELAY - 0.01, 0.13, 0.0)
	_check(int(r[0]) == 1, "first riffle flip right after the hold delay (got %d)" % int(r[0]))
	r = Scrapbook.riffle_steps(1.0, 0.25, 0.0)
	_check(int(r[0]) == 2, "0.25 s of hold = 2 flips at 0.12 s (got %d)" % int(r[0]))

	# the book on its lectern
	var sb: Scrapbook = Scrapbook.new()
	root.add_child(sb)
	await process_frame
	var pages: Array = []
	for i: int in 6:
		pages.append(_page("WIN" if i % 2 == 0 else "BUSTED", i + 1))
	sb.set_pages(pages)
	_check(sb.index == 5, "opens on the newest page (index %d)" % sb.index)
	_check(not sb.turn(1), "no turn forward past the newest page")
	_check(sb.index == 5, "index unchanged at the end")
	_check(sb.turn(-1) and sb.turning and sb.index == 4, "turn back one page")
	_check(not sb.turn(-1), "cannot start a second turn mid-turn")
	await create_timer(Scrapbook.TURN_SECONDS + 0.2).timeout
	_check(not sb.turning, "turn done after 0.4 s")
	for i: int in 6:
		sb.turn(-1)
		await create_timer(Scrapbook.TURN_SECONDS + 0.1).timeout
	_check(sb.index == 0, "turning back stops at page 0 (got %d)" % sb.index)
	_check(sb.get_node("Ledger") != null and sb.get_node("Ledger/Leaf") != null and sb.get_node("BankersLamp") != null, "ledger, leaf and banker's lamp exist")
	sb.set_pages([])
	_check(sb.index == 0 and not sb.turn(1) and not sb.turn(-1), "empty book: nothing to turn")
	sb.queue_free()

	# page art: stamps by outcome
	var win: Control = PageArt.front(_page("WIN", 1))
	var lost: Control = PageArt.front(_page("BUSTED", 2))
	_check(_has_text(win, "GOT AWAY\nWITH IT") and not _has_text(win, "NICKED"), "WIN page carries the red GOT AWAY WITH IT stamp")
	_check(_has_text(lost, "NICKED") and _has_ring(lost), "BUSTED page carries the blue NICKED stamp and a coffee ring")
	var slip: Control = PageArt.slip(_page("WIN", 3), 2, 6)
	_check(_has_text(slip, "ISSUE   03 / 06\nDATE    2027-01-03\nRESULT  WIN\nJOB     LEVEL 01\nMARK    V\nSWAG    X\nCREW    Ann, Bob"), "slip lists date and crew")
	slip.free()
	win.free()
	lost.free()

	# drying line
	var dl: DryingLine = DryingLine.new()
	root.add_child(dl)
	await process_frame
	dl.set_page(_page("WIN", 9))
	_check(dl.get_node("NewestPage") != null and dl.get_node("Pegs") != null, "drying line has the newest page and pegs")
	dl.queue_free()

	# HqState
	var prof: Dictionary = MetaProfile.fresh(1700000000)
	var st: Dictionary = HqState.from_profile(prof, 1700000000)
	_check(st["fame"] == 0 and (st["branches"] as Dictionary).size() == 6 and not st["branches"]["heromobile"], "fresh state: no branches owned")
	prof["fame"] = 1000
	var res: Dictionary = Meta.apply_run(prof, {"won": true, "villain": "collector", "level": "level_01", "players": [{"name": "Ann", "extracted": true}, {"name": "Bob", "extracted": true}], "run_id": "s1", "ended_unix": 1700000500}, 1700000500)
	_check(bool(res["counted"]), "apply_run counted")
	prof["fame"] = 1000
	_check(bool(HqTree.buy(prof, "hm_sticky_tires")["ok"]), "bought a tree node")
	st = HqState.from_profile(prof, 1700000600)
	_check(bool(st["branches"]["heromobile"]) and not bool(st["branches"]["roster"]), "owned branch lights its tube")
	_check(int((st["newest_page"] as Dictionary).size()) > 0 and st["page_count"] == 1, "newest page in the state")
	_check((st["crew"] as Dictionary).has("Ann") and int(st["crew"]["Ann"]) == 1, "crew mug tally data")
	# anniversary: same month and day, later year
	var first: int = 1700000500 # 2023-11-14
	_check(HqState.is_anniversary(first, first + 365 * 86400 + 3600) or HqState.is_anniversary(first, first + 366 * 86400 + 3600), "anniversary one year later")
	_check(not HqState.is_anniversary(first, first + 3600), "not on the day itself")
	_check(not HqState.is_anniversary(first, first + 100 * 86400), "not on a random day")
	_check(not HqState.is_anniversary(0, first), "no first heist, no anniversary")

	# delighters
	_check(Delighters.tally_text(0) == "" and Delighters.tally_text(3) == "|||" and Delighters.tally_text(5) == "||||/" and Delighters.tally_text(7) == "||||/ ||", "tally marks: %s" % Delighters.tally_text(7))
	var plan: Array = Delighters.mug_plan({"A": 3, "B": 9, "C": 1, "D": 5, "E": 2})
	_check(plan.size() == 4 and plan[0]["name"] == "B", "one mug per player, max 4, busiest first")
	var dl2: Delighters = Delighters.new()
	root.add_child(dl2)
	var got: Array = []
	dl2.radio_sting_played.connect(func(k: String) -> void: got.append(k))
	_check(dl2.radio_sting("WIN") == "cheer" and dl2.radio_sting("BUSTED") == "sad_trombone" and dl2.radio_sting("ABANDONED") == "", "radio: cheer after WIN, sad trombone after BUSTED")
	_check(got == ["cheer", "sad_trombone"], "radio sting signals")
	_check(Delighters.PRESS_SECONDS == 10.0, "the press runs 10 s")
	dl2.press_run()
	_check(dl2.press_running, "press_run starts the press")
	dl2._process(10.5)
	_check(not dl2.press_running, "press stops after 10 s")
	dl2.set_pigeon_hat("hat_laundry_basket")
	_check(dl2.pigeon != null and dl2.pigeon.get_node_or_null("Hat") != null, "pigeon wears the hat")
	dl2.set_anniversary(true)
	_check(dl2.bunting != null and dl2.bunting.visible and dl2.cake.visible, "bunting and cake on the anniversary")
	dl2.set_anniversary(false)
	_check(not dl2.bunting.visible and not dl2.cake.visible, "hidden again after")
	dl2.queue_free()

	print("PASS test_hq_scrapbook" if _failures == 0 else "FAIL test_hq_scrapbook (%d)" % _failures)
	quit(1 if _failures > 0 else 0)


func _has_text(n: Node, text: String) -> bool:
	if n is Label and (n as Label).text == text:
		return true
	for c: Node in n.get_children():
		if _has_text(c, text):
			return true
	return false


func _has_ring(n: Node) -> bool:
	if n is PageArt.CoffeeRing:
		return true
	for c: Node in n.get_children():
		if _has_ring(c):
			return true
	return false
