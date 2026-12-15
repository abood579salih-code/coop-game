extends SceneTree
## Asserts on the network QA scenarios (`nq_*`, see docs/NETWORKING_QA.md and game/net_extra/).
## Usage: -s tests/check_nq_logs.gd -- <scenario> <host.log> [client.log ...]

var failures: int = 0
var scenario: String = ""


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	scenario = args[0]
	var logs: Array[Array] = []
	for i: int in range(1, args.size()):
		logs.append(_load(args[i]))
	match scenario:
		"nq_version": _version(logs)
		"nq_full": _full(logs)
		"nq_level": _level(logs)
		"nq_host_quit": _host_quit(logs)
		"nq_bad_ip": _bad_ip(logs)
		"nq_rejoin", "nq_rejoin_stale": _rejoin(logs)
		"nq_lag_four": _lag_four(logs)
		_: check(false, "unknown scenario %s" % scenario)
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


func _named(events: Array, event_name: String) -> Array:
	return events.filter(func(e: Dictionary) -> bool: return e["name"] == event_name)


func _max_players(events: Array) -> int:
	var n: int = 0
	for e: Dictionary in _named(events, "player_joined"):
		n = maxi(n, int(e["data"]["count"]))
	return n


func _first_t(events: Array, event_name: String) -> float:
	var ev: Array = _named(events, event_name)
	return -1.0 if ev.is_empty() else float(ev[0]["t"])


func _version(logs: Array[Array]) -> void:
	var host: Array = logs[0]
	var client: Array = logs[1]
	var rej: Array = _named(client, "net_rejected")
	check(rej.size() == 1 and rej[0]["data"]["reason"] == "version", "old build was told 'version mismatch' (%s)" % [rej])
	var disc: Array = _named(client, "net_disconnected")
	check(not disc.is_empty() and disc[0]["data"]["reason"] == "rejected" and not disc[0]["data"]["rejoin"], "client went back to the menu with the reason, no rejoin loop")
	check(_max_players(host) == 1, "host never registered the old build (max players %d)" % _max_players(host))
	check(_named(client, "player_spawned").is_empty(), "client never spawned into the level")


func _full(logs: Array[Array]) -> void:
	var host: Array = logs[0]
	var rejected: int = 0
	for i: int in range(1, logs.size()):
		for e: Dictionary in _named(logs[i], "net_rejected"):
			if e["data"]["reason"] == "full":
				rejected += 1
	check(rejected == 1, "exactly one of 5 joiners was told 'the heist is full' (%d)" % rejected)
	check(_max_players(host) == 4, "host kept 4 players (max %d)" % _max_players(host))
	check(_named(host, "net_reject").size() == 1, "host rejected once")


func _level(logs: Array[Array]) -> void:
	var client: Array = logs[1]
	var w: Array = _named(client, "net_welcome")
	check(not w.is_empty() and w[0]["data"]["level"] == "power_lab" and w[0]["data"]["mine"] == "test_level", "client picked another level and was told the host's (%s)" % [w])
	check(_max_players(client) == 2, "client joined anyway (saw %d players)" % _max_players(client))
	var owners: Array = _named(client, "player_spawned").filter(func(e: Dictionary) -> bool: return e["data"]["owner"])
	check(owners.size() == 1, "client spawned exactly once, in the host's level")


func _host_quit(logs: Array[Array]) -> void:
	var host: Array = logs[0]
	var client: Array = logs[1]
	check(not _named(host, "net_host_ending").is_empty(), "host announced it was leaving")
	var disc: Array = _named(client, "net_disconnected")
	check(not disc.is_empty() and disc[0]["data"]["reason"] == "host_ended", "client was told 'the host ended the game' (%s)" % [disc])
	check(_named(client, "net_rejoin_try").is_empty(), "client did not try to rejoin a host that left on purpose")


func _bad_ip(logs: Array[Array]) -> void:
	var client: Array = logs[1]
	var t: float = _first_t(client, "net_connect_timeout")
	check(t > 0.0 and t < 11.0, "no host: client gave up with a message after %.1f s (limit 11 s)" % t)
	check(_named(client, "player_spawned").is_empty(), "client never spawned")


func _rejoin(logs: Array[Array]) -> void:
	var host: Array = logs[0]
	var client: Array = logs[1]
	var tries: Array = _named(client, "net_rejoin_try")
	check(tries.size() >= 1, "client noticed the dropout and rejoined by itself (%d tries)" % tries.size())
	var disc: Array = _named(client, "net_disconnected")
	check(not disc.is_empty() and disc[0]["data"]["reason"] == "lost", "client logged the drop as 'lost'")
	if not disc.is_empty():
		var lost_t: float = float(disc[0]["t"])
		var cut_t: float = 0.0
		for e: Dictionary in _named(client, "player_spawned"):
			if e["data"]["owner"]:
				cut_t = float(e["t"]) + 4.0 # the proxy cut starts ~4-5 s after the client first connected
				break
		check(lost_t - cut_t < 10.0, "dropout noticed within the 8 s peer timeout (%.1f s after the cut)" % (lost_t - cut_t))
	var spawns: Array = _named(client, "player_spawned").filter(func(e: Dictionary) -> bool: return e["data"]["owner"])
	check(spawns.size() == 2, "client spawned twice (first join + rejoin): %d" % spawns.size())
	check(not _named(host, "net_saved_leaver").is_empty(), "host saved the leaver's state")
	if scenario == "nq_rejoin_stale":
		check(not _named(host, "net_stale_peer").is_empty(), "host swapped out the dead connection when the player came back")
	var rest: Array = _named(host, "net_rejoin_restored")
	check(rest.size() == 1, "host restored the rejoiner once (%d)" % rest.size())
	if rest.size() == 1:
		check((rest[0]["data"]["slots"] as Array).has("shrink"), "powers came back (%s)" % [rest[0]["data"]["slots"]])
		var tp: Array = _named(client, "teleported")
		check(not tp.is_empty() and absf(float(tp[-1]["data"]["z"]) - float(rest[0]["data"]["z"])) < 0.5, "client was put back where it dropped")
	var colors: Array = _named(host, "player_joined").filter(func(e: Dictionary) -> bool: return e["data"]["name"] == "Client1").map(func(e: Dictionary) -> int: return int(e["data"]["color_index"]))
	check(colors.size() == 2 and colors[0] == colors[1], "kept the same colour (%s)" % [colors])


func _lag_four(logs: Array[Array]) -> void:
	for i: int in logs.size():
		check(_max_players(logs[i]) == 4, "peer %d saw 4 players" % i)
	var pings: Array = []
	for i: int in range(1, logs.size()):
		var st: Array = _named(logs[i], "net_stats")
		if not st.is_empty():
			pings.append(int(st[-1]["data"]["ping_ms"]))
	check(pings.size() == 3 and pings.min() >= 80, "clients measured the simulated lag (ping %s ms)" % [pings])
	var host_stats: Array = _named(logs[0], "net_stats")
	if not host_stats.is_empty():
		var up: float = 0.0
		for e: Dictionary in host_stats:
			up = maxf(up, float(e["data"]["up_kbps"]))
		print("INFO %s: host upload peak %.1f kbps with 4 players" % [scenario, up])
		check(up < 1000.0, "host upload under 1 Mbps (peak %.1f kbps)" % up)
