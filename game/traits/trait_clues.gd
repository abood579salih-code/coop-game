class_name TraitClues
extends RefCounted
## Static access to clues.json: traits, their observable clues, and the roll rules. Pure data, no autoloads.

const PATH: String = "res://traits/clues.json"
const CONFIDENCES: Array[String] = ["high", "medium", "low"]

static var _cache: Dictionary = {}


static func load_data(force: bool = false) -> Dictionary:
	if not force and not _cache.is_empty():
		return _cache
	var f: FileAccess = FileAccess.open(PATH, FileAccess.READ)
	if f == null:
		push_error("TraitClues: cannot open %s" % PATH)
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if not parsed is Dictionary:
		push_error("TraitClues: bad json in %s" % PATH)
		return {}
	_cache = parsed
	return _cache


static func traits() -> Array:
	return load_data().get("traits", [])


static func rules() -> Dictionary:
	return load_data().get("rules", {})


static func trait_ids() -> Array[StringName]:
	var out: Array[StringName] = []
	for t: Dictionary in traits():
		out.append(StringName(t["id"]))
	return out


static func get_trait(trait_id: StringName) -> Dictionary:
	for t: Dictionary in traits():
		if StringName(t["id"]) == trait_id:
			return t
	return {}


static func clues_of(trait_id: StringName) -> Array:
	return get_trait(trait_id).get("clues", [])


static func get_clue(trait_id: StringName, clue_id: StringName) -> Dictionary:
	for c: Dictionary in clues_of(trait_id):
		if StringName(c["id"]) == clue_id:
			return c
	return {}


## Clue ids are stored as "trait.clue" in the journal so they are globally unique.
static func key(trait_id: StringName, clue_id: StringName) -> String:
	return "%s.%s" % [trait_id, clue_id]


static func weight(confidence: String) -> float:
	return float((rules().get("confidence_weight", {}) as Dictionary).get(confidence, 0.3))


static func contradicts(a: StringName, b: StringName) -> bool:
	for pair: Array in rules().get("contradictions", []):
		if (StringName(pair[0]) == a and StringName(pair[1]) == b) or (StringName(pair[0]) == b and StringName(pair[1]) == a):
			return true
	return false


static func forced_for(villain_id: StringName) -> Array[StringName]:
	return _villain_list(villain_id, "forced")


static func excluded_for(villain_id: StringName) -> Array[StringName]:
	return _villain_list(villain_id, "excluded")


static func _villain_list(villain_id: StringName, field: String) -> Array[StringName]:
	var out: Array[StringName] = []
	var v: Dictionary = (rules().get("villains", {}) as Dictionary).get(String(villain_id), {})
	for id: String in v.get(field, []):
		out.append(StringName(id))
	return out


static func count_for_heat(heat: int) -> int:
	var best: int = 1
	var best_heat: int = -1
	for e: Dictionary in rules().get("count_by_heat", []):
		var mh: int = int(e["min_heat"])
		if mh <= heat and mh > best_heat:
			best_heat = mh
			best = int(e["count"])
	return best


## Problems with clues.json as a list of strings (empty = valid).
static func validate() -> PackedStringArray:
	var p: PackedStringArray = []
	var d: Dictionary = load_data()
	if d.is_empty():
		p.append("clues.json missing or not a dictionary")
		return p
	var seen: Dictionary = {}
	var ids: Array[StringName] = trait_ids()
	for t: Dictionary in traits():
		var tid: String = String(t.get("id", ""))
		if tid.is_empty() or seen.has(tid):
			p.append("trait id empty or duplicate: '%s'" % tid)
		seen[tid] = true
		for f: String in ["name", "tagline"]:
			if String(t.get(f, "")).strip_edges().is_empty():
				p.append("%s: missing %s" % [tid, f])
		if not t.get("effects") is Dictionary:
			p.append("%s: effects must be a dictionary" % tid)
		var cl: Array = t.get("clues", [])
		if cl.size() < 2 or cl.size() > 3:
			p.append("%s: needs 2-3 clues, has %d" % [tid, cl.size()])
		var has_high: bool = false
		var cids: Dictionary = {}
		for c: Dictionary in cl:
			var cid: String = String(c.get("id", ""))
			if cid.is_empty() or cids.has(cid):
				p.append("%s: clue id empty or duplicate '%s'" % [tid, cid])
			cids[cid] = true
			for f: String in ["text", "how_observed"]:
				if String(c.get(f, "")).strip_edges().is_empty():
					p.append("%s.%s: missing %s" % [tid, cid, f])
			if String(c.get("text", "")).length() > 70:
				p.append("%s.%s: text over 70 chars (journal must be skimmable)" % [tid, cid])
			if not CONFIDENCES.has(String(c.get("confidence", ""))):
				p.append("%s.%s: bad confidence" % [tid, cid])
			has_high = has_high or c.get("confidence") == "high"
		if not has_high:
			p.append("%s: needs at least one high-confidence clue" % tid)
	for pair: Array in rules().get("contradictions", []):
		for id: String in pair:
			if not ids.has(StringName(id)):
				p.append("contradiction names unknown trait %s" % id)
	for vid: String in (rules().get("villains", {}) as Dictionary):
		for field: String in ["forced", "excluded"]:
			for id: StringName in _villain_list(StringName(vid), field):
				if not ids.has(id):
					p.append("villain %s %s names unknown trait %s" % [vid, field, id])
	return p
