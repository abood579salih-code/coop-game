extends SceneTree
## Generates res://ui_theme/capers_theme.tres and the example scenes in res://ui_theme/examples/.
## Run from the repo root:  godot --headless --path game -s res://ui_theme/tools/build_ui_theme.gd
## Edit colors, sizes or layouts here and re-run; don't hand-edit the generated files.

const NAVY := Color("0f1a3a")
const NAVY_2 := Color("1c2c5e")
const NAVY_3 := Color("2b3f7a")
const GOLD := Color("f5b800")
const GOLD_HI := Color("ffd23f")
const RED := Color("e63946")
const RED_HI := Color("ff5a66")
const CREAM := Color("fff6e0")
const SKY := Color("4cc9f0")
const GREEN := Color("6bd968")
const PURPLE := Color("9b5de5")
const GRAY := Color("6c7391")
const INK := Color("0a0f24")
## Same order as Mats.PLAYER_COLORS (red, gold, blue, green).
const PLAYER_COLORS: Array[Color] = [RED, GOLD, SKY, GREEN]

const DIR := "res://ui_theme/"
var theme: Theme
var display: FontFile
var body: FontFile
var body_bold: FontVariation
var body_black: FontVariation
var label_font: FontVariation ## Barlow Condensed SemiBold, +tracking
var label_bold: FontVariation ## Barlow Condensed Bold
var numeral: FontFile ## Bowlby One: numerals and stamps (HUD_STYLE_V2 section 3)
var title_it: FontVariation ## Bangers, +3% spacing, leaning with the plate
var label_bold_it: FontVariation
var label_semi_it: FontVariation


func _initialize() -> void:
	display = load(DIR + "fonts/Bangers-Regular.ttf")
	body = load(DIR + "fonts/Nunito-Variable.ttf")
	body_bold = _weight(800)
	body_black = _weight(900)
	label_font = _tracked(load(DIR + "fonts/BarlowCondensed-SemiBold.ttf"))
	label_bold = _tracked(load(DIR + "fonts/BarlowCondensed-Bold.ttf"))
	numeral = load(DIR + "fonts/BowlbyOne-Regular.ttf")
	title_it = _italic(display, 2)
	label_bold_it = _italic(load(DIR + "fonts/BarlowCondensed-Bold.ttf"), 1)
	label_semi_it = _italic(load(DIR + "fonts/BarlowCondensed-SemiBold.ttf"), 1)
	theme = _build_theme()
	var err: int = ResourceSaver.save(theme, DIR + "capers_theme.tres")
	print("theme saved: ", err)
	theme = load(DIR + "capers_theme.tres")
	_save(_main_menu(), "main_menu")
	_save(_host_join(), "host_join")
	_save(_lobby(), "lobby")
	_save(_hud(), "hud_example")
	_save(_pause(), "pause_menu")
	_save(_results(), "results")
	quit(0)


func _tracked(f: Font) -> FontVariation:
	var v := FontVariation.new()
	v.base_font = f
	v.spacing_glyph = 1 ## about +2% tracking at HUD sizes
	return v


## Faux italic so HUD words lean with their plate (HUD_STYLE_V2 section 3): shear x by -0.14 as the plate skew does.
func _italic(f: Font, spacing: int) -> FontVariation:
	var v := FontVariation.new()
	v.base_font = f
	v.spacing_glyph = spacing
	v.variation_transform = Transform2D(Vector2(1, 0), Vector2(-0.14, 1), Vector2.ZERO)
	return v


func _weight(w: int) -> FontVariation:
	var v := FontVariation.new()
	v.base_font = body
	v.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): w}
	return v


# ---------------------------------------------------------------- theme

func _box(bg: Color, border: Color = NAVY, bw: int = 4, radius: int = 10, shadow: int = 5, pad: Vector2 = Vector2(18, 10)) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(radius)
	s.content_margin_left = pad.x
	s.content_margin_right = pad.x
	s.content_margin_top = pad.y
	s.content_margin_bottom = pad.y
	if shadow > 0:
		s.shadow_color = Color(NAVY, 0.9)
		s.shadow_size = 1
		s.shadow_offset = Vector2(shadow, shadow)
	s.anti_aliasing = true
	return s


## Hard-edged comic caption box: square corners, 4 px ink border, hard (no blur) offset shadow, opaque.
func _comic_box(bg: Color, border: Color, shadow: int, pad: Vector2, skewed: bool) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(4)
	s.set_corner_radius_all(0)
	s.content_margin_left = pad.x
	s.content_margin_right = pad.x
	s.content_margin_top = pad.y
	s.content_margin_bottom = pad.y
	s.shadow_color = border
	s.shadow_size = 0
	s.shadow_offset = Vector2(shadow, shadow)
	if skewed:
		s.skew = Vector2(-0.08, 0.0)
	return s


func _button_styles(t: Theme, type: StringName, normal: Color, hover: Color, pressed: Color, text: Color, border: Color = NAVY) -> void:
	t.set_stylebox("normal", type, _box(normal, border))
	t.set_stylebox("hover", type, _box(hover, border))
	var p := _box(pressed, border, 4, 10, 1)
	p.content_margin_top += 3
	p.content_margin_bottom -= 3
	t.set_stylebox("pressed", type, p)
	t.set_stylebox("hover_pressed", type, p)
	t.set_stylebox("disabled", type, _box(Color(GRAY, 0.6), Color(NAVY, 0.6), 4, 10, 0))
	t.set_stylebox("focus", type, _box(Color.TRANSPARENT, SKY, 3, 12, 0))
	for c: String in ["font_color", "font_focus_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		t.set_color(c, type, text)
	t.set_color("font_disabled_color", type, Color(CREAM, 0.5))
	t.set_color("icon_normal_color", type, text)
	t.set_color("icon_hover_color", type, text)
	t.set_color("icon_pressed_color", type, text)


func _label_var(t: Theme, name: StringName, font: Font, size: int, color: Color, outline: int = 0, outline_color: Color = NAVY) -> void:
	t.add_type(name)
	t.set_type_variation(name, &"Label")
	t.set_font("font", name, font)
	t.set_font_size("font_size", name, size)
	t.set_color("font_color", name, color)
	if outline > 0:
		t.set_constant("outline_size", name, outline)
		t.set_color("font_outline_color", name, outline_color)


func _build_theme() -> Theme:
	var t := Theme.new()
	t.default_font = body_bold
	t.default_font_size = 20

	# Labels
	t.set_color("font_color", "Label", CREAM)
	t.set_color("font_shadow_color", "Label", Color.TRANSPARENT)
	t.set_color("default_color", "RichTextLabel", CREAM)
	t.set_font("normal_font", "RichTextLabel", body_bold)
	t.set_font("bold_font", "RichTextLabel", body_black)
	_label_var(t, &"TitleLabel", display, 120, GOLD, 18)
	t.set_color("font_shadow_color", &"TitleLabel", RED)
	t.set_constant("shadow_offset_x", &"TitleLabel", 8)
	t.set_constant("shadow_offset_y", &"TitleLabel", 8)
	t.set_constant("shadow_outline_size", &"TitleLabel", 18)
	_label_var(t, &"HeaderLabel", display, 48, CREAM, 10)
	_label_var(t, &"SubHeaderLabel", display, 30, GOLD, 8)
	_label_var(t, &"SubtleLabel", body_bold, 16, Color(CREAM, 0.7))
	_label_var(t, &"HudLabel", body_black, 20, CREAM, 6)
	_label_var(t, &"HudSmallLabel", body_bold, 15, CREAM, 5)
	_label_var(t, &"BigNumberLabel", display, 54, CREAM, 10)
	_label_var(t, &"PromptLabel", display, 30, GOLD, 8)
	_label_var(t, &"PaperLabel", body_bold, 18, NAVY)
	_label_var(t, &"PaperHeadline", display, 56, NAVY)
	_label_var(t, &"PaperMasthead", display, 34, RED)
	_label_var(t, &"KeyCap", body_black, 16, NAVY)
	t.set_stylebox("normal", &"KeyCap", _box(CREAM, NAVY, 3, 6, 3, Vector2(8, 1)))

	# --- Comic HUD kit (docs/UX_DIRECTION.md section 2). Every HUD size is one of these; no per-node font overrides.
	_label_var(t, &"HudObjective", body_black, 30, GOLD)
	_label_var(t, &"HudObjectiveOpt", body_bold, 22, CREAM)
	_label_var(t, &"HudChip", label_bold, 24, CREAM)
	_label_var(t, &"HudChipInk", label_bold, 24, INK)
	_label_var(t, &"HudKey", label_bold, 24, INK)
	_label_var(t, &"HudSlotKey", label_bold, 20, INK)
	_label_var(t, &"HudCrewName", label_bold, 20, CREAM)
	_label_var(t, &"HudNameplate", label_bold, 22, CREAM, 6, INK)
	_label_var(t, &"HudDistance", label_bold, 22, GOLD, 6, INK)
	_label_var(t, &"HudHint", label_bold, 24, CREAM)
	_label_var(t, &"HudPromptVerb", label_bold, 28, CREAM, 6, INK)
	_label_var(t, &"HudReason", label_bold, 22, CREAM)
	_label_var(t, &"HudMinor", label_font, 20, CREAM, 5, INK)
	_label_var(t, &"HudNetDebug", label_font, 18, Color(0.72, 0.78, 0.86, 0.7), 4, INK) # F3 net readout: the one deliberate sub-20 debug size
	_label_var(t, &"HudAside", label_bold, 22, CREAM, 5, INK) # tutorial feed lines
	_label_var(t, &"HudBark", label_bold, 22, Color("b8c4d6"), 5, INK) # guard bark lane
	_label_var(t, &"HudCertificate", display, 40, INK) # orientation certificate title
	_label_var(t, &"HudCertBody", body_bold, 22, Color("2b2d42")) # orientation certificate body
	_label_var(t, &"HudTimer", display, 72, CREAM, 10, INK)
	_label_var(t, &"HudCooldown", display, 40, CREAM, 8, INK)
	_label_var(t, &"HudBanner", display, 34, INK)
	_label_var(t, &"CaptionText", body_bold, 32, CREAM)
	_label_var(t, &"CaptionSpeaker", label_bold, 22, INK)
	_label_var(t, &"MomentTitle", display, 96, INK)
	_label_var(t, &"CardTitle", display, 64, CREAM, 10, INK)
	for kind: Array in [[&"ComicNavy", NAVY, INK], [&"ComicCream", Color("fff4d6"), INK], [&"ComicChip", GOLD, INK], [&"ComicDanger", RED, INK]]:
		t.add_type(kind[0])
		t.set_type_variation(kind[0], &"PanelContainer")
		t.set_stylebox("panel", kind[0], _comic_box(kind[1], kind[2], 6, Vector2(18, 10), kind[0] == &"ComicChip"))
	# --- HUD style v2 (docs/design/HUD_STYLE_V2.md): type scale tokens and the four plate faces.
	_label_var(t, &"TTitle", title_it, 64, CREAM)
	_label_var(t, &"THead", title_it, 40, CREAM)
	_label_var(t, &"TCaption", body_bold, 32, CREAM)
	_label_var(t, &"TObjective", label_bold_it, 28, CREAM)
	_label_var(t, &"TPrompt", label_bold_it, 26, CREAM)
	_label_var(t, &"TLabel", label_semi_it, 22, CREAM)
	_label_var(t, &"TMin", label_semi_it, 20, CREAM)
	_label_var(t, &"TNumeral64", numeral, 64, CREAM)
	_label_var(t, &"TNumeral40", numeral, 40, CREAM)
	var comic: GDScript = load("res://ui/hud/comic.gd")
	for face: StringName in [&"PlateInk", &"PlateCream", &"PlateGold", &"PlateDanger"]:
		t.add_type(face)
		t.set_type_variation(face, &"PanelContainer")
		t.set_stylebox("panel", face, comic.call(&"plate_style", face, GOLD))
	t.add_type(&"PaperTab")
	t.set_type_variation(&"PaperTab", &"Button")
	t.set_font_size("font_size", &"PaperTab", 46)
	_button_styles(t, &"PaperTab", Color("fff4d6"), Color("ffe9a8"), Color("f0d98a"), NAVY, INK)
	for st: String in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		var sb: StyleBox = t.get_stylebox(st, &"PaperTab")
		if sb is StyleBoxFlat:
			(sb as StyleBoxFlat).set_corner_radius_all(0)
			(sb as StyleBoxFlat).shadow_color = INK
			(sb as StyleBoxFlat).shadow_offset = Vector2(6, 6) if st != "pressed" and st != "hover_pressed" else Vector2(2, 2)
			(sb as StyleBoxFlat).shadow_size = 0
	t.add_type(&"ComicTight")
	t.set_type_variation(&"ComicTight", &"PanelContainer")
	t.set_stylebox("panel", &"ComicTight", _comic_box(NAVY, INK, 4, Vector2(10, 6), false))

	# Buttons
	t.set_font("font", "Button", display)
	t.set_font_size("font_size", "Button", 32)
	t.set_constant("outline_size", "Button", 0)
	t.set_constant("h_separation", "Button", 12)
	_button_styles(t, &"Button", GOLD, GOLD_HI, Color("d99f00"), NAVY)
	t.add_type(&"DangerButton")
	t.set_type_variation(&"DangerButton", &"Button")
	_button_styles(t, &"DangerButton", RED, RED_HI, Color("b8222f"), CREAM)
	t.add_type(&"GhostButton")
	t.set_type_variation(&"GhostButton", &"Button")
	_button_styles(t, &"GhostButton", Color(NAVY, 0.4), Color(NAVY_3, 0.8), NAVY, CREAM, CREAM)
	t.add_type(&"SmallButton")
	t.set_type_variation(&"SmallButton", &"Button")
	t.set_font_size("font_size", &"SmallButton", 22)

	# Panels
	var panel := _box(Color(NAVY_2, 0.96), GOLD, 4, 14, 8, Vector2(24, 20))
	t.set_stylebox("panel", "PanelContainer", panel)
	t.set_stylebox("panel", "Panel", panel)
	t.add_type(&"HudPanel")
	t.set_type_variation(&"HudPanel", &"PanelContainer")
	t.set_stylebox("panel", &"HudPanel", _box(Color(NAVY, 0.78), Color(NAVY_3, 0.9), 3, 12, 0, Vector2(14, 8)))
	t.add_type(&"PromptPanel")
	t.set_type_variation(&"PromptPanel", &"PanelContainer")
	t.set_stylebox("panel", &"PromptPanel", _box(Color(NAVY, 0.9), GOLD, 4, 30, 5, Vector2(22, 8)))
	t.add_type(&"SlotPanel")
	t.set_type_variation(&"SlotPanel", &"PanelContainer")
	t.set_stylebox("panel", &"SlotPanel", _box(Color(CREAM, 0.95), NAVY, 4, 14, 5, Vector2(10, 10)))
	t.add_type(&"CardPanel")
	t.set_type_variation(&"CardPanel", &"PanelContainer")
	t.set_stylebox("panel", &"CardPanel", _box(NAVY_2, CREAM, 4, 16, 8, Vector2(16, 18)))
	t.add_type(&"EmptyCardPanel")
	t.set_type_variation(&"EmptyCardPanel", &"PanelContainer")
	t.set_stylebox("panel", &"EmptyCardPanel", _box(Color(NAVY, 0.5), Color(CREAM, 0.35), 3, 16, 0, Vector2(16, 18)))
	t.add_type(&"PaperPanel")
	t.set_type_variation(&"PaperPanel", &"PanelContainer")
	t.set_stylebox("panel", &"PaperPanel", _box(CREAM, NAVY, 5, 4, 10, Vector2(36, 26)))

	# Inputs
	t.set_font("font", "LineEdit", body_black)
	t.set_font_size("font_size", "LineEdit", 22)
	t.set_color("font_color", "LineEdit", NAVY)
	t.set_color("font_placeholder_color", "LineEdit", Color(NAVY, 0.45))
	t.set_color("caret_color", "LineEdit", RED)
	t.set_color("selection_color", "LineEdit", Color(SKY, 0.5))
	t.set_stylebox("normal", "LineEdit", _box(CREAM, NAVY, 4, 8, 3, Vector2(14, 8)))
	t.set_stylebox("focus", "LineEdit", _box(Color.TRANSPARENT, SKY, 3, 10, 0))
	t.set_stylebox("read_only", "LineEdit", _box(Color(CREAM, 0.6), NAVY, 4, 8, 0, Vector2(14, 8)))

	# Bars
	t.set_stylebox("background", "ProgressBar", _box(NAVY, NAVY, 3, 8, 0, Vector2.ZERO))
	t.set_stylebox("fill", "ProgressBar", _box(GOLD, NAVY, 3, 8, 0, Vector2.ZERO))
	t.set_color("font_color", "ProgressBar", CREAM)
	t.set_font_size("font_size", "ProgressBar", 14)
	t.add_type(&"AlarmBar")
	t.set_type_variation(&"AlarmBar", &"ProgressBar")
	t.set_stylebox("background", &"AlarmBar", _box(Color(NAVY, 0.85), CREAM, 3, 10, 3, Vector2.ZERO))
	t.set_stylebox("fill", &"AlarmBar", _box(RED, CREAM, 3, 10, 0, Vector2.ZERO))
	t.add_type(&"CooldownBar")
	t.set_type_variation(&"CooldownBar", &"ProgressBar")
	t.set_stylebox("background", &"CooldownBar", _box(NAVY, NAVY, 2, 4, 0, Vector2.ZERO))
	t.set_stylebox("fill", &"CooldownBar", _box(SKY, NAVY, 2, 4, 0, Vector2.ZERO))

	# Sliders, checkboxes, separators, tooltips
	t.set_stylebox("slider", "HSlider", _box(NAVY, CREAM, 2, 6, 0, Vector2(0, 4)))
	t.set_stylebox("grabber_area", "HSlider", _box(GOLD, CREAM, 2, 6, 0, Vector2(0, 4)))
	t.set_stylebox("grabber_area_highlight", "HSlider", _box(GOLD_HI, CREAM, 2, 6, 0, Vector2(0, 4)))
	t.set_color("font_color", "CheckBox", CREAM)
	t.set_font("font", "CheckBox", body_black)
	var sep := StyleBoxLine.new()
	sep.color = Color(GOLD, 0.6)
	sep.thickness = 3
	t.set_stylebox("separator", "HSeparator", sep)
	t.set_stylebox("panel", "TooltipPanel", _box(NAVY, GOLD, 3, 8, 3, Vector2(10, 6)))
	t.set_color("font_color", "TooltipLabel", CREAM)

	# Containers
	t.set_constant("separation", "VBoxContainer", 12)
	t.set_constant("separation", "HBoxContainer", 12)
	return t


# ---------------------------------------------------------------- helpers

func _save(root: Control, name: String) -> void:
	_own(root, root)
	var ps := PackedScene.new()
	var err: int = ps.pack(root)
	if err == OK:
		err = ResourceSaver.save(ps, DIR + "examples/%s.tscn" % name)
	print("scene ", name, ": ", err)
	root.free()


func _own(owner_node: Node, n: Node) -> void:
	for c: Node in n.get_children():
		c.owner = owner_node
		_own(owner_node, c)


func _root(name: String, halftone: bool = true) -> Control:
	var r := Control.new()
	r.name = name
	r.theme = theme
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if halftone:
		var bg := ColorRect.new()
		bg.name = "Background"
		bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var m := ShaderMaterial.new()
		m.shader = load(DIR + "shaders/halftone_bg.gdshader")
		bg.material = m
		bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.add_child(bg)
	return r


func _add(parent: Node, n: Node, name: String = "") -> Node:
	if name != "":
		n.name = name
	parent.add_child(n)
	return n


func _label(parent: Node, text: String, variation: StringName = &"", align: int = HORIZONTAL_ALIGNMENT_LEFT, name: String = "") -> Label:
	var l := Label.new()
	l.text = text
	l.theme_type_variation = variation
	l.horizontal_alignment = align
	return _add(parent, l, name)


func _button(parent: Node, text: String, variation: StringName = &"", name: String = "") -> Button:
	var b := Button.new()
	b.text = text
	b.theme_type_variation = variation
	b.custom_minimum_size = Vector2(0, 64)
	return _add(parent, b, name)


func _icon(parent: Node, file: String, size: float, tint: Color = Color.WHITE, name: String = "") -> TextureRect:
	var tr := TextureRect.new()
	tr.texture = load(DIR + "icons/%s.svg" % file)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.custom_minimum_size = Vector2(size, size)
	tr.modulate = tint
	return _add(parent, tr, name)


func _vbox(parent: Node, sep: int = -1, name: String = "") -> VBoxContainer:
	var b := VBoxContainer.new()
	if sep >= 0:
		b.add_theme_constant_override("separation", sep)
	return _add(parent, b, name)


func _hbox(parent: Node, sep: int = -1, name: String = "") -> HBoxContainer:
	var b := HBoxContainer.new()
	if sep >= 0:
		b.add_theme_constant_override("separation", sep)
	return _add(parent, b, name)


func _panel(parent: Node, variation: StringName = &"", name: String = "") -> PanelContainer:
	var p := PanelContainer.new()
	p.theme_type_variation = variation
	return _add(parent, p, name)


func _anchor(c: Control, preset: int, pos: Vector2 = Vector2.ZERO) -> void:
	c.set_anchors_and_offsets_preset(preset, Control.PRESET_MODE_MINSIZE)
	c.position += pos
	match preset:
		Control.PRESET_CENTER_TOP, Control.PRESET_CENTER_BOTTOM, Control.PRESET_CENTER:
			c.grow_horizontal = Control.GROW_DIRECTION_BOTH
	match preset:
		Control.PRESET_CENTER_BOTTOM, Control.PRESET_BOTTOM_LEFT, Control.PRESET_BOTTOM_RIGHT:
			c.grow_vertical = Control.GROW_DIRECTION_BEGIN
		Control.PRESET_CENTER, Control.PRESET_CENTER_LEFT, Control.PRESET_CENTER_RIGHT:
			c.grow_vertical = Control.GROW_DIRECTION_BOTH
	match preset:
		Control.PRESET_TOP_RIGHT, Control.PRESET_BOTTOM_RIGHT, Control.PRESET_CENTER_RIGHT:
			c.grow_horizontal = Control.GROW_DIRECTION_BEGIN


func _center_box(parent: Node, width: float, name: String = "Center") -> VBoxContainer:
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_add(parent, cc, name)
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(width, 0)
	cc.add_child(v)
	return v


func _field(parent: Node, label: String, value: String, placeholder: String = "") -> LineEdit:
	_label(parent, label, &"SubtleLabel")
	var e := LineEdit.new()
	e.text = value
	e.placeholder_text = placeholder
	e.name = label.replace(" ", "") + "Edit"
	parent.add_child(e)
	return e


# ---------------------------------------------------------------- scenes

func _main_menu() -> Control:
	var r := _root("MainMenu")
	var v := _center_box(r, 520)
	v.add_theme_constant_override("separation", 14)
	var logo := Control.new()
	logo.custom_minimum_size = Vector2(520, 230)
	_add(v, logo, "Logo")
	var burst := _icon(logo, "logo_burst", 0, Color.WHITE, "Burst")
	burst.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var title := _label(logo, "CAPERS", &"TitleLabel", HORIZONTAL_ALIGNMENT_CENTER, "Title")
	title.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.rotation_degrees = -4
	title.pivot_offset = Vector2(260, 115)
	_label(v, "Caper = heist.  Cape = hero.", &"SubHeaderLabel", HORIZONTAL_ALIGNMENT_CENTER, "Tagline")
	var buttons := _vbox(v, 16, "Buttons")
	buttons.custom_minimum_size = Vector2(380, 0)
	buttons.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_button(buttons, "PLAY", &"", "PlayButton")
	_button(buttons, "SETTINGS", &"GhostButton", "SettingsButton")
	_button(buttons, "CREDITS", &"GhostButton", "CreditsButton")
	_button(buttons, "QUIT", &"DangerButton", "QuitButton")
	var foot := _label(r, "v0.1 slice  ·  1-4 heroes online", &"SubtleLabel", HORIZONTAL_ALIGNMENT_RIGHT, "Version")
	_anchor(foot, Control.PRESET_BOTTOM_RIGHT, Vector2(-20, -14))
	return r


func _host_join() -> Control:
	var r := _root("HostJoin")
	var v := _center_box(r, 1040)
	v.add_theme_constant_override("separation", 24)
	_label(v, "ASSEMBLE THE CREW", &"HeaderLabel", HORIZONTAL_ALIGNMENT_CENTER, "Header")
	var row := _hbox(v, 32, "Columns")
	var hp := _panel(row, &"", "HostPanel")
	hp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var hv := _vbox(hp, 10)
	_label(hv, "HOST A HEIST", &"SubHeaderLabel")
	_label(hv, "Your friends join you. You're the host.", &"SubtleLabel")
	_field(hv, "Hero name", "Kiko")
	_field(hv, "Port", "7777")
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 8)
	hv.add_child(spacer)
	_button(hv, "HOST", &"", "HostButton")
	var jp := _panel(row, &"", "JoinPanel")
	jp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var jv := _vbox(jp, 10)
	_label(jv, "JOIN THE CREW", &"SubHeaderLabel")
	_label(jv, "Ask the host for their IP (or Tailscale address).", &"SubtleLabel")
	_field(jv, "Hero name", "Kiko")
	var ipr := _hbox(jv, 12)
	var ipv := _vbox(ipr, 6)
	ipv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_field(ipv, "Host IP", "", "100.64.0.12")
	var pv := _vbox(ipr, 6)
	pv.custom_minimum_size = Vector2(120, 0)
	_field(pv, "Port", "7777")
	_button(jv, "JOIN", &"", "JoinButton")
	var bottom := _hbox(v, 12, "Bottom")
	_button(bottom, "BACK", &"GhostButton", "BackButton").custom_minimum_size = Vector2(180, 56)
	var status := _label(bottom, "Status: not connected", &"SubtleLabel", HORIZONTAL_ALIGNMENT_RIGHT, "StatusLabel")
	status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return r


func _player_card(parent: Node, idx: int, pname: String, is_host: bool, ready: bool, power_a: String, power_b: String) -> void:
	var card := _panel(parent, &"CardPanel", "Player%d" % (idx + 1))
	card.custom_minimum_size = Vector2(250, 330)
	var sb: StyleBoxFlat = theme.get_stylebox("panel", &"CardPanel").duplicate()
	sb.border_color = PLAYER_COLORS[idx]
	card.add_theme_stylebox_override("panel", sb)
	var v := _vbox(card, 10)
	var top := _hbox(v, 6)
	var badge := _label(top, "P%d" % (idx + 1), &"SubHeaderLabel")
	badge.add_theme_color_override("font_color", PLAYER_COLORS[idx])
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(sp)
	if is_host:
		_icon(top, "host_crown", 36, Color.WHITE, "HostCrown")
	_icon(v, "player", 110, PLAYER_COLORS[idx], "Portrait").size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_label(v, pname, &"HeaderLabel", HORIZONTAL_ALIGNMENT_CENTER, "NameLabel").add_theme_font_size_override("font_size", 36)
	var powers := _hbox(v, 8, "Powers")
	powers.alignment = BoxContainer.ALIGNMENT_CENTER
	_icon(powers, power_a, 40)
	_icon(powers, power_b, 40)
	var st := _hbox(v, 8, "Status")
	st.alignment = BoxContainer.ALIGNMENT_CENTER
	_icon(st, "ready_check" if ready else "not_ready", 30)
	var sl := _label(st, "READY!" if ready else "Picking a cape...", &"HudLabel" if ready else &"SubtleLabel")
	if ready:
		sl.add_theme_color_override("font_color", GREEN)


func _lobby() -> Control:
	var r := _root("Lobby")
	var v := _center_box(r, 1120)
	v.add_theme_constant_override("separation", 22)
	var head := _hbox(v, 16, "Header")
	_label(head, "THE CREW  3/4", &"HeaderLabel", HORIZONTAL_ALIGNMENT_LEFT, "CrewLabel")
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(sp)
	var addr := _panel(head, &"HudPanel", "Address")
	_label(addr, "Hosting on 100.64.0.12 : 7777", &"HudLabel")
	var cards := _hbox(v, 22, "Cards")
	cards.alignment = BoxContainer.ALIGNMENT_CENTER
	_player_card(cards, 0, "Kiko", true, true, "power_empty", "power_empty")
	_player_card(cards, 1, "Moth", false, true, "power_empty", "power_empty")
	_player_card(cards, 2, "Dr. Dee", false, false, "power_empty", "power_empty")
	var empty := _panel(cards, &"EmptyCardPanel", "Player4")
	empty.custom_minimum_size = Vector2(250, 330)
	var ev := _vbox(empty, 10)
	ev.alignment = BoxContainer.ALIGNMENT_CENTER
	_icon(ev, "player", 90, Color(CREAM, 0.25)).size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var wl := _label(ev, "Waiting for a hero...", &"SubtleLabel", HORIZONTAL_ALIGNMENT_CENTER)
	wl.autowrap_mode = TextServer.AUTOWRAP_WORD
	_label(v, "Powers are stolen in the vault. Everyone starts with empty slots.", &"SubtleLabel", HORIZONTAL_ALIGNMENT_CENTER, "Hint")
	var bottom := _hbox(v, 16, "Bottom")
	_button(bottom, "LEAVE", &"GhostButton", "LeaveButton").custom_minimum_size = Vector2(180, 64)
	var sp2 := Control.new()
	sp2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.add_child(sp2)
	_button(bottom, "READY", &"GhostButton", "ReadyButton").custom_minimum_size = Vector2(200, 64)
	_button(bottom, "START THE HEIST", &"", "StartButton").custom_minimum_size = Vector2(320, 64)
	return r


func _power_slot(parent: Node, idx: int, key: String, icon: String, pname: String, cooldown: float) -> void:
	var col := _vbox(parent, 6, "Slot%d" % idx)
	var p := _panel(col, &"SlotPanel", "Slot%dPanel" % idx)
	p.custom_minimum_size = Vector2(96, 96)
	var inner := Control.new()
	inner.custom_minimum_size = Vector2(76, 76)
	p.add_child(inner)
	var ic := _icon(inner, icon, 76, Color.WHITE, "Slot%dIcon" % idx)
	ic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var k := _label(inner, key, &"KeyCap", HORIZONTAL_ALIGNMENT_CENTER, "Slot%dKey" % idx)
	k.position = Vector2(-20, -22)
	var name_l := _label(col, pname, &"HudSmallLabel", HORIZONTAL_ALIGNMENT_CENTER, "Slot%dName" % idx)
	name_l.custom_minimum_size = Vector2(96, 0)
	var bar := ProgressBar.new()
	bar.theme_type_variation = &"CooldownBar"
	bar.custom_minimum_size = Vector2(96, 10)
	bar.show_percentage = false
	bar.value = cooldown
	_add(col, bar, "Slot%dCooldown" % idx)
	bar.unique_name_in_owner = true


func _hud() -> Control:
	var r := _root("HudExample", false)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Stand-in for the 3D view so the example reads on its own. Delete when hooked up.
	var fake := ColorRect.new()
	fake.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fake.color = Color("3a4a6b")
	_add(r, fake, "FakeWorld_DeleteMe")
	var floor_r := ColorRect.new()
	floor_r.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	floor_r.offset_top = -300
	floor_r.color = Color("53607d")
	_add(fake, floor_r, "Floor")

	# Top left: crew
	var crew := _panel(r, &"HudPanel", "Crew")
	_anchor(crew, Control.PRESET_TOP_LEFT, Vector2(16, 16))
	var cv := _vbox(crew, 4)
	var names: Array[String] = ["Kiko", "Moth", "Dr. Dee", "Pip"]
	var notes: Array[String] = ["", "", "KNOCKED OUT 7s", ""]
	for i: int in 4:
		var row := _hbox(cv, 8, "Crew%d" % (i + 1))
		_icon(row, "knocked_out" if notes[i] != "" else "player", 26, Color.WHITE if notes[i] != "" else PLAYER_COLORS[i])
		var nl := _label(row, names[i], &"HudLabel")
		nl.add_theme_color_override("font_color", PLAYER_COLORS[i])
		if notes[i] != "":
			_label(row, notes[i], &"HudSmallLabel").add_theme_color_override("font_color", RED_HI)

	# Top center: phase + timer
	var tc := _vbox(r, 0, "PhaseTimer")
	_anchor(tc, Control.PRESET_CENTER_TOP, Vector2(0, 10))
	_label(tc, "THE GETAWAY", &"SubHeaderLabel", HORIZONTAL_ALIGNMENT_CENTER, "PhaseLabel")
	var tr := _hbox(tc, 8, "TimerRow")
	tr.alignment = BoxContainer.ALIGNMENT_CENTER
	_icon(tr, "timer", 44)
	var tv := _label(tr, "01:29", &"BigNumberLabel", HORIZONTAL_ALIGNMENT_CENTER, "TimerValue")
	tv.unique_name_in_owner = true
	_label(tc, "LAIR COLLAPSING", &"HudSmallLabel", HORIZONTAL_ALIGNMENT_CENTER, "TimerCaption").add_theme_color_override("font_color", RED_HI)

	# Top right: alarm
	var al := _panel(r, &"HudPanel", "Alarm")
	_anchor(al, Control.PRESET_TOP_RIGHT, Vector2(-16, 16))
	var ah := _hbox(al, 10)
	_icon(ah, "alarm", 44)
	var av := _vbox(ah, 4)
	_label(av, "ALARM", &"HudLabel")
	var bar := ProgressBar.new()
	bar.theme_type_variation = &"AlarmBar"
	bar.custom_minimum_size = Vector2(220, 22)
	bar.show_percentage = false
	bar.value = 62
	_add(av, bar, "AlarmBar")
	bar.unique_name_in_owner = true
	_label(av, "Guards are suspicious", &"HudSmallLabel", HORIZONTAL_ALIGNMENT_LEFT, "AlarmCaption")

	# Center: crosshair
	var ch := _label(r, "+", &"HudLabel", HORIZONTAL_ALIGNMENT_CENTER, "Crosshair")
	ch.add_theme_font_size_override("font_size", 28)
	_anchor(ch, Control.PRESET_CENTER)

	# Lower center: fusion prompt and interact prompt
	var prompts := _vbox(r, 10, "Prompts")
	_anchor(prompts, Control.PRESET_CENTER_BOTTOM, Vector2(0, -190))
	var fp := _panel(prompts, &"PromptPanel", "FusionPrompt")
	fp.unique_name_in_owner = true
	fp.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	fp.pivot_offset = Vector2(230, 28)
	var fh := _hbox(fp, 10)
	_icon(fh, "fusion", 48)
	_label(fh, "F", &"KeyCap").size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var fl := _label(fh, "HIGH-FIVE MOTH:  POCKET ROCKET!", &"PromptLabel")
	fl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var ip := _panel(prompts, &"HudPanel", "InteractPrompt")
	ip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var ih := _hbox(ip, 8)
	_label(ih, "E", &"KeyCap")
	_label(ih, "Grab the Stretch canister", &"HudLabel")

	# Bottom center: power slots
	var slots := _hbox(r, 18, "PowerSlots")
	_anchor(slots, Control.PRESET_CENTER_BOTTOM, Vector2(0, -18))
	_power_slot(slots, 1, "LMB", "power_shrink", "SHRINK", 100)
	_power_slot(slots, 2, "RMB", "power_stretch", "STRETCH", 40)

	# Bottom left: loot + package, bottom right: fps
	var loot := _panel(r, &"HudPanel", "Loot")
	_anchor(loot, Control.PRESET_BOTTOM_LEFT, Vector2(16, -16))
	var lh := _hbox(loot, 8)
	_icon(lh, "loot", 32)
	_label(lh, "$12,400", &"HudLabel")
	_icon(lh, "package", 32)
	_label(lh, "Scientist: with Pip", &"HudSmallLabel").size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var fps := _label(r, "144 FPS", &"HudSmallLabel", HORIZONTAL_ALIGNMENT_RIGHT, "Fps")
	_anchor(fps, Control.PRESET_BOTTOM_RIGHT, Vector2(-16, -12))

	r.set_script(load(DIR + "examples/hud_demo.gd"))
	return r


func _pause() -> Control:
	var r := _root("PauseMenu", false)
	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(NAVY, 0.72)
	_add(r, dim, "Dim")
	var v := _center_box(r, 460)
	var p := _panel(v, &"", "Panel")
	var pv := _vbox(p, 16)
	_label(pv, "PAUSED?", &"HeaderLabel", HORIZONTAL_ALIGNMENT_CENTER, "Header").add_theme_font_size_override("font_size", 64)
	var note := _label(pv, "Not really. It's online. The heist keeps going without you.", &"SubtleLabel", HORIZONTAL_ALIGNMENT_CENTER, "Note")
	note.autowrap_mode = TextServer.AUTOWRAP_WORD
	note.custom_minimum_size = Vector2(380, 0)
	pv.add_child(HSeparator.new())
	_button(pv, "RESUME", &"", "ResumeButton")
	_button(pv, "SETTINGS", &"GhostButton", "SettingsButton")
	_button(pv, "LEAVE HEIST", &"DangerButton", "LeaveButton")
	return r


func _results() -> Control:
	var r := _root("Results")
	var v := _center_box(r, 1000)
	v.add_theme_constant_override("separation", 20)
	var paper := _panel(v, &"PaperPanel", "FrontPage")
	var pv := _vbox(paper, 8)
	var mast := _hbox(pv, 10, "Masthead")
	_label(mast, "THE DAILY CAPE", &"PaperMasthead", HORIZONTAL_ALIGNMENT_LEFT, "Paper")
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mast.add_child(sp)
	_label(mast, "LATE EDITION  ·  25¢", &"PaperLabel", HORIZONTAL_ALIGNMENT_RIGHT).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var rule := HSeparator.new()
	var line := StyleBoxLine.new()
	line.color = NAVY
	line.thickness = 4
	rule.add_theme_stylebox_override("separator", line)
	pv.add_child(rule)
	var hl := _label(pv, "HEROES ROB VILLAIN, MUSEUM LEFT IN RUINS", &"PaperHeadline", HORIZONTAL_ALIGNMENT_LEFT, "Headline")
	hl.autowrap_mode = TextServer.AUTOWRAP_WORD
	var sub := _label(pv, "\"I only went in for the Stretch canister,\" says hero seen tangled in a chandelier.", &"PaperLabel", HORIZONTAL_ALIGNMENT_LEFT, "Subhead")
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD
	var cols := _hbox(pv, 30, "Columns")
	var stats := GridContainer.new()
	stats.columns = 2
	stats.add_theme_constant_override("h_separation", 24)
	stats.add_theme_constant_override("v_separation", 4)
	_add(cols, stats, "Stats")
	for pair: Array in [["Escape time", "03:41"], ["Loot", "$12,400"], ["Alarms tripped", "3"], ["Fusions found", "2 / 40"], ["Escape used", "Zipline"]]:
		_label(stats, pair[0], &"PaperLabel")
		_label(stats, pair[1], &"PaperLabel").add_theme_font_override("font", body_black)
	var awards := _vbox(cols, 4, "Awards")
	awards.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_label(awards, "CREW AWARDS", &"PaperMasthead").add_theme_font_size_override("font_size", 26)
	var aw: Array = [["Kiko", "Most dramatic fall"], ["Moth", "Fused with everyone"], ["Dr. Dee", "Napped in a display case"], ["Pip", "Carried the scientist"]]
	for i: int in aw.size():
		var row := _hbox(awards, 8)
		_icon(row, "player", 26, PLAYER_COLORS[i])
		var n := _label(row, aw[i][0], &"PaperLabel")
		n.add_theme_font_override("font", body_black)
		_label(row, "· " + aw[i][1], &"PaperLabel")
	var buttons := _hbox(v, 16, "Buttons")
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	_button(buttons, "BACK TO LOBBY", &"GhostButton", "LobbyButton").custom_minimum_size = Vector2(280, 64)
	_button(buttons, "PLAY AGAIN", &"", "AgainButton").custom_minimum_size = Vector2(280, 64)
	return r
