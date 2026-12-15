extends SceneTree
## Big Guy pure logic: role assignment and merging, re-merge when someone climbs out, suspicion rates, quick-chat lines.

var failures: int = 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		failures += 1
		print("  FAIL: ", msg)


func _roles(a: Dictionary, id: int) -> Array:
	return (a[id] as Array).map(func(r: StringName) -> String: return String(r))


func _initialize() -> void:
	# Role assignment by occupant count.
	var one: Dictionary = BigGuyRoles.assign([7] as Array[int])
	check(_roles(one, 7) == ["legs", "hat", "arms", "head"], "1 player has every role: %s" % [_roles(one, 7)])
	check(BigGuyRoles.can_see(one[7]), "a lone player can see")
	var two: Dictionary = BigGuyRoles.assign([1, 2] as Array[int])
	check(_roles(two, 1) == ["legs", "arms"] and _roles(two, 2) == ["hat", "head"], "2 players: Legs+Arms / Hat+Head")
	check(not BigGuyRoles.can_see(two[1]) and BigGuyRoles.can_see(two[2]), "only the Hat side sees")
	var three: Dictionary = BigGuyRoles.assign([1, 2, 3] as Array[int])
	check(_roles(three, 1) == ["legs"] and _roles(three, 2) == ["hat"] and _roles(three, 3) == ["arms", "head"], "3 players: Legs / Hat / Arms+Head")
	var four: Dictionary = BigGuyRoles.assign([1, 2, 3, 4] as Array[int])
	check(_roles(four, 1) == ["legs"] and _roles(four, 2) == ["hat"] and _roles(four, 3) == ["arms"] and _roles(four, 4) == ["head"], "4 players: one role each")
	check(BigGuyRoles.assign([] as Array[int]).is_empty(), "nobody inside = no roles")
	# Every role is held by exactly one peer for 1..4 occupants.
	for n: int in range(1, 5):
		var ids: Array[int] = []
		for i: int in n:
			ids.append(10 + i)
		var a: Dictionary = BigGuyRoles.assign(ids)
		for role: StringName in [BigGuyRoles.LEGS, BigGuyRoles.HAT, BigGuyRoles.ARMS, BigGuyRoles.HEAD]:
			var holders: int = 0
			for id: Variant in a:
				if (a[id] as Array).has(role):
					holders += 1
			check(holders == 1, "%d occupants: role %s held exactly once (%d)" % [n, role, holders])
	# Re-merge when somebody climbs out (order kept).
	var ids4: Array[int] = [1, 2, 3, 4]
	ids4.erase(2)
	var after: Dictionary = BigGuyRoles.assign(ids4)
	check(_roles(after, 1) == ["legs"] and _roles(after, 3) == ["hat"] and _roles(after, 4) == ["arms", "head"], "after the 2nd occupant leaves 3 remain and re-merge: %s" % [after])
	ids4.erase(4)
	ids4.erase(3)
	check(_roles(BigGuyRoles.assign(ids4), 1) == ["legs", "hat", "arms", "head"], "last one standing gets all roles back")
	check(BigGuyRoles.holder(four, BigGuyRoles.ARMS) == 3 and BigGuyRoles.holder(two, BigGuyRoles.HEAD) == 2, "holder() finds the role owner")

	# Suspicion rates.
	check(is_equal_approx(BigGuyRules.rate(true, true, false, false), 15.0), "moving while Arms busy = +15/s")
	check(is_equal_approx(BigGuyRules.rate(true, false, true, false), 15.0), "moving while Head answering = +15/s")
	check(is_equal_approx(BigGuyRules.rate(false, true, true, false), -3.0), "standing still while talking is calm")
	check(is_equal_approx(BigGuyRules.rate(true, false, false, true), 8.0), "walking against the ping = +8/s")
	check(is_equal_approx(BigGuyRules.rate(true, true, false, true), 23.0), "both stack")
	check(is_equal_approx(BigGuyRules.rate(true, false, false, false), -3.0), "walking quietly decays")
	check(BigGuyRules.disagrees(Vector3(0, 0, 1), Vector3(0, 0, -5)), "opposite direction disagrees")
	check(not BigGuyRules.disagrees(Vector3(0, 0, -1), Vector3(0.5, 0, -5)), "roughly toward the ping agrees")
	check(BigGuyRules.disagrees(Vector3(1, 0, 0), Vector3(-1, 0, -1.0 * 0.2)), "more than 60 degrees off disagrees")
	check(not BigGuyRules.disagrees(Vector3.ZERO, Vector3(0, 0, -5)), "not walking never disagrees")

	# Lines: built-in fallback or the writer's file; both must offer 3 lines, best / mid / worst.
	var lines: Array[Dictionary] = BigGuyLines.all()
	check(lines.size() >= 3, "at least 3 lines available (%d)" % lines.size())
	var offer: Array[int] = BigGuyLines.offer(lines)
	check(offer.size() == 3 and float(lines[offer[0]]["delta"]) <= float(lines[offer[1]]["delta"]) and float(lines[offer[1]]["delta"]) <= float(lines[offer[2]]["delta"]), "deterministic offer is sorted best to worst")
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 5
	var shuffled: Array[int] = BigGuyLines.offer(lines, rng)
	check(shuffled.size() == 3 and shuffled[0] != shuffled[1] and shuffled[1] != shuffled[2] and shuffled[0] != shuffled[2], "random offer has 3 distinct lines")
	check(BigGuyLines.BUILTIN.size() == 8, "8 built-in placeholder lines")

	if failures == 0:
		print("PASS test_bg_roles")
	quit(1 if failures > 0 else 0)
