class_name MetaProfile
## The save file's shape. A profile is a plain Dictionary (so it round-trips through JSON); this class only
## knows how to make a fresh one and how to repair one read from disk (missing keys, wrong types, old versions).
## One profile per player per computer: your own unlocks, your own HQ, your crew's shared memories as you saw them.

const VERSION: int = 1
const MAX_PAGES: int = 50
const MAX_PHOTOS: int = 500
const MAX_HISTORY: int = 400
const EMOTE_SLOTS: int = 4


static func fresh(now_unix: int) -> Dictionary:
	return {
		"version": VERSION,
		"created_unix": now_unix,
		"last_played_unix": now_unix,
		"fame": 0, ## spendable
		"fame_total": 0, ## lifetime, never goes down
		"runs_played": 0,
		"runs_won": 0,
		"wipes": 0,
		"hq_nodes": [], ## owned meta_hq.json node ids
		"flags": {}, ## e.g. rescued_telepath: true
		"villains_beaten": {}, ## villain id -> times
		"stats": {}, ## lifetime crew sums, stat key -> number
		"crew": {}, ## friend name -> {first_unix, last_unix, runs, visits, stats{}}
		"records": {}, ## record id -> {value, holder, unix, run_id}
		"trophies": {}, ## trophy id -> {count, first_unix, crew[], run_id}
		"pages": [], ## newspaper front pages, oldest first
		"photos": [], ## {file, thumb, unix, level, crew[], run_id}
		"history": [], ## compact run rows, oldest first
		"seen_runs": [], ## run ids already counted (last 50)
		"capsules": [], ## time capsule notes
		"cosmetics": {"owned": [], "equipped": {"hat": "", "colour": "", "emotes": []}},
	}


## Returns a profile that is safe to use whatever `raw` was. Unknown keys are kept (forward compatibility).
static func sanitize(raw: Variant, now_unix: int) -> Dictionary:
	var out: Dictionary = fresh(now_unix)
	if not raw is Dictionary:
		return out
	var d: Dictionary = raw
	for k: Variant in d:
		if not out.has(k):
			out[k] = d[k]
	for k: String in ["created_unix", "last_played_unix", "fame", "fame_total", "runs_played", "runs_won", "wipes"]:
		if d.has(k) and (d[k] is float or d[k] is int):
			out[k] = maxi(0, int(d[k]))
	for k: String in ["flags", "villains_beaten", "stats", "crew", "records", "trophies"]:
		if d.get(k) is Dictionary:
			out[k] = d[k]
	for k: String in ["hq_nodes", "pages", "photos", "history", "seen_runs", "capsules"]:
		if d.get(k) is Array:
			out[k] = d[k]
	out["hq_nodes"] = _strings(out["hq_nodes"])
	out["seen_runs"] = _strings(out["seen_runs"])
	out["pages"] = _dicts(out["pages"], MAX_PAGES)
	for page: Dictionary in out["pages"]: # JSON reads every number back as a float
		for k: String in ["seed", "unix"]:
			if page.get(k) is float:
				page[k] = int(page[k])
	out["photos"] = _dicts(out["photos"], MAX_PHOTOS)
	out["history"] = _dicts(out["history"], MAX_HISTORY)
	out["capsules"] = _dicts(out["capsules"], 100)
	for k: String in ["crew", "records", "trophies"]:
		var clean: Dictionary = {}
		for name: Variant in out[k]:
			if out[k][name] is Dictionary:
				clean[String(name)] = out[k][name]
		out[k] = clean
	var cos: Dictionary = d["cosmetics"] if d.get("cosmetics") is Dictionary else {}
	var eq: Dictionary = cos["equipped"] if cos.get("equipped") is Dictionary else {}
	out["cosmetics"] = {
		"owned": _strings(cos.get("owned", [])),
		"equipped": {
			"hat": String(eq.get("hat", "")) if eq.get("hat", "") is String else "",
			"colour": String(eq.get("colour", "")) if eq.get("colour", "") is String else "",
			"emotes": _strings(eq.get("emotes", [])).slice(0, EMOTE_SLOTS),
		},
	}
	out["fame_total"] = maxi(int(out["fame_total"]), int(out["fame"]))
	out["version"] = VERSION
	return out


static func _strings(v: Variant) -> Array:
	var out: Array = []
	if v is Array:
		for x: Variant in v:
			if x is String and not out.has(x):
				out.append(x)
	return out


static func _dicts(v: Variant, cap: int) -> Array:
	var out: Array = []
	if v is Array:
		for x: Variant in v:
			if x is Dictionary:
				out.append(x)
	return out.slice(maxi(0, out.size() - cap))
