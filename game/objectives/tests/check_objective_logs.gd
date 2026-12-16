extends SceneTree
## Asserts on objective scenario logs. Usage: godot --headless --path game -s objectives/tests/check_objective_logs.gd -- <scenario> <host.log> [client.log ...]

var failures: int = 0
var scenario: String = ""


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	scenario = args[0]
	var logs: Array[Array] = []
	for i: int in range(1, args.size()):
		logs.append(_load(args[i]))
	match scenario:
		"ob_l1":
			_ob_l1(logs)
		"ob_l0":
			_ob_l0(logs)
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


## The primary lines of one peer's log in order, each {t, text, target}.
func _primaries(events: Array) -> Array:
	var out: Array = []
	for e: Dictionary in events:
		if e["name"] == "objective":
			out.append({"t": float(e["t"]), "text": str(e["data"].get("primary", "")), "target": str(e["data"].get("target", ""))})
	return out


func _texts(events: Array) -> Array:
	return _primaries(events).map(func(p: Dictionary) -> String: return p["text"])


func _index_of_subseq(texts: Array, wanted: Array) -> bool:
	var i: int = 0
	for t: Variant in texts:
		if i < wanted.size() and t == wanted[i]:
			i += 1
	return i == wanted.size()


func _ob_l1(logs: Array[Array]) -> void:
	for i: int in logs.size():
		var who: String = "host" if i == 0 else "client"
		var texts: Array = _texts(logs[i])
		print("  %s primaries: %s" % [who, str(texts)])
		check(not texts.is_empty() and texts[0] == "Plant your getaway", "%s starts with 'Plant your getaway'" % who)
		check(texts.has("Steal the Centerpiece") or texts.has("Open the vault"), "%s reaches a CAPER objective" % who)
		check(texts.has("Get out before the lair comes down") or texts.has("Grab the prize and run"), "%s sees a GETAWAY objective" % who)
		check(texts.back() == "Caper complete!", "%s ends on 'Caper complete!'" % who)
		var phases: Array = []
		for p: Dictionary in _primaries(logs[i]):
			if p["text"] in ["Plant your getaway", "Find a way inside"]:
				phases.append("ride")
			elif p["text"] == "Caper complete!":
				phases.append("won")
			elif p["text"].begins_with("Get out") or p["text"].begins_with("Grab the prize"):
				phases.append("getaway")
			else:
				phases.append("caper")
		var order: Array = []
		for ph: String in phases:
			if order.is_empty() or order.back() != ph:
				order.append(ph)
		check(order.size() >= 4 and order[0] == "ride" and order[order.size() - 1] == "won" and order.find("getaway") > order.find("caper"), "%s phases in order RIDE_IN > CAPER > GETAWAY > WON (%s)" % [who, str(order)])
		var tg: Array = _primaries(logs[i]).filter(func(p: Dictionary) -> bool: return p["text"] == "Plant your getaway")
		check(not tg.is_empty() and tg[0]["target"] != "", "%s: the plant objective has a waypoint target" % who)
	if logs.size() > 1:
		var shared: Callable = func(t: Variant) -> bool: return t in ["Plant your getaway", "Find a way inside", "Steal the Centerpiece", "Get out before the lair comes down", "Caper complete!"]
		var a: Array = _texts(logs[0]).filter(shared)
		var b: Array = _texts(logs[1]).filter(shared)
		check(a == b, "host and client derive the same shared lines locally (%s)" % str(a))


func _ob_l0(_logs: Array[Array]) -> void:
	pass
