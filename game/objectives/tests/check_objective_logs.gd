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
		"ob_l0_jog":
			_ob_l0_jog(logs)
		"ob_l0_jog_rescue":
			_ob_l0_jog_rescue(logs)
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


func _steps(events: Array) -> Dictionary:
	var out: Dictionary = {}
	for e: Dictionary in events:
		if e["name"] == "tutorial_step":
			out[str(e["data"]["id"])] = float(e["t"])
	return out


## A bot that only follows the primary objective's waypoint and the hint chip finishes Orientation Day.
func _ob_l0(logs: Array[Array]) -> void:
	var host: Array = logs[0]
	var steps: Dictionary = _steps(host)
	var order: Array = ["walk", "jump", "sprint", "badge", "sneak", "sample_vent", "fusion", "mug_getaway"]
	for id: String in order:
		check(steps.has(id), "step %s done by following the objective" % id)
	var texts: Array = _texts(host)
	print("  primaries: %s" % str(texts))
	check(texts.size() >= 8 and texts[0] == "Reach the STAFF door", "first objective is 'Reach the STAFF door' (t=%.1f s)" % (_primaries(host)[0]["t"] if not texts.is_empty() else -1.0))
	check(steps.has("walk") and float(steps["walk"]) < 60.0, "first objective reached in under 60 s (%.1f s)" % float(steps.get("walk", -1.0)))
	check(steps.has("mug_getaway") and float(steps["mug_getaway"]) < 360.0, "orientation finished in under 6 min (%.1f s)" % float(steps.get("mug_getaway", -1.0)))
	var all_have_target: bool = true
	for p: Dictionary in _primaries(host):
		if p["text"] != "Orientation complete!" and p["target"] == "":
			all_have_target = false
	check(all_have_target, "every objective line has a waypoint target")
	check(not host.filter(func(e: Dictionary) -> bool: return e["name"] == "extracted").is_empty(), "left with the Mug")
	check(host.filter(func(e: Dictionary) -> bool: return e["name"] == "boom_bonk").is_empty(), "a real sprint beats the boom gate first time (no bonks)")
	check(host.any(func(e: Dictionary) -> bool: return e["name"] == "objective" and e["data"]["primary"] == "Sprint through the boom gate"), "the sprint goal line was shown")
	_boom_waits_for_sprint_goal(host)
	var hints: Array = host.filter(func(e: Dictionary) -> bool: return e["name"] == "objective_hint").map(func(e: Dictionary) -> String: return str(e["data"]["action"]))
	for a: String in ["sprint", "jump", "interact", "crouch", "high_five"]:
		check(hints.has(a), "a '%s' hint chip was shown" % a)
	check(not hints.has("power_3"), "no more than the taught keys appear in chips")


## The boom gate's open window starts only after the sprint goal has been on screen >= 2 s (host log).
func _boom_waits_for_sprint_goal(host: Array) -> void:
	var goal_t: float = -1.0
	var seen_t: float = -1.0
	var open_t: float = -1.0
	for e: Dictionary in host:
		if e["name"] == "objective" and e["data"].get("primary", "") == "Sprint through the boom gate" and goal_t < 0.0:
			goal_t = float(e["t"])
		elif e["name"] == "sprint_goal_seen" and seen_t < 0.0:
			seen_t = float(e["t"])
		elif e["name"] == "boom_open" and open_t < 0.0:
			open_t = float(e["t"])
	check(goal_t >= 0.0 and seen_t >= goal_t + 1.9, "the host heard 'sprint goal seen' >= 2 s after the goal appeared (%.1f -> %.1f)" % [goal_t, seen_t])
	check(open_t >= seen_t and seen_t >= 0.0, "the boom gate opened only after that report (%.1f >= %.1f)" % [open_t, seen_t])
	check(open_t >= goal_t + 1.9, "the gate window did not start until the goal had been up 2 s (%.1f s after)" % (open_t - goal_t))


## A hero who jogs (ignores the SPRINT chip) is bonked back by the boom gate, gets through on a later try (the gate never
## strands anyone), but the sprint step does NOT count and nothing after it does, until the rescue ladder waives it.
func _ob_l0_jog(logs: Array[Array]) -> void:
	var host: Array = logs[0]
	var bonks: Array = host.filter(func(e: Dictionary) -> bool: return e["name"] == "boom_bonk")
	check(not bonks.is_empty(), "jogging into the boom gate gets you sent back (%d bonk(s))" % bonks.size())
	var steps: Dictionary = _steps(host)
	check(steps.has("walk") and steps.has("jump"), "the jogger did the walk and the jump")
	check(not steps.has("sprint"), "a jog-only hero does not complete the sprint step")
	check(not steps.has("badge"), "nothing after the sprint lesson counts for a jogger")
	var texts: Array = _texts(host)
	check(texts.has("Sprint to the STAFF door"), "the goal still asks for a sprint once the jogger is through the gate (%s)" % str(texts))


## A hero who jogs and then idles gets the rescue ladder: tier 1 at 10 s, tier 3 at 45 s, and the sprint step is waived.
func _ob_l0_jog_rescue(logs: Array[Array]) -> void:
	var host: Array = logs[0]
	var tiers: Array = host.filter(func(e: Dictionary) -> bool: return e["name"] == "objective_rescue").map(func(e: Dictionary) -> int: return int(e["data"]["tier"]))
	check(tiers.has(1) and tiers.has(2) and tiers.has(3), "the rescue ladder climbed tiers 1, 2 and 3 (%s)" % str(tiers))
	check(_steps(host).has("sprint"), "tier 3 waives the sprint step so nobody is stuck")
