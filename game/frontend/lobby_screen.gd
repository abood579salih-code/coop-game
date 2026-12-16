class_name LobbyScreen
extends Control
## Crew lobby: four player slots (colour, name, ready state, host crown), a READY toggle for guests and a START button for
## the host that lights up when everyone is ready. Pure view: feed it with set_roster(), listen to the three signals.
##
## Slot dictionary: {id:int, name:String, color_index:int, ready:bool, is_host:bool, is_local:bool}. Fewer than 4 slots
## are fine: the rest show "Waiting for a hero...". Works with 1 player (solo / offline: the host is the crew).

signal start_pressed
signal ready_toggled(on: bool)
signal leave_pressed

const NAVY_DEEP: Color = Color("070d24")
const CARD_FILL: Color = Color("14234f")
const GOLD: Color = Color("f5b800")
const RED: Color = Color("e63946")
const CREAM: Color = Color("fff4d6")
const GREEN: Color = Color("52d68a")
const MAX_SLOTS: int = 4
const ICON_DIR: String = "res://ui_theme/icons/"

var slots: Array = []
var is_host: bool = true
var level_id: String = ""
var info_text: String = ""

var _cards_row: HBoxContainer
var _count: Label
var _info: Label
var _level: Label
var _hint: Label
var _start: Button
var _ready_btn: Button
var _known: Dictionary = {}
var _my_ready: bool = false
var _t: float = 0.0


func _ready() -> void:
	theme = load(ScreenKit.THEME_PATH) as Theme
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(FeBackdrop.new(0.3))
	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 70)
	margin.add_theme_constant_override("margin_top", 44)
	margin.add_theme_constant_override("margin_bottom", 40)
	add_child(margin)
	var col: VBoxContainer = VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	margin.add_child(col)
	# header
	var head: HBoxContainer = HBoxContainer.new()
	var title: Label = _text("THE CREW", 76, CREAM, true)
	head.add_child(title)
	_count = _text("1/4", 76, GOLD, true)
	_count.name = "Count"
	head.add_child(_count)
	col.add_child(head)
	var sub: HBoxContainer = HBoxContainer.new()
	sub.add_theme_constant_override("separation", 18)
	_level = _text("", 32, GOLD, true)
	_level.name = "Level"
	sub.add_child(_level)
	_info = _text("", 22, Color(CREAM, 0.9), false)
	_info.name = "Info"
	_info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sub.add_child(_info)
	col.add_child(sub)
	# cards
	var mid: CenterContainer = CenterContainer.new()
	mid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(mid)
	_cards_row = HBoxContainer.new()
	_cards_row.name = "Cards"
	_cards_row.add_theme_constant_override("separation", 22)
	mid.add_child(_cards_row)
	_hint = _text("", 22, Color(CREAM, 0.8), false)
	_hint.name = "Hint"
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_hint)
	# buttons
	var bar: HBoxContainer = HBoxContainer.new()
	bar.add_theme_constant_override("separation", 16)
	var leave: Button = _button("LEAVE", &"GhostButton")
	leave.name = "LeaveButton"
	leave.pressed.connect(func() -> void: leave_pressed.emit())
	bar.add_child(leave)
	var sp: Control = Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(sp)
	_ready_btn = _button("I'M READY", &"")
	_ready_btn.name = "ReadyButton"
	_ready_btn.toggle_mode = true
	_ready_btn.toggled.connect(func(on: bool) -> void:
		_my_ready = on
		_ready_btn.text = "NOT READY" if on else "I'M READY"
		ready_toggled.emit(on))
	bar.add_child(_ready_btn)
	_start = _button("START THE HEIST", &"")
	_start.name = "StartButton"
	_start.custom_minimum_size = Vector2(420, 64)
	var off: StyleBoxFlat = StyleBoxFlat.new()
	off.bg_color = Color("1c2c5e")
	off.set_corner_radius_all(10)
	off.set_border_width_all(3)
	off.border_color = Color(CREAM, 0.3)
	_start.add_theme_stylebox_override("disabled", off)
	_start.add_theme_color_override("font_disabled_color", Color(CREAM, 0.75))
	_start.pressed.connect(func() -> void: start_pressed.emit())
	bar.add_child(_start)
	col.add_child(bar)
	_refresh()


func _process(delta: float) -> void:
	_t += delta
	if _start != null and not _start.disabled:
		var s: float = 1.0 + 0.025 * sin(_t * 5.0)
		_start.pivot_offset = _start.size * 0.5
		_start.scale = Vector2(s, s)
	elif _start != null:
		_start.scale = Vector2.ONE


## Replace the roster. `host` says whether the local player is the host (shows START instead of READY).
func set_roster(new_slots: Array, host: bool = true) -> void:
	slots = new_slots
	is_host = host
	if is_inside_tree() and _cards_row != null:
		_refresh()


func set_level(id: String) -> void:
	level_id = id
	if _level != null:
		_level.text = FeLevels.title(id).to_upper()


func set_info(text: String) -> void:
	info_text = text
	if _info != null:
		_info.text = text


func ready_count() -> int:
	var n: int = 0
	for s: Dictionary in slots:
		if bool(s.get("ready", false)) or bool(s.get("is_host", false)):
			n += 1
	return n


func can_start() -> bool:
	return is_host and not slots.is_empty() and ready_count() == slots.size()


func _refresh() -> void:
	for c: Node in _cards_row.get_children():
		c.queue_free()
		_cards_row.remove_child(c)
	var seen: Dictionary = {}
	for i: int in MAX_SLOTS:
		var data: Dictionary = slots[i] if i < slots.size() else {}
		var card: Control = _card(i, data)
		_cards_row.add_child(card)
		if not data.is_empty():
			var key: Variant = data.get("id", i)
			seen[key] = true
			if not _known.has(key):
				_pop(card)
	_known = seen
	_count.text = " %d/%d" % [slots.size(), MAX_SLOTS]
	_level.text = FeLevels.title(level_id).to_upper() if level_id != "" else ""
	_info.text = info_text
	var rc: int = ready_count()
	_start.visible = is_host
	_ready_btn.visible = not is_host
	if is_host:
		_start.disabled = not can_start()
		_start.text = "START THE HEIST" if can_start() else "WAITING... %d/%d READY" % [rc, maxi(slots.size(), 1)]
		_hint.text = "Solo is fine. Friends can still join before you start." if slots.size() <= 1 else ("Everyone is ready. Cue the music!" if can_start() else "Waiting for the crew to get ready.")
	else:
		_hint.text = "Waiting for the host to start the heist."
		for s: Dictionary in slots:
			if bool(s.get("is_local", false)) and _ready_btn.button_pressed != bool(s.get("ready", false)):
				_ready_btn.set_pressed_no_signal(bool(s.get("ready", false)))
				_ready_btn.text = "NOT READY" if bool(s.get("ready", false)) else "I'M READY"


func _pop(card: Control) -> void:
	card.pivot_offset = Vector2(125, 190)
	card.scale = Vector2(0.6, 0.6)
	card.modulate.a = 0.0
	var tw: Tween = create_tween().set_parallel(true)
	tw.tween_property(card, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(card, "modulate:a", 1.0, 0.1)


func _card(i: int, d: Dictionary) -> Control:
	var filled: bool = not d.is_empty()
	var tint: Color = RunSummary.color_of({"color": int(d.get("color_index", i))}, i) if filled else Color("5b6a99")
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "Slot%d" % (i + 1)
	panel.custom_minimum_size = Vector2(250, 380)
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = CARD_FILL if filled else Color(CARD_FILL, 0.55)
	sb.set_border_width_all(5 if filled else 3)
	sb.border_color = tint
	sb.set_corner_radius_all(18)
	sb.shadow_color = Color(NAVY_DEEP, 0.8 if filled else 0.4)
	sb.shadow_size = 1
	sb.shadow_offset = Vector2(7, 8)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 10
	sb.content_margin_bottom = 12
	panel.add_theme_stylebox_override("panel", sb)
	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	panel.add_child(v)
	var top: HBoxContainer = HBoxContainer.new()
	var tag: Label = _text("P%d" % (i + 1), 34, tint, true)
	top.add_child(tag)
	var fill: Control = Control.new()
	fill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(fill)
	if filled and bool(d.get("is_host", false)):
		top.add_child(_icon("host_crown.svg", 34))
	elif filled and bool(d.get("is_local", false)):
		top.add_child(_text("YOU", 24, CREAM, true))
	v.add_child(top)
	var portrait: HeroPortrait = HeroPortrait.new()
	portrait.slot = i
	portrait.tint = tint
	portrait.present = filled
	portrait.custom_minimum_size = Vector2(0, 190)
	portrait.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(portrait)
	var nm: Label = _text(String(d.get("name", "Waiting for a hero...")) if filled else "WAITING FOR\nA HERO...", 40 if filled else 26, CREAM if filled else Color(CREAM, 0.45), true)
	nm.name = "Name"
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nm.autowrap_mode = TextServer.AUTOWRAP_OFF
	nm.clip_text = true
	v.add_child(nm)
	var st: HBoxContainer = HBoxContainer.new()
	st.alignment = BoxContainer.ALIGNMENT_CENTER
	st.add_theme_constant_override("separation", 8)
	if filled:
		var rdy: bool = bool(d.get("ready", false)) or bool(d.get("is_host", false))
		st.add_child(_icon("ready_check.svg" if rdy else "not_ready.svg", 30))
		var sl: Label = _text("READY!" if rdy else "Picking a cape...", 28 if rdy else 20, GREEN if rdy else Color(CREAM, 0.7), rdy)
		sl.name = "Status"
		st.add_child(sl)
	else:
		st.custom_minimum_size = Vector2(0, 34)
	v.add_child(st)
	return panel


func _icon(file: String, px: int) -> TextureRect:
	var r: TextureRect = TextureRect.new()
	r.texture = load(ICON_DIR + file) as Texture2D
	r.custom_minimum_size = Vector2(px, px)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return r


func _button(text: String, variation: StringName) -> Button:
	var b: Button = Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(220, 64)
	if variation != &"":
		b.theme_type_variation = variation
	b.add_theme_font_override("font", ScreenKit.bangers())
	b.add_theme_font_size_override("font_size", 34)
	b.mouse_entered.connect(func() -> void: _sfx(&"ui_hover", -10.0))
	b.pressed.connect(func() -> void: _sfx(&"ui_click", 0.0))
	return b


func _sfx(id: StringName, vol: float) -> void:
	Sfx.play(id, vol)


func _text(t: String, px: int, col: Color, display: bool) -> Label:
	var l: Label = Label.new()
	l.text = t
	l.add_theme_font_override("font", ScreenKit.bangers() if display else ScreenKit.nunito(800))
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", col)
	if display and px >= 30:
		l.add_theme_color_override("font_outline_color", NAVY_DEEP)
		l.add_theme_constant_override("outline_size", 8 if px < 60 else 12)
		if px >= 60:
			l.add_theme_color_override("font_shadow_color", RED)
			l.add_theme_constant_override("shadow_offset_x", 3)
			l.add_theme_constant_override("shadow_offset_y", 4)
	return l


## A caped hero in the player's colour (flat comic shapes, bobbing). Empty slots draw a dim question-mark ghost.
class HeroPortrait extends Control:
	var slot: int = 0
	var tint: Color = Color.WHITE
	var present: bool = true
	var _t: float = 0.0

	func _ready() -> void:
		_t = float(slot) * 0.7
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var ink: Color = Color("070d24")
		var u: float = minf(size.x / 175.0, (size.y - 10.0) / 160.0)
		var cx: float = size.x * 0.5
		var base: float = size.y - 4.0
		var bob: float = (sin(_t * 2.6) * 3.0 * u) if present else 0.0
		var a: float = 1.0 if present else 0.35
		var body_col: Color = tint if present else Color("5b6a99")
		var dark: Color = body_col.darkened(0.45)
		var wide: float = [1.15, 0.95, 0.9, 1.0][slot % 4]
		var tall: float = [0.95, 1.0, 1.08, 0.98][slot % 4]
		var flutter: float = sin(_t * 3.1) * 6.0 * u
		# cape
		var sh_y: float = base - 96.0 * u * tall + bob
		var cape: PackedVector2Array = PackedVector2Array([
			Vector2(cx - 34.0 * u * wide, sh_y), Vector2(cx + 34.0 * u * wide, sh_y),
			Vector2(cx + 62.0 * u * wide + flutter, base - 6.0 * u), Vector2(cx - 62.0 * u * wide - flutter, base - 6.0 * u)])
		_poly(cape, Color(dark, a), Color(ink, a))
		# legs
		for sx: float in [-1.0, 1.0]:
			var leg: Rect2 = Rect2(cx + sx * 18.0 * u * wide - 11.0 * u, base - 44.0 * u * tall, 22.0 * u, 42.0 * u * tall)
			draw_rect(leg, Color(ink.lightened(0.12), a))
			draw_rect(Rect2(leg.position.x - 2.0 * u, base - 8.0 * u, leg.size.x + 6.0 * u * sx, 8.0 * u), Color(ink, a))
		# torso
		var t0: Vector2 = Vector2(cx - 30.0 * u * wide, sh_y)
		var torso: PackedVector2Array = PackedVector2Array([
			t0, t0 + Vector2(60.0 * u * wide, 0), t0 + Vector2(52.0 * u * wide, 56.0 * u * tall), t0 + Vector2(8.0 * u * wide, 56.0 * u * tall)])
		_poly(torso, Color(body_col, a), Color(ink, a))
		# belt + emblem
		draw_rect(Rect2(cx - 24.0 * u * wide, sh_y + 46.0 * u * tall, 48.0 * u * wide, 7.0 * u), Color(GOLD, a))
		if present:
			_star(Vector2(cx, sh_y + 22.0 * u), 9.0 * u, Color(GOLD, a))
		# arms
		var arm_l: PackedVector2Array = PackedVector2Array([t0 + Vector2(-2.0 * u, 2.0 * u), t0 + Vector2(-16.0 * u * wide, 12.0 * u), t0 + Vector2(-14.0 * u * wide, 50.0 * u), t0 + Vector2(-2.0 * u, 46.0 * u)])
		_poly(arm_l, Color(body_col.lightened(0.05), a), Color(ink, a))
		var raise: float = 1.0 if slot % 4 == 3 else 0.0
		var rx: float = cx + 30.0 * u * wide
		var arm_r: PackedVector2Array = PackedVector2Array([Vector2(rx - 2.0 * u, sh_y + 2.0 * u), Vector2(rx + 16.0 * u, sh_y + 12.0 * u - 40.0 * u * raise), Vector2(rx + 14.0 * u, sh_y + 50.0 * u - 70.0 * u * raise), Vector2(rx - 4.0 * u, sh_y + 46.0 * u)])
		_poly(arm_r, Color(body_col.lightened(0.05), a), Color(ink, a))
		# head
		var hc: Vector2 = Vector2(cx, sh_y - 24.0 * u)
		draw_circle(hc, 26.0 * u, Color(ink, a))
		draw_circle(hc, 23.0 * u, Color(Color("f0c8a0") if present else Color("5b6a99"), a))
		if present:
			# hair/hood variety
			match slot % 4:
				0: draw_arc(hc, 24.0 * u, PI * 1.05, PI * 1.95, 14, ink, 7.0 * u)
				1:
					for k: int in 5:
						var ang: float = PI * (1.1 + 0.2 * float(k))
						draw_line(hc + Vector2(cos(ang), sin(ang)) * 22.0 * u, hc + Vector2(cos(ang), sin(ang)) * 36.0 * u, ink, 6.0 * u)
				2: draw_rect(Rect2(hc.x - 24.0 * u, hc.y - 26.0 * u, 48.0 * u, 12.0 * u), Color(CREAM_HAIR, a))
				3: draw_circle(hc + Vector2(0, -16.0 * u), 15.0 * u, Color(ink, a))
			# mask band + eyes
			draw_rect(Rect2(hc.x - 25.0 * u, hc.y - 9.0 * u, 50.0 * u, 15.0 * u), Color(body_col.darkened(0.2), a))
			draw_rect(Rect2(hc.x - 25.0 * u, hc.y - 9.0 * u, 50.0 * u, 15.0 * u), ink, false, 2.0 * u)
			for sx: float in [-1.0, 1.0]:
				var e: Vector2 = hc + Vector2(sx * 10.0 * u, -2.0 * u)
				draw_circle(e, 5.5 * u, Color.WHITE)
				draw_circle(e + Vector2(sx * -0.5 * u + sin(_t) * 1.2 * u, 0.5 * u), 2.4 * u, ink)
			draw_arc(hc + Vector2(0, 10.0 * u), 7.0 * u, 0.2, PI - 0.2, 8, ink, 2.5 * u)
		else:
			var f: Font = ThemeDB.fallback_font
			draw_string(f, Vector2(cx - 12.0 * u, hc.y + 12.0 * u), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, int(38.0 * u), Color(1, 1, 1, 0.6))

	const GOLD: Color = Color("f5b800")
	const CREAM_HAIR: Color = Color("e8e2d4")

	func _poly(pts: PackedVector2Array, fill: Color, line: Color) -> void:
		draw_colored_polygon(pts, fill)
		var closed: PackedVector2Array = pts.duplicate()
		closed.append(pts[0])
		draw_polyline(closed, line, 3.0, true)

	func _star(c: Vector2, r: float, col: Color) -> void:
		var pts: PackedVector2Array = PackedVector2Array()
		for k: int in 10:
			var rr: float = r if k % 2 == 0 else r * 0.45
			var ang: float = -PI * 0.5 + TAU * float(k) / 10.0
			pts.append(c + Vector2(cos(ang), sin(ang)) * rr)
		draw_colored_polygon(pts, col)
