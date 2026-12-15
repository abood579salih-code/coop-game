class_name PauseMenu
extends Control
## Esc during a heist. The game does NOT stop (it is online co-op); your character just stops taking input.
## Resume (or Esc again), Controls, Graphics, a key reference card, and Leave heist.

signal closed
signal leave_requested

const GATE: StringName = &"pause_menu"

var _sub: Control = null
var _card: Label


func _ready() -> void:
	InputGate.hold(GATE)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var shade: ColorRect = ColorRect.new()
	shade.color = Color(0.03, 0.05, 0.12, 0.72)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	center.add_child(row)

	var panel: PanelContainer = PanelContainer.new()
	panel.custom_minimum_size = Vector2(320, 0)
	panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(panel)
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	var title: Label = Label.new()
	title.text = "PAUSED"
	title.theme_type_variation = &"HeaderLabel"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var sub: Label = Label.new()
	sub.text = "The heist keeps going for your crew."
	sub.theme_type_variation = &"SubtleLabel"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(sub)
	var resume: Button = _button(box, "Resume")
	resume.pressed.connect(close)
	_button(box, "Controls").pressed.connect(_open_controls)
	_button(box, "Graphics").pressed.connect(_open_graphics)
	var leave: Button = _button(box, "Leave heist")
	leave.theme_type_variation = &"DangerButton"
	leave.pressed.connect(func() -> void:
		InputGate.release(GATE)
		leave_requested.emit()
		queue_free())
	resume.grab_focus.call_deferred()

	var card_panel: PanelContainer = PanelContainer.new()
	card_panel.theme_type_variation = &"PaperPanel"
	card_panel.custom_minimum_size = Vector2(300, 0)
	card_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(card_panel)
	_card = Label.new()
	_card.add_theme_color_override("font_color", Color("1b1f3b"))
	card_panel.add_child(_card)
	_card.text = key_card()


## The cheat sheet shown next to the pause buttons. Always reflects current bindings.
static func key_card() -> String:
	var lines: PackedStringArray = ["YOUR KEYS", ""]
	lines.append("%s %s %s %s  move" % [Bindings.glyph(&"move_forward"), Bindings.glyph(&"move_left"), Bindings.glyph(&"move_back"), Bindings.glyph(&"move_right")])
	for a: StringName in [&"jump", &"sprint", &"crouch", &"interact", &"power_1", &"power_2", &"drop_power", &"high_five", &"ping", &"quick_chat"]:
		lines.append("%s  %s" % [Bindings.glyphs(a), Bindings.label_of(a).to_lower()])
	lines.append("")
	lines.append("Fusion: stand next to a teammate,")
	lines.append("both press %s within half a second." % Bindings.glyph(&"high_five"))
	lines.append("Wrong powers = you both fall over.")
	return "\n".join(lines)


func close() -> void:
	InputGate.release(GATE)
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	closed.emit()
	queue_free()


func _exit_tree() -> void:
	InputGate.release(GATE)


func _input(event: InputEvent) -> void:
	if _sub != null:
		return
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


func _open_controls() -> void:
	var m: RebindMenu = RebindMenu.new()
	m.name = "Controls"
	_open_sub(m)
	m.closed.connect(func() -> void: _card.text = key_card())


func _open_graphics() -> void:
	var s: SettingsMenu = SettingsMenu.new()
	s.name = "Graphics"
	_open_sub(s)


func _open_sub(c: Control) -> void:
	_sub = c
	add_child(c)
	c.tree_exited.connect(func() -> void: _sub = null)


func _button(parent: Control, text: String) -> Button:
	var b: Button = Button.new()
	b.text = text
	b.mouse_entered.connect(func() -> void: Sfx.play(&"ui_hover", -10.0))
	b.pressed.connect(func() -> void: Sfx.play(&"ui_click"))
	parent.add_child(b)
	return b
