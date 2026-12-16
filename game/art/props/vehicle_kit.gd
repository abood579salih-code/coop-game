class_name VehicleKit
extends RefCounted
## Procedural cars and vans. Bodies are lofted from rounded cross-sections (smooth shading, real shoulders and
## tumblehome), the greenhouse is a second loft with glass patches laid on it (pillars are what is left between them),
## wheels are lathed tyres with spoked rims inside arch flares, plus bumpers, grille, lamps, mirrors, handles, plate,
## exhaust and shut lines. Everything lands in 6 shared surfaces per vehicle (0 clearcoat paint with vertex colours,
## 1 tinted glass, 2 matte trim/rubber with vertex colours, 3 chrome, 4 headlamp, 5 tail lamp), so a vehicle costs
## the same draw calls as the old wedge. Forward is +X, width along Z, origin at the feet.

const RING_A: int = 5 ## points per corner arc; a ring is 4 * RING_A points: right side bottom->top, then left side top->bottom
const RING_N: int = 20

static var _mats: Dictionary = {}


# --- materials (shared) -------------------------------------------------------

static func mat_paint() -> StandardMaterial3D:
	if _mats.has("paint"):
		return _mats["paint"]
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = Color.WHITE
	m.vertex_color_use_as_albedo = true
	m.metallic = 0.62
	m.metallic_specular = 0.6
	m.roughness = 0.30
	m.clearcoat_enabled = true
	m.clearcoat = 0.9
	m.clearcoat_roughness = 0.07
	m.resource_name = "veh_paint"
	_mats["paint"] = m
	return m


static func mat_glass() -> StandardMaterial3D:
	if _mats.has("glass"):
		return _mats["glass"]
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = Color(0.035, 0.06, 0.09)
	m.metallic = 0.35
	m.roughness = 0.05
	m.metallic_specular = 1.0
	m.rim_enabled = true
	m.rim = 0.3
	m.rim_tint = 0.2
	m.resource_name = "veh_glass"
	_mats["glass"] = m
	return m


static func mat_trim() -> StandardMaterial3D:
	if _mats.has("trim"):
		return _mats["trim"]
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = Color.WHITE
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.78
	m.metallic = 0.0
	m.resource_name = "veh_trim"
	_mats["trim"] = m
	return m


static func materials() -> Array:
	return [mat_paint(), mat_glass(), mat_trim(), ArtMats.get_mat("chrome"), ArtMats.get_mat("headlight"), ArtMats.get_mat("taillight")]


# --- curves and rings ---------------------------------------------------------

## Smooth value of keys [[x, v], ...] (sorted by x) at x: Catmull-Rom, clamped at the ends.
static func curve(keys: Array, x: float) -> float:
	var n: int = keys.size()
	if x <= float(keys[0][0]):
		return float(keys[0][1])
	if x >= float(keys[n - 1][0]):
		return float(keys[n - 1][1])
	var i: int = 0
	while i < n - 2 and x > float(keys[i + 1][0]):
		i += 1
	var x0: float = keys[i][0]
	var x1: float = keys[i + 1][0]
	var t: float = (x - x0) / (x1 - x0)
	var p1: float = keys[i][1]
	var p2: float = keys[i + 1][1]
	var p0: float = keys[maxi(i - 1, 0)][1]
	var p3: float = keys[mini(i + 2, n - 1)][1]
	return 0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t * t + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t * t * t)


## One rounded cross-section as (z, y) points. lean pulls the upper part inwards (tumblehome).
static func ring(hw: float, yb: float, yt: float, rb: float, rt: float, lean: float = 0.0) -> PackedVector2Array:
	var h: float = maxf(yt - yb, 0.02)
	rb = minf(rb, h * 0.45)
	rt = minf(rt, h * 0.45)
	rb = minf(rb, hw * 0.9)
	rt = minf(rt, hw * 0.9)
	var right: PackedVector2Array = PackedVector2Array()
	for a: int in RING_A:
		var ang: float = -PI * 0.5 + (PI * 0.5) * float(a) / float(RING_A - 1)
		right.append(Vector2(hw - rb + cos(ang) * rb, yb + rb + sin(ang) * rb))
	for a: int in RING_A:
		var ang: float = (PI * 0.5) * float(a) / float(RING_A - 1)
		right.append(Vector2(hw - rt + cos(ang) * rt, yt - rt + sin(ang) * rt))
	var out: PackedVector2Array = PackedVector2Array()
	out.append_array(right)
	for j: int in range(right.size() - 1, -1, -1):
		out.append(Vector2(-right[j].x, right[j].y))
	if lean != 0.0:
		for j: int in out.size():
			var t: float = clampf((out[j].y - yb) / h, 0.0, 1.0)
			out[j].x *= 1.0 - lean * t * t
	return out


## Loft of rings along x. Returns {"p": [[Vector3]], "n": [[Vector3]]} (the grid, for glass patches and details).
## col_fn(i, j, p) -> Color gives the vertex colour; the two ends are closed with flat fans.
static func loft(k: MeshKit, slot: int, xs: PackedFloat32Array, rings: Array, col_fn: Callable) -> Dictionary:
	var ns: int = xs.size()
	var P: Array = []
	for i: int in ns:
		var row: Array = []
		for j: int in RING_N:
			var r2: Vector2 = (rings[i] as PackedVector2Array)[j]
			row.append(Vector3(xs[i], r2.y, r2.x))
		P.append(row)
	var N: Array = []
	for i: int in ns:
		var row: Array = []
		var c: Vector3 = Vector3.ZERO
		for j: int in RING_N:
			c += P[i][j] as Vector3
		c /= float(RING_N)
		for j: int in RING_N:
			var tr: Vector3 = (P[i][(j + 1) % RING_N] as Vector3) - (P[i][(j + RING_N - 1) % RING_N] as Vector3)
			var tl: Vector3 = (P[mini(i + 1, ns - 1)][j] as Vector3) - (P[maxi(i - 1, 0)][j] as Vector3)
			var nn: Vector3 = tl.cross(tr)
			if nn.length_squared() < 1e-10:
				nn = (P[i][j] as Vector3) - c
			nn = nn.normalized()
			if nn.dot((P[i][j] as Vector3) - c) < 0.0:
				nn = -nn
			row.append(nn)
		N.append(row)
	for i: int in ns - 1:
		for j: int in RING_N:
			var j2: int = (j + 1) % RING_N
			var a: Vector3 = P[i][j]
			var b: Vector3 = P[i][j2]
			var c2: Vector3 = P[i + 1][j2]
			var d: Vector3 = P[i + 1][j]
			var ca: Color = col_fn.call(i, j, a)
			var cb: Color = col_fn.call(i, j2, b)
			var cc: Color = col_fn.call(i + 1, j2, c2)
			var cd: Color = col_fn.call(i + 1, j, d)
			k.tri_n(slot, a, b, c2, N[i][j], N[i][j2], N[i + 1][j2], ca, cb, cc)
			k.tri_n(slot, a, c2, d, N[i][j], N[i + 1][j2], N[i + 1][j], ca, cc, cd)
	for end: int in [0, ns - 1]:
		var cen: Vector3 = Vector3.ZERO
		for j: int in RING_N:
			cen += P[end][j] as Vector3
		cen /= float(RING_N)
		var nrm: Vector3 = Vector3(-1.0 if end == 0 else 1.0, 0, 0)
		for j: int in RING_N:
			var j2: int = (j + 1) % RING_N
			var cl: Color = col_fn.call(end, j, P[end][j])
			k.tri_n(slot, cen, P[end][j], P[end][j2], nrm, nrm, nrm, cl, cl, cl)
	return {"p": P, "n": N}


## Sample the lofted grid at fractional (u station, v ring) coordinates: [position, normal].
static func sample(g: Dictionary, u: float, v: float) -> Array:
	var P: Array = g["p"]
	var N: Array = g["n"]
	var ns: int = P.size()
	u = clampf(u, 0.0, float(ns - 1) - 0.0001)
	var i: int = int(floor(u))
	var fu: float = u - float(i)
	var j: int = int(floor(v))
	var fv: float = v - float(j)
	j = ((j % RING_N) + RING_N) % RING_N
	var j2: int = (j + 1) % RING_N
	var p0: Vector3 = (P[i][j] as Vector3).lerp(P[i][j2], fv)
	var p1: Vector3 = (P[i + 1][j] as Vector3).lerp(P[i + 1][j2], fv)
	var n0: Vector3 = (N[i][j] as Vector3).lerp(N[i][j2], fv)
	var n1: Vector3 = (N[i + 1][j] as Vector3).lerp(N[i + 1][j2], fv)
	return [p0.lerp(p1, fu), n0.lerp(n1, fu).normalized()]


## Fractional station index of x along sorted xs.
static func u_of(xs: PackedFloat32Array, x: float) -> float:
	if x <= xs[0]:
		return 0.0
	for i: int in xs.size() - 1:
		if x <= xs[i + 1]:
			return float(i) + (x - xs[i]) / maxf(xs[i + 1] - xs[i], 0.0001)
	return float(xs.size() - 1)


## Glass (or any inlay) laid on the loft between station range [u0,u1] and ring range [v0,v1], pushed out by `off`.
static func patch(k: MeshKit, slot: int, g: Dictionary, u0: float, u1: float, v0: float, v1: float, off: float, col: Color = Color.WHITE) -> void:
	if u0 > u1:
		var tu: float = u0
		u0 = u1
		u1 = tu
	var us: Array = [u0]
	var vs: Array = [v0]
	for iu: int in range(int(ceil(u0 + 0.001)), int(floor(u1 - 0.001)) + 1):
		us.append(float(iu))
	us.append(u1)
	for iv: int in range(int(ceil(v0 + 0.001)), int(floor(v1 - 0.001)) + 1):
		vs.append(float(iv))
	vs.append(v1)
	for a: int in us.size() - 1:
		for b: int in vs.size() - 1:
			var s00: Array = sample(g, us[a], vs[b])
			var s10: Array = sample(g, us[a + 1], vs[b])
			var s11: Array = sample(g, us[a + 1], vs[b + 1])
			var s01: Array = sample(g, us[a], vs[b + 1])
			var p00: Vector3 = (s00[0] as Vector3) + (s00[1] as Vector3) * off
			var p10: Vector3 = (s10[0] as Vector3) + (s10[1] as Vector3) * off
			var p11: Vector3 = (s11[0] as Vector3) + (s11[1] as Vector3) * off
			var p01: Vector3 = (s01[0] as Vector3) + (s01[1] as Vector3) * off
			k.tri_n(slot, p00, p10, p11, s00[1], s10[1], s11[1], col, col, col)
			k.tri_n(slot, p00, p11, p01, s00[1], s11[1], s01[1], col, col, col)


# --- small parts --------------------------------------------------------------

## A tyre with spoked rim at `pos`; `side` +1 faces +Z, -1 faces -Z. R tyre radius, w width, rim radius ~0.62 R.
static func wheel(k: MeshKit, pos: Vector3, side: float, R: float, w: float) -> void:
	var xf: Transform3D = Transform3D(Basis(Vector3.RIGHT, PI * 0.5 * side), pos)
	var rim_r: float = R * 0.62
	var dark: Color = Color(0.045, 0.045, 0.05)
	var worn: Color = Color(0.085, 0.085, 0.09)
	# tyre profile (radius, axial) outer face at 0, inner at -w; slight sidewall bulge, shoulder radius and a centre rib
	var prof: Array = [Vector2(rim_r * 0.9, -w), Vector2(R * 0.78, -w), Vector2(R * 0.93, -w + 0.015), Vector2(R * 0.985, -w + 0.045),
		Vector2(R, -w + 0.075), Vector2(R, -0.075), Vector2(R * 0.985, -0.045), Vector2(R * 0.93, -0.012), Vector2(R * 0.83, 0.004),
		Vector2(rim_r * 1.04, 0.002), Vector2(rim_r * 1.0, -0.02)]
	k.lathe(2, prof, 20, dark, xf, true, worn)
	# tread grooves
	for gz: float in [-w * 0.3, -w * 0.7]:
		k.lathe(2, [Vector2(R * 0.995, gz - 0.008), Vector2(R * 0.975, gz), Vector2(R * 0.995, gz + 0.008)], 20, Color(0.02, 0.02, 0.02), xf, false)
	# rim: dark barrel, bright lip, five spokes, hub cap
	k.lathe(2, [Vector2(rim_r, -0.02), Vector2(rim_r * 0.96, -w * 0.5), Vector2(0.0, -w * 0.5)], 18, Color(0.03, 0.03, 0.035), xf, false)
	k.lathe(3, [Vector2(rim_r * 1.0, -0.018), Vector2(rim_r * 1.04, 0.004), Vector2(rim_r * 0.94, 0.012), Vector2(rim_r * 0.9, -0.01)], 20, Color.WHITE, xf, true)
	for s: int in 5:
		var a: float = TAU * float(s) / 5.0
		var sp: Transform3D = xf * Transform3D(Basis(Vector3.UP, 0.0), Vector3.ZERO)
		var dir_loc: Vector3 = Vector3(cos(a), 0.0, sin(a))
		k.box(3, Vector3.ZERO, Vector3(rim_r * 0.78, 0.022, rim_r * 0.15), 0.004, Color.WHITE,
			sp * Transform3D(Basis(Vector3.UP, -a), dir_loc * rim_r * 0.5 + Vector3(0, -0.012, 0)))
	k.lathe(3, [Vector2(rim_r * 0.24, -0.025), Vector2(rim_r * 0.24, -0.004), Vector2(rim_r * 0.17, 0.014), Vector2(0, 0.018)], 12, Color.WHITE, xf, true)
	for s: int in 5: # lug nuts
		var a2: float = TAU * (float(s) + 0.5) / 5.0
		k.cyl(2, 0.012, 0.016, 5, Color(0.4, 0.4, 0.42), xf * Transform3D(Basis.IDENTITY, Vector3(cos(a2) * rim_r * 0.3, -0.014, sin(a2) * rim_r * 0.3)))


## Dark arch with a body-coloured flare lip round a wheel, drawn on a flat side wall at z = side * zs.
static func arch(k: MeshKit, cx: float, cy: float, r_in: float, r_out: float, side: float, zs: float, lip_col: Color, floor_y: float) -> void:
	var seg: int = 14
	var trim_c: Color = Color(0.02, 0.02, 0.025)
	var pts: Array = []
	for s: int in seg + 1:
		var a: float = deg_to_rad(-12.0 + 204.0 * float(s) / float(seg))
		pts.append(a)
	for s: int in seg:
		var a0: float = pts[s]
		var a1: float = pts[s + 1]
		var i0: Vector3 = Vector3(cx + cos(a0) * r_in, cy + sin(a0) * r_in, zs * side)
		var i1: Vector3 = Vector3(cx + cos(a1) * r_in, cy + sin(a1) * r_in, zs * side)
		var o0: Vector3 = Vector3(cx + cos(a0) * r_out, cy + sin(a0) * r_out, zs * side)
		var o1: Vector3 = Vector3(cx + cos(a1) * r_out, cy + sin(a1) * r_out, zs * side)
		i0.y = maxf(i0.y, floor_y)
		i1.y = maxf(i1.y, floor_y)
		o0.y = maxf(o0.y, floor_y)
		o1.y = maxf(o1.y, floor_y)
		k.quad(2, i0, i1, o1, o0, trim_c, Vector3(0, 0, side))
	var lp: Array = []
	for s: int in seg + 1:
		var a: float = pts[s]
		lp.append(Vector3(cx + cos(a) * (r_out + 0.012), maxf(cy + sin(a) * (r_out + 0.012), floor_y), zs * side + side * 0.004))
	k.tube(0, lp, 0.016, 5, lip_col)


## Lamp: chrome bezel + emissive lens; dir +1 faces +X (headlamp), -1 faces -X (tail lamp).
static func lamp(k: MeshKit, slot: int, c: Vector3, size: Vector3, dir: float) -> void:
	k.box(3, c, size + Vector3(0.0, 0.035, 0.035), 0.012)
	k.box(slot, c + Vector3(dir * size.x * 0.12, 0, 0), size * Vector3(1.0, 0.82, 0.86), 0.014)


static func mirror(k: MeshKit, c: Vector3, side: float, col: Color, s: float = 1.0) -> void:
	k.box(2, c + Vector3(-0.02, -0.03, side * 0.07 * s), Vector3(0.06, 0.05, 0.14) * s, 0.01, Color(0.03, 0.03, 0.035))
	k.box(0, c + Vector3(0.0, 0.0, side * 0.16 * s), Vector3(0.1, 0.11, 0.12) * s, 0.035 * s, col)
	k.box(1, c + Vector3(0.052 * s, 0.0, side * 0.16 * s), Vector3(0.01, 0.09, 0.1) * s, 0.003)


static func handle(k: MeshKit, c: Vector3, side: float) -> void:
	k.box(3, c + Vector3(0, 0, side * 0.01), Vector3(0.15, 0.028, 0.03), 0.008)


static func plate(k: MeshKit, c: Vector3, face: float) -> void:
	k.box(2, c, Vector3(0.012, 0.14, 0.5), 0.004, Color(0.9, 0.88, 0.78))
	k.box(2, c + Vector3(face * 0.004, 0.0, 0.0), Vector3(0.006, 0.1, 0.44), 0.0, Color(0.12, 0.14, 0.3))


## Thin dark shut line (a vertical strip on a flat side wall).
static func vline(k: MeshKit, x: float, y0: float, y1: float, z: float, side: float) -> void:
	var c: Color = Color(0.015, 0.015, 0.02)
	k.quad(2, Vector3(x - 0.006, y0, z * side), Vector3(x + 0.006, y0, z * side), Vector3(x + 0.006, y1, z * side), Vector3(x - 0.006, y1, z * side), c, Vector3(0, 0, side))


# --- vehicles -----------------------------------------------------------------

## spec: see CAR_SEDAN / CAR_SUV. Returns the finished ArrayMesh.
static func build_car(spec: Dictionary, color: Color, two_tone: bool) -> ArrayMesh:
	var k: MeshKit = MeshKit.new(6)
	var L: float = spec["L"]
	var half: float = L * 0.5
	var low_top: Array = spec["low_top"]
	var low_hw: Array = spec["low_hw"]
	var low_yb: Array = spec["low_yb"]
	var roof: Array = spec["roof"]
	var cab_hw: Array = spec["cab_hw"]
	var roof_col: Color = color.darkened(0.55) if two_tone else color
	var dirt: Color = Color(0.16, 0.15, 0.14)
	# lower body ------------------------------------------------------------
	var xs: PackedFloat32Array = PackedFloat32Array()
	var n: int = 26
	xs.resize(n)
	for i: int in n:
		var t: float = float(i) / float(n - 1)
		var s: float = 0.5 - 0.5 * cos(t * PI) # dense at both ends
		xs[i] = -half + L * lerpf(t, s, 0.55)
	var rings: Array = []
	for i: int in n:
		var x: float = xs[i]
		var endf: float = clampf(1.0 - (half - absf(x)) / 0.35, 0.0, 1.0)
		rings.append(ring(curve(low_hw, x), curve(low_yb, x), curve(low_top, x), 0.07 + 0.04 * endf, 0.13 + 0.14 * endf))
	var col_low: Callable = func(_i: int, _j: int, p: Vector3) -> Color:
		var c: Color = color
		var rocker: float = clampf((0.50 - p.y) / 0.12, 0.0, 1.0) # black cladding / road dirt along the sill
		c = c.lerp(dirt, 0.25 * clampf((0.62 - p.y) / 0.3, 0.0, 1.0))
		return c.lerp(Color(0.025, 0.025, 0.03), rocker * 0.92)
	loft(k, 0, xs, rings, col_low)
	# greenhouse ------------------------------------------------------------
	var cx0: float = float((roof[0] as Array)[0])
	var cx1: float = float((roof[roof.size() - 1] as Array)[0])
	var cxs: PackedFloat32Array = PackedFloat32Array()
	var cn: int = 22
	for i: int in cn:
		var t: float = float(i) / float(cn - 1)
		cxs.append(lerpf(cx0, cx1, lerpf(t, 0.5 - 0.5 * cos(t * PI), 0.5)))
	var crings: Array = []
	for i: int in cn:
		var x: float = cxs[i]
		var yb: float = curve(low_top, x) - 0.07
		crings.append(ring(curve(cab_hw, x), yb, maxf(curve(roof, x), yb + 0.03), 0.02, 0.3, spec["lean"]))
	var col_cab: Callable = func(_i: int, _j: int, _p: Vector3) -> Color:
		return roof_col
	var cab: Dictionary = loft(k, 0, cxs, crings, col_cab)
	# glass: side windows (two with a B pillar) + windscreen + rear screen
	for sd: int in 2:
		for w: Array in spec["side_glass"]:
			var u0: float = u_of(cxs, float(w[0]))
			var u1: float = u_of(cxs, float(w[1]))
			if sd == 0:
				patch(k, 1, cab, u0, u1, 4.35, 5.55, 0.006)
			else:
				patch(k, 1, cab, u0, u1, 13.45, 14.65, 0.006)
	var ws: Array = spec["windscreen"]
	patch(k, 1, cab, u_of(cxs, float(ws[0])), u_of(cxs, float(ws[1])), 6.2, 12.8, 0.006)
	var rs: Array = spec["rearscreen"]
	patch(k, 1, cab, u_of(cxs, float(rs[0])), u_of(cxs, float(rs[1])), 6.2, 12.8, 0.006)
	# details on the flat side wall ----------------------------------------
	var hood_x: float = spec["hood_x"]
	var trunk_x: float = spec["trunk_x"]
	for sd: float in [-1.0, 1.0]:
		for dx: float in spec["door_lines"]:
			var hwx: float = curve(low_hw, dx)
			vline(k, dx, 0.36, curve(low_top, dx) - 0.15, hwx + 0.002, sd)
		for hx: float in spec["handles"]:
			handle(k, Vector3(hx, curve(low_top, hx) - 0.2, (curve(low_hw, hx) + 0.012) * sd), sd)
		var mx: float = spec["mirror_x"]
		mirror(k, Vector3(mx, curve(low_top, mx) + 0.09, (curve(cab_hw, mx) + 0.05) * sd), sd, color, 1.0)
		# wheel arches + tyres
		var R: float = spec["R"]
		var axle: float = spec["axle"]
		for wx: float in [-axle, axle]:
			var zs: float = curve(low_hw, wx)
			arch(k, wx, R, R * 1.03, R * 1.3, sd, zs + 0.003, color, 0.29)
			wheel(k, Vector3(wx, R, (zs + 0.012) * sd - sd * 0.0), sd, R, spec["tyre_w"])
		# lights
		var hy: float = spec["lamp_y"]
		var lz: float = spec["lamp_z"]
		lamp(k, 4, Vector3(half - 0.07, hy, lz * sd), Vector3(0.1, 0.13, 0.34), 1.0)
		lamp(k, 5, Vector3(-half + 0.06, spec["tail_y"], lz * sd), Vector3(0.1, 0.15, 0.42), -1.0)
		k.box(2, Vector3(half - 0.04, hy - 0.2, lz * sd), Vector3(0.1, 0.07, 0.2), 0.02, Color(0.03, 0.03, 0.035)) # fog / intake
		if sd > 0.0: # exhaust tip pointing out of the rear
			k.cyl(3, 0.034, 0.2, 10, Color.WHITE, Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(-half + 0.02, 0.33, 0.58)), 0.006)
	# hood / trunk shut lines (thin strips along the top)
	var sl: Color = Color(0.015, 0.015, 0.02)
	for lx: float in [hood_x, trunk_x]:
		var seg: int = 6
		var zl: float = curve(low_hw, lx) - 0.17
		for s: int in seg:
			var za: float = lerpf(-zl, zl, float(s) / float(seg))
			var zb: float = lerpf(-zl, zl, float(s + 1) / float(seg))
			var y: float = curve(low_top, lx) + 0.004
			k.quad(2, Vector3(lx - 0.006, y, za), Vector3(lx + 0.006, y, za), Vector3(lx + 0.006, y, zb), Vector3(lx - 0.006, y, zb), sl, Vector3.UP)
	for sd2: float in [-1.0, 1.0]:
		var x0: float = hood_x
		var x1: float = half - 0.25
		var seg2: int = 6
		for s: int in seg2:
			var xa: float = lerpf(x0, x1, float(s) / float(seg2))
			var xb: float = lerpf(x0, x1, float(s + 1) / float(seg2))
			var za2: float = (curve(low_hw, xa) - 0.17) * sd2
			var zb2: float = (curve(low_hw, xb) - 0.17) * sd2
			k.quad(2, Vector3(xa, curve(low_top, xa) + 0.004, za2 - 0.006), Vector3(xa, curve(low_top, xa) + 0.004, za2 + 0.006),
				Vector3(xb, curve(low_top, xb) + 0.004, zb2 + 0.006), Vector3(xb, curve(low_top, xb) + 0.004, zb2 - 0.006), sl, Vector3.UP)
	# front: grille, bumpers; rear: bumper, plate
	var fz: float = curve(low_hw, half - 0.15)
	k.box(2, Vector3(half - 0.035, spec["lamp_y"] - 0.07, 0), Vector3(0.1, 0.2, 0.58), 0.02, Color(0.02, 0.02, 0.025))
	for b: int in 3:
		k.box(3, Vector3(half + 0.012, spec["lamp_y"] - 0.14 + 0.065 * b, 0), Vector3(0.02, 0.018, 0.56), 0.004)
	k.box(3, Vector3(half + 0.0, spec["lamp_y"] + 0.045, 0), Vector3(0.05, 0.02, 0.62), 0.008) # chrome brow
	k.box(0, Vector3(half - 0.03, spec["bump_y"], 0), Vector3(0.2, 0.17, fz * 1.7), 0.06, color)
	k.box(2, Vector3(half - 0.02, spec["bump_y"] - 0.14, 0), Vector3(0.18, 0.1, fz * 1.5), 0.03, Color(0.025, 0.025, 0.03))
	k.box(0, Vector3(-half + 0.03, spec["bump_y"], 0), Vector3(0.2, 0.17, fz * 1.7), 0.06, color)
	k.box(2, Vector3(-half + 0.02, spec["bump_y"] - 0.14, 0), Vector3(0.18, 0.1, fz * 1.5), 0.03, Color(0.025, 0.025, 0.03))
	k.box(3, Vector3(-half + 0.0, spec["bump_y"] + 0.065, 0), Vector3(0.05, 0.02, fz * 1.4), 0.008)
	plate(k, Vector3(half + 0.03, spec["bump_y"] - 0.02, 0), 1.0)
	plate(k, Vector3(-half - 0.03, spec["bump_y"] + 0.03, 0), -1.0)
	# roof detail: antenna
	var ax: float = spec["antenna_x"]
	k.cyl(3, 0.007, 0.3, 5, Color.WHITE, Transform3D(Basis(Vector3.BACK, deg_to_rad(8.0)), Vector3(ax, curve(roof, ax) - 0.02, 0.5)))
	return k.build(materials())


const CAR_SEDAN: Dictionary = {
	"L": 4.4, "R": 0.34, "axle": 1.38, "tyre_w": 0.22,
	"low_top": [[-2.2, 0.76], [-2.1, 0.84], [-1.9, 0.91], [-1.3, 0.94], [-0.4, 0.92], [0.5, 0.91], [1.1, 0.89], [1.7, 0.86], [2.05, 0.81], [2.2, 0.72]],
	"low_hw": [[-2.2, 0.79], [-2.1, 0.86], [-1.85, 0.915], [-1.2, 0.925], [1.2, 0.925], [1.9, 0.91], [2.1, 0.86], [2.2, 0.8]],
	"low_yb": [[-2.2, 0.46], [-1.9, 0.34], [-1.6, 0.28], [1.6, 0.28], [2.0, 0.34], [2.2, 0.42]],
	"roof": [[-1.3, 0.94], [-1.18, 1.2], [-0.9, 1.4], [-0.3, 1.47], [0.2, 1.45], [0.55, 1.31], [0.82, 1.08], [1.0, 0.9]],
	"cab_hw": [[-1.3, 0.72], [-0.9, 0.82], [0.4, 0.82], [1.0, 0.76]],
	"lean": 0.12,
	"side_glass": [[-0.12, 0.74], [-1.08, -0.3]], "windscreen": [0.95, 0.5], "rearscreen": [-1.22, -1.0],
	"door_lines": [0.62, -0.2, -1.12], "handles": [0.18, -0.58], "mirror_x": 0.66,
	"hood_x": 1.06, "trunk_x": -1.4, "lamp_y": 0.76, "lamp_z": 0.62, "tail_y": 0.83, "bump_y": 0.5, "antenna_x": -1.0,
}

const CAR_SUV: Dictionary = {
	"L": 4.9, "R": 0.37, "axle": 1.55, "tyre_w": 0.25,
	"low_top": [[-2.45, 0.92], [-2.35, 1.0], [-2.0, 1.05], [0.0, 1.06], [1.2, 1.02], [1.65, 0.98], [2.2, 0.92], [2.45, 0.8]],
	"low_hw": [[-2.45, 0.86], [-2.3, 0.95], [-1.9, 0.975], [1.7, 0.975], [2.2, 0.94], [2.45, 0.87]],
	"low_yb": [[-2.45, 0.5], [-2.0, 0.36], [-1.7, 0.31], [1.7, 0.31], [2.2, 0.37], [2.45, 0.44]],
	"roof": [[-2.38, 1.04], [-2.3, 1.42], [-2.12, 1.62], [-1.0, 1.68], [0.3, 1.68], [0.85, 1.56], [1.12, 1.32], [1.36, 1.03]],
	"cab_hw": [[-2.38, 0.86], [-2.0, 0.92], [0.8, 0.92], [1.36, 0.85]],
	"lean": 0.1,
	"side_glass": [[0.0, 1.0], [-1.0, -0.12], [-2.0, -1.12]], "windscreen": [1.3, 0.7], "rearscreen": [-2.34, -2.15],
	"door_lines": [0.9, -0.05, -1.05], "handles": [0.45, -0.52], "mirror_x": 1.0,
	"hood_x": 1.38, "trunk_x": -2.4, "lamp_y": 0.8, "lamp_z": 0.68, "tail_y": 0.92, "bump_y": 0.52, "antenna_x": -1.7,
}


static func _xs(x0: float, x1: float, n: int) -> PackedFloat32Array:
	var xs: PackedFloat32Array = PackedFloat32Array()
	for i: int in n:
		var t: float = float(i) / float(n - 1)
		xs.append(lerpf(x0, x1, lerpf(t, 0.5 - 0.5 * cos(t * PI), 0.6)))
	return xs


## The laundry box van (gameplay box 5 x 2.6 x 2.4, cab towards +X). v 0 = white with blue stripes, 1 = navy getaway van with gold.
static func build_box_van(v: int) -> ArrayMesh:
	var k: MeshKit = MeshKit.new(6)
	var body: Color = Color("d8dde6") if v == 0 else Color("2a3f86")
	var stripe: Color = Color("2a62c8") if v == 0 else Color("f5b800")
	var dark: Color = Color(0.025, 0.025, 0.03)
	var rib: Color = body.darkened(0.1)
	# cargo box: rounded shoulders, dirty sill, rear end tucked in at the corners
	var cxs: PackedFloat32Array = _xs(-2.5, 0.9, 16)
	var c_hw: Array = [[-2.5, 1.08], [-2.46, 1.17], [-2.4, 1.2], [0.8, 1.2], [0.9, 1.16]]
	var c_top: Array = [[-2.5, 2.48], [-2.46, 2.57], [-2.4, 2.6], [0.8, 2.6], [0.9, 2.55]]
	var crings: Array = []
	for i: int in cxs.size():
		var x: float = cxs[i]
		crings.append(ring(curve(c_hw, x), 0.62, curve(c_top, x), 0.07, 0.16))
	var col_cargo: Callable = func(_i: int, _j: int, p: Vector3) -> Color:
		var c: Color = body.lerp(Color(0.2, 0.19, 0.18), 0.28 * clampf((1.2 - p.y) / 0.6, 0.0, 1.0))
		return c.lerp(dark, 0.9 * clampf((0.8 - p.y) / 0.16, 0.0, 1.0))
	loft(k, 0, cxs, crings, col_cargo)
	# cab
	var kxs: PackedFloat32Array = _xs(0.7, 2.5, 20)
	var k_top: Array = [[0.7, 2.08], [1.5, 2.08], [1.85, 1.97], [2.1, 1.52], [2.3, 1.16], [2.5, 1.02]]
	var k_hw: Array = [[0.7, 1.1], [1.9, 1.1], [2.35, 1.02], [2.5, 0.9]]
	var k_yb: Array = [[0.7, 0.5], [2.2, 0.45], [2.5, 0.52]]
	var krings: Array = []
	for i: int in kxs.size():
		var x: float = kxs[i]
		krings.append(ring(curve(k_hw, x), curve(k_yb, x), curve(k_top, x), 0.06, 0.24, 0.04))
	var col_cab: Callable = func(_i: int, _j: int, p: Vector3) -> Color:
		var c: Color = body.lerp(Color(0.2, 0.19, 0.18), 0.25 * clampf((1.0 - p.y) / 0.5, 0.0, 1.0))
		return c.lerp(dark, 0.9 * clampf((0.62 - p.y) / 0.14, 0.0, 1.0))
	var cab: Dictionary = loft(k, 0, kxs, krings, col_cab)
	for sd: int in 2:
		var v0: float = 4.45 if sd == 0 else 13.45
		patch(k, 1, cab, u_of(kxs, 1.15), u_of(kxs, 1.98), v0, v0 + 1.2, 0.006)
	patch(k, 1, cab, u_of(kxs, 2.1), u_of(kxs, 1.9), 6.2, 12.8, 0.006)
	# chassis and bumpers
	k.box(2, Vector3(0, 0.5, 0), Vector3(4.9, 0.3, 1.9), 0.06, dark)
	k.box(2, Vector3(2.5, 0.5, 0), Vector3(0.2, 0.22, 2.0), 0.05, Color(0.06, 0.06, 0.07))
	k.box(3, Vector3(2.5, 0.56, 0), Vector3(0.22, 0.05, 1.96), 0.012)
	k.box(2, Vector3(-2.52, 0.46, 0), Vector3(0.2, 0.2, 2.2), 0.05, Color(0.06, 0.06, 0.07))
	k.box(3, Vector3(-2.52, 0.55, 0), Vector3(0.22, 0.04, 2.2), 0.01)
	# grille, lamps, plates
	k.box(2, Vector3(2.49, 0.92, 0), Vector3(0.1, 0.3, 0.8), 0.02, dark)
	for b: int in 3:
		k.box(3, Vector3(2.55, 0.84 + 0.07 * b, 0), Vector3(0.02, 0.02, 0.76), 0.004)
	plate(k, Vector3(2.55, 0.5, 0.0), 1.0)
	plate(k, Vector3(-2.6, 0.62, 0.0), -1.0)
	for sd2: float in [-1.0, 1.0]:
		lamp(k, 4, Vector3(2.42, 0.98, sd2 * 0.8), Vector3(0.1, 0.17, 0.3), 1.0)
		lamp(k, 5, Vector3(-2.46, 1.1, sd2 * 1.08), Vector3(0.1, 0.55, 0.12), -1.0)
		mirror(k, Vector3(1.95, 1.62, sd2 * 0.99), sd2, body, 1.5)
		handle(k, Vector3(1.55, 1.24, sd2 * 1.115), sd2)
		vline(k, 1.12, 0.62, 1.95, 1.102, sd2)
		vline(k, 2.04, 0.62, 1.65, 1.0, sd2)
		# cargo side: stripes, corrugation ribs, porthole logo
		k.quad(0, Vector3(-2.35, 1.0, sd2 * 1.205), Vector3(0.75, 1.0, sd2 * 1.205), Vector3(0.75, 1.34, sd2 * 1.205), Vector3(-2.35, 1.34, sd2 * 1.205), stripe, Vector3(0, 0, sd2))
		k.quad(0, Vector3(-2.35, 2.32, sd2 * 1.205), Vector3(0.75, 2.32, sd2 * 1.205), Vector3(0.75, 2.4, sd2 * 1.205), Vector3(-2.35, 2.4, sd2 * 1.205), stripe, Vector3(0, 0, sd2))
		for r: int in 9:
			var rx: float = -2.2 + 0.36 * float(r)
			if absf(rx + 0.85) < 0.7:
				continue # keep the logo clear
			k.box(0, Vector3(rx, 1.45, sd2 * 1.214), Vector3(0.05, 1.7, 0.024), 0.008, rib)
		var lx: Transform3D = Transform3D(Basis(Vector3.RIGHT, PI * 0.5 * sd2), Vector3(-0.85, 1.7, sd2 * 1.206))
		k.lathe(0, [Vector2(0.58, 0), Vector2(0, 0)], 24, Color(0.92, 0.94, 0.97), lx, false)
		k.lathe(0, [Vector2(0.5, 0.004), Vector2(0, 0.004)], 24, stripe, Transform3D(lx.basis, lx.origin + Vector3(0, 0, 0)), false)
		k.lathe(1, [Vector2(0.38, 0.01), Vector2(0, 0.01)], 24, Color.WHITE, Transform3D(lx.basis, lx.origin), false)
		k.lathe(3, [Vector2(0.4, 0.008), Vector2(0.43, 0.02), Vector2(0.47, 0.008)], 24, Color.WHITE, lx, true)
		for bub: Vector3 in [Vector3(-0.1, 0.1, 0), Vector3(0.12, -0.12, 0), Vector3(0.14, 0.15, 0)]:
			k.lathe(0, [Vector2(0.05, 0.012), Vector2(0, 0.012)], 10, Color(0.85, 0.92, 1.0), Transform3D(lx.basis, lx.origin + lx.basis * Vector3(bub.x, 0, bub.y)), false)
		# cab arch + wheels (rear pair sits under the box, face just outside the wall)
		arch(k, 1.5, 0.43, 0.44, 0.56, sd2, 1.1 + 0.003, body, 0.5)
		wheel(k, Vector3(1.5, 0.43, (1.1 + 0.012) * sd2), sd2, 0.43, 0.28)
		arch(k, -1.55, 0.43, 0.44, 0.56, sd2, 1.2 + 0.003, body, 0.63)
		wheel(k, Vector3(-1.55, 0.43, (1.2 + 0.012) * sd2), sd2, 0.43, 0.28)
		# roof marker lights and rear door hinges
		k.box(0, Vector3(-2.512, 1.5, sd2 * 1.0), Vector3(0.024, 1.8, 0.05), 0.01, rib)
	# rear doors: centre seam, handles, lock bar
	k.quad(2, Vector3(-2.503, 0.7, -0.006), Vector3(-2.503, 0.7, 0.006), Vector3(-2.503, 2.45, 0.006), Vector3(-2.503, 2.45, -0.006), dark, Vector3(-1, 0, 0))
	for hz: float in [-0.12, 0.12]:
		k.box(3, Vector3(-2.52, 1.4, hz), Vector3(0.04, 0.3, 0.03), 0.008)
	k.box(3, Vector3(-2.516, 1.4, 0), Vector3(0.02, 0.03, 0.4), 0.006)
	for mz: float in [-0.35, 0.0, 0.35]: # amber roof markers
		k.box(4, Vector3(1.6, 2.1, mz), Vector3(0.1, 0.04, 0.1), 0.01)
	k.box(2, Vector3(-0.8, 2.62, 0.0), Vector3(0.9, 0.06, 0.5), 0.02, Color(0.1, 0.1, 0.12)) # roof vent
	k.cyl(3, 0.04, 0.22, 10, Color.WHITE, Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(-2.46, 0.42, 0.7)), 0.006)
	return k.build(materials())
