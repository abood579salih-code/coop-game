class_name EndingSequence
extends RefCounted
## Pure data for the four endings and the credits roll (game/campaign/endings.json). `cards()` returns the ordered list
## of cards the EndingCards player (or any other UI) consumes:
##   story cards from the json, then the Scrapbook credits (one card per run with the crew's own photo, then a
##   developer card with the crew names under the developer names), then the end card.
## Card: {kind: "title"|"text"|"photo"|"dev"|"end", title, text, caption, music, silent, hold, photo: {...}|null}
## `photo` (when present) = {file, thumb, unix, crew[], run_id, headline, date} and may point at a file that is gone:
## players must cope (EndingCards draws a newspaper stand-in).
## No autoloads: works in headless tests and in menus.

const DATA_PATH: String = "res://campaign/endings.json"
const READ_SECONDS_PER_CHAR: float = 0.045
const MIN_HOLD: float = 3.2
const MAX_HOLD: float = 7.0
const MONTHS: Array[String] = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]

static var _cache: Dictionary = {}


static func load_data() -> Dictionary:
	if _cache.is_empty():
		var f: FileAccess = FileAccess.open(DATA_PATH, FileAccess.READ)
		if f != null:
			var parsed: Variant = JSON.parse_string(f.get_as_text())
			if parsed is Dictionary:
				_cache = parsed
	return _cache


static func ending_ids() -> Array[String]:
	var out: Array[String] = []
	for k: Variant in (load_data().get("endings", {}) as Dictionary):
		out.append(String(k))
	return out


static func ending_name(ending_id: String) -> String:
	return String(((load_data().get("endings", {}) as Dictionary).get(ending_id, {}) as Dictionary).get("name", ending_id))


## Music cue for the credits of this ending ("silence" for the Big Shush).
static func credits_music(ending_id: String) -> String:
	return String(_ending(ending_id).get("credits_music", "theme_full_band"))


## The whole ordered card list for an ending. `names` = players in the room (credits "starring" line); empty = the
## profile's crew book, most heists first.
static func cards(ending_id: String, profile: Dictionary, names: Array = []) -> Array[Dictionary]:
	var e: Dictionary = _ending(ending_id)
	var out: Array[Dictionary] = []
	if e.is_empty():
		return out
	var vars: Dictionary = {"crew": CampaignState.crew_name(profile), "runs": str(maxi(1, CampaignState.runs_together(profile, names)))}
	for raw: Variant in (e.get("story", []) as Array):
		out.append(_finish(raw as Dictionary, vars, profile))
	var silent: bool = bool(e.get("credits_silent", false))
	var music: String = String(e.get("credits_music", ""))
	out.append_array(credits_cards(profile, names, silent, music))
	if e.get("end") is Dictionary:
		out.append(_finish(e["end"] as Dictionary, vars, profile))
	return out


## The Scrapbook credits: one photo card per run (oldest first, thinned to max_photos, first and last kept), then a
## developer card with the crew names beneath. Without any photo or page it is one joke card, never an empty roll.
static func credits_cards(profile: Dictionary, names: Array = [], silent: bool = false, music: String = "theme_full_band") -> Array[Dictionary]:
	var cfg: Dictionary = load_data().get("credits", {})
	var out: Array[Dictionary] = []
	var rows: Array[Dictionary] = _credit_rows(profile)
	rows = _thin(rows, int(cfg.get("max_photos", 16)))
	var first: bool = true
	for row: Dictionary in rows:
		var card: Dictionary = {
			"kind": "photo", "title": String(row["title"]), "text": String(row["crew"]), "caption": String(row["headline"]),
			"sub": String(row["date"]), "photo": row["photo"], "silent": silent, "hold": float(cfg.get("photo_hold", 3.6)),
		}
		if first and music != "":
			card["music"] = music
			first = false
		out.append(card)
	if rows.is_empty():
		out.append({"kind": "text", "text": String(cfg.get("empty_text", "")), "silent": silent, "hold": 4.0, "music": music})
	out.append(_dev_card(profile, names, silent, float(cfg.get("dev_hold", 6.0))))
	return out


## Crew names for the "starring" list: given names, else the crew book by heists played (most first), at most 8.
static func crew_names(profile: Dictionary, names: Array = []) -> Array[String]:
	var out: Array[String] = []
	if not names.is_empty():
		for n: Variant in names:
			out.append(String(n))
		return out
	var book: Dictionary = profile.get("crew", {}) if profile.get("crew") is Dictionary else {}
	var rows: Array = []
	for n: Variant in book:
		rows.append([String(n), int((book[n] as Dictionary).get("runs", 0)) if book[n] is Dictionary else 0])
	rows.sort_custom(func(a: Array, b: Array) -> bool: return a[1] > b[1] if a[1] != b[1] else String(a[0]) < String(b[0]))
	for r: Array in rows:
		if out.size() < 8:
			out.append(String(r[0]))
	return out


## Resolves a photo slot ("latest", "first", "run:N" (Nth heist), "random") against the profile. {} if none.
static func resolve_photo(slot: String, profile: Dictionary) -> Dictionary:
	var rows: Array[Dictionary] = _credit_rows(profile)
	if rows.is_empty() or slot == "":
		return {}
	if slot == "latest":
		return rows[rows.size() - 1]["photo"]
	if slot == "first":
		return rows[0]["photo"]
	if slot.begins_with("run:"):
		var i: int = int(slot.trim_prefix("run:")) - 1
		return rows[i]["photo"] if i >= 0 and i < rows.size() else {}
	if slot == "random":
		return rows[int(profile.get("runs_played", 0)) % rows.size()]["photo"]
	return {}


## Seconds a card should stay up: its own `hold`, else by text length, clamped.
static func hold_for(card: Dictionary) -> float:
	var h: float = float(card.get("hold", 0.0))
	if h > 0.0:
		return h
	var n: int = String(card.get("text", "")).length() + String(card.get("title", "")).length()
	return clampf(MIN_HOLD + n * READ_SECONDS_PER_CHAR - 1.0, MIN_HOLD, MAX_HOLD)


## Problems in endings.json; empty = fine.
static func validate(data: Dictionary) -> PackedStringArray:
	var bad: PackedStringArray = PackedStringArray()
	var ends: Dictionary = data.get("endings", {})
	for id: String in CampaignState.ENDINGS:
		if not ends.has(id):
			bad.append("ending %s missing" % id)
			continue
		var e: Dictionary = ends[id]
		if (e.get("story", []) as Array).size() < 3:
			bad.append("%s has fewer than 3 story cards" % id)
		if not e.get("end") is Dictionary:
			bad.append("%s has no end card" % id)
		var all: Array = (e.get("story", []) as Array).duplicate()
		if e.get("end") is Dictionary:
			all.append(e["end"])
		for c: Variant in all:
			var d: Dictionary = c as Dictionary
			if not ["title", "text", "end"].has(String(d.get("kind", ""))):
				bad.append("%s: bad card kind %s" % [id, d.get("kind", "?")])
			if String(d.get("text", "")).strip_edges().is_empty() and String(d.get("title", "")).strip_edges().is_empty():
				bad.append("%s: empty card" % id)
			var t: String = String(d.get("text", "")) + String(d.get("title", "")) + String(d.get("caption", ""))
			for ph: String in RunBeats.placeholders_in(t):
				if not ["crew", "runs"].has(ph):
					bad.append("%s: unknown placeholder {%s}" % [id, ph])
			if String(d.get("photo", "")) != "" and not (["latest", "first", "random"].has(String(d["photo"])) or String(d["photo"]).begins_with("run:")):
				bad.append("%s: bad photo slot %s" % [id, d["photo"]])
	return bad


# --- internals ---------------------------------------------------------------------------------------------------

static func _ending(ending_id: String) -> Dictionary:
	var e: Variant = (load_data().get("endings", {}) as Dictionary).get(ending_id, {})
	return e if e is Dictionary else {}


static func _finish(raw: Dictionary, vars: Dictionary, profile: Dictionary) -> Dictionary:
	var card: Dictionary = raw.duplicate(true)
	for k: String in ["title", "text", "caption"]:
		if card.has(k):
			card[k] = RunBeats.fill(String(card[k]), vars)
	card["photo"] = resolve_photo(String(card.get("photo", "")), profile) if String(card.get("photo", "")) != "" else {}
	card["silent"] = bool(card.get("silent", false))
	return card


static func _dev_card(profile: Dictionary, names: Array, silent: bool, hold: float) -> Dictionary:
	var devs: Array = []
	for d: Variant in (load_data().get("developer_credits", []) as Array):
		devs.append(d)
	return {"kind": "dev", "title": "CREDITS", "developers": devs, "crew": crew_names(profile, names), "silent": silent, "hold": hold}


## One row per heist that has a photo or at least a front page, oldest first.
static func _credit_rows(profile: Dictionary) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var photos: Array = profile.get("photos", []) if profile.get("photos") is Array else []
	var pages: Array = profile.get("pages", []) if profile.get("pages") is Array else []
	var history: Array = profile.get("history", []) if profile.get("history") is Array else []
	var by_photo: Dictionary = {}
	for ph: Variant in photos:
		if ph is Dictionary and not by_photo.has(String((ph as Dictionary).get("run_id", ""))):
			by_photo[String((ph as Dictionary).get("run_id", ""))] = ph
	var by_page: Dictionary = {}
	for pg: Variant in pages:
		if pg is Dictionary:
			by_page[String((pg as Dictionary).get("run_id", ""))] = pg
	var n: int = 0
	for h: Variant in history:
		if not h is Dictionary:
			continue
		n += 1
		var row: Dictionary = h
		var rid: String = String(row.get("run_id", ""))
		var photo: Dictionary = by_photo.get(rid, {})
		var page: Dictionary = by_page.get(rid, {})
		if photo.is_empty() and page.is_empty():
			continue
		var villain: String = CampaignState.villain_name(String(row.get("villain", ""))).to_upper()
		var unix: int = int(row.get("unix", photo.get("unix", 0)))
		var crew: Array = photo.get("crew", page.get("crew", []))
		var title: String = "HEIST %d: %s" % [n, villain] if villain != "" else "HEIST %d" % n
		if not bool(row.get("won", false)):
			title += " (BUSTED)"
		var info: Dictionary = {
			"file": String(photo.get("file", "")), "thumb": String(photo.get("thumb", "")), "unix": unix,
			"crew": crew, "run_id": rid, "headline": String(page.get("headline", "")), "date": date_text(unix),
		}
		rows.append({"title": title, "crew": _join_names(crew), "headline": String(page.get("headline", "")), "date": date_text(unix), "photo": info})
	return rows


static func _thin(rows: Array[Dictionary], cap: int) -> Array[Dictionary]:
	if cap < 2 or rows.size() <= cap:
		return rows
	var out: Array[Dictionary] = []
	for i: int in cap:
		out.append(rows[int(round(float(i) * (rows.size() - 1) / float(cap - 1)))])
	return out


static func _join_names(names: Array) -> String:
	var parts: Array[String] = []
	for n: Variant in names:
		parts.append(String(n))
	if parts.size() <= 1:
		return "".join(parts)
	return ", ".join(parts.slice(0, parts.size() - 1)) + " & " + parts[parts.size() - 1]


static func date_text(unix: int) -> String:
	if unix <= 0:
		return ""
	var d: Dictionary = Time.get_datetime_dict_from_unix_time(unix)
	return "%d %s %d" % [int(d["day"]), MONTHS[int(d["month"]) - 1], int(d["year"])]
