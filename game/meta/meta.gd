class_name Meta
## Facade for everything between heists: the profile on disk, run submission, HQ, cosmetics, trophies, scrapbook.
## Static and pure RefCounted (no autoloads, no Net/Log), so tests and menus can use it from anywhere.
## See game/meta/README.md.

const MAX_SCRAPBOOK: int = 50
const MAX_SEEN_RUNS: int = 50
const WIPE_FAME_SHARE: float = 0.25
const WIPE_FAME_MIN: int = 30
const RANK_BASE: Dictionary = {"S": 800, "A": 520, "B": 320, "C": 180, "D": 80}
const HEAT_BONUS_PCT: int = 8

static var save_path: String = MetaSave.DEFAULT_PATH
static var _profile: Dictionary = {}


## Reads the profile from save_path (fresh one if none), repairs it, and keeps it as the current profile.
static func load_profile() -> Dictionary:
	_profile = MetaProfile.sanitize(MetaSave.read(save_path), _now())
	return _profile


## The current profile (loads it first if needed).
static func profile() -> Dictionary:
	if _profile.is_empty():
		load_profile()
	return _profile


## Replaces the current profile (tests, or a fresh start). Does not write.
static func set_profile(p: Dictionary) -> void:
	_profile = MetaProfile.sanitize(p, _now())


static func save_profile() -> Error:
	return MetaSave.write(profile(), save_path)


## Counts one finished heist: Fame, stats, records, trophies, cosmetic unlocks, a scrapbook page. Saves the profile.
## Returns the result dictionary of apply_run. Safe to call twice with the same run_id (the second call counts nothing).
static func submit_run(report: Dictionary) -> Dictionary:
	var result: Dictionary = apply_run(profile(), report)
	if result["counted"]:
		save_profile()
	return result


## Pure version of submit_run: mutates `p` only, never touches disk. `now_unix` 0 = use the report's own end time.
## Result: {counted, fame_earned, fame_total, new_trophies[], unlocks[], records[], page{}, page_index, outcome}
static func apply_run(p: Dictionary, raw_report: Dictionary, now_unix: int = 0) -> Dictionary:
	var report: Dictionary = RunReport.sanitize(raw_report)
	var result: Dictionary = {"counted": false, "fame_earned": 0, "fame_total": int(p["fame_total"]), "new_trophies": [], "unlocks": [], "records": [], "page": {}, "page_index": -1, "outcome": Newspaper.outcome_of(report)}
	var seen: Array = p["seen_runs"]
	if seen.has(report["run_id"]):
		return result
	seen.append(report["run_id"])
	while seen.size() > MAX_SEEN_RUNS:
		seen.pop_front()
	var won: bool = bool(report["won"])
	var fame: int = fame_for(report)
	p["last_played_unix"] = int(report["ended_unix"])
	p["runs_played"] = int(p["runs_played"]) + 1
	p["fame"] = int(p["fame"]) + fame
	p["fame_total"] = int(p["fame_total"]) + fame
	if won:
		p["runs_won"] = int(p["runs_won"]) + 1
		var v: String = report["villain"]
		if v != "":
			p["villains_beaten"][v] = int(p["villains_beaten"].get(v, 0)) + 1
	else:
		p["wipes"] = int(p["wipes"]) + 1
	for hero: String in report["rescued"]:
		p["flags"]["rescued_" + hero] = true
	result["records"] = CrewRecords.apply(p, report)
	result["new_trophies"] = Trophies.award(p, report)
	result["unlocks"] = Cosmetics.refresh(p, now_unix if now_unix > 0 else int(report["ended_unix"]))
	var page: Dictionary = Newspaper.make_front_page(report)
	var pages: Array = p["pages"]
	pages.append(page)
	while pages.size() > MAX_SCRAPBOOK:
		pages.pop_front()
	var history: Array = p["history"]
	history.append({"run_id": report["run_id"], "unix": report["ended_unix"], "level": report["level"], "villain": report["villain"], "won": won, "rank": report["rank"], "fame": fame, "cash": report["cash"]})
	while history.size() > MetaProfile.MAX_HISTORY:
		history.pop_front()
	result["counted"] = true
	result["fame_earned"] = fame
	result["fame_total"] = int(p["fame_total"])
	result["page"] = page
	result["page_index"] = pages.size() - 1
	return result


## Fame for a run: the report's own number when it has one, else the economy formula
## (rank base + score/100, plus 8% per heat level); a wipe pays 25% of that, at least 30.
static func fame_for(report: Dictionary) -> int:
	var fame: int = int(report.get("fame", 0))
	if fame <= 0:
		var base: int = int(RANK_BASE.get(String(report.get("rank", "D")), RANK_BASE["D"])) + int(report.get("score", 0)) / 100
		fame = int(round(base * (1.0 + HEAT_BONUS_PCT * int(report.get("heat", 0)) / 100.0)))
		if not bool(report.get("won", false)):
			fame = int(fame * WIPE_FAME_SHARE)
	if not bool(report.get("won", false)):
		fame = maxi(fame, WIPE_FAME_MIN)
	return fame


# --- scrapbook, HQ, cosmetics, trophies: thin pass-throughs on the current profile -------------------------------

static func scrapbook() -> Array:
	return profile()["pages"]


static func hq_buy(node_id: String) -> Dictionary:
	var r: Dictionary = HqTree.buy(profile(), node_id)
	if r["ok"]:
		save_profile()
	return r


static func equip(cosmetic_id: String) -> bool:
	var ok: bool = Cosmetics.equip(profile(), cosmetic_id)
	if ok:
		save_profile()
	return ok


static func trophy_room() -> Array:
	return Trophies.room(profile())


static func record_board() -> Array:
	return CrewRecords.board(profile())


static func _now() -> int:
	return int(Time.get_unix_time_from_system())
