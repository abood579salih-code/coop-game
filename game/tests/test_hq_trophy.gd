extends SceneTree
## HQ Trophy Vault: placement by rarity matches the data (34 slots), empty slots read NOT YET NICKED, earned ones get brass
## plaques, legendaries stand on turntables (10 s per turn), and the crate reveal runs its timeline (slide 2 s, bell once,
## flashbulb and confetti only for a legendary).

var _failures: int = 0
var _bell: int = 0
var _flash: int = 0
var _finished: String = ""


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failures += 1
		print("  FAIL: ", what)


func _initialize() -> void:
	var prof: Dictionary = MetaProfile.fresh(1700000000)
	Meta.save_path = "user://test_hq_trophy_profile.json"
	var rows: Array = Trophies.room(prof)
	_check(rows.size() == 34, "34 trophy slots in the data (got %d)" % rows.size())

	# pure plan
	var plan: Array = TrophyRoom.plan(rows)
	_check(plan.size() == 34, "plan has 34 entries")
	var by_rarity: Dictionary = {}
	var by_tier: Dictionary = {}
	var seen: Dictionary = {}
	for i: int in plan.size():
		var r: String = plan[i]["rarity"]
		by_rarity[r] = int(by_rarity.get(r, 0)) + 1
		by_tier[plan[i]["tier"]] = int(by_tier.get(plan[i]["tier"], 0)) + 1
		var key: String = str(plan[i]["pos"])
		_check(not seen.has(key), "slot position unique: %s" % key)
		seen[key] = true
		_check(plan[i]["slot"] == rows[i]["slot"] and plan[i]["id"] == rows[i]["id"], "plan keeps the data order at %d" % i)
	var data_count: Dictionary = {}
	for r: Dictionary in rows:
		data_count[r["rarity"]] = int(data_count.get(r["rarity"], 0)) + 1
	for r: String in data_count:
		_check(int(by_rarity.get(r, 0)) == int(data_count[r]), "placed %s = data %s (got %s)" % [r, data_count[r], by_rarity.get(r, 0)])
	_check(int(by_tier.get("shelf", 0)) == int(data_count.get("common", 0)) + int(data_count.get("uncommon", 0)), "common+uncommon on shelves")
	_check(int(by_tier.get("plinth", 0)) == int(data_count.get("rare", 0)) + int(data_count.get("epic", 0)), "rare+epic on plinths")
	_check(int(by_tier.get("case", 0)) == int(data_count.get("legendary", 0)), "legendaries in cases")
	for p: Dictionary in plan:
		var pos: Vector3 = p["pos"]
		match String(p["tier"]):
			"shelf":
				_check(absf(absf(pos.z) - 3.55) < 0.01 and absf(roundf((pos.x + 4.2) / 0.6) * 0.6 - (pos.x + 4.2)) < 0.001, "shelf slot on a 0.6 m bay on a long wall: %s" % str(pos))
			"plinth":
				_check(absf(pos.y - 0.95) < 0.001 and absf(absf(pos.z) - 1.3) < 0.01, "plinth is waist high in one of two middle rows")
			"case":
				_check(pos.x > 4.0 and pos.y > 1.0, "case at the far end on the dais")

	# the node: slots, tags, plaques, turntables
	var tr: TrophyRoom = TrophyRoom.new()
	root.add_child(tr)
	var some: Array = []
	for r: Dictionary in rows:
		if r["rarity"] == "legendary" and some.is_empty():
			some.append(r["id"])
		if r["rarity"] == "common" and some.size() == 1:
			some.append(r["id"])
		if r["rarity"] == "rare" and some.size() == 2:
			some.append(r["id"])
	for id: String in some:
		prof["trophies"][id] = {"count": 1, "first_unix": 1700000000, "crew": ["Ann", "Bob"], "run_id": "t"}
	var rows2: Array = Trophies.room(prof)
	tr.populate(rows2, prof)
	await process_frame
	_check(tr.slot_count() == 34, "34 slots built (got %d)" % tr.slot_count())
	var cr: Dictionary = tr.count_by_rarity()
	for r: String in data_count:
		_check(int(cr.get(r, 0)) == int(data_count[r]), "node %s slots = data (%s vs %s)" % [r, cr.get(r, 0), data_count[r]])
	var empty: int = 0
	var filled: int = 0
	for k: String in tr.slots:
		var sl: Dictionary = tr.slots[k]
		var tag: Node3D = sl["tag"]
		var plaque: Node3D = sl["plaque"]
		if bool(sl["earned"]):
			filled += 1
			_check(plaque.visible and not tag.visible, "%s earned: plaque shown, tag hidden" % k)
			_check(sl["model"] != null, "%s has a trophy model" % k)
		else:
			empty += 1
			_check(tag.visible and not plaque.visible, "%s empty: tag shown" % k)
			var lb: Label3D = tag.get_child(1) as Label3D
			_check(lb != null and lb.text == "NOT YET NICKED", "%s tag reads NOT YET NICKED" % k)
			_check((sl["holder"] as Node3D).get_node_or_null("ChalkOutline") != null, "%s has a chalk outline" % k)
	_check(filled == 3 and empty == 31, "3 filled, 31 empty (got %d, %d)" % [filled, empty])
	var plaque_label: Label3D = null
	for k: String in tr.slots:
		if bool(tr.slots[k]["earned"]):
			plaque_label = (tr.slots[k]["plaque"] as Node3D).get_child(1) as Label3D
			break
	_check(plaque_label != null and plaque_label.text.contains("Ann, Bob") and plaque_label.text.contains("14.11.2023"), "plaque carries name, date and crew (got '%s')" % (plaque_label.text if plaque_label != null else ""))
	var cases: int = 0
	for k: String in tr.slots:
		if tr.slots[k]["tier"] == "case":
			cases += 1
			_check((tr.slots[k]["spot"] as SpotLight3D) != null, "case has a spotlight")
	_check(cases == 8, "8 cases")
	_check(is_equal_approx(TrophyRoom.TURN_SECONDS, 10.0), "turntable: 10 s per turn")
	var tt: Node3D = null
	for k: String in tr.slots:
		if tr.slots[k]["tier"] == "case":
			tt = tr.slots[k]["turntable"]
			break
	var y0: float = tt.rotation.y
	tr._process(2.5)
	_check(absf(fposmod(tt.rotation.y - y0, TAU) - TAU * 0.25) < 0.001, "a quarter turn in 2.5 s")

	# timelines
	var tl_c: Array = TrophyRoom.reveal_timeline("common")
	var tl_l: Array = TrophyRoom.reveal_timeline("legendary")
	var slide: Dictionary = {}
	for e: Dictionary in tl_c:
		if e["what"] == "slide":
			slide = e
	_check(not slide.is_empty() and is_equal_approx(float(slide["dur"]), 2.0), "prize slides over 2 s")
	var has_flash_c: bool = false
	var has_flash_l: bool = false
	for e: Dictionary in tl_c:
		has_flash_c = has_flash_c or e["what"] in ["flashbulb", "confetti"]
	for e: Dictionary in tl_l:
		has_flash_l = has_flash_l or e["what"] == "flashbulb"
	_check(not has_flash_c and has_flash_l, "flashbulb and confetti are legendary only")
	var order: Array = []
	for e: Dictionary in tl_c:
		order.append(e["what"])
	_check(order.find("dim") < order.find("light_snap") and order.find("light_snap") < order.find("bell") and order.find("bell") < order.find("slide"), "order: dim, light snap, bell, slide")
	_check(TrophyRoom.DIM_LEVEL == 0.3, "lights dim to 30%")

	# live reveal of a legendary that is still empty
	var target: String = ""
	for r: Dictionary in rows2:
		if r["rarity"] == "legendary" and not bool(r["earned"]):
			target = r["id"]
			break
	prof["trophies"][target] = {"count": 1, "first_unix": 1700001000, "crew": ["Ann"], "run_id": "t2"}
	tr.populate(Trophies.room(prof), prof, [target]) # sealed in its crate
	await process_frame
	var slot_id: String = ""
	for k: String in tr.slots:
		if tr.slots[k]["id"] == target:
			slot_id = k
	_check(slot_id != "" and not bool(tr.slots[slot_id]["earned"]), "pending trophy shows as empty until the reveal")
	tr.show_crate(target)
	_check(tr.pending_crate() == target and tr.crate_station != null and tr.crate_station.prompt == "E: Crack it open", "crate with 'E: Crack it open'")
	tr.bell_rang.connect(func() -> void: _bell += 1)
	tr.flashbulb_fired.connect(func() -> void: _flash += 1)
	tr.reveal_finished.connect(func(id: String) -> void: _finished = id)
	var total: float = tr.reveal(target)
	_check(is_equal_approx(total, TrophyRoom.timeline_length("legendary")) and total > 3.0, "legendary reveal length %.2f s" % total)
	await create_timer(total + 0.6).timeout
	_check(_finished == target, "reveal_finished emitted for the prize")
	_check(_bell == 1, "press bell rings once (got %d)" % _bell)
	_check(_flash == 1, "flashbulb fires once for a legendary (got %d)" % _flash)
	_check(bool(tr.slots[slot_id]["earned"]) and (tr.slots[slot_id]["plaque"] as Node3D).visible and not (tr.slots[slot_id]["tag"] as Node3D).visible, "slot filled after the reveal")
	var spot: SpotLight3D = tr.slots[slot_id]["spot"]
	_check(is_equal_approx(spot.light_energy, float(spot.get_meta("base_energy"))), "slot light settles at its base energy")
	_check(tr.pending_crate() == "", "crate removed")

	tr.queue_free()
	print("PASS test_hq_trophy" if _failures == 0 else "FAIL test_hq_trophy (%d)" % _failures)
	quit(1 if _failures > 0 else 0)
