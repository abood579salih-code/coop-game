class_name KeyCap
extends Control
## An ink key cap drawn in code: cream face, ink border, hard shadow. Mouse buttons are a mouse silhouette with the pressed
## button filled gold (UX_DIRECTION 2 icons). Text comes from Bindings.glyph(), so it always shows the current binding.

var text: String = "E"
var font_size: int = 24
var blocked: bool = false ## greyed (cannot use it right now)
var _gold_flash: float = 0.0


static func make(action: StringName = &"", size: int = 24) -> KeyCap:
	var k: KeyCap = KeyCap.new()
	k.font_size = size
	k.mouse_filter = Control.MOUSE_FILTER_IGNORE
	k.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if action != &"":
		k.set_action(action)
	else:
		k._refit()
	return k


func _ready() -> void:
	_refit() # now that the theme is reachable, measure with the real font


func set_action(action: StringName) -> void:
	set_text_glyph(Bindings.glyph(action))


func set_text_glyph(t: String) -> void:
	if t == text and custom_minimum_size != Vector2.ZERO:
		return
	text = t
	_refit()
	queue_redraw()


func set_blocked(b: bool) -> void:
	if blocked != b:
		blocked = b
		queue_redraw()


func _is_mouse() -> bool:
	return text == "LMB" or text == "RMB" or text == "MMB"


func _font() -> Font:
	return get_theme_font(&"font", &"HudKey")


func _refit() -> void:
	var h: float = float(font_size) * 1.55
	if _is_mouse():
		custom_minimum_size = Vector2(h * 0.78, h)
		return
	var w: float = _font().get_string_size(text.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	custom_minimum_size = Vector2(maxf(h, w + float(font_size) * 0.9), h)


func _draw() -> void:
	var r: Rect2 = Rect2(Vector2.ZERO, size - Vector2(3, 3))
	var face: Color = Comic.GREY if blocked else Comic.CREAM
	draw_rect(Rect2(r.position + Vector2(3, 3), r.size), Comic.INK)
	draw_rect(r, Comic.INK)
	draw_rect(r.grow(-3.0), face)
	if _is_mouse():
		var c: Vector2 = r.position + r.size * 0.5
		var top: float = r.position.y + 3.0
		var half: float = (r.size.x - 6.0) * 0.5
		var mid: float = top + (r.size.y - 6.0) * 0.42
		var left: bool = text == "LMB"
		var right: bool = text == "RMB"
		var on: Color = Comic.GOLD if not blocked else Color(0.75, 0.6, 0.2)
		var cx: float = c.x
		draw_rect(Rect2(r.position.x + 3.0, top, half, mid - top), on if left else face)
		draw_rect(Rect2(cx, top, half, mid - top), on if right else face)
		if text == "MMB":
			draw_rect(Rect2(cx - 2.0, top, 4.0, mid - top), on)
		draw_line(Vector2(r.position.x + 3.0, mid), Vector2(r.end.x - 3.0, mid), Comic.INK, 3.0)
		draw_line(Vector2(cx, top), Vector2(cx, mid), Comic.INK, 3.0)
		return
	var f: Font = _font()
	var ts: Vector2 = f.get_string_size(text.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	var base: Vector2 = Vector2((r.size.x - ts.x) * 0.5, (r.size.y - ts.y) * 0.5 + f.get_ascent(font_size))
	draw_string(f, base, text.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Comic.INK)
	draw_line(r.position + Vector2(5, 5), r.position + Vector2(r.size.x - 8, 5), Color(1, 1, 1, 0.85), 2.0)
