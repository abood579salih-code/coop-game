extends SceneTree
## Asserts on the Phone Booth scenarios (`pb_*`). Usage: -s tests/check_pb_logs.gd -- <scenario> <host.log> <client.log>...
## pb_two: the host opens the booth (test helper), both heroes play their own hand, and EVERY peer ends with the same loadout;
## then the real effects show on the host: cooldown multipliers (level 2 phase 0.85, cursed shrink 0.6) and the cursed use's noise.

var failures: int = 0
var scenario: String = ""


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	scenario = args[0]
	var logs: Array[Array] = []
	for i: int in range(1, args.size()):
		logs.append(_load(args[i]))
	match scenario:
		"pb_two":
			_two(logs)
		"pb_swap":
			_swap(logs)
		_:
			check(false, "unknown scenario")
	quit(1 if failures > 0 else 0)


func check(ok: bool, msg: String) -> void:
	if not ok:
		failures += 1
	print("%s %s: %s" % ["PASS" if ok else "FAIL", scenario, msg])


func _load(path: String) -> Array:
	var out: Array = []
	if not FileAccess.file_exists(path):
		return out
	for line: String in FileAccess.get_file_as_string(path).split("\n", false):
		var parsed: Variant = JSON.parse_string(line)
		if parsed is Dictionary:
			out.append(parsed)
	return out


func _named(log_: Array, n: String) -> Array:
	return log_.filter(func(e: Dictionary) -> bool: return e["name"] == n)


func _loadout(log_: Array) -> Dictionary:
	var out: Dictionary = {}
	for e: Dictionary in _named(log_, "booth_applied"):
		var d: Dictionary = e["data"]
		out[int(d["id"])] = JSON.stringify([d["perk"], d["levels"], d["cursed"], d["juice_left"]])
	return out


func _two(logs: Array[Array]) -> void:
	check(logs.size() == 2, "host and one client logs")
	for i: int in logs.size():
		check(_named(logs[i], "booth_opened").size() == 1, "peer %d: the booth opened once" % i)
	check(_named(logs[0], "booth_test_open").size() == 1 and _named(logs[0], "booth_test_open")[0]["data"]["why"] == "", "host opened it without a refusal")
	var host_l: Dictionary = _loadout(logs[0])
	check(host_l.size() == 2, "host applied results for 2 heroes (%d)" % host_l.size())
	check(_loadout(logs[1]) == host_l, "the client applied exactly the host's loadout")
	var perks: Array = []
	for peer: Variant in host_l:
		var row: Array = JSON.parse_string(host_l[peer])
		perks.append(row[0])
		check(row[0] != "", "hero %s took a perk (%s)" % [peer, row[0]])
		check((row[1] as Dictionary).get("phase", 0) == 2, "hero %s levelled Phase to 2 with Juice" % peer)
		check(row[2] == ["shrink"], "hero %s took the cursed Shrink" % peer)
		check(row[3] == 40, "hero %s has 40 Juice left (100 - 40 level - 20 curse): %s" % [peer, str(row[3])])
	check(perks.size() == 2 and perks[0] != perks[1], "the two heroes were dealt different perks: %s" % str(perks))
	var shrink: Array = _named(logs[0], "power_host").filter(func(e: Dictionary) -> bool: return e["data"]["power"] == "shrink")
	var phase: Array = _named(logs[0], "power_host").filter(func(e: Dictionary) -> bool: return e["data"]["power"] == "phase")
	check(shrink.size() >= 1 and is_equal_approx(float(shrink[0]["data"]["cd_mult"]), 0.6) or is_equal_approx(float(shrink[0]["data"]["cd_mult"]), 0.54), "host: cursed Shrink cooldown x0.6 (x0.54 with second_wind): %s" % str(shrink[0]["data"] if shrink.size() > 0 else {}))
	check(shrink.size() >= 1 and float(shrink[0]["data"]["noise"]) == 6.0, "host: cursed Shrink use is loud (noise 6)")
	check(phase.size() >= 1 and (is_equal_approx(float(phase[0]["data"]["cd_mult"]), 0.85) or is_equal_approx(float(phase[0]["data"]["cd_mult"]), 0.765)), "host: level 2 Phase cooldown x0.85 (x0.765 with second_wind)")


## pb_swap: host holds Shrink, the client Phase; both offered a swap, so after the visit the host holds Phase and the client Shrink
## (power_slots events on both peers) and every peer applied the same loadout with swapped_with naming the partner.
func _swap(logs: Array[Array]) -> void:
	check(logs.size() == 2, "host and one client logs")
	var sw: Array = _named(logs[0], "booth_swap")
	check(sw.size() == 1, "host traded the two heroes' power slots once (%d)" % sw.size())
	if sw.size() == 1:
		var d: Dictionary = sw[0]["data"]
		var all: String = JSON.stringify([d["a_slots"], d["b_slots"]])
		check(all.contains("phase") and all.contains("shrink"), "both powers still exist after the trade: %s" % all)
		check(JSON.stringify(d["a_slots"]).contains("phase") and JSON.stringify(d["b_slots"]).contains("shrink"), "host (a) now has Phase, client (b) Shrink")
	for i: int in logs.size():
		var slots: Array = _named(logs[i], "power_slots")
		var last: Dictionary = {}
		for e: Dictionary in slots:
			last[int(e["data"]["id"])] = JSON.stringify(e["data"]["slots"])
		check(not last.is_empty(), "peer %d saw power_slots changes" % i)
		if i == 0:
			var cl: String = ""
			for k: Variant in last:
				if int(k) != 1:
					cl = String(last[k])
			check(String(last.get(1, "")).contains("phase") and cl.contains("shrink"), "host sees host=Phase, client=Shrink (%s)" % str(last))
		else:
			var mine: String = ""
			for k: Variant in last:
				if int(k) != 1:
					mine = String(last[k])
			check(mine.contains("shrink"), "client ends with Shrink (%s)" % str(last))
	var host_l: Dictionary = _loadout(logs[0])
	check(host_l.size() == 2 and _loadout(logs[1]) == host_l, "both peers applied the same loadout")
