class_name TutorialHud
extends CanvasLayer
## Orientation Day overlay: Brenda's subtitle at the bottom (colour only), a short feed of one-off lines, and the
## misspelled certificate at the end. The goal line, waypoint and hint chip come from Objectives (stream A draws them).
## Fonts and colours come from the project theme (ui_theme/capers_theme.tres).

const ASIDE_TIME: float = 5.0
const MAX_ASIDES: int = 4
const SAY_TIME: float = 6.0

var _captions: CaptionBox
var _line_text: String = ""
var _feed: VBoxContainer
var _cert: PanelContainer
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
	_feed.offset_left = 24
	_feed.offset_top = -440
	_feed.offset_right = 520
	_feed.offset_bottom = -270
	_feed.alignment = BoxContainer.ALIGNMENT_END
	root_c.add_child(_feed)


func _mk_label(font_size: int, color: Color) -> Label:
	var l: Label = Label.new()
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("outline_size", 4)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _box(c: Color) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = c
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return sb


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
	var l: Label = _mk_label(18, Color.WHITE)
	l.text = "%s: %s" % [speaker, text]
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(480, 0)
	_feed.add_child(l)
	while _feed.get_child_count() > MAX_ASIDES:
		_feed.get_child(0).free()
	var tw: Tween = l.create_tween()
	tw.tween_interval(ASIDE_TIME)
	tw.tween_property(l, "modulate:a", 0.0, 0.6)
	tw.tween_callback(l.queue_free)


func show_certificate(names: Array[String]) -> void:
	if _cert != null:
		return
	_cert = PanelContainer.new()
	_cert.add_theme_stylebox_override("panel", _box(Color("fff4d6")))
	_cert.anchor_left = 0.5
	_cert.anchor_right = 0.5
	_cert.anchor_top = 0.2
	_cert.offset_left = -300
	_cert.offset_right = 300
	add_child(_cert)
	var col: VBoxContainer = VBoxContainer.new()
	_cert.add_child(col)
	var t: Label = _mk_label(26, Color("0b1026"))
	t.text = "CERTIFICATE OF HENCHMAN ORIENTATION"
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(t)
	var body: Label = _mk_label(20, Color("2b2d42"))
	body.text = "Awarded to\n%s\n\nMUG STOLEN FROM TRAINING ANNEX.\nBOSS 'FINE, ACTUALLY'." % "\n".join(names)
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(body)


## For tests: the text currently shown.
func current_text() -> Dictionary:
	return {"line": _line_text, "feed": _feed.get_child_count()}
