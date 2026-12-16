class_name CrewStrip
extends VBoxContainer
## Bottom-left crew strip (HUD_STYLE_V2 5.7): one 44 px row per teammate (never the local player), stacked upward: a crew-colour
## block with a state icon and an ink name plate (name, max 12 characters, two power icons). Rows show on any state change, power
## change or chat line, stay 5 s, then leave; a knocked-out row never hides. Quick chat lives here: the line is a cream balloon
## attached to that mate's row for 4 s. No "(host)" in play.

const MAX_NAME: int = 12
const ROW_H: float = 44.0
const ROW_GAP: float = 8.0
const MAX_ROWS: int = 4
const SHOW_TIME: float = 5.0
const CHAT_TIME: float = 4.0
const NAME_W: float = 200.0
const BALLOON_MAX_W: float = 360.0

var _rows: Dictionary = {} ## key -> row dict
var _clock: float = 0.0
var demo: Array = [] ## [{name, color, powers: [id, id], state: ""|"carry"|"ko"|"cell", dist: float}]


func _ready() -> void:
	add_to_group(&"crew_strip")
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", int(ROW_GAP))
	alignment = BoxContainer.ALIGNMENT_END
	custom_minimum_size.y = ROW_H * MAX_ROWS + ROW_GAP * (MAX_ROWS - 1)


static func short_name(n: String) -> String:
	return n if n.length() <= MAX_NAME else n.left(MAX_NAME - 1) + "."


func _process(delta: float) -> void:
	for key: String in _rows.keys():
		_tick_row(key, _rows[key], delta)
	_clock += delta
	if _clock < 0.2:
		return
	_clock = 0.0
	var list: Array = demo if not demo.is_empty() else _crew()
	var want: Dictionary = {}
	for i: int in list.size():
		var d: Dictionary = list[i]
		var key: String = str(d.get("key", d["name"]))
		want[key] = true
		var fresh: bool = not _rows.has(key)
		if fresh:
			_rows[key] = _make_row()
			add_child(_rows[key]["row"])
		_fill(_rows[key], d, fresh)
	for key: String in _rows.keys():
		if not want.has(key) and not bool(_rows[key]["ghost"]):
			(_rows[key]["row"] as Control).queue_free()
			_rows.erase(key)
	visible = not _rows.is_empty()


## Everyone in the heist except the local player.
func _crew() -> Array:
	var out: Array = []
	var me: Player = PromptHud.find_local_player(get_tree())
	for n: Node in get_tree().get_nodes_in_group(&"players"):
		var p: Player = n as Player
		if p == null or p == me:
			continue
		var state: String = "ko" if p.knocked_out else ("cell" if p.caged else ("carry" if p.carried_id != &"" else ""))
		var colors: Array = Mats.PLAYER_COLORS
		var d: Dictionary = {"key": p.name, "name": p.display_name, "color": Mats.PALETTE[colors[p.color_index % colors.size()]], "powers": p.power_slots, "state": state}
		if me != null:
			d["dist"] = me.global_position.distance_to(p.global_position)
		out.append(d)
	return out


# --- quick chat -----------------------------------------------------------------------------------------------------

## A quick-chat line from `who`: a balloon on that mate's row (or a row of its own when the speaker has none, e.g. you).
func say(who: String, text: String, color: Color) -> void:
	var key: String = ""
	for k: String in _rows.keys():
		if (_rows[k]["name"] as Label).text == short_name(who).to_upper():
			key = k
	if key == "":
		key = "say:" + who
		_rows[key] = _make_row()
		_rows[key]["ghost"] = true
		add_child(_rows[key]["row"])
		_fill(_rows[key], {"name": who, "color": color, "powers": [], "state": ""}, true)
	var r: Dictionary = _rows[key]
	var balloon: Control = r["balloon"]
	var label: Label = r["balloon_label"]
	label.text = text.to_upper()
	var font: Font = label.get_theme_font(&"font")
	label.custom_minimum_size.x = minf(font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, Comic.T_LABEL).x + 4.0, BALLOON_MAX_W - 36.0)
	Comic.plate_set_accent(balloon, color)
	(r["tail"] as Control).modulate = color
	r["tail"].visible = true
	balloon.size = Vector2.ZERO
	balloon.visible = true
	r["chat_left"] = CHAT_TIME
	_reveal(r)
	Comic.pop_in(balloon)


# --- rows -----------------------------------------------------------------------------------------------------------

func _make_row() -> Dictionary:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 12)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.custom_minimum_size.y = ROW_H
	var d: Dictionary = {"row": row, "sig": "", "state": "", "left": 0.0, "chat_left": 0.0, "shown": false, "ghost": false, "hide_tw": null}
	# crew-colour block with the state icon
	var block: Control = Comic.plate(&"PlateGold", Comic.INK)
	_margins(block, 8, 8, 8, 8)
	var si: TextureRect = _tex(28.0)
	si.self_modulate = Comic.INK
	Comic.plate_content(block).add_child(si)
	row.add_child(block)
	d["block"] = block
	d["state_icon"] = si
	# name plate
	var name_plate: Control = Comic.plate(&"PlateInk", Comic.CREAM)
	_margins(name_plate, 24, 8, 20, 8)
	var h: HBoxContainer = HBoxContainer.new()
	h.add_theme_constant_override(&"separation", 8)
	Comic.plate_content(name_plate).add_child(h)
	var nl: Label = Comic.label(h, "", &"TLabel")
	nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	nl.autowrap_mode = TextServer.AUTOWRAP_OFF
	# Room for a full 12-character name at the label size (widest realistic caps), so it is never clipped.
	nl.custom_minimum_size.x = ceilf(nl.get_theme_font(&"font").get_string_size("MARIGOLD-LOW", HORIZONTAL_ALIGNMENT_LEFT, -1, Comic.T_LABEL).x) + 6.0
	d["name"] = nl
	var dist: Label = Comic.label(h, "", &"TLabel")
	dist.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	dist.visible = false
	d["dist"] = dist
	d["icons"] = []
	for i: int in 2:
		var t: TextureRect = _tex(28.0)
		h.add_child(t)
		d["icons"].append(t)
	row.add_child(name_plate)
	d["plate"] = name_plate
	# chat balloon: a crew-colour tail pointing back at the row, then a cream plate
	var tail: Control = Control.new()
	tail.custom_minimum_size = Vector2(12, ROW_H)
	tail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tail.visible = false
	tail.draw.connect(func() -> void:
		tail.draw_colored_polygon(PackedVector2Array([Vector2(12, 12), Vector2(12, 32), Vector2(0, 22)]), Color.WHITE))
	row.add_child(tail)
	d["tail"] = tail
	var balloon: Control = Comic.plate(&"PlateCream", Comic.CREAM)
	_margins(balloon, 18, 8, 18, 8)
	var bl: Label = Comic.label(null, "", &"TLabel")
	bl.add_theme_color_override(&"font_color", Comic.INK)
	bl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	Comic.plate_content(balloon).add_child(bl)
	balloon.visible = false
	row.add_child(balloon)
	d["balloon"] = balloon
	d["balloon_label"] = bl
	row.visible = false
	return d


static func _margins(p: Control, l: int, t: int, r: int, b: int) -> void:
	var c: MarginContainer = Comic.plate_content(p)
	c.add_theme_constant_override(&"margin_left", l)
	c.add_theme_constant_override(&"margin_top", t)
	c.add_theme_constant_override(&"margin_right", r)
	c.add_theme_constant_override(&"margin_bottom", b)


func _tex(px: float) -> TextureRect:
	var t: TextureRect = TextureRect.new()
	t.custom_minimum_size = Vector2(px, px)
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


static func _face(p: Control) -> StyleBoxFlat:
	return Comic.plate_face(p).get_theme_stylebox(&"panel") as StyleBoxFlat


func _fill(row: Dictionary, d: Dictionary, fresh: bool) -> void:
	var col: Color = d["color"]
	var nm: String = short_name(String(d["name"])).to_upper()
	var state: String = String(d.get("state", ""))
	var powers: Array = d.get("powers", [])
	var sig: String = "%s|%s|%s" % [state, powers, nm]
	(row["name"] as Label).text = nm
	_face(row["block"]).bg_color = col
	Comic.plate_set_accent(row["block"], Comic.GOLD if state == "carry" else Comic.INK)
	for i: int in 2:
		var id: String = String(powers[i]) if i < powers.size() else ""
		var t: TextureRect = (row["icons"] as Array)[i]
		t.texture = Comic.icon("power_" + (id if id != "" else "empty"))
		t.modulate = Color.WHITE if id != "" else Color(1, 1, 1, 0.3)
	var si: TextureRect = row["state_icon"]
	match state:
		"ko": si.texture = Comic.icon("revive")
		"cell": si.texture = Comic.icon("cell")
		"carry": si.texture = Comic.icon("diamond")
		_: si.texture = Comic.icon("player")
	var nl: Label = row["name"]
	nl.add_theme_color_override(&"font_color", Comic.GREY if state == "cell" else Comic.CREAM)
	var dist: Label = row["dist"]
	dist.visible = state == "ko" and d.has("dist")
	dist.text = "%d M" % roundi(float(d.get("dist", 0.0)))
	if state != row["state"]:
		var plate: Control = row["plate"]
		var sb: StyleBoxFlat = _face(plate)
		var ko: bool = state == "ko"
		sb.bg_color = Comic.RED_DEEP if ko else Color(Comic.INK, 0.96)
		sb.border_color = Comic.RED if ko else col
		Comic.plate_set_accent(plate, Comic.RED if ko else Comic.CREAM)
		if ko:
			Comic.jitter(plate)
		else:
			Comic.jitter_stop(plate)
		row["state"] = state
	if state != "ko":
		_face(row["plate"]).border_color = col
	if fresh or sig != row["sig"]:
		row["sig"] = sig
		row["left"] = SHOW_TIME
		_reveal(row)
		if not fresh:
			Comic.punch(row["block"])
	(row["row"] as Control).size = Vector2.ZERO


## Show the row (if hidden) and restart its timer.
func _reveal(row: Dictionary) -> void:
	var r: Control = row["row"]
	var tw: Variant = row["hide_tw"]
	if tw is Tween and (tw as Tween).is_valid():
		(tw as Tween).kill()
	row["hide_tw"] = null
	if row["shown"]:
		return
	row["shown"] = true
	r.visible = true
	if is_inside_tree():
		Comic.pop_in(row["block"])
		Comic.pop_in(row["plate"])


func _tick_row(key: String, row: Dictionary, delta: float) -> void:
	if float(row["chat_left"]) > 0.0:
		row["chat_left"] = float(row["chat_left"]) - delta
		if float(row["chat_left"]) <= 0.0:
			Comic.fade_out(row["balloon"])
			(row["tail"] as Control).visible = false
	if not row["shown"]:
		return
	if row["state"] == "ko":
		row["left"] = SHOW_TIME # a knocked-out row never hides
		return
	if float(row["chat_left"]) > 0.0:
		row["left"] = maxf(float(row["left"]), 0.5)
	row["left"] = float(row["left"]) - delta
	if float(row["left"]) <= 0.0:
		row["shown"] = false
		Comic.fade_out(row["block"])
		Comic.fade_out(row["plate"])
		var r: Control = row["row"]
		var tw: Tween = r.create_tween()
		tw.tween_interval(0.2)
		tw.tween_callback(func() -> void:
			r.visible = false
			if bool(row["ghost"]):
				r.queue_free()
				_rows.erase(key))
		row["hide_tw"] = tw
