extends SceneTree
## HQ Fusion Book board: one row per recipe in game/fusions/defs, discovered rows carry name / powers / "Discovered by" /
## date / count, undiscovered rows are "???" with nothing leaked, found ones sort first, the board is built in the Morgue by
## HqBuilder, and set_profile redraws it. Runs under -s (no autoloads; Meta is used for its save path only).

const SCENE: String = "res://hq/hq_greybox.tscn"

var _failures: int = 0


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failures += 1
		print("  FAIL: ", what)


func _initialize() -> void:
	await process_frame
	var defs: Array = FusionBookBoard.recipe_defs()
	_check(defs.size() >= 3, "recipes exist (%d)" % defs.size())
	var empty: Array[Dictionary] = FusionBookBoard.entries({}, defs)
	_check(empty.size() == defs.size(), "one row per recipe")
	for r: Dictionary in empty:
		_check(not bool(r["found"]) and r["name"] == "???" and r["powers"] == "" and r["caption"] == "", "undiscovered %s leaks nothing" % r["id"])
	var p: Dictionary = {}
	_check(FusionBook.discover(p, "elevator", ["Red", "Gold"], 1789000000), "first discovery")
	FusionBook.discover(p, "elevator", ["Red", "Gold"], 1789100000)
	FusionBook.discover(p, "pocket_rocket", ["Ann", "Bob"], 1700000000)
	var rows: Array[Dictionary] = FusionBookBoard.entries(p, defs)
	_check(bool(rows[0]["found"]) and bool(rows[1]["found"]) and not bool(rows[2]["found"]), "found recipes sort first")
	var by_id: Dictionary = {}
	for r: Dictionary in rows:
		by_id[r["id"]] = r
	var el: Dictionary = by_id["elevator"]
	_check(el["name"] == "Elevator" and el["powers"] == "Grow + Phase", "name and powers: %s / %s" % [el["name"], el["powers"]])
	_check(el["caption"] == "Discovered by Red & Gold" and el["count"] == 2, "who discovered it, used twice: %s x%d" % [el["caption"], el["count"]])
	_check(el["date"] == "10 Sep 2026", "first-seen date (UTC): %s" % el["date"])
	_check(not bool(by_id["big_door"]["found"]) and by_id["big_door"]["name"] == "???", "Big Door still a silhouette")
	_check(FusionBookBoard.date_text(0) == "a long time ago" and FusionBookBoard.date_text(1700000000) == "14 Nov 2023", "date text")
	var before: String = JSON.stringify(p)
	FusionBookBoard.entries(p, defs)
	_check(JSON.stringify(p) == before, "entries() never writes to the profile")
	# junk in the save is tolerated (MetaProfile.sanitize repairs it, the board must not crash either way)
	_check(FusionBookBoard.entries({"fusion_book": "junk"}, defs).size() == defs.size(), "junk book -> all silhouettes")

	var hq: Node3D = (load(SCENE) as PackedScene).instantiate() as Node3D
	root.add_child(hq)
	Meta.save_path = "user://test_hq_fusion_book_profile.json"
	Meta.set_profile(MetaProfile.fresh(1700000000))
	var refs: Dictionary = HqBuilder.build(hq)
	await process_frame
	var board: FusionBookBoard = refs.get("fusion_board") as FusionBookBoard
	_check(board != null, "HqBuilder builds the board")
	if board != null:
		_check(board.found == 0 and board.entries_shown.size() == defs.size(), "fresh profile: nothing found")
		var z: Vector3 = board.global_position
		_check(z.x < -12.0 and z.x > -13.5 and absf(z.z) < 1.0 and z.y > 1.5, "board hangs on the Morgue west wall: %s" % z)
		board.set_profile(p)
		_check(board.found == 2, "set_profile redraws with 2 found")
		var page: Node = board.get_node("FusionBookView").get_child(board.get_node("FusionBookView").get_child_count() - 1)
		var texts: PackedStringArray = []
		for c: Node in page.get_children():
			if c is Label:
				texts.append((c as Label).text)
		_check("ELEVATOR" in texts and "Discovered by Red & Gold" in texts and "???" in texts, "page shows found names, captions and ??? cards")
		_check("2 of 3 fusions found. Two heroes, one high five." in texts, "headline counts found / total")
	print("PASS test_hq_fusion_book" if _failures == 0 else "FAIL test_hq_fusion_book (%d)" % _failures)
	quit(1 if _failures > 0 else 0)
