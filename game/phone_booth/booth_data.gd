class_name BoothData
extends RefCounted
## Static helpers over the powers JSON (level costs, cursed variants). Pure, no autoloads.
## Data lives in game/phone_booth/data/ (copies of docs/progression/data/*.json; test_phone_booth checks they have not drifted).

const POWERS_PATH: String = "res://phone_booth/data/powers_upgrades.json"
const MAX_LEVEL: int = 3
const CURSED_COST: int = 20 ## tuning: Juice to take a cursed variant
const MAX_CURSED: int = 1 ## tuning: cursed variants per player per visit


static func load_powers() -> Dictionary:
	var f: FileAccess = FileAccess.open(POWERS_PATH, FileAccess.READ)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	var out: Dictionary = {}
	if parsed is Dictionary:
		for p: Variant in ((parsed as Dictionary).get("powers", []) as Array):
			out[String((p as Dictionary)["id"])] = p
	return out


## Juice to go from level-1 to `to_level` (2 -> 40, 3 -> 90 in the data). -1 if impossible.
static func level_cost(power: Dictionary, to_level: int) -> int:
	if to_level < 2 or to_level > MAX_LEVEL:
		return -1
	var levels: Array = power.get("levels", []) as Array
	if levels.size() < to_level:
		return -1
	return int((levels[to_level - 1] as Dictionary).get("juice_cost", -1))


static func level_name(power: Dictionary, level: int) -> String:
	var levels: Array = power.get("levels", []) as Array
	if level < 1 or level > levels.size():
		return ""
	return String((levels[level - 1] as Dictionary).get("name", ""))


static func level_effect(power: Dictionary, level: int) -> String:
	var levels: Array = power.get("levels", []) as Array
	if level < 1 or level > levels.size():
		return ""
	return String((levels[level - 1] as Dictionary).get("effect", ""))


static func cursed(power: Dictionary) -> Dictionary:
	return power.get("cursed_variant", {}) as Dictionary
