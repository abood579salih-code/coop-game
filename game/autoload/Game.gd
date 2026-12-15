extends Node
## Run state. Only the host may call the set_* functions; they broadcast to everyone (including late joiners).

enum Phase { RIDE_IN, CAPER, GETAWAY, WON, LOST }

signal phase_changed(new_phase: Phase)
signal planted_escape_changed(id: String)
signal alarm_level_changed(level: int)
## Loud things (Grow steps, doodled doors, ...) report here; the host re-emits so guard code can listen on the host.
signal noise_emitted(pos: Vector3, radius: float)

var phase: Phase = Phase.RIDE_IN
var planted_escape: String = ""
var collapse_time_left: float = 0.0
var alarm_level: int = 0
var level_name: String = "test_level"


func _ready() -> void:
	Net.player_joined.connect(_on_player_joined)


## Stealth music while nobody is alerted, chase music from alarm 1 or the getaway, none after the heist ends.
func _pick_music() -> void:
	if phase == Phase.WON or phase == Phase.LOST:
		Sfx.music(&"")
	else:
		Sfx.music(&"chase" if alarm_level >= 1 or phase == Phase.GETAWAY else &"stealth")


func phase_name(p: Phase = phase) -> String:
	return Phase.keys()[p]


func set_phase(p: Phase) -> void:
	if _host_only("set_phase"):
		_apply_phase.rpc(p)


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


func _on_player_joined(peer_id: int, _info: Dictionary) -> void:
	if Net.is_host() and peer_id != 1:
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


@rpc("authority", "call_local", "reliable")
func _apply_escape(id: String) -> void:
	planted_escape = id
	planted_escape_changed.emit(id)


@rpc("authority", "call_local", "reliable")
func _apply_alarm(level: int) -> void:
	if level > alarm_level:
		Sfx.play(&"alarm")
	alarm_level = level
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
