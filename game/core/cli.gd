class_name Cli
## Parses user args after `--` (OS.get_cmdline_user_args). Supports --flag and --key=value.

static var _parsed: bool = false
static var _values: Dictionary = {}


static func _parse() -> void:
	if _parsed:
		return
	_parsed = true
	for arg: String in OS.get_cmdline_user_args():
		if not arg.begins_with("--"):
			continue
		var body: String = arg.substr(2)
		var eq: int = body.find("=")
		if eq == -1:
			_values[body] = ""
		else:
			_values[body.substr(0, eq)] = body.substr(eq + 1)


static func has(key: String) -> bool:
	_parse()
	return _values.has(key)


static func get_value(key: String, default: String = "") -> String:
	_parse()
	return _values.get(key, default)


static func get_int(key: String, default: int = 0) -> int:
	_parse()
	if not _values.has(key) or not String(_values[key]).is_valid_int():
		return default
	return int(_values[key])


## Resolves a project-relative path ("tests/bots/x.json") to res://, leaves absolute and res:// paths alone.
static func resolve_path(p: String) -> String:
	if p.begins_with("res://") or p.begins_with("/") or p.begins_with("user://"):
		return p
	return "res://" + p
