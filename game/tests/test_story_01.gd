extends SceneTree
## Level 01 story layer, headless unit checks (no autoloads needed): data rules (90 characters, no repeats, known
## speakers, all 11 beats), lines copied from docs/story/data stay identical, caption timing and queue priorities,
## headline picking, plaque anchors resolve. Multiplayer behaviour is covered by the st_* scenarios in run_tests.sh.

var _failures: int = 0


func _initialize() -> void:
	var d: Dictionary = StoryData.load_data()
	_check(not d.is_empty(), "story_01.json loads")
	for p: String in StoryData.validate(d):
		_check(false, p)
	_check_docs_copy(d)
	_check_timing()
	_check_queue(d)
	_check_headlines(d)
	_check_anchors(d)
	if _failures == 0:
		print("PASS test_story_01")
	else:
		print("FAIL test_story_01: %d problem(s)" % _failures)
	quit(1 if _failures > 0 else 0)


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failures += 1
		print("  FAIL: ", what)


func _docs(file: String) -> Dictionary:
	var path: String = ProjectSettings.globalize_path("res://").path_join("../docs/story/data/" + file)
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	_check(parsed is Dictionary, "docs/story/data/%s readable" % file)
	return parsed if parsed is Dictionary else {}


## Briefing, tip, objectives, debriefs and The Collector's lines are copies of the story docs. Keep them identical.
func _check_docs_copy(d: Dictionary) -> void:
	var camp: Dictionary = _docs("campaign.json")
	var run1: Dictionary = {}
	for r: Dictionary in camp.get("runs", []):
		if int(r.get("run", 0)) == 1:
			run1 = r
	_check(not run1.is_empty(), "campaign.json has run 1")
	for k: String in ["title_card", "briefing", "informant_tip", "objectives", "debrief_win", "debrief_fail"]:
		_check(JSON.stringify(d.get(k)) == JSON.stringify(run1.get(k)), "%s matches docs/story/data/campaign.json run 1" % k)
	var vil: Dictionary = _docs("villains.json")
	var col: Dictionary = {}
	for v: Dictionary in vil.get("villains", []):
		if str(v.get("id", "")) == "collector":
			col = v.get("lines", {})
	for k: String in ["caught", "monologue", "tv_gala"]:
		_check(JSON.stringify(d.get("collector", {}).get(k)) == JSON.stringify(col.get(k)), "collector.%s matches villains.json" % k)


func _check_timing() -> void:
	_check(is_equal_approx(StoryData.caption_seconds("Hi."), StoryData.CAPTION_MIN), "short lines get the minimum time")
	_check(is_equal_approx(StoryData.caption_seconds("x".repeat(200)), StoryData.CAPTION_MAX), "long lines are capped")
	var t40: float = StoryData.caption_seconds("x".repeat(40))
	var t80: float = StoryData.caption_seconds("x".repeat(80))
	_check(t80 > t40 and t40 >= 3.0 and t80 <= 6.5, "reading time grows with length (40: %.2f s, 80: %.2f s)" % [t40, t80])


func _check_queue(d: Dictionary) -> void:
	var c: StoryCaptions = StoryCaptions.new()
	c.data = d
	root.add_child(c)
	var shown: Array[String] = []
	c.line_shown.connect(func(_sp: String, t: String) -> void: shown.append(t))
	c.say("static", "one", 1)
	c.say("static", "two", 1)
	c.step(0.01)
	_check(c.current_text() == "one", "first line shows at once")
	c.say("collector", "urgent", 2)
	_check(c.queued() == 2 and c._queue[0]["text"] == "urgent", "priority 2 jumps the queue")
	for i: int in 400:
		c.step(0.05)
	_check(shown == ["one", "urgent", "two"], "order one, urgent, two (got %s)" % [shown])
	_check(c.is_idle(), "queue drains")
	for i: int in 12:
		c.say("narrator", "ambient %d" % i, 0)
	_check(c.queued() <= StoryCaptions.MAX_QUEUE, "queue is capped at %d" % StoryCaptions.MAX_QUEUE)
	c.clear()
	_check(c.is_idle(), "clear empties it")
	shown.clear()
	c.say("static", "briefing line", 1)
	c.step(0.3)
	c.say("collector", "monologue", 3)
	c.say("collector", "old news", 2)
	for i: int in 4:
		c.step(0.25)
	_check(shown == ["briefing line", "monologue"], "the Monologue cuts the briefing line (got %s)" % [shown])
	c._clock += StoryData.CAPTION_MAX + 13.0 # "old news" now waited longer than STALE_SECONDS
	c.say("narrator", "fresh", 1)
	for i: int in 200:
		c.step(0.1)
	_check(not shown.has("old news"), "a beat line that waited past STALE_SECONDS is skipped (got %s)" % [shown])
	_check(shown.has("fresh"), "later lines still show")
	shown.clear()
	c.clear()
	c.step(1.0)
	for i: int in 9:
		c.say("static", "briefing %d" % i, 1)
	for i: int in 800:
		c.step(0.1)
	_check(shown.size() == 9, "all 9 briefing lines play, none go stale (got %d)" % shown.size())
	c.free()


func _check_headlines(d: Dictionary) -> void:
	var plain: Array[String] = StoryData.pick_headlines(d, {"won": true}, 1)
	_check(plain.size() >= 1 and plain[0] == "MUSEUM'S OPENING NIGHT ENDS WITH SNOW GLOBE THEFT", "plain win -> the canonical headline")
	var ramp: Array[String] = StoryData.pick_headlines(d, {"won": true, "statue_fell": true, "truck": true}, 7)
	_check(ramp[0] == "STATUE OF LOCAL VILLAIN USED AS RAMP", "statue ramp leads a win that used it (got %s)" % [ramp])
	_check(ramp.has("ICE CREAM TRUCK FOUND AT CRIME SCENE"), "truck makes the front page")
	var lost: Array[String] = StoryData.pick_headlines(d, {"lost": true, "caught": true}, 3)
	_check(not lost.is_empty() and not lost.has("MUSEUM'S OPENING NIGHT ENDS WITH SNOW GLOBE THEFT"), "a loss never prints a win headline")
	_check(StoryData.pick_headlines(d, {"won": true, "plush": true}, 5) == StoryData.pick_headlines(d, {"won": true, "plush": true}, 5), "same seed, same page")
	for h: Dictionary in d.get("newspaper", {}).get("headlines", []):
		_check(not (h.get("when", []) as Array).is_empty(), "headline %s has tags" % h.get("id", "?"))


func _check_anchors(d: Dictionary) -> void:
	var level: Dictionary = StoryData.load_data("res://levels/level_01/level_01.json")
	var powers: Array[String] = []
	for c: Dictionary in level.get("canisters", []):
		powers.append(str(c["power"]))
	for p: Dictionary in d.get("plaques", []):
		var a: String = str(p.get("anchor", ""))
		var ok: bool = a in ["statue", "prize"] or (a.begins_with("canister:") and a.substr(9) in powers)
		_check(ok, "plaque %s anchor %s exists in level_01.json" % [p.get("id", "?"), a])
	var cell: Array = d.get("mime", {}).get("cell", [])
	var street: Dictionary = {}
	for r: Dictionary in level.get("rooms", []):
		if r["id"] == "street":
			street = r
	_check(cell.size() == 2 and Rect2i(street["rect"][0], street["rect"][1], street["rect"][2] - street["rect"][0] + 1,
		street["rect"][3] - street["rect"][1] + 1).has_point(Vector2i(cell[0], cell[1])), "the Mime stands on Gala Street")
	_check(StoryData.cell_to_world([32, 13], 0.0) == Vector3(65, 0, 27), "cell -> world matches the level (x = col*2+1)")
