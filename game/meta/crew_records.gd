class_name CrewRecords
## Crew stats and the funny records board. Pure functions over a profile Dictionary.
## A record is either the best single run ("max"/"min") or a lifetime total per crew member ("life").

## scope: "player" reads players[].stats, "team" reads report.stats. won_only: only winning runs count.
const DEFS: Array[Dictionary] = [
	{"id": "busted_run", "title": "Frequent Flyer", "blurb": "Most times BUSTED in a single heist", "stat": "busted", "scope": "player", "mode": "max", "unit": "times"},
	{"id": "busted_life", "title": "Knows The Guards By Name", "blurb": "Most times BUSTED, ever", "stat": "busted", "scope": "player", "mode": "life", "unit": "times"},
	{"id": "high_five_run", "title": "Sore Palms", "blurb": "Most high-fives in a single heist", "stat": "high_fives", "scope": "player", "mode": "max", "unit": "high-fives"},
	{"id": "high_five_streak", "title": "Never Left Hanging", "blurb": "Longest run of high-fives that landed", "stat": "high_five_streak", "scope": "player", "mode": "max", "unit": "in a row"},
	{"id": "high_five_air", "title": "The Highest Five", "blurb": "Best high-five, measured in altitude", "stat": "high_five_air_m", "scope": "player", "mode": "max", "unit": "m up"},
	{"id": "revives_life", "title": "Team Mum", "blurb": "Most friends picked up off the floor, ever", "stat": "revives", "scope": "player", "mode": "life", "unit": "pick-ups"},
	{"id": "knockouts_run", "title": "Professional Napper", "blurb": "Most naps taken mid-heist", "stat": "knockouts", "scope": "player", "mode": "max", "unit": "naps"},
	{"id": "loot_kg_run", "title": "Lift With Your Knees", "blurb": "Heaviest haul carried by one hero", "stat": "loot_kg", "scope": "player", "mode": "max", "unit": "kg"},
	{"id": "noise_run", "title": "Subtle As A Brass Band", "blurb": "Most noise made by one hero in a heist", "stat": "noise", "scope": "player", "mode": "max", "unit": "bangs"},
	{"id": "emotes_life", "title": "Has Things To Say", "blurb": "Most emotes, ever", "stat": "emotes", "scope": "player", "mode": "life", "unit": "emotes"},
	{"id": "fastest_win", "title": "In And Out", "blurb": "Fastest heist that actually worked", "stat": "duration_s", "scope": "team", "mode": "min", "unit": "time", "won_only": true},
	{"id": "closest_call", "title": "Plenty Of Time", "blurb": "Least time left on the clock at the getaway", "stat": "collapse_left_s", "scope": "team", "mode": "min", "unit": "s to spare", "won_only": true},
	{"id": "richest_haul", "title": "Drinks Are On Us", "blurb": "Biggest take from one heist", "stat": "cash", "scope": "team", "mode": "max", "unit": "cash"},
	{"id": "alarms_run", "title": "They Know We're Here", "blurb": "Most alarms set off in one heist", "stat": "alarms", "scope": "team", "mode": "max", "unit": "alarms"},
	{"id": "fusions_run", "title": "Better Together", "blurb": "Most fusions in one heist", "stat": "fusions", "scope": "team", "mode": "max", "unit": "fusions"},
]


static func def(id: String) -> Dictionary:
	for d: Dictionary in DEFS:
		if d["id"] == id:
			return d
	return {}


## Adds the run's numbers to the lifetime totals and updates records. Returns the ids of records set or beaten.
static func apply(profile: Dictionary, report: Dictionary) -> Array:
	var stats: Dictionary = profile["stats"]
	var crew: Dictionary = profile["crew"]
	var team: Dictionary = (report["stats"] as Dictionary).duplicate()
	team["cash"] = float(report["cash"])
	team["loot_count"] = float((report["loot"] as Array).size())
	if bool(report["won"]) and float(team.get("alarms", -1.0)) == 0.0:
		team["silent_wins"] = 1.0
	var unix: int = int(report["ended_unix"])
	# Lifetime sums: team numbers, plus every player's numbers added together.
	for k: String in team:
		stats[k] = float(stats.get(k, 0.0)) + float(team[k])
	for p: Dictionary in report["players"]:
		var who: String = p["name"]
		var member: Dictionary = crew.get(who, {"first_unix": unix, "last_unix": unix, "runs": 0, "visits": 0, "stats": {}})
		if not member.get("stats") is Dictionary:
			member["stats"] = {}
		member["runs"] = int(member.get("runs", 0)) + 1
		member["last_unix"] = unix
		for k: String in p["stats"]:
			var v: float = float(p["stats"][k])
			member["stats"][k] = float(member["stats"].get(k, 0.0)) + v
			if not team.has(k):
				stats[k] = float(stats.get(k, 0.0)) + v
		crew[who] = member
	var broken: Array = []
	for d: Dictionary in DEFS:
		if bool(d.get("won_only", false)) and not bool(report["won"]):
			continue
		var best: Dictionary = _candidate(d, report, team, crew)
		if best.is_empty():
			continue
		var old: Dictionary = (profile["records"] as Dictionary).get(d["id"], {})
		var better: bool = old.is_empty()
		if not better:
			better = float(best["value"]) < float(old["value"]) if d["mode"] == "min" else float(best["value"]) > float(old["value"])
		if better:
			best["unix"] = unix
			best["run_id"] = report["run_id"]
			profile["records"][d["id"]] = best
			broken.append(d["id"])
	return broken


## {value, holder} for this record after this run, or {} when nobody did the thing at all.
static func _candidate(d: Dictionary, report: Dictionary, team: Dictionary, crew: Dictionary) -> Dictionary:
	var key: String = d["stat"]
	if d["scope"] == "team":
		if not team.has(key) or (d["mode"] == "max" and float(team[key]) <= 0.0):
			return {}
		return {"value": float(team[key]), "holder": " & ".join(RunReport.crew_names(report))}
	var out: Dictionary = {}
	for p: Dictionary in report["players"]:
		var v: float
		if d["mode"] == "life":
			v = float((crew[p["name"]]["stats"] as Dictionary).get(key, 0.0))
		else:
			v = float((p["stats"] as Dictionary).get(key, 0.0))
		if v > 0.0 and (out.is_empty() or v > float(out["value"])):
			out = {"value": v, "holder": p["name"]}
	return out


## "3 times", "1:42", "12.5 m up": how a record value reads on the board.
static func format_value(d: Dictionary, value: float) -> String:
	if d.get("unit", "") == "time":
		var s: int = int(round(value))
		return "%d:%02d" % [s / 60, s % 60]
	var num: String = str(int(value)) if is_equal_approx(value, round(value)) else "%.1f" % value
	return "%s %s" % [num, d.get("unit", "")]


## Rows for the board, in DEFS order: {id, title, blurb, text, holder, unix, set}.
static func board(profile: Dictionary) -> Array:
	var rows: Array = []
	for d: Dictionary in DEFS:
		var r: Dictionary = (profile["records"] as Dictionary).get(d["id"], {})
		rows.append({
			"id": d["id"], "title": d["title"], "blurb": d["blurb"], "set": not r.is_empty(),
			"text": format_value(d, float(r["value"])) if not r.is_empty() else "nobody yet",
			"holder": String(r.get("holder", "")), "unix": int(r.get("unix", 0)),
		})
	return rows
