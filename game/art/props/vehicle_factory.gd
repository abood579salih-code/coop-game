class_name VehicleFactory
extends RefCounted
## Procedural interim vehicles for the Level 1 street (a delivered GPT .glb still wins: PropFactory asks EnvAssets first).
## Bodies are lofted from cross-sections (rounded rectangles that taper to the roof) so panels are bevelled and curved instead
## of boxes; cabins have tinted transparent glass over a dark interior, pillars, mirrors, door seams and handles, wheel arches
## with a flare lip, tyres with sidewall bulge, dished rims, spokes and hub caps, grille, bumpers, emissive head and tail
## lights and licence plates. Paint is metallic + clearcoat StandardMaterial3D shared per colour; meshes are cached by
## PropFactory and baked into chunk batches by PropBatcher, so a street of cars is a handful of draw calls.
## True scale, origin at the feet, forward +X, width along Z. Kinds: "car" (0..5 sedan, 10..15 van, 20..25 delivery van),
## "laundry_van" (0 laundry van, 1 the crew's navy + gold getaway van used by the cinematics, 2 the ice-cream truck).

const PAINT: int = 0
const GLASS: int = 1
const RUBBER: int = 2
const CHROME: int = 3
const HEAD: int = 4
const TAIL: int = 5
const TRIM: int = 6 ## dark plastic: bumpers, seams, grille, wheel arches, underbody
const ACCENT: int = 7 ## second paint: stripes, awning, decals
const INTERIOR: int = 8
const PLATE: int = 9
const RIM: int = 10
const SLOTS: int = 11

const COLORS: Array[Color] = [Color("b8283a"), Color("2d5fa8"), Color("d9d5c8"), Color("2c3e38"), Color("e0a21c"), Color("5a5f70")]

static var _mats: Dictionary = {}


## Footprint of a vehicle in its local XZ plane: Vector2(length along X, width along Z), centred on the origin.
static func footprint(kind: String, variant: int) -> Vector2:
	if kind == "laundry_van":
		return Vector2(4.5, 2.2) if variant == 2 else Vector2(5.0, 2.4)
	if variant >= 20:
		return Vector2(5.4, 2.0)
	if variant >= 10:
		return Vector2(4.9, 1.95)
	return Vector2(4.5, 1.8)


static func build(kind: String, variant: int) -> ArrayMesh:
	if kind == "laundry_van":
		return _ice_cream_truck() if variant == 2 else _box_van(_LAUNDRY, variant)
	if variant >= 20:
		return _box_van(_DELIVERY, variant)
	if variant >= 10:
		return _minivan(variant)
	return _sedan(variant)


# --- materials ----------------------------------------------------------------

static func _paint(color: Color) -> StandardMaterial3D:
	var key: String = "vpaint_" + color.to_html(false)
	if _mats.has(key):
		return _mats[key]
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = 0.55
	m.roughness = 0.34
	m.clearcoat_enabled = true
	m.clearcoat = 0.85
	m.clearcoat_roughness = 0.08
	m.resource_name = key
	_mats[key] = m
	return m


static func _plain(key: String, color: Color, metallic: float, rough: float) -> StandardMaterial3D:
	if _mats.has(key):
		return _mats[key]
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metallic
	m.roughness = rough
	m.resource_name = key
	_mats[key] = m
	return m


static func _glass() -> StandardMaterial3D:
	if _mats.has("vglass"):
		return _mats["vglass"]
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = Color(0.05, 0.09, 0.12, 0.68)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.metallic = 0.2
	m.roughness = 0.05
	m.cull_mode = BaseMaterial3D.CULL_BACK
	m.resource_name = "vglass"
	_mats["vglass"] = m
	return m


static func _materials(paint: Color, accent: Color) -> Array:
	return [_paint(paint), _glass(), ArtMats.get_mat("rubber"), ArtMats.get_mat("chrome"), ArtMats.get_mat("headlight"),
		ArtMats.get_mat("taillight"), _plain("vtrim", Color(0.05, 0.055, 0.065), 0.1, 0.7), _paint(accent),
		_plain("vinterior", Color(0.07, 0.07, 0.085), 0.0, 0.9), _plain("vplate", Color(0.86, 0.85, 0.78), 0.0, 0.5),
		_plain("vrim", Color(0.72, 0.75, 0.79), 0.9, 0.28)]


# --- loft ---------------------------------------------------------------------

## One cross-section: a rounded rectangle in the YZ plane at station x. Keys x, yb, yt, wb (half width at the bottom), wt (half
## width at the top), r (corner radius). Points run round the section starting at the bottom, right side (+z) first.
static func _ring(s: Dictionary, arc: int) -> Array[Vector3]:
	var x: float = s["x"]
	var yb: float = s["yb"]
	var yt: float = s["yt"]
	var wb: float = s["wb"]
	var wt: float = s["wt"]
	var r: float = minf(float(s.get("r", 0.15)), minf(minf(wb, wt) * 0.95, (yt - yb) * 0.48))
	var corners: Array = [
		[wb - r, yb + r, -90.0], [wt - r, yt - r, 0.0], [-(wt - r), yt - r, 90.0], [-(wb - r), yb + r, 180.0]]
	var pts: Array[Vector3] = []
	for c: Array in corners:
		for i: int in arc + 1:
			var a: float = deg_to_rad(float(c[2]) + 90.0 * float(i) / float(arc))
			pts.append(Vector3(x, float(c[1]) + r * sin(a), float(c[0]) + r * cos(a)))
	return pts


static func _loft(k: MeshKit, slot: int, st: Array, arc: int = 3) -> void:
	var rings: Array = []
	var cens: Array[Vector3] = []
	for s: Dictionary in st:
		rings.append(_ring(s, arc))
		cens.append(Vector3(float(s["x"]), (float(s["yb"]) + float(s["yt"])) * 0.5, 0.0))
	var m: int = (rings[0] as Array).size()
	var nrm: Array = []
	for i: int in rings.size():
		var a: int = maxi(i - 1, 0)
		var b: int = mini(i + 1, rings.size() - 1)
		var rn: Array[Vector3] = []
		for j: int in m:
			var tl: Vector3 = (rings[b][j] as Vector3) - (rings[a][j] as Vector3)
			var tr: Vector3 = (rings[i][(j + 1) % m] as Vector3) - (rings[i][(j + m - 1) % m] as Vector3)
			var n: Vector3 = tl.cross(tr).normalized()
			if n.dot((rings[i][j] as Vector3) - cens[i]) < 0.0:
				n = -n
			rn.append(n)
		nrm.append(rn)
	for i: int in rings.size() - 1:
		for j: int in m:
			var j1: int = (j + 1) % m
			var p00: Vector3 = rings[i][j]
			var p01: Vector3 = rings[i][j1]
			var p10: Vector3 = rings[i + 1][j]
			var p11: Vector3 = rings[i + 1][j1]
			var n00: Vector3 = nrm[i][j]
			var n01: Vector3 = nrm[i][j1]
			var n10: Vector3 = nrm[i + 1][j]
			var n11: Vector3 = nrm[i + 1][j1]
			k.tri_n(slot, p00, p10, p11, n00, n10, n11, Color.WHITE, Color.WHITE, Color.WHITE)
			k.tri_n(slot, p00, p11, p01, n00, n11, n01, Color.WHITE, Color.WHITE, Color.WHITE)
	for end: int in [0, rings.size() - 1]:
		var ring: Array = rings[end]
		var sgn: float = -1.0 if end == 0 else 1.0
		for j: int in m:
			k.tri(slot, cens[end], ring[j], ring[(j + 1) % m], Color.WHITE, Vector3(sgn, 0, 0))


## Roof skin over the flat-topped middle stations i0..i1 of a cabin loft (a 7 cm slab, a hair wider than the glass).
static func _roof(k: MeshKit, cabin: Array, i0: int, i1: int) -> void:
	var st: Array = []
	for i: int in range(i0, i1 + 1):
		var c: Dictionary = cabin[i]
		st.append(_st(float(c["x"]), float(c["yt"]) - 0.06, float(c["yt"]) + 0.015, float(c["wt"]) + 0.03, float(c["wt"]) + 0.01, 0.04))
	_loft(k, PAINT, st, 2)


static func _st(x: float, yb: float, yt: float, wb: float, wt: float, r: float = 0.15) -> Dictionary:
	return {"x": x, "yb": yb, "yt": yt, "wb": wb, "wt": wt, "r": r}


# --- shared details -----------------------------------------------------------

## Tyre + dished rim + spokes + hub, centred at c, axis along Z, outward side = +1 (+z) or -1 (-z).
static func _wheel(k: MeshKit, c: Vector3, r: float, w: float, side: float) -> void:
	var b: Basis = Basis(Vector3.RIGHT, PI * 0.5 * side)
	var xf: Transform3D = Transform3D(b, c)
	var h: float = w * 0.5
	k.lathe(RUBBER, [Vector2(r * 0.6, -h), Vector2(r * 0.86, -h), Vector2(r * 0.97, -h * 0.8), Vector2(r, -h * 0.35), Vector2(r, h * 0.35),
		Vector2(r * 0.97, h * 0.8), Vector2(r * 0.86, h), Vector2(r * 0.6, h)], 20, Color.WHITE, xf, true)
	k.lathe(RIM, [Vector2(r * 0.66, h - 0.005), Vector2(r * 0.62, h - 0.02), Vector2(r * 0.58, h - 0.035)], 20, Color.WHITE, xf, true)
	k.lathe(TRIM, [Vector2(r * 0.58, h - 0.035), Vector2(r * 0.22, h - 0.05), Vector2(0.0, h - 0.05)], 20, Color.WHITE, xf, false)
	for i: int in 5:
		var sx: Transform3D = Transform3D(b * Basis(Vector3.UP, TAU * float(i) / 5.0), c + b * Vector3(0, h - 0.04, 0))
		k.box(RIM, Vector3(r * 0.36, 0, 0), Vector3(r * 0.5, 0.025, r * 0.1), 0.004, Color.WHITE, sx)
	k.lathe(RIM, [Vector2(r * 0.17, h - 0.045), Vector2(r * 0.15, h - 0.015), Vector2(r * 0.09, h - 0.005), Vector2(0.0, h - 0.005)], 12, Color.WHITE, xf, true)


## Dark wheel well disc on the body side plus a flared lip over the top half of the tyre.
static func _arch(k: MeshKit, x: float, wy: float, r: float, zs: float, lip: float = 0.03) -> void:
	var xf: Transform3D = Transform3D(Basis(Vector3.RIGHT, PI * 0.5 * signf(zs)), Vector3(x, wy, zs))
	k.cyl(TRIM, r * 1.18, 0.012, 18, Color.WHITE, xf)
	var pts: Array = []
	for i: int in 11:
		var a: float = deg_to_rad(8.0 + 164.0 * float(i) / 10.0)
		pts.append(Vector3(x + cos(a) * r * 1.2, wy + sin(a) * r * 1.2, zs + 0.01 * signf(zs)))
	k.tube(PAINT, pts, lip, 5)


static func _plate(k: MeshKit, x: float, y: float, face: float) -> void:
	var sx: float = 0.025
	k.box(TRIM, Vector3(x, y, 0), Vector3(sx, 0.17, 0.5), 0.004)
	k.box(PLATE, Vector3(x + face * 0.004, y, 0), Vector3(sx, 0.14, 0.46), 0.003)
	for i: int in 5:
		k.box(TRIM, Vector3(x + face * 0.012, y, -0.16 + 0.08 * float(i)), Vector3(0.012, 0.07, 0.035))


static func _mirror(k: MeshKit, x: float, y: float, z: float, sgn: float) -> void:
	k.limb(TRIM, Vector3(x - 0.05, y - 0.06, z - sgn * 0.12), Vector3(x, y, z + sgn * 0.02), 0.014, 0.012, 5)
	k.box(PAINT, Vector3(x, y, z + sgn * 0.06), Vector3(0.1, 0.1, 0.16), 0.035)
	k.box(CHROME, Vector3(x + 0.052, y, z + sgn * 0.06), Vector3(0.006, 0.08, 0.13), 0.0)


static func _handle(k: MeshKit, x: float, y: float, z: float, sgn: float) -> void:
	k.box(CHROME, Vector3(x, y, z + sgn * 0.012), Vector3(0.18, 0.028, 0.03), 0.008)


static func _seam(k: MeshKit, x: float, y0: float, y1: float, z: float, sgn: float) -> void:
	k.box(TRIM, Vector3(x, (y0 + y1) * 0.5, z + sgn * 0.002), Vector3(0.014, y1 - y0, 0.012))


## Interior dark masses seen through the glass: seats and a dash.
static func _interior(k: MeshKit, xs: Array, y: float, hw: float, dash_x: float) -> void:
	k.box(INTERIOR, Vector3(dash_x, y + 0.05, 0), Vector3(0.45, 0.22, hw * 1.7), 0.05)
	for x: float in xs:
		for z: float in [-hw * 0.45, hw * 0.45]:
			k.box(INTERIOR, Vector3(x, y + 0.05, z), Vector3(0.5, 0.38, 0.42), 0.07)
			k.box(INTERIOR, Vector3(x - 0.2, y + 0.2, z), Vector3(0.1, 0.36, 0.42), 0.04)


# --- sedan --------------------------------------------------------------------

static func _sedan(v: int) -> ArrayMesh:
	var k: MeshKit = MeshKit.new(SLOTS)
	var L: float = 4.5
	var hw: float = 0.9
	var body: Array = [
		_st(-2.25, 0.34, 0.8, 0.74, 0.68, 0.14), _st(-2.12, 0.28, 0.96, 0.85, 0.8, 0.17), _st(-1.6, 0.26, 1.0, 0.9, 0.84, 0.18),
		_st(-0.2, 0.26, 1.0, 0.9, 0.85, 0.18), _st(1.2, 0.26, 0.99, 0.9, 0.83, 0.18), _st(1.85, 0.27, 0.9, 0.87, 0.78, 0.17),
		_st(2.15, 0.3, 0.76, 0.8, 0.7, 0.15), _st(2.25, 0.36, 0.66, 0.72, 0.64, 0.12)]
	_loft(k, PAINT, body)
	var cabin: Array = [
		_st(-1.3, 0.96, 1.1, 0.78, 0.62, 0.1), _st(-1.12, 0.96, 1.36, 0.8, 0.62, 0.12), _st(-0.6, 0.96, 1.44, 0.8, 0.62, 0.14),
		_st(0.35, 0.96, 1.44, 0.8, 0.62, 0.14), _st(0.78, 0.96, 1.33, 0.8, 0.64, 0.12), _st(1.12, 0.96, 1.06, 0.8, 0.74, 0.08)]
	_loft(k, GLASS, cabin)
	_roof(k, cabin, 1, 4)
	_interior(k, [0.0, -0.8], 0.98, 0.8, 0.8)
	for sz: float in [-1.0, 1.0]:
		# pillars: A (raked), B, C
		k.limb(PAINT, Vector3(1.1, 1.0, sz * 0.74), Vector3(0.62, 1.43, sz * 0.58), 0.032, 0.026, 6)
		k.box(PAINT, Vector3(-0.35, 1.2, sz * 0.7), Vector3(0.1, 0.5, 0.05), 0.012)
		k.limb(PAINT, Vector3(-1.3, 1.0, sz * 0.74), Vector3(-1.0, 1.4, sz * 0.58), 0.05, 0.035, 6)
		_mirror(k, 0.92, 1.02, sz * 0.88, sz)
		for dx: float in [-1.0, -0.05, 0.95]:
			_seam(k, dx, 0.42, 0.86, sz * (hw + 0.002), sz)
		_handle(k, -0.35, 0.82, sz * (hw - 0.002), sz)
		_handle(k, 0.62, 0.82, sz * (hw - 0.002), sz)
		k.box(TRIM, Vector3(-0.2, 0.34, sz * (hw - 0.002)), Vector3(3.3, 0.07, 0.03), 0.012)
		# lights
		k.box(CHROME, Vector3(2.1, 0.74, sz * 0.6), Vector3(0.1, 0.16, 0.38), 0.035)
		k.box(HEAD, Vector3(2.115, 0.74, sz * 0.6), Vector3(0.09, 0.12, 0.32), 0.03)
		k.box(TAIL, Vector3(-2.2, 0.82, sz * 0.66), Vector3(0.09, 0.13, 0.42), 0.03)
		for sx: float in [1.38, -1.38]:
			_wheel(k, Vector3(sx, 0.33, sz * 0.82), 0.33, 0.24, sz)
			_arch(k, sx, 0.33, 0.33, sz * (hw + 0.004))
	# grille, bumpers, plates, underbody
	k.box(TRIM, Vector3(2.215, 0.54, 0), Vector3(0.06, 0.17, 0.9), 0.02)
	for i: int in 3:
		k.box(CHROME, Vector3(2.25, 0.49 + 0.055 * float(i), 0), Vector3(0.03, 0.014, 0.84), 0.004)
	k.box(TRIM, Vector3(2.2, 0.36, 0), Vector3(0.14, 0.17, 1.62), 0.06)
	k.box(TRIM, Vector3(-2.2, 0.36, 0), Vector3(0.14, 0.17, 1.62), 0.06)
	k.box(CHROME, Vector3(2.27, 0.44, 0), Vector3(0.02, 0.025, 1.4), 0.008)
	_plate(k, 2.27, 0.33, 1.0)
	_plate(k, -2.28, 0.58, -1.0)
	k.box(TRIM, Vector3(0, 0.17, 0), Vector3(3.9, 0.2, 1.5), 0.04)
	k.box(CHROME, Vector3(-2.3, 0.28, 0.55), Vector3(0.04, 0.04, 0.18), 0.01) # exhaust
	return k.build(_materials(COLORS[v % COLORS.size()], Color("1a1d26")))


# --- minivan ------------------------------------------------------------------

static func _minivan(v: int) -> ArrayMesh:
	var k: MeshKit = MeshKit.new(SLOTS)
	var hw: float = 0.975
	var body: Array = [
		_st(-2.45, 0.38, 1.1, 0.8, 0.74, 0.15), _st(-2.33, 0.3, 1.3, 0.93, 0.88, 0.18), _st(-1.2, 0.28, 1.04, 0.97, 0.91, 0.18),
		_st(0.6, 0.28, 1.04, 0.97, 0.9, 0.18), _st(1.7, 0.28, 0.96, 0.95, 0.86, 0.17), _st(2.2, 0.3, 0.84, 0.9, 0.8, 0.16),
		_st(2.45, 0.38, 0.7, 0.8, 0.72, 0.13)]
	_loft(k, PAINT, body)
	var cabin: Array = [
		_st(-2.36, 1.0, 1.72, 0.84, 0.76, 0.12), _st(-2.2, 1.0, 1.84, 0.88, 0.76, 0.14), _st(-0.8, 1.0, 1.86, 0.88, 0.76, 0.16),
		_st(0.5, 1.0, 1.86, 0.88, 0.76, 0.16), _st(1.1, 1.0, 1.66, 0.88, 0.78, 0.14), _st(1.5, 1.0, 1.1, 0.86, 0.82, 0.1)]
	_loft(k, GLASS, cabin)
	_roof(k, cabin, 1, 4)
	_interior(k, [0.35, -0.6, -1.4], 1.02, 0.86, 1.1)
	for sz: float in [-1.0, 1.0]:
		k.limb(PAINT, Vector3(1.5, 1.02, sz * 0.84), Vector3(0.95, 1.8, sz * 0.7), 0.04, 0.03, 6)
		for px: float in [-0.4, -1.4]:
			k.box(PAINT, Vector3(px, 1.42, sz * 0.86), Vector3(0.1, 0.8, 0.05), 0.012)
		k.limb(PAINT, Vector3(-2.36, 1.02, sz * 0.82), Vector3(-2.18, 1.82, sz * 0.72), 0.05, 0.035, 6)
		_mirror(k, 1.35, 1.25, sz * 1.05, sz)
		_seam(k, 0.15, 0.4, 1.0, sz * (hw + 0.002), sz)
		_seam(k, -1.6, 0.4, 1.0, sz * (hw + 0.002), sz)
		_handle(k, 0.5, 0.86, sz * (hw - 0.002), sz)
		_handle(k, -1.2, 0.86, sz * (hw - 0.002), sz)
		k.box(TRIM, Vector3(0, 0.36, sz * (hw - 0.002)), Vector3(3.6, 0.07, 0.03), 0.012)
		k.box(CHROME, Vector3(2.36, 0.8, sz * 0.66), Vector3(0.1, 0.17, 0.4), 0.035)
		k.box(HEAD, Vector3(2.375, 0.8, sz * 0.66), Vector3(0.09, 0.13, 0.34), 0.03)
		k.box(TAIL, Vector3(-2.44, 0.98, sz * 0.74), Vector3(0.07, 0.44, 0.1), 0.03)
		for sx: float in [1.5, -1.55]:
			_wheel(k, Vector3(sx, 0.36, sz * 0.9), 0.36, 0.26, sz)
			_arch(k, sx, 0.36, 0.36, sz * (hw + 0.004))
	k.box(TRIM, Vector3(2.38, 0.56, 0), Vector3(0.06, 0.2, 1.0), 0.02)
	for i: int in 3:
		k.box(CHROME, Vector3(2.415, 0.5 + 0.06 * float(i), 0), Vector3(0.03, 0.015, 0.94), 0.004)
	k.box(TRIM, Vector3(2.38, 0.38, 0), Vector3(0.14, 0.18, 1.76), 0.06)
	k.box(TRIM, Vector3(-2.4, 0.38, 0), Vector3(0.14, 0.18, 1.76), 0.06)
	_plate(k, 2.43, 0.36, 1.0)
	_plate(k, -2.5, 0.62, -1.0)
	k.box(TRIM, Vector3(0, 0.18, 0), Vector3(4.3, 0.22, 1.6), 0.04)
	return k.build(_materials(COLORS[(v - 10) % COLORS.size()], Color("1a1d26")))


# --- box vans (delivery, laundry) ---------------------------------------------

## Spec for _box_van: L total length, W width, cargo/cab split, heights.
const _DELIVERY: Dictionary = {"L": 5.4, "W": 2.0, "cargo_top": 2.45, "cab_top": 1.8, "wheel": 0.38, "wx": [1.75, -1.7], "paint": Color("e6e8ec"),
	"accent": Color("2a62c8"), "laundry": false}
const _LAUNDRY: Dictionary = {"L": 5.0, "W": 2.4, "cargo_top": 2.6, "cab_top": 1.9, "wheel": 0.42, "wx": [1.5, -1.55], "paint": Color("d8dde6"),
	"accent": Color("2a62c8"), "laundry": true}


## Cab towards +X, cargo box behind it. Used for the delivery van (variants 20..25) and the laundry van.
static func _box_van(sp: Dictionary, v: int) -> ArrayMesh:
	var k: MeshKit = MeshKit.new(SLOTS)
	var L: float = sp["L"]
	var hw: float = float(sp["W"]) * 0.5
	var ct: float = sp["cargo_top"]
	var cab: float = sp["cab_top"]
	var cw: float = hw - 0.07
	var x0: float = -L * 0.5
	var xc: float = L * 0.5 - 1.55 ## cab starts here
	var xf: float = L * 0.5
	# chassis and cargo box
	k.box(TRIM, Vector3(0, 0.4, 0), Vector3(L - 0.15, 0.26, hw * 1.7), 0.05)
	_loft(k, PAINT, [_st(x0, 0.5, ct - 0.08, hw - 0.1, hw - 0.14, 0.1), _st(x0 + 0.1, 0.46, ct, hw, hw - 0.05, 0.12),
		_st(xc - 0.1, 0.46, ct, hw, hw - 0.05, 0.12), _st(xc, 0.5, ct - 0.1, hw - 0.08, hw - 0.12, 0.1)])
	# cab: lower body + glass greenhouse with a raked windscreen
	_loft(k, PAINT, [_st(xc - 0.05, 0.42, 1.05, cw, cw - 0.04, 0.14), _st(xc + 0.6, 0.4, 1.05, cw + 0.02, cw - 0.02, 0.15),
		_st(xf - 0.55, 0.4, 0.98, cw, cw - 0.05, 0.15), _st(xf - 0.12, 0.42, 0.86, cw - 0.06, cw - 0.12, 0.13), _st(xf, 0.5, 0.72, cw - 0.16, cw - 0.2, 0.1)])
	var cabin: Array = [_st(xc + 0.02, 1.02, cab - 0.05, cw - 0.02, cw - 0.12, 0.1), _st(xc + 0.3, 1.02, cab, cw - 0.02, cw - 0.12, 0.12),
		_st(xf - 0.85, 1.02, cab, cw - 0.02, cw - 0.12, 0.12), _st(xf - 0.4, 1.02, cab - 0.3, cw - 0.02, cw - 0.16, 0.1), _st(xf - 0.2, 1.0, 1.05, cw - 0.04, cw - 0.12, 0.06)]
	_loft(k, GLASS, cabin)
	_roof(k, cabin, 1, 2)
	_interior(k, [xc + 0.55], 1.04, cw - 0.05, xf - 0.5)
	_van_details(k, sp, xc, xf, x0, hw, cw, ct)
	if bool(sp["laundry"]):
		_laundry_decals(k, x0, xc, hw, ct, v == 0)
	else:
		# delivery van: lower accent stripe along the box, logo plate, roof vent
		for sz: float in [-1.0, 1.0]:
			k.box(ACCENT, Vector3((x0 + xc) * 0.5, 0.95, sz * (hw + 0.002)), Vector3(xc - x0 - 0.3, 0.14, 0.012), 0.004)
			k.box(ACCENT, Vector3((x0 + xc) * 0.5 + 0.3, 1.65, sz * (hw + 0.002)), Vector3(1.4, 0.55, 0.012), 0.01)
		k.box(PAINT, Vector3(x0 + 1.2, ct + 0.07, 0), Vector3(0.6, 0.12, 0.6), 0.04)
	var body: Color = sp["paint"]
	var accent: Color = sp["accent"]
	if v == 1 and bool(sp["laundry"]): # the crew's van: navy with gold stripes, the cinematic's sliding door sits on the flank
		body = Color("2a3f86")
		accent = Color("f5b800")
	if v > 20 and not bool(sp["laundry"]):
		body = COLORS[v % COLORS.size()].lerp(Color.WHITE, 0.8)
	return k.build(_materials(body, accent))


static func _van_details(k: MeshKit, sp: Dictionary, xc: float, xf: float, x0: float, hw: float, cw: float, ct: float) -> void:
	var wr: float = sp["wheel"]
	var wx: Array = sp["wx"]
	for sz: float in [-1.0, 1.0]:
		var wz: float = sz * (hw - 0.02)
		for x: float in wx:
			_wheel(k, Vector3(x, wr, sz * (hw - 0.0)), wr, 0.28, sz)
			_arch(k, x, wr, wr, sz * (hw + 0.004 if x < xc else cw + 0.004), 0.035)
		_mirror(k, xf - 0.85, 1.35, sz * (cw + 0.12), sz)
		k.limb(TRIM, Vector3(xf - 0.85, 1.28, sz * (cw + 0.02)), Vector3(xf - 0.92, 1.38, sz * (cw + 0.16)), 0.012, 0.012, 5)
		_handle(k, xc + 0.45, 0.9, sz * (cw - 0.002), sz)
		_seam(k, xc + 0.05, 0.45, 1.0, sz * (cw + 0.002), sz)
		_seam(k, xf - 0.75, 0.45, 1.0, sz * (cw + 0.002), sz)
		# cargo box: panel seams (rear doors split + a couple of body ribs) and a rear light cluster
		_seam(k, x0 + 0.9, 0.55, ct - 0.2, sz * (hw + 0.002), sz)
		_seam(k, (x0 + xc) * 0.5 + 0.2, 0.55, ct - 0.2, sz * (hw + 0.002), sz)
		k.box(TAIL, Vector3(x0 - 0.002, 0.95, sz * (hw - 0.22)), Vector3(0.06, 0.42, 0.14), 0.03)
		k.box(TRIM, Vector3(x0 + 0.5, 0.52, sz * (hw + 0.002)), Vector3(1.0, 0.18, 0.02), 0.01) # mud flap area
		k.box(CHROME, Vector3(xf - 0.03, 0.78, sz * (cw - 0.3)), Vector3(0.1, 0.18, 0.4), 0.035)
		k.box(HEAD, Vector3(xf - 0.015, 0.78, sz * (cw - 0.3)), Vector3(0.09, 0.14, 0.34), 0.03)
	# rear doors: vertical split + hinge lines + handle, plate
	k.box(TRIM, Vector3(x0 - 0.002, ct * 0.5 + 0.1, 0), Vector3(0.012, ct - 0.8, 0.014))
	k.box(CHROME, Vector3(x0 - 0.012, 1.3, 0.1), Vector3(0.03, 0.2, 0.03), 0.01)
	k.box(CHROME, Vector3(x0 - 0.012, 1.3, -0.1), Vector3(0.03, 0.2, 0.03), 0.01)
	_plate(k, x0 - 0.02, 0.72, -1.0)
	k.box(TRIM, Vector3(x0 - 0.04, 0.58, 0), Vector3(0.14, 0.18, hw * 1.9), 0.06)
	# front: grille, bumper, plate
	k.box(TRIM, Vector3(xf - 0.002, 0.58, 0), Vector3(0.06, 0.22, 0.9), 0.02)
	for i: int in 3:
		k.box(CHROME, Vector3(xf + 0.03, 0.52 + 0.06 * float(i), 0), Vector3(0.03, 0.016, 0.84), 0.004)
	k.box(TRIM, Vector3(xf - 0.02, 0.36, 0), Vector3(0.14, 0.2, cw * 2.0 - 0.02), 0.06)
	_plate(k, xf + 0.01, 0.35, 1.0)
	# front steps and a roof-edge rain gutter
	for sz: float in [-1.0, 1.0]:
		k.box(TRIM, Vector3(xc + 0.05, 0.3, sz * (cw + 0.03)), Vector3(0.6, 0.05, 0.14), 0.02)


static func _laundry_decals(k: MeshKit, x0: float, xc: float, hw: float, ct: float, porthole: bool) -> void:
	var mid: float = (x0 + xc) * 0.5
	for sz: float in [-1.0, 1.0]:
		# blue band + thin top stripe along the box, porthole "washing machine" window on each flank
		k.box(ACCENT, Vector3(mid, 1.15, sz * (hw + 0.002)), Vector3(xc - x0 - 0.35, 0.34, 0.012), 0.004)
		k.box(ACCENT, Vector3(mid, ct - 0.4, sz * (hw + 0.002)), Vector3(xc - x0 - 0.35, 0.08, 0.012), 0.004)
		if not porthole:
			continue
		var xf: Transform3D = Transform3D(Basis(Vector3.RIGHT, PI * 0.5 * sz), Vector3(mid + 0.1, 1.7, sz * (hw + 0.004)))
		k.cyl(CHROME, 0.42, 0.012, 20, Color.WHITE, xf)
		k.cyl(GLASS, 0.34, 0.02, 20, Color.WHITE, Transform3D(xf.basis, xf.origin + Vector3(0, 0, sz * 0.002)))
		k.cyl(ACCENT, 0.2, 0.024, 16, Color.WHITE, Transform3D(xf.basis, xf.origin + Vector3(0, 0, sz * 0.004)))
	k.box(PAINT, Vector3(x0 + 1.0, ct + 0.06, 0), Vector3(0.7, 0.12, 0.7), 0.04)


# --- ice-cream truck ----------------------------------------------------------

static func _ice_cream_truck() -> ArrayMesh:
	var k: MeshKit = MeshKit.new(SLOTS)
	var L: float = 4.5
	var hw: float = 1.1
	var ct: float = 2.4
	var x0: float = -L * 0.5
	var xc: float = L * 0.5 - 1.4
	var xf: float = L * 0.5
	var cw: float = hw - 0.08
	var wr: float = 0.4
	# navy box with rounded top corners, cream cab
	k.box(TRIM, Vector3(0, 0.42, 0), Vector3(L - 0.2, 0.26, hw * 1.7), 0.05)
	_loft(k, PAINT, [_st(x0, 0.52, ct - 0.1, hw - 0.1, hw - 0.2, 0.14), _st(x0 + 0.1, 0.46, ct, hw, hw - 0.08, 0.2),
		_st(xc - 0.1, 0.46, ct, hw, hw - 0.08, 0.2), _st(xc, 0.5, ct - 0.1, hw - 0.08, hw - 0.18, 0.12)])
	_loft(k, PLATE, [_st(xc - 0.05, 0.42, 1.08, cw, cw - 0.04, 0.14), _st(xc + 0.5, 0.4, 1.08, cw + 0.02, cw - 0.02, 0.15),
		_st(xf - 0.5, 0.4, 1.0, cw, cw - 0.05, 0.15), _st(xf - 0.12, 0.42, 0.88, cw - 0.06, cw - 0.12, 0.13), _st(xf, 0.5, 0.74, cw - 0.16, cw - 0.2, 0.1)])
	var cabin: Array = [_st(xc + 0.02, 1.05, 1.85, cw - 0.02, cw - 0.14, 0.1), _st(xc + 0.25, 1.05, 1.92, cw - 0.02, cw - 0.14, 0.12),
		_st(xf - 0.7, 1.05, 1.92, cw - 0.02, cw - 0.14, 0.12), _st(xf - 0.3, 1.05, 1.5, cw - 0.02, cw - 0.16, 0.1), _st(xf - 0.12, 1.0, 1.08, cw - 0.04, cw - 0.12, 0.06)]
	_loft(k, GLASS, cabin)
	_roof(k, cabin, 1, 2)
	_interior(k, [xc + 0.5], 1.06, cw - 0.05, xf - 0.4)
	_van_details(k, {"wheel": wr, "wx": [1.35, -1.4]}, xc, xf, x0, hw, cw, ct)
	# stripes: pink + orange along the box and cab
	for sz: float in [-1.0, 1.0]:
		var z: float = sz * (hw + 0.003)
		k.box(ACCENT, Vector3((x0 + xc) * 0.5, 0.9, z), Vector3(xc - x0 - 0.3, 0.12, 0.012), 0.004)
	# the serving side faces +Z: window opening, counter, striped awning, menu board
	var wxm: float = (x0 + xc) * 0.5 - 0.1
	k.box(TRIM, Vector3(wxm, 1.5, hw + 0.004), Vector3(1.5, 0.8, 0.02), 0.01)
	k.box(GLASS, Vector3(wxm, 1.5, hw + 0.008), Vector3(1.4, 0.7, 0.01))
	k.box(CHROME, Vector3(wxm, 1.07, hw + 0.1), Vector3(1.7, 0.05, 0.22), 0.015)
	for sx: float in [-1.0, 1.0]:
		k.box(CHROME, Vector3(wxm + sx * 0.82, 1.5, hw + 0.012), Vector3(0.05, 0.85, 0.03), 0.01)
	for i: int in 8:
		var sw: float = 1.9 / 8.0
		var ax: float = wxm - 0.95 + sw * (float(i) + 0.5)
		k.box(ACCENT if i % 2 == 0 else PLATE, Vector3(ax, 0, 0.3), Vector3(sw * 0.99, 0.04, 0.62), 0.008, Color.WHITE,
			Transform3D(Basis(Vector3.RIGHT, deg_to_rad(18.0)), Vector3(0, 2.0, hw + 0.05)))
	k.box(INTERIOR, Vector3(xc - 0.85, 1.85, hw + 0.01), Vector3(0.6, 0.7, 0.02), 0.01) # menu board
	for i: int in 3:
		k.box(PLATE, Vector3(xc - 0.85, 1.65 + 0.2 * float(i), hw + 0.022), Vector3(0.42, 0.04, 0.008))
	# roof: speaker horns and the big cone
	k.box(INTERIOR, Vector3(x0 + 0.6, ct + 0.1, -0.5), Vector3(0.5, 0.2, 0.3), 0.04)
	k.box(INTERIOR, Vector3(x0 + 0.6, ct + 0.1, 0.5), Vector3(0.5, 0.2, 0.3), 0.04)
	var cone_c: Vector3 = Vector3(-0.35, ct - 0.06, 0)
	k.box(CHROME, Vector3(-0.35, ct + 0.04, 0), Vector3(0.5, 0.08, 0.5), 0.02)
	k.lathe(RIM, [Vector2(0.0, 0.0), Vector2(0.06, 0.04), Vector2(0.26, 0.7), Vector2(0.29, 0.82), Vector2(0.0, 0.82)], 16, Color.WHITE, Transform3D(Basis.IDENTITY, cone_c + Vector3(0, 0.12, 0)), true)
	k.lathe(ACCENT, [Vector2(0.0, 0.0), Vector2(0.3, 0.05), Vector2(0.37, 0.25), Vector2(0.33, 0.5), Vector2(0.18, 0.68), Vector2(0.0, 0.72)], 16, Color.WHITE,
		Transform3D(Basis.IDENTITY, cone_c + Vector3(0, 0.88, 0)), true)
	k.lathe(CHROME, [Vector2(0.0, 0.0), Vector2(0.05, 0.02), Vector2(0.07, 0.07), Vector2(0.0, 0.1)], 8, Color.WHITE, Transform3D(Basis.IDENTITY, cone_c + Vector3(0, 1.58, 0)), true)
	return k.build(_ice_mats())


## Slot PAINT = navy box, ACCENT = pink (stripes, awning, scoop), RIM = wafer cone, PLATE = cream.
static func _ice_mats() -> Array:
	var m: Array = _materials(Color("2a3f86"), Color("f08aa8"))
	m[RIM] = _plain("vwafer", Color(0.78, 0.55, 0.28), 0.0, 0.7)
	m[PLATE] = _plain("vcream", Color(0.95, 0.93, 0.86), 0.0, 0.5)
	return m
