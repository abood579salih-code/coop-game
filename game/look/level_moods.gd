class_name LevelMoods
extends RefCounted
## Level id -> look preset, plus a self-contained LightMoodRig (below) for the L2 / L3 set dressing lights.

const MAP: Dictionary = {
	"level_00": &"street_night", "level_01": &"museum_gold", "level_02": &"clockwork_amber", "level_03": &"abyss_green",
	"hq": &"neutral", "slice": &"street_night",
}


static func for_level(level_id: String) -> StringName:
	if MAP.has(level_id):
		return MAP[level_id]
	for k: String in MAP:
		if level_id.begins_with(k):
			return MAP[k]
	return &"neutral"
