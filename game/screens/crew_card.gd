class_name CrewCard
extends Control
## One crew member as a card: MUGSHOT (pinned police photo with height lines and a name placard) or AWARD (comic trophy card).
## Build with CrewCard.create(...), set `size`, add to the tree. Text is Labels, fitted so it never clips.

enum Mode { MUGSHOT, AWARD }

var mode: Mode = Mode.MUGSHOT
var player: Dictionary = {}
var index: int = 0
var u: float = 1.0
var fugitive_no: int = 0
## Squashed flat (lost to the collapse).
var flat: bool = false
var _phase: float = 0.0
var _built: bool = false


static func create(card_mode: Mode, p: Dictionary, idx: int, unit: float, card_size: Vector2) -> CrewCard:
	var c: CrewCard = CrewCard.new()
	c.mode = card_mode
	c.player = p
	c.index = idx
	c.u = unit
	c.size = card_size
	c.custom_minimum_size = card_size
	c.pivot_offset = card_size * 0.5
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.fugitive_no = 4000 + (hash(String(p.get("name", "x"))) & 0x7ff) + idx * 111
	return c


func _ready() -> void:
	if not _built:
		_build()


func color() -> Color:
	return RunSummary.color_of(player, index)


func _photo_rect() -> Rect2:
	return Rect2(Vector2(10, 10) * u, Vector2(size.x - 20 * u, size.y - 20 * u - 22 * u))


func _build() -> void:
	_built = true
	var nm: String = String(player.get("name", "Hero")).to_upper()
	if mode == Mode.MUGSHOT:
		var pr: Rect2 = _photo_rect()
		var board: Rect2 = Rect2(pr.position.x + pr.size.x * 0.07, pr.end.y - pr.size.y * 0.36, pr.size.x * 0.86, pr.size.y * 0.33)
		var num: Label = ScreenKit.label("No. %d" % fugitive_no, ScreenKit.nunito(900), Color("6d6a78"), board.position + Vector2(6, 2) * u, Vector2(board.size.x - 12 * u, 14 * u), int(11 * u), 6, HORIZONTAL_ALIGNMENT_CENTER)
		add_child(num)
		var name_l: Label = ScreenKit.shout(nm, ScreenKit.bangers(), ScreenKit.INK, board.position + Vector2(4 * u, 14 * u), Vector2(board.size.x - 8 * u, 30 * u), int(30 * u))
		add_child(name_l)
		var charge: Label = ScreenKit.label(String(player.get("charge", "")), ScreenKit.nunito(800), Color("3b3548"), board.position + Vector2(6 * u, 44 * u), Vector2(board.size.x - 12 * u, board.size.y - 46 * u), int(13 * u), 7, HORIZONTAL_ALIGNMENT_CENTER, VERTICAL_ALIGNMENT_TOP)
		add_child(charge)
		var call: String = String(player.get("callsign", ""))
		var strip: Label = ScreenKit.label(call if call != "" else "UNKNOWN ASSOCIATE", ScreenKit.nunito(900), Color("2a2a38"), Vector2(14 * u, size.y - 28 * u), Vector2(size.x - 28 * u, 20 * u), int(14 * u), 7, HORIZONTAL_ALIGNMENT_CENTER)
		add_child(strip)
	else:
		var award: String = String(player.get("award", "Participant")).to_upper()
		var ribbon_h: float = size.y * 0.21
		var rl: Label = ScreenKit.label(award, ScreenKit.bangers(), ScreenKit.CREAM, Vector2(14 * u, 6 * u), Vector2(size.x - 28 * u, ribbon_h - 6 * u), int(30 * u), 10, HORIZONTAL_ALIGNMENT_CENTER, VERTICAL_ALIGNMENT_CENTER, ScreenKit.NAVY, int(5 * u), -2.0)
		add_child(rl)
		var plate_y: float = size.y * 0.69
		var nl: Label = ScreenKit.shout(nm, ScreenKit.bangers(), ScreenKit.CREAM, Vector2(10 * u, plate_y + 4 * u), Vector2(size.x - 20 * u, 36 * u), int(38 * u), ScreenKit.NAVY, int(4 * u))
		add_child(nl)
		var call: String = String(player.get("callsign", ""))
		var cl: Label = ScreenKit.label("\"%s\"" % call if call != "" else "", ScreenKit.nunito(900), color().lightened(0.35), Vector2(10 * u, plate_y + 38 * u), Vector2(size.x - 20 * u, 18 * u), int(14 * u), 7, HORIZONTAL_ALIGNMENT_CENTER)
		add_child(cl)
		var stat: String = String(player.get("award_stat", ""))
		var sl: Label = ScreenKit.label(stat, ScreenKit.nunito(800), Color("cfd6ee"), Vector2(12 * u, plate_y + 58 * u), Vector2(size.x - 24 * u, size.y - plate_y - 62 * u), int(14 * u), 7, HORIZONTAL_ALIGNMENT_CENTER, VERTICAL_ALIGNMENT_TOP)
		add_child(sl)


func _process(delta: float) -> void:
	_phase += delta * 2.0
	if mode == Mode.AWARD:
		queue_redraw()


func _draw() -> void:
	if mode == Mode.MUGSHOT:
		_draw_mugshot()
	else:
		_draw_award()


func _draw_mugshot() -> void:
	var col: Color = color()
	# drop shadow
	draw_rect(Rect2(Vector2(7, 9) * u, size), Color(0, 0, 0, 0.35))
	# polaroid frame
	draw_rect(Rect2(Vector2.ZERO, size), Color("efe9d6"))
	draw_rect(Rect2(Vector2.ZERO, size), Color("9c9482"), false, 2.0 * u)
	var pr: Rect2 = _photo_rect()
	# photo: wall gradient
	var top: Color = Color("b9c6c4")
	var bot: Color = Color("6f827f")
	draw_polygon(PackedVector2Array([pr.position, Vector2(pr.end.x, pr.position.y), pr.end, Vector2(pr.position.x, pr.end.y)]), PackedColorArray([top, top, bot, bot]))
	# a bright flash-hotspot behind the head
	draw_circle(pr.position + Vector2(pr.size.x * 0.5, pr.size.y * 0.30), pr.size.x * 0.30, Color(1, 1, 1, 0.16))
	# figure: per-player height variety (5'1" .. 6'4")
	var heights: Array[float] = [5.9, 5.1, 6.3, 5.5]
	var hft: float = heights[index % 4]
	var floor_y: float = pr.end.y - 24 * u
	var fig_h: float = pr.size.y * 0.80
	var ppf: float = fig_h / hft
	var line_col: Color = Color(0.10, 0.14, 0.20, 0.55)
	var f: Font = ScreenKit.nunito(900)
	var ft: float = 3.0
	while ft <= 7.01:
		var y: float = floor_y - ft * ppf
		if y > pr.position.y + 4 * u:
			var whole: bool = absf(ft - roundf(ft)) < 0.01
			draw_line(Vector2(pr.position.x, y), Vector2(pr.end.x, y), line_col, (1.6 if whole else 1.0) * u)
			if whole:
				draw_string(f, Vector2(pr.position.x + 4 * u, y - 2 * u), "%d'" % int(ft), HORIZONTAL_ALIGNMENT_LEFT, -1, int(12 * u), Color(0.08, 0.12, 0.18, 0.8))
				draw_string(f, Vector2(pr.end.x - 16 * u, y - 2 * u), "%d'" % int(ft), HORIZONTAL_ALIGNMENT_LEFT, -1, int(12 * u), Color(0.08, 0.12, 0.18, 0.8))
		ft += 0.5
	draw_line(Vector2(pr.position.x, floor_y), Vector2(pr.end.x, floor_y), Color(0.05, 0.08, 0.12, 0.8), 2.0 * u)
	ScreenKit.draw_hero(self, Vector2(pr.position.x + pr.size.x * 0.5, floor_y), fig_h, col, 4, 2.6 * u, index * 1.3, Vector2(1.3, 0.66) if flat else Vector2.ONE)
	# the placard board over the lower body
	var board: Rect2 = Rect2(pr.position.x + pr.size.x * 0.07, pr.end.y - pr.size.y * 0.36, pr.size.x * 0.86, pr.size.y * 0.33)
	draw_rect(Rect2(board.position + Vector2(3, 4) * u, board.size), Color(0, 0, 0, 0.3))
	draw_rect(board, Color("f6f1de"))
	draw_rect(board, ScreenKit.INK, false, 2.5 * u)
	# photo border
	draw_rect(pr, ScreenKit.INK, false, 2.5 * u)
	# pushpin
	var pin: Vector2 = Vector2(size.x * 0.5, 3 * u)
	draw_circle(pin + Vector2(1.5, 2.5) * u, 7 * u, Color(0, 0, 0, 0.35))
	draw_circle(pin, 7 * u, Color("e63946"))
	draw_circle(pin + Vector2(-2, -2) * u, 2.5 * u, Color(1, 1, 1, 0.7))
	# color chip in the strip so the crew colour reads even if the silhouette is covered
	draw_rect(Rect2(Vector2(10, size.y - 24 * u), Vector2(5 * u, 18 * u)), col)
	draw_rect(Rect2(Vector2(size.x - 15 * u, size.y - 24 * u), Vector2(5 * u, 18 * u)), col)


func _draw_award() -> void:
	var col: Color = color()
	var navy: Color = ScreenKit.NAVY
	draw_rect(Rect2(Vector2(6, 9) * u, size), Color(0, 0, 0, 0.4))
	# card body: cream with colour-tinted top
	draw_rect(Rect2(Vector2.ZERO, size), navy)
	var inner: Rect2 = Rect2(Vector2(5, 5) * u, size - Vector2(10, 10) * u)
	draw_rect(inner, ScreenKit.CREAM)
	# ribbon
	var ribbon_h: float = size.y * 0.21
	draw_rect(Rect2(inner.position, Vector2(inner.size.x, ribbon_h - 3 * u)), ScreenKit.RED)
	draw_rect(Rect2(inner.position + Vector2(0, ribbon_h - 3 * u), Vector2(inner.size.x, 4 * u)), ScreenKit.GOLD)
	# burst behind the hero
	var cx: float = size.x * 0.5
	var cy: float = size.y * 0.455
	var rad: float = size.x * 0.40
	var pts: PackedVector2Array = PackedVector2Array()
	for i: int in 28:
		var rr: float = rad if i % 2 == 0 else rad * 0.72
		var a: float = i * TAU / 28.0 + _phase * 0.05
		pts.append(Vector2(cx, cy) + Vector2(cos(a), sin(a)) * rr)
	draw_colored_polygon(pts, col.lightened(0.55))
	draw_polyline(_closed(pts), navy, 2.0 * u, true)
	var fig_h: float = size.y * 0.40
	ScreenKit.draw_hero(self, Vector2(cx, size.y * 0.445 + fig_h * 0.5), fig_h, col, 1, 2.4 * u, _phase + index)
	# name plate
	var plate_y: float = size.y * 0.69
	draw_rect(Rect2(inner.position.x, plate_y, inner.size.x, inner.end.y - plate_y), navy)
	draw_rect(Rect2(inner.position.x, plate_y, inner.size.x, 3 * u), col)


func _closed(p: PackedVector2Array) -> PackedVector2Array:
	var o: PackedVector2Array = p.duplicate()
	o.append(p[0])
	return o
