class_name ControlsDiagram
extends Control
## Labelled keyboard and mouse diagram for the pause screen (UX_DIRECTION 3.12), drawn from the CURRENT bindings: a WASD
## cluster, key caps with a word each, and a mouse whose buttons light gold with a callout. One screen, no scrolling.

const KEY_LABELS: Array[Array] = [
	[&"jump", "JUMP"], [&"sprint", "SPRINT"], [&"crouch", "CROUCH / SLIDE"], [&"interact", "INTERACT / REVIVE"],
	[&"high_five", "HIGH-FIVE"], [&"drop_power", "DROP POWER"], [&"quick_chat", "QUICK CHAT"],
]
const MOUSE_LABELS: Array[Array] = [[&"power_1", "POWER 1"], [&"power_2", "POWER 2"], [&"ping", "PING"]]

var _font: Font
var _bold: Font


func _ready() -> void:
	custom_minimum_size = Vector2(860, 470)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _cap(pos: Vector2, text: String, mouse: bool = false) -> Vector2:
	var sz: int = 24
	var w: float = maxf(46.0, _bold.get_string_size(text.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x + 24.0)
	var r: Rect2 = Rect2(pos, Vector2(w, 46))
	draw_rect(Rect2(r.position + Vector2(4, 4), r.size), Comic.INK)
	draw_rect(r, Comic.INK)
	draw_rect(r.grow(-3.0), Comic.GOLD if mouse else Comic.CREAM)
	draw_string(_bold, pos + Vector2((w - _bold.get_string_size(text.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x) * 0.5, 32), text.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, sz, Comic.INK)
	return r.size


func _word(pos: Vector2, text: String, col: Color = Comic.CREAM) -> void:
	draw_string(_bold, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, col)


func _draw() -> void:
	_bold = get_theme_font(&"font", &"HudChip")
	_font = _bold
	# keyboard
	_word(Vector2(0, 26), "KEYBOARD", Comic.GOLD)
	var o: Vector2 = Vector2(70, 50)
	_cap(o + Vector2(54, 0), Bindings.glyph(&"move_forward"))
	_cap(o + Vector2(0, 54), Bindings.glyph(&"move_left"))
	_cap(o + Vector2(54, 54), Bindings.glyph(&"move_back"))
	_cap(o + Vector2(108, 54), Bindings.glyph(&"move_right"))
	_word(o + Vector2(170, 38), "MOVE")
	var y: float = 170.0
	for kl: Array in KEY_LABELS:
		var g: String = Bindings.glyph(kl[0])
		if g in ["LMB", "RMB", "MMB"]:
			continue
		var s: Vector2 = _cap(Vector2(0, y), g)
		_word(Vector2(maxf(s.x, 130.0) + 18.0, y + 32.0), kl[1])
		y += 42.0
	# mouse
	var mx: float = 560.0
	_word(Vector2(mx - 20.0, 26), "MOUSE", Comic.GOLD)
	var body: Rect2 = Rect2(Vector2(mx + 20.0, 56), Vector2(150, 230))
	draw_rect(Rect2(body.position + Vector2(5, 5), body.size), Comic.INK)
	draw_rect(body, Comic.INK)
	draw_rect(body.grow(-4.0), Comic.CREAM)
	var split: float = body.position.y + 100.0
	var half: float = body.size.x * 0.5
	var held: Dictionary = {"LMB": Rect2(body.position + Vector2(4, 4), Vector2(half - 6, 96)), "RMB": Rect2(body.position + Vector2(half + 2, 4), Vector2(half - 6, 96)), "MMB": Rect2(body.position + Vector2(half - 10, 22), Vector2(20, 56))}
	var row: float = 0.0
	for ml: Array in MOUSE_LABELS:
		var g: String = Bindings.glyph(ml[0])
		if not held.has(g):
			continue
		var rr: Rect2 = held[g]
		draw_rect(rr, Comic.GOLD)
		var tip: Vector2 = rr.get_center()
		var base: Vector2 = Vector2(mx + 215.0, 70.0 + row * 64.0)
		draw_line(tip, base, Comic.GOLD, 3.0)
		var cs: Vector2 = _cap(base, g, true)
		_word(base + Vector2(cs.x + 14.0, 32.0), ml[1])
		row += 1.0
	draw_line(Vector2(body.position.x + 4, split), Vector2(body.end.x - 4, split), Comic.INK, 4.0)
	draw_line(Vector2(body.position.x + half, body.position.y + 4), Vector2(body.position.x + half, split), Comic.INK, 4.0)
