extends SceneTree
## Asserts on multiplayer scenario logs. Usage: godot --headless --path game -s tests/check_logs.gd -- <scenario> <host.log> [client.log ...]
## Prints one PASS/FAIL line per assertion; exit code 1 if any failed.

const MOVE_MIN: float = 4.0

var failures: int = 0
var scenario: String = ""


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	scenario = args[0]
	var logs: Array[Array] = []
	for i: int in range(1, args.size()):
		logs.append(_load(args[i]))
	match scenario:
		"four_players":
			_four_players(logs)
		"interact":
			_interact(logs)
		"revive":
			_revive(logs)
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


func _peer_of(events: Array) -> int:
	for e: Dictionary in events:
		if e["name"] == "connected":
			return int(e["data"]["id"])
	return -1


func _named(events: Array, event_name: String) -> Array:
	return events.filter(func(e: Dictionary) -> bool: return e["name"] == event_name)


func _max_count(events: Array) -> int:
	var m: int = 0
	for e: Dictionary in _named(events, "player_joined"):
		m = maxi(m, int(e["data"]["count"]))
	return m


## Distance between the first and last logged position of player `id` as seen in this log.
func _moved(events: Array, id: int) -> float:
	var first: Vector3 = Vector3.INF
	var last: Vector3 = Vector3.INF
	for e: Dictionary in _named(events, "pos"):
		if int(e["data"]["id"]) != id:
			continue
		var p: Vector3 = Vector3(e["data"]["x"], e["data"]["y"], e["data"]["z"])
		if first == Vector3.INF:
			first = p
		last = p
	if first == Vector3.INF:
		return -1.0
	return first.distance_to(last)


func _four_players(logs: Array[Array]) -> void:
	var host: Array = logs[0]
	check(_max_count(host) == 4, "host saw 4 players (saw %d)" % _max_count(host))
	var ids: Array = _named(host, "player_spawned").map(func(e: Dictionary) -> int: return int(e["data"]["id"]))
	check(ids.size() == 4, "host has 4 player nodes (%d)" % ids.size())
	for i: int in logs.size():
		var who: String = "host" if i == 0 else "client %d" % i
		if i > 0:
			check(_max_count(logs[i]) == 4, "%s saw 4 players (saw %d)" % [who, _max_count(logs[i])])
			check(_named(logs[i], "player_spawned").size() == 4, "%s spawned 4 player nodes" % who)
		var worst: float = INF
		for id: int in ids:
			worst = minf(worst, _moved(logs[i], id))
		check(worst > MOVE_MIN, "%s saw all 4 players move (least movement %.1f m)" % [who, worst])


func _interact(logs: Array[Array]) -> void:
	var host: Array = logs[0]
	var client: Array = logs[1]
	var client_id: int = _peer_of(client)
	var hits: Array = _named(host, "interact").filter(func(e: Dictionary) -> bool: return e["data"]["ok"] == true and int(e["data"]["by"]) == client_id)
	check(not hits.is_empty(), "host validated client interact with lever (%d ok)" % hits.size())
	var lever: Array = _named(host, "lever")
	check(not lever.is_empty() and lever[0]["data"]["on"] == true, "host lever turned on")
	check(_named(client, "lever_state").any(func(e: Dictionary) -> bool: return e["data"]["on"] == true), "client saw lever state replicate")
	var got_power: Callable = func(e: Dictionary) -> bool:
		return int(e["data"]["id"]) == client_id and e["data"]["slots"][0] == "test_power"
	check(_named(host, "power_slots").any(got_power), "host gave client a power")
	check(_named(client, "power_slots").any(got_power), "client saw its power_slots replicate from host")


func _revive(logs: Array[Array]) -> void:
	var host: Array = logs[0]
	var client: Array = logs[1]
	var client_id: int = _peer_of(client)
	var ko: Array = _named(host, "knocked_out")
	check(ko.size() >= 1 and int(ko[0]["data"]["id"]) == client_id, "host knocked out the client on the hazard pad")
	check(_named(client, "ko_state").any(func(e: Dictionary) -> bool: return e["data"]["down"] == true and int(e["data"]["id"]) == client_id), "client saw itself knocked out (replicated)")
	var rev: Array = _named(host, "revived")
	check(not rev.is_empty() and int(rev[0]["data"]["by"]) == 1, "teammate (host) revived the client (not the timeout)")
	check(_named(client, "ko_state").any(func(e: Dictionary) -> bool: return e["data"]["down"] == false and int(e["data"]["id"]) == client_id and e["t"] > 2.0), "client saw itself get up again")
	check(rev.size() == 1, "exactly one revive (no re-knock loop)")
