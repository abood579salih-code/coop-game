extends SceneTree
## Checks the Orientation Day scenario logs. Usage: godot --headless --path game -s res://levels/level_00/tests/check_l0_logs.gd -- NAME host.log [client.log...]
## Prints PASS/FAIL lines; exits 1 on any failure.

var _fail: int = 0


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var scenario: String = args[0]
	var logs: Array = []
	for i: int in range(1, args.size()):
		logs.append(_read(args[i]))
	match scenario:
		"l0_course":
			_course(logs)
		"l0_doug":
			_doug(logs)
		_:
			_check(false, "unknown scenario " + scenario)
	print(("PASS " if _fail == 0 else "FAIL ") + scenario)
	quit(1 if _fail else 0)


func _read(path: String) -> Array:
	var out: Array = []
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null:
		return out
	while not f.eof_reached():
		var line: String = f.get_line()
		if line.strip_edges() != "":
			var v: Variant = JSON.parse_string(line)
			if v is Dictionary:
				out.append(v)
	return out


func _events(log: Array, name: String) -> Array:
	return log.filter(func(e: Dictionary) -> bool: return e["name"] == name)


func _flag_set(log: Array, id: String) -> bool:
	for e: Dictionary in _events(log, "tut_flag"):
		if e["data"]["id"] == id and e["data"]["value"]:
			return true
	return false


func _check(ok: bool, what: String) -> void:
	print(("  ok   " if ok else "  FAIL ") + what)
	if not ok:
		_fail += 1


func _course(logs: Array) -> void:
	var host: Array = logs[0]
	var steps: Dictionary = {}
	for e: Dictionary in _events(host, "tutorial_step"):
		steps[e["data"]["id"]] = true
	for id: String in ["move", "plant", "jump", "sprint", "quick_chat", "stealth", "split_info", "pickup", "shrink",
			"stretch", "fusion", "doodle", "swap", "grow", "phase", "prize", "getaway"]:
		_check(steps.has(id), "step " + id + " completed")
	var levers: Array = _events(host, "trust_lever")
	_check(levers.size() >= 2 and int(levers[0]["data"]["index"]) != int(levers[0]["data"]["live"]), "wrong lever pulled first")
	_check(_flag_set(host, "pied"), "wrong lever = pie")
	_check(_flag_set(host, "gate:d_trust_lab"), "live lever opens the lab door")
	_check(_flag_set(host, "gate:d_lab_gym"), "vent + handle open the gym door")
	var five: Array = _events(host, "buddy_five")
	_check(not five.is_empty() and five[0]["data"]["ok"], "BUDDY high-five launches the hero")
	_check(_flag_set(host, "gate:d_gym_crafts") and _flag_set(host, "gate:d_gym_heavy"), "buzzer opens crafts and the bay")
	var swaps: Array = _events(host, "swap")
	_check(swaps.size() >= 2 and str(swaps[0]["data"].get("b", "")) == "SimulatedSteve", "swapped with Simulated Steve (in and out)")
	_check(_flag_set(host, "shutter_lifted"), "Grown hero lifted the shutter")
	_check(not _events(host, "extracted").is_empty(), "left with the Mug")
	if logs.size() > 1:
		var client: Array = logs[1]
		_check(_flag_set(client, "gate:front_door"), "client: front door state replicated (late join sync)")
		_check(_flag_set(client, "buzzer"), "client: buzzer replicated")
		var won: bool = false
		for e: Dictionary in _events(client, "phase"):
			won = won or e["data"]["phase"] == "WON"
		_check(won, "client: WON replicated")


func _doug(logs: Array) -> void:
	var host: Array = logs[0]
	_check(not _events(host, "donut_drawn").is_empty(), "donut drawn on the easel")
	_check(_flag_set(host, "doug_away"), "Donut Doug left his post for the donut")
