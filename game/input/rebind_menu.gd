class_name RebindMenu
extends Control
## Controls screen: mouse sensitivity, invert Y, hold/toggle sprint and crouch, and a rebind button per action.
## Click a binding, then press any key or mouse button (Esc cancels). If the input is already used, the two actions
## swap and a note says so. Everything saves on change (user://controls.cfg and user://feel.cfg).
## Reached from the pause menu (and the main menu once menu.gd adds a button, see game/input/README.md).

signal closed

const GATE: StringName = &"rebind_menu"

var _buttons: Dictionary = {} ## action -> Button
var _waiting: StringName = &""
var _armed: bool = false ## the click that started waiting has been released
var _note: Label
var _sens_value: Label


func _ready() -> void:
	Bindings.ensure_loaded()
	FeelSettings.ensure_loaded()
	InputGate.hold(GATE)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var shade: ColorRect = ColorRect.new()
	shade.color = Color(0.06, 0.1, 0.23, 0.96)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel: PanelContainer = PanelContainer.new()
	panel.custom_minimum_size = Vector2(620, 0)
	center.add_child(panel)
	var outer: VBoxContainer = VBoxContainer.new()
	outer.add_theme_constant_override("separation", 10)
	panel.add_child(outer)
	var title: Label = Label.new()
	title.text = "CONTROLS"
	title.theme_type_variation = &"HeaderLabel"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	outer.add_child(title)

	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 470)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outer.add_child(scroll)
	var box: VBoxContainer = VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 6)
	scroll.add_child(box)

	_section(box, "Mouse")
	var sens_row: HBoxContainer = _row(box, "Look sensitivity")
	var slider: HSlider = HSlider.new()
	slider.min_value = 0.1
	slider.max_value = 3.0
	slider.step = 0.05
	slider.value = FeelSettings.mouse_sensitivity
	slider.custom_minimum_size = Vector2(200, 0)
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sens_row.add_child(slider)
	_sens_value = Label.new()
	_sens_value.custom_minimum_size = Vector2(56, 0)
	_sens_value.text = "%.2f" % FeelSettings.mouse_sensitivity
	sens_row.add_child(_sens_value)
	slider.value_changed.connect(func(v: float) -> void:
		FeelSettings.mouse_sensitivity = v
		_sens_value.text = "%.2f" % v
		FeelSettings.save())
	_check(box, "Invert look up/down", FeelSettings.invert_y, func(on: bool) -> void:
		FeelSettings.invert_y = on
		FeelSettings.save())
	_check(box, "Sprint: press to toggle (instead of hold)", Bindings.sprint_toggle, func(on: bool) -> void:
		Bindings.sprint_toggle = on
		Bindings.save())
	_check(box, "Crouch: press to toggle (instead of hold)", Bindings.crouch_toggle, func(on: bool) -> void:
		Bindings.crouch_toggle = on
		Bindings.save())

	var group: String = ""
	for a: Array in Bindings.ACTIONS:
		if String(a[2]) != group:
			group = String(a[2])
			_section(box, group)
		var action: StringName = a[0]
		var row: HBoxContainer = _row(box, String(a[1]))
		var b: Button = Button.new()
		b.custom_minimum_size = Vector2(130, 0)
		b.theme_type_variation = &"SmallButton"
		b.pressed.connect(_start_wait.bind(action))
		row.add_child(b)
		_buttons[action] = b
		var reset: Button = Button.new()
		reset.text = "Default"
		reset.tooltip_text = "Put this action back on its default key"
		reset.theme_type_variation = &"SmallButton"
		reset.pressed.connect(func() -> void:
			Bindings.reset(action)
			Bindings.save()
			_refresh())
		row.add_child(reset)
	var fixed: Label = Label.new()
	fixed.text = "Fixed keys: Esc = pause menu, 1 to 6 = pick a quick-chat line."
	fixed.theme_type_variation = &"SubtleLabel"
	box.add_child(fixed)

	_note = Label.new()
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note.custom_minimum_size = Vector2(560, 0)
	outer.add_child(_note)
	var bottom: HBoxContainer = HBoxContainer.new()
	bottom.alignment = BoxContainer.ALIGNMENT_CENTER
	bottom.add_theme_constant_override("separation", 12)
	outer.add_child(bottom)
	var reset_all: Button = Button.new()
	reset_all.text = "Reset all"
	reset_all.theme_type_variation = &"GhostButton"
	reset_all.pressed.connect(func() -> void:
		Bindings.reset_all()
		Bindings.save()
		_note.text = "All keys back to default."
		_refresh())
	bottom.add_child(reset_all)
	var back: Button = Button.new()
	back.text = "Back"
	back.pressed.connect(close)
	bottom.add_child(back)
	_refresh()
	back.grab_focus.call_deferred()


func close() -> void:
	InputGate.release(GATE)
	closed.emit()
	queue_free()


func _exit_tree() -> void:
	InputGate.release(GATE)


func _start_wait(action: StringName) -> void:
	_waiting = action
	_armed = false
	(_buttons[action] as Button).text = "press a key..."
	_note.text = "Press a key or mouse button for \"%s\". Esc cancels." % Bindings.label_of(action)
	Sfx.play(&"ui_open")


func _input(event: InputEvent) -> void:
	if _waiting == &"":
		if event.is_action_pressed(&"ui_cancel"):
			get_viewport().set_input_as_handled()
			close()
		return
	# Ignore the release of the click that opened the capture, and mouse motion.
	if event is InputEventMouseButton and not (event as InputEventMouseButton).pressed:
		_armed = true
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and (event as InputEventKey).pressed and (event as InputEventKey).physical_keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		_note.text = "Cancelled."
		_waiting = &""
		_refresh()
		return
	if event is InputEventMouseButton and not _armed:
		return
	if not Bindings.bindable(event):
		if event is InputEventKey and (event as InputEventKey).pressed:
			_note.text = "That key is reserved. Pick another."
			Sfx.play(&"ui_error")
			get_viewport().set_input_as_handled()
		return
	get_viewport().set_input_as_handled()
	var action: StringName = _waiting
	_waiting = &""
	var swapped: StringName = Bindings.rebind(action, event)
	Bindings.save()
	if swapped != &"":
		_note.text = "%s is now on %s. \"%s\" had it, so it moved to %s." % [
			Bindings.label_of(action), Bindings.glyph(action), Bindings.label_of(swapped), Bindings.glyphs(swapped)]
	else:
		_note.text = "%s is now on %s." % [Bindings.label_of(action), Bindings.glyph(action)]
	Sfx.play(&"ui_confirm")
	_refresh()


func _refresh() -> void:
	for action: StringName in _buttons:
		(_buttons[action] as Button).text = Bindings.glyphs(action)


func _section(parent: Control, text: String) -> void:
	var l: Label = Label.new()
	l.text = text.to_upper()
	l.theme_type_variation = &"SubtleLabel"
	parent.add_child(l)


func _row(parent: Control, text: String) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	parent.add_child(row)
	var l: Label = Label.new()
	l.text = text
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	return row


func _check(parent: Control, text: String, on: bool, changed: Callable) -> void:
	var c: CheckBox = CheckBox.new()
	c.text = text
	c.button_pressed = on
	c.toggled.connect(changed)
	parent.add_child(c)
