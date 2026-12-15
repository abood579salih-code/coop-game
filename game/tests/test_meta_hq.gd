extends SceneTree
## HQ tree: data integrity, costs, requirements, rescue flags, buying.

var failures: int = 0


func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		print("  FAIL: ", what)


func _initialize() -> void:
	var nodes: Array = HqTree.nodes()
	check(nodes.size() == 40, "40 HQ nodes (got %d)" % nodes.size())
	check(HqTree.branches().size() == 6, "6 branches")
	check(HqTree.total_cost() == 33170, "total cost 33170 (got %d)" % HqTree.total_cost())
	var ids: Dictionary = {}
	for n: Dictionary in nodes:
		ids[n["id"]] = true
	for n: Dictionary in nodes:
		for req: String in n["requires"]:
			check(ids.has(req), "%s requires existing node %s" % [n["id"], req])
	for br: Dictionary in HqTree.branches():
		check(HqTree.nodes_in_branch(br["id"]).size() == int(br["count"]), "branch %s has %s nodes" % [br["id"], br["count"]])

	var p: Dictionary = MetaProfile.fresh(1700000000)
	check(HqTree.exists("hm_sticky_tires") and not HqTree.exists("nope"), "exists")
	check(HqTree.cost("hm_sticky_tires") == 60, "Sticky Tires costs 60")
	check(HqTree.blocker(p, "hm_sticky_tires") == "poor" and not HqTree.can_buy(p, "hm_sticky_tires"), "cannot buy with 0 Fame")
	check(not bool(HqTree.buy(p, "hm_sticky_tires")["ok"]) and (p["hq_nodes"] as Array).is_empty(), "failed buy changes nothing")
	p["fame"] = 200
	p["fame_total"] = 200
	check(HqTree.blocker(p, "hm_squeaky_horn") == "locked", "second node locked until first owned")
	check(HqTree.can_buy(p, "hm_sticky_tires"), "can buy the root with 200 Fame")
	var r: Dictionary = HqTree.buy(p, "hm_sticky_tires")
	check(bool(r["ok"]) and int(p["fame"]) == 140 and int(p["fame_total"]) == 200, "buy spends Fame but not fame_total")
	check(HqTree.is_owned(p, "hm_sticky_tires") and HqTree.blocker(p, "hm_sticky_tires") == "owned", "owned afterwards")
	check(HqTree.buy(p, "hm_sticky_tires")["reason"] == "owned" and int(p["fame"]) == 140, "cannot buy twice")
	check(HqTree.can_buy(p, "hm_squeaky_horn") and int(p["fame"]) >= 120, "next node opens once the first is owned")
	check(HqTree.buy(p, "bogus")["reason"] == "unknown", "unknown node")
	check(HqTree.blocker(p, "r_telepath") == "not_rescued", "roster hero needs the rescue flag")
	p["flags"]["rescued_telepath"] = true
	p["fame"] = 500
	check(HqTree.can_buy(p, "r_telepath") and HqTree.rescue_flag("r_telepath") == "rescued_telepath", "rescue flag unlocks the hero node")
	var aff: Array = HqTree.affordable(p)
	check(aff.size() >= 2 and int(aff[0]["cost_fame"]) <= int(aff[1]["cost_fame"]), "affordable sorted cheapest first")
	# Cosmetics gated on an HQ node react to purchases.
	check(HqTree.owned_count(p) == 1, "owned_count")
	# Whole tree can be bought in order with enough Fame and flags.
	var full: Dictionary = MetaProfile.fresh(1)
	full["fame"] = 40000
	for n: Dictionary in nodes:
		if n["branch"] == "roster":
			full["flags"][HqTree.rescue_flag(n["id"])] = true
	var guard: int = 0
	while guard < 100 and not HqTree.affordable(full).is_empty():
		HqTree.buy(full, HqTree.affordable(full)[0]["id"])
		guard += 1
	check(HqTree.owned_count(full) == 40 and int(full["fame"]) == 40000 - 33170, "whole tree buyable for exactly 33170 Fame")
	print("PASS test_meta_hq" if failures == 0 else "FAIL test_meta_hq (%d)" % failures)
	quit(1 if failures > 0 else 0)
