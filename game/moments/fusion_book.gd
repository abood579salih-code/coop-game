class_name FusionBook
extends RefCounted
## The Fusion Book (VISION "Progression"): which fusions this profile has seen, who discovered each one and when.
## Lives in the Meta profile under "fusion_book" (profile keys are forward compatible, see MetaProfile.sanitize).
## {fusion_id: {first_unix, crew[names], count}}

const KEY: String = "fusion_book"
const MAX_CREW: int = 4


static func book(p: Dictionary) -> Dictionary:
	if not p.get(KEY) is Dictionary:
		p[KEY] = {}
	return p[KEY]


## Records one fusion. Returns true the first time this profile sees it (the "discovered by" moment).
static func discover(p: Dictionary, fusion_id: String, crew: Array, unix: int) -> bool:
	if fusion_id == "":
		return false
	var b: Dictionary = book(p)
	if b.get(fusion_id) is Dictionary:
		var e: Dictionary = b[fusion_id]
		e["count"] = int(e.get("count", 0)) + 1
		return false
	var names: Array = []
	for n: Variant in crew:
		if names.size() < MAX_CREW and not names.has(str(n)):
			names.append(str(n))
	b[fusion_id] = {"first_unix": unix, "crew": names, "count": 1}
	return true


static func found_count(p: Dictionary) -> int:
	return book(p).size()


## "Discovered by Red & Gold" or "" when not found yet.
static func caption(p: Dictionary, fusion_id: String) -> String:
	var e: Variant = book(p).get(fusion_id)
	if not e is Dictionary:
		return ""
	return "Discovered by %s" % " & ".join(PackedStringArray(e.get("crew", [])))
