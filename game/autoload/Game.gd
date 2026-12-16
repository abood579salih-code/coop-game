extends Node
## Run state. Only the host may call the set_* functions; they broadcast to everyone (including late joiners).

enum Phase { RIDE_IN, CAPER, GETAWAY, WON, LOST }

signal phase_changed(new_phase: Phase)
signal planted_escape_changed(id: String)
signal alarm_level_changed(level: int)
## Loud things (Grow steps, doodled doors, ...) report here; the host re-emits so guard code can listen on the host.
signal noise_emitted(pos: Vector3, radius: float)
## Every peer, once the run ended (WON or LOST): the stats dictionary built by the host (see build_summary).
signal run_summary_ready(summary: Dictionary)
## Every peer: the crew lobby (ui/lobby.gd) opened or closed. While true players are frozen and guards do not tick.
signal lobby_hold_changed(hold: bool)

var phase: Phase = Phase.RIDE_IN
var planted_escape: String = ""
var collapse_time_left: float = 0.0
var alarm_level: int = 0
var level_name: String = "test_level"
var lost_reason: String = "" ## why the run was lost: "collapsed", "busted" (set before phase LOST by lose())
var alarm_floor: int = 0 ## host: the alarm never cools below this (a catch sets it to 1)
var max_alarm: int = 0 ## highest alarm level this run (every peer)
var stats: Dictionary = {} ## host: run counters (spotted, caught, rescued, fusions, powers, exit, awards, traits, players)
var run_summary: Dictionary = {} ## every peer: filled when the run ends
var lobby_hold: bool = false ## true while the crew lobby waits for the host's Start
var _run_start_msec: int = 0


func _ready() -> void:
	Net.player_joined.connect(_on_player_joined)


## Stealth music while nobody is alerted, chase music from alarm 1 or the getaway, none after the heist ends.
func _pick_music() -> void:
	if phase == Phase.WON or phase == Phase.LOST:
		Sfx.music(&"")
	else:
		# Alarm 1 stays on the stealth stems (suspicion layer); the chase track is for lockdown (alarm 2) and the getaway.
		Sfx.music(&"chase" if alarm_level >= 2 or phase == Phase.GETAWAY else &"stealth")


func phase_name(p: Phase = phase) -> String:
	return Phase.keys()[p]


func set_phase(p: Phase) -> void:
	if _host_only("set_phase"):
		_apply_phase.rpc(p)


## Level start: clears the counters of the previous run (every peer; only the host's counters are ever read).
func begin_run() -> void:
	stats = {"spotted": 0, "caught": 0, "rescued": 0, "fusions": 0, "powers": {}, "exit": "", "carriers": 0, "awards": [], "traits": [], "players": []}
	run_summary = {}
	lost_reason = ""
	alarm_floor = 0
	max_alarm = 0
	_run_start_msec = Time.get_ticks_msec()


## Host-side counter for the run summary.
func stat_add(key: String, n: int = 1) -> void:
	if not _is_host_now():
		return
	stats[key] = int(stats.get(key, 0)) + n


func stat_set(key: String, value: Variant) -> void:
	if _is_host_now():
		stats[key] = value


func stat_note_power(id: StringName) -> void:
	if _is_host_now() and id != &"" and stats.has("powers"):
		(stats["powers"] as Dictionary)[String(id)] = true


## Host: the run is lost for `reason` ("collapsed", "busted"). Everyone learns the reason before the phase flips.
func lose(reason: String) -> void:
	if not _host_only("lose") or phase == Phase.LOST or phase == Phase.WON:
		return
	_apply_lost_reason.rpc(reason)
	Log.event("run_lost", {"reason": reason})
	set_phase(Phase.LOST)


## The numbers the results screen and tools/summarize_runs read. Host only (it owns the counters).
func build_summary() -> Dictionary:
	var result: String = "won"
	if phase == Phase.LOST:
		result = "busted" if lost_reason == "busted" else "collapsed"
	var carriers: int = 0
	for n: Node in get_tree().get_nodes_in_group(&"players"):
		var p: Player = n as Player
		if p != null and p.carry_mode != DifficultyRules.Carry.NONE:
			carriers += 1
	return {
		"result": result,
		"duration_s": snappedf(float(Time.get_ticks_msec() - _run_start_msec) / 1000.0, 0.1),
		"planted": planted_escape if planted_escape != "" else "none",
		"exit": String(stats.get("exit", "")),
		"collapse_left_s": snappedf(maxf(collapse_time_left, 0.0), 0.1) if phase == Phase.WON else 0.0,
		"max_alarm": max_alarm,
		"spotted": int(stats.get("spotted", 0)),
		"caught": int(stats.get("caught", 0)),
		"rescued": int(stats.get("rescued", 0)),
		"powers": (stats.get("powers", {}) as Dictionary).size(),
		"fusions": int(stats.get("fusions", 0)),
		"carriers_at_exit": carriers,
		"awards": (stats.get("awards", []) as Array), ## Caper Awards results (game/awards), one per hero; levels with RunStats fill it
		"traits": (stats.get("traits", []) as Array), ## the villain's rolled traits (game/traits), revealed at the end
		"players": (stats.get("players", []) as Array), ## [{name, extracted, stats}] for the HQ report
	}


func _is_host_now() -> bool:
	return not Net.is_online or multiplayer.is_server()


func set_planted_escape(id: String) -> void:
	if _host_only("set_planted_escape"):
		_apply_escape.rpc(id)


func set_alarm_level(level: int) -> void:
	if _host_only("set_alarm_level"):
		_apply_alarm.rpc(level)


## Call every frame or tick from the collapse logic; unreliable so it is cheap.
func set_collapse_time_left(t: float) -> void:
	if _host_only("set_collapse_time_left"):
		_apply_collapse.rpc(t)


func _host_only(fn: String) -> bool:
	if Net.is_online and not multiplayer.is_server():
		push_warning("Game.%s is host-only" % fn)
		return false
	return true


## Host only: hold everyone (true) while the crew lobby is open, release them (false) on Start. Reaches every peer.
func set_lobby_hold(hold: bool) -> void:
	if _host_only("set_lobby_hold"):
		_apply_lobby_hold.rpc(hold)


@rpc("authority", "call_local", "reliable")
func _apply_lobby_hold(hold: bool) -> void:
	lobby_hold = hold
	GuardManager.hold = hold
	lobby_hold_changed.emit(hold)


func _on_player_joined(peer_id: int, _info: Dictionary) -> void:
	if Net.is_host() and peer_id != 1:
		if lobby_hold:
			_apply_lobby_hold.rpc_id(peer_id, true)
		_apply_all.rpc_id(peer_id, phase, planted_escape, collapse_time_left, alarm_level)


@rpc("authority", "call_local", "reliable")
func _apply_phase(p: Phase) -> void:
	phase = p
	Sfx.loop(&"alarm_loop", p == Phase.GETAWAY)
	_pick_music()
	if p == Phase.WON:
		Sfx.play(&"win")
	elif p == Phase.LOST:
		Sfx.play(&"lose")
	Log.event("phase", {"phase": phase_name(p)})
	phase_changed.emit(p)
	if (p == Phase.WON or p == Phase.LOST) and _is_host_now() and not stats.is_empty():
		_apply_summary.rpc(build_summary())


@rpc("authority", "call_local", "reliable")
func _apply_lost_reason(reason: String) -> void:
	lost_reason = reason


@rpc("authority", "call_local", "reliable")
func _apply_summary(summary: Dictionary) -> void:
	run_summary = summary
	Log.event("run_summary", summary)
	run_summary_ready.emit(summary)


@rpc("authority", "call_local", "reliable")
func _apply_escape(id: String) -> void:
	planted_escape = id
	planted_escape_changed.emit(id)


@rpc("authority", "call_local", "reliable")
func _apply_alarm(level: int) -> void:
	if level > alarm_level:
		Sfx.play(&"alarm")
	alarm_level = level
	max_alarm = maxi(max_alarm, level)
	_pick_music()
	alarm_level_changed.emit(level)


@rpc("authority", "call_local", "unreliable")
func _apply_collapse(t: float) -> void:
	collapse_time_left = t


@rpc("authority", "call_remote", "reliable")
func _apply_all(p: Phase, escape: String, collapse: float, alarm: int) -> void:
	phase = p
	planted_escape = escape
	collapse_time_left = collapse
	alarm_level = alarm
	phase_changed.emit(p)


## Anyone may report a noise at `pos`; only the host acts on it (guards live on the host). Call with rpc_id(1, pos, radius).
@rpc("any_peer", "call_local", "reliable")
func report_noise(pos: Vector3, radius: float) -> void:
	if not multiplayer.is_server():
		return
	Log.event("noise", {"x": snappedf(pos.x, 0.1), "y": snappedf(pos.y, 0.1), "z": snappedf(pos.z, 0.1), "radius": radius})
	noise_emitted.emit(pos, radius)
