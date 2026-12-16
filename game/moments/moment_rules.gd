class_name MomentRules
extends RefCounted
## Pure rules for "moment framing" (VISION 2, 4, 5): the data in moments.json, text filling, and when a moment fires.
## No nodes, no autoloads, so tests can run it anywhere. The view is moments.gd (autoload `Moments`).

const DATA_PATH: String = "res://moments/moments.json"
const REQUIRED: PackedStringArray = ["title", "sub", "hold", "shake", "flash", "priority", "color", "tilt"]


static func load_data(path: String = DATA_PATH) -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed as Dictionary if parsed is Dictionary else {}


## Problems in a data file (empty = valid). Every moment with a title needs all REQUIRED keys.
static func validate(data: Dictionary) -> PackedStringArray:
	var out: PackedStringArray = []
	var moments: Variant = data.get("moments")
	if not moments is Dictionary:
		return PackedStringArray(["moments missing"])
	for id: String in moments:
		var m: Dictionary = moments[id]
		if not m.has("title"):
			continue ## a modifier entry such as fusion_new
		for k: String in REQUIRED:
			if not m.has(k):
				out.append("%s: missing %s" % [id, k])
		if m.has("color") and not String(m["color"]).is_valid_html_color():
			out.append("%s: bad colour" % id)
		if float(m.get("hold", 0.0)) <= 0.0 or float(m.get("hold", 0.0)) > 6.0:
			out.append("%s: hold out of range" % id)
	return out


## "{a} + {b}" with vars {a: "Red"} -> "Red + {b}" stays as is when a var is unknown (never crashes on data typos).
static func fill(text: String, vars: Dictionary) -> String:
	var out: String = text
	for k: Variant in vars:
		out = out.replace("{%s}" % str(k), str(vars[k]))
	return out


## The card to show: {id, title, sub, hold, shake, flash, priority, color, tilt, sfx, once} or {} for an unknown id.
## `is_new` picks sub_new / the discovery sting for fusions. `level` picks the per-level vault text.
static func resolve(data: Dictionary, id: String, vars: Dictionary, is_new: bool = false, level: String = "") -> Dictionary:
	var moments: Dictionary = data.get("moments", {})
	if not moments.has(id):
		return {}
	var m: Dictionary = (moments[id] as Dictionary).duplicate()
	if id == "vault":
		var per: Variant = (data.get("vault_by_level", {}) as Dictionary).get(level)
		if per is Dictionary:
			m["title"] = per.get("title", m["title"])
			m["sub"] = per.get("sub", m["sub"])
	var sub: String = String(m["sub"])
	if is_new and m.has("sub_new"):
		sub = String(m["sub_new"])
		var mod: Dictionary = moments.get(id + "_new", {})
		if mod.has("sfx"):
			m["sfx"] = mod["sfx"]
	return {
		"id": id, "title": fill(String(m["title"]), vars), "sub": fill(sub, vars), "hold": float(m["hold"]),
		"shake": float(m["shake"]), "flash": float(m["flash"]), "priority": int(m["priority"]),
		"color": String(m["color"]), "tilt": float(m["tilt"]), "sfx": String(m.get("sfx", "")), "once": bool(m.get("once", false)),
	}


## True when the run just ended in a win through the exit the crew planted earlier ("YOU PLANTED THIS!").
static func planted_payoff(summary: Dictionary) -> bool:
	var planted: String = escape_kind(String(summary.get("planted", "none")))
	return String(summary.get("result", "")) == "won" and planted != "" and planted != "none" and escape_kind(String(summary.get("exit", ""))) == planted


## Exit ids and planted ids differ ("getaway_car" exit, "car" planted). Both fold to one kind.
const ESCAPE_KIND: Dictionary = {"getaway_car": "car", "tug": "car", "crane": "zipline"}


static func escape_kind(id: String) -> String:
	return String(ESCAPE_KIND.get(id, id))


## Should a card with `new_priority` replace the one on screen? Equal or higher wins; a card past its hold never blocks.
static func replaces(shown_priority: int, shown_left: float, new_priority: int) -> bool:
	return shown_left <= 0.0 or new_priority >= shown_priority


## Two peers see the same fusion (both of its players get fusion_begin on every machine). Only one card per pair.
static func is_pair_leader(my_id: int, partner_id: int) -> bool:
	return my_id < partner_id
