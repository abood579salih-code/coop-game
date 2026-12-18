class_name EventBanner
extends CanvasLayer
## ONE event line at a time, top-centre under the alarm meter. Queued; each line shows for max(2.5 s, 0.06 s per char)
## with a 0.3 s fade in and out. A "held" line stays until clear(). Docs: docs/design/STEALTH_HEIST_V2.md, COMBAT_AND_POWERS_V2.md (text rules).
## Not an autoload: EventBanner.post() finds or creates the node "EventBanner" under the root. Local only; use StealthEvents.announce for host-to-all.

const MIN_HOLD: float = 2.5
const PER_CHAR: float = 0.06
const FADE: float = 0.3
const FONT_SIZE: int = 22
const TOP_OFFSET: float = 96.0

var _queue: Array[Dictionary] = [] ## {"text": String, "hold": bool}
var _current: Dictionary = {}
var _age: float = 0.0
var _panel: PanelContainer
var _label: Label


static func hold_time(text: String) -> float:
	return maxf(MIN_HOLD, PER_CHAR * float(text.length()))


## Opacity of a line `age` seconds after it appeared: fade in, full, fade out over the last FADE seconds. Held lines never fade out.
static func alpha_at(age: float, hold_s: float, held: bool = false) -> float:
	var a_in: float = clampf(age / FADE, 0.0, 1.0)
	if held:
		return a_in
	var a_out: float = clampf((hold_s + FADE * 2.0 - age) / FADE, 0.0, 1.0)
	return minf(a_in, a_out)


## The banner of this tree, created on first use.
static func instance() -> EventBanner:
	var loop: SceneTree = Engine.get_main_loop() as SceneTree
	if loop == null:
		return null
	var existing: Node = loop.root.get_node_or_null("EventBanner")
	if existing is EventBanner:
		return existing as EventBanner
	var b: EventBanner = EventBanner.new()
	b.name = "EventBanner"
	loop.root.add_child.call_deferred(b)
	return b


## Local post. `hold` keeps the line up until clear().
static func post(text: String, hold: bool = false) -> void:
	var b: EventBanner = instance()
	if b != null:
		b.enqueue(text, hold)


func enqueue(text: String, hold: bool = false) -> void:
	if text.strip_edges() == "":
		return
	_queue.append({"text": text, "hold": hold})


## Drops the held line (if any) so the next queued line can show. Timed lines are left to finish.
func clear() -> void:
	if not _current.is_empty() and bool(_current["hold"]):
		_age = maxf(_age, hold_time(String(_current["text"])) + FADE) # jump to the fade-out
		_current["hold"] = false


func current_text() -> String:
	return String(_current.get("text", ""))


func queued_count() -> int:
	return _queue.size()


## State machine, separate from the UI so tests can drive it. Returns the current opacity.
func tick(delta: float) -> float:
	if _current.is_empty():
		if _queue.is_empty():
			return 0.0
		_current = _queue.pop_front()
		_age = 0.0
	_age += delta
	var text: String = String(_current["text"])
	var held: bool = bool(_current["hold"])
	var hold_s: float = hold_time(text)
	var a: float = alpha_at(_age, hold_s, held)
	if not held and _age >= hold_s + FADE * 2.0:
		_current = {}
		return 0.0
	return a


func _ready() -> void:
	layer = 110 # above the HUD layers (<= 100)
	var root: Control = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_panel = PanelContainer.new()
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.anchor_left = 0.5
	_panel.anchor_right = 0.5
	_panel.offset_top = TOP_OFFSET
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.05, 0.07, 0.82)
	sb.set_corner_radius_all(16)
	sb.content_margin_left = 22.0
	sb.content_margin_right = 22.0
	sb.content_margin_top = 8.0
	sb.content_margin_bottom = 8.0
	_panel.add_theme_stylebox_override("panel", sb)
	_label = Label.new()
	_label.add_theme_font_size_override("font_size", FONT_SIZE)
	_label.add_theme_color_override("font_color", Color(0.95, 0.94, 0.9))
	_panel.add_child(_label)
	_panel.modulate.a = 0.0
	root.add_child(_panel)


func _process(delta: float) -> void:
	var a: float = tick(delta)
	if _panel == null:
		return
	if _label.text != current_text() and not _current.is_empty():
		_label.text = current_text()
	_panel.modulate.a = a
	_panel.visible = a > 0.0
