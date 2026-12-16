class_name QuickChatWheel
extends Control
## Radial quick-chat wheel (UX_DIRECTION 3.9): six wedges around the screen centre, numbered 1 to 6, drawn in ink and cream.
## Hold T, nudge the mouse toward a wedge, release to say it; number keys still work. The cursor is virtual (the mouse stays captured).

const RADIUS: float = 210.0
const HUB: float = 54.0
const DEAD_ZONE: float = 44.0

var lines: Array[String] = []
var cursor: Vector2 = Vector2.ZERO
var key_text: String = "T"
var selected: int = -1


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(RADIUS * 2.0 + 40.0, RADIUS * 2.0 + 40.0)
	pivot_offset = size * 0.5
	visible = false


func open(new_lines: Array[String], key: String) -> void:
	lines = new_lines
	key_text = key
	cursor = Vector2.ZERO
	selected = -1
	visible = true
	queue_redraw()
	Comic.pop_in(self)


func close() -> void:
	visible = false


func nudge(rel: Vector2) -> void:
	cursor = (cursor + rel * 0.9).limit_length(RADIUS * 0.8)
	var s: int = wedge_at(cursor, lines.size())
	if s != selected:
		selected = s
		queue_redraw()
		if s >= 0:
			Sfx.play(&"ui_hover", -12.0)


## Which wedge a cursor offset (from the centre) points at, -1 inside the dead zone. Wedge 0 is centred at 12 o'clock, clockwise.
static func wedge_at(offset: Vector2, count: int) -> int:
	if offset.length() < DEAD_ZONE or count <= 0:
		return -1
	var a: float = atan2(offset.x, -offset.y)
	if a < 0.0:
		a += TAU
	var step: float = TAU / float(count)
	return int(floor((a + step * 0.5) / step)) % count


func _arc_poly(c: Vector2, r0: float, r1: float, a0: float, a1: float) -> PackedVector2Array:
	var pts: PackedVector2Array = []
	var n: int = 10
	for i: int in n + 1:
		var a: float = lerpf(a0, a1, float(i) / n) - PI * 0.5
		pts.append(c + Vector2(cos(a), sin(a)) * r1)
	for i: int in n + 1:
		var a: float = lerpf(a1, a0, float(i) / n) - PI * 0.5
		pts.append(c + Vector2(cos(a), sin(a)) * r0)
	return pts


func _draw() -> void:
	var c: Vector2 = size * 0.5
	var n: int = lines.size()
	if n == 0:
		return
	var step: float = TAU / float(n)
	draw_circle(c + Vector2(6, 6), RADIUS + 4.0, Comic.INK)
	var f: Font = get_theme_font(&"font", &"HudChip")
	var num: Font = get_theme_font(&"font", &"HudCooldown")
	for i: int in n:
		var a0: float = float(i) * step - step * 0.5
		var a1: float = a0 + step
		var poly: PackedVector2Array = _arc_poly(c, HUB, RADIUS, a0 + 0.012, a1 - 0.012)
		var on: bool = i == selected
		draw_colored_polygon(poly, Comic.GOLD if on else Comic.CREAM)
		var closed: PackedVector2Array = poly.duplicate()
		closed.append(poly[0])
		draw_polyline(closed, Comic.INK, 4.0)
		var mid: float = (a0 + a1) * 0.5 - PI * 0.5
		var p: Vector2 = c + Vector2(cos(mid), sin(mid)) * (RADIUS * 0.66)
		draw_string(num, p + Vector2(-12, -12), str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 40, Comic.RED if not on else Comic.INK)
		var words: PackedStringArray = _wrap(lines[i])
		for w: int in words.size():
			var ts: Vector2 = f.get_string_size(words[w], HORIZONTAL_ALIGNMENT_LEFT, -1, 24)
			draw_string(f, p + Vector2(-ts.x * 0.5, 22.0 + 24.0 * w), words[w], HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Comic.INK)
	draw_circle(c, HUB, Comic.INK)
	draw_circle(c, HUB - 5.0, Comic.NAVY)
	var ks: Vector2 = f.get_string_size(key_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 28)
	draw_string(f, c + Vector2(-ks.x * 0.5, 9.0), key_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Comic.CREAM)
	if cursor.length() > 1.0:
		draw_circle(c + cursor, 7.0, Comic.INK)
		draw_circle(c + cursor, 4.0, Comic.RED)


func _wrap(s: String) -> PackedStringArray:
	var parts: PackedStringArray = s.split(" ")
	if s.length() <= 11 or parts.size() < 2:
		return PackedStringArray([s])
	var half: int = parts.size() / 2
	return PackedStringArray([" ".join(parts.slice(0, half)), " ".join(parts.slice(half))])
