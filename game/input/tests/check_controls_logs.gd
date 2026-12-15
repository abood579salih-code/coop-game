extends SceneTree
## Checks a --controls-selftest run. Usage: godot --headless -s res://input/tests/check_controls_logs.gd -- <log>...
## Every peer must see every peer's ping and quick-chat line, and the pause menu must hold input and release it.


var failures: int = 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		failures += 1
	print("%s controls_mp: %s" % ["PASS" if ok else "FAIL", msg])


func _initialize() -> void:
	var logs: Array = []
	for path: String in OS.get_cmdline_user_args():
		logs.append(_load(path))
	var ids: Array = []
	for l: Array in logs:
		var ready: Array = _named(l, "controls_ready")
		check(not ready.is_empty(), "peer %d started the controls layer" % logs.find(l))
		if not ready.is_empty():
			ids.append(int(ready[0]["data"]["id"]))
	for i: int in logs.size():
		var l: Array = logs[i]
		for id: int in ids:
			check(_named(l, "ping").any(func(e: Dictionary) -> bool: return int(e["data"]["by"]) == id), "log %d saw the ping from %d" % [i, id])
			check(_named(l, "quick_chat").any(func(e: Dictionary) -> bool: return int(e["data"]["by"]) == id), "log %d saw the chat line from %d" % [i, id])
		var pause: Array = _named(l, "selftest_pause")
		check(not pause.is_empty() and bool(pause[0]["data"]["blocked"]) and bool(pause[0]["data"]["move_zero"]), "log %d: pause holds input" % i)
		var resume: Array = _named(l, "selftest_resume")
		check(not resume.is_empty() and not bool(resume[0]["data"]["blocked"]), "log %d: resume releases input" % i)
		if not resume.is_empty():
			check(int(resume[0]["data"]["markers"]) == ids.size(), "log %d: one ping marker per player (%s)" % [i, resume[0]["data"]["markers"]])
	quit(1 if failures > 0 else 0)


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
	return events.filter(func(e: Dictionary) -> bool: return e.get("name", "") == event_name)
