class_name HqPanels
extends CanvasLayer
## Local UI panels for the HQ stations: Editor's Desk (spend Fame on the HqTree), Wardrobe (hat, colour, emote) and the
## crew records chalkboard. They read and write THIS peer's profile through Meta (Meta.hq_buy, Meta.equip); the host's
## display state (HqState) is what everyone else sees. Esc or the Close button closes. Holds InputGate while open.

signal closed
signal purchased(node_id: String)
signal equipped(cosmetic_id: String)

const CREAM: Color = Color("F2E6D0")
const INK: Color = Color("1C1B1A")
const RED: Color = Color("D8322A")
const GREEN: Color = Color("2F5D50")
const BRASS: Color = Color("B8893B")

var current: String = ""
var _root: Control
var _body: VBoxContainer
var _title: Label
var _fame: Label
var _branch: String = HqLayout.BRANCH_ORDER[0]
var _tab: String = "hat"


func _ready() -> void:
	layer = 15
	visible = false
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)
	var dim: ColorRect = ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)
	var panel: PanelContainer = PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.custom_minimum_size = Vector2(820, 560)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = CREAM
	sb.border_color = INK
	sb.set_border_width_all(4)
	sb.set_corner_radius_all(4)
	sb.set_content_margin_all(18)
	panel.add_theme_stylebox_override("panel", sb)
	_root.add_child(panel)
	var col: VBoxContainer = VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	panel.add_child(col)
	var head: HBoxContainer = HBoxContainer.new()
	col.add_child(head)
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 30)
	_title.add_theme_color_override("font_color", INK)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_title)
	_fame = Label.new()
	_fame.add_theme_font_size_override("font_size", 24)
	_fame.add_theme_color_override("font_color", RED)
	head.add_child(_fame)
	var rule: ColorRect = ColorRect.new()
	rule.color = INK
	rule.custom_minimum_size = Vector2(0, 3)
	col.add_child(rule)
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	_body = VBoxContainer.new()
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.add_theme_constant_override("separation", 6)
	scroll.add_child(_body)
	var close: Button = Button.new()
	close.text = "Close (Esc)"
	close.pressed.connect(close_panel)
	col.add_child(close)


func open(station_id: String) -> void:
	current = station_id
	match station_id:
		"editor_desk":
			_title.text = "THE EDITOR'S DESK"
			_build_upgrades()
		"wardrobe":
			_title.text = "WARDROBE"
			_build_wardrobe()
		"chalkboard":
			_title.text = "CREW RECORDS"
			_build_records()
		_:
			return
	visible = true
	InputGate.hold(&"hq_panel")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func close_panel() -> void:
	if not visible:
		return
	visible = false
	current = ""
	InputGate.release(&"hq_panel")
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and (event as InputEventKey).physical_keycode == KEY_ESCAPE:
		close_panel()
		get_viewport().set_input_as_handled()


func _clear() -> void:
	for c: Node in _body.get_children():
		c.queue_free()


func _lbl(parent: Control, text: String, size: int = 18, color: Color = INK) -> Label:
	var l: Label = Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	parent.add_child(l)
	return l


# --- Editor's desk ----------------------------------------------------------------------------------------------------

func _build_upgrades() -> void:
	_clear()
	var p: Dictionary = Meta.profile()
	_fame.text = "FAME  %d" % int(p["fame"])
	var tabs: HBoxContainer = HBoxContainer.new()
	_body.add_child(tabs)
	for b: Dictionary in HqTree.branches():
		var btn: Button = Button.new()
		var owned_here: int = 0
		for n: Dictionary in HqTree.nodes_in_branch(b["id"]):
			if HqTree.is_owned(p, n["id"]):
				owned_here += 1
		btn.text = "%s %d/%d" % [String(b["name"]), owned_here, int(b["count"])]
		btn.toggle_mode = true
		btn.button_pressed = b["id"] == _branch
		btn.pressed.connect(func() -> void:
			_branch = String(b["id"])
			_build_upgrades())
		tabs.add_child(btn)
	for n: Dictionary in HqTree.nodes_in_branch(_branch):
		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		_body.add_child(row)
		var name_l: Label = _lbl(row, String(n["name"]), 20)
		name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var why: String = HqTree.blocker(p, n["id"])
		if why == "owned":
			_lbl(row, "OWNED", 18, GREEN)
		else:
			_lbl(row, "%d Fame" % int(n["cost_fame"]), 18, RED if why == "poor" else INK)
			var buy: Button = Button.new()
			buy.text = "Buy" if why == "" else _why_text(why)
			buy.disabled = why != ""
			buy.pressed.connect(func() -> void:
				var r: Dictionary = Meta.hq_buy(String(n["id"]))
				if bool(r["ok"]):
					purchased.emit(String(n["id"]))
				_build_upgrades())
			row.add_child(buy)


static func _why_text(why: String) -> String:
	match why:
		"locked":
			return "Locked"
		"not_rescued":
			return "Rescue first"
		"poor":
			return "Need Fame"
	return why


# --- Wardrobe ---------------------------------------------------------------------------------------------------------

func _build_wardrobe() -> void:
	_clear()
	var p: Dictionary = Meta.profile()
	_fame.text = ""
	var eq: Dictionary = Cosmetics.equipped(p)
	var tabs: HBoxContainer = HBoxContainer.new()
	_body.add_child(tabs)
	for slot: String in Cosmetics.SLOTS:
		var btn: Button = Button.new()
		btn.text = slot.capitalize()
		btn.toggle_mode = true
		btn.button_pressed = slot == _tab
		btn.pressed.connect(func() -> void:
			_tab = slot
			_build_wardrobe())
		tabs.add_child(btn)
	for it: Dictionary in Cosmetics.by_slot(_tab):
		var id: String = String(it["id"])
		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		_body.add_child(row)
		var info: VBoxContainer = VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(info)
		var unlocked: bool = Cosmetics.is_unlocked(p, id)
		_lbl(info, String(it["name"]) if unlocked or not bool((it.get("unlock", {}) as Dictionary).get("secret", false)) else "???", 20)
		_lbl(info, String(it.get("blurb", "")) if unlocked else Cosmetics.hint(id), 14, Color(0.3, 0.27, 0.2))
		var on: bool = id == String(eq.get(_tab, "")) or (eq.get("emotes", []) as Array).has(id)
		var btn2: Button = Button.new()
		btn2.text = "Wearing" if on else ("Equip" if unlocked else "Locked")
		btn2.disabled = on or not unlocked
		btn2.pressed.connect(func() -> void:
			if Meta.equip(id):
				equipped.emit(id)
			_build_wardrobe())
		row.add_child(btn2)


# --- Chalkboard ------------------------------------------------------------------------------------------------------

func _build_records() -> void:
	_clear()
	var p: Dictionary = Meta.profile()
	_fame.text = "%d heists, %d got away" % [int(p["runs_played"]), int(p["runs_won"])]
	for r: Dictionary in Meta.record_board():
		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		_body.add_child(row)
		var info: VBoxContainer = VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(info)
		_lbl(info, String(r["title"]), 20)
		_lbl(info, String(r["blurb"]), 13, Color(0.3, 0.27, 0.2))
		var val: Label = _lbl(row, "%s%s" % [String(r["text"]), ("  (%s)" % String(r["holder"])) if String(r["holder"]) != "" else ""], 18, GREEN if bool(r["set"]) else Color(0.4, 0.4, 0.4))
		val.custom_minimum_size = Vector2(260, 0)
