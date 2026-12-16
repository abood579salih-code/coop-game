class_name TraitToast
extends CanvasLayer
## Small HUD toast: "NEW CLUE: <text>" when the journal gets a new clue, plus confirm / wrong-guess lines.
## `toast.bind(journal)`. Messages queue so a burst does not stack on top of each other.

const BANGERS: Font = preload("res://ui_theme/fonts/Bangers-Regular.ttf")
const THEME: Theme = preload("res://ui_theme/capers_theme.tres")
const HOLD_S: float = 2.6

var name_of: Callable = Callable() ## optional (peer_id) -> String
var journal: JournalState

var _panel: PanelContainer
var _head: Label
var _body: Label
var _queue: Array[Array] = [] ## [head, body, color]
var _busy: bool = false
var _tween: Tween


func _init() -> void:
	layer = 21
	var root: Control = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = THEME
	add_child(root)
	_panel = PanelContainer.new()
	_panel.anchor_left = 0.5
	_panel.anchor_right = 0.5
	_panel.offset_left = -300
	_panel.offset_right = 300
	_panel.offset_top = 22
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.visible = false
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color("fbf3dc")
	sb.border_color = Color("0f1a3a")
	sb.set_border_width_all(4)
	sb.set_corner_radius_all(12)
	sb.shadow_color = Color(0, 0, 0, 0.5)
	sb.shadow_size = 6
	sb.shadow_offset = Vector2(4, 5)
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 6
	sb.content_margin_bottom = 8
	_panel.add_theme_stylebox_override("panel", sb)
	root.add_child(_panel)
	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	_panel.add_child(v)
	_head = Label.new()
	_head.add_theme_font_override("font", BANGERS)
	_head.add_theme_font_size_override("font_size", 34)
	_head.add_theme_constant_override("outline_size", 5)
	_head.add_theme_color_override("font_outline_color", Color("0f1a3a"))
	v.add_child(_head)
	_body = Label.new()
	_body.add_theme_font_size_override("font_size", 19)
	_body.add_theme_color_override("font_color", Color("1a2347"))
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.custom_minimum_size.x = 560
	v.add_child(_body)


func bind(j: JournalState) -> void:
	journal = j
	j.clue_reported.connect(_on_clue)
	j.trait_confirmed.connect(_on_confirmed)
	j.guess_wrong.connect(_on_wrong)


func push(head: String, body: String, color: Color = Color("e63946")) -> void:
	_queue.append([head, body, color])
	if not _busy:
		_next()


func _on_clue(trait_id: StringName, clue_id: StringName, peer_id: int, is_new: bool) -> void:
	if not is_new:
		return
	var c: Dictionary = TraitClues.get_clue(trait_id, clue_id)
	push("NEW CLUE!", "%s  (%s spotted it. Press J.)" % [c.get("text", "?"), _peer_name(peer_id)])


func _on_confirmed(trait_id: StringName) -> void:
	push("CONFIRMED!", "He is definitely %s. Write it down." % String(TraitClues.get_trait(trait_id).get("name", "?")), Color("2f9e5b"))


func _on_wrong(trait_id: StringName) -> void:
	push("NOPE!", "Not %s. The villain is laughing at you." % String(TraitClues.get_trait(trait_id).get("name", "?")), Color("f5b800"))


func _next() -> void:
	if _queue.is_empty():
		_busy = false
		_panel.visible = false
		return
	_busy = true
	var m: Array = _queue.pop_front()
	_head.text = String(m[0])
	_head.add_theme_color_override("font_color", m[2])
	_body.text = String(m[1])
	_panel.visible = true
	_panel.modulate.a = 0.0
	_panel.offset_top = -40
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(_panel, "modulate:a", 1.0, 0.15)
	_tween.parallel().tween_property(_panel, "offset_top", 22.0, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.tween_interval(HOLD_S)
	_tween.tween_property(_panel, "modulate:a", 0.0, 0.25)
	_tween.tween_callback(_next)


func _peer_name(peer_id: int) -> String:
	if name_of.is_valid():
		return String(name_of.call(peer_id))
	var net: Node = get_tree().root.get_node_or_null("Net") if is_inside_tree() else null
	if net != null and net.has_method("get_player_name"):
		return String(net.call("get_player_name", peer_id))
	return "P%d" % peer_id
