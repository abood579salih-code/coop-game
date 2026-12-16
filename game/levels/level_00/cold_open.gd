class_name ColdOpen
extends CanvasLayer
## The 15 second cold open on a first launch: three comic panels, one at a time, skippable with any key or click.
## Local to the peer, never blocks movement, never shown in tests. Stream A's comic panel style replaces the plain
## navy box here when it is wired in (ui/hud/comic.gd).

const PANELS: Array[String] = [
	"THE COLLECTOR TOOK EVERY HERO'S POWERS.",
	"HIS HENCHMEN TRAIN AT THE ANNEX. TODAY IS ORIENTATION DAY.",
	"SNEAK IN. STEAL SOME SAMPLES BACK. DON'T TOUCH THE MUG.",
]
const PANEL_TIME: float = 4.5
const FADE: float = 0.4

var _label: Label
var _panel: PanelContainer
var _i: int = -1
var _left: float = 0.0
var _closing: bool = false


static func maybe_show(parent: Node) -> void:
	if not Onboarding.cold_open_wanted():
		return
	Onboarding.mark_cold_open_seen()
	var c: ColdOpen = ColdOpen.new()
	c.name = "ColdOpen"
	parent.add_child(c)


func _ready() -> void:
	layer = 40
	var root: Control = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_panel = PanelContainer.new()
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color("0f1a3a")
	sb.border_color = Color("0a0f24")
	sb.set_border_width_all(4)
	sb.shadow_color = Color("0a0f24")
	sb.shadow_size = 0
	sb.shadow_offset = Vector2(6, 6)
	sb.content_margin_left = 28
	sb.content_margin_right = 28
	sb.content_margin_top = 18
	sb.content_margin_bottom = 18
	_panel.add_theme_stylebox_override("panel", sb)
	_panel.anchor_left = 0.5
	_panel.anchor_right = 0.5
	_panel.anchor_top = 0.14
	_panel.offset_left = -440
	_panel.offset_right = 440
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.modulate.a = 0.0
	root.add_child(_panel)
	_label = Label.new()
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.custom_minimum_size = Vector2(820, 0)
	_label.add_theme_font_size_override("font_size", 34)
	_label.add_theme_color_override("font_color", Color("f5b800"))
	var bangers: String = "res://ui_theme/fonts/Bangers-Regular.ttf"
	if ResourceLoader.exists(bangers):
		_label.add_theme_font_override("font", load(bangers))
	_panel.add_child(_label)
	_next()


func _process(delta: float) -> void:
	_left -= delta
	if _left <= 0.0 and not _closing:
		_next()


func _unhandled_input(event: InputEvent) -> void:
	if _closing:
		return
	if (event is InputEventKey and event.pressed and not event.echo) or (event is InputEventMouseButton and event.pressed):
		_next()


func _next() -> void:
	_i += 1
	if _i >= PANELS.size():
		_closing = true
		var tw: Tween = create_tween()
		tw.tween_property(_panel, "modulate:a", 0.0, FADE)
		tw.tween_callback(queue_free)
		return
	_left = PANEL_TIME
	_label.text = PANELS[_i]
	var tw2: Tween = create_tween()
	_panel.modulate.a = 0.0
	_panel.scale = Vector2(0.9, 0.9)
	_panel.pivot_offset = Vector2(440, 40)
	tw2.set_parallel(true)
	tw2.tween_property(_panel, "modulate:a", 1.0, FADE)
	tw2.tween_property(_panel, "scale", Vector2.ONE, FADE).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
