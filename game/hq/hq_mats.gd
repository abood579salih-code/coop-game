class_name HqMats
extends RefCounted
## HQ materials: procedural, real-scale textures (brick 21.5 x 6.5 cm, 45 cm lino squares, 14 cm planks) mapped with
## world triplanar UVs so tiling is right on any box. Placeholder level: no image files, no autoloads.

## name -> {col, rough, metal, tex, tile (Vector2: metres per repeat in the u and v direction), emit, alpha}
const DEFS: Dictionary = {
	"brick": {"col": "#b0603f", "rough": 0.9, "tex": "brick", "tile": Vector2(0.86, 0.52)},
	"brick_painted": {"col": "#d8cdb8", "rough": 0.9, "tex": "brick", "tile": Vector2(0.86, 0.52)},
	"concrete_oily": {"col": "#6b6d6e", "rough": 0.55, "tex": "mottle", "tile": Vector2(2, 2)},
	"corrugated": {"col": "#8c9498", "rough": 0.45, "metal": 0.6, "tex": "corrugated", "tile": Vector2(0.304, 1.0)},
	"enamel_green": {"col": "#2f5d50", "rough": 0.3, "metal": 0.2, "tex": "mottle", "tile": Vector2(1.5, 1.5)},
	"woodblock": {"col": "#a9763f", "rough": 0.6, "tex": "woodblock", "tile": Vector2(0.9, 0.9)},
	"wired_glass": {"col": "#bfd8d2", "rough": 0.1, "alpha": 0.28},
	"timber_dark": {"col": "#4a2f1e", "rough": 0.55, "tex": "planks", "tile": Vector2(0.56, 0.56)},
	"brass": {"col": "#b8893b", "rough": 0.3, "metal": 0.65},
	"velvet_burgundy": {"col": "#5e1424", "rough": 0.95},
	"oak": {"col": "#a77c4b", "rough": 0.55, "tex": "planks", "tile": Vector2(0.56, 0.56)},
	"green_leather": {"col": "#2e4a37", "rough": 0.5},
	"newsprint": {"col": "#e0d3b0", "rough": 0.95, "tex": "mottle", "tile": Vector2(0.5, 0.5)},
	"red_velvet": {"col": "#8a1d24", "rough": 0.95},
	"plywood": {"col": "#d2ac76", "rough": 0.7, "tex": "planks", "tile": Vector2(1.12, 1.12)},
	"mirror": {"col": "#8a99a3", "rough": 0.08, "metal": 0.3},
	"lino": {"col": "#e8e0cc", "rough": 0.45, "tex": "checker", "tile": Vector2(0.9, 0.9)},
	"leather_tan": {"col": "#a8743e", "rough": 0.5},
	"slate": {"col": "#3b4348", "rough": 0.6, "tex": "mottle", "tile": Vector2(0.6, 0.6)},
	"tar": {"col": "#26272a", "rough": 0.95, "tex": "mottle", "tile": Vector2(1.5, 1.5)},
	"galvanised": {"col": "#aeb4b8", "rough": 0.35, "metal": 0.6, "tex": "mottle", "tile": Vector2(1, 1)},
	"cream": {"col": "#f2e6d0", "rough": 0.9},
	"plaster": {"col": "#e6dcc4", "rough": 0.95, "tex": "mottle", "tile": Vector2(0.8, 0.8)},
	"ink": {"col": "#1c1b1a", "rough": 0.7},
	"red": {"col": "#d8322a", "rough": 0.5},
	"steel": {"col": "#8d949a", "rough": 0.4, "metal": 0.6, "tex": "mottle", "tile": Vector2(1, 1)},
	"steel_dark": {"col": "#3d4348", "rough": 0.45, "metal": 0.6},
	"rubber": {"col": "#161616", "rough": 0.9},
	"chalk": {"col": "#26302c", "rough": 0.95},
	"asphalt": {"col": "#18191b", "rough": 0.8, "tex": "mottle", "tile": Vector2(3, 3)},
	"sky": {"col": "#0b1020", "rough": 1.0, "emit": 0.0},
	"window_lit": {"col": "#ffd9a0", "rough": 1.0, "emit": 1.6},
	"neon_red": {"col": "#ff3a2e", "rough": 0.3, "emit": 4.0},
	"neon_cyan": {"col": "#4ff0ff", "rough": 0.3, "emit": 3.0},
	"tube_green": {"col": "#3fe08a", "rough": 0.2, "emit": 2.2, "alpha": 0.7},
	"tube_off": {"col": "#8aa7a0", "rough": 0.1, "alpha": 0.35},
	"glass": {"col": "#cfeaf0", "rough": 0.02, "alpha": 0.18},
	"paper": {"col": "#efe7d2", "rough": 0.95},
	"cardboard": {"col": "#b08a5a", "rough": 0.9},
	"van_paint": {"col": "#d8322a", "rough": 0.3, "metal": 0.3},
	"bunting": {"col": "#d8322a", "rough": 0.9},
}

static var _cache: Dictionary = {}
static var _tex_cache: Dictionary = {}


static func get_mat(name: String) -> StandardMaterial3D:
	if _cache.has(name):
		return _cache[name]
	var d: Dictionary = DEFS.get(name, {"col": "#ff00ff", "rough": 1.0})
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.resource_name = name
	m.albedo_color = Color(String(d["col"]))
	m.roughness = float(d.get("rough", 0.8))
	m.metallic = float(d.get("metal", 0.0))
	if d.has("alpha"):
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color.a = float(d["alpha"])
	if d.has("emit"):
		m.emission_enabled = true
		m.emission = Color(String(d["col"]))
		m.emission_energy_multiplier = float(d["emit"])
	if d.has("tex"):
		m.albedo_texture = _tex(String(d["tex"]))
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		var t: Vector2 = d["tile"]
		m.uv1_scale = Vector3(1.0 / t.x, 1.0 / t.y, 1.0 / t.x)
	_cache[name] = m
	return m


static func _tex(kind: String) -> ImageTexture:
	if _tex_cache.has(kind):
		return _tex_cache[kind]
	var n: int = 96
	var img: Image = Image.create(n, n, false, Image.FORMAT_RGB8)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash(kind)
	for y: int in n:
		for x: int in n:
			var v: float = 1.0
			match kind:
				"brick": # 4 bricks across, 8 courses: 21.5 x 6.5 cm bricks plus 1 cm mortar
					var course: int = y * 8 / n
					var fx: float = float(x) / n * 4.0 + (0.5 if course % 2 == 1 else 0.0)
					var in_x: float = fposmod(fx, 1.0)
					var in_y: float = fposmod(float(y) / n * 8.0, 1.0)
					v = 0.55 if (in_x < 0.045 or in_y < 0.13) else 0.85 + 0.15 * sin(floorf(fx) * 12.9898 + course * 78.233)
				"woodblock": # 3 x 9 block basket weave
					var bx: int = x * 6 / n
					var by: int = y * 6 / n
					var horiz: bool = (bx + by) % 2 == 0
					var u: float = fposmod(float(x) / n * 6.0, 1.0)
					var w: float = fposmod(float(y) / n * 6.0, 1.0)
					var strip: float = (w if horiz else u) * 3.0
					v = 0.5 if (u < 0.04 or w < 0.04 or fposmod(strip, 1.0) < 0.06) else 0.8 + 0.2 * sin((bx * 7 + by * 13) * 1.7)
				"planks":
					var p: int = x * 4 / n
					var edge: float = fposmod(float(x) / n * 4.0, 1.0)
					v = 0.55 if edge < 0.05 else 0.88 + 0.07 * sin(float(y) * 0.06 + p * 5.0) + 0.05 * rng.randf()
				"checker":
					v = 1.0 if ((x * 2 / n) + (y * 2 / n)) % 2 == 0 else 0.25
				"corrugated":
					v = 0.7 + 0.3 * sin(float(x) / n * TAU)
				_:
					v = 0.9 + rng.randf() * 0.1
			var g: float = clampf(v, 0.0, 1.0)
			img.set_pixel(x, y, Color(g, g, g))
	img.generate_mipmaps()
	var tex: ImageTexture = ImageTexture.create_from_image(img)
	_tex_cache[kind] = tex
	return tex
