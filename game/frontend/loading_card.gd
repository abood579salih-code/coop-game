class_name LoadingCard
extends Control
## "NOW ENTERING: The Collector's Museum" interstitial shown between lobby and level. A tilted title card over the night
## city, the target line, a tip, a progress bar and the crew dots. `set_loaded()` fills the bar (the flow calls it from
## on_level_ready()). Pure view: no networking, no level loading.

const NAVY_DEEP: Color = Color("070d24")
const CARD_FILL: Color = Color("12204a")
const GOLD: Color = Color("f5b800")
const RED: Color = Color("e63946")
const CREAM: Color = Color("fff4d6")

var level_id: String = ""
var crew_colors: Array[Color] = []
var tip_text: String = ""
var _bar: ProgressBar
var _target: float = 0.0
var _dots_t: float = 0.0
var _status: Label
var _card: Control
var _t: float = 0.0


func setup(id: String, colors: Array[Color] = [], tip_index: int = -1) -> LoadingCard:
	level_id = id
	crew_colors = colors
	tip_text = FeLevels.tip(tip_index)
	return self


func _ready() -> void:
	theme = load(ScreenKit.THEME_PATH) as Theme
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(FeBackdrop.new(0.45))
	var info: Dictionary = FeLevels.info(level_id)
	_card = Control.new()
	_card.name = "Card"
	_card.custom_minimum_size = Vector2(980, 410)
	_card.size = Vector2(980, 410)
	_card.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_card.offset_left = -490
	_card.offset_right = 490
	_card.offset_top = -205
	_card.offset_bottom = 205
	_card.pivot_offset = Vector2(490, 205)
	_card.rotation_degrees = -1.4
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_card)
	var panel: PanelContainer = PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = CARD_FILL
	sb.set_border_width_all(6)
	sb.border_color = GOLD
	sb.set_corner_radius_all(22)
	sb.shadow_color = Color(NAVY_DEEP, 0.9)
	sb.shadow_size = 1
	sb.shadow_offset = Vector2(12, 14)
	sb.content_margin_left = 44
	sb.content_margin_right = 44
	sb.content_margin_top = 54
	sb.content_margin_bottom = 30
	panel.add_theme_stylebox_override("panel", sb)
	_card.add_child(panel)
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	panel.add_child(box)
	box.add_child(_text(String(info["title"]), 88, GOLD, true))
	var place: String = String(info["place"])
	if place != "":
		box.add_child(_text(place, 24, Color(CREAM, 0.85), false))
	box.add_child(_gap(10))
	var target: String = String(info["target"])
	if target != "":
		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		row.add_child(_chip("TARGET", RED))
		row.add_child(_text(target, 26, CREAM, false))
		box.add_child(row)
	box.add_child(_gap(8))
	var tip_row: HBoxContainer = HBoxContainer.new()
	tip_row.add_theme_constant_override("separation", 12)
	tip_row.add_child(_chip("TIP", Color("3a86ff")))
	var tip: Label = _text(tip_text, 24, CREAM, false)
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip.custom_minimum_size = Vector2(780, 0)
	tip.name = "Tip"
	tip_row.add_child(tip)
	box.add_child(tip_row)
	var spacer: Control = Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(spacer)
	var bottom: HBoxContainer = HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 16)
	_bar = ProgressBar.new()
	_bar.name = "Bar"
	_bar.show_percentage = false
	_bar.max_value = 1.0
	_bar.custom_minimum_size = Vector2(0, 26)
	_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var fill: StyleBoxFlat = StyleBoxFlat.new()
	fill.bg_color = GOLD
	fill.set_corner_radius_all(10)
	var back: StyleBoxFlat = StyleBoxFlat.new()
	back.bg_color = Color(NAVY_DEEP, 0.9)
	back.set_corner_radius_all(10)
	back.set_border_width_all(3)
	back.border_color = Color(CREAM, 0.35)
	_bar.add_theme_stylebox_override("fill", fill)
	_bar.add_theme_stylebox_override("background", back)
	bottom.add_child(_bar)
	_status = _text("Sneaking in", 28, CREAM, true)
	_status.custom_minimum_size = Vector2(190, 0)
	_status.name = "Status"
	bottom.add_child(_status)
	bottom.add_child(_crew_dots())
	box.add_child(bottom)
	# red ribbon, half off the card
	var ribbon: PanelContainer = PanelContainer.new()
	ribbon.name = "Ribbon"
	var rs: StyleBoxFlat = StyleBoxFlat.new()
	rs.bg_color = RED
	rs.set_border_width_all(4)
	rs.border_color = CREAM
	rs.set_corner_radius_all(8)
	rs.shadow_color = Color(NAVY_DEEP, 0.8)
	rs.shadow_size = 1
	rs.shadow_offset = Vector2(5, 6)
	rs.content_margin_left = 26
	rs.content_margin_right = 26
	rs.content_margin_top = 2
	rs.content_margin_bottom = 0
	ribbon.add_theme_stylebox_override("panel", rs)
	ribbon.add_child(_text("NOW ENTERING", 44, CREAM, true))
	ribbon.position = Vector2(34, -30)
	ribbon.rotation_degrees = -3.0
	ribbon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.add_child(ribbon)
	# slam in
	_card.scale = Vector2(0.86, 0.86)
	_card.modulate.a = 0.0
	var tw: Tween = create_tween().set_parallel(true)
	tw.tween_property(_card, "scale", Vector2.ONE, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_card, "modulate:a", 1.0, 0.12)
	_target = 0.7


func set_loaded() -> void:
	_target = 1.0
	if _status != null:
		_status.text = "Ready!"


func progress() -> float:
	return _bar.value if _bar != null else 0.0


func _process(delta: float) -> void:
	_t += delta
	if _bar == null:
		return
	# the bar creeps towards 0.7 and only reaches 1.0 when the level is really there
	_bar.value = move_toward(_bar.value, _target, delta * (0.55 if _target < 1.0 else 2.5))
	if _target < 1.0:
		_dots_t += delta
		_status.text = "Sneaking in" + ".".repeat(1 + int(_dots_t * 2.5) % 3)


func _crew_dots() -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "CrewDots"
	row.add_theme_constant_override("separation", 8)
	for c: Color in crew_colors:
		var d: Panel = Panel.new()
		d.custom_minimum_size = Vector2(26, 26)
		var s: StyleBoxFlat = StyleBoxFlat.new()
		s.bg_color = c
		s.set_corner_radius_all(13)
		s.set_border_width_all(3)
		s.border_color = NAVY_DEEP
		d.add_theme_stylebox_override("panel", s)
		row.add_child(d)
	return row


func _gap(h: float) -> Control:
	var c: Control = Control.new()
	c.custom_minimum_size = Vector2(0, h)
	return c


func _chip(text: String, col: Color) -> Control:
	var p: PanelContainer = PanelContainer.new()
	var s: StyleBoxFlat = StyleBoxFlat.new()
	s.bg_color = col
	s.set_corner_radius_all(8)
	s.content_margin_left = 12
	s.content_margin_right = 12
	s.content_margin_top = 2
	s.content_margin_bottom = 0
	p.add_theme_stylebox_override("panel", s)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.add_child(_text(text, 26, CREAM, true))
	return p


func _text(t: String, px: int, col: Color, display: bool) -> Label:
	var l: Label = Label.new()
	l.text = t
	l.add_theme_font_override("font", ScreenKit.bangers() if display else ScreenKit.nunito(800))
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", col)
	if display and px >= 60:
		l.add_theme_color_override("font_outline_color", NAVY_DEEP)
		l.add_theme_constant_override("outline_size", 12)
		l.add_theme_color_override("font_shadow_color", RED)
		l.add_theme_constant_override("shadow_offset_x", 4)
		l.add_theme_constant_override("shadow_offset_y", 5)
	return l
