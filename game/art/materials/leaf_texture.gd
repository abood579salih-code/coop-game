class_name LeafTexture
extends RefCounted
## Procedural leaf-sprig texture for the foliage cards: a bunch of small pointed leaves on twigs, alpha-cut, luminance
## shading with a lighter midrib and a darker rim (tinted by vertex colour in foliage.gdshader). Built once, cached.

static var _tex: ImageTexture


static func get_tex() -> ImageTexture:
	if _tex == null:
		_tex = ImageTexture.create_from_image(_make(128))
	return _tex


static func _make(size: int) -> Image:
	var img: Image = Image.create(size, size, true, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 77
	var s: float = float(size)
	var leaves: Array[Dictionary] = []
	# twigs radiating from the bottom centre, leaves along them
	for t: int in 7:
		var ang: float = deg_to_rad(-90.0 + (float(t) - 3.0) * 20.0 + rng.randf_range(-6.0, 6.0))
		var base: Vector2 = Vector2(s * 0.5, s * 0.96)
		var tw_len: float = s * rng.randf_range(0.55, 0.85)
		var dir: Vector2 = Vector2(cos(ang), sin(ang))
		for j: int in 6:
			var f: float = (float(j) + 1.0) / 6.0
			var p: Vector2 = base + dir * tw_len * f
			for side: float in [-1.0, 1.0]:
				var la: float = ang + side * deg_to_rad(rng.randf_range(35.0, 65.0))
				leaves.append({"p": p, "a": la, "len": s * rng.randf_range(0.11, 0.17), "wid": s * rng.randf_range(0.035, 0.055), "tone": rng.randf_range(0.65, 1.0)})
		leaves.append({"p": base + dir * tw_len, "a": ang, "len": s * 0.15, "wid": s * 0.05, "tone": rng.randf_range(0.8, 1.0)})
	for lf: Dictionary in leaves:
		_leaf(img, lf["p"], lf["a"], lf["len"], lf["wid"], lf["tone"])
	img.generate_mipmaps()
	return img


static func _leaf(img: Image, base: Vector2, ang: float, length: float, width: float, tone: float) -> void:
	var dir: Vector2 = Vector2(cos(ang), sin(ang))
	var nrm: Vector2 = Vector2(-dir.y, dir.x)
	var tip: Vector2 = base + dir * length
	var x0: int = maxi(int(minf(base.x, tip.x) - width - 1.0), 0)
	var x1: int = mini(int(maxf(base.x, tip.x) + width + 1.0), img.get_width() - 1)
	var y0: int = maxi(int(minf(base.y, tip.y) - width - 1.0), 0)
	var y1: int = mini(int(maxf(base.y, tip.y) + width + 1.0), img.get_height() - 1)
	for y: int in range(y0, y1 + 1):
		for x: int in range(x0, x1 + 1):
			var rel: Vector2 = Vector2(float(x) + 0.5, float(y) + 0.5) - base
			var u: float = rel.dot(dir) / length # 0 at the stem, 1 at the tip
			if u < 0.0 or u > 1.0:
				continue
			var w: float = rel.dot(nrm) / width
			var half: float = sin(u * PI) * (1.0 - 0.35 * u) # leaf outline: widest a third of the way up, pointed tip
			if absf(w) > half:
				continue
			var edge: float = absf(w) / maxf(half, 0.001)
			var lum: float = tone * (0.55 + 0.45 * (1.0 - edge * edge)) + (0.18 if absf(w) < 0.12 else 0.0)
			lum = clampf(lum * (0.88 + 0.12 * (w * 0.5 + 0.5)), 0.0, 1.0)
			img.set_pixel(x, y, Color(lum, lum, lum, 1.0))
