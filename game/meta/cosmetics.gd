class_name Cosmetics
## Hats, colours and emotes (data/cosmetics.json). Unlocked = listed in profile cosmetics.owned, or the item's rule
## passes right now (MetaRules). refresh() writes newly passed items into owned so they stay unlocked for good.
## Equipped choices live in profile["cosmetics"]["equipped"] = {hat, colour, emotes[]}.

const PATH: String = "res://meta/data/cosmetics.json"
const SLOTS: Array[String] = ["hat", "colour", "emote"]

static var _items: Array = []


static func catalog() -> Array:
	if _items.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		if parsed is Dictionary:
			_items = (parsed as Dictionary).get("items", [])
	return _items


static func item(id: String) -> Dictionary:
	for it: Dictionary in catalog():
		if it["id"] == id:
			return it
	return {}


## slot is "hat", "colour" or "emote".
static func by_slot(slot: String) -> Array:
	return catalog().filter(func(it: Dictionary) -> bool: return it["kind"] == slot)


static func is_unlocked(profile: Dictionary, id: String, now_unix: int = 0) -> bool:
	var it: Dictionary = item(id)
	if it.is_empty():
		return false
	if ((profile["cosmetics"] as Dictionary)["owned"] as Array).has(id):
		return true
	return MetaRules.passes(it["unlock"], profile, now_unix)


## Text under a locked item ("???" for secrets).
static func hint(id: String) -> String:
	return MetaRules.hint(item(id).get("unlock", {}))


## Adds every item whose rule now passes to owned. Returns the ids that are new.
static func refresh(profile: Dictionary, now_unix: int = 0) -> Array:
	var owned: Array = (profile["cosmetics"] as Dictionary)["owned"]
	var fresh: Array = []
	for it: Dictionary in catalog():
		if not owned.has(it["id"]) and MetaRules.passes(it["unlock"], profile, now_unix):
			owned.append(it["id"])
			fresh.append(it["id"])
	return fresh


static func unlocked_in(profile: Dictionary, slot: String, now_unix: int = 0) -> Array:
	return by_slot(slot).filter(func(it: Dictionary) -> bool: return is_unlocked(profile, it["id"], now_unix))


static func equipped(profile: Dictionary) -> Dictionary:
	return (profile["cosmetics"] as Dictionary)["equipped"]


## Hats and colours replace the current pick; emotes fill the next free wheel slot (MetaProfile.EMOTE_SLOTS).
## Returns false for unknown or still-locked items, or a full emote wheel.
static func equip(profile: Dictionary, id: String, now_unix: int = 0) -> bool:
	if not is_unlocked(profile, id, now_unix):
		return false
	var eq: Dictionary = equipped(profile)
	match String(item(id)["kind"]):
		"hat":
			eq["hat"] = id
		"colour":
			eq["colour"] = id
		"emote":
			var wheel: Array = eq["emotes"]
			if wheel.has(id):
				return true
			if wheel.size() >= MetaProfile.EMOTE_SLOTS:
				return false
			wheel.append(id)
	return true


## Clears the hat/colour slot, or removes one emote (pass the emote id as `id`).
static func unequip(profile: Dictionary, slot: String, id: String = "") -> void:
	var eq: Dictionary = equipped(profile)
	if slot == "emote":
		(eq["emotes"] as Array).erase(id)
	elif eq.has(slot):
		eq[slot] = ""
