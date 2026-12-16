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
		"pl_body":
			_pl_body(logs)
		"pl_social":
			_pl_social(logs)
		"pl_fusion_a":
			_pl_fusion_a(logs)
		"pl_fusion_b":
			_pl_fusion_b(logs)
		"pl_pedestal":
			_pl_pedestal(logs)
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
	var hs: Array = _named(host, "hold_start").filter(func(e: Dictionary) -> bool: return String(e["data"]["target"]) == "Revive")
	check(not hs.is_empty() and not rev.is_empty() and float(rev[0]["t"]) - float(hs[0]["t"]) >= 1.9, "the revive was a 2 s hold, not a tap (%.2f s)" % (float(rev[0]["t"]) - float(hs[0]["t"]) if not hs.is_empty() and not rev.is_empty() else -1.0))


# --- powers and fusions (power_lab) --------------------------------------------------

## Events named `event_name` whose data contains every key/value in `match` (ints compared as ints).
func _ev(events: Array, event_name: String, match: Dictionary = {}) -> Array:
	return events.filter(func(e: Dictionary) -> bool:
		if e["name"] != event_name:
			return false
		for k: String in match:
			var want: Variant = match[k]
			var got: Variant = e["data"].get(k)
			if want is float or got is float:
				if got == null or absf(float(got) - float(want)) > 0.01:
					return false
			elif got != want:
				return false
		return true)


func _zone(events: Array, zone: String, id: int) -> Array:
	return _ev(events, "lab_zone", {"zone": zone, "id": id})


func _ids(logs: Array[Array]) -> Array[int]:
	var out: Array[int] = [1]
	for i: int in range(1, logs.size()):
		out.append(_peer_of(logs[i]))
	return out


func _last_pos(events: Array, id: int) -> Vector3:
	var p: Vector3 = Vector3.INF
	for e: Dictionary in _ev(events, "pos", {"id": id}):
		p = Vector3(e["data"]["x"], e["data"]["y"], e["data"]["z"])
	return p


func _pl_body(logs: Array[Array]) -> void:
	var ids: Array[int] = _ids(logs)
	var host: Array = logs[0]
	var phaser: int = ids[0]
	var shrinker: int = ids[1]
	var doodler: int = ids[2]
	var grown: int = ids[3]
	# Shrink: owner scale 0.2 replicates to the host and to a third peer; passes the 0.5 m vent.
	check(not _ev(host, "body_scale", {"id": shrinker, "scale": 0.2}).is_empty(), "host sees the shrunk client at scale 0.2")
	check(not _ev(logs[2], "body_scale", {"id": shrinker, "scale": 0.2}).is_empty(), "another client sees the shrunk client at scale 0.2")
	check(not _zone(host, "vent_end", shrinker).is_empty(), "shrunk player passed through the 0.5 m vent (host)")
	check(not _zone(logs[2], "vent_end", shrinker).is_empty(), "another client also saw the shrunk player pass the vent")
	# Grow: scale 2.5 replicates, blocked by the 1 m doorway, pushes the heavy door and gets through, is loud.
	check(not _ev(host, "body_scale", {"id": grown, "scale": 2.5}).is_empty(), "host sees the grown client at scale 2.5")
	check(not _ev(logs[1], "body_scale", {"id": grown, "scale": 2.5}).is_empty(), "another client sees the grown client at scale 2.5")
	check(_zone(host, "door_end", grown).is_empty(), "grown player never got through the 1 m doorway")
	check(not _ev(host, "heavy_door_moved").is_empty(), "grown player pushed the heavy door")
	check(not _zone(host, "heavy_end", grown).is_empty(), "grown player walked through the opened heavy door")
	check(_ev(host, "noise", {"radius": 18.0}).size() >= 2, "grown steps made noise the host heard (%d events)" % _ev(host, "noise", {"radius": 18.0}).size())
	# Phase: replicates, walks through the phaseable wall, drops the carried object (quirk).
	check(not _ev(logs[1], "phasing", {"id": phaser, "on": true}).is_empty(), "client sees the host phasing")
	check(not _zone(host, "phase_end", phaser).is_empty(), "phasing player walked through the phaseable wall")
	check(not _ev(host, "dropped_carried", {"id": phaser, "what": "crate"}).is_empty(), "quirk: Phase made the player drop the crate")
	var crate_seen: bool = false
	var cleared_after: bool = false
	for e: Dictionary in _ev(logs[1], "carried", {"id": phaser}):
		if e["data"]["what"] == "crate":
			crate_seen = true
		elif e["data"]["what"] == "" and crate_seen:
			cleared_after = true
	check(cleared_after, "client saw the carried object cleared after Phase (replicated)")
	# Doodle: opening exists on both peers, player walks through, closes after 10 s.
	for i: int in [0, 1]:
		var who: String = "host" if i == 0 else "client"
		var opened: Array = _ev(logs[i], "doodle_opened", {"w": 1, "h": 2})
		var closed: Array = _ev(logs[i], "doodle_closed")
		check(not opened.is_empty() and opened[0]["data"]["openings"] == 1, "%s has a doodle opening registered in doodle_openings" % who)
		check(not opened.is_empty() and not closed.is_empty() and absf((closed[0]["t"] - opened[0]["t"]) - 10.0) < 0.6, "%s doodle door closed ~10 s after opening" % who)
	check(not _zone(host, "doodle_end", doodler).is_empty(), "doodler walked through the doodled door")


func _pl_social(logs: Array[Array]) -> void:
	var ids: Array[int] = _ids(logs)
	var host: Array = logs[0]
	# Swap: positions exchange (host stood at x=-9.5, client 1 at x=-7.5).
	check(not _ev(host, "swap", {"a": 1, "b": ids[1]}).is_empty(), "host swapped with client 1")
	var t_host: Array = _ev(host, "teleported", {"id": 1})
	var t_c1: Array = _ev(logs[1], "teleported", {"id": ids[1]})
	check(not t_host.is_empty() and absf(float(t_host[0]["data"]["x"]) + 7.5) < 1.0, "swapper landed where client 1 stood")
	check(not t_c1.is_empty() and absf(float(t_c1[0]["data"]["x"]) + 9.5) < 1.0, "client 1 landed where the swapper stood (replicated to its owner)")
	# Stretch: pull reaches the target's owner; two stretchers within 3 m tangle.
	check(not _ev(host, "stretch_pull", {"by": ids[2], "target": ids[3]}).is_empty(), "stretcher pulled its teammate")
	check(not _ev(logs[3], "launched", {"id": ids[3]}).is_empty(), "pulled player's owner received the launch")
	check(not _ev(host, "limbs_tangled").is_empty(), "quirk: two stretchers within 3 m tangled their limbs")
	check(not _ev(logs[2], "rooted", {"id": ids[2]}).is_empty() and not _ev(logs[3], "rooted", {"id": ids[3]}).is_empty(), "both tangled stretchers were rooted")


func _pl_fusion_a(logs: Array[Array]) -> void:
	var ids: Array[int] = _ids(logs)
	var host: Array = logs[0]
	# Elevator (host Grow + client 1 Phase): both sink to the lower room; remote peers see the fusion too.
	check(not _ev(host, "fusion", {"fusion": "elevator"}).is_empty(), "high-five Grow+Phase made an Elevator")
	check(not _ev(logs[2], "fusion_started", {"id": ids[0], "fusion": "elevator"}).is_empty() and not _ev(logs[2], "fusion_started", {"id": ids[1], "fusion": "elevator"}).is_empty(), "a third peer saw both players start the Elevator")
	check(not _zone(host, "lower_room", ids[0]).is_empty() and not _zone(host, "lower_room", ids[1]).is_empty(), "both players sank to the level below")
	check(not _zone(logs[2], "lower_room", ids[0]).is_empty(), "a third peer saw the sunk player below")
	# Pocket Rocket (client 2 Stretch + client 3 Shrink).
	check(not _ev(host, "fusion", {"fusion": "pocket_rocket"}).is_empty(), "high-five Shrink+Stretch made a Pocket Rocket")
	check(not _ev(logs[2], "body_scale", {"id": ids[3], "scale": 0.2}).is_empty(), "the rocket passenger was shrunk (seen by the stretcher)")
	check(not _ev(host, "rocket_launched", {"by": ids[2], "target": ids[3]}).is_empty(), "stretcher launched the shrunk partner")
	check(not _ev(logs[3], "launched", {"id": ids[3]}).is_empty(), "passenger's owner flew")
	check(not _ev(host, "laser_ignored", {"id": ids[3]}).is_empty() and _ev(host, "laser_triggered", {"id": ids[3]}).is_empty(), "rocket passed the laser grid without triggering it")
	check(not _zone(host, "rocket_end", ids[3]).is_empty(), "rocket reached the far end")


func _pl_fusion_b(logs: Array[Array]) -> void:
	var ids: Array[int] = _ids(logs)
	var host: Array = logs[0]
	# Failed combo: Swap + Phase.
	check(not _ev(host, "fusion_failed").is_empty(), "unknown combo Swap+Phase failed")
	check(not _ev(host, "ko_state", {"id": ids[0], "down": true}).is_empty() and not _ev(host, "ko_state", {"id": ids[1], "down": true}).is_empty(), "both fell over")
	check(not _ev(logs[1], "ko_state", {"id": ids[1], "down": false}).is_empty(), "failed combo players got up again")
	# Big Door: Doodle + Grow.
	check(not _ev(host, "fusion", {"fusion": "big_door"}).is_empty(), "high-five Doodle+Grow made a Big Door")
	check(not _ev(logs[1], "doodle_opened", {"w": 3, "h": 4}).is_empty() and not _ev(host, "doodle_opened", {"w": 3, "h": 4}).is_empty(), "a 3x4 m doorway opened on both peers")
	check(not _ev(host, "body_scale", {"id": ids[3], "scale": 2.5}).is_empty(), "the Big Door's Grow partner is giant")
	check(not _zone(host, "doodle_end", ids[3]).is_empty(), "the giant walked through the 4 m doorway")


func _pl_pedestal(logs: Array[Array]) -> void:
	var host: Array = logs[0]
	var client: Array = logs[1]
	var id: int = _peer_of(client)
	check(not _ev(host, "pedestal", {"by": id, "power": "shrink"}).is_empty(), "host gave the client Shrink from the pedestal")
	check(not _ev(client, "power_slots", {"id": id}).filter(func(e: Dictionary) -> bool: return e["data"]["slots"][0] == "shrink").is_empty(), "client saw the power in its slot")
	check(_ev(host, "pedestal", {"by": id}).size() == 1, "second interact did not give a duplicate")
	check(not _ev(host, "body_scale", {"id": id, "scale": 0.2}).is_empty(), "client activated the pedestal power (host sees scale 0.2)")
	check(not _ev(host, "power_dropped", {"id": id}).is_empty(), "drop_power cleared the slot")
	check(not _ev(client, "power_slots", {"id": id}).filter(func(e: Dictionary) -> bool: return e["data"]["slots"][0] == "").is_empty(), "client saw its slot empty again")
	check(not _ev(host, "body_scale", {"id": id, "scale": 1.0}).is_empty(), "dropping an active power ended it (back to full size)")
