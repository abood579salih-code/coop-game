class_name StoryCaptions
extends CanvasLayer
## Subtitles and captions for the story layer, local to each peer. Two lanes:
## - dialog: one line at a time from a queue (speaker name in their colour + text), timed by StoryData.caption_seconds.
##   higher priority jumps ahead of queued lines and cuts a less important line that is showing (see say()).
## - barks: short guard lines, stacked above the dialog lane, max 2, 2.5 s each.
## No autoloads, so it works in `godot -s` tests. The director (Level01Story) feeds it.

signal line_shown(speaker: String, text: String)

const LAYER: int = 30
const MAX_QUEUE: int = 10
const STALE_SECONDS: float = 12.0
const BARK_SECONDS: float = 2.5
const MAX_BARKS: int = 2

var enabled: bool = true
var data: Dictionary = {}

var _queue: Array[Dictionary] = [] ## {speaker, text, priority}
var _current: Dictionary = {}
var _left: float = 0.0
var _gap: float = 0.0
var _clock: float = 0.0
var _box: PanelContainer
var _name: Label
var _text: Label
var _barks: VBoxContainer


func _ready() -> void:
	layer = LAYER
	var root: Control = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_barks = VBoxContainer.new()
	_barks.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_barks.anchor_left = 0.2
	_barks.anchor_right = 0.8
	_barks.offset_top = -275
	_barks.offset_bottom = -195
	_barks.alignment = BoxContainer.ALIGNMENT_END
	_barks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_barks)
	_box = PanelContainer.new()
	_box.anchor_left = 0.18
	_box.anchor_right = 0.82
	_box.anchor_top = 1.0
	_box.anchor_bottom = 1.0
	_box.offset_top = -185
	_box.offset_bottom = -100
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.05, 0.12, 0.78)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 8
	sb.content_margin_bottom = 10
	_box.add_theme_stylebox_override("panel", sb)
	var v: VBoxContainer = VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_child(v)
	_name = Label.new()
	_name.add_theme_font_size_override("font_size", 18)
	v.add_child(_name)
	_text = Label.new()
	_text.add_theme_font_size_override("font_size", 24)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.add_theme_color_override("font_outline_color", Color.BLACK)
	_text.add_theme_constant_override("outline_size", 4)
	v.add_child(_text)
	root.add_child(_box)
	_box.visible = false


## Queue a line. speaker = key of story_01.json "speakers" (or any name). priority: 0 ambient, 1 normal (briefing),
## 2 beats and intercom, 3 the Monologue. A line goes ahead of queued lines with a lower priority and cuts a lower-priority
## line that is showing. Priority 0 and 2 lines (reactions to a moment) that waited longer than STALE_SECONDS are
## skipped because the moment passed; priority 1 (briefing, TV) and 3 (Monologue) always play.
func say(speaker: String, text: String, priority: int = 1) -> void:
	if text.strip_edges() == "":
		return
	var item: Dictionary = {"speaker": speaker, "text": text, "priority": priority, "at": _clock}
	var at: int = 0
	while at < _queue.size() and int(_queue[at]["priority"]) >= priority:
		at += 1
	_queue.insert(at, item)
	if not _current.is_empty() and int(_current["priority"]) < priority and priority >= 2:
		_left = minf(_left, 0.4) # wrap up the less important line quickly
	while _queue.size() > MAX_QUEUE:
		_queue.remove_at(_queue.size() - 1) # the lowest priority, newest line goes first


func say_lines(lines: Array, priority: int = 1) -> void:
	for l: Variant in lines:
		if l is Dictionary:
			say(str((l as Dictionary).get("speaker", "narrator")), str((l as Dictionary).get("text", "")), priority)


## Guard bark lane (does not queue; oldest drops).
func bark(speaker_name: String, text: String) -> void:
	if not enabled or _barks == null:
		return
	var l: Label = Label.new()
	l.text = "%s: %s" % [speaker_name, text] if speaker_name != "" else text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 18)
	l.add_theme_color_override("font_color", Color("b8c4d6"))
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 4)
	_barks.add_child(l)
	while _barks.get_child_count() > MAX_BARKS:
		var old: Node = _barks.get_child(0)
		_barks.remove_child(old)
		old.queue_free()
	get_tree().create_timer(BARK_SECONDS).timeout.connect(l.queue_free) # a bound method drops itself if l is freed first


## Clears everything on screen and queued (e.g. when the debrief takes over).
func clear() -> void:
	_queue.clear()
	_current = {}
	_left = 0.0
	if _box != null:
		_box.visible = false


func is_idle() -> bool:
	return _current.is_empty() and _queue.is_empty()


func queued() -> int:
	return _queue.size()


func current_text() -> String:
	return str(_current.get("text", ""))


func _process(delta: float) -> void:
	step(delta)


## Advances the lanes by `delta` seconds (also called directly by tests).
func step(delta: float) -> void:
	_clock += delta
	if not _current.is_empty():
		_left -= delta
		if _left > 0.0:
			return
		_current = {}
		_gap = StoryData.CAPTION_GAP
		if _box != null:
			_box.visible = false
	if _queue.is_empty():
		return
	_gap -= delta
	if _gap > 0.0:
		return
	while not _queue.is_empty():
		var item: Dictionary = _queue.pop_front()
		if int(item["priority"]) in [0, 2] and _clock - float(item["at"]) > STALE_SECONDS:
			continue # the moment passed
		_current = item
		break
	if _current.is_empty():
		return
	_left = StoryData.caption_seconds(str(_current["text"]))
	var sp: String = str(_current["speaker"])
	var nm: String = StoryData.speaker_name(data, sp) if data.get("speakers", {}).has(sp) else sp
	if data.get("speakers", {}).get(sp, {}).get("intercom", false):
		nm += "  (intercom)"
	if _box != null and enabled:
		_name.text = nm
		_name.visible = nm != ""
		_name.add_theme_color_override("font_color", StoryData.speaker_color(data, sp))
		_text.text = str(_current["text"])
		_text.add_theme_color_override("font_color", Color("c9d3e3") if sp == "narrator" else Color("f4f6fa"))
		_box.visible = true
	line_shown.emit(sp, str(_current["text"]))
