class_name MetaSave
## Reads and writes the profile as JSON. Writes go to a temp file first and the previous save is kept as .bak,
## so a crash or power cut mid-write can never leave the player without a readable save.

const DEFAULT_PATH: String = "user://capers_profile.json"


## Returns {} when there is nothing readable at `path` or its backup.
static func read(path: String = DEFAULT_PATH) -> Dictionary:
	for p: String in [path, path + ".bak"]:
		if not FileAccess.file_exists(p):
			continue
		var json: JSON = JSON.new() # parse() reports errors as a return code; parse_string would also log an engine ERROR
		if json.parse(FileAccess.get_file_as_string(p)) == OK and json.data is Dictionary and not (json.data as Dictionary).is_empty():
			return json.data
		# Keep the unreadable file for a human to look at instead of silently overwriting it.
		DirAccess.rename_absolute(p, "%s.corrupt-%d" % [p, int(Time.get_unix_time_from_system())])
	return {}


static func write(profile: Dictionary, path: String = DEFAULT_PATH) -> Error:
	var dir: String = path.get_base_dir()
	if not DirAccess.dir_exists_absolute(dir):
		DirAccess.make_dir_recursive_absolute(dir)
	var tmp: String = "%s.%d.tmp" % [path, OS.get_process_id()] # per process: a host and a client on one PC (or the test runs) share this file
	var f: FileAccess = FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(JSON.stringify(profile, "\t"))
	f.close()
	# Only trust the temp file if it reads back.
	var check: JSON = JSON.new() # parse() returns a code; parse_string would log an engine ERROR on bad input
	if check.parse(FileAccess.get_file_as_string(tmp)) != OK or not check.data is Dictionary:
		DirAccess.remove_absolute(tmp)
		return ERR_FILE_CORRUPT
	if FileAccess.file_exists(path):
		if FileAccess.file_exists(path + ".bak"):
			DirAccess.remove_absolute(path + ".bak")
		DirAccess.rename_absolute(path, path + ".bak")
	return DirAccess.rename_absolute(tmp, path)
