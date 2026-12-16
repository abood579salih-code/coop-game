class_name PhoneBoothUI
extends CanvasLayer
## The Phone Booth screen: three perk cards (keys 1/2/3 or click), a power tune-up panel, teammates' locked-in ticks and a
## countdown ring. Purely a view: every action goes through PhoneBoothSession.request_*; it never applies results.
## Usage: var ui := PhoneBoothUI.new(); add_child(ui); ui.bind(session)   (shows itself when the session opens, hides when it closes)

const THEME: Theme = preload("res://ui_theme/capers_theme.tres")
const BANGERS: Font = preload("res://ui_theme/fonts/Bangers-Regular.ttf")
const NAVY: Color = Color("0f1a3a")
const NAVY_LIGHT: Color = Color("1b2b5e")
const GOLD: Color = Color("f5b800")
const RED: Color = Color("e63946")
const CREAM: Color = Color("fff4d6")
const GREEN: Color = Color("3ddc84")
const RARITY_COLORS: Dictionary = {"common": Color("b9c6e4"), "rare": Color("3fa9f5"), "legendary": Color("f5b800")}
const RARITY_LABELS: Dictionary = {"common": "COMMON", "rare": "RARE", "legendary": "LEGENDARY!"}
const CARD_SIZE: Vector2 = Vector2(236.0, 420.0)

## Optional name/colour overrides {peer_id: {name, color_index}}; otherwise the Net registry, otherwise "Player N".
var player_info: Dictionary = {}

var session: PhoneBoothSession
var _root: Control
var _cards: Array[PanelContainer] = []
var _card_parts: Array[Dictionary] = []
var _ring: Control
var _ring_label: Label
var _power_box: VBoxContainer
var _power_rows: Dictionary = {} ## power_id -> {level_pips, up, curse, note}
var _mates_box: HBoxContainer
var _juice_label: Label
var _lock_button: Button
var _status: Label
var _built: bool = false


func _ready() -> void:
	layer = 85
	_ensure_built()
	_root.visible = false


func bind(s: PhoneBoothSession) -> void:
	session = s
	s.opened.connect(_on_opened)
	s.state_changed.connect(_refresh)
	s.closed.connect(_on_closed)
	if s.is_open:
		_on_opened()


func _ensure_built() -> void:
	if not _built:
		_built = true
		_build()


func _on_opened() -> void:
	_ensure_built()
	_root.visible = true
	_rebuild_for_session()
	_refresh()
	Sfx.play(&"ui_open", -2.0)


func _on_closed(_results: Array) -> void:
	Sfx.play(&"ui_confirm", -2.0, 1.15)
	var tw: Tween = create_tween()
	tw.tween_property(_root, "modulate:a", 0.0, 0.35)
	tw.tween_callback(func() -> void:
		_root.visible = false
		_root.modulate.a = 1.0)


func _process(_delta: float) -> void:
	if session != null and session.is_open and _root.visible:
		var t: float = session.time_left
		_ring_label.text = str(ceili(t))
		_ring_label.add_theme_color_override("font_color", RED if t <= 5.0 else CREAM)
		_ring.queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if session == null or not session.is_open or not _root.visible:
		return
	var k: InputEventKey = event as InputEventKey
	if k == null or not k.pressed or k.echo:
		return
	var me: Dictionary = session.state_of(session.local_peer())
	if me.is_empty() or bool(me["locked"]):
		return
	match k.keycode:
		KEY_1, KEY_KP_1: _pick(0)
		KEY_2, KEY_KP_2: _pick(1)
		KEY_3, KEY_KP_3: _pick(2)
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE: _lock()
		_: return
	get_viewport().set_input_as_handled()


func _pick(i: int) -> void:
	if session != null and i < (session.offers.get(session.local_peer(), []) as Array).size():
		Sfx.play(&"ui_click", -2.0, 1.0 + 0.1 * i)
		session.request_pick(i)


func _lock() -> void:
	if session == null:
		return
	if int(session.state_of(session.local_peer()).get("pick", -1)) < 0 and not (session.offers.get(session.local_peer(), []) as Array).is_empty():
		_status.text = "Pick a card first, hero!"
		return
	Sfx.play(&"ui_confirm", -2.0)
	session.request_confirm()


# --- view update ---------------------------------------------------------------

func _rebuild_for_session() -> void:
	var me: int = session.local_peer()
	var hand: Array = session.offers.get(me, []) as Array
	for i: int in 3:
		_cards[i].visible = i < hand.size()
		if i < hand.size():
			var perk: Dictionary = session.perk(String(hand[i]))
			var rar: String = String(perk.get("rarity", "common"))
			var parts: Dictionary = _card_parts[i]
			(parts["rarity"] as Label).text = RARITY_LABELS.get(rar, rar.to_upper())
			(parts["rarity"] as Label).add_theme_color_override("font_color", RARITY_COLORS.get(rar, CREAM))
			(parts["name"] as Label).text = String(perk.get("name", "???"))
			(parts["effect"] as Label).text = String(perk.get("effect", ""))
			parts["rar"] = rar
	_status.text = "Nothing left to offer. The booth shrugs." if hand.is_empty() else ""
	# power rows
	for c: Node in _power_box.get_children():
		c.queue_free()
	_power_rows.clear()
	var levels: Dictionary = session.state_of(me).get("levels", {}) as Dictionary
	var ids: Array = levels.keys()
	ids.sort()
	if ids.is_empty():
		var none: Label = _small("No powers yet. Go find a Power Pedestal!", 20)
		_power_box.add_child(none)
	for pid: Variant in ids:
		_power_box.add_child(_make_power_row(String(pid)))
	_rebuild_mates()


func _rebuild_mates() -> void:
	for c: Node in _mates_box.get_children():
		c.queue_free()
	for peer: Variant in session.peers():
		var chip: PanelContainer = PanelContainer.new()
		chip.name = "Mate%d" % int(peer)
		var cs: StyleBoxFlat = StyleBoxFlat.new()
		cs.bg_color = NAVY_LIGHT
		cs.border_color = _player_color(int(peer))
		cs.set_border_width_all(3)
		cs.set_corner_radius_all(14)
		cs.content_margin_left = 12
		cs.content_margin_right = 12
		cs.content_margin_top = 6
		cs.content_margin_bottom = 6
		chip.add_theme_stylebox_override("panel", cs)
		var h: HBoxContainer = HBoxContainer.new()
		h.add_theme_constant_override("separation", 6)
		chip.add_child(h)
		var dot: ColorRect = ColorRect.new()
		dot.custom_minimum_size = Vector2(14, 14)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		dot.color = _player_color(int(peer))
		h.add_child(dot)
		var nm: Label = _label(_player_name(int(peer)) + (" (you)" if int(peer) == session.local_peer() else ""), 19, CREAM, false)
		h.add_child(nm)
		var tick: Label = _label("zzz", 26, GOLD, true)
		tick.name = "Tick"
		tick.custom_minimum_size = Vector2(38, 0)
		tick.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		h.add_child(tick)
		if int(peer) != session.local_peer():
			var sw: Button = Button.new()
			sw.name = "Swap"
			sw.text = "SWAP POWERS"
			sw.focus_mode = Control.FOCUS_NONE
			sw.add_theme_font_size_override("font_size", 16)
			sw.tooltip_text = "Both of you press SWAP to trade powers (levels and curses go with them)"
			sw.pressed.connect(func() -> void: _toggle_swap(int(peer)))
			h.add_child(sw)
		_mates_box.add_child(chip)


func _toggle_swap(peer: int) -> void:
	var me: int = session.local_peer()
	if bool(session.state_of(me)["locked"]):
		return
	session.request_swap(0 if int(session.state_of(me).get("swap", 0)) == peer else peer)


func _refresh() -> void:
	if session == null or not _built or not session.is_open and session.get_results().is_empty() and session.states.is_empty():
		return
	var me: int = session.local_peer()
	var st: Dictionary = session.state_of(me)
	if st.is_empty():
		return
	var picked: int = int(st["pick"])
	var locked: bool = bool(st["locked"])
	for i: int in _cards.size():
		_style_card(i, picked == i, locked, picked >= 0 and picked != i)
	_juice_label.text = "JUICE  %d" % int(st["juice"])
	_lock_button.disabled = locked
	_lock_button.text = "LOCKED IN!" if locked else "LOCK IT IN [Enter]"
	if locked:
		_status.text = "Waiting for the slowpokes..."
	elif picked >= 0:
		_status.text = ""
	for peer: Variant in session.peers():
		var chip: Node = _mates_box.get_node_or_null("Mate%d" % int(peer))
		if chip == null:
			continue
		var ok: bool = bool(session.state_of(int(peer))["locked"])
		var tick: Label = chip.find_child("Tick", true, false) as Label
		tick.text = "OK" if ok else "zzz"
		tick.add_theme_color_override("font_color", GREEN if ok else GOLD.darkened(0.2))
		var sw: Button = chip.find_child("Swap", true, false) as Button
		if sw != null:
			var mine: bool = int(st.get("swap", 0)) == int(peer)
			var theirs: bool = int(session.state_of(int(peer)).get("swap", 0)) == me
			sw.text = "SWAP: DEAL!" if mine and theirs else ("SWAP: waiting" if mine else ("SWAP: they ask" if theirs else "SWAP POWERS"))
			sw.disabled = locked
	_refresh_powers(st, locked)


func _refresh_powers(st: Dictionary, locked: bool) -> void:
	var levels: Dictionary = st["levels"] as Dictionary
	var cursed: Array = st["cursed"] as Array
	var juice: int = int(st["juice"])
	for pid: Variant in _power_rows:
		var row: Dictionary = _power_rows[pid] as Dictionary
		var lv: int = int(levels.get(pid, 1))
		var base: int = int((st["base_levels"] as Dictionary).get(pid, 1))
		(row["pips"] as Label).text = _pips(lv)
		var up: Button = row["up"] as Button
		var nxt_cost: int = BoothData.level_cost(session.power(String(pid)), lv + 1)
		if lv >= BoothData.MAX_LEVEL:
			up.text = "MAXED OUT"
			up.disabled = true
		else:
			up.text = "LEVEL %d  -%d" % [lv + 1, nxt_cost]
			up.disabled = locked or juice < nxt_cost
		var is_cursed: bool = cursed.has(pid)
		var cb: Button = row["curse"] as Button
		cb.text = "UNCURSE +%d" % BoothData.CURSED_COST if is_cursed else "CURSE  -%d" % BoothData.CURSED_COST
		cb.disabled = locked or (not is_cursed and (juice < BoothData.CURSED_COST or cursed.size() >= BoothData.MAX_CURSED))
		var undo: Button = row["undo"] as Button
		undo.visible = lv > base
		undo.disabled = locked
		var power: Dictionary = session.power(String(pid))
		var note: Label = row["note"] as Label
		if is_cursed:
			var cv: Dictionary = BoothData.cursed(power)
			note.text = "%s: %s" % [cv.get("name", "Cursed"), cv.get("drawback", "")]
			note.add_theme_color_override("font_color", RED.lightened(0.35))
		elif lv < BoothData.MAX_LEVEL:
			note.text = "Next: %s. %s" % [BoothData.level_name(power, lv + 1), BoothData.level_effect(power, lv + 1)]
			note.add_theme_color_override("font_color", CREAM.darkened(0.15))
		else:
			note.text = "%s. %s" % [BoothData.level_name(power, lv), BoothData.level_effect(power, lv)]
			note.add_theme_color_override("font_color", CREAM.darkened(0.15))


func _pips(level: int) -> String:
	return "LV %d/%d" % [level, BoothData.MAX_LEVEL]


func _style_card(i: int, chosen: bool, locked: bool, dimmed: bool) -> void:
	var rar: String = String(_card_parts[i].get("rar", "common"))
	var col: Color = RARITY_COLORS.get(rar, CREAM) as Color
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = NAVY_LIGHT.lightened(0.08) if chosen else NAVY_LIGHT
	sb.border_color = col
	sb.set_border_width_all(10 if chosen else 5)
	sb.set_corner_radius_all(20)
	sb.shadow_color = Color(col, 0.55) if chosen else Color(0, 0, 0, 0.5)
	sb.shadow_size = 22 if chosen else 10
	sb.shadow_offset = Vector2(0, 0) if chosen else Vector2(6, 8)
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 14
	sb.content_margin_bottom = 14
	_cards[i].add_theme_stylebox_override("panel", sb)
	_cards[i].modulate = Color(1, 1, 1, 0.55) if (dimmed and locked) else Color.WHITE
	_cards[i].mouse_default_cursor_shape = Control.CURSOR_ARROW if locked else Control.CURSOR_POINTING_HAND
	(_card_parts[i]["badge"] as Label).text = "TAKEN!" if chosen else ""


# --- build ---------------------------------------------------------------------

func _label(text: String, size_px: int, color: Color, bangers: bool) -> Label:
	var l: Label = Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size_px)
	l.add_theme_color_override("font_color", color)
	if bangers:
		l.add_theme_font_override("font", BANGERS)
	return l


func _small(text: String, size_px: int) -> Label:
	var l: Label = _label(text, size_px, CREAM.darkened(0.15), false)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


func _build() -> void:
	_root = Control.new()
	_root.theme = THEME
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)
	var dim: ColorRect = ColorRect.new()
	dim.color = Color(NAVY, 0.93)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)
	var stripes: Control = _Stripes.new()
	stripes.set_anchors_preset(Control.PRESET_FULL_RECT)
	stripes.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(stripes)

	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 44)
	margin.add_theme_constant_override("margin_top", 26)
	margin.add_theme_constant_override("margin_bottom", 26)
	_root.add_child(margin)
	var col: VBoxContainer = VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	margin.add_child(col)

	# header
	var head: HBoxContainer = HBoxContainer.new()
	col.add_child(head)
	var titles: VBoxContainer = VBoxContainer.new()
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titles.add_theme_constant_override("separation", -4)
	head.add_child(titles)
	var title: Label = _label("THE PHONE BOOTH", 72, GOLD, true)
	title.add_theme_color_override("font_outline_color", RED)
	title.add_theme_constant_override("outline_size", 14)
	titles.add_child(title)
	var sub: Label = _small("Bigger on the inside. Take one perk, tune your powers, and please don't touch the cord.", 22)
	sub.add_theme_color_override("font_color", CREAM)
	titles.add_child(sub)
	var ring_box: Control = Control.new()
	ring_box.custom_minimum_size = Vector2(104, 104)
	head.add_child(ring_box)
	_ring = _Ring.new()
	_ring.set("owner_ui", self)
	_ring.set_anchors_preset(Control.PRESET_FULL_RECT)
	ring_box.add_child(_ring)
	_ring_label = _label("20", 52, CREAM, true)
	_ring_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ring_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ring_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	ring_box.add_child(_ring_label)

	# middle
	var mid: HBoxContainer = HBoxContainer.new()
	mid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid.add_theme_constant_override("separation", 22)
	col.add_child(mid)
	var cards: HBoxContainer = HBoxContainer.new()
	cards.add_theme_constant_override("separation", 18)
	cards.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	mid.add_child(cards)
	for i: int in 3:
		cards.add_child(_make_card(i))
	var side_panel: PanelContainer = PanelContainer.new()
	side_panel.custom_minimum_size = Vector2(400, 0)
	side_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid.add_child(side_panel)
	var sv: VBoxContainer = VBoxContainer.new()
	sv.add_theme_constant_override("separation", 10)
	side_panel.add_child(sv)
	sv.add_child(_label("POWER TUNE-UP", 32, GOLD, true))
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sv.add_child(scroll)
	_power_box = VBoxContainer.new()
	_power_box.add_theme_constant_override("separation", 10)
	_power_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_power_box)

	# footer
	_status = _label("", 22, GOLD, false)
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.custom_minimum_size = Vector2(0, 28)
	col.add_child(_status)
	var foot: HBoxContainer = HBoxContainer.new()
	foot.add_theme_constant_override("separation", 14)
	col.add_child(foot)
	_mates_box = HBoxContainer.new()
	_mates_box.add_theme_constant_override("separation", 8)
	_mates_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(_mates_box)
	_juice_label = _label("JUICE  0", 40, GREEN, true)
	_juice_label.add_theme_color_override("font_outline_color", NAVY)
	_juice_label.add_theme_constant_override("outline_size", 8)
	foot.add_child(_juice_label)
	_lock_button = Button.new()
	_lock_button.text = "LOCK IT IN [Enter]"
	_lock_button.custom_minimum_size = Vector2(250, 60)
	_lock_button.pressed.connect(_lock)
	foot.add_child(_lock_button)


func _make_card(i: int) -> PanelContainer:
	var card: PanelContainer = PanelContainer.new()
	card.custom_minimum_size = CARD_SIZE
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.gui_input.connect(func(ev: InputEvent) -> void:
		var m: InputEventMouseButton = ev as InputEventMouseButton
		if m != null and m.pressed and m.button_index == MOUSE_BUTTON_LEFT and session != null:
			if not bool(session.state_of(session.local_peer()).get("locked", true)):
				_pick(i))
	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(v)
	var top: HBoxContainer = HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(top)
	var key: Label = _label(str(i + 1), 34, NAVY, true)
	key.custom_minimum_size = Vector2(44, 44)
	key.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	key.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var kp: PanelContainer = PanelContainer.new()
	kp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ks: StyleBoxFlat = StyleBoxFlat.new()
	ks.bg_color = CREAM
	ks.set_corner_radius_all(10)
	ks.set_content_margin_all(0)
	kp.add_theme_stylebox_override("panel", ks)
	kp.add_child(key)
	top.add_child(kp)
	var rar: Label = _label("COMMON", 26, CREAM, true)
	rar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rar.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	top.add_child(rar)
	var nm: Label = _label("", 36, CREAM, true)
	nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nm.custom_minimum_size = Vector2(0, 88)
	nm.add_theme_color_override("font_outline_color", NAVY)
	nm.add_theme_constant_override("outline_size", 6)
	v.add_child(nm)
	var sep: HSeparator = HSeparator.new()
	v.add_child(sep)
	var eff: Label = _label("", 26, CREAM.darkened(0.08), false)
	eff.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	eff.size_flags_vertical = Control.SIZE_EXPAND_FILL
	eff.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(eff)
	var badge: Label = _label("", 34, GOLD, true)
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge.custom_minimum_size = Vector2(0, 40)
	v.add_child(badge)
	_cards.append(card)
	_card_parts.append({"rarity": rar, "name": nm, "effect": eff, "badge": badge, "rar": "common"})
	return card


func _make_power_row(power_id: String) -> Control:
	var power: Dictionary = session.power(power_id)
	var panel: PanelContainer = PanelContainer.new()
	var ps: StyleBoxFlat = StyleBoxFlat.new()
	ps.bg_color = NAVY_LIGHT
	ps.border_color = Color("2f4392")
	ps.set_border_width_all(3)
	ps.set_corner_radius_all(14)
	ps.set_content_margin_all(8)
	panel.add_theme_stylebox_override("panel", ps)
	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	panel.add_child(v)
	var top: HBoxContainer = HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	v.add_child(top)
	var icon_path: String = "res://ui_theme/icons/power_%s.svg" % power_id
	if ResourceLoader.exists(icon_path):
		var tr: TextureRect = TextureRect.new()
		tr.texture = load(icon_path) as Texture2D
		tr.custom_minimum_size = Vector2(40, 40)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		top.add_child(tr)
	var nm: Label = _label(String(power.get("display_name", power_id)).to_upper(), 32, CREAM, true)
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(nm)
	var pips: Label = _label("", 30, GOLD, true)
	top.add_child(pips)
	var btns: HBoxContainer = HBoxContainer.new()
	btns.add_theme_constant_override("separation", 8)
	v.add_child(btns)
	var up: Button = Button.new()
	up.theme_type_variation = &"SmallButton"
	up.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	up.pressed.connect(func() -> void: session.request_level_power(power_id); Sfx.play(&"power_ready", -4.0))
	btns.add_child(up)
	var undo: Button = Button.new()
	undo.theme_type_variation = &"SmallButton"
	undo.text = "UNDO"
	undo.pressed.connect(func() -> void: session.request_unlevel_power(power_id))
	btns.add_child(undo)
	var curse: Button = Button.new()
	curse.theme_type_variation = &"DangerButton"
	curse.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	curse.pressed.connect(func() -> void:
		var cur: Array = session.state_of(session.local_peer())["cursed"] as Array
		if cur.has(power_id):
			session.request_drop_cursed(power_id)
		else:
			session.request_take_cursed(power_id)
			Sfx.play(&"fusion_fail", -6.0))
	btns.add_child(curse)
	var note: Label = _small("", 16)
	note.custom_minimum_size = Vector2(0, 36)
	note.max_lines_visible = 2
	note.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	v.add_child(note)
	_power_rows[power_id] = {"pips": pips, "up": up, "undo": undo, "curse": curse, "note": note}
	return panel


func _player_name(peer: int) -> String:
	if player_info.has(peer):
		return String((player_info[peer] as Dictionary).get("name", "?"))
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var net: Node = tree.root.get_node_or_null("Net") if tree != null else null
	if net != null and bool(net.get("is_online")):
		return String(net.call("get_player_name", peer))
	return "Player %d" % peer


func _player_color(peer: int) -> Color:
	var idx: int = int((player_info.get(peer, {}) as Dictionary).get("color_index", peer - 1))
	return Mats.PALETTE[Mats.PLAYER_COLORS[posmod(idx, Mats.PLAYER_COLORS.size())]] as Color


## Countdown ring, drawn by the ring control (see _Ring).
func ring_fraction() -> float:
	return 0.0 if session == null or session.duration <= 0.0 else clampf(session.time_left / session.duration, 0.0, 1.0)


class _Ring extends Control:
	var owner_ui: PhoneBoothUI

	func _draw() -> void:
		var c: Vector2 = size * 0.5
		var r: float = minf(size.x, size.y) * 0.5 - 8.0
		draw_circle(c, r + 6.0, Color("0f1a3a"))
		draw_arc(c, r, 0.0, TAU, 48, Color("2b3d78"), 10.0, true)
		var f: float = 1.0 if owner_ui == null else owner_ui.ring_fraction()
		var col: Color = Color("f5b800") if f > 0.25 else Color("e63946")
		if f > 0.0:
			draw_arc(c, r, -PI * 0.5, -PI * 0.5 + TAU * f, 48, col, 10.0, true)


class _Stripes extends Control:
	## Faint diagonal comic stripes behind everything.
	func _draw() -> void:
		var step: float = 70.0
		var x: float = -size.y
		while x < size.x:
			draw_line(Vector2(x, size.y), Vector2(x + size.y, 0.0), Color(1, 1, 1, 0.025), 28.0)
			x += step
