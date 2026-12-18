class_name StoryCaptions
extends CanvasLayer
## Subtitles and captions for the story layer, local to each peer. Two lanes:
## - dialog: one line at a time from a queue (speaker name in their colour + text), timed by StoryData.caption_seconds.
##   higher priority jumps ahead of queued lines and cuts a less important line that is showing (see say()).
## - barks: short guard lines, stacked above the dialog lane, max 2, 2.5 s each.
## The panel itself is the shared CaptionBox (stream A). The director (Level01Story) feeds it.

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
var _cbox: CaptionBox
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
	_barks.offset_top = -384 # bottom at y = 784, clear of the caption speaker tab (y >= 792)
	_barks.offset_bottom = -296
	_barks.add_theme_constant_override(&"separation", 8)
	_barks.alignment = BoxContainer.ALIGNMENT_END
	_barks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_barks)
	_cbox = CaptionBox.new() # the shared comic caption box (ui/hud/caption_box.gd, UX_DIRECTION 3.10): this file keeps the queue rules
	_cbox.name = "CaptionBox"
	add_child(_cbox)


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
	var plate: Control = Comic.plate(&"PlateInk", Comic.RED) # guard barks: red accent
	plate.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var l: Label = Comic.label(Comic.plate_content(plate), "%s: %s" % [speaker_name, text] if speaker_name != "" else text, &"TLabel")
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.custom_minimum_size.x = minf(l.get_theme_font(&"font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size(&"font_size")).x + 4.0, 900.0)
	_barks.add_child(plate)
	Comic.pop_in(plate)
	while _barks.get_child_count() > MAX_BARKS:
		var old: Node = _barks.get_child(0)
		_barks.remove_child(old)
		old.queue_free()
	get_tree().create_timer(BARK_SECONDS).timeout.connect(_end_bark.bind(plate))


func _end_bark(plate: Variant) -> void:
	if not is_instance_valid(plate) or plate.is_queued_for_deletion():
		return
	Comic.fade_out(plate)
	# bind(), not a lambda: a lambda capturing the plate errors when the plate is freed first (MAX_BARKS overflow drops it mid-fade).
	get_tree().create_timer(0.3).timeout.connect(_free_bark.bind(plate))


func _free_bark(plate: Variant) -> void:
	if is_instance_valid(plate):
		plate.queue_free()


## Clears everything on screen and queued (e.g. when the debrief takes over).
func clear() -> void:
	_queue.clear()
	_current = {}
	_left = 0.0
	if _cbox != null:
		_cbox.hide_line()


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
		if _cbox != null:
			_cbox.hide_line()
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
	if _cbox != null and enabled:
		_cbox.show_line(nm, str(_current["text"]), null, StoryData.speaker_color(data, sp))
	line_shown.emit(sp, str(_current["text"]))
