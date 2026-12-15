class_name MonologueData
extends RefCounted
## Loads and validates monologue_lines.json (villain speeches, flattery choice sets, trait definitions).

const PATH: String = "res://monologue/monologue_lines.json"

static var _cache: Dictionary = {}


static func load_all(force: bool = false) -> Dictionary:
	if _cache.is_empty() or force:
		var f: FileAccess = FileAccess.open(PATH, FileAccess.READ)
		if f == null:
			push_warning("MonologueData: cannot open %s" % PATH)
			return {}
		var parsed: Variant = JSON.parse_string(f.get_as_text())
		_cache = parsed if parsed is Dictionary else {}
	return _cache


static func villain(id: String) -> Dictionary:
	var v: Variant = (load_all().get("villains", {}) as Dictionary).get(id, {})
	return v if v is Dictionary else {}


static func villain_ids() -> Array:
	return (load_all().get("villains", {}) as Dictionary).keys()


static func trait_def(id: String) -> Dictionary:
	var v: Variant = (load_all().get("traits", {}) as Dictionary).get(id, {})
	return v if v is Dictionary else {}


## True when any trait in `traits` makes the villain refuse to monologue (Insomniac).
static func is_immune(traits: Array) -> bool:
	for t: Variant in traits:
		if bool(trait_def(str(t)).get("immune", false)):
			return true
	return false


## Combined looks-flattery multiplier of the traits (1.0 normally, 2.0 for Vain).
static func looks_multiplier(traits: Array) -> float:
	var m: float = 1.0
	for t: Variant in traits:
		m = maxf(m, float(trait_def(str(t)).get("looks_multiplier", 1.0)))
	return m


## Returns a list of problems (empty = valid). Used by the unit test and handy after editing the JSON.
static func validate(min_speech: int = 6, min_choices: int = 6) -> PackedStringArray:
	var errs: PackedStringArray = PackedStringArray()
	var d: Dictionary = load_all(true)
	if d.is_empty():
		errs.append("file missing or not a JSON object")
		return errs
	for need: String in ["insomniac", "vain"]:
		if trait_def(need).is_empty():
			errs.append("trait '%s' missing" % need)
	var vs: Dictionary = d.get("villains", {})
	for id: String in ["collector", "gardener", "count_mirror", "madame_minute", "leviathan", "the_mime"]:
		if not vs.has(id):
			errs.append("villain '%s' missing" % id)
	for id: String in vs:
		var v: Dictionary = vs[id]
		var speech: Array = v.get("speech", [])
		var choices: Array = v.get("choices", [])
		var need_s: int = 12 if id == "collector" else min_speech
		var need_c: int = 15 if id == "collector" else min_choices
		if speech.size() < need_s:
			errs.append("%s: %d speech lines, need %d" % [id, speech.size(), need_s])
		if choices.size() < need_c:
			errs.append("%s: %d choice sets, need %d" % [id, choices.size(), need_c])
		for s: Variant in speech:
			if not (s is String) or (s as String).strip_edges().is_empty() or (s as String).length() > 110:
				errs.append("%s: bad speech line %s" % [id, str(s)])
		for c: Variant in choices:
			if not (c is Dictionary):
				errs.append("%s: choice set is not an object" % id)
				continue
			for k: String in ["great", "okay", "bad"]:
				var t: Variant = (c as Dictionary).get(k)
				if not (t is String) or (t as String).strip_edges().is_empty():
					errs.append("%s: choice missing '%s'" % [id, k])
		var r: Dictionary = v.get("reactions", {})
		for k: String in ["great", "okay", "bad", "timeout"]:
			if (r.get(k, []) as Array).is_empty():
				errs.append("%s: reactions.%s empty" % [id, k])
		if (v.get("finale", []) as Array).is_empty():
			errs.append("%s: finale empty" % id)
		if str(v.get("name", "")).is_empty():
			errs.append("%s: no name" % id)
	return errs
