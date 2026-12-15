class_name StoryBriefing
extends CanvasLayer
## Mission briefing for level 01, local to each peer. A title card fades in and out, then a "Tonight" panel with the
## main and side objectives and Benchley's tip stays up during RIDE_IN. Auntie Static's lines go to the captions (the
## director queues them). Enter skips the spoken briefing; the panel hides on its own when the caper starts (hide_panel).

signal skipped

const LAYER: int = 25
const CARD_IN: float = 0.6
const CARD_HOLD: float = 3.2
const CARD_OUT: float = 0.8

var data: Dictionary = {}

var _card: Label
var _panel: PanelContainer


func _ready() -> void:
	layer = LAYER
	var root: Control = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_card = Label.new()
	_card.set_anchors_preset(Control.PRESET_FULL_RECT)
	_card.anchor_bottom = 0.45
	_card.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_card.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_card.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_card.add_theme_font_size_override("font_size", 44)
	_card.add_theme_color_override("font_color", Color("f5b800"))
	_card.add_theme_color_override("font_outline_color", Color("0f1a3a"))
	_card.add_theme_constant_override("outline_size", 10)
	var bangers: String = "res://ui_theme/fonts/Bangers-Regular.ttf"
	if ResourceLoader.exists(bangers):
		_card.add_theme_font_override("font", load(bangers))
	var tc: String = str(data.get("title_card", ""))
	var dot: int = tc.find(". ")
	_card.text = tc if dot < 0 else "%s\n%s" % [tc.substr(0, dot), tc.substr(dot + 2)]
	_card.modulate.a = 0.0
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_card)
	_panel = _build_panel()
	root.add_child(_panel)
	_panel.modulate.a = 0.0
	var tw: Tween = create_tween()
	tw.tween_property(_card, "modulate:a", 1.0, CARD_IN)
	tw.tween_interval(CARD_HOLD)
	tw.tween_property(_card, "modulate:a", 0.0, CARD_OUT)
	tw.parallel().tween_property(_panel, "modulate:a", 1.0, CARD_OUT)


func _build_panel() -> PanelContainer:
	var p: PanelContainer = PanelContainer.new()
	p.anchor_left = 0.0
	p.anchor_top = 0.0
	p.offset_left = 24
	p.offset_top = 64
	p.custom_minimum_size = Vector2(420, 0)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.1, 0.23, 0.82)
	sb.border_color = Color("f5b800")
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(14)
	p.add_theme_stylebox_override("panel", sb)
	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	p.add_child(v)
	var obj: Dictionary = data.get("objectives", {})
	v.add_child(_label("TONIGHT", 22, Color("f5b800")))
	v.add_child(_label(str(obj.get("main", "")), 18, Color("f4f6fa")))
	for s: Variant in obj.get("side", []):
		v.add_child(_label("+  " + str(s), 16, Color("c9d3e3")))
	var tip: Dictionary = data.get("informant_tip", {})
	if not tip.is_empty():
		v.add_child(_label("TIP (from a man on a bench)", 15, Color("52b788")))
		v.add_child(_label("\"%s\"" % str(tip.get("text", "")), 15, Color("c9d3e3")))
	v.add_child(_label("Enter: skip the briefing", 13, Color("8d99ae")))
	return p


func _label(t: String, size: int, c: Color) -> Label:
	var l: Label = Label.new()
	l.text = t
	l.custom_minimum_size.x = 400
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", c)
	return l


func _unhandled_input(event: InputEvent) -> void:
	var k: InputEventKey = event as InputEventKey
	if k != null and k.pressed and not k.echo and (k.keycode == KEY_ENTER or k.keycode == KEY_KP_ENTER):
		_card.modulate.a = 0.0
		skipped.emit()


## Fades the objectives panel out (the director calls this when the caper starts).
func hide_panel() -> void:
	if _panel == null or not is_inside_tree():
		return
	var tw: Tween = create_tween()
	tw.tween_property(_panel, "modulate:a", 0.0, 1.0)
	tw.tween_callback(queue_free)
