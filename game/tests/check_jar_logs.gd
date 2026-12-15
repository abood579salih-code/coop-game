extends SceneTree
## Asserts on the jar multiplayer scenario (jar_rescue). Usage: godot --headless --path game -s tests/check_jar_logs.gd -- <scenario> <host.log> <client.log>
## Host knocks out the client; the client steers the cat (jump, swat); the host holds interact at the jar until it breaks.

var failures: int = 0
var scenario: String = ""


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	scenario = args[0]
	var logs: Array[Array] = []
	for i: int in range(1, args.size()):
		logs.append(_load(args[i]))
	match scenario:
		"jar_rescue":
			_jar_rescue(logs)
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
			if not (e["data"] as Dictionary).has(k) or (e["data"] as Dictionary)[k] != match_data[k]:
				return false
		return true)


func _client_id(events: Array) -> int:
	for e: Dictionary in events:
		if e["name"] == "connected":
			return int(e["data"]["id"])
	return -1


func _jar_rescue(logs: Array[Array]) -> void:
	var host: Array = logs[0]
	var cl: Array = logs[1]
	var cid: int = _client_id(cl)
	check(cid > 1, "client connected with id %d" % cid)
	# Jarring happens on both peers.
	var hj: Array = _ev(host, "jarred", {"id": cid})
	var cj: Array = _ev(cl, "jarred", {"id": cid})
	check(hj.size() == 1 and cj.size() == 1, "client %d jarred once on the host and once on the client (%d/%d)" % [cid, hj.size(), cj.size()])
	check(hj.size() == 1 and String(hj[0]["data"]["pet"]) == "cat", "the Collector's cat is the pet")
	# The client's steering reaches the host and the position is streamed back.
	var hp: Array = _ev(host, "pet_pos", {"id": cid})
	var cp: Array = _ev(cl, "pet_pos", {"id": cid})
	var h_ctrl: Array = hp.filter(func(e: Dictionary) -> bool: return int(e["data"]["state"]) == 1)
	var c_ctrl: Array = cp.filter(func(e: Dictionary) -> bool: return int(e["data"]["state"]) == 1)
	check(h_ctrl.size() >= 2 and c_ctrl.size() >= 2, "pet positions logged on both peers while controlled (%d/%d)" % [h_ctrl.size(), c_ctrl.size()])
	if h_ctrl.size() >= 2:
		var first: Dictionary = h_ctrl[0]["data"]
		var last: Dictionary = h_ctrl[h_ctrl.size() - 1]["data"]
		var d: float = Vector2(float(last["x"]) - float(first["x"]), float(last["z"]) - float(first["z"])).length()
		check(d > 2.0, "the client's input moved the pet on the host (%.1f m)" % d)
		if c_ctrl.size() >= 2:
			var cl_last: Dictionary = c_ctrl[c_ctrl.size() - 1]["data"]
			var off: float = Vector2(float(last["x"]) - float(cl_last["x"]), float(last["z"]) - float(cl_last["z"])).length()
			check(off < 1.5, "the client sees the pet where the host has it (off by %.2f m)" % off)
	check(_ev(host, "pet_ability", {"id": cid, "kind": "swat"}).size() >= 1, "the swat reached the host")
	check(_ev(host, "noise").size() >= 1, "the swat made noise the guards can hear")
	# The host smashes the jar.
	var hf: Array = _ev(host, "freed", {"id": cid})
	var cf: Array = _ev(cl, "freed", {"id": cid})
	check(hf.size() == 1 and cf.size() == 1, "jar opened on both peers (%d/%d)" % [hf.size(), cf.size()])
	if hf.size() == 1:
		check(int(hf[0]["data"]["by"]) == 1 and bool(hf[0]["data"]["shattered"]), "freed by the host, glass shattered")
		if hj.size() == 1:
			check(float(hf[0]["t"]) - float(hj[0]["t"]) > 1.5, "it took more than the 1.5 s smash time since jarring")
	check(_ev(host, "ko_state", {"id": cid, "down": false}).size() >= 1, "the body is revived on the host")
	check(_ev(cl, "ko_state", {"id": cid, "down": false}).size() >= 1, "the client's player is back on its feet")
	# The pet wandered home and is asleep.
	var last_host: Array = hp.slice(hp.size() - 1) if hp.size() > 0 else []
	check(last_host.size() == 1 and int(last_host[0]["data"]["state"]) == 0, "the pet is asleep in its bed at the end")
