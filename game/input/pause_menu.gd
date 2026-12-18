class_name PauseMenu
extends Control
## Esc during a heist (UX_DIRECTION 3.12). The game does NOT stop (it is online co-op); your character just stops taking input.
## Full-screen navy with halftone, your wanted poster on the left, torn-paper tabs on the right: Resume, Controls, Settings,
## Leave heist. The current objective is repeated at the top and "CREW IS STILL PLAYING" shows when other people are online.

signal closed
signal leave_requested

const GATE: StringName = &"pause_menu"
const BG: Shader = preload("res://ui_theme/shaders/halftone_bg.gdshader")

var _sub: Control = null
var _card: Label
var _canvas: Control
var _diagram: ControlsDiagram
var _showing_controls: bool = false
var _right: VBoxContainer
var _tabs: VBoxContainer
var _controls_page: VBoxContainer


func _ready() -> void:
	InputGate.hold(GATE)
	HudSettings.ensure_loaded()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg: ColorRect = ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = BG
	bg.material = m
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	_canvas = Control.new() # laid out on the 1920x1080 design canvas, scaled to the window
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_canvas)
	get_viewport().size_changed.connect(_rescale)
	_rescale()
	_build()


func _rescale() -> void:
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var k: float = maxf(minf(vp.x / ScaledLayer.DESIGN.x, vp.y / ScaledLayer.DESIGN.y), 0.25)
	_canvas.scale = Vector2(k, k)
	_canvas.size = vp / k


func _build() -> void:
	var r: Rect2 = HudSettings.safe_rect(_canvas.size)
	# top strip: banner + objective
	var top: HBoxContainer = HBoxContainer.new()
	top.position = r.position
	top.size = Vector2(r.size.x, 60)
	top.add_theme_constant_override("separation", 24)
	_canvas.add_child(top)
	var paused: Label = Comic.label(top, "PAUSED", &"CardTitle")
	paused.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if Net.players.size() > 1:
		var banner: PanelContainer = Comic.panel(&"ComicChip")
		banner.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		top.add_child(banner)
		Comic.label(banner, "CREW IS STILL PLAYING", &"HudBanner")
	var obj: Objectives = Objectives.of(get_tree())
	if obj != null and obj.primary_text != "":
		var op: PanelContainer = Comic.panel(&"ComicNavy")
		op.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		op.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		top.add_child(op)
		var oh: HBoxContainer = HBoxContainer.new()
		op.add_child(oh)
		Comic.label(oh, "OBJECTIVE", &"HudChip").modulate = Color(Comic.CREAM, 0.7)
		Comic.label(oh, obj.primary_text, &"HudObjective")

	# left: wanted poster
	var poster: PanelContainer = Comic.panel(&"ComicCream")
	poster.position = Vector2(r.position.x + 20.0, r.position.y + 120.0)
	poster.rotation_degrees = -2.5
	_canvas.add_child(poster)
	var pv: VBoxContainer = VBoxContainer.new()
	pv.add_theme_constant_override("separation", 6)
	pv.custom_minimum_size = Vector2(430, 0)
	poster.add_child(pv)
	var wanted: Label = Comic.label(pv, "WANTED", &"MomentTitle")
	wanted.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var face: Control = Control.new()
	face.custom_minimum_size = Vector2(0, 300)
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var me_color: Color = _my_color()
	face.draw.connect(func() -> void:
		var rr: Rect2 = Rect2(Vector2(30, 0), Vector2(face.size.x - 60, face.size.y))
		face.draw_rect(rr, Comic.INK)
		face.draw_rect(rr.grow(-5.0), me_color)
		var icon: Texture2D = Comic.icon("player")
		if icon != null:
			face.draw_texture_rect(icon, Rect2(rr.position + Vector2(40, 20), rr.size - Vector2(80, 40)), false))
	pv.add_child(face)
	var nm: Label = Comic.label(pv, Net.local_name.to_upper() if Net.local_name != "" else "HERO", &"CardTitle")
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nm.add_theme_color_override(&"font_color", Comic.INK)
	nm.add_theme_color_override(&"font_outline_color", Color(0, 0, 0, 0))
	var reward: Label = Comic.label(pv, "FOR: BEING A MENACE TO ORDER", &"HudChipInk")
	reward.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	# right: tabs
	_right = VBoxContainer.new()
	_right.position = Vector2(r.end.x - 720.0, r.position.y + 120.0)
	_right.size = Vector2(720, 700)
	_right.add_theme_constant_override("separation", 18)
	_canvas.add_child(_right)
	_tabs = VBoxContainer.new()
	_tabs.add_theme_constant_override("separation", 16)
	_right.add_child(_tabs)
	var resume: Button = _tab(_tabs, "RESUME", -1.2)
	resume.pressed.connect(close)
	_tab(_tabs, "CONTROLS", 0.8).pressed.connect(_toggle_controls)
	_tab(_tabs, "SETTINGS", -0.6).pressed.connect(_open_settings)
	var leave: Button = _tab(_tabs, "LEAVE HEIST", 1.0)
	leave.add_theme_color_override(&"font_color", Comic.RED)
	leave.pressed.connect(func() -> void:
		InputGate.release(GATE)
		leave_requested.emit()
		queue_free())
	resume.grab_focus.call_deferred()
	_build_controls_page()


func _build_controls_page() -> void:
	_controls_page = VBoxContainer.new()
	_controls_page.visible = false
	_controls_page.add_theme_constant_override("separation", 12)
	_right.add_child(_controls_page)
	var panel: PanelContainer = Comic.panel(&"ComicNavy")
	_controls_page.add_child(panel)
	var v: VBoxContainer = VBoxContainer.new()
	panel.add_child(v)
	_diagram = ControlsDiagram.new()
	v.add_child(_diagram)
	_card = Label.new() # plain-text key card, kept for tests and screen readers (PauseMenu.key_card())
	_card.theme_type_variation = &"HudMinor"
	_card.text = key_card()
	_card.visible = false
	v.add_child(_card)
	var rebind: Button = _tab(_controls_page, "CHANGE KEYS", 0.5)
	rebind.pressed.connect(_open_controls)


func _my_color() -> Color:
	var idx: int = Net.get_color_index(Net.local_id()) if Net.local_id() != 0 else 0
	return Mats.PALETTE[Mats.PLAYER_COLORS[idx % Mats.PLAYER_COLORS.size()]]


func _toggle_controls() -> void:
	_showing_controls = not _showing_controls
	_controls_page.visible = _showing_controls
	_tabs.visible = not _showing_controls
	if _showing_controls:
		_diagram.queue_redraw()


## The cheat sheet text. Always reflects current bindings (the diagram draws the same data).
static func key_card() -> String:
	var lines: PackedStringArray = ["YOUR KEYS", ""]
	lines.append("%s %s %s %s  move" % [Bindings.glyph(&"move_forward"), Bindings.glyph(&"move_left"), Bindings.glyph(&"move_back"), Bindings.glyph(&"move_right")])
	for a: StringName in [&"jump", &"sprint", &"crouch", &"interact", &"fire", &"aim", &"element_1", &"element_2", &"lean_left", &"lean_right", &"power_1", &"power_2", &"drop_power", &"high_five", &"ping", &"quick_chat"]:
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
		if _showing_controls:
			_toggle_controls()
		else:
			close()


func _open_controls() -> void:
	var m: RebindMenu = RebindMenu.new()
	m.name = "Controls"
	_open_sub(m)
	m.closed.connect(func() -> void:
		_card.text = key_card()
		_diagram.queue_redraw())


func _open_settings() -> void:
	var s: SettingsMenu = SettingsMenu.new()
	s.name = "Settings"
	_open_sub(s)


func _open_sub(c: Control) -> void:
	_sub = c
	add_child(c)
	c.tree_exited.connect(func() -> void: _sub = null)


## A torn-paper tab: cream sticker button, slightly rotated, ink border, hard shadow.
func _tab(parent: Control, text: String, tilt: float) -> Button:
	var b: Button = Button.new()
	b.text = text
	b.theme_type_variation = &"PaperTab"
	b.custom_minimum_size = Vector2(520, 84)
	b.pivot_offset = Vector2(260, 42)
	b.rotation_degrees = tilt
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.mouse_entered.connect(func() -> void:
		Sfx.play(&"ui_hover", -10.0)
		Comic.punch(b))
	b.pressed.connect(func() -> void: Sfx.play(&"ui_click"))
	parent.add_child(b)
	return b
