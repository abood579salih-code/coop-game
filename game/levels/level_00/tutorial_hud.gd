class_name TutorialHud
extends CanvasLayer
## Orientation Day overlay: Brenda's subtitle at the bottom (colour only), a short feed of one-off lines, and the
## misspelled certificate at the end. The goal line, waypoint and hint chip come from Objectives (the chip is drawn by
## objective_tracker.gd, not here).
## Fonts and colours come from the project theme (ui_theme/capers_theme.tres).

const ASIDE_TIME: float = 5.0
const MAX_ASIDES: int = 4
const SAY_TIME: float = 6.0

var _captions: CaptionBox
var _line_text: String = ""
var _feed: VBoxContainer
var _cert: Control
var _say_gen: int = 0


func _ready() -> void:
	layer = 5
	var root_c: Control = Control.new()
	root_c.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root_c)

	_captions = CaptionBox.new() # the shared comic caption box (ui/hud/caption_box.gd)
	_captions.name = "CaptionBox"
	add_child(_captions)

	_feed = VBoxContainer.new()
	_feed.anchor_top = 1.0
	_feed.anchor_bottom = 1.0
	_feed.offset_left = 64 # safe margin; ends at y = 860, above the crew strip rows
	_feed.offset_top = -440
	_feed.offset_right = 560
	_feed.offset_bottom = -220
	_feed.add_theme_constant_override(&"separation", 10)
	_feed.alignment = BoxContainer.ALIGNMENT_END
	root_c.add_child(_feed)


## Brenda's line for the new step, in the shared caption box: two lines at most, gone after SAY_TIME (instructions live
## in the goal line and the hint chip, never here).
func say(speaker: String, text: String) -> void:
	_say_gen += 1
	var gen: int = _say_gen
	_line_text = text
	_captions.show_line(speaker, text)
	await get_tree().create_timer(SAY_TIME).timeout
	if gen == _say_gen and is_instance_valid(_captions):
		_captions.hide_line()


## A one-off line in the feed (fades after ASIDE_TIME).
func aside(speaker: String, text: String) -> void:
	var plate: Control = Comic.plate(&"PlateInk", Comic.CREAM)
	plate.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var l: Label = Comic.label(Comic.plate_content(plate), "%s: %s" % [speaker, text], &"TLabel")
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(440, 0)
	_feed.add_child(plate)
	while _feed.get_child_count() > MAX_ASIDES:
		_feed.get_child(0).free()
	Comic.pop_in(plate)
	var tw: Tween = plate.create_tween()
	tw.tween_interval(ASIDE_TIME)
	tw.tween_callback(Comic.fade_out.bind(plate))
	tw.tween_interval(0.4)
	tw.tween_callback(plate.queue_free)


func show_certificate(names: Array[String]) -> void:
	if _cert != null:
		return
	_cert = Comic.plate(&"PlateCream", Comic.GOLD)
	_cert.anchor_left = 0.5
	_cert.anchor_right = 0.5
	_cert.anchor_top = 0.2
	_cert.anchor_bottom = 0.2
	_cert.grow_horizontal = Control.GROW_DIRECTION_BOTH
	add_child(_cert)
	var col: VBoxContainer = VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Comic.plate_content(_cert).add_child(col)
	var t: Label = Comic.label(col, "CERTIFICATE OF HENCHMAN ORIENTATION", &"THead")
	t.add_theme_color_override(&"font_color", Comic.INK)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.custom_minimum_size = Vector2(560, 0)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var body: Label = Comic.label(col, "Awarded to\n%s\n\nMUG STOLEN FROM TRAINING ANNEX.\nBOSS 'FINE, ACTUALLY'." % "\n".join(names), &"TLabel")
	body.add_theme_color_override(&"font_color", Comic.INK)
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	Comic.slam(_cert)


## For tests: the text currently shown.
func current_text() -> Dictionary:
	return {"line": _line_text, "feed": _feed.get_child_count()}
