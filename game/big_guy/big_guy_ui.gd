class_name BigGuyUi
extends Node
## The suit's own screen layers, shown only to the local player while inside.
## Layer 10: darkness (black for Legs without Hat, dim for Arms/Head without Hat) plus the Hat's ping arrow for Legs.
## Layer 11: roles, suspicion bar, prompts, quick-chat choices (always readable).

var suit: BigGuy

var _dark_layer: CanvasLayer
var _dark: ColorRect
var _arrows: Control
var _top_layer: CanvasLayer
var _roles: Label
var _bar: ProgressBar
var _hint: Label
var _chat: Label


func _ready() -> void:
	_dark_layer = CanvasLayer.new()
	_dark_layer.layer = 10
	add_child(_dark_layer)
	_dark = ColorRect.new()
	_dark.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dark_layer.add_child(_dark)
	_arrows = Control.new()
	_arrows.set_anchors_preset(Control.PRESET_FULL_RECT)
	_arrows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_arrows.draw.connect(_draw_arrows)
	_dark_layer.add_child(_arrows)

	_top_layer = CanvasLayer.new()
	_top_layer.layer = 11
	add_child(_top_layer)
	_roles = _make_label(Vector2(12, 150))
	_bar = ProgressBar.new()
	_bar.min_value = 0.0
	_bar.max_value = 100.0
	_bar.show_percentage = false
	_bar.size = Vector2(320, 22)
	_bar.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_bar.position = Vector2(-160, 40)
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top_layer.add_child(_bar)
	_hint = _make_label(Vector2(0, 0))
	_hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_hint.position = Vector2(-300, -170)
	_hint.size = Vector2(600, 40)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_chat = _make_label(Vector2(0, 0))
	_chat.set_anchors_preset(Control.PRESET_CENTER)
	_chat.position = Vector2(-320, -60)
	_chat.size = Vector2(640, 160)
	_chat.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_set_visible(false)


func _make_label(pos: Vector2) -> Label:
	var l: Label = Label.new()
	l.position = pos
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", 20)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 6)
	_top_layer.add_child(l)
	return l


func _set_visible(on: bool) -> void:
	_dark_layer.visible = on
	_top_layer.visible = on


func _process(_delta: float) -> void:
	var p: Player = suit.local_player()
	if p == null or not is_instance_valid(p):
		_set_visible(false)
		return
	_set_visible(true)
	var my: Array = suit.roles.get(p.peer_id, [])
	var sees: bool = BigGuyRoles.can_see(my)
	_dark.color = Color(0, 0, 0, 0.0 if sees else (1.0 if my.has(BigGuyRoles.LEGS) else 0.85))
	_roles.text = "In the suit as: %s" % ", ".join(my.map(func(r: StringName) -> String: return String(r).capitalize()))
	_bar.value = suit.suspicion
	_hint.text = suit.hint_text if suit.hint_left > 0.0 else ""
	_chat.text = _chat_text(my)
	_arrows.visible = my.has(BigGuyRoles.LEGS) and not sees
	_arrows.queue_redraw()


func _chat_text(my: Array) -> String:
	if not suit.chat_open:
		return ""
	var s: String = suit.chat_question + "\n"
	for i: int in suit.chat_texts.size():
		var mark: String = ">" if my.has(BigGuyRoles.HEAD) and i == suit.chat_sel else " "
		s += "%s %d. %s\n" % [mark, i + 1, suit.chat_texts[i]]
	if my.has(BigGuyRoles.HEAD):
		s += "(tap quick chat to cycle, pause to say it)"
	return s


func _draw_arrows() -> void:
	var p: Player = suit.local_player()
	if p == null or suit.ping_left <= 0.0:
		return
	var to: Vector3 = suit.ping_pos - suit.global_position
	var rel: float = atan2(-to.x, -to.z) - p.look_yaw ## 0 = straight ahead, positive = to the left
	var dir: Vector2 = Vector2(-sin(rel), -cos(rel))
	var size: Vector2 = _arrows.size
	var pos: Vector2 = size * 0.5 + dir * minf(size.x, size.y) * 0.38
	var side: Vector2 = Vector2(-dir.y, dir.x)
	var pts: PackedVector2Array = [pos + dir * 36.0, pos - dir * 18.0 + side * 24.0, pos - dir * 18.0 - side * 24.0]
	_arrows.draw_colored_polygon(pts, Color(0.96, 0.72, 0.0))
	_arrows.draw_string(ThemeDB.fallback_font, pos + Vector2(-20, 58), "%d m" % roundi(Vector2(to.x, to.z).length()), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(0.96, 0.72, 0.0))
