class_name CapersLogo
extends Control
## The animated CAPERS logo lockup: six slammed-in Bangers letters (navy outline, cream rim, red extrusion,
## gold-to-orange gradient fill), a domino mask snapped onto the A, and a stamped red tagline ribbon.
## Built entirely in code, no image assets. Reusable by any screen:
##   var logo := preload("res://cinematics/title/capers_logo.tscn").instantiate() as CapersLogo
##   add_child(logo); logo.scale_to(640.0); logo.play_intro()   # or logo.set_settled() for a static, idling logo
## The node is DESIGN_SIZE (1000x380) in its own units and scales about its centre; scale_to() sets the on-screen width.

signal impact(strength: float, global_pos: Vector2)  ## a letter / the mask / the ribbon hit. Strength 0..1 for screen shake.
signal intro_finished

const FONT: Font = preload("res://ui_theme/fonts/Bangers-Regular.ttf")
const FILL_SHADER: Shader = preload("res://cinematics/title/glyph_fill.gdshader")
const DESIGN_SIZE: Vector2 = Vector2(1000.0, 450.0)
const WORD: String = "CAPERS"
const FONT_SIZE: int = 320
const TILTS: Array[float] = [-5.0, 3.0, -2.5, 2.5, -3.5, 4.5]
const LIFTS: Array[float] = [8.0, -10.0, 6.0, -8.0, 4.0, -6.0]
const SCALES: Array[float] = [1.0, 1.1, 1.0, 1.0, 1.0, 1.04]
const BASELINE: float = 318.0
const EXTRUDE: int = 24
const NAVY: Color = Color("070d24")
const CREAM: Color = Color("fff4d6")
const RED: Color = Color("e63946")
const RED_DARK: Color = Color("8f1d2c")
const GOLD: Color = Color("f5b800")
const CAP_HEIGHT: float = 0.70
const TAGLINE: String = "STEAL YOUR POWERS BACK!"

var show_tagline: bool = true
var idle_enabled: bool = true

var _letters: Array[Control] = []
var _fills: Array[ShaderMaterial] = []
var _rest: Array[Vector2] = []
var _mask: LogoMask
var _ribbon: Ribbon
var _fx: LogoFx
var _tweens: Array[Tween] = []
var _t: float = 0.0
var _idle: bool = false
var _finished: bool = false


func _init() -> void:
	custom_minimum_size = DESIGN_SIZE
	size = DESIGN_SIZE
	pivot_offset = DESIGN_SIZE * 0.5
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	_build()
	set_process(false)
	resized.connect(func() -> void: pivot_offset = size * 0.5)


## Scales the whole lockup (about its centre) so it measures `width_px` on screen.
func scale_to(width_px: float) -> void:
	var s: float = width_px / DESIGN_SIZE.x
	scale = Vector2(s, s)


## On-screen size after scale_to().
func scaled_size() -> Vector2:
	return DESIGN_SIZE * scale


## Letters slam in one by one, the mask snaps on, the ribbon is stamped. ~3.2 s. Emits intro_finished, then idles.
func play_intro() -> void:
	_kill_tweens()
	_finished = false
	_idle = false
	set_process(true)
	for i: int in _letters.size():
		_letters[i].visible = false
		_set_hit(i, 0.0)
	_mask.visible = false
	_ribbon.visible = false
	_fx.clear()
	for i: int in _letters.size():
		_after(0.30 + float(i) * 0.27, _drop.bind(i))
	_after(2.10, _snap_mask)
	if show_tagline:
		_after(2.75, _stamp_ribbon)
	_after(3.25, _finish_intro)


## Skips straight to the final composition and starts idling.
func set_settled() -> void:
	_kill_tweens()
	for i: int in _letters.size():
		var l: Control = _letters[i]
		l.visible = true
		l.modulate.a = 1.0
		l.scale = Vector2.ONE
		l.position = _rest[i]
		l.rotation_degrees = TILTS[i]
		_set_hit(i, 0.0)
	_mask.visible = true
	_mask.position = _mask_rest()
	_mask.rotation_degrees = -7.0
	_mask.scale = Vector2.ONE
	_ribbon.visible = show_tagline
	_ribbon.modulate.a = 1.0
	_ribbon.scale = Vector2.ONE
	_ribbon.rotation_degrees = -2.0
	_fx.clear()
	_idle = true
	set_process(true)
	if not _finished:
		_finished = true
		intro_finished.emit()


func is_settled() -> bool:
	return _finished


func _process(delta: float) -> void:
	_t += delta
	if not _idle or not idle_enabled:
		return
	for i: int in _letters.size():
		var l: Control = _letters[i]
		l.position = _rest[i] + Vector2(0.0, sin(_t * 1.5 + float(i) * 0.9) * 4.0)
		l.rotation_degrees = TILTS[i] + sin(_t * 1.05 + float(i) * 1.3) * 0.7
	_mask.position = _mask_rest() + Vector2(0.0, sin(_t * 1.5 + 1.0 * 0.9) * 4.0)
	_mask.look = Vector2(sin(_t * 0.7), 0.5 * cos(_t * 0.45))
	_mask.blink = maxf(0.0, 1.0 - absf(fposmod(_t, 4.3) - 0.1) * 12.0)
	_mask.queue_redraw()
	# a shine sweeps across every ~5 s
	var ph: float = fposmod(_t, 5.0) / 1.4
	var sx: float = lerpf(-260.0, 1300.0, clampf(ph, 0.0, 1.0)) if ph < 1.0 else -2000.0
	for m: ShaderMaterial in _fills:
		m.set_shader_parameter("shine", sx)


# ---------------------------------------------------------------- build

func _build() -> void:
	var widths: Array[float] = []
	var total: float = 0.0
	for i: int in WORD.length():
		var w: float = FONT.get_string_size(WORD[i], HORIZONTAL_ALIGNMENT_LEFT, -1, int(FONT_SIZE * SCALES[i])).x
		widths.append(w)
		total += w
	var gap: float = -6.0
	total += gap * float(WORD.length() - 1)
	var x: float = (DESIGN_SIZE.x - total) * 0.5 - 26.0  # ink is right-heavy (extrusion + bearings)
	for i: int in WORD.length():
		var fs: int = int(FONT_SIZE * SCALES[i])
		var asc: float = FONT.get_ascent(fs)
		var letter: Control = Control.new()
		letter.name = "Letter_%s" % WORD[i]
		letter.mouse_filter = Control.MOUSE_FILTER_IGNORE
		letter.size = Vector2(widths[i], FONT.get_height(fs))
		letter.pivot_offset = Vector2(widths[i] * 0.5, asc)
		var rest: Vector2 = Vector2(x, BASELINE - asc + LIFTS[i])
		letter.position = rest
		letter.rotation_degrees = TILTS[i]
		add_child(letter)
		var body: LogoGlyph = LogoGlyph.new()
		body.setup(WORD[i], fs, 0, null, letter.size)
		letter.add_child(body)
		var fill: LogoGlyph = LogoGlyph.new()
		var mat: ShaderMaterial = ShaderMaterial.new()
		mat.shader = FILL_SHADER
		mat.set_shader_parameter("y0", asc - fs * CAP_HEIGHT)
		mat.set_shader_parameter("height", fs * CAP_HEIGHT)
		mat.set_shader_parameter("letter_x", x)
		fill.setup(WORD[i], fs, 1, mat, letter.size)
		letter.add_child(fill)
		_letters.append(letter)
		_fills.append(mat)
		_rest.append(rest)
		x += widths[i] + gap
	_mask = LogoMask.new()
	_mask.size = Vector2(190.0, 88.0)
	_mask.pivot_offset = _mask.size * 0.5
	add_child(_mask)
	_ribbon = Ribbon.new()
	_ribbon.text = TAGLINE
	_ribbon.size = Vector2(760.0, 78.0)
	_ribbon.pivot_offset = _ribbon.size * 0.5
	_ribbon.position = Vector2((DESIGN_SIZE.x - 760.0) * 0.5, 352.0)
	_ribbon.rotation_degrees = -2.0
	_ribbon.visible = show_tagline
	add_child(_ribbon)
	_fx = LogoFx.new()
	_fx.size = DESIGN_SIZE
	_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fx)
	_mask.position = _mask_rest()
	_mask.rotation_degrees = -7.0


func _mask_rest() -> Vector2:
	# centred over the A, sitting on its upper body
	return Vector2(_rest[1].x + _letters[1].size.x * 0.5 - _mask.size.x * 0.5, BASELINE + LIFTS[1] - 162.0 - _mask.size.y * 0.5)


# ---------------------------------------------------------------- intro steps

func _after(delay: float, call: Callable) -> void:
	var tw: Tween = create_tween()
	_tweens.append(tw)
	tw.tween_interval(delay)
	tw.tween_callback(call)


func _kill_tweens() -> void:
	for tw: Tween in _tweens:
		if tw != null and tw.is_valid():
			tw.kill()
	_tweens.clear()


func _drop(i: int) -> void:
	var l: Control = _letters[i]
	l.visible = true
	l.modulate.a = 1.0
	l.position = _rest[i] + Vector2(0.0, -820.0)
	l.rotation_degrees = TILTS[i] + (28.0 if i % 2 == 0 else -28.0)
	l.scale = Vector2(0.85, 1.25)
	var tw: Tween = create_tween()
	_tweens.append(tw)
	tw.set_parallel(true)
	tw.tween_property(l, "position:y", _rest[i].y, 0.17).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(l, "rotation_degrees", TILTS[i], 0.17)
	tw.chain().tween_callback(_land.bind(i))


func _land(i: int) -> void:
	var l: Control = _letters[i]
	l.scale = Vector2(1.32, 0.66)
	_set_hit(i, 1.0)
	var tw: Tween = create_tween()
	_tweens.append(tw)
	tw.tween_property(l, "scale", Vector2(0.94, 1.12), 0.08).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "scale", Vector2.ONE, 0.32).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_ELASTIC)
	var tw2: Tween = create_tween()
	_tweens.append(tw2)
	tw2.tween_method(func(v: float) -> void: _set_hit(i, v), 1.0, 0.0, 0.22)
	var c: Vector2 = Vector2(_rest[i].x + l.size.x * 0.5, BASELINE + 8.0)
	_fx.burst(c, 1.0)
	impact.emit(0.55 + float(i) * 0.05, global_position + (c - pivot_offset) * scale + pivot_offset)


func _set_hit(i: int, v: float) -> void:
	_fills[i].set_shader_parameter("hit", v)


func _snap_mask() -> void:
	_mask.visible = true
	_mask.blink = 0.0
	var rest: Vector2 = _mask_rest()
	_mask.position = rest + Vector2(40.0, -520.0)
	_mask.rotation_degrees = 50.0
	_mask.scale = Vector2(0.8, 1.3)
	var tw: Tween = create_tween()
	_tweens.append(tw)
	tw.set_parallel(true)
	tw.tween_property(_mask, "position", rest, 0.16).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(_mask, "rotation_degrees", -7.0, 0.16)
	tw.chain().tween_callback(func() -> void:
		_mask.scale = Vector2(1.25, 0.7)
		var t2: Tween = create_tween()
		_tweens.append(t2)
		t2.tween_property(_mask, "scale", Vector2.ONE, 0.35).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_ELASTIC)
		_fx.burst(rest + _mask.size * 0.5, 1.3)
		impact.emit(0.8, global_position + (rest + _mask.size * 0.5 - pivot_offset) * scale + pivot_offset))


func _stamp_ribbon() -> void:
	_ribbon.visible = true
	_ribbon.modulate.a = 0.0
	_ribbon.scale = Vector2(2.6, 2.6)
	_ribbon.rotation_degrees = 8.0
	var tw: Tween = create_tween()
	_tweens.append(tw)
	tw.set_parallel(true)
	tw.tween_property(_ribbon, "modulate:a", 1.0, 0.08)
	tw.tween_property(_ribbon, "scale", Vector2.ONE, 0.14).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(_ribbon, "rotation_degrees", -2.0, 0.14)
	tw.chain().tween_callback(func() -> void:
		var c: Vector2 = _ribbon.position + _ribbon.size * 0.5
		_fx.burst(c, 1.5)
		impact.emit(0.7, global_position + (c - pivot_offset) * scale + pivot_offset)
		_ribbon.scale = Vector2(1.06, 0.88)
		var t2: Tween = create_tween()
		_tweens.append(t2)
		t2.tween_property(_ribbon, "scale", Vector2.ONE, 0.25).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK))


func _finish_intro() -> void:
	_idle = true
	if not _finished:
		_finished = true
		intro_finished.emit()


# ---------------------------------------------------------------- parts

## One glyph layer. mode 0 = extruded body + navy outline + cream rim, mode 1 = gradient fill (shader material).
class LogoGlyph extends Control:
	var _text: String
	var _fs: int
	var _mode: int = 0

	func setup(text: String, fs: int, mode: int, mat: Material, box: Vector2) -> void:
		_text = text
		_fs = fs
		_mode = mode
		material = mat
		size = box
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var f: Font = CapersLogo.FONT
		var pos: Vector2 = Vector2(0.0, f.get_ascent(_fs))
		var al: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT
		if _mode == 1:
			draw_string(f, pos, _text, al, -1, _fs, Color.WHITE)
			return
		# navy slab behind the whole extrusion
		var off: Vector2 = Vector2(0.55, 1.0)
		for k: int in range(CapersLogo.EXTRUDE, 0, -3):
			f.draw_string_outline(get_canvas_item(), pos + off * float(k), _text, al, -1, _fs, 36, CapersLogo.NAVY)
		# red extrusion, darker away from the face
		for k: int in range(CapersLogo.EXTRUDE, 0, -1):
			var c: Color = CapersLogo.RED.lerp(CapersLogo.RED_DARK, float(k) / float(CapersLogo.EXTRUDE))
			f.draw_string_outline(get_canvas_item(), pos + off * float(k), _text, al, -1, _fs, 20, c)
			f.draw_string(get_canvas_item(), pos + off * float(k), _text, al, -1, _fs, c)
		f.draw_string_outline(get_canvas_item(), pos, _text, al, -1, _fs, 30, CapersLogo.NAVY)
		f.draw_string_outline(get_canvas_item(), pos, _text, al, -1, _fs, 13, CapersLogo.CREAM)


## Domino mask with pupils that look around and an occasional blink.
class LogoMask extends Control:
	var look: Vector2 = Vector2.ZERO
	var blink: float = 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		var c: Vector2 = size * 0.5
		var body: PackedVector2Array = PackedVector2Array()
		# domino outline: swept wings, nose dip, tapered ends
		var pts: Array[Vector2] = [
			Vector2(-0.50, -0.02), Vector2(-0.44, -0.30), Vector2(-0.30, -0.46), Vector2(-0.14, -0.40),
			Vector2(-0.05, -0.30), Vector2(0.0, -0.26), Vector2(0.05, -0.30), Vector2(0.14, -0.40),
			Vector2(0.30, -0.46), Vector2(0.44, -0.30), Vector2(0.50, -0.02), Vector2(0.40, 0.26),
			Vector2(0.27, 0.44), Vector2(0.13, 0.40), Vector2(0.06, 0.22), Vector2(0.0, 0.16),
			Vector2(-0.06, 0.22), Vector2(-0.13, 0.40), Vector2(-0.27, 0.44), Vector2(-0.40, 0.26)]
		var sm: PackedVector2Array = PackedVector2Array(pts)
		for _it: int in 3:  # Chaikin corner cutting -> smooth organic outline
			var nxt: PackedVector2Array = PackedVector2Array()
			for k: int in sm.size():
				var p0: Vector2 = sm[k]
				var p1: Vector2 = sm[(k + 1) % sm.size()]
				nxt.append(p0.lerp(p1, 0.25))
				nxt.append(p0.lerp(p1, 0.75))
			sm = nxt
		for p: Vector2 in sm:
			body.append(c + Vector2(p.x * w, p.y * h * 1.15))
		var outline: PackedVector2Array = body.duplicate()
		outline.append(body[0])
		draw_colored_polygon(body, Color("141b3f"))
		draw_polyline(outline, CapersLogo.CREAM, 5.0, true)
		draw_polyline(outline, CapersLogo.NAVY, 2.0, true)
		# glossy highlight
		draw_polyline(PackedVector2Array([c + Vector2(-0.38 * w, -0.14 * h), c + Vector2(-0.28 * w, -0.30 * h), c + Vector2(-0.17 * w, -0.28 * h)]),
				Color(1, 1, 1, 0.35), 4.0, true)
		# eye holes
		var eh: float = lerpf(1.0, 0.12, blink)
		for s: float in [-1.0, 1.0]:
			var ec: Vector2 = c + Vector2(s * 0.235 * w, 0.0)
			var ring: PackedVector2Array = PackedVector2Array()
			var fill: PackedVector2Array = PackedVector2Array()
			for k: int in 28:
				var a: float = TAU * float(k) / 28.0
				var ex: float = cos(a) * 0.150 * w
				var ey: float = sin(a) * 0.150 * w * 0.62 * eh
				# tilt the eye holes inward (angry-cute)
				ey += -s * ex * 0.30
				fill.append(ec + Vector2(ex, ey))
			ring = fill.duplicate()
			ring.append(fill[0])
			draw_colored_polygon(fill, CapersLogo.CREAM)
			draw_polyline(ring, CapersLogo.NAVY, 3.0, true)
			var pc: Vector2 = ec + Vector2(look.x * 0.045 * w, look.y * 0.035 * w - 0.0)
			if eh > 0.4:
				draw_circle(pc, 0.050 * w, Color("0b1030"))
				draw_circle(pc + Vector2(-0.016 * w, -0.016 * w), 0.016 * w, Color.WHITE)


## Red swallow-tail ribbon with the tagline.
class Ribbon extends Control:
	var text: String = ""

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		var body: PackedVector2Array = PackedVector2Array([
			Vector2(26, 0), Vector2(w - 26, 0), Vector2(w, h * 0.5), Vector2(w - 26, h), Vector2(26, h), Vector2(0, h * 0.5)])
		var sh: PackedVector2Array = PackedVector2Array()
		for p: Vector2 in body:
			sh.append(p + Vector2(6, 8))
		draw_colored_polygon(sh, CapersLogo.NAVY)
		draw_colored_polygon(body, CapersLogo.RED)
		var edge: PackedVector2Array = body.duplicate()
		edge.append(body[0])
		draw_polyline(edge, CapersLogo.NAVY, 6.0, true)
		draw_polyline(edge, CapersLogo.CREAM, 2.0, true)
		draw_rect(Rect2(26, 6, w - 52, h * 0.22), Color(1, 1, 1, 0.12))
		var f: Font = CapersLogo.FONT
		var fs: int = 48
		var tw: Vector2 = f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
		var pos: Vector2 = Vector2((w - tw.x) * 0.5, (h + f.get_ascent(fs) - f.get_descent(fs)) * 0.5)
		f.draw_string_outline(get_canvas_item(), pos + Vector2(0, 3), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 8, CapersLogo.NAVY)
		draw_string(f, pos + Vector2(0, 3), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, CapersLogo.NAVY)
		draw_string(f, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, CapersLogo.CREAM)


## Comic impact lines and a ring at each slam.
class LogoFx extends Control:
	var _bursts: Array[Dictionary] = []

	func burst(at: Vector2, strength: float) -> void:
		_bursts.append({"p": at, "t": 0.0, "s": strength, "r": randf() * TAU})
		set_process(true)

	func clear() -> void:
		_bursts.clear()
		queue_redraw()

	func _ready() -> void:
		set_process(false)

	func _process(delta: float) -> void:
		for b: Dictionary in _bursts:
			b["t"] = float(b["t"]) + delta
		_bursts = _bursts.filter(func(b: Dictionary) -> bool: return float(b["t"]) < 0.4)
		if _bursts.is_empty():
			set_process(false)
		queue_redraw()

	func _draw() -> void:
		for b: Dictionary in _bursts:
			var k: float = float(b["t"]) / 0.4
			var s: float = float(b["s"])
			var p: Vector2 = b["p"]
			var a: float = 1.0 - k
			var e: float = 1.0 - pow(1.0 - k, 3.0)
			for i: int in 12:
				var ang: float = float(b["r"]) + TAU * float(i) / 12.0
				var d: Vector2 = Vector2(cos(ang), sin(ang))
				var r0: float = (40.0 + 90.0 * e) * s
				var r1: float = r0 + (26.0 + 44.0 * (1.0 - e)) * s * (1.0 if i % 2 == 0 else 0.6)
				draw_line(p + d * r0, p + d * r1, Color(1.0, 0.92, 0.55, a), 6.0 * (1.0 - k) + 1.5, true)
			draw_arc(p, (30.0 + 80.0 * e) * s, 0.0, TAU, 40, Color(1, 1, 1, a * 0.5), 4.0 * (1.0 - k) + 1.0, true)
