class_name AwardPicker
extends RefCounted
## Pure static logic: stats snapshot + players -> one distinct award per player. No nodes, no autoloads.
## Deterministic for a given seed. Rarer awards (higher priority) are handed out first; ties are broken by the seed.
## Everyone always gets exactly one award; participation awards fill the gaps.

const AWARDS_PATH: String = "res://awards/awards.json"
const MODES: Array[String] = ["highest", "lowest", "at_least", "at_most", "participation"]


static func load_awards(path: String = AWARDS_PATH) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("AwardPicker: cannot open %s" % path)
		return out
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("AwardPicker: %s is not a JSON object" % path)
		return out
	for a: Variant in (parsed as Dictionary).get("awards", []):
		out.append(a as Dictionary)
	return out


## Returns human-readable problems with an awards list (empty = valid).
static func validate(awards: Array[Dictionary]) -> PackedStringArray:
	var problems: PackedStringArray = []
	var seen: Dictionary = {}
	var participation: int = 0
	for a: Dictionary in awards:
		var id: String = String(a.get("id", ""))
		if id.is_empty() or seen.has(id):
			problems.append("missing or duplicate id '%s'" % id)
		seen[id] = true
		if String(a.get("title", "")).is_empty():
			problems.append("%s: no title" % id)
		if not "{name}" in String(a.get("blurb", "")):
			problems.append("%s: blurb needs {name}" % id)
		var mode: String = String(a.get("mode", ""))
		if not MODES.has(mode):
			problems.append("%s: bad mode '%s'" % [id, mode])
		if mode == "participation":
			participation += 1
		else:
			if not (String(a.get("stat", "")) in RunStats.STAT_NAMES):
				problems.append("%s: unknown stat '%s'" % [id, a.get("stat", "")])
			for r: Variant in a.get("require", []):
				if not (String((r as Dictionary).get("stat", "")) in RunStats.STAT_NAMES):
					problems.append("%s: unknown require stat" % id)
		if float(a.get("priority", -1)) < 0.0 or float(a.get("priority", 0)) > 10.0:
			problems.append("%s: priority out of 0..10" % id)
	if awards.size() < 24:
		problems.append("need 24+ awards, have %d" % awards.size())
	if participation < 4:
		problems.append("need 4+ participation awards, have %d" % participation)
	return problems


## snapshot: {peer_id: {stat: float}} (int or String peer keys both work). players: [{peer_id, name, color_index}].
## Returns [{peer_id, name, color_index, award_id, title, blurb, value}] in player order.
static func pick(snapshot: Dictionary, players: Array, awards: Array, rng_seed: int = 0) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var ps: Array[Dictionary] = []
	for p: Variant in players:
		ps.append(p as Dictionary)
	ps.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return int(x["peer_id"]) < int(y["peer_id"]))
	if ps.is_empty():
		return result
	var stats: Dictionary = {}
	for key: Variant in snapshot:
		stats[int(key)] = snapshot[key]
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = rng_seed

	var candidates: Array[Dictionary] = [] # {pi, ai, score, value}
	var fallbacks: Array[int] = []
	for ai: int in awards.size():
		var a: Dictionary = awards[ai]
		if String(a.get("mode", "")) == "participation":
			fallbacks.append(ai)
			continue
		for pi: int in ps.size():
			var q: Dictionary = _qualifies(a, pi, ps, stats)
			if q.is_empty():
				continue
			var score: float = float(a.get("priority", 1)) + float(q["strength"]) * 0.9 + rng.randf() * 0.05
			candidates.append({"pi": pi, "ai": ai, "score": score, "value": q["value"]})
	candidates.sort_custom(func(x: Dictionary, y: Dictionary) -> bool:
		if x["score"] != y["score"]:
			return float(x["score"]) > float(y["score"])
		if x["pi"] != y["pi"]:
			return int(x["pi"]) < int(y["pi"])
		return int(x["ai"]) < int(y["ai"]))

	var by_player: Dictionary = {} # pi -> {ai, value}
	var used_awards: Dictionary = {}
	for c: Dictionary in candidates:
		if by_player.has(c["pi"]) or used_awards.has(c["ai"]):
			continue
		by_player[c["pi"]] = {"ai": c["ai"], "value": c["value"]}
		used_awards[c["ai"]] = true

	# Participation fallbacks for everyone left, in a seed-shuffled order.
	var pool: Array[int] = fallbacks.duplicate()
	for i: int in range(pool.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var tmp: int = pool[i]
		pool[i] = pool[j]
		pool[j] = tmp
	var next_fb: int = 0
	for pi: int in ps.size():
		if by_player.has(pi):
			continue
		var ai: int = -1
		if not pool.is_empty():
			ai = pool[next_fb % pool.size()]
			next_fb += 1
		by_player[pi] = {"ai": ai, "value": 0.0}

	for pi: int in ps.size():
		var p: Dictionary = ps[pi]
		var pick_info: Dictionary = by_player[pi]
		var a: Dictionary = awards[int(pick_info["ai"])] if int(pick_info["ai"]) >= 0 else {"id": "participant", "title": "Participant", "blurb": "{name} took part."}
		var pname: String = String(p.get("name", "?"))
		result.append({
			"peer_id": int(p["peer_id"]),
			"name": pname,
			"color_index": int(p.get("color_index", pi)),
			"award_id": String(a["id"]),
			"title": String(a["title"]),
			"blurb": format_blurb(String(a["blurb"]), pname, float(pick_info["value"]), String(a.get("fmt", "int"))),
			"value": float(pick_info["value"]),
		})
	return result


static func format_blurb(template: String, pname: String, value: float, fmt: String = "int") -> String:
	return template.replace("{name}", pname).replace("{value}", format_value(value, fmt))


static func format_value(value: float, fmt: String) -> String:
	match fmt:
		"secs", "metres", "int":
			return str(int(roundf(value)))
		_:
			return str(snappedf(value, 0.1))


## Empty dict if the player does not qualify, else {value, strength 0..1}.
static func _qualifies(a: Dictionary, pi: int, ps: Array[Dictionary], stats: Dictionary) -> Dictionary:
	var stat: StringName = StringName(String(a.get("stat", "")))
	var mine: float = _val(stats, int(ps[pi]["peer_id"]), stat)
	for r: Variant in a.get("require", []):
		var rd: Dictionary = r as Dictionary
		var rv: float = _val(stats, int(ps[pi]["peer_id"]), StringName(String(rd.get("stat", ""))))
		if rd.has("min") and rv < float(rd["min"]):
			return {}
		if rd.has("max") and rv > float(rd["max"]):
			return {}
	var hi: float = -INF
	var lo: float = INF
	var total: float = 0.0
	for p: Dictionary in ps:
		var v: float = _val(stats, int(p["peer_id"]), stat)
		hi = maxf(hi, v)
		lo = minf(lo, v)
		total += v
	match String(a.get("mode", "")):
		"highest":
			if mine < float(a.get("min", 1.0)) or mine < hi:
				return {}
			return {"value": mine, "strength": mine / maxf(total, 0.001)}
		"lowest":
			if ps.size() < 2 or mine > lo or hi <= lo:
				return {}
			return {"value": mine, "strength": (hi - lo) / maxf(hi, 0.001)}
		"at_least":
			if mine < float(a.get("min", 1.0)):
				return {}
			return {"value": mine, "strength": 0.5}
		"at_most":
			if mine > float(a.get("max", 0.0)):
				return {}
			return {"value": mine, "strength": 0.5}
	return {}


static func _val(stats: Dictionary, peer: int, stat: StringName) -> float:
	var d: Dictionary = stats.get(peer, {})
	return float(d.get(String(stat), d.get(stat, 0.0)))
