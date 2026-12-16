extends SceneTree
## Asserts on the moment-framing scenarios (`mo_*`). Usage: -s tests/check_mo_logs.gd -- <scenario> <host.log> <client.log>...
## Every peer must show the same card (no RPC: each derives it from replicated state), once.

var failures: int = 0
var scenario: String = ""


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	scenario = args[0]
	var logs: Array[Array] = []
	for i: int in range(1, args.size()):
		logs.append(_load(args[i]))
	match scenario:
		"mo_fusion":
			_fusion(logs)
		"mo_fail":
			_fail(logs)
		"mo_level":
			_level(logs)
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


func _moments(log_: Array, id: String) -> Array:
	return log_.filter(func(e: Dictionary) -> bool: return e["name"] == "moment_shown" and e["data"].get("id", "") == id)


func _both(logs: Array[Array], id: String, what: String) -> void:
	for i: int in logs.size():
		var m: Array = _moments(logs[i], id)
		check(m.size() == 1, "%s: peer %d showed exactly one '%s' card (%d)" % [what, i, id, m.size()])


func _fusion(logs: Array[Array]) -> void:
	_both(logs, "fusion", "Grow + Phase high-five")
	var m: Array = _moments(logs[0], "fusion")
	if not m.is_empty():
		var d: Dictionary = m[0]["data"]
		check(d["title"] == "SLAP!" and "ELEVATOR" in String(d["sub"]) and "Host" in String(d["sub"]) and "Client1" in String(d["sub"]), "card names both players and the fusion: %s" % d["sub"])
	var a: Array = _moments(logs[0], "fusion")
	var b: Array = _moments(logs[1], "fusion")
	if not a.is_empty() and not b.is_empty():
		check(a[0]["data"]["sub"] == b[0]["data"]["sub"], "host and client show the same text")


func _fail(logs: Array[Array]) -> void:
	# The bots keep slapping, so the fail repeats after the retry cooldown: at least one card, and every peer shows the same number.
	var n0: int = _moments(logs[0], "fusion_fail").size()
	check(n0 >= 1, "Grow + Grow high-five: the host showed an OOPS card (%d)" % n0)
	check(_moments(logs[1], "fusion_fail").size() == n0, "the client showed the same number of cards")
	var m: Array = _moments(logs[1], "fusion_fail")
	if not m.is_empty():
		var s: String = String(m[0]["data"]["sub"])
		check("Host" in s and "Client1" in s, "card names both flopped players: %s" % s)
	for l: Array in logs:
		check(_moments(l, "fusion").is_empty(), "no success card on a failed high-five")


func _level(logs: Array[Array]) -> void:
	_both(logs, "vault", "vault lifted")
	_both(logs, "planted", "planted exit used")
	for i: int in logs.size():
		var v: Array = _moments(logs[i], "vault")
		var p: Array = _moments(logs[i], "planted")
		if not v.is_empty() and not p.is_empty():
			check(float(v[0]["t"]) < float(p[0]["t"]), "peer %d: vault card before the planted card" % i)
			check(v[0]["data"]["title"] == "THE SNOW GLOBE!", "peer %d: level 01 vault card" % i)
