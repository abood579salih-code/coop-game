class_name Newspaper
## The front page of "The Daily Caper" for one heist: cheeky tabloid, family friendly, and deterministic. Every
## wording choice is picked from a seed made from the run itself (run id, level, end time, prize), never from
## randi() or the clock, so the same report always prints the same page and an old scrapbook page can be rebuilt.
##
## make_front_page(report) -> {masthead, headline, subhead, byline, blurb, outcome, stamp, date, seed, level, prize,
##                             villain, crew[], run_id, unix, rank}   (all plain Strings/ints, JSON safe)

const LEVEL_NAMES: Dictionary = {
	"level_00": "Orientation Day", "level_01": "Opening Night", "level_02": "Borrowed Time", "level_03": "Deep Sleeper",
}
const VILLAINS: Dictionary = {
	"collector": "The Collector", "gardener": "The Gardener", "count_mirror": "Count Mirror",
	"madame_minute": "Madame Minute", "leviathan": "The Leviathan", "the_mime": "The Mime",
}
const MASTHEADS: Array[String] = ["THE DAILY CAPER", "THE DAILY CAPER", "THE MORNING CAPER", "THE CAPER CHRONICLE"]
const DAYS: Array[String] = ["Thursday", "Friday", "Saturday", "Sunday", "Monday", "Tuesday", "Wednesday"] # unix day 0 was a Thursday
const MONTHS: Array[String] = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]

const WIN_HEADLINES: Array[String] = [
	"{crew} SWIPE {prize} FROM UNDER {villain}'S NOSE",
	"{prize} GONE! {crew} ARE THE TALK OF THE TOWN",
	"{level}: {crew} MAKE OFF WITH {prize}",
	"POLICE BAFFLED AS {prize} VANISHES FROM {level}",
	"{crew} PULL OFF THE HEIST NOBODY ASKED FOR",
	"IT WAS AN INSIDE JOB, SAY {crew}. IT WAS NOT.",
	"{prize}: NOW IN THE WRONG POCKETS",
]
const WIN_NO_PRIZE: Array[String] = [
	"{crew} WALK OUT OF {level} WITH POCKETS FULL",
	"{level} LEFT A LITTLE LIGHTER, THANKS TO {crew}",
	"NOBODY SAW A THING, SAY {crew}",
	"{crew} ESCAPE {level} WITH THEIR DIGNITY MOSTLY INTACT",
]
const BUSTED_HEADLINES: Array[String] = [
	"{crew} NABBED AT {level}: 'IT WAS A MISUNDERSTANDING'",
	"{level} HEIST FLOPS, {crew} ESCORTED OUT",
	"{crew} CAUGHT RED-HANDED. AND BLUE-FACED.",
	"GUARDS 1, {crew} 0",
	"{crew} PLAN 'LOOKED GOOD ON PAPER'",
]
const ABANDONED_HEADLINES: Array[String] = [
	"{crew} LEAVE {level} HALF-ROBBED",
	"HEIST CALLED OFF: 'WE'LL BE BACK', SAY {crew}",
	"{level} BREATHES A SIGH OF RELIEF AS {crew} WANDER OFF",
]
const WIN_SUBHEADS: Array[String] = [
	"Witnesses describe the getaway as 'surprisingly polite'.",
	"Experts agree it was mostly skill. Mostly.",
	"Insurance company has asked for a lie-down.",
	"One pigeon was reportedly very impressed.",
	"The vault was last seen looking confused.",
]
const BUSTED_SUBHEADS: Array[String] = [
	"Eyewitnesses report a lot of shouting and one sad trombone.",
	"The guards have been asked to stop gloating.",
	"Plan B is still being looked for. Plan A was apparently sat on.",
	"Everyone is fine. Dignity was not so lucky.",
]
const ABANDONED_SUBHEADS: Array[String] = [
	"The crew say they 'just popped out for snacks'.",
	"No harm done, unless you count the unfinished business.",
	"The vault remains unbothered.",
]
const BYLINES: Array[String] = [
	"By Penny Dreadful, Crime Correspondent", "By Sid Scoop, Chief Gossip", "By Dot Matrix, Staff Writer",
	"By Mo Deadline, Late Edition", "By Fleet Streeter, On The Scene",
]
const WIN_STAMPS: Array[String] = ["CASE CLOSED (BADLY)", "NICE ONE", "ABSOLUTELY LEGENDARY", "SCANDALOUS"]
const BUSTED_STAMPS: Array[String] = ["BUSTED", "NICE TRY", "BETTER LUCK NEXT TIME", "GROUNDED"]
const ABANDONED_STAMPS: Array[String] = ["TO BE CONTINUED", "BACK SOON", "COFFEE BREAK"]


static func make_front_page(report: Dictionary) -> Dictionary:
	var outcome: String = outcome_of(report)
	var seed: int = _seed_of(report)
	var crew: Array = []
	for p: Variant in report.get("players", []):
		if p is Dictionary and String(p.get("name", "")) != "":
			crew.append(String(p["name"]))
	var level: String = level_name(String(report.get("level", "")))
	var prize: String = String(report.get("prize", ""))
	var villain: String = villain_name(String(report.get("villain", "")))
	var vars: Dictionary = {
		"crew": crew_phrase(crew).to_upper(), "level": level.to_upper(),
		"prize": (prize if prize != "" else "THE LOOT").to_upper(), "villain": villain.to_upper(),
	}
	var headlines: Array[String] = WIN_HEADLINES if prize != "" else WIN_NO_PRIZE
	var subheads: Array[String] = WIN_SUBHEADS
	var stamps: Array[String] = WIN_STAMPS
	match outcome:
		"BUSTED":
			headlines = BUSTED_HEADLINES
			subheads = BUSTED_SUBHEADS
			stamps = BUSTED_STAMPS
		"ABANDONED":
			headlines = ABANDONED_HEADLINES
			subheads = ABANDONED_SUBHEADS
			stamps = ABANDONED_STAMPS
	var unix: int = int(report.get("ended_unix", 0))
	return {
		"masthead": _pick(MASTHEADS, seed, 1),
		"headline": _fill(_pick(headlines, seed, 2), vars),
		"subhead": _pick(subheads, seed, 3),
		"byline": _pick(BYLINES, seed, 4),
		"blurb": blurb(report, outcome, level, crew, seed),
		"outcome": outcome,
		"stamp": _pick(stamps, seed, 5),
		"date": date_string(unix),
		"seed": seed,
		"level": level,
		"prize": prize,
		"villain": String(report.get("villain", "")),
		"crew": crew,
		"run_id": String(report.get("run_id", "")),
		"unix": unix,
		"rank": String(report.get("rank", "")),
	}


static func outcome_of(report: Dictionary) -> String:
	if bool(report.get("abandoned", false)):
		return "ABANDONED"
	return "WIN" if bool(report.get("won", false)) else "BUSTED"


static func level_name(id: String) -> String:
	if LEVEL_NAMES.has(id):
		return LEVEL_NAMES[id]
	return id.replace("_", " ").capitalize() if id != "" else "An Undisclosed Location"


static func villain_name(id: String) -> String:
	if VILLAINS.has(id):
		return VILLAINS[id]
	return id.replace("_", " ").capitalize() if id != "" else "Management"


## "Ann", "Ann and Bob", "Ann, Bob and Cy"; "The Crew" when nobody is named.
static func crew_phrase(names: Array) -> String:
	if names.is_empty():
		return "The Crew"
	if names.size() == 1:
		return String(names[0])
	return "%s and %s" % [", ".join(names.slice(0, names.size() - 1)), names[names.size() - 1]]


## "4:07" for 247 seconds; "" when the report has no duration.
static func time_text(seconds: float) -> String:
	if seconds <= 0.0:
		return ""
	var s: int = int(round(seconds))
	return "%d:%02d" % [s / 60, s % 60]


## "Tuesday 15 December 2026", from the report's own end time (UTC), so it never depends on today's date.
static func date_string(unix: int) -> String:
	var d: Dictionary = Time.get_datetime_dict_from_unix_time(maxi(0, unix))
	var weekday: String = DAYS[(maxi(0, unix) / 86400) % 7]
	return "%s %d %s %d" % [weekday, int(d["day"]), MONTHS[int(d["month"]) - 1], int(d["year"])]


## Who got caught most, as {name, times}; empty when nobody was caught.
static func most_busted(report: Dictionary) -> Dictionary:
	var best: Dictionary = {}
	for p: Variant in report.get("players", []):
		if not p is Dictionary:
			continue
		var n: float = float((p.get("stats", {}) as Dictionary).get("busted", 0.0))
		if n > 0.0 and (best.is_empty() or n > float(best["times"])):
			best = {"name": String(p.get("name", "")), "times": int(n)}
	return best


static func blurb(report: Dictionary, outcome: String, level: String, crew: Array, seed: int) -> String:
	var lines: Array[String] = []
	var stats: Dictionary = report.get("stats", {}) if report.get("stats") is Dictionary else {}
	var t: String = time_text(float(stats.get("duration_s", 0.0)))
	var prize: String = String(report.get("prize", ""))
	match outcome:
		"WIN":
			if t != "":
				lines.append(_pick(["The whole thing took just %s, which is quicker than most queues.", "In and out in %s. Our reporter is still looking for the front door.", "Total time: %s. Total chaos: considerable."], seed, 10) % t)
			if prize != "":
				lines.append(_pick(["The %s is reported missing and nobody is surprised.", "Sources confirm the %s has 'left the building'.", "Last seen: the %s, in a bag, going somewhere."], seed, 11) % prize)
			elif (report.get("loot", []) as Array).size() > 0:
				lines.append("%d items of loot went missing, none of them nailed down well enough." % (report["loot"] as Array).size())
			if float(stats.get("alarms", -1.0)) == 0.0:
				lines.append(_pick(["Not one alarm went off, which the alarms are taking personally.", "Totally silent, say witnesses. Suspiciously silent."], seed, 12))
		"BUSTED":
			if t != "":
				lines.append(_pick(["The crew lasted %s before the guards joined the party.", "It all went wrong after %s. Some say sooner.", "%s of confidence, followed by a lot of running."], seed, 13) % t)
			lines.append("Back at %s, the guards are said to be 'quite pleased'." % level)
		"ABANDONED":
			lines.append(_pick(["The crew left %s with a vague promise to return." % level, "Nobody was caught and nothing was stolen. A quiet night, all things considered."], seed, 14))
	var caught: Dictionary = most_busted(report)
	if not caught.is_empty() and outcome != "ABANDONED":
		lines.append(_pick(["%s was caught %s, a personal best nobody asked for.", "%s got nabbed %s. The guards now know them on first-name terms.", "%s was collared %s. Reports say they waved."], seed, 15) % [caught["name"], "once" if caught["times"] == 1 else "%d times" % caught["times"]])
	var awards: Array = report.get("awards", []) if report.get("awards") is Array else []
	if awards.size() > 0 and awards[0] is Dictionary:
		var a: Dictionary = awards[0]
		var who: String = String(a.get("who", ""))
		lines.append("Caper Award of the night: \"%s\"%s." % [a.get("title", ""), " to " + who if who != "" else ""])
	if lines.is_empty():
		lines.append("More on this story as it happens, probably.")
	return " ".join(lines)


static func _fill(template: String, vars: Dictionary) -> String:
	var out: String = template
	for k: String in vars:
		out = out.replace("{%s}" % k, String(vars[k]))
	return out


static func _pick(options: Array, seed: int, salt: int) -> Variant:
	return options[hash_str("%d:%d" % [seed, salt]) % options.size()]


## Same seed for the same run, forever. 31-bit, positive.
static func _seed_of(report: Dictionary) -> int:
	return hash_str("%s|%s|%d|%s|%s" % [report.get("run_id", ""), report.get("level", ""), int(report.get("ended_unix", 0)), report.get("prize", ""), report.get("villain", "")])


## FNV-1a over the UTF-8 bytes, kept to 31 bits. Own function so it never changes between Godot versions.
static func hash_str(s: String) -> int:
	var h: int = 2166136261
	for b: int in s.to_utf8_buffer():
		h = ((h ^ b) * 16777619) & 0xFFFFFFFF
	return h & 0x7FFFFFFF
