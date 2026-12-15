class_name StoryDebrief
extends CanvasLayer
## End-of-run front page (comedy beat 11) plus run stats. Shown on every peer when the director gets the host's
## debrief RPC. Auntie Static's debrief lines go to the captions. Enter or Esc closes it.

const LAYER: int = 28

var data: Dictionary = {}
var won: bool = false
var headlines: Array = []
var stats: Array = [] ## [[label, value], ...]

var _root: Control


func _ready() -> void:
	layer = LAYER
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	var dim: ColorRect = ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0, 0, 0, 0.45)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(dim)
	var paper: PanelContainer = PanelContainer.new()
	paper.anchor_left = 0.5
	paper.anchor_right = 0.5
	paper.anchor_top = 0.04
	paper.offset_left = -360
	paper.offset_right = 360
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color("efe8d6")
	sb.set_corner_radius_all(3)
	sb.set_content_margin_all(26)
	sb.shadow_size = 12
	sb.shadow_color = Color(0, 0, 0, 0.5)
	paper.add_theme_stylebox_override("panel", sb)
	paper.rotation_degrees = -1.2
	_root.add_child(paper)
	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	paper.add_child(v)
	var ink: Color = Color("1c1b19")
	var mast: Label = _label(str(data.get("newspaper", {}).get("masthead", "THE PORT SUNDAY PRESS")), 30, ink)
	mast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(mast)
	v.add_child(HSeparator.new())
	var main_h: String = str(headlines[0]) if headlines.size() > 0 else ""
	var big: Label = _label(main_h, 40, ink)
	var bangers: String = "res://ui_theme/fonts/Bangers-Regular.ttf"
	if ResourceLoader.exists(bangers):
		big.add_theme_font_override("font", load(bangers))
		mast.add_theme_font_override("font", load(bangers))
	v.add_child(big)
	for i: int in range(1, headlines.size()):
		v.add_child(_label("-  " + str(headlines[i]), 18, Color("3a362f")))
	v.add_child(HSeparator.new())
	v.add_child(_label("RUN 1: OPENING NIGHT  -  " + ("ESCAPED" if won else "NOT TONIGHT"), 18,
		Color("2d6a4f") if won else Color("9b2226")))
	for s: Variant in stats:
		var row: Array = s as Array
		v.add_child(_label("%s:  %s" % [str(row[0]), str(row[1])], 16, Color("3a362f")))
	v.add_child(_label("Enter: close", 13, Color("6c665c")))
	paper.scale = Vector2(0.6, 0.6)
	paper.pivot_offset = Vector2(360, 200)
	var tw: Tween = create_tween()
	tw.tween_property(paper, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _label(t: String, size: int, c: Color) -> Label:
	var l: Label = Label.new()
	l.text = t
	l.custom_minimum_size.x = 660
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", c)
	return l


func _unhandled_input(event: InputEvent) -> void:
	var k: InputEventKey = event as InputEventKey
	if k != null and k.pressed and not k.echo and (k.keycode == KEY_ENTER or k.keycode == KEY_KP_ENTER or k.keycode == KEY_ESCAPE):
		queue_free()
