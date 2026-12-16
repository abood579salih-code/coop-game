class_name Menu
extends Control
## Start menu (CAPERS theme, see ui_theme/): name, port, Host, or IP + Join, plus Credits.

signal host_requested(player_name: String, port: int)
signal join_requested(player_name: String, ip: String, port: int)

const LEVEL_CHOICES: Array[Array] = [
	["Level 01: Opening Night", "level_01"], ["Level 00: Orientation Day (tutorial)", "level_00"],
	["Level 02: Borrowed Time", "level_02"], ["Level 03: Deep Sleeper", "level_03"], ["Slice (short heist)", "slice"],
	["The Daily Caper (HQ)", "hq"], ["Power lab", "power_lab"], ["Big Guy lab", "big_guy_lab"],
]

var _name: LineEdit
var _level: OptionButton
var _ip: LineEdit
var _port: LineEdit


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var backdrop: ColorRect = ColorRect.new()
	backdrop.color = Color("0f1a3a")
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(backdrop)
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel: PanelContainer = PanelContainer.new()
	center.add_child(panel)
	if Onboarding.is_first_launch():
		panel.visible = false
		center.add_child(_first_launch_card(panel))
	var box: VBoxContainer = VBoxContainer.new()
	box.custom_minimum_size = Vector2(340, 0)
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)
	var title: Label = Label.new()
	title.text = "CAPERS"
	title.theme_type_variation = &"TitleLabel"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	if not NetGuard.last_message.is_empty(): # why we are back here: rejected, host left, timed out...
		var status: Label = Label.new()
		status.text = NetGuard.last_message
		status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		status.custom_minimum_size = Vector2(340, 0)
		status.add_theme_color_override("font_color", Color("ffb347"))
		box.add_child(status)
	_name = _field(box, "Name", Net.local_name)
	_port = _field(box, "Port", str(Net.DEFAULT_PORT))
	var lvl_label: Label = Label.new()
	lvl_label.text = "Level (everyone must pick the same)"
	lvl_label.theme_type_variation = &"SubtleLabel"
	box.add_child(lvl_label)
	_level = OptionButton.new()
	for choice: Array in LEVEL_CHOICES:
		_level.add_item(String(choice[0]))
		if choice[1] == Game.level_name:
			_level.select(_level.item_count - 1)
	box.add_child(_level)
	var host: Button = _button(box, "Host")
	host.pressed.connect(func() -> void:
		_apply_level()
		host_requested.emit(_name.text.strip_edges(), _port_value()))
	_ip = _field(box, "Host IP", NetGuard.last_ip)
	var join: Button = _button(box, "Join")
	join.pressed.connect(func() -> void:
		_apply_level()
		join_requested.emit(_name.text.strip_edges(), _ip.text.strip_edges(), _port_value()))
	var settings: Button = _button(box, "Settings")
	settings.theme_type_variation = &"GhostButton"
	settings.pressed.connect(_show_settings)
	var controls: Button = _button(box, "Controls")
	controls.theme_type_variation = &"GhostButton"
	controls.pressed.connect(_show_controls)
	var credits: Button = _button(box, "Credits")
	credits.theme_type_variation = &"GhostButton"
	credits.pressed.connect(_show_credits)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## First launch only (UX_DIRECTION 4): name your hero, then Orientation (highlighted) or straight to the heist. The full
## menu stays one click away. Solo host on the default port: friends can still join from the full menu next time.
func _first_launch_card(full_panel: PanelContainer) -> PanelContainer:
	var card: PanelContainer = PanelContainer.new()
	var box: VBoxContainer = VBoxContainer.new()
	box.custom_minimum_size = Vector2(420, 0)
	box.add_theme_constant_override("separation", 10)
	card.add_child(box)
	var title: Label = Label.new()
	title.text = "CAPERS"
	title.theme_type_variation = &"TitleLabel"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var ask: Label = Label.new()
	ask.text = "Name your hero"
	ask.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(ask)
	var hero: LineEdit = LineEdit.new()
	hero.text = Net.local_name
	hero.max_length = 12
	hero.alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(hero)
	var go: Callable = func(level_id: String) -> void:
		_name.text = hero.text.strip_edges() if hero.text.strip_edges() != "" else Net.local_name
		Game.level_name = level_id
		Onboarding.mark_chosen()
		host_requested.emit(_name.text, _port_value())
	var orient: Button = _button(box, "Orientation Day  (5 min, solo or crew)")
	orient.pressed.connect(func() -> void: go.call("level_00"))
	var skip: Button = _button(box, "Skip to the heist")
	skip.theme_type_variation = &"GhostButton"
	skip.pressed.connect(func() -> void: go.call("level_01"))
	var more: Button = _button(box, "Full menu (join friends, settings)")
	more.theme_type_variation = &"GhostButton"
	more.pressed.connect(func() -> void:
		Onboarding.mark_chosen()
		card.visible = false
		full_panel.visible = true)
	(func() -> void:
		if is_instance_valid(orient) and orient.is_inside_tree():
			orient.grab_focus()).call_deferred()
	return card


## The chosen level becomes Game.level_name, which main.gd loads before connecting.
func _apply_level() -> void:
	Game.level_name = String(LEVEL_CHOICES[_level.selected][1])


func _show_credits() -> void:
	var c: Credits = Credits.new()
	c.name = "Credits"
	add_child(c)


func _show_controls() -> void:
	var r: RebindMenu = RebindMenu.new()
	r.name = "Controls"
	add_child(r)


func _show_settings() -> void:
	var s: SettingsMenu = SettingsMenu.new()
	s.name = "Settings"
	add_child(s)


func _button(parent: Control, text: String) -> Button:
	var b: Button = Button.new()
	b.text = text
	b.mouse_entered.connect(func() -> void: Sfx.play(&"ui_hover", -10.0))
	b.pressed.connect(func() -> void: Sfx.play(&"ui_click"))
	parent.add_child(b)
	return b


func _field(parent: Control, label: String, value: String) -> LineEdit:
	var l: Label = Label.new()
	l.text = label
	l.theme_type_variation = &"SubtleLabel"
	parent.add_child(l)
	var e: LineEdit = LineEdit.new()
	e.text = value
	parent.add_child(e)
	return e


func _port_value() -> int:
	return int(_port.text) if _port.text.is_valid_int() else Net.DEFAULT_PORT
