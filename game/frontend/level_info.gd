class_name FeLevels
extends RefCounted
## Names, places and tips for the loading card and the lobby header. Keyed by the level ids used in main.gd's LEVELS.
## Unknown ids still get a readable card (the id is title-cased).

const INFO: Dictionary = {
	"level_00": {"title": "Orientation Day", "place": "The CAPERS Training Campus", "target": "Your first (very safe) caper", "num": 0},
	"level_01": {"title": "The Collector's Museum", "place": "Port Sunday Museum, Opening Night", "target": "The Collector's Snow Globe", "num": 1},
	"level_02": {"title": "Minute Manor", "place": "Madame Minute's Manor, Borrowed Time", "target": "The Spare Minute", "num": 2},
	"level_03": {"title": "Gerald's Bay", "place": "Leviathan's Lair, Deep Sleeper", "target": "The Giant Pearl", "num": 3},
	"slice": {"title": "The Short Heist", "place": "Vertical slice", "target": "Whatever is shiny", "num": -1},
	"hq": {"title": "The Daily Caper HQ", "place": "Your hideout", "target": "Bragging rights", "num": -1},
	"power_lab": {"title": "Power Lab", "place": "Test chamber", "target": "Science", "num": -1},
	"big_guy_lab": {"title": "Big Guy Lab", "place": "Test chamber", "target": "Science, but heavier", "num": -1},
	"gadget_lab": {"title": "Gadget Lab", "place": "Test chamber", "target": "Gadgets", "num": -1},
	"move_lab": {"title": "Move Lab", "place": "Test chamber", "target": "Movement", "num": -1},
	"test_level": {"title": "Test Level", "place": "Greybox", "target": "Nothing", "num": -1},
}

const TIPS: Array[String] = [
	"Powers are stolen in the vault. Everyone starts with empty slots.",
	"Two heroes, two powers, one very silly fusion. Stand close and try it.",
	"The loot is heavy. Carry it together and mind the guards.",
	"A knocked-out friend is not a lost friend. Go and get them.",
	"Alarm rising? Break line of sight first, panic second.",
	"Quiet is a power too. Sprinting past guards is more of a lifestyle.",
	"Nobody leaves the museum without a good exit line.",
	"Check the newspaper afterwards. The press has opinions about you.",
]


static func info(level_id: String) -> Dictionary:
	if INFO.has(level_id):
		return INFO[level_id]
	return {"title": level_id.replace("_", " ").capitalize(), "place": "", "target": "", "num": -1}


static func title(level_id: String) -> String:
	return String(info(level_id)["title"])


## Numeric id RunSummary understands (1 Collector ... 3 Leviathan). Unknown levels map to 1.
static func summary_level(level_id: String) -> int:
	var n: int = int(info(level_id).get("num", -1))
	return n if n >= 1 else 1


static func tip(index: int = -1) -> String:
	if index < 0:
		index = randi() % TIPS.size()
	return TIPS[index % TIPS.size()]
