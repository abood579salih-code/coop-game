class_name TutorialHud
extends CanvasLayer
## Orientation Day overlay: Brenda's subtitle with a key-hint chip at the bottom, the step counter top left, a short
## feed of one-off lines (intercom, pie, Coach Carl), and the misspelled certificate at the end. No pop-ups, no pause.
## Fonts and colours come from the project theme (ui_theme/capers_theme.tres).

const ASIDE_TIME: float = 5.0
const MAX_ASIDES: int = 4

var _step_label: Label
var _speaker: Label
var _line: Label
var _hint: Label
var _feed: VBoxContainer
var _progress: Label
var _cert: PanelContainer


func _ready() -> void:
	layer = 5
	var root_c: Control = Control.new()
	root_c.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root_c)

	var top: VBoxContainer = VBoxContainer.new()
	top.position = Vector2(24, 64)
	root_c.add_child(top)
	_progress = _mk_label(16, Color("ffd60a"))
	top.add_child(_progress)
	_step_label = _mk_label(22, Color.WHITE)
	top.add_child(_step_label)

	var panel: PanelContainer = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _box(Color(0.06, 0.08, 0.16, 0.82)))
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 1.0
	panel.anchor_bottom = 1.0
	panel.offset_left = -430
	panel.offset_right = 430
	panel.offset_top = -250
	panel.offset_bottom = -90
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_c.add_child(panel)
	var col: VBoxContainer = VBoxContainer.new()
	panel.add_child(col)
	_speaker = _mk_label(15, Color("ffd60a"))
	_speaker.text = "BRENDA, HENCHMAN RESOURCES (ORIENTATION TAPE)"
	col.add_child(_speaker)
	_line = _mk_label(22, Color.WHITE)
	_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_line.custom_minimum_size = Vector2(820, 0)
	col.add_child(_line)
	_hint = _mk_label(18, Color("0b1026"))
	_hint.add_theme_stylebox_override("normal", _box(Color("ffd60a")))
	_hint.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	col.add_child(_hint)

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


func show_step(n: int, total: int, teaches: String, line: String, hint: String) -> void:
	_step_label.text = "%d/%d  %s" % [n, total, teaches]
	_line.text = line
	_hint.text = hint
	_hint.visible = hint != ""
	_line.get_parent().get_parent().visible = line != "" or hint != ""


func set_progress(done_count: int, total: int) -> void:
	_progress.text = "HENCHMAN ORIENTATION  %d of %d done" % [done_count, total]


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
	return {"step": _step_label.text, "line": _line.text, "hint": _hint.text, "feed": _feed.get_child_count()}
