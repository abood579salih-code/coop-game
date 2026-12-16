class_name PlateDemo
extends CanvasLayer
## Screenshot aid (`--hud-demo=plates`): the four plate faces of HUD_STYLE_V2 (gold, red, crew colour, neutral) so the
## two-plate look, the slant, the edge halftone and the type scale can be photographed. Never active in a normal run.

const ROWS: Array = [
	{"face": &"PlateInk", "accent": Comic.GOLD, "title": "DO THIS", "text": "REACH THE [color=#f5b800]STAFF DOOR[/color]", "tail": "42 M"},
	{"face": &"PlateDanger", "accent": Comic.RED, "title": "DANGER", "text": "ALARM LEVEL 3: [color=#fff4d6]RUN[/color]", "tail": "0:18"},
	{"face": &"PlateInk", "accent": Color("4cc9f0"), "title": "CREW", "text": "PIP IS CARRYING THE [color=#f5b800]PRIZE[/color]", "tail": "9 M"},
	{"face": &"PlateCream", "accent": Comic.CREAM, "title": "NEUTRAL", "text": "STRETCH TAKEN", "tail": ""},
]


func _ready() -> void:
	layer = 60
	var root: Control = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	var col: VBoxContainer = VBoxContainer.new()
	col.add_theme_constant_override(&"separation", 28)
	root.add_child(col)
	col.position = Vector2(120, 150)
	for row: Dictionary in ROWS:
		col.add_child(_row(row))
	var big: Control = Comic.plate(&"PlateInk", Comic.CREAM)
	var h: HBoxContainer = HBoxContainer.new()
	h.add_theme_constant_override(&"separation", 14)
	Comic.plate_content(big).add_child(h)
	Comic.label(h, "1:14", &"TNumeral64")
	col.add_child(big)
	var gold: Control = Comic.plate(&"PlateGold", Comic.INK)
	Comic.label(Comic.plate_content(gold), "STRETCH", &"TPrompt").add_theme_color_override(&"font_color", Comic.INK)
	col.add_child(gold)
	await get_tree().process_frame
	var i: int = 0
	for n: Node in col.get_children():
		var c: Control = n as Control
		c.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		get_tree().create_timer(0.08 * i).timeout.connect(Comic.pop_in.bind(c))
		i += 1


func _row(d: Dictionary) -> Control:
	var p: Control = Comic.plate(d["face"], d["accent"])
	var h: HBoxContainer = HBoxContainer.new()
	h.add_theme_constant_override(&"separation", 16)
	Comic.plate_content(p).add_child(h)
	var tag: Label = Comic.label(h, d["title"], &"TLabel")
	tag.add_theme_color_override(&"font_color", Comic.INK if d["face"] == &"PlateCream" else d["accent"])
	var rt: RichTextLabel = RichTextLabel.new()
	rt.bbcode_enabled = true
	rt.fit_content = true
	rt.autowrap_mode = TextServer.AUTOWRAP_OFF
	rt.scroll_active = false
	rt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rt.custom_minimum_size = Vector2(520, 36)
	rt.add_theme_font_override(&"normal_font", ThemeDB.get_project_theme().get_font(&"font", &"TObjective"))
	rt.add_theme_font_size_override(&"normal_font_size", Comic.T_OBJECTIVE)
	rt.add_theme_color_override(&"default_color", Comic.INK if d["face"] == &"PlateCream" else Comic.CREAM)
	rt.text = d["text"]
	h.add_child(rt)
	if d["tail"] != "":
		Comic.label(h, d["tail"], &"TNumeral40").add_theme_font_size_override(&"font_size", Comic.T_LABEL)
	return p
