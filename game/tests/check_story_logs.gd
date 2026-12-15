extends SceneTree
## Asserts on the level 01 story-layer scenarios (st_*): every peer must see the same story moments the host decided.
## Usage: godot --headless --path game -s tests/check_story_logs.gd -- <scenario> <host.log> [client.log ...]

var failures: int = 0
var scenario: String = ""


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	scenario = args[0]
	var logs: Array[Array] = []
	for i: int in range(1, args.size()):
		logs.append(_load(args[i]))
	match scenario:
		"st_full":
			_st_full(logs)
		"st_beats":
			_st_beats(logs)
		"st_guard":
			_st_guard(logs)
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


func _all(logs: Array[Array], what: String, fn: Callable) -> void:
	for i: int in logs.size():
		check(fn.call(logs[i]), "%s sees %s" % ["host" if i == 0 else "client%d" % i, what])


func _beat(logs: Array[Array], id: String, variant: String = "lines") -> void:
	_all(logs, "beat %s (%s)" % [id, variant], func(l: Array) -> bool: return _ev(l, "story_beat", {"id": id, "variant": variant}).size() == 1)


func _peer_of(events: Array) -> int:
	var c: Array = _ev(events, "connected")
	return int(c[0]["data"]["id"]) if not c.is_empty() else -1


## 4 peers, the whole loop: briefing, car planted (truck jingle), lair entered, a launch in front of the statue,
## the busker tipped, vault opened, prize grabbed, statue ramp + plush wave in a 10 s collapse, escape, front page.
func _st_full(logs: Array[Array]) -> void:
	check(logs.size() == 4, "4 logs")
	_all(logs, "the briefing", func(l: Array) -> bool: return not _ev(l, "story_briefing", {"lines": 8}).is_empty())
	_all(logs, "Auntie Static's first briefing caption", func(l: Array) -> bool:
		return not _ev(l, "caption", {"speaker": "static", "text": "Morning, capes. Well. Ex-capes. Sit down, the dryers are warm."}).is_empty())
	_beat(logs, "truck_jingle")
	_beat(logs, "no_launching")
	_beat(logs, "statue_ramp")
	_beat(logs, "plush_wave")
	for key: String in ["lair_entered", "vault_open", "prize_grabbed"]:
		_all(logs, "intercom %s once" % key, func(l: Array) -> bool: return _ev(l, "story_intercom", {"key": key}).size() == 1)
	var tipper: int = _peer_of(logs[2])
	_all(logs, "the busker tipped by client2 (%d)" % tipper, func(l: Array) -> bool: return not _ev(l, "story_mime", {"by": tipper, "first": true}).is_empty())
	_all(logs, "the second tip is a repeat", func(l: Array) -> bool: return not _ev(l, "story_mime", {"first": false}).is_empty())
	_all(logs, "a won debrief", func(l: Array) -> bool: return not _ev(l, "story_debrief", {"won": true}).is_empty())
	var heads: Array = logs.map(func(l: Array) -> String:
		var d: Array = _ev(l, "story_debrief")
		return str(d[0]["data"]["headline"]) if not d.is_empty() else "")
	check(heads.all(func(h: String) -> bool: return h != "" and h == heads[0]), "every peer prints the same headline: %s" % heads[0])
	check(heads[0] == "STATUE OF LOCAL VILLAIN USED AS RAMP", "the statue ramp leads this run's front page (got %s)" % heads[0])
	var host: Array = logs[0]
	var t_get: Array = _ev(host, "phase", {"phase": "GETAWAY"})
	var t_statue: Array = _ev(host, "story_beat", {"id": "statue_ramp"})
	if not t_get.is_empty() and not t_statue.is_empty():
		var dt: float = float(t_statue[0]["t"]) - float(t_get[0]["t"])
		check(dt > 5.5 and dt < 8.0, "statue falls at 60/90 of the 10 s collapse (%.2f s)" % dt)


## 2 peers at the vault door: a teleport into the closed door (= a Swap arrival) bonks; the host grows in the doorway;
## the remaining beats are fired by --story-beats and must replicate with their lines.
func _st_beats(logs: Array[Array]) -> void:
	_beat(logs, "swap_bonk")
	_beat(logs, "grown_stuck")
	for id: String in ["turnstile_bump", "mo_donut", "phase_drop", "plaques"]:
		_beat(logs, id)
	_all(logs, "no beat fired twice", func(l: Array) -> bool:
		var ids: Array = _ev(l, "story_beat").map(func(e: Dictionary) -> String: return str(e["data"]["id"]))
		for id: Variant in ids:
			if ids.count(id) > 1:
				return false
		return true)


## Guards on: Doorman Dale catches the client, and The Collector starts his Monologue on every peer.
func _st_guard(logs: Array[Array]) -> void:
	var cid: int = _peer_of(logs[1])
	check(not _ev(logs[0], "guard_caught", {"id": cid}).is_empty(), "a guard caught client %d" % cid)
	_all(logs, "the Monologue opener and line 1", func(l: Array) -> bool: return not _ev(l, "story_monologue", {"opener": 0, "line": 0}).is_empty())
	_all(logs, "the Monologue as a Collector caption", func(l: Array) -> bool:
		return not _ev(l, "caption", {"speaker": "collector", "text": "It began when I was six. My mother threw away my sticker collection."}).is_empty())
	_all(logs, "guard barks as subtitles (alarm intercom)", func(l: Array) -> bool: return not _ev(l, "story_intercom", {"key": "alarm_1"}).is_empty() or not _ev(l, "story_intercom", {"key": "alarm_2"}).is_empty())
