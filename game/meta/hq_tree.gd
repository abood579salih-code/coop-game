class_name HqTree
## The HQ upgrade tree (data/meta_hq.json, 40 nodes, six branches). Pure RefCounted/static: no autoloads.
## Owned node ids live in profile["hq_nodes"]; Fame is spent from profile["fame"] (fame_total never drops).
## Roster nodes (id r_<hero>) also need the flag rescued_<hero> in profile["flags"].

const PATH: String = "res://meta/data/meta_hq.json"

static var _data: Dictionary = {}


static func data() -> Dictionary:
	if _data.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		_data = parsed if parsed is Dictionary else {"nodes": [], "branches": []}
	return _data


## Every node, in file order: {id, name, branch, cost_fame, requires[], effect, params{}}.
static func nodes() -> Array:
	return data().get("nodes", [])


static func branches() -> Array:
	return data().get("branches", [])


static func nodes_in_branch(branch: String) -> Array:
	return nodes().filter(func(n: Dictionary) -> bool: return n["branch"] == branch)


static func node(id: String) -> Dictionary:
	for n: Dictionary in nodes():
		if n["id"] == id:
			return n
	return {}


static func exists(id: String) -> bool:
	return not node(id).is_empty()


static func cost(id: String) -> int:
	return int(node(id).get("cost_fame", 0))


static func is_owned(profile: Dictionary, id: String) -> bool:
	return (profile["hq_nodes"] as Array).has(id)


## Flag a roster node needs before it can be bought, "" for every other node.
static func rescue_flag(id: String) -> String:
	return "rescued_" + id.substr(2) if node(id).get("branch", "") == "roster" else ""


## Why `id` cannot be bought right now: "", or one of unknown / owned / locked / not_rescued / poor.
static func blocker(profile: Dictionary, id: String) -> String:
	var n: Dictionary = node(id)
	if n.is_empty():
		return "unknown"
	if is_owned(profile, id):
		return "owned"
	for req: String in n["requires"]:
		if not is_owned(profile, req):
			return "locked"
	var flag: String = rescue_flag(id)
	if flag != "" and not bool((profile["flags"] as Dictionary).get(flag, false)):
		return "not_rescued"
	if int(profile["fame"]) < int(n["cost_fame"]):
		return "poor"
	return ""


static func can_buy(profile: Dictionary, id: String) -> bool:
	return blocker(profile, id) == ""


## {ok: bool, reason: String, cost: int}. Spends Fame and records the node on success.
static func buy(profile: Dictionary, id: String) -> Dictionary:
	var why: String = blocker(profile, id)
	if why != "":
		return {"ok": false, "reason": why, "cost": cost(id)}
	profile["fame"] = int(profile["fame"]) - cost(id)
	(profile["hq_nodes"] as Array).append(id)
	return {"ok": true, "reason": "", "cost": cost(id)}


## Nodes you could buy this minute (cheapest first), for the "new stuff!" badge in the HQ.
static func affordable(profile: Dictionary) -> Array:
	var out: Array = nodes().filter(func(n: Dictionary) -> bool: return can_buy(profile, n["id"]))
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["cost_fame"]) < int(b["cost_fame"]))
	return out


static func owned_count(profile: Dictionary) -> int:
	return (profile["hq_nodes"] as Array).size()


static func total_cost() -> int:
	var sum: int = 0
	for n: Dictionary in nodes():
		sum += int(n["cost_fame"])
	return sum
