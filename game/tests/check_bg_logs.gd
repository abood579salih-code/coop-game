extends SceneTree
## Big Guy scenario assertions. Usage: godot --headless --path game -s tests/check_bg_logs.gd -- <scenario> <host.log> [client.log ...]
## (tools/run_tests.sh uses this checker for every scenario whose name starts with bg_.)

var failures: int = 0
var scenario: String = ""


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	scenario = args[0]
	var logs: Array[Array] = []
	for i: int in range(1, args.size()):
		logs.append(_load(args[i]))
	match scenario:
		"bg_four":
			_four(logs)
		"bg_two":
			_two(logs)
		"bg_bust":
			_bust(logs)
		_:
			check(false, "unknown scenario %s" % scenario)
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


func _ev(events: Array, event_name: String, match: Dictionary = {}) -> Array:
	return events.filter(func(e: Dictionary) -> bool:
		if e["name"] != event_name:
			return false
		for k: String in match:
			if e["data"].get(k) != match[k]:
				return false
		return true)


func _peer_of(events: Array) -> int:
	for e: Dictionary in _ev(events, "connected"):
		return int(e["data"]["id"])
	return 1


## The last suit_roles event with `count` occupants: {occupants: [...], roles: {"id": [...]}} or {}.
func _roles_with(events: Array, count: int) -> Dictionary:
	var found: Dictionary = {}
	for e: Dictionary in _ev(events, "suit_roles"):
		if (e["data"]["occupants"] as Array).size() == count:
			found = e["data"]
	return found


func _roles_ok(events: Array, count: int, occupants: Array, expected: Array) -> bool:
	var r: Dictionary = _roles_with(events, count)
	if r.is_empty():
		return false
	var got: Array = (r["occupants"] as Array).map(func(x: Variant) -> int: return int(x))
	if got != occupants:
		return false
	for i: int in occupants.size():
		if r["roles"][str(occupants[i])] != expected[i]:
			return false
	return true


func _max_suspicion(events: Array) -> float:
	var m: float = 0.0
	for e: Dictionary in _ev(events, "suspicion"):
		m = maxf(m, float(e["data"]["value"]))
	for e: Dictionary in _ev(events, "suspicion_add"):
		m = maxf(m, float(e["data"]["value"]))
	return m


func _four(logs: Array[Array]) -> void:
	var ids: Array = [1]
	for i: int in range(1, logs.size()):
		ids.append(_peer_of(logs[i]))
	var expected: Array = [["legs"], ["hat"], ["arms"], ["head"]]
	for i: int in logs.size():
		check(_roles_ok(logs[i], 4, ids, expected), "peer %d saw Legs/Hat/Arms/Head = host, c1, c2, c3" % ids[i])
	var host: Array = logs[0]
	check(_ev(host, "suit_boarded", {"disguised": true}).size() == 4, "all 4 occupants flagged disguised")
	check(_ev(host, "suit_ping").size() >= 3, "Hat placed pings (%d)" % _ev(host, "suit_ping").size())
	check(not _ev(logs[3], "suit_ping").is_empty(), "the Head's peer saw the pings too")
	check(not _ev(host, "greeter_demand").is_empty() and not _ev(host, "handshake_ok").is_empty(), "Arms shook the Greeter's hand in time")
	check(_ev(host, "handshake_failed").is_empty(), "no failed handshake")
	check(not _ev(host, "keycard_open").is_empty() and not _ev(logs[2], "keycard_open").is_empty(), "Arms swiped the keycard; the door opened on host and a client")
	check(not _ev(host, "checkpoint_ask").is_empty() and not _ev(logs[3], "chat_offer").is_empty(), "Checkpoint asked; the Head's peer got the 3 lines")
	var ans: Array = _ev(host, "checkpoint_answer")
	check(ans.size() == 1 and float(ans[0]["data"]["delta"]) <= 0.0, "Head answered with a good line %s" % [ans])
	check(not _ev(host, "big_guy_goal").is_empty(), "the suit reached the goal")
	check(not _ev(logs[1], "big_guy_goal").is_empty(), "a client saw the suit reach the goal")
	for i: int in logs.size():
		check(_ev(logs[i], "big_guy_busted").is_empty(), "peer %d: suit never fell apart" % ids[i])
	check(_max_suspicion(host) < 100.0, "suspicion stayed under 100 (max %.1f)" % _max_suspicion(host))


func _two(logs: Array[Array]) -> void:
	var ids: Array = [1, _peer_of(logs[1])]
	var expected: Array = [["legs", "arms"], ["hat", "head"]]
	for i: int in logs.size():
		check(_roles_ok(logs[i], 2, ids, expected), "peer %d saw Legs+Arms / Hat+Head" % ids[i])
	var host: Array = logs[0]
	check(not _ev(host, "handshake_ok").is_empty(), "the merged Legs+Arms player shook hands")
	check(not _ev(host, "keycard_swipe", {"by": 1}).is_empty(), "the merged Legs+Arms player swiped the keycard")
	check(not _ev(host, "keycard_open").is_empty() and not _ev(logs[1], "keycard_open").is_empty(), "the keycard door opened on both peers")
	check(not _ev(logs[1], "suit_ping").is_empty(), "the Hat+Head peer pinged")
	check(_ev(host, "big_guy_busted").is_empty(), "not busted")
	var solo: Dictionary = _roles_with(host, 1)
	check(not solo.is_empty() and int(solo["occupants"][0]) == 1 and (solo["roles"]["1"] as Array).size() == 4, "after the client climbed out the host re-merged into all four roles")
	check(not _ev(host, "suit_left", {"id": ids[1], "busted": false}).is_empty() and not _ev(logs[1], "suit_left", {"id": ids[1], "busted": false}).is_empty(), "the client climbed out on both peers (no tumble)")


func _bust(logs: Array[Array]) -> void:
	var ids: Array = [1, _peer_of(logs[1]), _peer_of(logs[2])]
	var expected: Array = [["legs"], ["hat"], ["arms", "head"]]
	for i: int in logs.size():
		check(_roles_ok(logs[i], 3, ids, expected), "peer %d saw Legs / Hat / Arms+Head" % ids[i])
		check(not _ev(logs[i], "big_guy_wobble", {"on": true}).is_empty(), "peer %d saw the suit start to wobble" % ids[i])
		check(not _ev(logs[i], "big_guy_busted").is_empty(), "peer %d saw the suit fall apart" % ids[i])
		var left: Array = _ev(logs[i], "suit_left", {"busted": true})
		check(left.size() == 3, "peer %d saw all 3 occupants tumble out (%d)" % [ids[i], left.size()])
		check(not _ev(logs[i], "alarm_level").is_empty(), "peer %d saw the alarm level rise" % ids[i])
	var host: Array = logs[0]
	check(_max_suspicion(host) >= 50.0, "suspicion passed the wobble threshold (%.1f)" % _max_suspicion(host))
	check(not _ev(host, "noise").is_empty(), "the collapse made noise")
	for id: Variant in ids:
		check(not _ev(host, "ko_state", {"id": id, "down": true}).is_empty(), "occupant %d was knocked down (tumble)" % id)
		check(not _ev(host, "ko_state", {"id": id, "down": false}).is_empty(), "occupant %d got up again" % id)
	check(_ev(host, "big_guy_goal").is_empty(), "never reached the goal")
