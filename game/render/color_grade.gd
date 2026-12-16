class_name ColorGrade
extends RefCounted
## Builds the 3D colour-grading LUT used by Environment.adjustment_color_correction (zero runtime cost beyond one texture
## fetch). Procedural so it is reviewable and tunable in code: neutral whites, lifted blacks (about 2%), teal pushed into
## the shadows, warm into the upper mids, a gentle S-curve. `look` blends the zone flavour: 0 street (cool shadows),
## 1 interior (warmer mids), 2 vault (steel-blue shadows, restrained gold).
## No external add-on is vendored: the HotSpudLab stack is a compute CompositorEffect (heavier, 4.7-era); a 32^3 LUT plus
## the ScreenFinish pass covers the same ground for under 0.3 ms.

const SIZE: int = 32

static var _cache: Dictionary = {}


static func get_lut(look: int = 0) -> ImageTexture3D:
	if _cache.has(look):
		return _cache[look]
	var t: ImageTexture3D = _build(look)
	_cache[look] = t
	return t


static func _smooth(a: float, b: float, x: float) -> float:
	var t: float = clampf((x - a) / (b - a), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


static func grade(c: Color, look: int) -> Color:
	var lift: float = 0.02
	var shadow_tint: Vector3 = Vector3(-0.020, 0.006, 0.026) # teal-blue
	var mid_tint: Vector3 = Vector3(0.020, 0.008, -0.016) # warm
	var sat: float = 1.04
	match look:
		1:
			shadow_tint = Vector3(-0.010, 0.004, 0.014)
			mid_tint = Vector3(0.030, 0.012, -0.022)
		2:
			shadow_tint = Vector3(-0.022, 0.004, 0.034)
			mid_tint = Vector3(0.010, 0.006, 0.0)
			sat = 0.98
	var r: float = c.r
	var g: float = c.g
	var b: float = c.b
	var l: float = r * 0.2126 + g * 0.7152 + b * 0.0722
	# S-curve on each channel (mild, pivot at mid grey), then saturation around luma.
	var curve: Callable = func(x: float) -> float:
		return lerpf(x, x * x * (3.0 - 2.0 * x), 0.22)
	r = curve.call(r)
	g = curve.call(g)
	b = curve.call(b)
	l = curve.call(l)
	r = l + (r - l) * sat
	g = l + (g - l) * sat
	b = l + (b - l) * sat
	var sw: float = 1.0 - _smooth(0.0, 0.5, l)
	var mw: float = _smooth(0.15, 0.5, l) * (1.0 - _smooth(0.7, 1.0, l)) # nothing at white, so whites stay neutral
	r += shadow_tint.x * sw + mid_tint.x * mw
	g += shadow_tint.y * sw + mid_tint.y * mw
	b += shadow_tint.z * sw + mid_tint.z * mw
	r = lift + r * (1.0 - lift)
	g = lift + g * (1.0 - lift)
	b = lift + b * (1.0 - lift)
	return Color(clampf(r, 0.0, 1.0), clampf(g, 0.0, 1.0), clampf(b, 0.0, 1.0))


static func _build(look: int) -> ImageTexture3D:
	var layers: Array[Image] = []
	var n1: float = float(SIZE - 1)
	for z: int in SIZE:
		var img: Image = Image.create(SIZE, SIZE, false, Image.FORMAT_RGB8)
		for y: int in SIZE:
			for x: int in SIZE:
				img.set_pixel(x, y, grade(Color(x / n1, y / n1, z / n1), look))
		layers.append(img)
	var tex: ImageTexture3D = ImageTexture3D.new()
	tex.create(Image.FORMAT_RGB8, SIZE, SIZE, SIZE, false, layers)
	return tex
