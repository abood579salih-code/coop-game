class_name KeyCap
extends Control
## An upright key cap (HUD_STYLE_V2 5.3): cream face, 3 px ink border, radius 6, 4 px CREAM_SHADE lip, glyph in T_PROMPT ink
## (non-italic). 48 px tall, or 40 px with a T_MIN glyph for the small tab variant. Mouse buttons are a mouse silhouette with
## the pressed button filled gold. Text comes from Bindings.glyph(), so it always shows the current binding.

const BIG_H: float = 48.0
const SMALL_H: float = 40.0
const WIDE_W: float = 106.0
const LIP: float = 4.0
const RADIUS: int = 6

var text: String = "E"
var font_size: int = Comic.T_PROMPT
var blocked: bool = false ## greyed (cannot use it right now)
var _drop: float = 0.0 ## success beat: px the face sinks
var _gold: bool = false ## success beat: face turns gold
var _tick: bool = false ## success beat: green tick
var _lip_style: StyleBoxFlat
var _face_style: StyleBoxFlat


## size is kept for callers: 24 and up gives the 48 px cap with a T_PROMPT glyph, anything smaller the 40 px tab cap with T_MIN.
static func make(action: StringName = &"", size: int = 24) -> KeyCap:
	var k: KeyCap = KeyCap.new()
	k.font_size = Comic.T_PROMPT if size >= 24 else Comic.T_MIN
	k.mouse_filter = Control.MOUSE_FILTER_IGNORE
	k.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	k._lip_style = StyleBoxFlat.new()
	k._lip_style.set_border_width_all(3)
	k._lip_style.border_color = Comic.INK
	k._lip_style.set_corner_radius_all(RADIUS)
	k._lip_style.anti_aliasing = true
	k._face_style = StyleBoxFlat.new()
	k._face_style.set_corner_radius_all(RADIUS - 2)
	k._face_style.anti_aliasing = true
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


## Success beat (5.3): the face drops 3 px and turns gold for 120 ms, a green tick shows for 600 ms.
func success() -> void:
	if not is_inside_tree():
		return
	_gold = true
	_tick = true
	_drop = 0.0 if Comic.reduce_motion() else 3.0
	queue_redraw()
	var tw: Tween = create_tween()
	tw.tween_interval(0.12)
	tw.tween_callback(func() -> void:
		_gold = false
		_drop = 0.0
		queue_redraw())
	tw.tween_interval(0.48)
	tw.tween_callback(func() -> void:
		_tick = false
		queue_redraw())


func _is_mouse() -> bool:
	return text == "LMB" or text == "RMB" or text == "MMB"


func _font() -> Font:
	return get_theme_font(&"font", &"HudKey") # upright: key glyphs are pictures of real objects, they do not lean


func _cap_h() -> float:
	return BIG_H if font_size >= Comic.T_PROMPT else SMALL_H


func _refit() -> void:
	var h: float = _cap_h()
	if _is_mouse():
		custom_minimum_size = Vector2(h * 0.84, h)
		return
	var w: float = _font().get_string_size(text.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var base_w: float = WIDE_W if text.length() > 2 and h >= BIG_H else h
	custom_minimum_size = Vector2(maxf(base_w, w + 20.0), h)


func _draw() -> void:
	if _face_style == null:
		return
	var face: Color = Comic.GREY if blocked else (Comic.GOLD if _gold else Comic.CREAM)
	_lip_style.bg_color = Comic.GREY.darkened(0.25) if blocked else (Comic.GOLD_DEEP if _gold else Comic.CREAM_SHADE)
	_face_style.bg_color = face
	var full: Rect2 = Rect2(Vector2(0, _drop), size - Vector2(0, _drop))
	draw_style_box(_lip_style, full)
	var top: Rect2 = Rect2(full.position + Vector2(3, 3), Vector2(full.size.x - 6.0, maxf(full.size.y - 6.0 - LIP + _drop, 4.0)))
	draw_style_box(_face_style, top)
	if _is_mouse():
		_draw_mouse(top, face)
	else:
		var f: Font = _font()
		var ts: Vector2 = f.get_string_size(text.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
		var base: Vector2 = top.position + Vector2((top.size.x - ts.x) * 0.5, (top.size.y - ts.y) * 0.5 + f.get_ascent(font_size))
		draw_string(f, base, text.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Comic.INK)
	if _tick:
		var c: Vector2 = top.get_center()
		var pts: PackedVector2Array = PackedVector2Array([c + Vector2(-9, 1), c + Vector2(-3, 8), c + Vector2(10, -8)])
		draw_polyline(pts, Comic.INK, 9.0)
		draw_polyline(pts, Comic.GREEN, 5.0)


func _draw_mouse(r: Rect2, face: Color) -> void:
	var top: float = r.position.y + 5.0
	var half: float = (r.size.x - 10.0) * 0.5
	var mid: float = top + (r.size.y - 10.0) * 0.42
	var left: bool = text == "LMB"
	var right: bool = text == "RMB"
	var on: Color = Comic.GOLD if not blocked else Comic.GOLD_DEEP
	var x0: float = r.position.x + 5.0
	var cx: float = x0 + half
	draw_rect(Rect2(x0, top, half, mid - top), on if left else face)
	draw_rect(Rect2(cx, top, half, mid - top), on if right else face)
	if text == "MMB":
		draw_rect(Rect2(cx - 2.0, top, 4.0, mid - top), on)
	draw_rect(Rect2(x0, top, half * 2.0, r.size.y - 10.0), Comic.INK, false, 2.0)
	draw_line(Vector2(x0, mid), Vector2(x0 + half * 2.0, mid), Comic.INK, 2.0)
	draw_line(Vector2(cx, top), Vector2(cx, mid), Comic.INK, 2.0)
