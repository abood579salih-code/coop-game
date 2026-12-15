class_name MetaRules
## Unlock rules shared by cosmetics and special trophies. A rule is a small Dictionary from the data files,
## e.g. {"type": "stat", "key": "busted", "value": 25}. See game/meta/README.md for the full list.


static func passes(rule: Dictionary, profile: Dictionary, now_unix: int = 0) -> bool:
	var need: float = float(rule.get("value", 1))
	match String(rule.get("type", "")):
		"starter":
			return true
		"fame_total":
			return float(profile["fame_total"]) >= need
		"runs":
			return float(profile["runs_played"]) >= need
		"wins":
			return float(profile["runs_won"]) >= need
		"wipes":
			return float(profile["wipes"]) >= need
		"villain":
			return float((profile["villains_beaten"] as Dictionary).get(String(rule.get("id", "")), 0)) >= need
		"stat":
			return float((profile["stats"] as Dictionary).get(String(rule.get("key", "")), 0)) >= need
		"record":
			var rec: Dictionary = (profile["records"] as Dictionary).get(String(rule.get("id", "")), {})
			return not rec.is_empty() and float(rec.get("value", 0)) >= need
		"trophies":
			return float((profile["trophies"] as Dictionary).size()) >= need
		"hq_node":
			return (profile["hq_nodes"] as Array).has(String(rule.get("id", "")))
		"crew_size":
			return float((profile["crew"] as Dictionary).size()) >= need
		"photos":
			return float((profile["photos"] as Array).size()) >= need
		"anniversary":
			if now_unix <= 0:
				now_unix = int(Time.get_unix_time_from_system())
			return years_since(int(profile["created_unix"]), now_unix) >= int(rule.get("years", 1))
	return false


## What to show under a locked item. Secret rules stay secret.
static func hint(rule: Dictionary) -> String:
	if bool(rule.get("secret", false)):
		return "???"
	var v: int = int(rule.get("value", 1))
	match String(rule.get("type", "")):
		"starter":
			return "Yours from day one"
		"fame_total":
			return "Earn %d Fame in total" % v
		"runs":
			return "Play %d heist%s" % [v, "" if v == 1 else "s"]
		"wins":
			return "Pull off %d heist%s" % [v, "" if v == 1 else "s"]
		"wipes":
			return "Get the whole crew caught %s" % ("once" if v == 1 else "%d times" % v)
		"villain":
			return "Rob %s" % String(rule.get("id", "someone")).capitalize()
		"stat":
			return "Crew total: %d %s" % [v, String(rule.get("key", "")).replace("_", " ")]
		"record":
			return "Set the %s record at %d or more" % [String(rule.get("id", "")).replace("_", " "), v]
		"trophies":
			return "Fill %d trophy spots" % v
		"hq_node":
			return "Buy an HQ upgrade"
		"crew_size":
			return "Play with %d different friends" % v
		"photos":
			return "Take %d photo%s" % [v, "" if v == 1 else "s"]
		"anniversary":
			var y: int = int(rule.get("years", 1))
			return "Come back when the HQ is %d year%s old" % [y, "" if y == 1 else "s"]
	return "???"


## Whole years between two unix times, by calendar date (local time does not matter at this grain).
static func years_since(from_unix: int, to_unix: int) -> int:
	var a: Dictionary = Time.get_datetime_dict_from_unix_time(from_unix)
	var b: Dictionary = Time.get_datetime_dict_from_unix_time(to_unix)
	var years: int = int(b["year"]) - int(a["year"])
	if int(b["month"]) < int(a["month"]) or (int(b["month"]) == int(a["month"]) and int(b["day"]) < int(a["day"])):
		years -= 1
	return maxi(0, years)


## True on the month and day the HQ was founded, from the first anniversary on.
static func is_anniversary(created_unix: int, now_unix: int) -> bool:
	var a: Dictionary = Time.get_datetime_dict_from_unix_time(created_unix)
	var b: Dictionary = Time.get_datetime_dict_from_unix_time(now_unix)
	return int(b["year"]) > int(a["year"]) and int(a["month"]) == int(b["month"]) and int(a["day"]) == int(b["day"])
