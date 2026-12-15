class_name PowerRegistry
## Loads PowerDefs from res://powers/defs/<id>.tres (cached by ResourceLoader).

const DIR: String = "res://powers/defs/"


static func get_def(id: StringName) -> PowerDef:
	if id == &"":
		return null
	var path: String = DIR + String(id) + ".tres"
	if not ResourceLoader.exists(path):
		return null
	return load(path) as PowerDef


static func all_ids() -> Array[StringName]:
	var out: Array[StringName] = []
	for f: String in ResourceLoader.list_directory(DIR):
		if f.ends_with(".tres"):
			out.append(StringName(f.get_basename()))
	return out
