extends SceneTree
## Asserts on the slice-level (sl_*) and level 01 (l1_*) multiplayer scenario logs. Usage: godot --headless --path game -s tests/check_sl_logs.gd -- <scenario> <host.log> [client.log ...]

var failures: int = 0
var scenario: String = ""


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	scenario = args[0]
	var logs: Array[Array] = []
	for i: int in range(1, args.size()):
		logs.append(_load(args[i]))
	match scenario:
		"sl_zip":
			_sl_zip(logs)
		"sl_timeout":
			_sl_timeout(logs)
		"sl_guard":
			_sl_guard(logs)
		"sl_car":
			_sl_car(logs)
		"l1_full":
			_l1_full(logs)
		"l1_guard":
			_l1_guard(logs)
		"l1_softlock":
			_l1_softlock(logs)
		"l1_doors":
			_l1_doors(logs)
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


func _sl_zip(logs: Array[Array]) -> void:
	var host: Array = logs[0]
	var cid: int = _peer_of(logs[1])
	check(not _ev(host, "escape_planted", {"kind": "zipline", "by": cid}).is_empty(), "host planted the zipline for client %d" % cid)
	_both(logs, "zipline planted (replicated)", func(l: Array) -> bool: return not _ev(l, "escape_state", {"planted": "zipline"}).is_empty())
	_both(logs, "phase CAPER", func(l: Array) -> bool: return not _phase(l, "CAPER").is_empty())
	_both(logs, "phase GETAWAY", func(l: Array) -> bool: return not _phase(l, "GETAWAY").is_empty())
	_both(logs, "prize carried by host", func(l: Array) -> bool: return not _ev(l, "prize_state", {"carrier": 1}).is_empty())
	_both(logs, "phase WON after GETAWAY", func(l: Array) -> bool: return _t(_phase(l, "WON")) > _t(_phase(l, "GETAWAY")) and not _phase(l, "WON").is_empty())
	_both(logs, "no LOST", func(l: Array) -> bool: return _phase(l, "LOST").is_empty())
	check(not _ev(host, "ride_arrived", {"kind": "zipline", "id": 1}).is_empty(), "host finished the zipline ride")
	check(not _ev(host, "extracted").is_empty(), "host logged extraction")


func _sl_timeout(logs: Array[Array]) -> void:
	var host: Array = logs[0]
	check(not _phase(host, "CAPER").is_empty(), "host saw CAPER")
	_both(logs, "phase GETAWAY", func(l: Array) -> bool: return not _phase(l, "GETAWAY").is_empty())
	_both(logs, "phase LOST after GETAWAY", func(l: Array) -> bool: return not _phase(l, "LOST").is_empty() and _t(_phase(l, "LOST")) > _t(_phase(l, "GETAWAY")))
	_both(logs, "no WON", func(l: Array) -> bool: return _phase(l, "WON").is_empty())
	_both(logs, "a collapsing floor section", func(l: Array) -> bool: return not _ev(l, "collapse_section").is_empty())
	check(not _ev(host, "collapse_expired").is_empty(), "host logged the timer expiring")
	check(_ev(host, "escape_state").is_empty(), "nothing was planted")
	var lost: float = _t(_phase(host, "LOST"))
	var started: float = _t(_ev(host, "collapse_started"))
	check(lost - started > 5.5 and lost - started < 7.5, "LOST came ~6 s (--collapse-seconds) after the collapse started (%.1f s)" % (lost - started))


func _sl_guard(logs: Array[Array]) -> void:
	var host: Array = logs[0]
	var cid: int = _peer_of(logs[1])
	check(not _ev(host, "guard_spotted").is_empty(), "host: a guard spotted a hero")
	check(not _ev(host, "guard_caught", {"id": cid}).is_empty(), "host: guard caught client %d" % cid)
	_both(logs, "client %d knocked out" % cid, func(l: Array) -> bool: return not _ev(l, "ko_state", {"id": cid, "down": true}).is_empty())
	_both(logs, "alarm level >= 1", func(l: Array) -> bool: return _ev(l, "alarm").any(func(e: Dictionary) -> bool: return int(e["data"]["level"]) >= 1))
	var pos: Array = _ev(logs[1], "guard_pos", {"name": "Guard_corridor"})
	var lo: float = INF
	var hi: float = -INF
	for e: Dictionary in pos:
		lo = minf(lo, float(e["data"]["x"]))
		hi = maxf(hi, float(e["data"]["x"]))
	var moved: float = hi - lo if not pos.is_empty() else 0.0
	check(moved > 3.0, "client sees the guard's replicated transform move (%.1f m)" % moved)


func _sl_car(logs: Array[Array]) -> void:
	var host: Array = logs[0]
	var cl: Array = logs[1]
	var cid: int = _peer_of(cl)
	check(not _ev(host, "interact", {"by": cid, "target": "SpotCar", "ok": true}).is_empty(), "host accepted the client's walk-up interact on the car spot")
	var plant_t: float = _t(_ev(cl, "escape_state", {"planted": "car"}))
	var first_warp: float = _t(_ev(cl, "test_warp"))
	check(plant_t < first_warp, "the car was planted by really walking (planted at %.1f s, first test warp at %.1f s)" % [plant_t, first_warp])
	_both(logs, "car planted (replicated)", func(l: Array) -> bool: return not _ev(l, "escape_state", {"planted": "car"}).is_empty())
	_both(logs, "phase CAPER", func(l: Array) -> bool: return not _phase(l, "CAPER").is_empty())
	_both(logs, "phase GETAWAY", func(l: Array) -> bool: return not _phase(l, "GETAWAY").is_empty())
	_both(logs, "phase WON", func(l: Array) -> bool: return not _phase(l, "WON").is_empty())
	_both(logs, "no LOST", func(l: Array) -> bool: return _phase(l, "LOST").is_empty())
	check(not _ev(cl, "ride_arrived", {"kind": "car", "id": cid}).is_empty(), "client was driven to extraction")


## Level 01, 2 peers: client grabs the street canister (Doodle) and plants the car; host opens the vault with the keypad,
## takes Grow, lifts the Centerpiece and reaches the planted car exit.
func _l1_full(logs: Array[Array]) -> void:
	var host: Array = logs[0]
	var cl: Array = logs[1]
	var cid: int = _peer_of(cl)
	_both(logs, "the street Big Guy suit placed once at (41, 51.5)", func(l: Array) -> bool: return _ev(l, "suit_placed", {"x": 41.0, "z": 51.5}).size() == 1)
	check(not _ev(host, "interact", {"by": cid, "target": "Canister_doodle", "ok": true}).is_empty(), "host accepted the client's street canister pickup")
	check(not _ev(host, "pedestal", {"by": cid, "power": "doodle"}).is_empty(), "client was given Doodle")
	check(not _ev(host, "escape_planted", {"kind": "car", "by": cid}).is_empty(), "client planted the getaway car")
	_both(logs, "car planted (replicated)", func(l: Array) -> bool: return not _ev(l, "escape_state", {"planted": "car"}).is_empty())
	check(not _ev(host, "gate_switch", {"gate": "vault_door", "by": 1}).is_empty(), "host opened the vault door with the keypad")
	check(not _ev(host, "pedestal", {"by": 1, "power": "grow"}).is_empty(), "host took Grow from the vault")
	_both(logs, "phase CAPER", func(l: Array) -> bool: return not _phase(l, "CAPER").is_empty())
	_both(logs, "prize carried by host", func(l: Array) -> bool: return not _ev(l, "prize_state", {"carrier": 1}).is_empty())
	_both(logs, "phase GETAWAY", func(l: Array) -> bool: return not _phase(l, "GETAWAY").is_empty())
	_both(logs, "phase WON after GETAWAY", func(l: Array) -> bool: return not _phase(l, "WON").is_empty() and _t(_phase(l, "WON")) > _t(_phase(l, "GETAWAY")))
	_both(logs, "no LOST", func(l: Array) -> bool: return _phase(l, "LOST").is_empty())
	check(not _ev(host, "extracted", {"by": 1, "escape": "getaway_car"}).is_empty(), "host extracted through the car exit")
	check(not _ev(host, "collapse_started", {"seconds": 48}).is_empty(), "collapse started with level 01's 48 s (difficulty.collapse_seconds)")


## Level 01 with guards: Doorman Dale (static, faces the street) catches a client standing in front of the door;
## the client sees a patrolling guard (Gary) move through replicated snapshots.
func _l1_guard(logs: Array[Array]) -> void:
	var host: Array = logs[0]
	var cid: int = _peer_of(logs[1])
	check(not _ev(host, "guard_spotted", {"id": cid}).is_empty(), "host: a guard spotted client %d" % cid)
	check(not _ev(host, "guard_caught", {"id": cid}).is_empty(), "host: a guard caught client %d" % cid)
	check(not _ev(host, "sent_to_cell", {"id": cid}).is_empty(), "host: client %d was sent to the holding cell" % cid)
	# THE MONOLOGUE runs between the catch and the cell (Insomniac villains refuse it and go straight to the cell).
	var insomniac: bool = _ev(host, "traits_rolled").any(func(e: Dictionary) -> bool: return (e["data"]["traits"] as Array).has("insomniac"))
	var ended: Array = _ev(host, "monologue_ended", {"id": cid})
	check(not ended.is_empty() and str(ended[0]["data"]["reason"]) == ("refused" if insomniac else "patience"), "host: the Monologue ended by %s before the cell" % ("refusal (Insomniac)" if insomniac else "patience running out"))
	check(insomniac or not _ev(host, "monologue_started", {"id": cid}).is_empty(), "host: a Monologue started for the caught client")
	_both(logs, "client %d caged (replicated)" % cid, func(l: Array) -> bool: return not _ev(l, "caged_state", {"id": cid, "caged": true}).is_empty())
	check(_ev(host, "ko_state", {"id": cid, "down": true}).is_empty(), "host: the catch no longer knocks the client out in place")
	_both(logs, "alarm level >= 1", func(l: Array) -> bool: return _ev(l, "alarm").any(func(e: Dictionary) -> bool: return int(e["data"]["level"]) >= 1))
	var pos: Array = _ev(logs[1], "guard_pos", {"name": "Guard_g3"})
	var lo: Vector2 = Vector2(INF, INF)
	var hi: Vector2 = Vector2(-INF, -INF)
	for e: Dictionary in pos:
		var v: Vector2 = Vector2(float(e["data"]["x"]), float(e["data"]["z"]))
		lo = lo.min(v)
		hi = hi.max(v)
	check(not pos.is_empty() and (hi - lo).length() > 3.0, "client sees Gary's replicated position move (%.1f m)" % ((hi - lo).length() if not pos.is_empty() else 0.0))


## l1_softlock: warped onto the mezzanine plant at [47.3, 7.1, 36.6], the host walks south (into the old pot/wall wedge) and lets go of the stick.
## The pot sat 0.78 m from the south wall, narrower than the 0.8 m capsule, so the player was lifted onto the rim and stuck 0.78-1.1 m up.
## Within 3 s of the warp the host must stand on the floor (y 6.0) and keep standing there.
func _l1_softlock(logs: Array[Array]) -> void:
	var host: Array = logs[0]
	var warps: Array = _ev(host, "test_warp", {"id": 1})
	check(warps.size() == 1, "the soft-lock spot [47.3, 7.1, 36.6] was warped to")
	if warps.is_empty():
		return
	var t0: float = float(warps[0]["t"])
	var late: Array = _ev(host, "net_true", {"id": 1}).filter(func(e: Dictionary) -> bool: return float(e["t"]) >= t0 + 3.0)
	check(late.size() >= 3, "host kept reporting positions 3 s after the warp (%d)" % late.size())
	var max_y: float = -INF
	for e: Dictionary in late:
		max_y = maxf(max_y, float(e["data"]["y"]))
	check(max_y <= 6.1, "host stands on the floor (y 6.0) 3 s after the warp, not lifted onto the pot (max y %.2f)" % max_y)


## l1_doors (#39 door snags): each player is warped just west or east of a door (atrium to lobby, cell 26,10 = x 52..54; gallery to
## atrium, cell 13,6 = x 26..28), 0.55 m off the centre line so the capsule brushes the jamb (opening is 2 m, capsule radius 0.4),
## then walks straight through. Within 4 s of the warp it must be 2 m past the far side of the door.
func _l1_doors(logs: Array[Array]) -> void:
	# [log index, door x0, door x1, direction]
	var cases: Array = [[0, 52.0, 54.0, 1.0], [1, 52.0, 54.0, -1.0], [2, 26.0, 28.0, 1.0], [3, 26.0, 28.0, -1.0]]
	for c: Array in cases:
		var evs: Array = logs[int(c[0])]
		var warps: Array = _ev(evs, "test_warp")
		check(warps.size() == 1, "player %d was warped" % int(c[0]))
		if warps.is_empty():
			continue
		var t0: float = float(warps[0]["t"])
		var id: int = int(warps[0]["data"]["id"])
		var dir: float = float(c[3])
		var best: float = -INF
		var tpass: float = INF
		var goal: float = (float(c[2]) + 2.0) if dir > 0.0 else (float(c[1]) - 2.0)
		for e: Dictionary in _ev(evs, "net_true", {"id": id}):
			if float(e["t"]) < t0:
				continue
			var x: float = float(e["data"]["x"]) * dir
			best = maxf(best, x)
			if x >= goal * dir and tpass == INF:
				tpass = float(e["t"]) - t0
		check(tpass <= 4.5, "player %d (dir %+d) passes the door at x %.0f..%.0f within 4.5 s (took %.1f s, best x %.1f)" % [int(c[0]), int(dir), c[1], c[2], tpass, best * dir])
