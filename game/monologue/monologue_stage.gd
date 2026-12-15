class_name MonologueStage
extends CanvasLayer
## The caught hero's screen: the villain's speech in a big comic balloon, a Patience bar, and 3 flattery choices
## (keys 1/2/3 or click). Bind it to a Monologue; it redraws on view_changed.

const THEME_PATH: String = "res://ui_theme/capers_theme.tres"
const CREAM: Color = Color("fff4d6")
const INK: Color = Color("0f1a3a")
const GOLD: Color = Color("f5b800")
const GREEN: Color = Color("58c46b")
const RED: Color = Color("e63946")
const TYPE_SPEED: float = 90.0 ## characters per second

var _m: Monologue
var _root: Control
var _name_label: Label
var _portrait_letter: Label
var _speech_label: Label
var _patience_bar: ProgressBar
var _patience_label: Label
var _time_bar: ProgressBar
var _buttons: Array[Button] = []
var _hint: Label
var _typed: float = 0.0


func _init() -> void:
	layer = 30
	name = "MonologueStage"


func bind(m: Monologue) -> void:
	_m = m
	if is_inside_tree():
		_connect()


func _ready() -> void:
	_build()
	if _m != null:
		_connect()


func _connect() -> void:
	if not _m.view_changed.is_connected(_refresh):
		_m.view_changed.connect(_refresh)
	_refresh()


func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = load(THEME_PATH) as Theme
	add_child(_root)

	var dim: ColorRect = ColorRect.new()
	dim.color = Color(0.04, 0.06, 0.16, 0.62)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(dim)

	# Top bar: villain name + patience.
	var top: HBoxContainer = HBoxContainer.new()
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.offset_left = 48
	top.offset_right = -48
	top.offset_top = 28
	top.offset_bottom = 100
	top.add_theme_constant_override("separation", 24)
	_root.add_child(top)
	_name_label = Label.new()
	_name_label.theme_type_variation = &"HeaderLabel"
	_name_label.clip_text = true
	_name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_name_label)
	var pbox: VBoxContainer = VBoxContainer.new()
	pbox.custom_minimum_size = Vector2(320, 0)
	top.add_child(pbox)
	_patience_label = Label.new()
	_patience_label.theme_type_variation = &"HudLabel"
	_patience_label.text = "HIS PATIENCE"
	pbox.add_child(_patience_label)
	_patience_bar = ProgressBar.new()
	_patience_bar.theme_type_variation = &"AlarmBar"
	_patience_bar.custom_minimum_size = Vector2(320, 26)
	_patience_bar.show_percentage = false
	_patience_bar.max_value = MonologueMeter.MAX_PATIENCE
	pbox.add_child(_patience_bar)

	# Speech: portrait + balloon.
	var mid: HBoxContainer = HBoxContainer.new()
	mid.set_anchors_preset(Control.PRESET_FULL_RECT)
	mid.offset_left = 64
	mid.offset_right = -64
	mid.offset_top = 120
	mid.offset_bottom = -300
	mid.add_theme_constant_override("separation", 28)
	_root.add_child(mid)

	var portrait: PanelContainer = PanelContainer.new()
	portrait.custom_minimum_size = Vector2(150, 150)
	portrait.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var ps: StyleBoxFlat = StyleBoxFlat.new()
	ps.bg_color = INK
	ps.set_border_width_all(6)
	ps.border_color = GOLD
	ps.set_corner_radius_all(75)
	portrait.add_theme_stylebox_override("panel", ps)
	_portrait_letter = Label.new()
	_portrait_letter.theme_type_variation = &"BigNumberLabel"
	_portrait_letter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_portrait_letter.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	portrait.add_child(_portrait_letter)
	mid.add_child(portrait)

	var balloon: PanelContainer = PanelContainer.new()
	balloon.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	balloon.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var bs: StyleBoxFlat = StyleBoxFlat.new()
	bs.bg_color = CREAM
	bs.set_border_width_all(6)
	bs.border_color = INK
	bs.set_corner_radius_all(44)
	bs.shadow_color = Color(0, 0, 0, 0.45)
	bs.shadow_size = 10
	bs.shadow_offset = Vector2(6, 8)
	bs.set_content_margin_all(30)
	balloon.add_theme_stylebox_override("panel", bs)
	_speech_label = Label.new()
	_speech_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_speech_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_speech_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_speech_label.add_theme_font_override("font", load("res://ui_theme/fonts/Bangers-Regular.ttf") as Font)
	_speech_label.add_theme_font_size_override("font_size", 44)
	_speech_label.add_theme_color_override("font_color", INK)
	balloon.add_child(_speech_label)
	mid.add_child(balloon)

	# Choices.
	var bottom: VBoxContainer = VBoxContainer.new()
	bottom.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bottom.offset_left = 64
	bottom.offset_right = -64
	bottom.offset_top = -270
	bottom.offset_bottom = -28
	bottom.add_theme_constant_override("separation", 10)
	_root.add_child(bottom)
	_hint = Label.new()
	_hint.theme_type_variation = &"HudSmallLabel"
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bottom.add_child(_hint)
	_time_bar = ProgressBar.new()
	_time_bar.theme_type_variation = &"CooldownBar"
	_time_bar.show_percentage = false
	_time_bar.max_value = 1.0
	_time_bar.custom_minimum_size = Vector2(0, 14)
	bottom.add_child(_time_bar)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	bottom.add_child(row)
	for i: int in 3:
		var b: Button = Button.new()
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.size_flags_vertical = Control.SIZE_EXPAND_FILL
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 26)
		b.pressed.connect(_pick.bind(i))
		row.add_child(b)
		_buttons.append(b)


func _refresh() -> void:
	if _m == null or _root == null:
		return
	_name_label.text = ("%s IS TALKING..." % _m.banner) if not _m.silent else ("%s PERFORMS..." % _m.banner)
	_portrait_letter.text = _m.banner.get_slice(" ", _m.banner.get_slice_count(" ") - 1).substr(0, 1)
	_patience_bar.value = _m.patience
	var show_speech: String = _m.speech
	var color: Color = INK
	if _m.phase == Monologue.Phase.REACT and _m.reaction != "":
		show_speech = _m.reaction
		match _m.last_kind:
			MonologueMeter.Kind.GREAT: color = Color("1f7a37")
			MonologueMeter.Kind.OKAY: color = INK
			_: color = Color("b3202d")
	elif not _m.active and _m.speech != "":
		color = Color("b3202d")
	if show_speech.begins_with("REFLECTION:"):
		color = Color("4a5a80")
	if _speech_label.text != show_speech:
		_speech_label.text = show_speech
		_typed = 0.0
		_speech_label.visible_characters = 0
	_speech_label.add_theme_color_override("font_color", color)
	var picking: bool = _m.active and _m.phase == Monologue.Phase.PICKING
	for i: int in _buttons.size():
		var b: Button = _buttons[i]
		b.visible = _m.options.size() > i and (_m.active or _m.phase == Monologue.Phase.REACT)
		if i < _m.options.size():
			b.text = "%d   %s" % [i + 1, _m.options[i]]
		b.disabled = not picking
		b.modulate = Color.WHITE
		if _m.phase == Monologue.Phase.REACT and _m.last_slot == i:
			b.modulate = GREEN if _m.last_kind == MonologueMeter.Kind.GREAT else (Color("ffe08a") if _m.last_kind == MonologueMeter.Kind.OKAY else RED)
			b.disabled = false
		elif _m.phase == Monologue.Phase.REACT:
			b.modulate = Color(1, 1, 1, 0.45)
	_hint.text = "Flatter him! Press 1, 2 or 3" if picking else ("His patience is gone..." if not _m.active else "")
	_time_bar.visible = picking


func _process(delta: float) -> void:
	if _m == null or _speech_label == null:
		return
	if _speech_label.visible_characters >= 0 and _speech_label.visible_characters < _speech_label.text.length():
		_typed += delta * TYPE_SPEED
		_speech_label.visible_characters = int(_typed)
	else:
		_speech_label.visible_characters = -1
	_time_bar.value = _m.pick_fraction()
	_patience_bar.value = lerpf(_patience_bar.value, _m.patience, minf(delta * 8.0, 1.0))
	var low: bool = _m.patience < 25.0 and _m.active
	_patience_label.text = "HIS PATIENCE" if not low else "HIS PATIENCE... RUNNING OUT!"
	_patience_label.modulate = Color(1, 0.6, 0.6) if low else Color.WHITE


func _unhandled_input(event: InputEvent) -> void:
	var k: InputEventKey = event as InputEventKey
	if k == null or not k.pressed or k.echo:
		return
	var slot: int = -1
	match k.keycode:
		KEY_1, KEY_KP_1: slot = 0
		KEY_2, KEY_KP_2: slot = 1
		KEY_3, KEY_KP_3: slot = 2
	if slot >= 0:
		_pick(slot)
		get_viewport().set_input_as_handled()


func _pick(slot: int) -> void:
	if _m != null:
		_m.submit_pick(slot)
