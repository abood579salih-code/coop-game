class_name NewspaperDebrief
extends EndScreenBase
## The generated front page of THE DAILY CAPER: spins in from far away, lands with a thud, then reads like a real (very silly) front page.
## Headline, sub-headline, body, caption, weather and classifieds are all generated from the RunSummary.
## Usage: var s := NewspaperDebrief.new() (or instance newspaper_debrief.tscn), add_child(s), s.show_summary(summary).
## Optional: s.set_photo(texture) swaps the drawn photo for a real screenshot, printed through the same newsprint halftone.
## Signal: continue_pressed. Button: ContinueButton.

signal continue_pressed

const PAPER_W: float = 1160.0
const PAPER_H: float = 640.0
const INK: Color = Color("1a1426")
const RED_INK: Color = Color("b3202e")
const MARGIN: float = 28.0
const MASTHEAD: String = "THE DAILY CAPER"
const TAGLINE: String = "All the news that's fit to steal."

const WEEKDAYS: Array[String] = ["SUNDAY", "MONDAY", "TUESDAY", "WEDNESDAY", "THURSDAY", "FRIDAY", "SATURDAY"]
const MONTHS: Array[String] = ["JANUARY", "FEBRUARY", "MARCH", "APRIL", "MAY", "JUNE", "JULY", "AUGUST", "SEPTEMBER", "OCTOBER", "NOVEMBER", "DECEMBER"]

## Headline templates. o = outcome (win / caught / collapse), need = extra condition (empty = generic fallback for that outcome).
## Placeholders: {villain} {loot} {loot_name} {lair} {crew} {alarms} {ko} {fusions} {time}
const TEMPLATES: Array[Dictionary] = [
	{"o": "win", "need": "", "h": "{villain} ROBBED BLIND BY {crew}-PERSON CREW", "s": "Police say they were at lunch. All of them. At the same lunch."},
	{"o": "win", "need": "", "h": "HEROES STEAL BACK EVERYTHING, LEAVE TIP", "s": "{villain} describes the losses as 'curated'."},
	{"o": "win", "need": "", "h": "{loot} GONE! {villain} DEMANDS TO SEE THE MANAGER", "s": "The manager is also missing. The manager is {villain}."},
	{"o": "win", "need": "", "h": "{villain} LOSES {loot_name}, BLAMES THE LIGHTING", "s": "Experts agree the lighting was 'fine, honestly'."},
	{"o": "win", "need": "", "h": "ELEGANT HEIST LEAVES {lair} WONDERING WHAT HIT IT", "s": "The answer is {crew_people} and a bag."},
	{"o": "win", "need": "photo_finish", "h": "CLOSE SHAVE! HEROES ESCAPE WITH {time} TO SPARE", "s": "Witnesses report a lot of screaming. Some of it cheerful."},
	{"o": "win", "need": "fast", "h": "HEIST OF THE CENTURY OVER BEFORE LUNCH", "s": "{time} still on the clock. Crew requests a bigger lair next time."},
	{"o": "win", "need": "clean", "h": "ZERO ALARMS! {villain} UNSURE ANYONE WAS EVEN HERE", "s": "Security footage shows 'a bit of a draught'."},
	{"o": "win", "need": "noisy", "h": "{alarms} ALARMS, ONE GETAWAY: NEIGHBOURS FILE COMPLAINT", "s": "Heroes call it 'a team-building exercise'."},
	{"o": "win", "need": "klutzy", "h": "HEROES FALL OVER {ko} TIMES, STILL WIN", "s": "Doctors: 'That is not how knees are supposed to work.'"},
	{"o": "win", "need": "rich", "h": "{loot} STOLEN IN BROAD DAYLIGHT (IT WAS NIGHT)", "s": "Authorities baffled. Authorities also late."},
	{"o": "win", "need": "fusion", "h": "{fusions} HIGH-FIVES RATTLE CITY, NO ONE HURT (MUCH)", "s": "Experts urge restraint. Heroes urge more high-fives."},
	{"o": "win", "need": "solo", "h": "ONE-HERO SHOW: LONE CAPER TAKES ON {villain}, WINS", "s": "Colleagues were 'busy'. Colleagues are unconfirmed."},
	{"o": "caught", "need": "", "h": "BUSTED! {masterminds} NABBED IN THE ACT", "s": "Their defence: 'We were told there'd be snacks.'"},
	{"o": "caught", "need": "", "h": "{villain} CAPTURES HEROES, FILES THEM UNDER 'H'", "s": "'Mint condition,' {villain} says. 'Mostly.'"},
	{"o": "caught", "need": "", "h": "CAUGHT RED-HANDED (AND BLUE-, GOLD- AND GREEN-)", "s": "Police say the colour coding made it easy."},
	{"o": "caught", "need": "", "h": "HEROES LOCKED UP; BAIL SET AT ONE (1) {loot_noun}", "s": "Lawyers are 'optimistic'. Lawyers are also pigeons."},
	{"o": "caught", "need": "noisy", "h": "{alarms} ALARMS LATER, GUARDS FINALLY NOTICE HEROES", "s": "'It was a bit obvious,' admits one guard, to himself."},
	{"o": "caught", "need": "klutzy", "h": "HEROES TRIP OVER OWN CAPES, ARRESTED LYING DOWN", "s": "Officers had only to stand there."},
	{"o": "collapse", "need": "", "h": "{lair} FALLS ON HEROES; {villain} CALLS IT 'RENOVATION'", "s": "Nobody was hurt. Several people were flat."},
	{"o": "collapse", "need": "", "h": "FLATTENED! HEROES LEARN WHY WE DON'T LINGER", "s": "Next time: leave when the floor starts leaving."},
	{"o": "collapse", "need": "", "h": "BUILDING SOLD AS-IS, WITH CREW INSIDE", "s": "{villain} lists the rubble as 'rustic'."},
	{"o": "collapse", "need": "", "h": "DEMOLITION CREW NO-SHOW; HEROES DO IT THEMSELVES", "s": "Union representatives are furious. Also impressed."},
	{"o": "collapse", "need": "noisy", "h": "{alarms} ALARMS AND A BUILDING: A VERY BAD NIGHT OUT", "s": "Neighbours say they heard it all and saw some of it."},
]

const WEATHER: Array[String] = [
	"Scattered guards. 80% chance of pursuit. Wind: loud.",
	"Cloudy with a chance of laser grids. Cape-friendly breeze.",
	"Sunny spells, then spotlights. Bring a mask.",
	"Heavy confetti later. Stray pigeons likely.",
]
const WEATHER_LOSS: Array[String] = [
	"Gloomy, with rubble in the afternoon. Brighter after bail.",
	"Dust, then more dust. Expect sirens by evening.",
]
const CLASSIFIEDS: Array[String] = [
	"FOR SALE: One cape, barely used, lightly flattened. Ask for Dex.",
	"LOST: Dignity. Last seen in a laundromat. Reward: snacks.",
	"WANTED: A better hiding spot. No bins. Apply within.",
	"HELP WANTED: Henchman. Must like museums. Dental unclear.",
	"FREE TO GOOD HOME: Alarm system (tripped). Works loudly.",
	"PERSONAL: Madge, I know you're in case 14. Wave twice.",
	"WANTED: Left glove. It was a good glove. See Auntie Static.",
]
const TICKERS: Array[String] = [
	"CONTINUED ON PAGE 7 (THERE IS NO PAGE 7)",
	"SPORTS: LOCAL PIGEON WINS AGAIN, NO ONE SURPRISED",
	"CROSSWORD: 4 ACROSS, 'TO STEAL, POLITELY' (5)",
	"HOROSCOPE: TODAY YOU WILL BE EXTREMELY ALLEGED",
]

var paper_root: Control
var paper: Control
var photo_vp: SubViewport
var photo_art: HeistPhoto
var photo_rect: TextureRect
var photo_mat: ShaderMaterial
var continue_button: Button
var headline_text: String = ""
var subheadline_text: String = ""
var body_paragraphs: Array[String] = []
var _custom_photo: Texture2D
var _sepia_custom: bool = false
var _paper_center: Vector2


class MiniHero extends Control:
	var col: Color = Color.RED
	var unit: float = 1.0
	var idx: int = 0

	func _draw() -> void:
		ScreenKit.draw_hero(self, Vector2(size.x * 0.5, size.y - 2.0 * unit), size.y - 4.0 * unit, col, 1, 1.6 * unit, idx)


class RuleLine extends Control:
	var ink: Color = Color("1a1426")
	var thick: float = 2.0
	var double: bool = false

	func _draw() -> void:
		draw_rect(Rect2(0, 0, size.x, thick), ink)
		if double:
			draw_rect(Rect2(0, size.y - thick * 0.6, size.x, thick * 0.6), ink)


class Box extends Control:
	var ink: Color = Color("1a1426")
	var fill: Color = Color(0, 0, 0, 0)
	var thick: float = 2.0
	var header_h: float = 0.0
	var dashed: bool = false

	func _draw() -> void:
		if fill.a > 0.0:
			draw_rect(Rect2(Vector2.ZERO, size), fill)
		if dashed:
			var x: float = 0.0
			while x < size.x:
				draw_line(Vector2(x, 0), Vector2(minf(x + thick * 3.0, size.x), 0), ink, thick)
				draw_line(Vector2(x, size.y), Vector2(minf(x + thick * 3.0, size.x), size.y), ink, thick)
				x += thick * 6.0
			var y: float = 0.0
			while y < size.y:
				draw_line(Vector2(0, y), Vector2(0, minf(y + thick * 3.0, size.y)), ink, thick)
				draw_line(Vector2(size.x, y), Vector2(size.x, minf(y + thick * 3.0, size.y)), ink, thick)
				y += thick * 6.0
		else:
			draw_rect(Rect2(Vector2.ZERO, size), ink, false, thick)
		if header_h > 0.0:
			draw_rect(Rect2(0, 0, size.x, header_h), ink)


func _demo_summary() -> RunSummary:
	return RunSummary.demo(true, 4, 1)


## Swap the drawn picture for a real screenshot. It is cropped to the photo box and printed through the same halftone, in sepia.
func set_photo(texture: Texture2D) -> void:
	_custom_photo = texture
	_apply_photo()


func _make_backdrop() -> Control:
	var c: ColorRect = ColorRect.new()
	c.color = Color.WHITE
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = load("res://screens/shaders/rays.gdshader") as Shader
	m.set_shader_parameter("aspect", maxf(1.0, size.x / maxf(1.0, size.y)))
	m.set_shader_parameter("center", Vector2(0.5, 0.5))
	m.set_shader_parameter("base_color", Color("0b1330"))
	m.set_shader_parameter("ray_color", Color("23366e"))
	m.set_shader_parameter("rays", 22.0)
	m.set_shader_parameter("intensity", 0.7)
	c.material = m
	return c


# ------------------------------------------------------------------ generation (static, usable on their own)

static func _tags(s: RunSummary) -> Array[String]:
	var tags: Array[String] = []
	if s.won:
		if s.time_left >= 90.0:
			tags.append("fast")
		if s.time_left > 0.0 and s.time_left < 12.0:
			tags.append("photo_finish")
		if s.loot_value >= 5000000:
			tags.append("rich")
		if s.fusions >= 3:
			tags.append("fusion")
	if s.alarms == 0 and s.won:
		tags.append("clean")
	if s.alarms >= 6:
		tags.append("noisy")
	if s.knockouts >= 4:
		tags.append("klutzy")
	if s.player_count() == 1:
		tags.append("solo")
	return tags


static func _outcome(s: RunSummary) -> String:
	if s.won:
		return "win"
	return "collapse" if s.is_collapse() else "caught"


static func time_words(t: float) -> String:
	var secs: int = int(round(t))
	if secs < 60:
		return "%d SECOND%s" % [secs, "" if secs == 1 else "S"]
	return RunSummary.format_time(t)


static func _vars(s: RunSummary) -> Dictionary:
	var v: Dictionary = s.villain()
	return {
		"villain": s.villain_display_name().to_upper(),
		"loot": RunSummary.format_money(s.loot_value),
		"loot_name": s.loot_display_name().to_upper(),
		"loot_noun": s.loot_display_name().to_upper().trim_prefix("THE "),
		"lair": String(v.get("lair", "the lair")).to_upper(),
		"crew": RunSummary.number_word(maxi(1, s.player_count())),
		"crew_people": ("one person" if s.player_count() <= 1 else "%s people" % RunSummary.number_word(s.player_count()).to_lower()),
		"masterminds": ("ONE 'MASTERMIND'" if s.player_count() <= 1 else "%s 'MASTERMINDS'" % RunSummary.number_word(s.player_count())),
		"alarms": str(s.alarms),
		"ko": str(s.knockouts),
		"fusions": str(s.fusions),
		"time": time_words(s.time_left),
	}


static func _fill(t: String, vars: Dictionary) -> String:
	var out: String = t
	for k: String in vars:
		out = out.replace("{" + k + "}", String(vars[k]))
	return out


static func headline_template_count() -> int:
	return TEMPLATES.size()


## Picks a headline + sub-headline for the run. Specific templates (clean run, photo finish, lots of knockouts...) win over the generic ones.
## Same summary -> same headline (it is seeded from the summary).
static func generate_headline(s: RunSummary) -> Dictionary:
	var outcome: String = _outcome(s)
	var tags: Array[String] = _tags(s)
	var specific: Array[Dictionary] = []
	var generic: Array[Dictionary] = []
	for t: Dictionary in TEMPLATES:
		if t["o"] != outcome:
			continue
		if String(t["need"]) == "":
			generic.append(t)
		elif tags.has(String(t["need"])):
			specific.append(t)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = s.rng_seed()
	var pool: Array[Dictionary] = specific if (not specific.is_empty() and rng.randf() < 0.8) else generic
	var pick: Dictionary = pool[rng.randi() % pool.size()]
	var vars: Dictionary = _vars(s)
	var sub: String = _fill(String(pick["s"]), vars)
	# sub-headlines use normal-case names
	sub = sub.replace(String(vars["villain"]), s.villain_display_name()).replace(String(vars["time"]), String(vars["time"]).to_lower())
	return {"headline": _fill(String(pick["h"]), vars), "sub": sub, "template": pick}


static func _cap(t: String) -> String:
	return t.substr(0, 1).to_upper() + t.substr(1)


static func _names_list(s: RunSummary) -> String:
	var names: Array[String] = []
	for i: int in s.player_count():
		names.append(String(s.players[i].get("name", "A Hero")))
	if names.is_empty():
		return "a mystery crew"
	if names.size() == 1:
		return names[0]
	return ", ".join(names.slice(0, names.size() - 1)) + " and " + names[names.size() - 1]


static func _alarm_line(s: RunSummary, rng: RandomNumberGenerator) -> String:
	if s.alarms == 0:
		return "Not one alarm sounded, which security experts describe as 'deeply suspicious'."
	if s.alarms == 1:
		return "One alarm sounded, briefly, almost politely."
	return "%d alarms sounded, which neighbours described as '%s'." % [s.alarms, ["a lot", "rude", "unreasonable", "extremely a lot"][rng.randi() % 4]]


static func _ko_line(s: RunSummary) -> String:
	if s.knockouts == 0:
		return "Nobody hit the floor. Floors were disappointed."
	if s.knockouts == 1:
		return "One hero briefly hit the floor, and says it was on purpose."
	return "Heroes hit the floor %d times, and insist every one was on purpose." % s.knockouts


## Body paragraphs (most important first). The layout drops from the end if space runs out.
static func generate_body(s: RunSummary) -> Array[String]:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = s.rng_seed() + 17
	var v: Dictionary = s.villain()
	var vn: String = s.villain_display_name()
	var he: String = String(v.get("he", "he"))
	var his: String = String(v.get("his", "his"))
	var self_word: String = "herself" if he == "she" else "himself"
	var lair: String = String(v.get("lair", "the lair"))
	var names: String = _names_list(s)
	var paras: Array[String] = []
	match _outcome(s):
		"win":
			paras.append("PORT SUNDAY. %s walked out of %s last night carrying %s and, according to witnesses, an alarming amount of confidence. %s was across town at a gala at the time, toasting %s." % [names, lair, s.loot_display_name(), vn, self_word])
			paras.append("The haul is valued at %s. %s %s" % [RunSummary.format_money(s.loot_value), _alarm_line(s, rng), _ko_line(s)])
			if s.fusions > 0:
				paras.append("Neighbours also report %d high-five%s of unusual power. 'The windows are still humming,' said one.%s" % [s.fusions, "" if s.fusions == 1 else "s", ""])
			else:
				paras.append("No high-fives were reported, which experts find sad and slightly suspicious.")
			paras.append("The crew left with %s on the clock. %s could not be reached for comment; %s was busy counting %s remaining things." % [time_words(s.time_left).to_lower(), vn, he, his])
			paras.append("'%s' said %s, to nobody in particular." % [String(v.get("quote", "Hmph.")), vn])
		"caught":
			paras.append("PORT SUNDAY. %s were taken into custody at %s late last night after %s" % [names, lair, _alarm_line(s, rng).to_lower().replace("which neighbours described as", "described by neighbours as")])
			paras.append("%s watched the arrest from %s gala by video call. '%s' %s said, cheerfully." % [vn, his, String(v.get("caught_quote", "Don't struggle.")), he])
			paras.append("Loot worth %s was returned to its display case, which sources describe as 'relieved'. %s" % [RunSummary.format_money(s.loot_value), _ko_line(s)])
			paras.append("Bail has been set at one %s. Lawyers for the crew are 'optimistic'. The crew's lawyers are, as ever, pigeons." % s.loot_display_name().trim_prefix("the ").trim_prefix("The "))
		_:
			paras.append("PORT SUNDAY. %s came down at roughly the worst moment, with %s still inside. %s called it 'a long-planned renovation'." % [_cap(lair), names, vn])
			paras.append("Rescue crews found %s pairs of boots poking out of the rubble. %s" % [RunSummary.number_word(maxi(1, s.player_count())).to_lower(), _ko_line(s)])
			paras.append(_alarm_line(s, rng))
			paras.append("The loot, worth %s, remains under several tonnes of history. Anyone finding it is asked to leave it alone and call %s." % [RunSummary.format_money(s.loot_value), vn])
			paras.append("'%s' said %s." % [String(v.get("quote", "Hmph.")), vn])
	return paras


static func generate_caption(s: RunSummary) -> String:
	var names: String = _names_list(s)
	match _outcome(s):
		"win":
			return "Last night: %s leaving %s in a hurry. Photo: anonymous pigeon." % [names, String(s.villain().get("lair", "the lair"))]
		"caught":
			return "%s, moments before the 'smile for the camera' part. Photo: Port Sunday P.D." % names
		_:
			return "%s (boots only). Photo: passing seagull." % names


# ------------------------------------------------------------------ build

func _build_content() -> void:
	var gen: Dictionary = generate_headline(summary)
	headline_text = gen["headline"]
	subheadline_text = gen["sub"]
	body_paragraphs = generate_body(summary)
	var k: float = u * minf(1.0, stage.size.x / (PAPER_W / 1280.0 * 1280.0))
	paper_root = Control.new()
	paper_root.name = "PaperRoot"
	paper_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var psize: Vector2 = Vector2(PAPER_W, PAPER_H) * u
	paper_root.size = psize
	_paper_center = Vector2(stage.size.x * 0.5, 10.0 * u + psize.y * 0.5)
	paper_root.position = _paper_center - psize * 0.5
	paper_root.pivot_offset = psize * 0.5
	stage.add_child(paper_root)
	# drop shadow
	var shadow: ColorRect = ColorRect.new()
	shadow.color = Color(0, 0, 0, 0.5)
	shadow.size = psize
	shadow.position = Vector2(10, 14) * u
	shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	paper_root.add_child(shadow)
	paper = Control.new()
	paper.name = "Paper"
	paper.size = psize
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	paper_root.add_child(paper)
	var base: ColorRect = ColorRect.new()
	base.size = psize
	base.color = Color.WHITE
	var bm: ShaderMaterial = ShaderMaterial.new()
	bm.shader = load("res://screens/shaders/paper_base.gdshader") as Shader
	bm.set_shader_parameter("rect_px", psize)
	base.material = bm
	base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	paper.add_child(base)

	_build_masthead()
	_build_headline()
	_build_body()
	_build_sidebar()

	var overlay: ColorRect = ColorRect.new()
	overlay.name = "PaperOverlay"
	overlay.size = psize
	overlay.color = Color.WHITE
	var om: ShaderMaterial = ShaderMaterial.new()
	om.shader = load("res://screens/shaders/paper_overlay.gdshader") as Shader
	om.set_shader_parameter("rect_px", psize)
	overlay.material = om
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	paper_root.add_child(overlay)

	continue_button = make_button("CONTINUE", "ContinueButton", Rect2((stage.size.x - 300 * u) * 0.5, 660 * u, 300 * u, 54 * u))
	continue_button.pressed.connect(func() -> void: continue_pressed.emit())
	stage.add_child(continue_button)
	_apply_photo()


func _p(v: float) -> float:
	return v * u


func _rule(x: float, y: float, w: float, thick: float = 2.0, double: bool = false, h: float = 0.0) -> void:
	var r: RuleLine = RuleLine.new()
	r.ink = INK
	r.thick = thick * u
	r.double = double
	r.position = Vector2(_p(x), _p(y))
	r.size = Vector2(_p(w), _p(h if h > 0.0 else thick))
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	paper.add_child(r)


func _text(t: String, font: Font, color: Color, x: float, y: float, w: float, h: float, max_size: float, min_size: float = 8.0,
		align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, valign: VerticalAlignment = VERTICAL_ALIGNMENT_CENTER, gap: float = 0.0) -> Label:
	var l: Label = ScreenKit.label(t, font, color, Vector2(_p(x), _p(y)), Vector2(_p(w), _p(h)), int(_p(max_size)), int(_p(min_size)), align, valign, Color(0, 0, 0, 0), 0, _p(gap))
	paper.add_child(l)
	return l


func _build_masthead() -> void:
	var inner: float = PAPER_W - MARGIN * 2.0
	var ear_w: float = 196.0
	# left ear: weather
	var wbox: Box = Box.new()
	wbox.ink = INK
	wbox.thick = _p(2.0)
	wbox.header_h = _p(18.0)
	wbox.position = Vector2(_p(MARGIN), _p(16))
	wbox.size = Vector2(_p(ear_w), _p(88))
	wbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	paper.add_child(wbox)
	_text("TODAY'S FORECAST", ScreenKit.serif(true), Color("f3ead2"), MARGIN + 4, 16, ear_w - 8, 18, 11, 6, HORIZONTAL_ALIGNMENT_CENTER)
	var wtxt: String = (WEATHER[summary.rng_seed() % WEATHER.size()] if summary.won else WEATHER_LOSS[summary.rng_seed() % WEATHER_LOSS.size()])
	_text(wtxt, ScreenKit.serif(false, true), INK, MARGIN + 8, 38, ear_w - 16, 64, 15, 8, HORIZONTAL_ALIGNMENT_CENTER)
	# right ear: price / edition
	var rbox: Box = Box.new()
	rbox.ink = INK
	rbox.thick = _p(2.0)
	rbox.header_h = _p(18.0)
	rbox.position = Vector2(_p(MARGIN + inner - ear_w), _p(16))
	rbox.size = Vector2(_p(ear_w), _p(88))
	rbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	paper.add_child(rbox)
	_text("PRICE", ScreenKit.serif(true), Color("f3ead2"), MARGIN + inner - ear_w + 4, 16, ear_w - 8, 18, 11, 6, HORIZONTAL_ALIGNMENT_CENTER)
	_text("ONE SHINY BUTTON", ScreenKit.bangers(), INK, MARGIN + inner - ear_w + 6, 36, ear_w - 12, 36, 28, 10, HORIZONTAL_ALIGNMENT_CENTER)
	_text("(or one (1) snow globe, no change given)", ScreenKit.serif(false, true), Color("4a4358"), MARGIN + inner - ear_w + 6, 72, ear_w - 12, 30, 12, 7, HORIZONTAL_ALIGNMENT_CENTER)
	# masthead
	var mx: float = MARGIN + ear_w + 12.0
	var mw: float = inner - ear_w * 2.0 - 24.0
	var m: Label = ScreenKit.shout(MASTHEAD, ScreenKit.bangers(), INK, Vector2(_p(mx), _p(8)), Vector2(_p(mw), _p(78)), int(_p(88)), Color(0, 0, 0, 0), 0)
	paper.add_child(m)
	_text("★   %s   ★" % TAGLINE.to_upper(), ScreenKit.serif(true, true), RED_INK, mx, 84, mw, 20, 14, 8, HORIZONTAL_ALIGNMENT_CENTER)
	# dateline bar
	_rule(MARGIN, 112, inner, 3.0, true, 26)
	var date: Dictionary = Time.get_date_dict_from_system()
	var wd: String = WEEKDAYS[int(date.get("weekday", 0)) % 7]
	var mo: String = MONTHS[(int(date.get("month", 1)) - 1) % 12]
	_text("VOL. CXVII  ·  No. %s" % RunSummary.format_money(12040 + summary.level_id).trim_prefix("$"), ScreenKit.serif(true), INK, MARGIN + 6, 114, 300, 22, 13, 7, HORIZONTAL_ALIGNMENT_LEFT)
	_text("PORT SUNDAY, %s, %s %d" % [wd, mo, int(date.get("day", 1))], ScreenKit.serif(true), INK, MARGIN + 300, 114, inner - 600, 22, 13, 7, HORIZONTAL_ALIGNMENT_CENTER)
	_text("HEIST FINAL  ·  LATE EDITION", ScreenKit.serif(true), INK, MARGIN + inner - 306, 114, 300, 22, 13, 7, HORIZONTAL_ALIGNMENT_RIGHT)


func _build_headline() -> void:
	var inner: float = PAPER_W - MARGIN * 2.0
	var l: Label = _text(_balanced(headline_text, ScreenKit.bangers(), _p(inner), _p(100)), ScreenKit.bangers(), INK, MARGIN, 144, inner, 140, 100, 34, HORIZONTAL_ALIGNMENT_CENTER, VERTICAL_ALIGNMENT_CENTER, -6.0)
	l.name = "Headline"
	_rule(MARGIN + 60, 288, inner - 120, 1.5)
	var s: Label = _text(subheadline_text, ScreenKit.serif(true, true), Color("3a3350"), MARGIN + 30, 291, inner - 60, 34, 22, 10, HORIZONTAL_ALIGNMENT_CENTER)
	s.name = "SubHeadline"
	_rule(MARGIN + 60, 328, inner - 120, 1.5)


## If the headline would not fit on one line at full size, break it at the space nearest the middle so both lines are about equal.
func _balanced(text: String, font: Font, width: float, max_px: float) -> String:
	if font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, int(max_px)).x <= width:
		return text
	var mid: int = text.length() / 2
	var best: int = -1
	for i: int in text.length():
		if text[i] == " " and (best == -1 or absi(i - mid) < absi(best - mid)):
			best = i
	if best == -1:
		return text
	return text.substr(0, best) + "\n" + text.substr(best + 1)


func _build_body() -> void:
	var top: float = 338.0
	var body_h: float = 268.0
	var photo_w: float = 424.0
	var photo_h: float = 212.0
	# photo (SubViewport drawn once, shown through the halftone shader)
	photo_vp = SubViewport.new()
	photo_vp.size = Vector2i(int(photo_w * 2), int(photo_h * 2))
	photo_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	photo_vp.transparent_bg = false
	photo_art = HeistPhoto.new()
	photo_art.size = Vector2(photo_vp.size)
	photo_vp.add_child(photo_art)
	photo_art.setup(summary)
	paper.add_child(photo_vp)
	photo_rect = TextureRect.new()
	photo_rect.name = "Photo"
	photo_rect.position = Vector2(_p(MARGIN), _p(top))
	photo_rect.size = Vector2(_p(photo_w), _p(photo_h))
	photo_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	photo_rect.stretch_mode = TextureRect.STRETCH_SCALE
	photo_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	photo_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	photo_mat = ShaderMaterial.new()
	photo_mat.shader = load("res://screens/shaders/halftone_photo.gdshader") as Shader
	photo_mat.set_shader_parameter("rect_px", photo_rect.size)
	photo_mat.set_shader_parameter("cell", maxf(2.5, _p(3.6)))
	photo_rect.material = photo_mat
	paper.add_child(photo_rect)
	var frame: Box = Box.new()
	frame.ink = INK
	frame.thick = _p(3.0)
	frame.position = photo_rect.position
	frame.size = photo_rect.size
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	paper.add_child(frame)
	# exclusive tag
	var tag: Label = ScreenKit.shout("EXCLUSIVE!", ScreenKit.bangers(), Color("fff6e0"), Vector2(_p(MARGIN + 12), _p(top + 12)), Vector2(_p(112), _p(30)), int(_p(26)), Color("8a1520"), int(_p(5)))
	tag.rotation_degrees = -6.0
	tag.pivot_offset = tag.size * 0.5
	tag.add_theme_color_override("font_color", Color("fff6e0"))
	paper.add_child(tag)
	_text(generate_caption(summary), ScreenKit.serif(false, true), Color("2a2238"), MARGIN, top + photo_h + 4, photo_w, body_h - photo_h - 4, 14, 8, HORIZONTAL_ALIGNMENT_LEFT, VERTICAL_ALIGNMENT_TOP)

	# two body columns
	var cx: float = MARGIN + photo_w + 14.0
	var cw: float = 180.0
	var cols: Array[String] = _split_columns(cw, body_h)
	_rule_v(cx - 7, top, body_h)
	var c1: Label = _text(cols[0], ScreenKit.serif(), INK, cx, top, cw, body_h, _col_font_px, _col_font_px, HORIZONTAL_ALIGNMENT_LEFT, VERTICAL_ALIGNMENT_TOP)
	c1.name = "Column1"
	_rule_v(cx + cw + 6, top, body_h)
	var c2: Label = _text(cols[1], ScreenKit.serif(), INK, cx + cw + 13, top, cw, body_h, _col_font_px, _col_font_px, HORIZONTAL_ALIGNMENT_LEFT, VERTICAL_ALIGNMENT_TOP)
	c2.name = "Column2"
	_rule_v(cx + cw * 2 + 19, top, body_h)


var _col_font_px: float = 13.0


func _rule_v(x: float, y: float, h: float) -> void:
	var r: ColorRect = ColorRect.new()
	r.color = Color(INK.r, INK.g, INK.b, 0.7)
	r.position = Vector2(_p(x), _p(y))
	r.size = Vector2(maxf(1.0, _p(1.2)), _p(h))
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	paper.add_child(r)


## Flow the paragraphs into two columns at the biggest font size that fits, dropping trailing paragraphs if even the smallest does not.
func _split_columns(col_w: float, col_h: float) -> Array[String]:
	var font: Font = ScreenKit.serif()
	var w: float = _p(col_w)
	var h: float = _p(col_h)
	var paras: Array[String] = body_paragraphs.duplicate()
	while true:
		var text: String = "\n".join(PackedStringArray(paras)).replace("\n", "\n ")
		text = " " + text
		var words: PackedStringArray = text.split(" ")
		for step: int in range(32, 19, -1):
			var px: float = step * 0.5
			var fs: int = int(round(px * u))
			var first: String = ""
			var rest: PackedStringArray = PackedStringArray()
			var idx: int = 0
			while idx < words.size():
				var trial: String = first + ("" if first == "" else " ") + words[idx]
				var sz: Vector2 = font.get_multiline_string_size(trial, HORIZONTAL_ALIGNMENT_LEFT, w, fs, -1, TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE)
				if sz.y > h * 0.93:
					break
				first = trial
				idx += 1
			rest = words.slice(idx)
			var second: String = " ".join(rest)
			var sz2: Vector2 = font.get_multiline_string_size(second, HORIZONTAL_ALIGNMENT_LEFT, w, fs, -1, TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE)
			if sz2.y <= h * 0.93:
				_col_font_px = px
				return [first, second]
		if paras.size() <= 1:
			break
		paras.remove_at(paras.size() - 1)
	_col_font_px = 10.0
	return [paras[0] if not paras.is_empty() else "", ""]


func _build_sidebar() -> void:
	var inner: float = PAPER_W - MARGIN * 2.0
	var sx: float = MARGIN + 424.0 + 14.0 + 180.0 * 2.0 + 13.0 + 26.0 + 6.0
	var sw: float = MARGIN + inner - sx
	var top: float = 338.0
	var body_h: float = 268.0
	var n: int = maxi(1, summary.player_count())
	var head_h: float = 26.0
	var box: Box = Box.new()
	box.ink = INK
	box.thick = _p(2.5)
	box.header_h = _p(head_h)
	box.position = Vector2(_p(sx), _p(top))
	box.size = Vector2(_p(sw), _p(body_h - 78.0))
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	paper.add_child(box)
	_text("CREW REPORT CARD", ScreenKit.bangers(), Color("f3ead2"), sx + 4, top, sw - 8, head_h, 22, 10, HORIZONTAL_ALIGNMENT_CENTER)
	var avail: float = body_h - 78.0 - head_h
	var row_h: float = minf(84.0, avail / n)
	for i: int in n:
		var p: Dictionary = summary.players[i] if i < summary.players.size() else {"name": "Mystery Hero", "color": i, "award": "Moral Support", "award_stat": ""}
		var ry: float = top + head_h + i * row_h
		if i > 0:
			var sep: ColorRect = ColorRect.new()
			sep.color = Color(INK.r, INK.g, INK.b, 0.35)
			sep.position = Vector2(_p(sx + 8), _p(ry))
			sep.size = Vector2(_p(sw - 16), maxf(1.0, _p(1.0)))
			sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
			paper.add_child(sep)
		var mh: MiniHero = MiniHero.new()
		mh.col = RunSummary.color_of(p, i)
		mh.unit = u
		mh.idx = i
		mh.position = Vector2(_p(sx + 8), _p(ry + 4))
		mh.size = Vector2(_p(34), _p(row_h - 8))
		mh.mouse_filter = Control.MOUSE_FILTER_IGNORE
		paper.add_child(mh)
		var tx: float = sx + 48.0
		var tw_: float = sw - 56.0
		_text(String(p.get("award", "Participant")), ScreenKit.serif(true), RED_INK, tx, ry + 2, tw_, row_h * 0.5, 14, 8, HORIZONTAL_ALIGNMENT_LEFT, VERTICAL_ALIGNMENT_TOP)
		_text("%s: %s" % [String(p.get("name", "Hero")), String(p.get("award_stat", ""))], ScreenKit.serif(false, true), INK, tx, ry + row_h * 0.5 + 1, tw_, row_h * 0.5 - 4, 12, 8, HORIZONTAL_ALIGNMENT_LEFT, VERTICAL_ALIGNMENT_TOP)
	var used: float = row_h * n
	if avail - used >= 44.0:
		var qy: float = top + head_h + used
		var sep2: ColorRect = ColorRect.new()
		sep2.color = Color(INK.r, INK.g, INK.b, 0.35)
		sep2.position = Vector2(_p(sx + 8), _p(qy))
		sep2.size = Vector2(_p(sw - 16), maxf(1.0, _p(1.0)))
		sep2.mouse_filter = Control.MOUSE_FILTER_IGNORE
		paper.add_child(sep2)
		var vq: String = String(summary.villain().get("quote" if summary.won else "caught_quote", ""))
		_text("%s SAYS:" % summary.villain_display_name().to_upper(), ScreenKit.serif(true), RED_INK, sx + 10, qy + 4, sw - 20, 16, 12, 7, HORIZONTAL_ALIGNMENT_LEFT)
		_text("'%s'" % vq, ScreenKit.serif(false, true), INK, sx + 10, qy + 20, sw - 20, avail - used - 24.0, 17, 8, HORIZONTAL_ALIGNMENT_LEFT, VERTICAL_ALIGNMENT_TOP)
	# classifieds
	var cy: float = top + body_h - 70.0
	var cbox: Box = Box.new()
	cbox.ink = INK
	cbox.thick = _p(1.6)
	cbox.dashed = true
	cbox.position = Vector2(_p(sx), _p(cy))
	cbox.size = Vector2(_p(sw), _p(70))
	cbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	paper.add_child(cbox)
	var r: RandomNumberGenerator = RandomNumberGenerator.new()
	r.seed = summary.rng_seed() + 5
	var ad: String = CLASSIFIEDS[r.randi() % CLASSIFIEDS.size()]
	_text("CLASSIFIEDS", ScreenKit.bangers(), RED_INK, sx + 8, cy + 2, 120, 20, 17, 9, HORIZONTAL_ALIGNMENT_LEFT)
	_text(ad, ScreenKit.serif(true), INK, sx + 8, cy + 22, sw - 16, 46, 14, 8, HORIZONTAL_ALIGNMENT_LEFT, VERTICAL_ALIGNMENT_TOP)
	# ticker along the bottom
	var tk: String = TICKERS[r.randi() % TICKERS.size()]
	_rule(MARGIN, 614, inner, 1.5)
	_text("%s   ·   THE DAILY CAPER: IF IT'S STOLEN, WE'LL PRINT IT" % tk, ScreenKit.serif(true), Color("4a4358"), MARGIN, 616, inner, 20, 12, 7, HORIZONTAL_ALIGNMENT_CENTER)


func _apply_photo() -> void:
	if photo_rect == null:
		return
	if _custom_photo != null:
		# crop-to-cover into the box so the halftone grid maps 1:1 onto the box
		var ts: Vector2 = _custom_photo.get_size()
		var target: float = photo_rect.size.x / photo_rect.size.y
		var region: Rect2 = Rect2(Vector2.ZERO, ts)
		if ts.x / ts.y > target:
			var nw: float = ts.y * target
			region = Rect2((ts.x - nw) * 0.5, 0.0, nw, ts.y)
		else:
			var nh: float = ts.x / target
			region = Rect2(0.0, (ts.y - nh) * 0.5, ts.x, nh)
		var at: AtlasTexture = AtlasTexture.new()
		at.atlas = _custom_photo
		at.region = region
		photo_rect.texture = at
		photo_mat.set_shader_parameter("sepia", 1.0)
		photo_mat.set_shader_parameter("tint_amount", 0.0)
	else:
		photo_rect.texture = photo_vp.get_texture()
		photo_mat.set_shader_parameter("sepia", 0.0)


# ------------------------------------------------------------------ animation

func _play() -> void:
	paper_root.modulate.a = 0.0
	continue_button.modulate.a = 0.0
	continue_button.disabled = true
	var t: Tween = tw()
	t.tween_interval(0.35)
	t.tween_callback(_start_spin)


func _start_spin() -> void:
	Sfx.play(&"ui_open", -4.0, 0.7)
	paper_root.modulate.a = 1.0
	var t: Tween = tw()
	t.tween_method(_spin_step, 0.0, 1.0, 1.15).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.tween_callback(_land)


func _spin_step(k: float) -> void:
	var inv: float = 1.0 - k
	paper_root.scale = Vector2.ONE * lerpf(0.03, 1.0, k)
	paper_root.rotation = -inv * TAU * 3.0
	var off: Vector2 = Vector2.from_angle(-inv * TAU * 1.5 + 0.8) * 380.0 * u * inv
	paper_root.position = _paper_center - paper_root.size * 0.5 + off


func _land() -> void:
	paper_root.rotation = 0.0
	paper_root.position = _paper_center - paper_root.size * 0.5
	Sfx.play(&"ui_back", 0.0, 0.7)
	shake(14.0, 0.4)
	flash(0.35, 0.25)
	var t: Tween = tw()
	t.tween_property(paper_root, "scale", Vector2(1.035, 0.97), 0.06)
	t.tween_property(paper_root, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	t.tween_interval(0.25)
	t.tween_callback(_show_continue)


func _show_continue() -> void:
	continue_button.disabled = false
	continue_button.grab_focus()
	var t: Tween = tw()
	t.tween_property(continue_button, "modulate:a", 1.0, 0.3)
	t.tween_callback(finish)


func _apply_final() -> void:
	paper_root.modulate.a = 1.0
	paper_root.scale = Vector2.ONE
	paper_root.rotation = 0.0
	paper_root.position = _paper_center - paper_root.size * 0.5
	continue_button.modulate.a = 1.0
	continue_button.disabled = false
	continue_button.grab_focus.call_deferred()
	if flash_rect != null:
		flash_rect.color.a = 0.0
