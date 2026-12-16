class_name Trophies
## Trophy room catalog (data/trophies.json) and the rules for earning trophies from a run report.
##  loot    earned when its id is in report.loot
##  prize   earned by winning a heist against the item's villain
##  special earned when its MetaRules rule passes (checked after the run's numbers are added to the profile)
## Earned trophies live in profile["trophies"]: id -> {count, first_unix, crew[], run_id}.

const PATH: String = "res://meta/data/trophies.json"
const KIND_ORDER: Array[String] = ["prize", "special", "loot"]
const RARITIES: Array[String] = ["common", "uncommon", "rare", "epic", "legendary"]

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


static func rarity(id: String) -> String:
	return String(item(id).get("rarity", "common"))


static func rarity_rank(id: String) -> int:
	return maxi(0, RARITIES.find(rarity(id)))


static func is_earned(profile: Dictionary, id: String) -> bool:
	return (profile["trophies"] as Dictionary).has(id)


## Trophy ids this run earns that the profile has not got yet, plus repeat finds (which only bump the count).
## Mutates the profile. Returns the NEW ids, rarest first.
static func award(profile: Dictionary, report: Dictionary) -> Array:
	var got: Dictionary = profile["trophies"]
	var won: bool = bool(report["won"])
	var found: Array = []
	for it: Dictionary in catalog():
		var id: String = it["id"]
		match String(it["kind"]):
			"loot":
				if (report["loot"] as Array).has(id):
					found.append(id)
			"prize":
				if won and String(it.get("villain", "")) != "" and it["villain"] == report["villain"]:
					found.append(id)
			"special":
				if not got.has(id) and MetaRules.passes(it["unlock"], profile, int(report["ended_unix"])):
					found.append(id)
	var fresh: Array = []
	for id: String in found:
		if got.has(id):
			got[id]["count"] = int(got[id].get("count", 1)) + 1
		else:
			got[id] = {"count": 1, "first_unix": int(report["ended_unix"]), "crew": RunReport.crew_names(report), "run_id": report["run_id"]}
			fresh.append(id)
	fresh.sort_custom(func(a: String, b: String) -> bool: return rarity_rank(a) > rarity_rank(b))
	return fresh


## Trophy room shelf: one entry per catalog item, prizes first, then specials, then loot; slot ids are
## stable ("slot_00".."slot_33") as long as the catalog order does not change.
## {slot, id, kind, rarity, earned, count, name, plaque}. Locked secret trophies hide their name and plaque.
static func room(profile: Dictionary) -> Array:
	var rows: Array = []
	var n: int = 0
	for kind: String in KIND_ORDER:
		for it: Dictionary in catalog():
			if it["kind"] != kind:
				continue
			var earned: bool = is_earned(profile, it["id"])
			var secret: bool = not earned and bool((it.get("unlock", {}) as Dictionary).get("secret", false))
			rows.append({
				"slot": "slot_%02d" % n, "id": it["id"], "kind": kind, "rarity": rarity(it["id"]), "earned": earned,
				"count": int((profile["trophies"] as Dictionary).get(it["id"], {}).get("count", 0)),
				"name": "???" if secret else it["name"],
				"plaque": "Keep playing." if secret else (it["plaque"] if earned else _locked_text(it)),
			})
			n += 1
	return rows


static func slot_of(id: String) -> String:
	for r: Dictionary in room(MetaProfile.fresh(0)):
		if r["id"] == id:
			return r["slot"]
	return ""


static func earned_count(profile: Dictionary) -> int:
	return (profile["trophies"] as Dictionary).size()


static func _locked_text(it: Dictionary) -> String:
	match String(it["kind"]):
		"prize":
			return "Beat %s and take their prize" % String(it.get("villain", "the boss")).replace("_", " ").capitalize()
		"special":
			return MetaRules.hint(it["unlock"])
	return "Find it in a heist and carry it out"
