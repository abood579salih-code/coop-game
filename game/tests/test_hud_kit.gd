extends SceneTree
## HUD kit: pure helpers and the acceptance criteria that do not need a renderer. The look itself is checked by screenshots
## (docs/screenshots/hud/). Run: godot --headless --path game -s res://tests/test_hud_kit.gd

var failures: int = 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		failures += 1
		print("  FAIL: ", msg)


func _initialize() -> void:
	# Load the HUD scripts at run time: they mention autoloads (Game, Net, Log), which a `-s` script cannot compile against statically.
	var WatchTimer: GDScript = load("res://ui/hud/watch_timer.gd")
	var CrewStrip: GDScript = load("res://ui/hud/crew_strip.gd")
	var QuickChatWheel: GDScript = load("res://ui/hud/quick_chat_wheel.gd")
	var CaptionBox: GDScript = load("res://ui/hud/caption_box.gd")
	var HudSettings: GDScript = load("res://ui/hud/hud_settings.gd")
	# timer format M:SS
	check(WatchTimer.call(&"format_time", 74.0) == "1:14", "74 s is 1:14, got %s" % WatchTimer.call(&"format_time", 74.0))
	check(WatchTimer.call(&"format_time", 9.2) == "0:10", "ceil to the next second")
	check(WatchTimer.call(&"format_time", -3.0) == "0:00", "never negative")
	# crew names cut to 12 characters
	check(CrewStrip.call(&"short_name", "Marigold-Longname").length() <= int(CrewStrip.get(&"MAX_NAME")), "crew name is cut to 12")
	check(CrewStrip.call(&"short_name", "Pip") == "Pip", "short names stay")
	# quick chat wedges: six, 12 o'clock is wedge 0, clockwise
	check(QuickChatWheel.call(&"wedge_at", Vector2(0, -100), 6) == 0, "up is wedge 0")
	check(QuickChatWheel.call(&"wedge_at", Vector2(100, -10), 6) == 1, "right-up is wedge 1")
	check(QuickChatWheel.call(&"wedge_at", Vector2(0, 100), 6) == 3, "down is wedge 3")
	check(QuickChatWheel.call(&"wedge_at", Vector2(-100, -10), 6) == 5, "left-up is wedge 5")
	check(QuickChatWheel.call(&"wedge_at", Vector2(5, 5), 6) == -1, "dead zone picks nothing")
	# captions: speaker colours
	check(CaptionBox.call(&"speaker_color", "Auntie Static") == Color("f5b800"), "Auntie Static is gold")
	check(CaptionBox.call(&"speaker_color", "The Collector") == Color("e63946"), "Collector is red")
	check(CaptionBox.call(&"speaker_color", "Brenda") == Color("f5b800"), "Brenda is gold")
	# safe area: 64 px sides, 48 px top and bottom at 100%
	var r: Rect2 = HudSettings.call(&"safe_rect", Vector2(1920, 1080))
	check(is_equal_approx(r.position.x, 64.0) and is_equal_approx(r.position.y, 48.0), "safe margin 64/48, got %s" % r)
	# theme: every HUD type variation exists and no per-file font size is needed
	var theme: Theme = load("res://ui_theme/capers_theme.tres") as Theme
	for v: StringName in [&"HudObjective", &"HudChip", &"HudKey", &"HudTimer", &"CaptionText", &"CaptionSpeaker", &"ComicNavy", &"ComicCream", &"PaperTab"]:
		check(theme.get_type_variation_base(v) != &"", "theme variation %s" % v)
	check(theme.get_font_size(&"font_size", &"CaptionText") == 32, "caption text is 32 px")
	check(theme.get_font_size(&"font_size", &"HudTimer") == 72, "timer is 72 px")
	for v: StringName in [&"HudAside", &"HudBark", &"HudCertificate", &"HudCertBody"]:
		check(theme.get_type_variation_base(v) == &"Label", "theme variation %s" % v)
	check(theme.get_font_size(&"font_size", &"HudAside") >= 20 and theme.get_font_size(&"font_size", &"HudBark") >= 20, "aside and bark are 20 px or more")
	# sprint-blocked reasons
	var PromptHud: GDScript = load("res://input/prompt_hud.gd")
	var texts: Dictionary = PromptHud.get(&"SPRINT_BLOCKED_TEXT")
	check(texts.size() == 4 and texts.has(&"carrying") and texts.has(&"tutorial_gate"), "four sprint-blocked reasons")
	# the objective tracker never shows phase text and the old debug labels are gone
	var hud: Node = (load("res://ui/hud.tscn") as PackedScene).instantiate()
	check(hud.get_node_or_null("Phase") == null and hud.get_node_or_null("Players") == null and hud.get_node_or_null("Fps") == null, "debug labels deleted")
	hud.free()
	print("PASS test_hud_kit" if failures == 0 else "FAIL test_hud_kit (%d)" % failures)
	quit(1 if failures > 0 else 0)
