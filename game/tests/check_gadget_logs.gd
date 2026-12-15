extends SceneTree
## Asserts on the gadget lab scenarios (gd_*). Usage:
## godot --headless --path game -s tests/check_gadget_logs.gd -- <scenario> <host.log> <client1.log> ...
## gd_four: host types a wrong code twice (alarm), client1 reads the monitors and types the code (after the lockdown
## changed it), client2 is denied at the reader, pockets the keycard and opens the quiet case, client3 smashes the other
## case; then client1 rides the zipline while client2, client3 and the prize-carrying host leave in the getaway truck.

var failures: int = 0
var scenario: String = ""


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	scenario = args[0]
	var logs: Array[Array] = []
	for i: int in range(1, args.size()):
		logs.append(_load(args[i]))
	match scenario:
		"gd_four":
			_gd_four(logs)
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


func _ev(events: Array, event_name: String, match_data: Dictionary = {}) -> Array:
	return events.filter(func(e: Dictionary) -> bool:
		if e["name"] != event_name:
			return false
		for k: String in match_data:
			var have: Variant = e["data"].get(k)
			var want: Variant = match_data[k]
			var same: bool = (float(have) == float(want)) if (have is float or have is int) and (want is float or want is int) else str(have) == str(want)
			if not same:
				return false
		return true)


func _peer_of(events: Array) -> int:
	var c: Array = _ev(events, "connected")
	return int(c[0]["data"]["id"]) if not c.is_empty() else -1


func _last_pos(events: Array, id: int) -> Vector3:
	var p: Array = _ev(events, "pos", {"id": id})
	if p.is_empty():
		return Vector3(INF, INF, INF)
	var d: Dictionary = p[p.size() - 1]["data"]
	return Vector3(float(d["x"]), float(d["y"]), float(d["z"]))


func _every(logs: Array[Array], what: String, event_name: String, match_data: Dictionary = {}) -> void:
	for i: int in logs.size():
		check(not _ev(logs[i], event_name, match_data).is_empty(), "%s sees %s" % ["host" if i == 0 else "client%d" % i, what])


func _gd_four(logs: Array[Array]) -> void:
	check(logs.size() == 4, "4 logs")
	if logs.size() != 4:
		return
	var host: Array = logs[0]
	var reader: int = _peer_of(logs[1])
	var carder: int = _peer_of(logs[2])
	var smasher: int = _peer_of(logs[3])
	check(reader > 1 and carder > 1 and smasher > 1, "clients connected")

	# Vault code
	check(not _ev(logs[1], "code_read", {"public": false}).is_empty(), "client1 read the code at the monitors")
	check(_ev(logs[3], "code_read", {"public": false}).is_empty(), "client3 never stood at the monitors, so never read it privately")
	check(not _ev(host, "keypad_submit", {"by": 1, "result": "wrong"}).is_empty(), "host's first wrong code is a strike")
	check(not _ev(host, "keypad_submit", {"by": 1, "result": "wrong_alarm"}).is_empty(), "host's second wrong code raises the alarm")
	check(not _ev(host, "vault_code_rotated").is_empty(), "lockdown (alarm 2) changed the code")
	check(not _ev(logs[1], "code_read", {"public": true}).is_empty(), "client1 got the new public code")
	check(not _ev(host, "keypad_submit", {"by": reader, "result": "ok"}).is_empty(), "client1 typed the right code")
	check(_ev(host, "keypad_rejected").is_empty(), "no out-of-range keypad submits")
	_every(logs, "the vault unlock", "vault_unlocked", {"by": reader})
	_every(logs, "the vault gate open", "gate", {"id": "vault_door", "open": true})
	_every(logs, "alarm 2", "alarm", {"level": 2})

	# Keycard, reader, display cases
	check(not _ev(host, "card_denied", {"by": carder}).is_empty(), "reader refuses client2 without a card")
	check(not _ev(host, "keycard_taken", {"by": carder}).is_empty(), "client2 pocketed the keycard")
	_every(logs, "client2 holding the card", "keycard_state", {"holder": carder})
	_every(logs, "the reader open", "reader_open", {"by": carder})
	_every(logs, "case B open quietly", "case_open", {"case": "case_b", "loud": false})
	check(not _ev(host, "case_smashed", {"by": smasher}).is_empty(), "client3 smashed case A")
	_every(logs, "case A smashed open", "case_open", {"case": "case_a", "loud": true})
	check(not _ev(host, "noise").is_empty(), "the smash made noise for the guards")

	# Zipline
	check(not _ev(host, "zip_start", {"by": reader}).is_empty(), "client1 clipped onto the zipline")
	check(not _ev(logs[1], "zip_landed_local").is_empty(), "client1 slid to the end on its own peer")
	check(not _ev(host, "ride_arrived", {"kind": "zipline", "id": reader, "ok": true}).is_empty(), "host accepted the zipline arrival")
	check(not _ev(host, "lab_extracted", {"id": reader, "kind": "zipline"}).is_empty(), "the level heard the zipline arrival")

	# Getaway truck
	for who: int in [carder, smasher, 1]:
		check(not _ev(host, "car_board", {"by": who}).is_empty(), "peer %d boarded the truck" % who)
	check(not _ev(host, "car_board", {"by": 1, "carrying": "vault_prize"}).is_empty(), "the host boarded with the prize")
	var dep: Array = _ev(host, "car_depart")
	check(not dep.is_empty() and (dep[0]["data"]["riders"] as Array).size() == 3, "truck left with 3 riders")
	if not dep.is_empty():
		var boarded: Array = _ev(host, "car_board", {"by": 1})
		var wait: float = float(dep[0]["t"]) - float(boarded[0]["t"]) if not boarded.is_empty() else -1.0
		check(wait > 2.5 and wait < 3.8, "truck left about 3 s after the prize boarded (%.2f s)" % wait)
	check(not _ev(host, "car_arrived").is_empty(), "truck arrived")
	check(not _ev(host, "lab_extracted", {"id": 1, "kind": "car", "prize": true}).is_empty(), "the prize carrier was extracted by truck")
	_every(logs, "the truck finish", "car_finished")
	var end: Vector3 = Vector3(28, 0, 34)
	for i: int in [2, 3]:
		var id: int = _peer_of(logs[i])
		var p: Vector3 = _last_pos(logs[i], id)
		check(Vector2(p.x, p.z).distance_to(Vector2(end.x, end.z)) < 7.0, "client%d ended at the truck's destination (%s)" % [i, p])
	var hp: Vector3 = _last_pos(host, 1)
	check(Vector2(hp.x, hp.z).distance_to(Vector2(end.x, end.z)) < 7.0, "host ended at the truck's destination (%s)" % hp)
