class_name HqState
extends RefCounted
## The small dictionary the HOST sends to every peer so each client's HQ shows the same room: Fame, owned branches
## (tube lights), newest front page (drying line), the host's latest hat (roof pigeon), crew mug tallies, anniversary.
## Panels are local UI; this is display state only. Pure, no autoloads.


static func from_profile(profile: Dictionary, now_unix: int = 0) -> Dictionary:
	var owned: Array = (profile["hq_nodes"] as Array).duplicate()
	var branches: Dictionary = {}
	for b: String in HqLayout.BRANCH_ORDER:
		branches[b] = false
	for id: String in owned:
		var b2: String = String(HqTree.node(id).get("branch", ""))
		if b2 != "":
			branches[b2] = true
	var pages: Array = profile.get("pages", [])
	var eq: Dictionary = (profile["cosmetics"] as Dictionary)["equipped"]
	var crew: Dictionary = {}
	for n: String in (profile["crew"] as Dictionary):
		crew[n] = int((profile["crew"][n] as Dictionary).get("runs", 0))
	var first: int = first_heist_unix(profile)
	return {
		"fame": int(profile["fame"]),
		"owned": owned,
		"branches": branches,
		"newest_page": pages[pages.size() - 1] if pages.size() > 0 else {},
		"page_count": pages.size(),
		"hat": String(eq.get("hat", "")),
		"colour": String(eq.get("colour", "")),
		"newest_hat": newest_hat(profile),
		"crew": crew,
		"first_heist_unix": first,
		"anniversary": is_anniversary(first, now_unix),
		"last_outcome": String(pages[pages.size() - 1].get("outcome", "")) if pages.size() > 0 else "",
	}


## The hat unlocked most recently: the last owned hat in the owned list (the list grows as items unlock), else the equipped one.
static func newest_hat(profile: Dictionary) -> String:
	var owned: Array = (profile["cosmetics"] as Dictionary)["owned"]
	for i: int in range(owned.size() - 1, -1, -1):
		if String(Cosmetics.item(String(owned[i])).get("kind", "")) == "hat":
			return String(owned[i])
	return String((profile["cosmetics"] as Dictionary)["equipped"].get("hat", ""))


static func first_heist_unix(profile: Dictionary) -> int:
	var best: int = 0
	for n: String in (profile["crew"] as Dictionary):
		var f: int = int((profile["crew"][n] as Dictionary).get("first_unix", 0))
		if f > 0 and (best == 0 or f < best):
			best = f
	var pages: Array = profile.get("pages", [])
	for pg: Variant in pages:
		var u: int = int((pg as Dictionary).get("unix", 0))
		if u > 0 and (best == 0 or u < best):
			best = u
	return best


## True on the calendar day (month and day) of the crew's first heist, from the first anniversary on.
static func is_anniversary(first_unix: int, now_unix: int) -> bool:
	if first_unix <= 0 or now_unix <= 0:
		return false
	var a: Dictionary = Time.get_datetime_dict_from_unix_time(first_unix)
	var b: Dictionary = Time.get_datetime_dict_from_unix_time(now_unix)
	return int(b["year"]) > int(a["year"]) and int(a["month"]) == int(b["month"]) and int(a["day"]) == int(b["day"])
