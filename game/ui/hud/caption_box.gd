class_name CaptionBox
extends ScaledLayer
## THE caption box (UX_DIRECTION 3.10), shared by level 00 and level 01. Pure presentation: story_captions.gd (queue rules)
## and the tutorial director call show_line() / hide_line(); nothing else draws captions.
## HUD_STYLE_V2 5.2: a PlateInk, max 1000 px wide, centred, bottom edge at y = 936 of the 1920 x 1080 canvas, 2 lines max at
## 32 px (TCaption), a speaker tab (PlateGold recoloured to the speaker) overlapping the top-left, and the stripe and offset
## plate in the speaker colour. No portrait. Size 100/125/150% and background on/off come from HudSettings.
##
##     var cb: CaptionBox = CaptionBox.new(); add_child(cb)
##     cb.show_line("Auntie Static", "Morning, capes.")      # speaker colour comes from SPEAKER_COLORS
##     cb.hide_line()

const SPEAKER_COLORS: Dictionary = {
	"auntie static": Color("f5b800"), "static": Color("f5b800"), "auntie": Color("f5b800"),
	"collector": Color("e63946"), "the collector": Color("e63946"),
	"guard": Color("e63946"), "brenda": Color("f5b800"), "narrator": Color("fff4d6"),
}
const MAX_WIDTH: float = 1000.0
const BOTTOM_EDGE: float = 936.0 ## y of the face's bottom edge
const LINE_HEIGHT: float = 42.0
const PAD_X: float = 28.0
const PAD_Y: float = 16.0
const STRIPE: float = 8.0
const TAB_HEIGHT: float = 34.0
const TAB_OVERLAP: float = 6.0
const TAB_INSET: float = 16.0
const TEXT_SLACK: float = 6.0
const GROUP: StringName = &"caption_box"

var _box: Control
var _plate: Control
var _text: Label
var _tab: Control
var _tab_label: Label
var _color: Color = Comic.CREAM
var _speaker: String = ""
var _showing: bool = false
var _motion: Tween
var _height: float = 0.0 ## current plate height (tweened on a resize)
var _size_tween: Tween


func _ready() -> void:
	layer = 30
	add_to_group(GROUP)
	HudSettings.ensure_loaded()
	make_root()
	_box = Control.new()
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.visible = false
	root.add_child(_box)
	_plate = Comic.plate(&"PlateInk", Comic.CREAM)
	_box.add_child(_plate)
	_text = Comic.label(Comic.plate_content(_plate), "", &"TCaption")
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.max_lines_visible = 2
	_text.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_text.add_theme_constant_override(&"line_spacing", int(LINE_HEIGHT - _text.get_theme_font(&"font").get_height(Comic.T_CAPTION)))
	_tab = Comic.plate(&"PlateGold", Comic.INK)
	_box.add_child(_tab)
	var tc: MarginContainer = Comic.plate_content(_tab)
	tc.add_theme_constant_override(&"margin_top", 2)
	tc.add_theme_constant_override(&"margin_bottom", 2)
	_tab_label = Comic.label(tc, "", &"TLabel")
	_tab_label.add_theme_color_override(&"font_color", Comic.INK)


func _on_rescaled() -> void:
	if _showing:
		_place()


static func speaker_color(speaker: String) -> Color:
	var key: String = speaker.strip_edges().to_lower()
	for k: String in SPEAKER_COLORS:
		if key == k or key.begins_with(k):
			return SPEAKER_COLORS[k]
	return Comic.CREAM


## Show a line. `_portrait` is kept for old callers and ignored (no portrait square until real sticker art exists).
func show_line(speaker: String, text: String, _portrait: Texture2D = null, color: Color = Color(0, 0, 0, 0)) -> void:
	if _box == null:
		return
	var same: bool = _showing and speaker == _speaker
	_speaker = speaker
	_color = color if color.a > 0.0 else speaker_color(speaker)
	_text.text = text
	_tab_label.text = speaker.to_upper()
	_tab.visible = speaker != ""
	var fs: StyleBoxFlat = Comic.plate_face(_plate).get_theme_stylebox(&"panel") as StyleBoxFlat
	fs.border_color = _color
	Comic.plate_set_accent(_plate, _color)
	var ts: StyleBoxFlat = Comic.plate_face(_tab).get_theme_stylebox(&"panel") as StyleBoxFlat
	ts.bg_color = _color
	Comic.plate_set_accent(_tab, Comic.INK)
	var shown: float = 1.0 if HudSettings.caption_background else 0.0
	for n: String in ["Offset", "Face", "Fade"]:
		(_plate.get_node(n) as CanvasItem).self_modulate.a = shown
	_place()
	if same:
		if not Comic.reduce_motion():
			_text.modulate.a = 0.0
			_text.create_tween().tween_property(_text, "modulate:a", 1.0, 0.08) # same speaker: cross-fade, box only resizes
		return
	_showing = true
	_text.modulate.a = 1.0
	_box.visible = true
	_kill_motion()
	_motion = _box.create_tween().set_parallel(true)
	_box.modulate.a = 0.0
	_motion.tween_property(_box, "modulate:a", 1.0, 0.12)
	if not Comic.reduce_motion():
		_plate.position.y = 8.0
		_motion.tween_property(_plate, "position:y", 0.0, 0.12).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if _tab.visible:
		_tab.modulate.a = 0.0
		_motion.tween_callback(Comic.pop_in.bind(_tab)).set_delay(0.06)


func hide_line() -> void:
	if _box == null or not _showing:
		return
	_showing = false
	_speaker = ""
	_kill_motion()
	_motion = _box.create_tween()
	_motion.tween_property(_box, "modulate:a", 0.0, 0.1)
	_motion.tween_callback(func() -> void: _box.visible = false)


func is_showing() -> bool:
	return _showing


## Top of the box including the speaker tab, in this layer's canvas coordinates (for HUD pieces that must stay clear of it).
func top_y() -> float:
	return _box.position.y - _box.size.y * (_box.scale.y - 1.0) - (TAB_HEIGHT - TAB_OVERLAP) if _box != null else 99999.0


## Lines of text the label wraps to (tests: never more than 2).
func visible_lines() -> int:
	return mini(_text.get_line_count(), 2) if _text != null else 0


func _kill_motion() -> void:
	if _motion != null and _motion.is_valid():
		_motion.kill()


func _place() -> void:
	if _box == null:
		return
	var cs: Vector2 = canvas_size()
	var sc: float = HudSettings.caption_scale
	var font: Font = _text.get_theme_font(&"font")
	var fs: int = _text.get_theme_font_size(&"font_size")
	var one: float = font.get_string_size(_text.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 8.0
	var extra: float = 0.07 * (2.0 * LINE_HEIGHT + 2.0 * PAD_Y) # slanted ends clear the text; grows for two lines
	var pad: float = PAD_X + extra
	var tw: float = clampf(one, 200.0, MAX_WIDTH - 2.0 * pad - STRIPE)
	var lines: int = clampi(roundi(font.get_multiline_string_size(_text.text, HORIZONTAL_ALIGNMENT_LEFT, tw, fs).y / font.get_height(fs)), 1, 2)
	var h: float = lines * LINE_HEIGHT + 2.0 * PAD_Y
	pad = PAD_X + 0.07 * h
	var c: MarginContainer = Comic.plate_content(_plate)
	c.add_theme_constant_override(&"margin_left", int(pad + STRIPE))
	c.add_theme_constant_override(&"margin_right", int(pad))
	c.add_theme_constant_override(&"margin_top", int(PAD_Y - TEXT_SLACK * 0.5))
	c.add_theme_constant_override(&"margin_bottom", int(PAD_Y - TEXT_SLACK * 0.5))
	# The label needs a few px beyond lines * LINE_HEIGHT or it trims the last line with an ellipsis (negative line_spacing).
	_text.custom_minimum_size = Vector2(tw, lines * LINE_HEIGHT + TEXT_SLACK)
	var sz: Vector2 = Vector2(tw + 2.0 * pad + STRIPE, h) # 74 px for one line, 116 for two
	_target_size = sz
	_cs = cs
	_scale = sc
	if _height <= 0.0 or not _box.visible or Comic.reduce_motion() or _height == h:
		_height = h
		_apply_size(sz)
	else:
		if _size_tween != null and _size_tween.is_valid():
			_size_tween.kill()
		_size_tween = create_tween()
		_size_tween.tween_method(func(v: float) -> void: _apply_size(Vector2(_target_size.x, v)), _height, h, 0.12).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_size_tween.tween_callback(func() -> void: _height = _target_size.y)
	_place_tab()


var _target_size: Vector2 = Vector2.ZERO
var _cs: Vector2 = Vector2(1920, 1080)
var _scale: float = 1.0


func _apply_size(sz: Vector2) -> void:
	_plate.custom_minimum_size = sz
	_plate.size = sz
	_plate.position = Vector2.ZERO
	_box.size = sz
	_box.scale = Vector2(_scale, _scale)
	_box.pivot_offset = Vector2(sz.x * 0.5, sz.y)
	_box.position = Vector2((_cs.x - sz.x) * 0.5, BOTTOM_EDGE - sz.y)


func _place_tab() -> void:
	var tsz: Vector2 = _tab.get_combined_minimum_size()
	_tab.size = Vector2(tsz.x, TAB_HEIGHT)
	_tab.position = Vector2(TAB_INSET, TAB_OVERLAP - TAB_HEIGHT)

