class_name CrewStrip
extends VBoxContainer
## Top-right crew strip (UX_DIRECTION 3.7): one row per teammate: colour dot, name (max 12 characters), two mini power icons,
## a state icon (carrying the prize, knocked out, in the cell). No "(host)" in play.

const MAX_NAME: int = 12

var _rows: Dictionary = {} ## Player -> row dict
var _clock: float = 0.0
var demo: Array = [] ## [{name, color, powers: [id, id], state: ""|"carry"|"ko"|"cell"}]


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 8)
	alignment = BoxContainer.ALIGNMENT_BEGIN


static func short_name(n: String) -> String:
	return n if n.length() <= MAX_NAME else n.left(MAX_NAME - 1) + "."


func _process(delta: float) -> void:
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
		if not _rows.has(key):
			_rows[key] = _make_row()
			add_child(_rows[key]["panel"])
			Comic.pop_in(_rows[key]["panel"])
		_fill(_rows[key], d)
	for key: String in _rows.keys():
		if not want.has(key):
			(_rows[key]["panel"] as Control).queue_free()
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
		out.append({"key": p.name, "name": p.display_name, "color": Mats.PALETTE[colors[p.color_index % colors.size()]], "powers": p.power_slots, "state": state})
	return out


func _make_row() -> Dictionary:
	var panel: PanelContainer = Comic.panel(&"ComicTight")
	panel.size_flags_horizontal = Control.SIZE_SHRINK_END
	var h: HBoxContainer = HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	panel.add_child(h)
	var dot: Control = Control.new()
	dot.custom_minimum_size = Vector2(20, 20)
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var d: Dictionary = {"panel": panel, "color": Color.WHITE}
	dot.draw.connect(func() -> void:
		dot.draw_circle(dot.size * 0.5, 10.0, Comic.INK)
		dot.draw_circle(dot.size * 0.5, 7.0, d["color"]))
	h.add_child(dot)
	d["dot"] = dot
	d["name"] = Comic.label(h, "", &"HudCrewName")
	var pw: HBoxContainer = HBoxContainer.new()
	pw.add_theme_constant_override("separation", 4)
	h.add_child(pw)
	d["icons"] = []
	for i: int in 2:
		var t: TextureRect = TextureRect.new()
		t.custom_minimum_size = Vector2(28, 28)
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pw.add_child(t)
		d["icons"].append(t)
	var st: TextureRect = TextureRect.new()
	st.custom_minimum_size = Vector2(30, 30)
	st.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	st.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	st.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(st)
	d["state"] = st
	d["last_state"] = ""
	return d


func _fill(row: Dictionary, d: Dictionary) -> void:
	row["color"] = d["color"]
	(row["dot"] as Control).queue_redraw()
	(row["name"] as Label).text = short_name(String(d["name"])).to_upper()
	var powers: Array = d.get("powers", [])
	for i: int in 2:
		var id: String = String(powers[i]) if i < powers.size() else ""
		var t: TextureRect = (row["icons"] as Array)[i]
		t.texture = Comic.icon("power_" + (id if id != "" else "empty"))
		t.modulate = Color.WHITE if id != "" else Color(1, 1, 1, 0.3)
	var state: String = String(d.get("state", ""))
	var st: TextureRect = row["state"]
	st.visible = state != ""
	match state:
		"ko": st.texture = Comic.icon("revive")
		"cell": st.texture = Comic.icon("cell")
		"carry": st.texture = Comic.icon("prize")
	if state != row["last_state"]:
		row["last_state"] = state
		if state != "":
			Comic.punch(row["panel"])
