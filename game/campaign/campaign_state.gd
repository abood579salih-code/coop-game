class_name CampaignState
extends RefCounted
## The campaign director's brain: pure static functions over the Meta profile Dictionary (game/meta/meta_profile.gd).
## No autoloads, no disk, no scene tree, so it unit-tests under `godot -s` and runs in menus alike. Never mutates the
## profile except the two clearly named setters (`mark_ending_seen`, `set_mime_tipped`). See game/campaign/README.md.
##
## What it reads from the profile:
##   villains_beaten {id: n}, history [{run_id, unix, villain, won, ...}], runs_played, crew {name: {runs, ...}},
##   last_played_unix, flags {mime_tipped_<villain>: true, ending_seen_<id>: true, mime_unlocked: true,
##   campaign_last_run_wiped: true}, optional crew_name (String), fusion_book {id: ...}.

const VILLAINS: Array[String] = ["collector", "gardener", "count_mirror", "madame_minute", "leviathan"]
const MIME: String = "the_mime"
const LAST_RUN: int = 5
const SECRET_RUN: int = 6
const ENDINGS: Array[String] = ["cake", "big_shush", "thank_you", "standing_ovation"]
const RETURN_GAP_S: int = 6 * 3600 ## a "previous night": at least this long since the last heist
const RETURN_MIN_PLAYERS: int = 4
const DEFAULT_CREW_NAME: String = "the Capers"
const VILLAIN_NAMES: Dictionary = {
	"collector": "The Collector", "gardener": "The Gardener", "count_mirror": "Count Mirror",
	"madame_minute": "Madame Minute", "leviathan": "Leviathan", "the_mime": "The Mime",
}
## Level ids the Mime cameo uses (StoryMime.save_tipped(level_id)), run 1 to 5.
const CAMEO_LEVEL_IDS: Array[String] = ["level_01", "level_02", "level_03", "level_04", "level_05"]


# --- run order -------------------------------------------------------------------------------------------------

static func villain_for_run(run: int) -> String:
	if run >= 1 and run <= LAST_RUN:
		return VILLAINS[run - 1]
	return MIME if run == SECRET_RUN else ""


## 1..6, or 0 for an unknown villain id.
static func run_for_villain(villain: String) -> int:
	if villain == MIME:
		return SECRET_RUN
	return VILLAINS.find(villain) + 1


static func villain_name(villain: String) -> String:
	return String(VILLAIN_NAMES.get(villain, villain.capitalize()))


static func is_beaten(p: Dictionary, villain: String) -> bool:
	return int(_dict(p, "villains_beaten").get(villain, 0)) >= 1


## How many of the five lair villains are beaten (0..5).
static func beaten_count(p: Dictionary) -> int:
	var n: int = 0
	for v: String in VILLAINS:
		if is_beaten(p, v):
			n += 1
	return n


static func all_five_beaten(p: Dictionary) -> bool:
	return beaten_count(p) == VILLAINS.size()


## What the dryer-six "start run" button should launch next.
## {run: 1..6, villain, secret, replay, encore, phase}, phase is one of:
##   "campaign"    lowest unbeaten run of 1..5
##   "replay_last" all five beaten but the Mime is locked (the last run was wiped): Leviathan again
##   "secret"      the Mime is unlocked and not yet beaten (run 6)
##   "encore"      the Mime is beaten: New Game Plus, back to run 1 (replay and encore are both true there)
static func next_run(p: Dictionary) -> Dictionary:
	for i: int in LAST_RUN:
		if not is_beaten(p, VILLAINS[i]):
			return _run_row(i + 1, "campaign")
	if is_beaten(p, MIME):
		var row: Dictionary = _run_row(1, "encore")
		row["encore"] = true
		return row
	if mime_unlocked(p):
		return _run_row(SECRET_RUN, "secret")
	var again: Dictionary = _run_row(LAST_RUN, "replay_last")
	again["replay"] = true
	return again


static func _run_row(run: int, phase: String) -> Dictionary:
	return {"run": run, "villain": villain_for_run(run), "secret": run == SECRET_RUN, "replay": false, "encore": false, "phase": phase}


# --- the last run and the secret run ----------------------------------------------------------------------------

## Losses of `villain` that came before its first win, read from history (oldest first). -1 when there is no win row.
static func losses_before_first_win(p: Dictionary, villain: String) -> int:
	var losses: int = 0
	for row: Dictionary in _history(p):
		if String(row.get("villain", "")) != villain:
			continue
		if bool(row.get("won", false)):
			return losses
		losses += 1
	return -1


## Losses of `villain` between its second-to-last win and its most recent win (the streak that most recent win ended).
## -1 when it has never been won in history.
static func losses_before_last_win(p: Dictionary, villain: String) -> int:
	var losses: int = 0
	var result: int = -1
	for row: Dictionary in _history(p):
		if String(row.get("villain", "")) != villain:
			continue
		if bool(row.get("won", false)):
			result = losses
			losses = 0
		else:
			losses += 1
	return result


## True when Leviathan (the last run) has ever been won with no wipe on the way: that is the Big Shush condition.
## Old profiles with no history rows fall back to the flag `campaign_last_run_wiped`.
static func clean_last_run(p: Dictionary) -> bool:
	if not is_beaten(p, VILLAINS[LAST_RUN - 1]):
		return false
	var losses: int = 0
	var saw_win: bool = false
	for row: Dictionary in _history(p):
		if String(row.get("villain", "")) != VILLAINS[LAST_RUN - 1]:
			continue
		if bool(row.get("won", false)):
			saw_win = true
			if losses == 0:
				return true
			losses = 0
		else:
			losses += 1
	if saw_win:
		return false
	return not bool(_dict(p, "flags").get("campaign_last_run_wiped", false))


## The secret 6th run (the Mime): all five beaten and the last run was beaten with no full wipe. A flag overrides.
static func mime_unlocked(p: Dictionary) -> bool:
	if bool(_dict(p, "flags").get("mime_unlocked", false)):
		return true
	return all_five_beaten(p) and clean_last_run(p)


## Which of the four endings applies to the most recent win of `villain`, or "" if that villain has no ending.
## Leviathan: "big_shush" if that win ended a clean streak (no wipe on the last run), else "cake".
## The Mime: "standing_ovation" if all five cameo hats were tipped, else "thank_you".
static func ending_for(p: Dictionary, villain: String) -> String:
	if villain == VILLAINS[LAST_RUN - 1]:
		var losses: int = losses_before_last_win(p, villain)
		if losses < 0:
			return "" if not is_beaten(p, villain) else ("big_shush" if clean_last_run(p) else "cake")
		return "big_shush" if losses == 0 else "cake"
	if villain == MIME:
		if not is_beaten(p, MIME):
			return ""
		return "standing_ovation" if all_mime_tips(p) else "thank_you"
	return ""


## The ending to play right after the heist that was just submitted (the profile's last history row), or "" when
## that run was a loss, has no ending, or this ending was already seen (`mark_ending_seen`).
static func pending_ending(p: Dictionary) -> String:
	var h: Array[Dictionary] = _history(p)
	if h.is_empty():
		return ""
	var last: Dictionary = h[h.size() - 1]
	if not bool(last.get("won", false)):
		return ""
	var id: String = ending_for(p, String(last.get("villain", "")))
	if id == "" or ending_seen(p, id):
		return ""
	return id


static func ending_seen(p: Dictionary, ending_id: String) -> bool:
	return bool(_dict(p, "flags").get("ending_seen_" + ending_id, false))


## Mutates `p` (flags). Call Meta.save_profile() afterwards.
static func mark_ending_seen(p: Dictionary, ending_id: String) -> void:
	_flags(p)["ending_seen_" + ending_id] = true


# --- the Mime's hat -------------------------------------------------------------------------------------------

## Whether the cameo hat of run 1..5 was tipped. Canonical flag `mime_tipped_<villain id>`; also accepts
## `mime_tip_<run>` and `mime_tipped_level_0<run>` (what StoryMime.save_tipped uses as the level id).
static func mime_tipped(p: Dictionary, run: int) -> bool:
	if run < 1 or run > LAST_RUN:
		return false
	var f: Dictionary = _dict(p, "flags")
	return bool(f.get("mime_tipped_" + VILLAINS[run - 1], false)) or bool(f.get("mime_tip_%d" % run, false)) \
		or bool(f.get("mime_tipped_" + CAMEO_LEVEL_IDS[run - 1], false))


## Mutates `p` (flags), canonical key. Call Meta.save_profile() afterwards.
static func set_mime_tipped(p: Dictionary, run: int) -> void:
	if run >= 1 and run <= LAST_RUN:
		_flags(p)["mime_tipped_" + VILLAINS[run - 1]] = true


static func mime_tip_count(p: Dictionary) -> int:
	var n: int = 0
	for run: int in range(1, LAST_RUN + 1):
		if mime_tipped(p, run):
			n += 1
	return n


static func all_mime_tips(p: Dictionary) -> bool:
	return mime_tip_count(p) == LAST_RUN


# --- crew, nostalgia, context -----------------------------------------------------------------------------------

static func crew_name(p: Dictionary) -> String:
	var n: Variant = p.get("crew_name", "")
	return String(n).strip_edges() if n is String and not String(n).strip_edges().is_empty() else DEFAULT_CREW_NAME


static func fusions_found(p: Dictionary) -> int:
	return _dict(p, "fusion_book").size()


static func rescued_count(p: Dictionary) -> int:
	var n: int = 0
	for k: Variant in _dict(p, "flags"):
		if String(k).begins_with("rescued_") and bool(_dict(p, "flags")[k]):
			n += 1
	return n


## How many heists these particular friends have played together: the smallest personal run count among them.
## With no names given, the profile's own run count.
static func runs_together(p: Dictionary, names: Array) -> int:
	if names.is_empty():
		return int(p.get("runs_played", 0))
	var crew: Dictionary = _dict(p, "crew")
	var low: int = -1
	for n: Variant in names:
		var runs: int = int(_dict(crew, String(n)).get("runs", 0))
		low = runs if low < 0 else mini(low, runs)
	return maxi(0, low)


## True when the whole crew (at least RETURN_MIN_PLAYERS names) is back after a previous night: everyone is already in
## the crew book with a heist behind them, and the last heist was at least RETURN_GAP_S ago. `now_unix` 0 = system clock.
static func returning_crew(p: Dictionary, names: Array, now_unix: int = 0) -> bool:
	if names.size() < RETURN_MIN_PLAYERS or int(p.get("runs_played", 0)) < 1:
		return false
	var crew: Dictionary = _dict(p, "crew")
	for n: Variant in names:
		if int(_dict(crew, String(n)).get("runs", 0)) < 1:
			return false
	if now_unix <= 0:
		now_unix = int(Time.get_unix_time_from_system())
	return now_unix - int(p.get("last_played_unix", 0)) >= RETURN_GAP_S


## True when the most recent heist was lost.
static func last_run_was_wipe(p: Dictionary) -> bool:
	var h: Array[Dictionary] = _history(p)
	return not h.is_empty() and not bool(h[h.size() - 1].get("won", false))


static func is_first_time(p: Dictionary) -> bool:
	return int(p.get("runs_played", 0)) == 0


## Everything RunBeats needs to choose lines for `run` (1..6):
## {run, villain, villain_name, next_villain, next_villain_name, crew, runs, first_time, returning_crew, after_wipe,
##  tipped_prev (the previous run's hat was tipped), tipped_this (this run's hat), tipped_all}.
## `names` = the players in the lobby now. For a receipt, pass the run that was just played.
static func context(p: Dictionary, run: int, names: Array = [], now_unix: int = 0) -> Dictionary:
	var v: String = villain_for_run(run)
	var nxt: String = villain_for_run(run + 1) if run < LAST_RUN else ""
	return {
		"run": run,
		"villain": v,
		"villain_name": villain_name(v),
		"next_villain": nxt,
		"next_villain_name": villain_name(nxt) if nxt != "" else "",
		"crew": crew_name(p),
		"runs": maxi(1, runs_together(p, names)),
		"first_time": is_first_time(p),
		"returning_crew": returning_crew(p, names, now_unix),
		"after_wipe": last_run_was_wipe(p),
		"tipped_prev": mime_tipped(p, run - 1),
		"tipped_this": mime_tipped(p, run),
		"tipped_all": all_mime_tips(p),
	}


## One screen of numbers for a laundromat board or a debug panel.
static func summary(p: Dictionary) -> Dictionary:
	var nxt: Dictionary = next_run(p)
	return {
		"next": nxt, "beaten": beaten_count(p), "mime_unlocked": mime_unlocked(p), "mime_tips": mime_tip_count(p),
		"fusions": fusions_found(p), "rescued": rescued_count(p), "wipes": int(p.get("wipes", 0)),
		"runs": int(p.get("runs_played", 0)), "crew": crew_name(p),
	}


# --- helpers -----------------------------------------------------------------------------------------------------

static func _dict(src: Dictionary, key: String) -> Dictionary:
	var v: Variant = src.get(key, {})
	return v if v is Dictionary else {}


static func _flags(p: Dictionary) -> Dictionary:
	if not p.get("flags") is Dictionary:
		p["flags"] = {}
	return p["flags"]


static func _history(p: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var h: Variant = p.get("history", [])
	if h is Array:
		for row: Variant in h:
			if row is Dictionary:
				out.append(row)
	return out
