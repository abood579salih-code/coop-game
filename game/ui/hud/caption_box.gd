class_name CaptionBox
extends ScaledLayer
## THE caption box (UX_DIRECTION 3.10), shared by level 00 and level 01. Pure presentation: story_captions.gd (queue rules)
## and the tutorial director call show_line() / hide_line(); nothing else draws captions.
## Bottom centre, bottom edge 120 px above the screen bottom, max 2 lines, 32 px Nunito on a navy comic box, a 64 px sticker
## portrait on the left edge and the speaker's name on a coloured skewed tab. Size 100/125/150% and background on/off come
## from HudSettings.
##
##     var cb: CaptionBox = CaptionBox.new(); add_child(cb)
##     cb.show_line("Auntie Static", "Morning, capes.")      # speaker colour comes from SPEAKER_COLORS
##     cb.hide_line()

const SPEAKER_COLORS: Dictionary = {
	"auntie static": Color("f5b800"), "static": Color("f5b800"), "auntie": Color("f5b800"),
	"collector": Color("e63946"), "the collector": Color("e63946"),
	"guard": Color("8d96b5"), "brenda": Color("fff4d6"), "narrator": Color("fff4d6"),
}
const MAX_WIDTH: float = 1040.0
const BOTTOM_GAP: float = 120.0

var _box: Control
var _panel: PanelContainer
var _text: Label
var _tab: PanelContainer
var _tab_label: Label
var _portrait: Control
var _initial: Label
var _portrait_tex: TextureRect
var _color: Color = Comic.CREAM
var _showing: bool = false


func _ready() -> void:
	layer = 30
	HudSettings.ensure_loaded()
	make_root()
	_box = Control.new()
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.visible = false
	root.add_child(_box)
	_panel = Comic.panel(&"ComicNavy")
	_box.add_child(_panel)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	_panel.add_child(row)
	_portrait = Control.new()
	_portrait.custom_minimum_size = Vector2(64, 64)
	_portrait.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_portrait.draw.connect(_draw_portrait)
	row.add_child(_portrait)
	_portrait_tex = TextureRect.new()
	_portrait_tex.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_portrait_tex.offset_left = 5
	_portrait_tex.offset_top = 5
	_portrait_tex.offset_right = -5
	_portrait_tex.offset_bottom = -5
	_portrait_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_portrait.add_child(_portrait_tex)
	_initial = Comic.label(_portrait, "", &"HudCooldown")
	_initial.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_initial.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_initial.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_text = Comic.label(row, "", &"CaptionText")
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.max_lines_visible = 2
	_text.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_text.custom_minimum_size.x = 600.0
	_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tab = Comic.panel(&"ComicChip")
	_box.add_child(_tab)
	_tab_label = Comic.label(_tab, "", &"CaptionSpeaker")


func _on_rescaled() -> void:
	if _showing:
		_place()


static func speaker_color(speaker: String) -> Color:
	var key: String = speaker.strip_edges().to_lower()
	for k: String in SPEAKER_COLORS:
		if key == k or key.begins_with(k):
			return SPEAKER_COLORS[k]
	return Comic.CREAM


## Show a line. portrait is optional (a 64 px sticker); without one the speaker's initial sits on a coloured disc.
func show_line(speaker: String, text: String, portrait: Texture2D = null, color: Color = Color(0, 0, 0, 0)) -> void:
	if _box == null:
		return
	_color = color if color.a > 0.0 else speaker_color(speaker)
	_text.text = text
	_tab_label.text = speaker.to_upper()
	_tab.visible = speaker != ""
	_portrait.visible = speaker != ""
	_portrait_tex.texture = portrait
	_initial.text = speaker.left(1).to_upper() if portrait == null else ""
	_initial.add_theme_color_override(&"font_color", Comic.INK)
	_initial.add_theme_color_override(&"font_outline_color", Color(1, 1, 1, 0))
	_panel.self_modulate.a = 1.0 if HudSettings.caption_background else 0.0
	var st: StyleBoxFlat = (_tab.get_theme_stylebox(&"panel") as StyleBoxFlat).duplicate()
	st.bg_color = _color
	_tab.add_theme_stylebox_override(&"panel", st)
	_portrait.queue_redraw()
	var was: bool = _showing
	_showing = true
	_box.visible = true
	_place.call_deferred()
	if not was:
		Comic.pop_in(_box)


func hide_line() -> void:
	if _box == null or not _showing:
		return
	_showing = false
	Comic.fade_out(_box)


func is_showing() -> bool:
	return _showing


## Lines of text the label wraps to (tests: never more than 2).
## Top of the box including the speaker tab, in this layer's scaled coordinates (for HUD pieces that must stay clear of it).
func top_y() -> float:
	return _box.position.y - _box.size.y * (_box.scale.y - 1.0) - 36.0 if _box != null else 99999.0


func visible_lines() -> int:
	return mini(_text.get_line_count(), 2) if _text != null else 0


func _place() -> void:
	if _box == null:
		return
	var cs: Vector2 = canvas_size()
	var sc: float = HudSettings.caption_scale
	_panel.custom_minimum_size = Vector2.ZERO
	_text.custom_minimum_size.x = clampf(_text.get_theme_font(&"font").get_string_size(_text.text, HORIZONTAL_ALIGNMENT_LEFT, -1, _text.get_theme_font_size(&"font_size")).x + 8.0, 200.0, MAX_WIDTH - 140.0)
	_panel.size = _panel.get_combined_minimum_size()
	var sz: Vector2 = _panel.size
	_box.size = sz
	_box.scale = Vector2(sc, sc)
	_box.pivot_offset = Vector2(sz.x * 0.5, sz.y)
	_box.position = Vector2((cs.x - sz.x) * 0.5, cs.y - BOTTOM_GAP - sz.y)
	_panel.position = Vector2.ZERO
	_tab.size = _tab.get_combined_minimum_size()
	_tab.position = Vector2(56.0, -_tab.size.y + 6.0)


func _draw_portrait() -> void:
	var r: Rect2 = Rect2(Vector2.ZERO, _portrait.size)
	_portrait.draw_rect(Rect2(r.position + Vector2(3, 3), r.size), Comic.INK)
	_portrait.draw_rect(r, Comic.INK)
	_portrait.draw_rect(r.grow(-4.0), _color)
	_portrait.draw_line(Vector2(8, 8), Vector2(r.size.x - 10, 8), Color(1, 1, 1, 0.85), 2.0)
