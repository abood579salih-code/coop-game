class_name PageArt
extends RefCounted
## Draws a newspaper front page and a ledger slip as Control trees (rendered into SubViewports by Scrapbook and the
## drying line). Pure UI, no autoloads. Page dictionaries come from Meta.scrapbook() (Newspaper.make_front_page).

const SIZE: Vector2i = Vector2i(512, 768)
const CREAM: Color = Color("F2E6D0")
const INK: Color = Color("1C1B1A")
const RED: Color = Color("D8322A")
const NICKED_BLUE: Color = Color("2a4fa8")


class CoffeeRing extends Control:
	func _draw() -> void:
		var c: Vector2 = size * 0.5
		draw_arc(c, size.x * 0.40, 0.3, TAU - 0.5, 48, Color(0.36, 0.22, 0.1, 0.55), 6.0, true)
		draw_arc(c, size.x * 0.36, 0.5, TAU - 0.9, 48, Color(0.36, 0.22, 0.1, 0.25), 3.0, true)


class StampBox extends Control:
	var col: Color = Color.RED
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), col, false, 6.0)
		draw_rect(Rect2(Vector2(10, 10), size - Vector2(20, 20)), col, false, 2.0)


static func _label(parent: Control, text: String, pos: Vector2, sz: Vector2, font_size: int, color: Color, align: int = HORIZONTAL_ALIGNMENT_LEFT, mono: bool = false) -> Label:
	var l: Label = Label.new()
	l.text = text
	l.position = pos
	l.size = sz
	l.custom_minimum_size = sz
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = align as HorizontalAlignment
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.clip_text = true
	if mono:
		var f: SystemFont = SystemFont.new()
		f.font_names = PackedStringArray(["Courier New", "DejaVu Sans Mono", "monospace"])
		l.add_theme_font_override("font", f)
	parent.add_child(l)
	return l


static func _rect(parent: Control, pos: Vector2, sz: Vector2, color: Color) -> ColorRect:
	var r: ColorRect = ColorRect.new()
	r.position = pos
	r.size = sz
	r.color = color
	parent.add_child(r)
	return r


static func date_text(page: Dictionary) -> String:
	if page.has("date") and String(page["date"]) != "":
		return String(page["date"])
	var dt: Dictionary = Time.get_datetime_dict_from_unix_time(int(page.get("unix", 0)))
	return "%04d-%02d-%02d" % [dt["year"], dt["month"], dt["day"]]


## The right-hand page: the front page of that issue.
static func front(page: Dictionary) -> Control:
	var root: Control = Control.new()
	root.custom_minimum_size = Vector2(SIZE)
	root.size = Vector2(SIZE)
	_rect(root, Vector2.ZERO, Vector2(SIZE), CREAM)
	_rect(root, Vector2(0, 0), Vector2(SIZE.x, 8), Color(0.45, 0.38, 0.25, 0.35)) # yellowed edge
	if page.is_empty():
		_label(root, "THE DAILY CAPER", Vector2(20, 40), Vector2(472, 70), 52, INK, HORIZONTAL_ALIGNMENT_CENTER)
		_label(root, "Nothing nicked yet.\nGo and make some news.", Vector2(40, 300), Vector2(432, 160), 34, INK, HORIZONTAL_ALIGNMENT_CENTER)
		return root
	_label(root, String(page.get("masthead", "THE DAILY CAPER")).to_upper(), Vector2(16, 20), Vector2(480, 70), 46, INK, HORIZONTAL_ALIGNMENT_CENTER)
	_rect(root, Vector2(24, 92), Vector2(464, 4), INK)
	_rect(root, Vector2(24, 100), Vector2(464, 1), INK)
	_label(root, "%s  |  %s" % [date_text(page), String(page.get("level", "")).replace("_", " ").to_upper()], Vector2(24, 104), Vector2(464, 20), 13, INK, HORIZONTAL_ALIGNMENT_CENTER)
	_label(root, String(page.get("headline", "")).to_upper(), Vector2(24, 130), Vector2(464, 150), 42, INK)
	_label(root, String(page.get("subhead", "")), Vector2(24, 286), Vector2(464, 56), 20, Color(0.2, 0.18, 0.15))
	# photo block: halftone-ish dot field in ink on cream with a frame
	var photo: Control = Control.new()
	photo.position = Vector2(24, 350)
	photo.size = Vector2(464, 190)
	root.add_child(photo)
	_rect(photo, Vector2.ZERO, photo.size, Color(0.78, 0.72, 0.6))
	_rect(photo, Vector2(0, 0), Vector2(464, 3), INK)
	_rect(photo, Vector2(0, 187), Vector2(464, 3), INK)
	_label(photo, "[ PHOTO: %s ]" % String(page.get("prize", "")).replace("_", " ").to_upper(), Vector2(10, 80), Vector2(444, 40), 18, INK, HORIZONTAL_ALIGNMENT_CENTER)
	_label(root, String(page.get("byline", "")), Vector2(24, 546), Vector2(464, 22), 14, INK)
	_label(root, String(page.get("blurb", "")), Vector2(24, 572), Vector2(464, 150), 17, INK)
	var crew: Array = page.get("crew", [])
	_label(root, ", ".join(PackedStringArray(crew)), Vector2(24, 730), Vector2(464, 22), 13, Color(0.3, 0.27, 0.2))
	var won: bool = String(page.get("outcome", "WIN")) == "WIN"
	if won:
		_stamp(root, "GOT AWAY\nWITH IT", RED, Vector2(250, 250), -9.0)
	else:
		var ring: CoffeeRing = CoffeeRing.new()
		ring.position = Vector2(60, 560)
		ring.size = Vector2(150, 150)
		root.add_child(ring)
		_stamp(root, "NICKED", NICKED_BLUE, Vector2(250, 250), 8.0)
	return root


static func _stamp(parent: Control, text: String, col: Color, pos: Vector2, rot_deg: float) -> void:
	var box: StampBox = StampBox.new()
	box.col = col
	box.position = pos
	box.size = Vector2(230, 110)
	box.pivot_offset = box.size * 0.5
	box.rotation_degrees = rot_deg
	box.modulate = Color(1, 1, 1, 0.85)
	parent.add_child(box)
	var l: Label = _label(box, text, Vector2(10, 8), Vector2(210, 94), 36, col, HORIZONTAL_ALIGNMENT_CENTER)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_OFF


## The left-hand page: a typed slip with the date and crew.
static func slip(page: Dictionary, index: int, count: int) -> Control:
	var root: Control = Control.new()
	root.custom_minimum_size = Vector2(SIZE)
	root.size = Vector2(SIZE)
	_rect(root, Vector2.ZERO, Vector2(SIZE), Color("e9dcc0"))
	if page.is_empty():
		_label(root, "ARCHIVE\n\n(empty)", Vector2(40, 60), Vector2(430, 200), 30, INK, HORIZONTAL_ALIGNMENT_LEFT, true)
		return root
	var s: Control = Control.new() # the slip itself, pasted on slightly crooked
	s.position = Vector2(50, 90)
	s.size = Vector2(412, 330)
	s.pivot_offset = s.size * 0.5
	s.rotation_degrees = -1.5
	root.add_child(s)
	_rect(s, Vector2.ZERO, s.size, Color(0.97, 0.95, 0.88))
	_rect(s, Vector2(0, 0), Vector2(s.size.x, 6), Color(0.6, 0.5, 0.3, 0.5))
	var crew: Array = page.get("crew", [])
	var lines: PackedStringArray = PackedStringArray([
		"ISSUE   %02d / %02d" % [index + 1, count],
		"DATE    %s" % date_text(page),
		"RESULT  %s" % String(page.get("outcome", "")),
		"JOB     %s" % String(page.get("level", "")).replace("_", " ").to_upper(),
		"MARK    %s" % String(page.get("villain", "")).replace("_", " ").to_upper(),
		"SWAG    %s" % String(page.get("prize", "")).replace("_", " ").to_upper(),
		"CREW    %s" % ", ".join(PackedStringArray(crew)),
	])
	_label(s, "\n".join(lines), Vector2(18, 24), Vector2(380, 290), 20, INK, HORIZONTAL_ALIGNMENT_LEFT, true)
	_label(root, "BACK ISSUES  -  DO NOT REMOVE FROM THE MORGUE", Vector2(30, 700), Vector2(452, 40), 14, Color(0.4, 0.34, 0.25), HORIZONTAL_ALIGNMENT_CENTER, true)
	return root
