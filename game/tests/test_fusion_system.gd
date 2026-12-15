extends SceneTree
## FusionSystem recipe matching (pure functions) plus a sanity check that every shipped power/fusion def loads.

var failures: int = 0


func expect(ok: bool, msg: String) -> void:
	if not ok:
		failures += 1
		print("  FAIL: ", msg)


## Scripts are loaded at runtime: they reference the Log autoload, which is not known when a -s script compiles.
func _def(a: StringName, b: StringName, id: StringName = &"x") -> Resource:
	var d: Resource = load("res://fusions/fusion_def.gd").new()
	d.id = id
	d.power_a = a
	d.power_b = b
	return d


func _initialize() -> void:
	await process_frame
	var FusionSystem: GDScript = load("res://fusions/fusion_system.gd")
	var PowerRegistry: GDScript = load("res://powers/power_registry.gd")
	var real: Array = FusionSystem.defs()
	expect(real.size() == 3, "three shipped fusions (got %d)" % real.size())
	# The three shipped recipes, in both orders.
	var cases: Array = [
		[[&"shrink", &""], [&"stretch", &""], &"pocket_rocket"],
		[[&"doodle", &""], [&"grow", &""], &"big_door"],
		[[&"grow", &""], [&"phase", &""], &"elevator"],
	]
	for c: Array in cases:
		var f1: Resource = FusionSystem.find_recipe(c[0], c[1], real)
		var f2: Resource = FusionSystem.find_recipe(c[1], c[0], real)
		expect(f1 != null and f1.id == c[2], "%s matches A,B" % c[2])
		expect(f2 != null and f2.id == c[2], "%s matches B,A (order-free)" % c[2])
	# Any slot counts, not just the first.
	var m: Dictionary = FusionSystem.match_recipe([&"swap", &"shrink"], [&"phase", &"stretch"], real)
	expect(not m.is_empty() and m["def"].id == &"pocket_rocket", "second slots match")
	expect(m.get("role_a") == &"shrink" and m.get("role_b") == &"stretch", "roles follow the recipe (a=%s b=%s)" % [m.get("role_a"), m.get("role_b")])
	var rev: Dictionary = FusionSystem.match_recipe([&"stretch", &""], [&"shrink", &""], real)
	expect(rev.get("role_a") == &"stretch" and rev.get("role_b") == &"shrink", "roles swap with the players")
	# No match.
	expect(FusionSystem.find_recipe([&"swap", &""], [&"phase", &""], real) == null, "Swap+Phase is not a recipe")
	expect(FusionSystem.find_recipe([&"", &""], [&"", &""], real) == null, "empty slots never match")
	expect(FusionSystem.find_recipe([&"shrink", &""], [&"", &""], real) == null, "one side empty does not match")
	# The two powers must come from two different players: one player holding both is not enough.
	expect(FusionSystem.find_recipe([&"shrink", &"stretch"], [&"swap", &""], real) == null, "both powers on one player does not match")
	# Same-power recipes and recipe order: first fitting recipe wins.
	var twin: Resource = _def(&"grow", &"grow", &"twin")
	expect(FusionSystem.find_recipe([&"grow", &""], [&"grow", &""], [twin]) == twin, "same power on both players can be a recipe")
	expect(FusionSystem.find_recipe([&"grow", &""], [&"swap", &""], [twin]) == null, "same-power recipe needs both players")
	var first: Resource = _def(&"swap", &"phase", &"first")
	var second: Resource = _def(&"phase", &"swap", &"second")
	expect(FusionSystem.find_recipe([&"swap", &""], [&"phase", &""], [first, second]) == first, "first matching recipe wins")
	expect(FusionSystem.find_recipe([&"swap", &""], [&"phase", &""], []) == null, "no recipes, no match")
	# Data sanity: every power def has a behavior that is a PowerBehavior, every fusion behavior a FusionBehavior.
	var ids: Array = PowerRegistry.all_ids()
	expect(ids.size() == 6, "six powers (got %d)" % ids.size())
	for id: StringName in ids:
		var pd: Resource = PowerRegistry.get_def(id)
		expect(pd != null and pd.id == id and pd.behavior != null and pd.display_name != "" and pd.quirk != "", "power %s has id, behavior, name and quirk" % id)
		var pb: Object = pd.behavior.new()
		expect(pb is Node and pb.has_method("host_activate") and pb.has_method("activate"), "power %s behavior is a PowerBehavior" % id)
		pb.free()
	for d: Resource in real:
		var fb: Object = d.behavior.new() if d.behavior != null else null
		expect(fb != null and fb.has_method("is_actor") and fb.has_method("on_start"), "fusion %s behavior is a FusionBehavior" % d.id)
		if fb != null:
			fb.free()
		expect(PowerRegistry.get_def(d.power_a) != null and PowerRegistry.get_def(d.power_b) != null, "fusion %s uses real powers" % d.id)
	print("PASS test_fusion_system" if failures == 0 else "FAIL test_fusion_system (%d)" % failures)
	quit(1 if failures > 0 else 0)
