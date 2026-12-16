class_name RunBeats
extends RefCounted
## The story beats around each run: Auntie Static's briefing, Benchley's free tip, and the post-run receipt.
## Data: game/campaign/beats.json. Pure and seeded (same context + seed = same lines on every peer), no autoloads.
## A line is {speaker: "static"|"benchley", text: String (placeholders filled), card: bool (true = handwritten card, no voice)}.
## Context comes from CampaignState.context(profile, run, names, now).

const DATA_PATH: String = "res://campaign/beats.json"
const MIN_POOL: int = 6
const MAX_LEN: int = 110
const MAX_TIP_LEN: int = 150 ## a tip is wrapper + clue, two short sentences
const KNOWN_PLACEHOLDERS: Array[String] = ["crew", "runs", "villain_name", "next_villain_name", "hint"]
## Variant priority for a briefing opener (first match wins). Run 6 swaps in its own card versions.
const OPENER_ORDER: Array[String] = ["first_time", "returning_crew", "after_wipe", "tipped_mime"]

static var _cache: Dictionary = {}


static func load_data() -> Dictionary:
	if _cache.is_empty():
		var f: FileAccess = FileAccess.open(DATA_PATH, FileAccess.READ)
		if f != null:
			var parsed: Variant = JSON.parse_string(f.get_as_text())
			if parsed is Dictionary:
				_cache = parsed
	return _cache


## A stable seed for one run's lines so a reconnecting peer sees the same briefing: the heist count and run number.
static func make_seed(profile: Dictionary, run: int) -> int:
	return int(profile.get("runs_played", 0)) * 131 + run * 7919 + 17


## Replaces {name} placeholders from `vars`. Unknown placeholders are left as they are (the tests catch those).
static func fill(text: String, vars: Dictionary) -> String:
	var out: String = text
	for k: Variant in vars:
		out = out.replace("{%s}" % String(k), str(vars[k]))
	return out


## Placeholder names used in `text`, e.g. "{crew} back, {runs}" -> ["crew", "runs"].
static func placeholders_in(text: String) -> Array[String]:
	var out: Array[String] = []
	var re: RegEx = RegEx.new()
	re.compile("\\{([a-z_]+)\\}")
	for m: RegExMatch in re.search_all(text):
		var n: String = m.get_string(1)
		if not out.has(n):
			out.append(n)
	return out


## Pre-run briefing: an optional opener (first time ever, crew back after a night away, after a wipe, tipped hat)
## followed by two distinct lines from the run's pool. 2 or 3 short lines, all Auntie Static.
static func briefing(ctx: Dictionary, rng_seed: int) -> Array[Dictionary]:
	var run: int = int(ctx.get("run", 1))
	var entry: Dictionary = _run_entry(run)
	var rng: RandomNumberGenerator = _rng(rng_seed, 1)
	var out: Array[Dictionary] = []
	var opener: Array = _opener_pool(ctx, entry)
	if not opener.is_empty():
		out.append(_line("static", _pick(opener, rng), ctx))
	for t: String in _pick_n(_strings(entry.get("briefing", [])), 2, rng):
		out.append(_line("static", t, ctx))
	return out


## Benchley's tip: one line from the run's pool wrapped around a clue for `trait_id` (a trait id TraitRoller knows,
## "" = none known). Returns {speaker, text, card, trait}; `trait` is what to pass to JournalState.reveal_free.
static func tip(ctx: Dictionary, trait_id: String, rng_seed: int) -> Dictionary:
	var run: int = int(ctx.get("run", 1))
	var rng: RandomNumberGenerator = _rng(rng_seed, 2)
	var hints: Dictionary = load_data().get("trait_hints", {})
	var key: String = trait_id if hints.has(trait_id) else "none"
	var group: Dictionary = hints.get(key, {})
	var pool_key: String = "card" if run == CampaignState.SECRET_RUN else "say"
	var hint: String = _pick(_strings(group.get(pool_key, [])), rng)
	var wrapper: String = _pick(_strings(_run_entry(run).get("tip", [])), rng)
	var vars: Dictionary = _vars(ctx)
	vars["hint"] = hint
	var line: Dictionary = _line("benchley", fill(wrapper, vars), ctx, false)
	line["trait"] = trait_id if key != "none" else ""
	return line


## Post-run receipt: one line pointing at the next villain (or at the same one after a wipe), plus one extra line
## when the Mime's hat was tipped in this run's cameo.
static func receipt(ctx: Dictionary, won: bool, rng_seed: int) -> Array[Dictionary]:
	var run: int = int(ctx.get("run", 1))
	var entry: Dictionary = _run_entry(run)
	var rng: RandomNumberGenerator = _rng(rng_seed, 3)
	var out: Array[Dictionary] = []
	if won:
		out.append(_line("static", _pick(_strings(entry.get("receipt", [])), rng), ctx))
		if bool(ctx.get("tipped_this", false)) and run < CampaignState.SECRET_RUN:
			out.append(_line("static", _pick(_strings(_variants().get("tipped_receipt", [])), rng), ctx))
	else:
		var pool: Array = _strings(entry.get("receipt_wipe", _variants().get("receipt_wipe", [])))
		out.append(_line("static", _pick(pool, rng), ctx))
	return out


## Every problem found in a beats dictionary; empty = fine. Used by the unit test and callable from tools.
static func validate(data: Dictionary) -> PackedStringArray:
	var bad: PackedStringArray = PackedStringArray()
	var runs: Dictionary = data.get("runs", {})
	var vars: Dictionary = {"crew": "The Marigold Mob", "runs": "12", "villain_name": "Madame Minute", "next_villain_name": "Count Mirror", "hint": "A clue goes here."}
	var all_hints: Array = _all_hints(data)
	for r: int in range(1, 7):
		var entry: Variant = runs.get(str(r))
		if not entry is Dictionary:
			bad.append("run %d missing" % r)
			continue
		for slot: String in ["briefing", "tip", "receipt"]:
			_check_pool(bad, _strings((entry as Dictionary).get(slot, [])), "run %d %s" % [r, slot], vars, slot == "tip", all_hints)
		for slot: String in (entry as Dictionary):
			if not ["briefing", "tip", "receipt"].has(slot):
				_check_pool(bad, _strings((entry as Dictionary)[slot]), "run %d %s" % [r, slot], vars, false)
		# effective pools after the overrides
		for slot: String in ["first_time", "returning_crew", "after_wipe", "tipped_mime", "tipped_all", "receipt_wipe", "tipped_receipt"]:
			var eff: Array = _strings((entry as Dictionary).get(slot, (data.get("variants", {}) as Dictionary).get(slot, [])))
			if eff.size() < MIN_POOL and not (slot in ["tipped_mime", "tipped_receipt", "first_time"] and r == 6) and not (slot == "tipped_all" and r < 6):
				bad.append("run %d effective %s has %d lines" % [r, slot, eff.size()])
	for slot: String in (data.get("variants", {}) as Dictionary):
		_check_pool(bad, _strings((data["variants"] as Dictionary)[slot]), "variant %s" % slot, vars, false)
	var hints: Dictionary = data.get("trait_hints", {})
	for trait_id: String in ["paranoid", "night_owl", "show_off", "pet_lover", "vain", "insomniac", "none"]:
		var g: Variant = hints.get(trait_id)
		if not g is Dictionary:
			bad.append("hint group %s missing" % trait_id)
			continue
		for k: String in ["say", "card"]:
			var pool: Array = _strings((g as Dictionary).get(k, []))
			if pool.size() < 2:
				bad.append("hint %s.%s has %d lines" % [trait_id, k, pool.size()])
			for t: String in pool:
				if t.strip_edges().is_empty() or "{" in t:
					bad.append("hint %s.%s has a bad line" % [trait_id, k])
	return bad


static func _all_hints(data: Dictionary) -> Array:
	var out: Array = []
	for g: Variant in (data.get("trait_hints", {}) as Dictionary).values():
		for k: String in ["say", "card"]:
			out.append_array(_strings((g as Dictionary).get(k, [])))
	return out


static func _check_pool(bad: PackedStringArray, pool: Array, label: String, vars: Dictionary, is_tip: bool, hints: Array = []) -> void:
	if pool.size() < MIN_POOL and not label.begins_with("variant "):
		bad.append("%s has %d lines (need %d)" % [label, pool.size(), MIN_POOL])
	for t: String in pool:
		if t.strip_edges().is_empty():
			bad.append("%s has an empty line" % label)
		for ph: String in placeholders_in(t):
			if not KNOWN_PLACEHOLDERS.has(ph):
				bad.append("%s: unknown placeholder {%s} in '%s'" % [label, ph, t])
			if ph == "hint" and not is_tip:
				bad.append("%s: {hint} outside a tip: '%s'" % [label, t])
		var filled: String = fill(t, vars)
		if "{" in filled or "}" in filled:
			bad.append("%s: unresolved placeholder in '%s'" % [label, t])
		if filled.length() > MAX_LEN and not is_tip:
			bad.append("%s: %d characters (max %d): '%s'" % [label, filled.length(), MAX_LEN, t])
		if is_tip:
			for hint: String in hints:
				var combo: String = fill(t, {"hint": hint})
				if combo.length() > MAX_TIP_LEN:
					bad.append("%s: %d characters with a clue (max %d): '%s'" % [label, combo.length(), MAX_TIP_LEN, combo])


# --- internals ---------------------------------------------------------------------------------------------------

static func _opener_pool(ctx: Dictionary, entry: Dictionary) -> Array:
	var run: int = int(ctx.get("run", 1))
	if run == CampaignState.SECRET_RUN and bool(ctx.get("tipped_all", false)):
		return _strings(entry.get("tipped_all", _variants().get("tipped_all", [])))
	for key: String in OPENER_ORDER:
		var applies: bool = bool(ctx.get(key if key != "tipped_mime" else "tipped_prev", false))
		if key == "first_time" and run != 1:
			applies = false # a brand new profile starting on run 1 only; a first launch on a later run gets the plain briefing
		if key == "tipped_mime" and run == CampaignState.SECRET_RUN:
			applies = false
		if applies:
			return _strings(entry.get(key, _variants().get(key, [])))
	return []


static func _line(speaker: String, text: String, ctx: Dictionary, do_fill: bool = true) -> Dictionary:
	var t: String = fill(text, _vars(ctx)) if do_fill else text
	var is_card: bool = t.begins_with("[CARD]")
	if is_card:
		t = t.trim_prefix("[CARD]").strip_edges()
	return {"speaker": speaker, "text": t, "card": is_card}


static func _vars(ctx: Dictionary) -> Dictionary:
	return {
		"crew": str(ctx.get("crew", CampaignState.DEFAULT_CREW_NAME)),
		"runs": str(ctx.get("runs", 1)),
		"villain_name": str(ctx.get("villain_name", "")),
		"next_villain_name": str(ctx.get("next_villain_name", "")),
	}


static func _run_entry(run: int) -> Dictionary:
	var runs: Dictionary = load_data().get("runs", {})
	var e: Variant = runs.get(str(clampi(run, 1, 6)), {})
	return e if e is Dictionary else {}


static func _variants() -> Dictionary:
	var v: Variant = load_data().get("variants", {})
	return v if v is Dictionary else {}


static func _strings(v: Variant) -> Array:
	var out: Array = []
	if v is Array:
		for x: Variant in v:
			if x is String:
				out.append(x)
	return out


static func _rng(rng_seed: int, salt: int) -> RandomNumberGenerator:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash([rng_seed, salt])
	return rng


static func _pick(pool: Array, rng: RandomNumberGenerator) -> String:
	if pool.is_empty():
		return ""
	return str(pool[rng.randi() % pool.size()])


static func _pick_n(pool: Array, n: int, rng: RandomNumberGenerator) -> Array:
	var copy: Array = pool.duplicate()
	var out: Array = []
	while out.size() < n and not copy.is_empty():
		out.append(copy.pop_at(rng.randi() % copy.size()))
	return out
