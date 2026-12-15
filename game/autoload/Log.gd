extends Node
## Test log. `Log.event(name, data)` appends one JSON line {t, peer, name, data} to the --test-log file.
## Does nothing when the flag is absent.

var enabled: bool = false
var _file: FileAccess
var _t0_msec: int = 0


func _ready() -> void:
	_t0_msec = Time.get_ticks_msec()
	var path: String = Cli.get_value("test-log")
	if path.is_empty():
		return
	_file = FileAccess.open(path, FileAccess.WRITE)
	if _file == null:
		push_error("Log: cannot open %s" % path)
		return
	enabled = true
	event("log_open", {"args": OS.get_cmdline_user_args()})


func event(event_name: String, data: Dictionary = {}) -> void:
	if not enabled:
		return
	var line: Dictionary = {
		"t": snappedf((Time.get_ticks_msec() - _t0_msec) / 1000.0, 0.001),
		"peer": multiplayer.get_unique_id(),
		"name": event_name,
		"data": data,
	}
	_file.store_line(JSON.stringify(line))
	_file.flush()
