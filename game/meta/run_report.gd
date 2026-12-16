class_name RunReport
## The one hand-off between a heist and the home base: a plain Dictionary the host fills in when a run ends
## and sends to every player (see RunRelay). Everything is optional except `won`; unknown stat keys are kept,
## so gameplay code can start counting something new without touching game/meta/.
##
## {
##   "run_id": String,            unique per run (make() fills it)
##   "ended_unix": int,
##   "level": "level_01", "villain": "collector",
##   "won": bool,                 at least one hero got out
##   "rank": "S".."D", "score": int, "cash": int, "fame": int (0 = let Meta work it out), "heat": int,
##   "prize": String,             display name of the vault prize, "" if not taken
##   "loot": [loot ids from economy.json],
##   "abandoned": bool,           the crew quit to menu (newspaper says ABANDONED, nothing is lost)
##   "rescued": [hero ids],       heroes freed this run, e.g. "telepath" (sets flag rescued_telepath)
##   "awards": [{"title": String, "who": String}],  caper awards, best first (newspaper uses the first)
##   "escape": "zipline",
##   "stats": {team numbers: duration_s, alarms, fusions, collapse_left_s, ...},
##   "players": [{"name": String, "extracted": bool, "stats": {busted, knockouts, revives, high_fives,
##                 high_five_streak, high_five_air_m, loot_kg, noise, emotes, ...}}]
## }

const RANKS: Array[String] = ["D", "C", "B", "A", "S"]


static func make(won: bool, villain: String = "", level: String = "") -> Dictionary:
	var now: int = int(Time.get_unix_time_from_system())
	return sanitize({"run_id": "%d-%d" % [now, randi() % 100000], "ended_unix": now, "won": won, "villain": villain, "level": level})


static func add_player(report: Dictionary, player_name: String, stats: Dictionary = {}, extracted: bool = true) -> void:
	(report["players"] as Array).append({"name": player_name.left(16), "extracted": extracted, "stats": _numbers(stats)})


## Fills gaps and fixes types. Safe to call on anything that came over the network.
static func sanitize(raw: Variant) -> Dictionary:
	var d: Dictionary = raw if raw is Dictionary else {}
	var now: int = int(Time.get_unix_time_from_system())
	var out: Dictionary = {
		"run_id": _s(d, "run_id", 40),
		"ended_unix": _i(d, "ended_unix", now),
		"level": _s(d, "level", 32),
		"villain": _s(d, "villain", 32),
		"won": bool(d.get("won", false)) if (d.get("won", false) is bool or d.get("won", false) is float or d.get("won", false) is int) else false,
		"rank": _s(d, "rank", 1).to_upper(),
		"score": _i(d, "score", 0),
		"cash": _i(d, "cash", 0),
		"fame": _i(d, "fame", 0),
		"heat": clampi(_i(d, "heat", 0), 0, 10),
		"prize": _s(d, "prize", 48),
		"escape": _s(d, "escape", 32),
		"loot": [],
		"abandoned": bool(d["abandoned"]) if d.get("abandoned") is bool else false,
		"rescued": [],
		"awards": [],
		"stats": _numbers(d.get("stats", {})),
		"players": [],
	}
	if out["run_id"] == "":
		out["run_id"] = "%d-x" % out["ended_unix"]
	if not RANKS.has(out["rank"]):
		out["rank"] = ""
	if d.get("loot") is Array:
		for x: Variant in d["loot"]:
			if x is String and (out["loot"] as Array).size() < 64:
				out["loot"].append((x as String).left(40))
	if d.get("rescued") is Array:
		for x: Variant in d["rescued"]:
			if x is String and (out["rescued"] as Array).size() < 8:
				out["rescued"].append((x as String).left(32))
	if d.get("awards") is Array:
		for a: Variant in d["awards"]:
			if a is Dictionary and (out["awards"] as Array).size() < 8 and _s(a, "title", 40) != "":
				out["awards"].append({"title": _s(a, "title", 40), "who": _s(a, "who", 16)})
	if d.get("players") is Array:
		for p: Variant in d["players"]:
			if p is Dictionary and (out["players"] as Array).size() < 4:
				var n: String = _s(p, "name", 16)
				out["players"].append({"name": n if n != "" else "Someone", "extracted": bool(p.get("extracted", true)) if p.get("extracted", true) is bool else true, "stats": _numbers(p.get("stats", {}))})
	return out


static func crew_names(report: Dictionary) -> Array:
	var out: Array = []
	for p: Dictionary in report.get("players", []):
		out.append(p["name"])
	return out


## Whole crew lost: nobody extracted.
static func is_wipe(report: Dictionary) -> bool:
	return not bool(report.get("won", false))


static func _numbers(v: Variant) -> Dictionary:
	var out: Dictionary = {}
	if v is Dictionary:
		for k: Variant in v:
			if k is String and (v[k] is float or v[k] is int) and out.size() < 64 and is_finite(float(v[k])):
				out[k] = float(v[k])
	return out


static func _s(d: Dictionary, k: String, max_len: int) -> String:
	return (d[k] as String).left(max_len) if d.get(k) is String else ""


static func _i(d: Dictionary, k: String, default: int) -> int:
	return int(d[k]) if (d.get(k) is float or d.get(k) is int) else default
