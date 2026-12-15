class_name JarData
extends RefCounted
## Reads pets.json (pet stats per pet id, villain -> pet and level -> villain tables). Static, cached.

const PATH: String = "res://jar/pets.json"
const FALLBACK_PET: StringName = &"cat"

static var _cache: Dictionary = {}


static func load_data(force: bool = false) -> Dictionary:
	if not force and not _cache.is_empty():
		return _cache
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH)) if FileAccess.file_exists(PATH) else null
	if parsed is Dictionary:
		_cache = parsed
	else:
		push_warning("JarData: %s missing or invalid, using a built-in cat" % PATH)
		_cache = {"default_pet": "cat", "pets": {"cat": {"speed": 7.0, "accel": 40.0, "decel": 30.0, "gravity": 18.0, "jump_velocity": 6.0, "radius": 0.22, "height": 0.6, "shape": "capsule", "ability": "swat"}}}
	return _cache


static func pet_ids() -> Array[StringName]:
	var out: Array[StringName] = []
	for k: Variant in (load_data().get("pets", {}) as Dictionary).keys():
		out.append(StringName(String(k)))
	return out


## Stats for one pet id (empty dictionary if unknown).
static func pet_config(pet_id: StringName) -> Dictionary:
	return (load_data().get("pets", {}) as Dictionary).get(String(pet_id), {})


static func villain_for_level(level_name: String) -> String:
	return String((load_data().get("level_villains", {}) as Dictionary).get(level_name, "collector"))


## Pet id for a level: level -> villain -> pet, then default_pet, then the cat.
static func pet_for_level(level_name: String) -> StringName:
	var d: Dictionary = load_data()
	var pet: String = String((d.get("villain_pets", {}) as Dictionary).get(villain_for_level(level_name), d.get("default_pet", "cat")))
	if pet_config(StringName(pet)).is_empty():
		return FALLBACK_PET
	return StringName(pet)
