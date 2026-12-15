class_name StoryData
extends RefCounted
## Pure helpers for the level 01 story layer: loading story_01.json, caption timing, headline picking, cell -> world.
## No autoloads here, so `godot -s` unit tests can use it (tests/test_story_01.gd).

const PATH: String = "res://levels/level_01/story/story_01.json"
const MAX_LINE: int = 90
## Caption on screen time: a base plus reading time, clamped. ~15 characters per second, the usual subtitle pace.
const CAPTION_BASE: float = 1.0
const CAPTION_PER_CHAR: float = 0.065
const CAPTION_MIN: float = 2.2
const CAPTION_MAX: float = 7.0
const CAPTION_GAP: float = 0.25 ## pause between two queued lines

## The 11 planned comedy beats of docs/levels/level_01_opening_night.md, in its order.
const BEAT_IDS: Array[String] = ["truck_jingle", "plaques", "turnstile_bump", "no_launching", "mo_donut", "swap_bonk",
	"grown_stuck", "phase_drop", "statue_ramp", "plush_wave", "headlines"]


static func load_data(path: String = PATH) -> Dictionary:
	if not FileAccess.file_exists(path):
		push_error("StoryData: missing %s" % path)
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if parsed is Dictionary else {}


static func caption_seconds(text: String) -> float:
	return clampf(CAPTION_BASE + float(text.length()) * CAPTION_PER_CHAR, CAPTION_MIN, CAPTION_MAX)


## Level JSON cell [col, row] at height y -> world position (cell centre, 2 m cells).
static func cell_to_world(cell: Array, y: float = 0.0) -> Vector3:
	return Vector3(float(cell[0]) * 2.0 + 1.0, y, float(cell[1]) * 2.0 + 1.0)


## Centre of a level JSON rect [c0, r0, c1, r1] (inclusive cells).
static func rect_center(rect: Array, y: float = 0.0) -> Vector3:
	return Vector3((float(rect[0]) + float(rect[2])) + 1.0, y, (float(rect[1]) + float(rect[3])) + 1.0)


## XZ rectangle covered by a level JSON rect, in metres.
static func rect_xz(rect: Array) -> Rect2:
	return Rect2(float(rect[0]) * 2.0, float(rect[1]) * 2.0, (float(rect[2]) - float(rect[0]) + 1.0) * 2.0,
		(float(rect[3]) - float(rect[1]) + 1.0) * 2.0)


static func speaker_name(d: Dictionary, speaker: String) -> String:
	return str(d.get("speakers", {}).get(speaker, {}).get("name", speaker.capitalize()))


static func speaker_color(d: Dictionary, speaker: String) -> Color:
	return Color(str(d.get("speakers", {}).get(speaker, {}).get("color", "edf2f4")))


## Every displayable line in the data (for validation): [{where, text}].
static func all_lines(d: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	_walk(d, "", out)
	return out


static func _walk(v: Variant, where: String, out: Array[Dictionary]) -> void:
	if v is Dictionary:
		for k: String in (v as Dictionary):
			if k == "_doc" or k == "speakers" or k == "when" or k == "anchor" or k == "id" or k == "title":
				continue
			var child: Variant = (v as Dictionary)[k]
			if child is String and k in ["text", "title_card", "main", "prompt", "masthead", "sign_no_launching"]:
				out.append({"where": "%s.%s" % [where, k], "text": child})
			else:
				_walk(child, "%s.%s" % [where, k], out)
	elif v is Array:
		for i: int in (v as Array).size():
			var child: Variant = (v as Array)[i]
			if child is String:
				out.append({"where": "%s[%d]" % [where, i], "text": child})
			else:
				_walk(child, "%s[%d]" % [where, i], out)


## Problems with the data (empty = fine): lines over 90 characters, repeated lines, unknown speakers, missing beats.
static func validate(d: Dictionary) -> Array[String]:
	var problems: Array[String] = []
	var seen: Dictionary = {}
	for l: Dictionary in all_lines(d):
		var t: String = str(l["text"])
		if t.length() > MAX_LINE:
			problems.append("%s is %d characters (max %d)" % [l["where"], t.length(), MAX_LINE])
		if t.strip_edges() == "":
			problems.append("%s is empty" % l["where"])
		if seen.has(t):
			problems.append("%s repeats %s" % [l["where"], seen[t]])
		seen[t] = l["where"]
	var speakers: Dictionary = d.get("speakers", {})
	for group: String in ["beats", "intercom"]:
		for k: String in d.get(group, {}):
			var entry: Variant = d[group][k]
			var lists: Array = []
			if entry is Array:
				lists.append(entry)
			elif entry is Dictionary:
				for lk: String in (entry as Dictionary):
					if lk.ends_with("lines"):
						lists.append(entry[lk])
			for lst: Array in lists:
				for line: Dictionary in lst:
					if not speakers.has(str(line.get("speaker", ""))):
						problems.append("%s.%s: unknown speaker %s" % [group, k, line.get("speaker", "")])
	for id: String in BEAT_IDS:
		if not d.get("beats", {}).has(id):
			problems.append("beat %s missing" % id)
	return problems


## Front page for the debrief: [main headline, sub 1, sub 2]. Every headline whose `when` tags are all in `facts` is a
## candidate; the main headline is the heaviest candidate (ties broken by `seed`), subs are the next two.
static func pick_headlines(d: Dictionary, facts: Dictionary, seed: int = 0) -> Array[String]:
	var cands: Array[Dictionary] = []
	for h: Dictionary in d.get("newspaper", {}).get("headlines", []):
		var ok: bool = true
		for tag: String in h.get("when", []):
			if not bool(facts.get(tag, false)):
				ok = false
				break
		if ok:
			cands.append(h)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed
	var keyed: Array[Dictionary] = []
	for h: Dictionary in cands:
		keyed.append({"text": str(h["text"]), "k": float(h.get("weight", 1)) + rng.randf() * 0.5})
	keyed.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["k"]) > float(b["k"]))
	var out: Array[String] = []
	for i: int in mini(3, keyed.size()):
		out.append(str(keyed[i]["text"]))
	return out
