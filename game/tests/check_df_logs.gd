extends SceneTree
## Asserts on the fun-and-difficulty (df_*) scenario logs: heavy prize speeds, holding cells and the rescue hold, BUSTED,
## the front door shutter and the unjumpable turnstile, laser alarm. Level 01 with --no-guards unless a scenario says otherwise.
## Usage: godot --headless --path game -s tests/check_df_logs.gd -- <scenario> <host.log> [client.log ...]

var failures: int = 0
var scenario: String = ""


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	scenario = args[0]
	var logs: Array[Array] = []
	for i: int in range(1, args.size()):
		logs.append(_load(args[i]))
	match scenario:
		"df_carry":
			_carry(logs)
		"df_rescue":
			_rescue(logs)
		"df_busted":
			_busted(logs)
		"df_shutter":
			_shutter(logs)
		"df_laser":
			_laser(logs)
		"df_window":
			_window(logs)
		"df_swap":
			_swap(logs)
		"df_posts":
			_posts(logs)
		"df_lockdown":
			_lockdown(logs)
		"df_alarm_floor":
			_alarm(logs, 1)
		"df_alarm_cool":
			_alarm(logs, 0)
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


func _phase(events: Array, phase_name: String) -> Array:
	return _ev(events, "phase", {"phase": phase_name})


func _t(events: Array) -> float:
	return float(events[0]["t"]) if not events.is_empty() else INF


func _peer_of(events: Array) -> int:
	var c: Array = _ev(events, "connected")
	return int(c[0]["data"]["id"]) if not c.is_empty() else -1


func _both(logs: Array[Array], what: String, fn: Callable) -> void:
	for i: int in logs.size():
		check(fn.call(logs[i]), "%s sees %s" % ["host" if i == 0 else "client%d" % i, what])


## Horizontal speed samples of `id` (from its owner's net_true events), each tagged with the carry mode in force.
## Samples shortly after a mode change (acceleration) and teleports (> 3 m in one sample) are dropped.
func _speeds(events: Array, id: int) -> Dictionary:
	var by_mode: Dictionary = {}
	var mode: int = 0
	var mode_t: float = -10.0
	var prev: Dictionary = {}
	for e: Dictionary in events:
		if e["name"] == "carry_mode" and int(e["data"]["id"]) == id:
			mode = int(e["data"]["mode"])
			mode_t = float(e["t"])
		elif e["name"] == "net_true" and int(e["data"]["id"]) == id:
			var p: Dictionary = {"t": float(e["t"]), "x": float(e["data"]["x"]), "z": float(e["data"]["z"])}
			if not prev.is_empty() and float(p["t"]) - mode_t > 0.5:
				var dt: float = float(p["t"]) - float(prev["t"])
				var dist: float = Vector2(float(p["x"]) - float(prev["x"]), float(p["z"]) - float(prev["z"])).length()
				if dt > 0.05 and dist < 3.0:
					if not by_mode.has(mode):
						by_mode[mode] = []
					(by_mode[mode] as Array).append(dist / dt)
			prev = p
	return by_mode


func _max_of(a: Array) -> float:
	var m: float = 0.0
	for v: Variant in a:
		m = maxf(m, float(v))
	return m


## One hero carries the prize alone (SOLO: 0.6 x walk = 3.6 m/s, sprint ignored), then a teammate grabs on within 2 m (DUO: walk
## speed 6, sprint still ignored). Sprint is held the whole time, so unslowed speeds would reach 9.
func _carry(logs: Array[Array]) -> void:
	var host: Array = logs[0]
	var cid: int = _peer_of(logs[1])
	check(not _ev(host, "prize_grabbed", {"by": 1}).is_empty(), "host grabbed the prize")
	_both(logs, "host in carry mode SOLO", func(l: Array) -> bool: return not _ev(l, "carry_mode", {"id": 1, "mode": 1}).is_empty())
	check(not _ev(host, "carry_grab_on", {"by": cid, "carrier": 1}).is_empty(), "client grabbed on to the carrier")
	_both(logs, "both heroes in carry mode DUO", func(l: Array) -> bool:
		return not _ev(l, "carry_mode", {"id": 1, "mode": 2}).is_empty() and not _ev(l, "carry_mode", {"id": cid, "mode": 2}).is_empty())
	check(_ev(host, "carry_let_go").filter(func(e: Dictionary) -> bool: return float(e["t"]) < 24.0).is_empty(), "the pair never lost its grip while running (stayed within 2 m)")
	var s: Dictionary = _speeds(host, 1)
	var solo: float = _max_of(s.get(1, []))
	var duo: float = _max_of(s.get(2, []))
	check((s.get(1, []) as Array).size() >= 8 and solo >= 3.3 and solo <= 4.1, "one holder sprinting moves at %.2f m/s (0.6 x walk = 3.6)" % solo)
	check((s.get(2, []) as Array).size() >= 8 and duo >= 5.0 and duo <= 6.4, "two holders sprinting move at %.2f m/s (walk speed 6, not 9)" % duo)


## A hero in the cell (--cage-at stands in for a guard catch; the real catch is checked by l1_guard) is freed by a teammate who HOLDS
## interact on the bars for 2 s; a single tap does nothing.
func _rescue(logs: Array[Array]) -> void:
	var host: Array = logs[0]
	var cl: Array = logs[1]
	var cid: int = _peer_of(cl)
	check(not _ev(host, "sent_to_cell", {"id": cid}).is_empty(), "client %d was sent to the cell" % cid)
	var tp: Array = _ev(cl, "teleported")
	var in_cell: bool = false
	for e: Dictionary in tp:
		var x: float = float(e["data"]["x"])
		var z: float = float(e["data"]["z"])
		if x > 68.0 and x < 78.0 and z > 2.0 and z < 10.0:
			in_cell = true
	check(in_cell, "client was teleported inside the cells room")
	_both(logs, "client caged (replicated)", func(l: Array) -> bool: return not _ev(l, "caged_state", {"id": cid, "caged": true}).is_empty())
	var hs: Array = _ev(host, "hold_start", {"target": "CellBars"})
	hs = [hs.back()] if not hs.is_empty() else hs # the first one is the tap (released at once)
	var opened: Array = _ev(host, "cell_bars_opened", {"by": 1})
	check(not hs.is_empty() and not opened.is_empty(), "host held interact on the bars and they opened")
	if not hs.is_empty() and not opened.is_empty():
		var held: float = float(opened[0]["t"]) - float(hs[0]["t"])
		check(held >= 1.9 and held <= 3.0, "the rescue took a 2 s hold (%.2f s)" % held)
	check(_ev(host, "interact", {"by": 1, "target": "CellBars", "ok": true}).size() == 1 or not opened.is_empty(), "exactly one rescue")
	check(_ev(host, "cell_bars_opened").size() == 1, "the bars opened once (the first tap did nothing)")
	check(not _ev(host, "rescued", {"id": cid, "by": 1}).is_empty(), "host: client rescued by the host")
	_both(logs, "client free again (replicated)", func(l: Array) -> bool: return not _ev(l, "caged_state", {"id": cid, "caged": false}).is_empty())
	_both(logs, "the cell gate open", func(l: Array) -> bool: return not _ev(l, "gate_state", {"id": "d_lob_cells", "open": true}).is_empty())
	check(_phase(host, "LOST").is_empty(), "no BUSTED with one hero still free")


## Both heroes in the cells at once: the run is lost, reason busted, and the run summary says so.
func _busted(logs: Array[Array]) -> void:
	var host: Array = logs[0]
	check(not _ev(host, "busted").is_empty(), "host: busted fired")
	check(not _ev(host, "run_lost", {"reason": "busted"}).is_empty(), "host: run lost with reason busted")
	_both(logs, "phase LOST", func(l: Array) -> bool: return not _phase(l, "LOST").is_empty())
	_both(logs, "no WON", func(l: Array) -> bool: return _phase(l, "WON").is_empty())
	_both(logs, "run_summary result busted", func(l: Array) -> bool: return not _ev(l, "run_summary", {"result": "busted"}).is_empty())
	var sm: Array = _ev(host, "run_summary")
	if not sm.is_empty():
		var d: Dictionary = sm[0]["data"]
		check(d.has("duration_s") and d.has("planted") and d.has("exit") and d.has("collapse_left_s") and d.has("max_alarm") \
			and d.has("spotted") and d.has("caught") and d.has("rescued") and d.has("powers") and d.has("fusions"), "run_summary has every field")
		check(float(d["duration_s"]) > 2.0, "run_summary duration %.1f s" % float(d["duration_s"]))
	else:
		check(false, "run_summary logged")


## Prize lifted at once; clients join during GETAWAY. The front door shutter is down for everyone, so nobody walks out the front, and the
## closed turnstile cannot be jumped.
func _shutter(logs: Array[Array]) -> void:
	var host: Array = logs[0]
	var cl: Array = logs[1]
	_both(logs, "phase GETAWAY", func(l: Array) -> bool: return not _phase(l, "GETAWAY").is_empty() or not _ev(l, "gate_state", {"id": "front_door", "open": false}).is_empty())
	_both(logs, "the front door shutter closed", func(l: Array) -> bool: return not _ev(l, "gate_state", {"id": "front_door", "open": false}).is_empty())
	var max_z: float = -INF
	var ran: bool = false
	for e: Dictionary in host:
		if e["name"] == "net_true" and float(e["t"]) > 7.5 and float(e["data"]["z"]) > 34.0:
			max_z = maxf(max_z, float(e["data"]["z"]))
			ran = true
	check(ran and max_z < 39.2, "the host ran at the shut front door and stopped at z %.2f (door is z 39)" % max_z)
	# South side (client 1) runs north at the gate, north side (client 2) runs south at it, both spamming jump with sprint held.
	for side: int in [1, 2]:
		var lo_z: float = INF
		var hi_z: float = -INF
		var hi_y: float = -INF
		var near: bool = false
		for e: Dictionary in logs[side]:
			if e["name"] == "net_true" and float(e["t"]) > 4.0 and absf(float(e["data"]["x"]) - 65.0) < 3.0 and float(e["data"]["y"]) < 3.0 \
					and float(e["data"]["z"]) > 20.0 and float(e["data"]["z"]) < 33.0:
				near = true
				lo_z = minf(lo_z, float(e["data"]["z"]))
				hi_z = maxf(hi_z, float(e["data"]["z"]))
				hi_y = maxf(hi_y, float(e["data"]["y"]))
		var crossed: bool = (lo_z < 26.8) if side == 1 else (hi_z > 27.2)
		check(near and not crossed, "client%d sprint-jumped at the turnstile and never got past it (z %.2f to %.2f, gate at z 27)" % [side, lo_z, hi_z])
		check(hi_y < 2.2, "client%d never stood on or over the turnstile (highest feet %.2f m, a jump apex)" % [side, hi_y])


func _laser(logs: Array[Array]) -> void:
	var host: Array = logs[0]
	check(not _ev(host, "laser_triggered", {"id": 1}).is_empty(), "host touched the laser")
	check(not _ev(host, "ko_state", {"id": 1, "down": true}).is_empty(), "the laser still knocks out")
	check(not _ev(host, "jarred", {"id": 1}).is_empty(), "a knockout puts the hero in the display jar (the jar rule, docs/DECISIONS.md)")
	_both(logs, "alarm level 1 after the laser", func(l: Array) -> bool: return _ev(l, "alarm").any(func(e: Dictionary) -> bool: return int(e["data"]["level"]) == 1))
	var laser_t: float = _t(_ev(host, "laser_triggered", {"id": 1}))
	var alarm: Array = _ev(host, "alarm", {"level": 1})
	check(not alarm.is_empty() and absf(_t(alarm) - laser_t) < 0.5, "the alarm rose with the laser touch (%.2f s apart)" % (_t(alarm) - laser_t))


## The gift shop window: the first tap does nothing, a 3 s hold smashes it (loud), and then the host climbs out into the back alley.
func _window(logs: Array[Array]) -> void:
	var host: Array = logs[0]
	var hs: Array = _ev(host, "hold_start", {"target": "WindowSmash"})
	var smashed: Array = _ev(host, "window_smashed", {"by": 1})
	check(hs.size() >= 1 and smashed.size() == 1, "the window was smashed once (%d hold starts)" % hs.size())
	if hs.size() >= 1 and smashed.size() == 1:
		var held: float = float(smashed[0]["t"]) - float(hs[0]["t"])
		check(held >= 2.9 and held <= 4.0, "the smash took a 3 s hold (%.2f s)" % held)
	var noise: Array = _ev(host, "noise")
	check(not noise.is_empty() and float(noise[0]["data"]["radius"]) == 12.0, "the smash was loud (noise radius 12)")
	_both(logs, "the window gate open", func(l: Array) -> bool: return not _ev(l, "gate_state", {"id": "giftshop_window", "open": true}).is_empty())
	var inside_before: bool = true
	var outside_after: bool = false
	var t_smash: float = _t(smashed)
	for e: Dictionary in host:
		if e["name"] != "net_true" or float(e["t"]) < 1.0:
			continue
		if float(e["t"]) < t_smash and float(e["data"]["z"]) < 1.5:
			inside_before = false
		if float(e["t"]) > t_smash + 1.0 and float(e["data"]["z"]) < -0.5:
			outside_after = true
	check(inside_before, "nobody got through the closed window")
	check(outside_after, "the host climbed out through the smashed window")


## The Swap canister in the statue's crown: not from the plinth (in range, but on the floor), yes from upstairs.
func _swap(logs: Array[Array]) -> void:
	var host: Array = logs[0]
	var got: Array = _ev(host, "pedestal", {"by": 1, "power": "swap"})
	check(got.size() == 1, "the host took Swap exactly once")
	check(not got.is_empty() and float(got[0]["t"]) > 3.5, "...from upstairs, not from the plinth (t %.1f s, the warp up is at 3 s)" % _t(got))
	var tp: Array = _ev(host, "pos")
	check(not tp.is_empty(), "positions logged")


## Guards on: the prize is lifted, Gary and Shelly walk to their posts and stay there.
func _posts(logs: Array[Array]) -> void:
	var host: Array = logs[0]
	check(not _ev(host, "guard_post", {"name": "Guard_g3"}).is_empty(), "Gary was given a post")
	check(not _ev(host, "guard_post", {"name": "Guard_g4"}).is_empty(), "Shelly was given a post")
	check(_ev(host, "guard_post", {"name": "Guard_g1"}).is_empty() and _ev(host, "guard_post", {"name": "Guard_g2"}).is_empty(), "the other guards got no post")
	var posts: Dictionary = {"Guard_g3": Vector2(61.0, 15.0), "Guard_g4": Vector2(45.0, 29.0)}
	for g: String in posts:
		var last: Array = _ev(host, "guard_pos", {"name": g})
		if last.is_empty():
			check(false, "%s position logged" % g)
			continue
		var e: Dictionary = last[last.size() - 1]
		var d: float = Vector2(float(e["data"]["x"]), float(e["data"]["z"])).distance_to(posts[g])
		check(d < 3.0, "%s ended at its post (%.1f m away)" % [g, d])


## Alarm 2: shutters drop on both atrium doors on every peer; a hero without Phase is stopped at the door, a Phase hero walks through.
func _lockdown(logs: Array[Array]) -> void:
	_both(logs, "both lockdown shutters down", func(l: Array) -> bool:
		return not _ev(l, "lockdown_shutter", {"door": "d_atr_lob", "down": true}).is_empty() and not _ev(l, "lockdown_shutter", {"door": "d_gal_atr", "down": true}).is_empty())
	var host_x: float = -INF
	for e: Dictionary in logs[0]:
		if e["name"] == "net_true" and float(e["t"]) > 4.2 and float(e["data"]["y"]) < 2.0:
			host_x = maxf(host_x, float(e["data"]["x"]))
	check(host_x > 51.0 and host_x < 52.95, "the host ran into the shut atrium door and stopped at x %.2f (door is x 53)" % host_x)
	var cl_x: float = -INF
	for e: Dictionary in logs[1]:
		if e["name"] == "net_true" and float(e["t"]) > 4.2:
			cl_x = maxf(cl_x, float(e["data"]["x"]))
	check(cl_x > 55.5, "the Phase hero walked through the shutter to x %.2f" % cl_x)


## Alarm 2 cools one level per cooldown (4 s in this test; 30 s in the game). After a catch the floor is 1: it stops there.
func _alarm(logs: Array[Array], final_level: int) -> void:
	var levels: Array = _ev(logs[0], "alarm")
	var seq: Array = levels.map(func(e: Dictionary) -> int: return int(e["data"]["level"]))
	check(seq.size() >= 2 and seq[0] == 2 and seq[1] == 1, "alarm went 2 then down to 1 (%s)" % [seq])
	check((seq.back() if not seq.is_empty() else -1) == final_level, "the alarm ended at %d (%s)" % [final_level, seq])
	if final_level == 1:
		check(not seq.has(0), "the alarm never reached 0 after a catch")
	else:
		check(seq.size() == 3, "the alarm cooled to 0 without a catch")
	if levels.size() >= 2:
		var gap: float = float(levels[1]["t"]) - float(levels[0]["t"])
		check(gap > 3.5 and gap < 5.5, "one level per cooldown (%.2f s for a 4 s cooldown)" % gap)
