class_name ScreenKit
extends RefCounted
## Shared drawing / layout helpers for the end-of-run screens: fonts, text fitting, the crew silhouette, textures.

const NAVY: Color = Color("0f1a3a")
const NAVY_LIGHT: Color = Color("1c2c5e")
const GOLD: Color = Color("f5b800")
const RED: Color = Color("e63946")
const CREAM: Color = Color("fff6e0")
const INK: Color = Color("1a1426")
const THEME_PATH: String = "res://ui_theme/capers_theme.tres"

static var _fonts: Dictionary = {}


# ---------------------------------------------------------------- fonts

static func bangers() -> Font:
	return _font("bangers", "res://ui_theme/fonts/Bangers-Regular.ttf")


static func serif(bold: bool = false, italic: bool = false) -> Font:
	var f: String = "Regular"
	if bold and italic:
		f = "BoldItalic"
	elif bold:
		f = "Bold"
	elif italic:
		f = "Italic"
	return _font("serif" + f, "res://screens/fonts/LiberationSerif-%s.ttf" % f)


static func nunito(weight: int = 800) -> Font:
	var key: String = "nunito%d" % weight
	if _fonts.has(key):
		return _fonts[key]
	var fv: FontVariation = FontVariation.new()
	fv.base_font = load("res://ui_theme/fonts/Nunito-Variable.ttf") as Font
	fv.variation_opentype = {2003265652: weight}
	_fonts[key] = fv
	return fv


static func _font(key: String, path: String) -> Font:
	if _fonts.has(key):
		return _fonts[key]
	var f: Font = load(path) as Font
	_fonts[key] = f
	return f


# ---------------------------------------------------------------- text

## Biggest font size (<= max_size, >= min_size) at which `text` wraps inside `width` and stays within `max_h`.
static func fit_size(font: Font, text: String, width: float, max_h: float, max_size: int, min_size: int, line_gap: float = 0.0) -> int:
	max_size = maxi(max_size, 1)
	min_size = clampi(min_size, 1, max_size)
	var size: int = max_size
	while size > min_size:
		var sz: Vector2 = font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, width, size, -1, TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE)
		var lines: float = sz.y / maxf(1.0, font.get_height(size))
		if sz.y + line_gap * maxf(0.0, lines - 1.0) <= max_h and sz.x <= width + 0.5:
			break
		size -= 1
	return size


## A Label placed by pixel rect, wrapped, with the font size shrunk so the text always fits. Never clips.
static func label(text: String, font: Font, color: Color, pos: Vector2, size: Vector2, max_size: int, min_size: int = 8,
		align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, valign: VerticalAlignment = VERTICAL_ALIGNMENT_CENTER,
		outline: Color = Color(0, 0, 0, 0), outline_size: int = 0, line_gap: float = 0.0) -> Label:
	var l: Label = Label.new()
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.text = text
	l.position = pos
	l.custom_minimum_size = Vector2(size.x, 0.0)
	l.size = size
	l.horizontal_alignment = align
	l.vertical_alignment = valign
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fs: int = fit_size(font, text, size.x - outline_size * 2.0, size.y, max_size, min_size, line_gap)
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", color)
	l.add_theme_constant_override("line_spacing", int(line_gap))
	if outline_size > 0:
		l.add_theme_color_override("font_outline_color", outline)
		l.add_theme_constant_override("outline_size", outline_size)
	return l


## Single-line shouty text that shrinks to fit the width.
static func shout(text: String, font: Font, color: Color, pos: Vector2, size: Vector2, max_size: int,
		outline: Color = NAVY, outline_size: int = 0, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var s: int = max_size
	while s > 10 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x > size.x - outline_size * 2.0:
		s -= 1
	var l: Label = label(text, font, color, pos, size, s, s, align, VERTICAL_ALIGNMENT_CENTER, outline, outline_size)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	l.size = size
	return l


static func darker(c: Color, amount: float = 0.35) -> Color:
	return c.darkened(amount)


static func sfx(id: StringName, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	Sfx.play(id, volume_db, pitch)


# ---------------------------------------------------------------- textures

static func rect_texture() -> Texture2D:
	var img: Image = Image.create(8, 8, false, Image.FORMAT_RGBA8)
	img.fill(Color.WHITE)
	return ImageTexture.create_from_image(img)


## A small green banknote (white-tinted bits so CPUParticles can't recolour the important bits: it is used un-tinted).
static func banknote_texture() -> Texture2D:
	var w: int = 56
	var h: int = 28
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	var edge: Color = Color("1e5b37")
	var face: Color = Color("7cc99a")
	var mid: Color = Color("a9e0bd")
	for y: int in h:
		for x: int in w:
			var c: Color = face
			if x < 2 or y < 2 or x >= w - 2 or y >= h - 2:
				c = edge
			elif x < 5 or y < 5 or x >= w - 5 or y >= h - 5:
				c = mid
			else:
				var dx: float = x - w * 0.5
				var dy: float = y - h * 0.5
				var d: float = sqrt(dx * dx + dy * dy)
				if d < 8.5 and d > 6.0:
					c = edge
				elif d <= 6.0:
					c = mid
				# the dollar sign: a vertical bar and two arcs-ish dashes
				if absf(dx) < 1.0 and absf(dy) < 7.0:
					c = edge
				if absf(dy) < 5.0 and absf(dx) < 3.0 and (int(absf(dy)) % 3 == 0):
					c = edge
				if x > 8 and x < 15 and y > 8 and y < 11:
					c = edge
				if x > w - 15 and x < w - 8 and y > h - 11 and y < h - 8:
					c = edge
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)


# ---------------------------------------------------------------- the crew silhouette

## Draws one caped, masked hero silhouette. `feet` is the point between the feet, `h` the full height in pixels.
## pose: 0 hands up (surrender), 1 cheer (V), 2 sprint with loot bag, 3 shrug, 4 holding a placard, 5 unused, 6 cuffed (hands front)
static func draw_hero(ci: CanvasItem, feet: Vector2, h: float, col: Color, pose: int = 1, ol: float = 3.0, phase: float = 0.0, squash: Vector2 = Vector2.ONE) -> void:
	var navy: Color = NAVY
	var cape_col: Color = col.darkened(0.38)
	var lean: float = 0.0
	if pose == 2:
		lean = 0.20
	ci.draw_set_transform(feet, lean, squash)
	var arm_w: float = h * 0.085
	var leg_w: float = h * 0.095
	var sw: float = h * 0.17
	var hw: float = h * 0.115
	var head_r: float = h * 0.105
	var head_c: Vector2 = Vector2(0.0, -h * 0.855)
	var sh_y: float = -h * 0.715
	var hip_y: float = -h * 0.40
	# --- cape (behind everything)
	var cape: PackedVector2Array
	if pose == 2:
		var wv: float = sin(phase) * h * 0.03
		cape = PackedVector2Array([Vector2(sw * 0.6, sh_y), Vector2(-sw * 0.6, sh_y), Vector2(-h * 0.42, sh_y - h * 0.02 + wv), Vector2(-h * 0.56, sh_y + h * 0.10 - wv),
			Vector2(-h * 0.44, sh_y + h * 0.22 + wv), Vector2(-h * 0.10, hip_y + h * 0.04)])
	else:
		cape = PackedVector2Array([Vector2(-sw * 0.8, sh_y), Vector2(sw * 0.8, sh_y), Vector2(sw * 1.55, -h * 0.17 + sin(phase) * h * 0.01), Vector2(sw * 0.5, -h * 0.10),
			Vector2(0, -h * 0.15), Vector2(-sw * 0.5, -h * 0.10), Vector2(-sw * 1.55, -h * 0.17 - sin(phase) * h * 0.01)])
	ci.draw_colored_polygon(cape, cape_col)
	ci.draw_polyline(_closed(cape), navy, ol, true)
	# --- legs
	var l0: Vector2 = Vector2(-hw * 0.5, hip_y)
	var l1: Vector2 = Vector2(hw * 0.5, hip_y)
	var f0: Vector2 = Vector2(-hw * 0.7, -leg_w * 0.4)
	var f1: Vector2 = Vector2(hw * 0.7, -leg_w * 0.4)
	if pose == 2:
		var sp: float = sin(phase * 2.0) * h * 0.14
		f0 = Vector2(-h * 0.20 + sp, -h * 0.03)
		f1 = Vector2(h * 0.20 - sp, -h * 0.07)
	_capsule(ci, l0, f0, leg_w, col, navy, ol)
	_capsule(ci, l1, f1, leg_w, col, navy, ol)
	# boots
	ci.draw_circle(f0, leg_w * 0.62, navy)
	ci.draw_circle(f1, leg_w * 0.62, navy)
	# --- torso
	var torso: PackedVector2Array = PackedVector2Array([Vector2(-sw, sh_y), Vector2(-sw * 0.6, sh_y - h * 0.035), Vector2(sw * 0.6, sh_y - h * 0.035), Vector2(sw, sh_y),
		Vector2(hw * 1.05, hip_y), Vector2(-hw * 1.05, hip_y)])
	ci.draw_colored_polygon(torso, col)
	ci.draw_polyline(_closed(torso), navy, ol, true)
	# belt and emblem
	var belt: PackedVector2Array = PackedVector2Array([Vector2(-hw * 1.05, hip_y - h * 0.04), Vector2(hw * 1.05, hip_y - h * 0.04), Vector2(hw * 1.05, hip_y), Vector2(-hw * 1.05, hip_y)])
	ci.draw_colored_polygon(belt, navy)
	var emblem: Color = Color("fff6e0") if col.get_luminance() < 0.6 else navy
	_star(ci, Vector2(0, sh_y + h * 0.105), h * 0.065, emblem)
	# --- arms
	var s_l: Vector2 = Vector2(-sw * 0.95, sh_y + h * 0.01)
	var s_r: Vector2 = Vector2(sw * 0.95, sh_y + h * 0.01)
	match pose:
		0:
			_arm(ci, s_l, Vector2(-h * 0.26, sh_y - h * 0.02), Vector2(-h * 0.22, -h * 1.02), arm_w, col, navy, ol)
			_arm(ci, s_r, Vector2(h * 0.26, sh_y - h * 0.02), Vector2(h * 0.22, -h * 1.02), arm_w, col, navy, ol)
		1:
			_arm(ci, s_l, Vector2(-h * 0.25, sh_y - h * 0.10), Vector2(-h * 0.33, -h * 1.0), arm_w, col, navy, ol)
			_arm(ci, s_r, Vector2(h * 0.25, sh_y - h * 0.10), Vector2(h * 0.33, -h * 1.0), arm_w, col, navy, ol)
		2:
			_arm(ci, s_l, Vector2(-h * 0.20, sh_y + h * 0.10), Vector2(-h * 0.30, sh_y - h * 0.01), arm_w, col, navy, ol)
			_arm(ci, s_r, Vector2(h * 0.16, sh_y + h * 0.12), Vector2(h * 0.14 + sin(phase * 2.0) * h * 0.06, sh_y + h * 0.28), arm_w, col, navy, ol)
		3:
			_arm(ci, s_l, Vector2(-h * 0.24, sh_y + h * 0.17), Vector2(-h * 0.20, sh_y - h * 0.05), arm_w, col, navy, ol)
			_arm(ci, s_r, Vector2(h * 0.24, sh_y + h * 0.17), Vector2(h * 0.20, sh_y - h * 0.05), arm_w, col, navy, ol)
		4:
			_arm(ci, s_l, Vector2(-h * 0.19, sh_y + h * 0.18), Vector2(-h * 0.17, -h * 0.40), arm_w, col, navy, ol)
			_arm(ci, s_r, Vector2(h * 0.19, sh_y + h * 0.18), Vector2(h * 0.17, -h * 0.40), arm_w, col, navy, ol)
		6:
			_arm(ci, s_l, Vector2(-h * 0.13, sh_y + h * 0.20), Vector2(-h * 0.03, -h * 0.42), arm_w, col, navy, ol)
			_arm(ci, s_r, Vector2(h * 0.13, sh_y + h * 0.20), Vector2(h * 0.03, -h * 0.42), arm_w, col, navy, ol)
			ci.draw_rect(Rect2(-h * 0.07, -h * 0.445, h * 0.14, h * 0.035), Color("c0c6d4"))
			ci.draw_rect(Rect2(-h * 0.07, -h * 0.445, h * 0.14, h * 0.035), navy, false, ol * 0.7)
		_:
			_arm(ci, s_l, Vector2(-h * 0.17, sh_y + h * 0.17), Vector2(-h * 0.17, -h * 0.40), arm_w, col, navy, ol)
			_arm(ci, s_r, Vector2(h * 0.17, sh_y + h * 0.17), Vector2(h * 0.17, -h * 0.40), arm_w, col, navy, ol)
	if pose == 2:
		_loot_bag(ci, Vector2(-h * 0.34, sh_y + h * 0.07), h * 0.30)
	# --- head, mask, eyes
	ci.draw_circle(head_c, head_r + ol * 0.5, navy)
	ci.draw_circle(head_c, head_r - ol * 0.5, col.lightened(0.12))
	var mw: float = head_r * 0.93
	var mask: PackedVector2Array = PackedVector2Array([Vector2(-mw, -head_r * 0.30), Vector2(-mw * 0.2, -head_r * 0.12), Vector2(mw * 0.2, -head_r * 0.12), Vector2(mw, -head_r * 0.30),
		Vector2(mw, head_r * 0.34), Vector2(-mw, head_r * 0.34)])
	var moved: PackedVector2Array = PackedVector2Array()
	for p: Vector2 in mask:
		moved.append(p + head_c)
	ci.draw_colored_polygon(moved, Color("141423"))
	ci.draw_circle(head_c + Vector2(-head_r * 0.40, head_r * 0.02), head_r * 0.20, Color.WHITE)
	ci.draw_circle(head_c + Vector2(head_r * 0.40, head_r * 0.02), head_r * 0.20, Color.WHITE)
	ci.draw_circle(head_c + Vector2(-head_r * 0.36 + (0.12 * head_r if pose == 2 else 0.0), head_r * 0.04), head_r * 0.08, navy)
	ci.draw_circle(head_c + Vector2(head_r * 0.44 + (0.12 * head_r if pose == 2 else 0.0), head_r * 0.04), head_r * 0.08, navy)
	ci.draw_arc(head_c, head_r, 0.0, TAU, 28, navy, ol, true)
	# mask tails
	ci.draw_line(head_c + Vector2(-head_r * 0.95, -head_r * 0.05), head_c + Vector2(-head_r * 1.5, head_r * 0.20 + sin(phase) * head_r * 0.1), Color("141423"), ol * 1.6)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


static func _closed(poly: PackedVector2Array) -> PackedVector2Array:
	var out: PackedVector2Array = poly.duplicate()
	out.append(poly[0])
	return out


static func _capsule(ci: CanvasItem, a: Vector2, b: Vector2, w: float, col: Color, outline: Color, ol: float) -> void:
	ci.draw_line(a, b, outline, w + ol * 2.0)
	ci.draw_circle(a, w * 0.5 + ol, outline)
	ci.draw_circle(b, w * 0.5 + ol, outline)
	ci.draw_line(a, b, col, w)
	ci.draw_circle(a, w * 0.5, col)
	ci.draw_circle(b, w * 0.5, col)


static func _arm(ci: CanvasItem, shoulder: Vector2, elbow: Vector2, hand: Vector2, w: float, col: Color, outline: Color, ol: float) -> void:
	ci.draw_line(shoulder, elbow, outline, w + ol * 2.0)
	ci.draw_line(elbow, hand, outline, w + ol * 2.0)
	ci.draw_circle(shoulder, w * 0.5 + ol, outline)
	ci.draw_circle(elbow, w * 0.5 + ol, outline)
	ci.draw_circle(hand, w * 0.58 + ol, outline)
	ci.draw_line(shoulder, elbow, col, w)
	ci.draw_line(elbow, hand, col, w)
	ci.draw_circle(elbow, w * 0.5, col)
	ci.draw_circle(hand, w * 0.58, Color("f2d5b0"))


static func _star(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	var pts: PackedVector2Array = PackedVector2Array()
	for i: int in 10:
		var rr: float = r if i % 2 == 0 else r * 0.45
		var a: float = -PI * 0.5 + i * PI / 5.0
		pts.append(c + Vector2(cos(a), sin(a)) * rr)
	ci.draw_colored_polygon(pts, col)


static func _loot_bag(ci: CanvasItem, c: Vector2, size: float) -> void:
	var pts: PackedVector2Array = PackedVector2Array([Vector2(-0.18, -0.30), Vector2(0.18, -0.30), Vector2(0.14, -0.20), Vector2(0.34, 0.06), Vector2(0.30, 0.32),
		Vector2(0.0, 0.40), Vector2(-0.30, 0.32), Vector2(-0.34, 0.06), Vector2(-0.14, -0.20)])
	var scaled: PackedVector2Array = PackedVector2Array()
	for p: Vector2 in pts:
		scaled.append(c + p * size)
	ci.draw_colored_polygon(scaled, Color("b88a4a"))
	ci.draw_polyline(_closed(scaled), NAVY, maxf(2.0, size * 0.03), true)
	ci.draw_line(c + Vector2(-0.16, -0.26) * size, c + Vector2(0.16, -0.26) * size, NAVY, maxf(2.0, size * 0.05))
	var f: Font = bangers()
	var fs: int = int(size * 0.5)
	var ts: Vector2 = f.get_string_size("$", HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
	ci.draw_string(f, c + Vector2(-ts.x * 0.5, size * 0.18), "$", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("1e5b37"))
