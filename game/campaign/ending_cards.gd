class_name EndingCards
extends CanvasLayer
## Plays an ending: the ordered cards from EndingSequence.cards() on a navy stage with Bangers headings, Scrapbook photos
## as slightly crooked polaroids, and a developer card with the crew names underneath. Offline-safe: no autoloads, no
## network, no audio (it only emits `music_cue` and the audio thread decides what to do).
## Click, Space or Enter = next card, Esc = skip the whole thing. `finished` fires once, after the last card or a skip.
##
##   var ec := EndingCards.new(); add_child(ec); ec.finished.connect(back_to_laundromat)
##   ec.play(EndingSequence.cards(CampaignState.pending_ending(Meta.profile()), Meta.profile()))

signal finished
signal card_shown(index: int, card: Dictionary)
signal music_cue(cue_id: String)

const THEME: Theme = preload("res://ui_theme/capers_theme.tres")
const BANGERS: Font = preload("res://ui_theme/fonts/Bangers-Regular.ttf")
const NAVY: Color = Color("0f1a3a")
const NIGHT: Color = Color("05070f")
const GOLD: Color = Color("f5b800")
const CREAM: Color = Color("fff4d6")
const INK: Color = Color("1a1a2e")
const FADE_IN: float = 0.35
const FADE_OUT: float = 0.25
const MIN_SHOWN: float = 0.45 ## ignore a "next" press this soon after a card appears (no accidental double skips)
const PHOTO_SIZE: Vector2 = Vector2(540.0, 300.0)

## false in previews that step through cards by hand (show_card).
var auto_advance: bool = true

var _cards: Array[Dictionary] = []
var _idx: int = -1
var _t: float = 0.0
var _hold: float = 0.0
var _running: bool = false
var _leaving: bool = false

var _root: Control
var _bg: ColorRect
var _stage: VBoxContainer
var _kicker: Label
var _title: Label
var _photo_wrap: Control
var _polaroid: PanelContainer
var _photo_rect: TextureRect
var _photo_fallback: Label
var _caption: Label
var _body: Label
var _names: VBoxContainer
var _hint: Label


func _ready() -> void:
	layer = 90
	_ensure_built()


func is_running() -> bool:
	return _running


func card_count() -> int:
	return _cards.size()


func current_index() -> int:
	return _idx


## Starts playing `cards` from the first. An empty list finishes at once.
func play(cards: Array) -> void:
	_cards.clear()
	for c: Variant in cards:
		if c is Dictionary:
			_cards.append(c)
	_idx = -1
	if _cards.is_empty():
		finished.emit()
		return
	_ensure_built()
	_root.visible = true
	_running = true
	_leaving = false
	_show(0)


## Jumps straight to card `i` (previews and screenshots use this with auto_advance = false).
func show_card(i: int) -> void:
	_ensure_built()
	_root.visible = true
	_running = true
	_leaving = false
	_show(clampi(i, 0, maxi(0, _cards.size() - 1)))


func next() -> void:
	if not _running:
		return
	if _idx + 1 >= _cards.size():
		_finish()
	else:
		_show(_idx + 1)


func skip_all() -> void:
	if _running:
		_finish()


func _finish() -> void:
	_running = false
	_root.visible = false
	finished.emit()


func _process(delta: float) -> void:
	if not _running:
		return
	_t += delta
	if auto_advance and _t >= _hold:
		next()


func _input(event: InputEvent) -> void:
	if not _running:
		return
	var k: InputEventKey = event as InputEventKey
	var m: InputEventMouseButton = event as InputEventMouseButton
	if k != null and k.pressed and not k.echo:
		if k.keycode == KEY_ESCAPE:
			skip_all()
		elif _t >= MIN_SHOWN:
			next()
		get_viewport().set_input_as_handled()
	elif m != null and m.pressed and _t >= MIN_SHOWN:
		next()
		get_viewport().set_input_as_handled()


# --- showing one card --------------------------------------------------------------------------------------------

func _show(i: int) -> void:
	_idx = i
	_t = 0.0
	var card: Dictionary = _cards[i]
	_hold = EndingSequence.hold_for(card)
	var kind: String = String(card.get("kind", "text"))
	var silent: bool = bool(card.get("silent", false))
	_bg.color = NIGHT if silent else NAVY
	var title_text: String = String(card.get("title", ""))
	var body_text: String = String(card.get("text", ""))
	_kicker.text = String(card.get("sub", ""))
	_kicker.visible = _kicker.text != ""
	_title.text = title_text
	_title.visible = title_text != ""
	_title.add_theme_font_size_override("font_size", 96 if kind in ["title", "end"] else 54)
	var has_photo: bool = kind == "photo" or (card.get("photo") is Dictionary and not (card["photo"] as Dictionary).is_empty())
	_photo_wrap.visible = has_photo
	if has_photo:
		_fill_photo(card)
	_body.text = body_text
	_body.visible = body_text != ""
	_body.add_theme_font_size_override("font_size", 46 if kind == "title" else (38 if kind in ["text", "end"] and not has_photo else 28))
	_body.add_theme_color_override("font_color", GOLD if kind == "photo" else CREAM)
	for c: Node in _names.get_children():
		c.queue_free()
	_names.visible = kind == "dev"
	if kind == "dev":
		_fill_names(card)
	_hint.text = "%d / %d      click or Space: next      Esc: skip" % [_idx + 1, _cards.size()]
	var cue: String = String(card.get("music", ""))
	if cue != "":
		music_cue.emit(cue)
	card_shown.emit(i, card)
	_stage.modulate.a = 0.0
	var tw: Tween = create_tween()
	tw.tween_property(_stage, "modulate:a", 1.0, FADE_IN)


func _fill_photo(card: Dictionary) -> void:
	var info: Dictionary = card.get("photo", {}) if card.get("photo") is Dictionary else {}
	var tex: Texture2D = _load_texture(String(info.get("file", "")))
	if tex == null:
		tex = _load_texture(String(info.get("thumb", "")))
	_photo_rect.texture = tex
	_photo_rect.visible = tex != null
	_photo_fallback.visible = tex == null
	_photo_fallback.text = "PORT SUNDAY GAZETTE\n\n%s" % String(card.get("caption", info.get("headline", "")))
	_caption.text = String(card.get("caption", "")) if tex != null else String(info.get("date", ""))
	_caption.visible = _caption.text != ""
	_polaroid.rotation_degrees = -2.2 if _idx % 2 == 0 else 1.8


func _fill_names(card: Dictionary) -> void:
	for dev: Variant in (card.get("developers", []) as Array):
		var d: Dictionary = dev as Dictionary
		_names.add_child(_names_label(String(d.get("role", "")), 38, GOLD, true))
		_names.add_child(_names_label("  ·  ".join(PackedStringArray(d.get("names", []))), 30, CREAM, false))
	var crew: Array = card.get("crew", [])
	if not crew.is_empty():
		_names.add_child(_names_label(" ", 14, CREAM, false))
		_names.add_child(_names_label("AND THE CREW THAT MADE IT A STORY", 38, GOLD, true))
		_names.add_child(_names_label("  ·  ".join(PackedStringArray(crew)), 36, CREAM, false))


func _names_label(text: String, size: int, color: Color, bangers: bool) -> Label:
	var l: Label = Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(980.0, 0.0)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if bangers:
		l.add_theme_font_override("font", BANGERS)
	return l


static func _load_texture(path: String) -> Texture2D:
	if path == "" or not FileAccess.file_exists(path):
		return null
	var img: Image = Image.load_from_file(path)
	if img == null or img.is_empty():
		return null
	return ImageTexture.create_from_image(img)


# --- building the stage ------------------------------------------------------------------------------------------

func _ensure_built() -> void:
	if _root != null:
		return
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = THEME
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.visible = false
	add_child(_root)
	_bg = ColorRect.new()
	_bg.color = NAVY
	_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_bg)
	var frame: Panel = Panel.new()
	frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	frame.offset_left = 22.0
	frame.offset_top = 22.0
	frame.offset_right = -22.0
	frame.offset_bottom = -22.0
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0)
	sb.border_color = Color(GOLD, 0.55)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(18)
	frame.add_theme_stylebox_override("panel", sb)
	_root.add_child(frame)
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(center)
	_stage = VBoxContainer.new()
	_stage.alignment = BoxContainer.ALIGNMENT_CENTER
	_stage.add_theme_constant_override("separation", 10)
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(_stage)
	_kicker = _make_label(30, GOLD, true)
	_stage.add_child(_kicker)
	_title = _make_label(96, CREAM, true)
	_title.add_theme_color_override("font_outline_color", INK)
	_title.add_theme_constant_override("outline_size", 14)
	_stage.add_child(_title)
	_build_polaroid()
	_body = _make_label(34, CREAM, false)
	_stage.add_child(_body)
	_names = VBoxContainer.new()
	_names.add_theme_constant_override("separation", 6)
	_names.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(_names)
	_hint = Label.new()
	_hint.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_hint.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_hint.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_hint.offset_right = -44.0
	_hint.offset_bottom = -34.0
	_hint.add_theme_font_size_override("font_size", 18)
	_hint.add_theme_color_override("font_color", Color(CREAM, 0.45))
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_hint)


func _make_label(size: int, color: Color, bangers: bool) -> Label:
	var l: Label = Label.new()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(1000.0, 0.0)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if bangers:
		l.add_theme_font_override("font", BANGERS)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _build_polaroid() -> void:
	_photo_wrap = Control.new()
	_photo_wrap.custom_minimum_size = Vector2(PHOTO_SIZE.x + 80.0, PHOTO_SIZE.y + 120.0)
	_photo_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(_photo_wrap)
	_polaroid = PanelContainer.new()
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = CREAM
	sb.set_corner_radius_all(6)
	sb.shadow_color = Color(0, 0, 0, 0.5)
	sb.shadow_size = 14
	sb.shadow_offset = Vector2(4.0, 8.0)
	sb.content_margin_left = 18.0
	sb.content_margin_right = 18.0
	sb.content_margin_top = 18.0
	sb.content_margin_bottom = 14.0
	_polaroid.add_theme_stylebox_override("panel", sb)
	_polaroid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_polaroid.set_anchors_preset(Control.PRESET_CENTER)
	_polaroid.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_polaroid.grow_vertical = Control.GROW_DIRECTION_BOTH
	_photo_wrap.add_child(_polaroid)
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_polaroid.add_child(box)
	var holder: Control = Control.new()
	holder.custom_minimum_size = PHOTO_SIZE
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(holder)
	var paper: ColorRect = ColorRect.new()
	paper.color = Color("e4d8b4")
	paper.set_anchors_preset(Control.PRESET_FULL_RECT)
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(paper)
	_photo_rect = TextureRect.new()
	_photo_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_photo_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_photo_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_photo_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(_photo_rect)
	_photo_fallback = Label.new()
	_photo_fallback.set_anchors_preset(Control.PRESET_FULL_RECT)
	_photo_fallback.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_photo_fallback.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_photo_fallback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_photo_fallback.add_theme_font_override("font", BANGERS)
	_photo_fallback.add_theme_font_size_override("font_size", 38)
	_photo_fallback.add_theme_color_override("font_color", INK)
	_photo_fallback.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(_photo_fallback)
	_caption = Label.new()
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_caption.custom_minimum_size = Vector2(PHOTO_SIZE.x, 0.0)
	_caption.add_theme_font_override("font", BANGERS)
	_caption.add_theme_font_size_override("font_size", 28)
	_caption.add_theme_color_override("font_color", INK)
	_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(_caption)
