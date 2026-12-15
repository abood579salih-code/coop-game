class_name RunSummary
extends RefCounted
## The one data object all three end-of-run screens take: BustedScreen / VictoryScreen / NewspaperDebrief .show_summary(summary).
## Fill it from the finished run. Everything has a sensible default, so a partly filled summary still renders.
##
## Per-player dictionary keys (all optional except name):
##   name: String            "Sam"
##   color: String | Color | int   "red"/"gold"/"blue"/"green" (Mats.PLAYER_COLORS), a Color, or a color_index
##   callsign: String        "Captain Hush" (shown under the name)
##   alarms: int             alarms this player tripped
##   knockouts: int          times this player was knocked out
##   carried: float          seconds spent carrying the loot / Package
##   fusions: int            fusions this player took part in
##   powers_used: int        power activations
##   idle_seconds: float     seconds standing still doing nothing
##   distance: float         metres walked
##   award / award_stat / charge: String  overrides; if empty they are generated (see ensure_awards)

const VILLAINS: Dictionary = {
	1: {"id": "collector", "name": "The Collector", "he": "he", "his": "his", "lair": "the Port Sunday Museum", "title": "Opening Night",
		"loot": "the Snow Globe", "quote": "Fine. Take them. I kept the receipts.", "caught_quote": "Don't struggle. You'll crease."},
	2: {"id": "madame_minute", "name": "Madame Minute", "he": "she", "his": "her", "lair": "Minute Manor", "title": "Borrowed Time",
		"loot": "the Spare Minute", "quote": "Forty seconds early is still rude.", "caught_quote": "Late again, darlings."},
	3: {"id": "leviathan", "name": "Leviathan", "he": "he", "his": "his", "lair": "Gerald the kaiju", "title": "Deep Sleeper",
		"loot": "the Giant Pearl", "quote": "I said do NOT wake Gerald.", "caught_quote": "Gerald is a very light sleeper."},
	4: {"id": "gardener", "name": "The Gardener", "he": "he", "his": "his", "lair": "the Greenhouse", "title": "Garden Party",
		"loot": "the Quiet Lily", "quote": "She'll grow back. Eventually.", "caught_quote": "Mind the roots. No, more."},
	5: {"id": "count_mirror", "name": "Count Mirror", "he": "he", "his": "his", "lair": "the Hall of Mirrors", "title": "Second Look",
		"loot": "the Echoless Mirror", "quote": "Seven years of bad luck, per mirror.", "caught_quote": "Look at me. No, the other me."},
}
const COLOR_NAMES: Array[String] = ["red", "gold", "blue", "green"]

var won: bool = true
## "caught" (guards got you) or "collapse" (the lair came down on you). Only read when won is false.
var loss_reason: String = "caught"
var level_id: int = 1
## Leave empty to use the story villain for level_id.
var villain_name: String = ""
var loot_name: String = ""
var loot_value: int = 0
## Seconds left on the collapse timer at the moment you got out (0 when lost).
var time_left: float = 0.0
var alarms: int = 0
var knockouts: int = 0
var fusions: int = 0
var players: Array[Dictionary] = []
## Seeds headline / charge / award variety. 0 = derive from the data (same run always gives the same page).
var seed: int = 0


func villain() -> Dictionary:
	var v: Dictionary = VILLAINS.get(level_id, VILLAINS[1])
	return v


func villain_display_name() -> String:
	return villain_name if villain_name != "" else String(villain().get("name", "The Collector"))


func loot_display_name() -> String:
	return loot_name if loot_name != "" else String(villain().get("loot", "the loot"))


func player_count() -> int:
	return clampi(players.size(), 0, 4)


func is_collapse() -> bool:
	return not won and loss_reason == "collapse"


func rng_seed() -> int:
	if seed != 0:
		return seed
	return hash("%s|%d|%d|%d|%d|%d|%s" % [won, level_id, loot_value, alarms, knockouts, players.size(), loss_reason]) & 0x7fffffff


## Resolve one player's color to a Color.
static func color_of(p: Dictionary, index: int = 0) -> Color:
	var c: Variant = p.get("color", index)
	if c is Color:
		return c
	var key: String = ""
	if c is int:
		key = COLOR_NAMES[(c as int) % COLOR_NAMES.size()]
	else:
		key = String(c)
	return _palette(key)


static func _palette(key: String) -> Color:
	var table: Dictionary = {"red": Color("e63946"), "gold": Color("f5b800"), "blue": Color("3a86ff"), "green": Color("52b788")}
	return table.get(key, Color("8d99ae"))


static func format_money(v: int) -> String:
	var s: String = str(absi(v))
	var out: String = ""
	var n: int = 0
	for i: int in range(s.length() - 1, -1, -1):
		out = s[i] + out
		n += 1
		if n % 3 == 0 and i > 0:
			out = "," + out
	return ("-" if v < 0 else "") + "$" + out


static func format_time(t: float) -> String:
	var secs: int = maxi(0, int(round(t)))
	return "%d:%02d" % [secs / 60, secs % 60]


static func number_word(n: int) -> String:
	var words: Array[String] = ["ZERO", "ONE", "TWO", "THREE", "FOUR", "FIVE", "SIX", "SEVEN", "EIGHT", "NINE", "TEN"]
	return words[n] if n >= 0 and n < words.size() else str(n)


# ---------------------------------------------------------------- awards and charges

## [award title, stat template ({n} replaced), stat key, mode ("max" or "min"), minimum value to qualify]
const AWARDS: Array = [
	["Carried the Prize (and the team)", "{n}s lugging loot", "carried", "max", 1.0],
	["Most Alarms Tripped", "{n} alarms. Allegedly accidents.", "alarms", "max", 1.0],
	["Professional Floor Inspector", "knocked out {n} times", "knockouts", "max", 1.0],
	["High-Five Hall of Fame", "{n} fusions, all of them loud", "fusions", "max", 1.0],
	["Button Masher of the Year", "{n} power activations", "powers_used", "max", 1.0],
	["Professional Bystander", "stood still for {n}s", "idle_seconds", "max", 1.0],
	["Marathon Runner (to nowhere)", "{n} m of cardio", "distance", "max", 1.0],
	["Suspiciously Quiet", "{n} alarms. Zero. Sus.", "alarms", "min", 0.0],
	["Never Fell Over (Once)", "knocked out {n} times", "knockouts", "min", 0.0],
]
const SPARE_AWARDS: Array = [
	["Moral Support", "was there in spirit and also body"],
	["Emotional Support Cape", "kept morale at 'fine'"],
	["Snack Coordinator", "no snacks were found"],
	["Chief Vibes Officer", "vibes: immaculate"],
	["Backseat Lock-Picker", "shouted 'try the other door'"],
	["Employee of the Month", "employer: unknown"],
]
const CHARGES: Array[String] = [
	"Loitering with intent to monologue",
	"Grand theft: one (1) shiny thing",
	"Resisting a mild suggestion",
	"Unlicensed use of a cape",
	"Disturbing the peace (loudly, with feeling)",
	"Sneaking in a conspicuously non-sneaky way",
	"Impersonating a potted plant",
	"Jaywalking at the scene of a crime",
	"Aiding and abetting a pigeon",
	"Wearing tights in a restricted area",
	"Attempted heroism without a permit",
	"Possession of a very suspicious hat",
]
const CHARGE_BY_STAT: Dictionary = {
	"alarms": "Tripping every alarm in the building (a record)",
	"knockouts": "Napping in a restricted area. Repeatedly.",
	"fusions": "Unlicensed high-fiving",
	"carried": "Carrying a suspiciously heavy bag",
	"idle_seconds": "Standing around looking guilty",
}


## Fills in "award", "award_stat" and "charge" on every player that doesn't have them. Safe to call repeatedly.
func ensure_awards() -> void:
	var r: RandomNumberGenerator = RandomNumberGenerator.new()
	r.seed = rng_seed()
	var taken_players: Dictionary = {}
	var taken_awards: Dictionary = {}
	# Honour explicit overrides first.
	for i: int in players.size():
		if String(players[i].get("award", "")) != "":
			taken_players[i] = true
	# Greedy: each award goes to the best remaining player, if anyone qualifies. Needs at least two different values to be funny.
	for a_idx: int in AWARDS.size():
		var a: Array = AWARDS[a_idx]
		var key: String = a[2]
		var best: int = -1
		var best_val: float = 0.0
		for i: int in players.size():
			if taken_players.has(i):
				continue
			var val: float = float(players[i].get(key, 0))
			if a[3] == "max":
				if val >= float(a[4]) and (best == -1 or val > best_val):
					best = i
					best_val = val
			else:
				if players.size() > 1 and (best == -1 or val < best_val):
					best = i
					best_val = val
		if best == -1 or taken_awards.has(a_idx):
			continue
		if a[3] == "min" and best_val > float(a[4]):
			continue
		taken_players[best] = true
		taken_awards[a_idx] = true
		players[best]["award"] = a[0]
		players[best]["award_stat"] = _singular(String(a[1]).replace("{n}", str(int(round(best_val)))))
	var spare: Array = SPARE_AWARDS.duplicate()
	for i: int in players.size():
		if String(players[i].get("award", "")) == "":
			var pick: int = r.randi() % spare.size()
			players[i]["award"] = spare[pick][0]
			players[i]["award_stat"] = spare[pick][1]
			spare.remove_at(pick)
		# charges: the player's worst stat, otherwise a seeded random one
		if String(players[i].get("charge", "")) == "":
			var worst_key: String = ""
			var worst_val: float = 0.0
			for k: String in CHARGE_BY_STAT:
				var v: float = float(players[i].get(k, 0))
				if v > worst_val:
					worst_val = v
					worst_key = k
			if worst_key != "" and r.randf() < 0.75:
				players[i]["charge"] = CHARGE_BY_STAT[worst_key]
			else:
				players[i]["charge"] = CHARGES[(r.randi() + i * 5) % CHARGES.size()]
	# avoid the same charge twice
	var seen: Dictionary = {}
	for i: int in players.size():
		var c: String = String(players[i]["charge"])
		if seen.has(c):
			players[i]["charge"] = CHARGES[(i * 3 + r.randi()) % CHARGES.size()]
		seen[String(players[i]["charge"])] = true


static func _singular(t: String) -> String:
	return t.replace("1 alarms", "1 alarm").replace("1 times", "1 time").replace("1 fusions", "1 fusion").replace("1 power activations", "1 power activation")


# ---------------------------------------------------------------- demo data

static func demo(won_run: bool = true, player_total: int = 4, level: int = 1, reason: String = "caught") -> RunSummary:
	var s: RunSummary = RunSummary.new()
	s.won = won_run
	s.loss_reason = reason
	s.level_id = level
	s.loot_value = 12450000 if won_run else 3200000
	s.time_left = 47.0 if won_run else 0.0
	s.alarms = 5
	s.knockouts = 3
	s.fusions = 2
	var names: Array[String] = ["Sam", "Priya", "Dex", "Mo"]
	var calls: Array[String] = ["Captain Hush", "The Wobbler", "Mx. Sidestep", "Big Pockets"]
	var stats: Array[Dictionary] = [
		{"alarms": 4, "knockouts": 0, "carried": 38.0, "fusions": 2, "powers_used": 17, "idle_seconds": 12.0, "distance": 910.0},
		{"alarms": 1, "knockouts": 2, "carried": 4.0, "fusions": 2, "powers_used": 31, "idle_seconds": 20.0, "distance": 1220.0},
		{"alarms": 0, "knockouts": 1, "carried": 0.0, "fusions": 1, "powers_used": 6, "idle_seconds": 96.0, "distance": 480.0},
		{"alarms": 0, "knockouts": 0, "carried": 9.0, "fusions": 0, "powers_used": 9, "idle_seconds": 33.0, "distance": 760.0},
	]
	for i: int in clampi(player_total, 1, 4):
		var p: Dictionary = stats[i].duplicate()
		p["name"] = names[i]
		p["callsign"] = calls[i]
		p["color"] = COLOR_NAMES[i]
		s.players.append(p)
	s.ensure_awards()
	return s
