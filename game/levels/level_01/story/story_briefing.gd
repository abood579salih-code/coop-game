class_name StoryBriefing
extends CanvasLayer
## Mission briefing for level 01, local to each peer: a title card fades in and out. Auntie Static's lines and Benchley's tip
## go to the shared caption box (the director queues them) and the goals live on the objective tracker (Objectives, driven by
## CaperObjectives), so no corner panel. Enter skips the spoken briefing.

signal skipped

const LAYER: int = 25
const CARD_IN: float = 0.6
const CARD_HOLD: float = 3.2
const CARD_OUT: float = 0.8

var data: Dictionary = {}

var _card: Label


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
	var tw: Tween = create_tween()
	tw.tween_property(_card, "modulate:a", 1.0, CARD_IN)
	tw.tween_interval(CARD_HOLD)
	tw.tween_property(_card, "modulate:a", 0.0, CARD_OUT)


func _unhandled_input(event: InputEvent) -> void:
	var k: InputEventKey = event as InputEventKey
	if k != null and k.pressed and not k.echo and (k.keycode == KEY_ENTER or k.keycode == KEY_KP_ENTER):
		_card.modulate.a = 0.0
		skipped.emit()


## The caper starts: the title card is long gone, the briefing node can go (the objectives live on the tracker now).
func hide_panel() -> void:
	if is_inside_tree():
		queue_free()
