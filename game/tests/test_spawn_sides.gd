extends SceneTree
## Level 1 spawn sides and the inside-man seal: pure statics only (slot table, count logic, seal release, breaker rule, terminal regen).
## Run: godot --headless --path game -s res://tests/test_spawn_sides.gd

var failures: int = 0


func check(ok: bool, msg: String) -> void:
	if ok:
		print("PASS: ", msg)
	else:
		failures += 1
		print("FAIL: ", msg)


func _players(n: int) -> Dictionary:
	var d: Dictionary = {}
	for i: int in n:
		d[i + 1] = {"color_index": i}
	return d


func _initialize() -> void:
	await process_frame
	var slots: Array[Dictionary] = Level01Stealth.SPAWN_SLOTS
	check(slots.size() == 4, "four named slots")
	var all_named: bool = true
	for s: Dictionary in slots:
		all_named = all_named and String(s["name"]) != ""
	check(all_named, "every slot has a name")
	var min_d: float = INF
	for i: int in 4:
		for j: int in range(i + 1, 4):
			min_d = minf(min_d, (slots[i]["pos"] as Vector3).distance_to(slots[j]["pos"] as Vector3))
	check(min_d >= 3.0, "slots are at least 3 m apart (min %.1f m)" % min_d)
	check(is_equal_approx((slots[0]["pos"] as Vector3).x, 5.0) and is_equal_approx((slots[0]["pos"] as Vector3).z, 53.0), "slot 0 is the old S0 spawn")
	check(is_equal_approx((slots[3]["pos"] as Vector3).y, 7.0), "slot 3 is on the upper floor")
	check((slots[3]["pos"] as Vector3).distance_to(SecurityTerminal_at()) < 8.0, "slot 3 is next to the terminal")

	check(Level01Stealth.slots_for_count(1) == [0], "1 player: slot 0 only")
	check(Level01Stealth.slots_for_count(2) == [0, 1], "2 players: slots 0 and 1, nobody locked in")
	check(Level01Stealth.slots_for_count(3) == [0, 1, 3], "3 players: two sides plus the inside man")
	check(Level01Stealth.slots_for_count(4) == [0, 1, 2, 3], "4 players: all four slots")
	check(Level01Stealth.slots_for_count(0) == [0] and Level01Stealth.slots_for_count(9) == [0, 1, 2, 3], "counts clamp to 1..4")
	for n: int in [1, 2]:
		var any_inside: bool = false
		for ci: int in 4:
			any_inside = any_inside or Level01Stealth.slot_for(ci, n) == Level01Stealth.SLOT_INSIDE
		check(not any_inside, "%d player(s): slot 3 never used" % n)
	check(Level01Stealth.slot_for(2, 3) == 3 and Level01Stealth.slot_for(2, 4) == 2 and Level01Stealth.slot_for(3, 4) == 3, "slot by join order")
	check(Level01Stealth.slot_for(5, 4) == Level01Stealth.slot_for(1, 4), "colour index wraps (a rejoin keeps a legal slot)")
	var seen: Dictionary = {}
	for ci: int in 4:
		seen[Level01Stealth.slot_for(ci, 4)] = true
	check(seen.size() == 4, "4 players get 4 different slots")
	check(Level01Stealth.spawn_for(0, 4) == (slots[0]["pos"] as Vector3), "spawn_for returns the slot position")

	check(Level01Stealth.inside_man_peer(_players(1)) == 0 and Level01Stealth.inside_man_peer(_players(2)) == 0, "solo / 2 players: no inside man")
	check(Level01Stealth.inside_man_peer(_players(3)) == 3, "3 players: the third joiner is the inside man")
	check(Level01Stealth.inside_man_peer(_players(4)) == 4, "4 players: the fourth joiner is the inside man")

	check(Level01Stealth.sealed_after(false, false), "sealed at start")
	check(Level01Stealth.sealed_after(true, false), "breaker alone keeps the seal")
	check(Level01Stealth.sealed_after(false, true), "key alone keeps the seal")
	check(not Level01Stealth.sealed_after(true, true), "breaker and key release the seal")

	var el: ElementInteractable = ElementInteractable.make(&"breaker", "B")
	check(el.apply_hit(&"stone", &"wall") == &"" and el.state == ElementInteractable.State.INTACT, "a wall sample does not pull the breaker")
	check(el.apply_hit(&"stone", &"bolt") == &"breaker" and el.state == ElementInteractable.State.GONE, "any bolt pulls the breaker")
	check(el.apply_hit(&"ember", &"bolt") == &"", "it only trips once")
	var el2: ElementInteractable = ElementInteractable.make(&"breaker", "B2")
	check(el2.apply_hit(&"tide", &"jet") == &"breaker", "a Tide jet pulls it too")
	el.free()
	el2.free()

	check(is_equal_approx(SecurityTerminal.regen(0.0, 10.0, SecurityTerminal.SEALED_REGEN_S), 1.0), "sealed terminal: 1 pip per 10 s")
	check(is_equal_approx(SecurityTerminal.regen(0.0, 20.0), 1.0), "normal terminal: 1 pip per 20 s")
	print("PASS test_spawn_sides" if failures == 0 else "FAIL test_spawn_sides (%d)" % failures)
	quit(1 if failures > 0 else 0)


func SecurityTerminal_at() -> Vector3:
	return Level01Stealth.TERMINAL_AT
