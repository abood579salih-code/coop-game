class_name HostJoinScreen
extends Control
## "Plan the heist": name, mission, then HOST (also solo) or JOIN. Replaces the plain ui/menu.gd Menu in the flow but keeps
## its signals and its side effects (the picked mission becomes Game.level_name, as Menu._apply_level did), so main.gd's
## existing host/join code needs no changes. Settings / Controls / Credits open the same overlays Menu opens.

signal host_requested(player_name: String, port: int)
signal join_requested(player_name: String, ip: String, port: int)
signal back_pressed

const NAVY_DEEP: Color = Color("070d24")
const PANEL_FILL: Color = Color("12204a")
const GOLD: Color = Color("f5b800")
const RED: Color = Color("e63946")
const CREAM: Color = Color("fff4d6")
const SKY: Color = Color("4cc9f0")
const LOGO_SCENE: PackedScene = preload("res://cinematics/title/capers_logo.tscn")

var _name: LineEdit
var _level: OptionButton
var _port: LineEdit
var _ip: LineEdit
var _host_box: Control
var _join_box: Control
var _tab_host: Button
var _tab_join: Button
var _go_host: Button
var _go_join: Button
var _status: Label
var _logo: CapersLogo
var _logo_holder: Control
var join_mode: bool = false


func _ready() -> void:
	theme = load(ScreenKit.THEME_PATH) as Theme
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(FeBackdrop.new(0.2))
	var row: HBoxContainer = HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.add_theme_constant_override("separation", 0)
	add_child(row)
	# left: logo
	_logo_holder = Control.new()
	_logo_holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_logo_holder.size_flags_stretch_ratio = 1.15
	_logo_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_logo_holder.resized.connect(_place_logo)
	row.add_child(_logo_holder)
	_logo = LOGO_SCENE.instantiate() as CapersLogo
	_logo_holder.add_child(_logo)
	_logo.set_settled.call_deferred()
	# right: panel
	var right: CenterContainer = CenterContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(right)
	var panel: PanelContainer = PanelContainer.new()
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = PANEL_FILL
	sb.set_border_width_all(5)
	sb.border_color = GOLD
	sb.set_corner_radius_all(22)
	sb.shadow_color = Color(NAVY_DEEP, 0.9)
	sb.shadow_size = 1
	sb.shadow_offset = Vector2(10, 12)
	sb.content_margin_left = 34
	sb.content_margin_right = 34
	sb.content_margin_top = 26
	sb.content_margin_bottom = 26
	panel.add_theme_stylebox_override("panel", sb)
	var pad: MarginContainer = MarginContainer.new()
	pad.add_theme_constant_override("margin_top", 70)
	pad.add_theme_constant_override("margin_right", 20)
	pad.add_child(panel)
	right.add_child(pad)
	var box: VBoxContainer = VBoxContainer.new()
	box.custom_minimum_size = Vector2(440, 0)
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)
	box.add_child(_text("PLAN THE HEIST", 58, CREAM, true))
	_status = _text(NetGuard.last_message, 20, Color("ffb347"), false)
	_status.name = "Status"
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size = Vector2(440, 0)
	_status.visible = not NetGuard.last_message.is_empty()
	box.add_child(_status)
	box.add_child(_caption("YOUR HERO NAME"))
	_name = LineEdit.new()
	_name.name = "NameField"
	_name.text = Net.local_name
	_name.max_length = 16
	box.add_child(_name)
	box.add_child(_caption("MISSION  (everyone joins the host's)"))
	_level = OptionButton.new()
	_level.name = "LevelPicker"
	for choice: Array in Menu.LEVEL_CHOICES:
		_level.add_item(String(choice[0]))
		if choice[1] == Game.level_name:
			_level.select(_level.item_count - 1)
	box.add_child(_level)
	var tabs: HBoxContainer = HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 10)
	_tab_host = _tab("HOST  /  SOLO", false)
	_tab_join = _tab("JOIN A CREW", true)
	tabs.add_child(_tab_host)
	tabs.add_child(_tab_join)
	var gap: Control = Control.new()
	gap.custom_minimum_size = Vector2(0, 4)
	box.add_child(gap)
	box.add_child(tabs)
	_host_box = _make_host_box()
	_join_box = _make_join_box()
	box.add_child(_host_box)
	box.add_child(_join_box)
	var links: HBoxContainer = HBoxContainer.new()
	links.alignment = BoxContainer.ALIGNMENT_CENTER
	links.add_theme_constant_override("separation", 6)
	links.add_child(_link("SETTINGS", _show_settings))
	links.add_child(_link("CONTROLS", _show_controls))
	links.add_child(_link("CREDITS", _show_credits))
	links.add_child(_link("BACK", func() -> void: back_pressed.emit()))
	box.add_child(links)
	_set_mode(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_focus.call_deferred(_go_host)


## Show a message above the form (connection failed, host left...).
func show_message(text: String) -> void:
	_status.text = text
	_status.visible = not text.is_empty()


func _focus(b: Button) -> void:
	if is_instance_valid(b) and b.is_inside_tree() and b.is_visible_in_tree():
		b.grab_focus()


func _make_host_box() -> Control:
	var b: VBoxContainer = VBoxContainer.new()
	b.add_theme_constant_override("separation", 8)
	b.add_child(_caption("PORT"))
	_port = LineEdit.new()
	_port.name = "PortField"
	_port.text = str(Net.DEFAULT_PORT)
	b.add_child(_port)
	_go_host = _big("OPEN THE LOBBY", &"")
	_go_host.name = "HostButton"
	_go_host.pressed.connect(func() -> void:
		_apply_level()
		host_requested.emit(_player_name(), _port_value()))
	b.add_child(_go_host)
	var first: bool = Onboarding.is_first_launch()
	var orient: Button = _big("NEW HERE?  ORIENTATION DAY" if first else "ORIENTATION DAY  (tutorial)", &"GhostButton")
	orient.name = "OrientationButton"
	orient.add_theme_font_size_override("font_size", 28)
	orient.custom_minimum_size = Vector2(0, 48)
	orient.pressed.connect(func() -> void:
		Game.level_name = "level_00"
		Onboarding.mark_chosen()
		host_requested.emit(_player_name(), _port_value()))
	b.add_child(orient)
	var hint: Label = _text("No friends yet? Open the lobby and start alone.", 18, Color(CREAM, 0.7), false)
	b.add_child(hint)
	if first: # same default as the old menu's first-launch card: the tutorial is pre-selected
		for i: int in Menu.LEVEL_CHOICES.size():
			if Menu.LEVEL_CHOICES[i][1] == "level_00":
				_level.select(i)
	return b


func _make_join_box() -> Control:
	var b: VBoxContainer = VBoxContainer.new()
	b.add_theme_constant_override("separation", 8)
	b.add_child(_caption("HOST IP"))
	_ip = LineEdit.new()
	_ip.name = "IpField"
	_ip.text = NetGuard.last_ip
	b.add_child(_ip)
	_go_join = _big("JOIN THE CREW", &"")
	_go_join.name = "JoinButton"
	_go_join.pressed.connect(func() -> void:
		_apply_level()
		join_requested.emit(_player_name(), _ip.text.strip_edges(), _port_value()))
	b.add_child(_go_join)
	var hint: Label = _text("Uses the port above (host tab). Same mission as the host is picked for you.", 18, Color(CREAM, 0.7), false)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.custom_minimum_size = Vector2(440, 0)
	b.add_child(hint)
	return b


func _set_mode(join: bool) -> void:
	join_mode = join
	_host_box.visible = not join
	_join_box.visible = join
	_style_tab(_tab_host, not join, GOLD)
	_style_tab(_tab_join, join, SKY)
	if join:
		# the port field lives in the host box; show it in both modes by mirroring
		_join_box.get_child(0).text = "HOST IP   (port " + str(_port_value()) + ")"
		_focus.call_deferred(_go_join)
	else:
		_focus.call_deferred(_go_host)


func _style_tab(b: Button, on: bool, col: Color) -> void:
	var s: StyleBoxFlat = StyleBoxFlat.new()
	s.bg_color = col if on else Color(PANEL_FILL.lightened(0.1))
	s.set_corner_radius_all(10)
	s.set_border_width_all(3)
	s.border_color = col if on else Color(CREAM, 0.25)
	s.content_margin_top = 6
	s.content_margin_bottom = 4
	for st: String in ["normal", "hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(st, s)
	b.add_theme_color_override("font_color", NAVY_DEEP if on else CREAM)
	b.add_theme_color_override("font_hover_color", NAVY_DEEP if on else CREAM)
	b.add_theme_color_override("font_pressed_color", NAVY_DEEP if on else CREAM)
	b.add_theme_color_override("font_focus_color", NAVY_DEEP if on else CREAM)


func _tab(text: String, join: bool) -> Button:
	var b: Button = Button.new()
	b.text = text
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_font_override("font", ScreenKit.bangers())
	b.add_theme_font_size_override("font_size", 28)
	b.pressed.connect(func() -> void: _set_mode(join))
	return b


func _big(text: String, variation: StringName) -> Button:
	var b: Button = Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 62)
	if variation != &"":
		b.theme_type_variation = variation
	b.add_theme_font_override("font", ScreenKit.bangers())
	b.add_theme_font_size_override("font_size", 36)
	b.mouse_entered.connect(func() -> void: _sfx(&"ui_hover", -10.0))
	b.pressed.connect(func() -> void: _sfx(&"ui_click", 0.0))
	return b


func _link(text: String, action: Callable) -> Button:
	var b: Button = Button.new()
	b.text = text
	b.theme_type_variation = &"GhostButton"
	b.add_theme_font_override("font", ScreenKit.bangers())
	b.add_theme_font_size_override("font_size", 22)
	b.pressed.connect(action)
	return b


func _caption(t: String) -> Label:
	var l: Label = _text(t, 17, Color(CREAM, 0.65), false)
	return l


func _apply_level() -> void:
	Onboarding.mark_chosen()
	Game.level_name = String(Menu.LEVEL_CHOICES[_level.selected][1])


func _player_name() -> String:
	var n: String = _name.text.strip_edges()
	return n if n != "" else Net.local_name


func _port_value() -> int:
	return int(_port.text) if _port.text.is_valid_int() else Net.DEFAULT_PORT


func _place_logo() -> void:
	if _logo == null or _logo_holder == null:
		return
	var w: float = minf(_logo_holder.size.x * 0.92, 760.0)
	_logo.scale_to(w)
	var centre: Vector2 = Vector2(_logo_holder.size.x * 0.5, _logo_holder.size.y * 0.45)
	_logo.position = centre - CapersLogo.DESIGN_SIZE * 0.5 # the lockup scales about its centre


func _show_settings() -> void:
	var s: SettingsMenu = SettingsMenu.new()
	s.name = "Settings"
	add_child(s)


func _show_controls() -> void:
	var r: RebindMenu = RebindMenu.new()
	r.name = "Controls"
	add_child(r)


func _show_credits() -> void:
	var c: Credits = Credits.new()
	c.name = "Credits"
	add_child(c)


func _sfx(id: StringName, vol: float) -> void:
	Sfx.play(id, vol)


func _text(t: String, px: int, col: Color, display: bool) -> Label:
	var l: Label = Label.new()
	l.text = t
	l.add_theme_font_override("font", ScreenKit.bangers() if display else ScreenKit.nunito(800))
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", col)
	if display:
		l.add_theme_color_override("font_outline_color", NAVY_DEEP)
		l.add_theme_constant_override("outline_size", 10)
		l.add_theme_color_override("font_shadow_color", RED)
		l.add_theme_constant_override("shadow_offset_x", 3)
		l.add_theme_constant_override("shadow_offset_y", 4)
	return l
