class_name VillainJournalUI
extends CanvasLayer
## The Villain Journal: a comic notebook page toggled with J. One sticker card per trait with its clue checkboxes,
## an "IT'S HIM!" confirm button, an X to rule out, and a CONFIRMED! stamp. Bind it to a JournalState and forget it.
##
## `ui.bind(journal)`; `ui.toggle()` or press `toggle_key`. Opening frees the mouse; closing restores the previous mode.

const BANGERS: Font = preload("res://ui_theme/fonts/Bangers-Regular.ttf")
const THEME: Theme = preload("res://ui_theme/capers_theme.tres")
const NAVY: Color = Color("0f1a3a")
const GOLD: Color = Color("f5b800")
const RED: Color = Color("e63946")
const PAPER: Color = Color("fbf3dc")
const INK: Color = Color("1a2347")
const GREEN: Color = Color("2f9e5b")
const STICKERS: Array[Color] = [Color("ffe27a"), Color("a8dcff"), Color("ffb3b8"), Color("b9f0c4"), Color("ffd0a1"), Color("d9c6ff")]

var toggle_key: Key = KEY_J
var name_of: Callable = Callable() ## optional (peer_id: int) -> String; defaults to Net.get_player_name / "P<id>"

var journal: JournalState
var _root: Control
var _grid: GridContainer
var _status: Label
var _prev_mouse: Input.MouseMode = Input.MOUSE_MODE_VISIBLE


func _init() -> void:
	layer = 20
	visible = false
	_build()


func bind(j: JournalState) -> void:
	if journal != null and journal.changed.is_connected(_refresh):
		journal.changed.disconnect(_refresh)
	journal = j
	if j != null:
		j.changed.connect(_refresh)
	_refresh()


func toggle() -> void:
	set_open(not visible)


func set_open(open: bool) -> void:
	if open == visible:
		return
	visible = open
	if open:
		_prev_mouse = Input.mouse_mode
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		_refresh()
	else:
		Input.mouse_mode = _prev_mouse


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if (event as InputEventKey).keycode == toggle_key or (visible and (event as InputEventKey).keycode == KEY_ESCAPE):
			toggle()
			get_viewport().set_input_as_handled()


# --- build ------------------------------------------------------------------------------------------------------------

func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = THEME
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)
	var dim: ColorRect = ColorRect.new()
	dim.color = Color(0.03, 0.05, 0.12, 0.72)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(dim)

	var page: PanelContainer = PanelContainer.new()
	page.anchor_left = 0.5
	page.anchor_right = 0.5
	page.anchor_top = 0.5
	page.anchor_bottom = 0.5
	page.offset_left = -620
	page.offset_right = 620
	page.offset_top = -352
	page.offset_bottom = 352
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = PAPER
	sb.border_color = NAVY
	sb.set_border_width_all(6)
	sb.set_corner_radius_all(10)
	sb.shadow_color = Color(0, 0, 0, 0.55)
	sb.shadow_size = 14
	sb.shadow_offset = Vector2(8, 10)
	sb.content_margin_left = 34
	sb.content_margin_right = 22
	sb.content_margin_top = 14
	sb.content_margin_bottom = 12
	page.add_theme_stylebox_override("panel", sb)
	_root.add_child(page)

	# spiral binding dots down the left edge (a plain overlay: containers would stretch them)
	var rings: Control = Control.new()
	rings.anchor_left = 0.5
	rings.anchor_right = 0.5
	rings.anchor_top = 0.5
	rings.anchor_bottom = 0.5
	rings.offset_left = -620
	rings.offset_top = -346
	rings.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(rings)
	for i: int in 11:
		var dot: Panel = Panel.new()
		var ds: StyleBoxFlat = StyleBoxFlat.new()
		ds.bg_color = NAVY
		ds.set_corner_radius_all(9)
		dot.add_theme_stylebox_override("panel", ds)
		dot.position = Vector2(8, 34 + i * 58)
		dot.size = Vector2(18, 18)
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rings.add_child(dot)

	var col: VBoxContainer = VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	page.add_child(col)

	var head: HBoxContainer = HBoxContainer.new()
	col.add_child(head)
	var title: Label = _label("VILLAIN JOURNAL", 50, RED, true)
	title.add_theme_color_override("font_outline_color", NAVY)
	title.add_theme_constant_override("outline_size", 8)
	head.add_child(title)
	var spacer: Control = Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(spacer)
	var close: Label = _label("[J] CLOSE", 24, NAVY, true)
	head.add_child(close)

	_status = _label("", 22, INK, false)
	_status.add_theme_font_override("font", THEME.get_default_font())
	col.add_child(_status)

	_grid = GridContainer.new()
	_grid.columns = 3
	_grid.add_theme_constant_override("h_separation", 12)
	_grid.add_theme_constant_override("v_separation", 12)
	_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(_grid)

	var foot: Label = _label("Spot something weird? Tick it. Sure? Hit IT'S HIM! Wrong guesses get roasted.", 15, INK.lightened(0.25), false)
	col.add_child(foot)


func _label(text: String, size_px: int, color: Color, bangers: bool) -> Label:
	var l: Label = Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size_px)
	l.add_theme_color_override("font_color", color)
	if bangers:
		l.add_theme_font_override("font", BANGERS)
	return l


# --- refresh ----------------------------------------------------------------------------------------------------------

func _refresh() -> void:
	if _grid == null:
		return
	for c: Node in _grid.get_children():
		_grid.remove_child(c)
		c.queue_free()
	if journal == null:
		_status.text = "No case file yet."
		return
	_status.text = journal.status_line()
	var d: Dictionary = journal.deduction()
	var eliminated: Array = d["eliminated"]
	var order: Array[StringName] = []
	for id: StringName in (d["confirmed"] as Array):
		order.append(id)
	for id: StringName in (d["candidates"] as Array):
		order.append(id)
	for id: StringName in eliminated:
		order.append(id)
	var idx: Dictionary = {}
	for i: int in TraitClues.trait_ids().size():
		idx[TraitClues.trait_ids()[i]] = i
	for id: StringName in order:
		_grid.add_child(_card(id, int(idx[id]), journal.is_confirmed(id), eliminated.has(id)))


func _card(id: StringName, sticker_idx: int, is_confirmed: bool, is_out: bool) -> Control:
	var t: Dictionary = TraitClues.get_trait(id)
	var holder: Control = Control.new()
	holder.custom_minimum_size = Vector2(382, 236)
	holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var panel: PanelContainer = PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	var base: Color = STICKERS[sticker_idx % STICKERS.size()]
	var ps: StyleBoxFlat = StyleBoxFlat.new()
	ps.bg_color = Color("c8f2d2") if is_confirmed else (Color("d9d6cc") if is_out else base)
	ps.border_color = GREEN if is_confirmed else NAVY
	ps.set_border_width_all(4)
	ps.set_corner_radius_all(14)
	ps.shadow_color = Color(0, 0, 0, 0.25)
	ps.shadow_size = 5
	ps.shadow_offset = Vector2(3, 4)
	ps.content_margin_left = 12
	ps.content_margin_right = 12
	ps.content_margin_top = 8
	ps.content_margin_bottom = 8
	panel.add_theme_stylebox_override("panel", ps)
	holder.add_child(panel)
	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override("separation", 1)
	panel.add_child(v)

	var name_l: Label = _label(String(t["name"]).to_upper(), 32, NAVY if not is_out else Color("7d7a70"), true)
	v.add_child(name_l)
	var tag: Label = _label(String(t["tagline"]), 13, INK if not is_out else Color("7d7a70"), false)
	tag.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tag.custom_minimum_size.x = 340
	v.add_child(tag)

	for c: Dictionary in TraitClues.clues_of(id):
		var cid: StringName = StringName(c["id"])
		var seen: bool = journal.is_clue_seen(id, cid)
		var cb: CheckBox = CheckBox.new()
		cb.text = String(c["text"])
		cb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		cb.custom_minimum_size.x = 340
		cb.add_theme_font_size_override("font_size", 14)
		cb.add_theme_constant_override("h_separation", 6)
		for sbn: String in ["normal", "pressed", "hover", "hover_pressed", "focus", "disabled"]:
			var flat: StyleBoxEmpty = StyleBoxEmpty.new()
			flat.content_margin_top = 1
			flat.content_margin_bottom = 1
			flat.content_margin_left = 2
			cb.add_theme_stylebox_override(sbn, flat)
		for col_name: String in ["font_color", "font_pressed_color", "font_hover_color", "font_hover_pressed_color", "font_focus_color", "font_disabled_color"]:
			cb.add_theme_color_override(col_name, INK if not is_out else Color("7d7a70"))
		cb.set_pressed_no_signal(seen)
		cb.disabled = is_out or is_confirmed
		if seen:
			cb.text += "  (%s)" % _seen_by(id, cid)
		cb.pressed.connect(_on_clue_pressed.bind(id, cid, cb))
		v.add_child(cb)

	var fill: Control = Control.new()
	fill.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(fill)
	if not is_confirmed and not is_out:
		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		v.add_child(row)
		var yes: Button = Button.new()
		yes.text = "IT'S HIM!"
		yes.theme_type_variation = &"SmallButton"
		yes.add_theme_font_override("font", BANGERS)
		yes.add_theme_font_size_override("font_size", 22)
		yes.pressed.connect(func() -> void: journal.request_confirm(id))
		row.add_child(yes)
		var no: Button = Button.new()
		no.text = "NOPE"
		no.theme_type_variation = &"SmallButton"
		no.add_theme_font_override("font", BANGERS)
		no.add_theme_font_size_override("font_size", 22)
		no.pressed.connect(func() -> void: journal.request_rule_out(id, true))
		row.add_child(no)
	elif is_out:
		var out_l: Label = _label("NOPE", 40, RED, true)
		out_l.rotation = -0.18
		out_l.position = Vector2(250, 185)
		out_l.size = Vector2(110, 50)
		out_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_child(out_l)
		var undo: Button = Button.new()
		undo.text = "wait, maybe"
		undo.theme_type_variation = &"GhostButton"
		undo.add_theme_font_size_override("font_size", 14)
		undo.pressed.connect(func() -> void: journal.request_rule_out(id, false))
		v.add_child(undo)
	if is_confirmed:
		var stamp: Label = _label("CONFIRMED!", 46, GREEN, true)
		stamp.add_theme_color_override("font_outline_color", Color("0b4a27"))
		stamp.add_theme_constant_override("outline_size", 6)
		stamp.rotation = -0.22
		stamp.position = Vector2(110, 205)
		stamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_child(stamp)
		if journal.tipped.has(id):
			var tip: Label = _label("informant swears", 14, GREEN.darkened(0.2), false)
			v.add_child(tip)
	return holder


func _on_clue_pressed(trait_id: StringName, clue_id: StringName, cb: CheckBox) -> void:
	if journal.is_clue_seen(trait_id, clue_id):
		cb.set_pressed_no_signal(true) ## marks are shared and permanent (no un-ticking a teammate's clue)
		return
	journal.request_mark(trait_id, clue_id)


func _seen_by(trait_id: StringName, clue_id: StringName) -> String:
	var e: Dictionary = journal.clues.get(TraitClues.key(trait_id, clue_id), {})
	var peers: Array = e.get("peers", [])
	if peers.is_empty():
		return "?"
	var n: String = _peer_name(int(peers[0]))
	return n if peers.size() == 1 else "%s +%d" % [n, peers.size() - 1]


func _peer_name(peer_id: int) -> String:
	if name_of.is_valid():
		return String(name_of.call(peer_id))
	var net: Node = get_tree().root.get_node_or_null("Net") if is_inside_tree() else null
	if net != null and net.has_method("get_player_name"):
		return String(net.call("get_player_name", peer_id))
	return "P%d" % peer_id
