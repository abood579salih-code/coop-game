class_name PropFactory
extends RefCounted
## Procedural prop meshes (street + museum). Built once per kind with MeshKit, cached, materials assigned per surface.
## All props: origin at the feet, Y up, 1 unit = 1 m. No collision (decor). Use mesh(kind, variant) and put it in a
## MeshInstance3D (props()) or a MultiMesh (street furniture, trees). Windowed only: callers guard against headless.

static var _cache: Dictionary = {}

const CAR_COLORS: Array[Color] = [Color("b8283a"), Color("2d5fa8"), Color("d9d5c8"), Color("2c3e38"), Color("e0a21c"), Color("5a5f70")]


static func mesh(kind: String, variant: int = 0) -> ArrayMesh:
	var key: String = "%s/%d" % [kind, variant]
	if _cache.has(key):
		return _cache[key]
	var m: ArrayMesh
	match kind:
		"streetlamp": m = _build_streetlamp(variant)
		"bench": m = _build_bench(variant)
		"trash_bin": m = _build_trash_bin(variant)
		"hydrant": m = _build_hydrant(variant)
		"bollard": m = _build_bollard(variant)
		"cone": m = _build_cone(variant)
		"tree": m = _build_tree(variant)
		"car": m = _build_car(variant)
		"neon_frame": m = _build_neon_frame(variant)
		"shopfront": m = _build_shopfront(variant)
		"museum_front": m = _build_museum_front(variant)
		"rooftop_unit": m = _build_rooftop_unit(variant)
		"stanchion": m = _build_stanchion(variant)
		"rope": m = _build_rope(variant)
		"frame": m = _build_frame(variant)
		"plinth": m = _build_plinth(variant)
		"statue": m = _build_statue(variant)
		"potted_plant": m = _build_potted_plant(variant)
		"chandelier": m = _build_chandelier(variant)
		"museum_bench": m = _build_museum_bench(variant)
		"display_case": m = _build_display_case(variant)
		"vault_ring": m = _build_vault_ring(variant)
		_:
			push_error("PropFactory: unknown prop " + kind)
			m = ArrayMesh.new()
	m.resource_name = key
	_cache[key] = m
	return m


## A ready MeshInstance3D with a visibility range (metres, 0 = always) so small props vanish at distance.
static func instance(kind: String, variant: int = 0, vis_end: float = 0.0, shadows: bool = true) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh(kind, variant)
	mi.name = kind.capitalize().replace(" ", "")
	if vis_end > 0.0:
		mi.visibility_range_end = vis_end
		mi.visibility_range_end_margin = vis_end * 0.1
		mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
	if not shadows:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static func _xf_x(angle: float, pos: Vector3) -> Transform3D:
	return Transform3D(Basis(Vector3.RIGHT, angle), pos)


# --- street ------------------------------------------------------------------

static func _build_streetlamp(_v: int) -> ArrayMesh:
	var k: MeshKit = MeshKit.new(2)
	var dark: Color = Color.WHITE
	k.cyl(0, 0.2, 0.45, 12, dark, Transform3D.IDENTITY, 0.05)
	k.cyl(0, 0.11, 0.2, 12, dark, Transform3D(Basis.IDENTITY, Vector3(0, 0.45, 0)), 0.03)
	k.cyl(0, 0.065, 5.0, 10, dark, Transform3D(Basis.IDENTITY, Vector3(0, 0.6, 0)))
	k.box(0, Vector3(0, 5.65, 0), Vector3(0.2, 0.2, 0.2), 0.04)
	# arm: sweeps out along +x
	var pts: Array = []
	for i: int in 9:
		var t: float = float(i) / 8.0
		pts.append(Vector3(1.4 * t, 5.6 + 0.35 * sin(t * PI * 0.5) - 0.06 * t, 0))
	k.tube(0, pts, 0.05, 6)
	# head housing + glowing lens
	k.box(0, Vector3(1.45, 5.82, 0), Vector3(0.95, 0.11, 0.34), 0.04)
	k.box(0, Vector3(1.45, 5.68, 0), Vector3(0.85, 0.08, 0.3), 0.02)
	k.box(1, Vector3(1.45, 5.615, 0), Vector3(0.78, 0.035, 0.26), 0.01)
	return k.build([ArtMats.get_mat("lamp_pole"), ArtMats.get_mat("lamp_warm")])


static func _build_bench(_v: int) -> ArrayMesh:
	var k: MeshKit = MeshKit.new(2)
	for i: int in 4: # seat slats
		k.box(0, Vector3(0, 0.45, -0.24 + i * 0.16), Vector3(1.8, 0.05, 0.13), 0.015)
	for i: int in 3: # back slats
		k.box(0, Vector3(0, 0.62 + i * 0.15, -0.3 - i * 0.03), Vector3(1.8, 0.12, 0.04), 0.012)
	for sx: float in [-0.8, 0.8]:
		k.box(1, Vector3(sx, 0.22, 0.0), Vector3(0.07, 0.44, 0.6), 0.015)
		k.box(1, Vector3(sx, 0.62, -0.34), Vector3(0.07, 0.5, 0.06), 0.015)
		k.box(1, Vector3(sx, 0.6, 0.0), Vector3(0.07, 0.05, 0.62), 0.015)
	return k.build([ArtMats.get_mat("wood"), ArtMats.get_mat("lamp_pole")])


static func _build_trash_bin(_v: int) -> ArrayMesh:
	var k: MeshKit = MeshKit.new(2)
	k.lathe(0, [Vector2(0, 0), Vector2(0.27, 0), Vector2(0.3, 0.05), Vector2(0.33, 0.85), Vector2(0.35, 0.9)], 14, Color.WHITE, Transform3D.IDENTITY, false)
	k.lathe(0, [Vector2(0.35, 0.9), Vector2(0.37, 0.92), Vector2(0.37, 0.98), Vector2(0.2, 1.04), Vector2(0.03, 1.07), Vector2(0, 1.07)], 14)
	k.cyl(1, 0.34, 0.05, 14, Color.WHITE, Transform3D(Basis.IDENTITY, Vector3(0, 0.45, 0)))
	k.cyl(1, 0.3, 0.04, 14, Color.WHITE, Transform3D(Basis.IDENTITY, Vector3(0, 0.12, 0)))
	return k.build([ArtMats.paint(Color("2f4a3c"), 0.5, 0.4), ArtMats.get_mat("chrome")])


static func _build_hydrant(_v: int) -> ArrayMesh:
	var k: MeshKit = MeshKit.new(2)
	k.lathe(0, [Vector2(0, 0), Vector2(0.17, 0), Vector2(0.19, 0.06), Vector2(0.13, 0.12), Vector2(0.12, 0.55), Vector2(0.15, 0.58), Vector2(0.15, 0.62), Vector2(0.11, 0.68), Vector2(0.11, 0.72), Vector2(0.0, 0.8)], 12, Color.WHITE, Transform3D.IDENTITY, true)
	k.cyl(0, 0.07, 0.4, 10, Color.WHITE, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(-0.2, 0.4, 0)))
	k.cyl(1, 0.085, 0.06, 10, Color.WHITE, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(0.2, 0.4, 0)))
	k.cyl(1, 0.085, 0.06, 10, Color.WHITE, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(-0.26, 0.4, 0)))
	k.box(1, Vector3(0, 0.73, 0), Vector3(0.1, 0.05, 0.1), 0.01)
	return k.build([ArtMats.paint(Color("c3262e"), 0.3, 0.4), ArtMats.get_mat("brass")])


static func _build_bollard(_v: int) -> ArrayMesh:
	var k: MeshKit = MeshKit.new(2)
	k.lathe(0, [Vector2(0, 0), Vector2(0.13, 0), Vector2(0.14, 0.04), Vector2(0.12, 0.08), Vector2(0.11, 0.82), Vector2(0.13, 0.86), Vector2(0.13, 0.9), Vector2(0.09, 0.97), Vector2(0, 1.0)], 12, Color.WHITE, Transform3D.IDENTITY, true)
	k.cyl(1, 0.132, 0.06, 12, Color.WHITE, Transform3D(Basis.IDENTITY, Vector3(0, 0.66, 0)))
	return k.build([ArtMats.paint(Color("232938"), 0.6, 0.4), ArtMats.get_mat("brass")])


static func _build_cone(_v: int) -> ArrayMesh:
	var k: MeshKit = MeshKit.new(3)
	k.box(2, Vector3(0, 0.02, 0), Vector3(0.42, 0.04, 0.42), 0.015)
	k.lathe(0, [Vector2(0.17, 0.04), Vector2(0.15, 0.2), Vector2(0.1, 0.45), Vector2(0.035, 0.62), Vector2(0.0, 0.64)], 12)
	k.lathe(1, [Vector2(0.152, 0.22), Vector2(0.172, 0.22), Vector2(0.14, 0.37), Vector2(0.123, 0.37)], 12)
	return k.build([ArtMats.paint(Color("f0620c"), 0.0, 0.5), ArtMats.paint(Color("e8ecf0"), 0.0, 0.4), ArtMats.paint(Color("f0620c"), 0.0, 0.6)])


static func _build_tree(v: int) -> ArrayMesh:
	var k: MeshKit = MeshKit.new(2)
	k.lathe(0, [Vector2(0, 0), Vector2(0.28, 0), Vector2(0.2, 0.3), Vector2(0.14, 1.6), Vector2(0.1, 2.6), Vector2(0, 2.7)], 8)
	# branches
	k.cyl(0, 0.06, 1.3, 6, Color.WHITE, Transform3D(Basis(Vector3.BACK, deg_to_rad(-40.0)), Vector3(0, 2.2, 0)))
	k.cyl(0, 0.06, 1.2, 6, Color.WHITE, Transform3D(Basis(Vector3.BACK, deg_to_rad(38.0)), Vector3(0, 2.4, 0)))
	var lo: Color = Color("143a1c")
	var hi: Color = Color("4f8a2c")
	if v == 1:
		lo = Color("4a2410")
		hi = Color("b8661a") # autumn plane tree
	k.blob(1, Vector3(0, 4.2, 0), Vector3(1.9, 1.5, 1.9), 1.0, 0.18, lo, hi)
	k.blob(1, Vector3(-1.0, 3.5, 0.5), Vector3(1.3, 1.0, 1.2), 2.2, 0.2, lo, hi.darkened(0.1))
	k.blob(1, Vector3(1.1, 3.7, -0.3), Vector3(1.3, 1.1, 1.3), 3.7, 0.2, lo, hi)
	k.blob(1, Vector3(0.1, 5.1, 0.2), Vector3(1.2, 1.0, 1.2), 4.1, 0.2, lo.lightened(0.05), hi.lightened(0.08))
	k.blob(1, Vector3(-0.6, 4.6, -0.9), Vector3(0.9, 0.8, 0.9), 5.3, 0.25, lo, hi.darkened(0.15))
	k.blob(1, Vector3(0.7, 4.5, 1.0), Vector3(0.9, 0.8, 0.9), 6.9, 0.25, lo, hi)
	return k.build([ArtMats.get_mat("bark"), ArtMats.get_mat("leaf")])


static func _build_car(v: int) -> ArrayMesh:
	# v: 0..5 sedan in CAR_COLORS[v]; 10..15 van/SUV in CAR_COLORS[v-10]. Forward is +X, length along X.
	var van: bool = v >= 10
	var color: Color = CAR_COLORS[(v - 10 if van else v) % CAR_COLORS.size()]
	var k: MeshKit = MeshKit.new(6) # 0 paint, 1 glass, 2 rubber, 3 chrome, 4 headlight, 5 taillight
	var L: float = 4.9 if van else 4.4
	var W: float = 1.95 if van else 1.85
	var hh: float = 0.4
	k.box(0, Vector3(0, 0.62, 0), Vector3(L, 0.62, W), 0.14)
	if van:
		k.box(0, Vector3(-0.35, 1.0, 0), Vector3(L - 0.9, 1.35, W - 0.06), 0.2)
		k.frustum(1, Vector3(-0.35, 1.05, 0), Vector2(L - 0.95, W - 0.14), Vector2(L - 1.4, W - 0.34), 1.0, 0.1)
		k.box(0, Vector3(-0.4, 1.78, 0), Vector3(L - 1.3, 0.1, W - 0.3), 0.04)
		hh = 0.5
	else:
		k.frustum(1, Vector3(-0.15, 0.92, 0), Vector2(2.5, W - 0.16), Vector2(1.55, W - 0.4), 0.62, -0.1)
		k.box(0, Vector3(-0.25, 1.56, 0), Vector3(1.5, 0.06, W - 0.44), 0.03)
		for sz: float in [-1.0, 1.0]:
			k.box(0, Vector3(-0.25, 1.22, sz * (W * 0.5 - 0.1)), Vector3(0.1, 0.62, 0.05), 0.01)
	# bumpers, lights, wheels
	k.box(3, Vector3(L * 0.5, 0.38, 0), Vector3(0.12, 0.16, W - 0.15), 0.04)
	k.box(3, Vector3(-L * 0.5, 0.38, 0), Vector3(0.12, 0.16, W - 0.15), 0.04)
	for sz: float in [-1.0, 1.0]:
		k.box(4, Vector3(L * 0.5 - 0.02, 0.7, sz * (W * 0.5 - 0.28)), Vector3(0.08, 0.14, 0.32), 0.02)
		k.box(5, Vector3(-L * 0.5 + 0.02, 0.7, sz * (W * 0.5 - 0.28)), Vector3(0.08, 0.13, 0.32), 0.02)
		for sx: float in [-1.0, 1.0]:
			var wp: Vector3 = Vector3(sx * (L * 0.5 - 0.85), 0.36, sz * (W * 0.5 - 0.08))
			var wx: Transform3D = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), wp + Vector3(0, 0, -0.14))
			k.cyl(2, 0.36, 0.28, 16, Color.WHITE, wx, 0.05)
			k.cyl(3, 0.22, 0.285, 12, Color.WHITE, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), wp + Vector3(0, 0, -0.142)))
	return k.build([ArtMats.paint(color, 0.55, 0.28), ArtMats.get_mat("window_dark"), ArtMats.get_mat("rubber"),
		ArtMats.get_mat("chrome"), ArtMats.get_mat("headlight"), ArtMats.get_mat("taillight")])


static func _build_neon_frame(v: int) -> ArrayMesh:
	# v encodes the neon material: 0 red, 1 blue, 2 pink, 3 green, 4 gold. Panel 2.4 x 0.9, centred, facing +Z.
	var names: Array[String] = ["neon_red", "neon_blue", "neon_pink", "neon_green", "neon_gold"]
	var k: MeshKit = MeshKit.new(2)
	k.box(0, Vector3(0, 0, -0.04), Vector3(2.5, 1.0, 0.08), 0.02)
	for sy: float in [-0.44, 0.44]:
		k.box(1, Vector3(0, sy, 0.01), Vector3(2.38, 0.035, 0.03), 0.008)
	for sx: float in [-1.17, 1.17]:
		k.box(1, Vector3(sx, 0, 0.01), Vector3(0.035, 0.88, 0.03), 0.008)
	return k.build([ArtMats.get_mat("window_dark"), ArtMats.get_mat(names[v % names.size()])])


static func _build_shopfront(v: int) -> ArrayMesh:
	# Ground-floor shop at the foot of a facade, facing +Z, width v/10 m, centred. Glowing display window + awning.
	var w: float = float(v) * 0.1
	var k: MeshKit = MeshKit.new(4) # 0 frame dark, 1 lit glass, 2 awning, 3 dark glass
	k.box(0, Vector3(0, 1.5, 0.02), Vector3(w * 0.8, 2.5, 0.06), 0.02)
	k.box(1, Vector3(-w * 0.12, 1.45, 0.06), Vector3(w * 0.5, 1.9, 0.02), 0.0)
	k.box(3, Vector3(w * 0.26, 1.45, 0.06), Vector3(w * 0.2, 1.9, 0.02), 0.0)
	k.box(0, Vector3(w * 0.1, 1.2, 0.07), Vector3(0.06, 2.4, 0.04), 0.01)
	var stripes: int = maxi(4, int(w * 0.9))
	for i: int in stripes:
		var sw: float = w * 0.9 / stripes
		var x: float = -w * 0.45 + sw * (i + 0.5)
		k.box(2, Vector3(x, 3.05, 0.55), Vector3(sw * 0.98, 0.06, 1.2), 0.01, Color.WHITE, Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-14.0)), Vector3.ZERO) if i % 2 == 0 else Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-14.0)), Vector3.ZERO))
	return k.build([ArtMats.get_mat("painted_dark"), ArtMats.get_mat("window_lit"), ArtMats.paint(Color("7a1c2a"), 0.0, 0.8), ArtMats.get_mat("window_dark")])


static func _build_museum_front(v: int) -> ArrayMesh:
	# Entrance dressing facing +Z, origin at the door's floor centre on the wall plane. v = door half width * 10.
	var hw: float = float(v) * 0.1
	var k: MeshKit = MeshKit.new(3) # 0 marble, 1 brass, 2 velvet
	for sx: float in [-1.0, 1.0]:
		var x: float = sx * (hw + 1.1)
		k.box(0, Vector3(x, 0.2, 0.55), Vector3(0.9, 0.4, 0.9), 0.05)
		k.cyl(0, 0.34, 4.6, 16, Color.WHITE, Transform3D(Basis.IDENTITY, Vector3(x, 0.4, 0.55)), 0.04)
		k.box(1, Vector3(x, 5.1, 0.55), Vector3(0.95, 0.14, 0.95), 0.04)
		k.box(0, Vector3(x, 5.3, 0.55), Vector3(0.85, 0.28, 0.85), 0.05)
		# banner
		var bx: float = sx * (hw + 3.1)
		k.box(2, Vector3(bx, 2.7, 0.06), Vector3(1.25, 3.4, 0.05), 0.01)
		k.box(1, Vector3(bx, 4.45, 0.09), Vector3(1.4, 0.1, 0.08), 0.02)
		k.box(1, Vector3(bx, 0.95, 0.08), Vector3(1.0, 0.08, 0.05), 0.01)
		k.box(1, Vector3(bx, 2.7, 0.09), Vector3(0.7, 1.2, 0.02), 0.01)
	# canopy over the door
	k.box(1, Vector3(0, 3.55, 0.9), Vector3(hw * 2.0 + 1.2, 0.1, 1.8), 0.03)
	k.box(0, Vector3(0, 5.6, 0.45), Vector3(hw * 2.0 + 5.0, 0.22, 1.1), 0.04)
	for sx: float in [-1.0, 1.0]:
		k.tube(1, [Vector3(sx * (hw + 0.5), 3.5, 1.7), Vector3(sx * (hw + 0.5), 3.0, 1.7)], 0.02, 5)
	return k.build([ArtMats.get_mat("marble_white"), ArtMats.get_mat("brass"), ArtMats.get_mat("velvet")])


static func _build_rooftop_unit(v: int) -> ArrayMesh:
	# Rooftop AC / vent unit, 2.4 x 1.2 x 1.4, v 1 = with a chimney stack.
	var k: MeshKit = MeshKit.new(2)
	k.box(0, Vector3(0, 0.7, 0), Vector3(2.4, 1.2, 1.4), 0.07)
	k.box(0, Vector3(0, 0.12, 0), Vector3(2.5, 0.24, 1.5), 0.03)
	for i: int in 3:
		k.cyl(1, 0.36, 0.05, 14, Color.WHITE, Transform3D(Basis.IDENTITY, Vector3(-0.8 + i * 0.8, 1.3, 0)), 0.01)
		for j: int in 4:
			k.box(1, Vector3(-0.8 + i * 0.8, 1.33, 0), Vector3(0.6, 0.015, 0.05), 0.0, Color.WHITE, Transform3D(Basis(Vector3.UP, j * PI * 0.25), Vector3.ZERO))
	if v == 1:
		k.cyl(0, 0.28, 2.4, 12, Color.WHITE, Transform3D(Basis.IDENTITY, Vector3(1.8, 0.0, 0.0)), 0.03)
		k.cyl(1, 0.34, 0.1, 12, Color.WHITE, Transform3D(Basis.IDENTITY, Vector3(1.8, 2.4, 0.0)), 0.02)
	return k.build([ArtMats.get_mat("painted_gray"), ArtMats.get_mat("steel_dark")])


# --- museum ------------------------------------------------------------------

static func _build_stanchion(_v: int) -> ArrayMesh:
	var k: MeshKit = MeshKit.new(1)
	k.lathe(0, [Vector2(0, 0), Vector2(0.24, 0), Vector2(0.25, 0.03), Vector2(0.2, 0.07), Vector2(0.05, 0.12), Vector2(0.035, 0.9), Vector2(0.06, 0.93), Vector2(0.07, 0.97), Vector2(0.05, 1.02), Vector2(0, 1.04)], 14)
	return k.build([ArtMats.get_mat("brass")])


static func _build_rope(v: int) -> ArrayMesh:
	# Rope of length v/10 m hanging between two posts, along +X from the origin, sagging.
	var length: float = maxf(v, 5) * 0.1
	var k: MeshKit = MeshKit.new(1)
	var pts: Array = []
	for i: int in 13:
		var t: float = float(i) / 12.0
		pts.append(Vector3(length * t, -0.14 * sin(t * PI), 0))
	k.tube(0, pts, 0.028, 6)
	return k.build([ArtMats.get_mat("velvet")])


static func _build_frame(v: int) -> ArrayMesh:
	# Framed painting, 1.4 x 1.0 (landscape) facing +Z, centred on origin, 5 palettes (v).
	var k: MeshKit = MeshKit.new(3) # 0 frame brass, 1 canvas, 2 picture-light emissive
	var w: float = 1.4
	var h: float = 1.0
	if v % 2 == 1:
		w = 0.9
		h = 1.2
	var fw: float = 0.09
	k.box(0, Vector3(0, h * 0.5 + fw * 0.5, 0.0), Vector3(w + fw * 2, fw, 0.07), 0.015)
	k.box(0, Vector3(0, -h * 0.5 - fw * 0.5, 0.0), Vector3(w + fw * 2, fw, 0.07), 0.015)
	k.box(0, Vector3(-w * 0.5 - fw * 0.5, 0, 0.0), Vector3(fw, h, 0.07), 0.015)
	k.box(0, Vector3(w * 0.5 + fw * 0.5, 0, 0.0), Vector3(fw, h, 0.07), 0.015)
	_canvas(k, 1, w, h, v)
	# picture light
	k.box(0, Vector3(0, h * 0.5 + fw + 0.07, 0.14), Vector3(0.6, 0.05, 0.08), 0.015)
	k.box(0, Vector3(0, h * 0.5 + fw + 0.02, 0.07), Vector3(0.03, 0.08, 0.14), 0.005)
	k.box(2, Vector3(0, h * 0.5 + fw + 0.04, 0.16), Vector3(0.52, 0.015, 0.03), 0.003)
	return k.build([ArtMats.get_mat("brass"), ArtMats.get_mat("canvas"), ArtMats.get_mat("lamp_warm")])


static func _canvas(k: MeshKit, slot: int, w: float, h: float, seed_v: int) -> void:
	var palettes: Array = [
		[Color("0f2a4a"), Color("1f6f8b"), Color("e8c547"), Color("b8283a"), Color("f3e9d2")],
		[Color("2b1b3a"), Color("8a3c6a"), Color("ef8a4a"), Color("f4d58d"), Color("1f4b6e")],
		[Color("173a2c"), Color("4f8a5a"), Color("c8d4a0"), Color("d9a441"), Color("2a1d14")],
		[Color("1a1a2e"), Color("3a5a9a"), Color("e0e4ee"), Color("e63946"), Color("f5b800")],
		[Color("3a1412"), Color("a8402c"), Color("e8a860"), Color("f6e3c0"), Color("3b5a6b")],
	]
	var pal: Array = palettes[seed_v % palettes.size()]
	var nx: int = 20
	var ny: int = 14
	var cols: Array = []
	for j: int in ny + 1:
		var row: Array = []
		for i: int in nx + 1:
			var u: float = float(i) / nx
			var vv: float = float(j) / ny
			var f1: float = sin(u * 5.0 + seed_v * 1.7) + sin(vv * 4.0 - seed_v) + sin((u + vv) * 7.0 + seed_v * 0.3)
			var f2: float = sin(u * 11.0 - vv * 6.0 + seed_v * 2.1) * 0.5 + 0.5
			var disc: float = 1.0 - smoothstep(0.18, 0.24, Vector2(u - 0.5 - 0.15 * sin(seed_v), vv - 0.45).length())
			var idx: float = clampf((f1 + 3.0) / 6.0, 0.0, 1.0) * 3.0 + f2
			var c: Color = (pal[int(idx) % pal.size()] as Color).lerp(pal[(int(idx) + 1) % pal.size()], fposmod(idx, 1.0))
			c = c.lerp(pal[3], disc * 0.9)
			row.append(c)
		cols.append(row)
	var n: Vector3 = Vector3.BACK
	for j: int in ny:
		for i: int in nx:
			var x0: float = -w * 0.5 + w * float(i) / nx
			var x1: float = -w * 0.5 + w * float(i + 1) / nx
			var y0: float = -h * 0.5 + h * float(j) / ny
			var y1: float = -h * 0.5 + h * float(j + 1) / ny
			var a: Vector3 = Vector3(x0, y0, 0.0)
			var b: Vector3 = Vector3(x1, y0, 0.0)
			var c: Vector3 = Vector3(x1, y1, 0.0)
			var d: Vector3 = Vector3(x0, y1, 0.0)
			k.tri_n(slot, a, b, c, n, n, n, cols[j][i], cols[j][i + 1], cols[j + 1][i + 1])
			k.tri_n(slot, a, c, d, n, n, n, cols[j][i], cols[j + 1][i + 1], cols[j + 1][i])


static func _build_plinth(_v: int) -> ArrayMesh:
	var k: MeshKit = MeshKit.new(2)
	k.box(0, Vector3(0, 0.1, 0), Vector3(1.1, 0.2, 1.1), 0.05)
	k.box(0, Vector3(0, 0.6, 0), Vector3(0.9, 0.8, 0.9), 0.03)
	k.box(1, Vector3(0, 1.03, 0), Vector3(1.05, 0.06, 1.05), 0.02)
	return k.build([ArtMats.get_mat("marble_black"), ArtMats.get_mat("brass")])


static func _build_statue(_v: int) -> ArrayMesh:
	# Stylised hero figure on a plinth, ~2.8 m total, marble white.
	var k: MeshKit = MeshKit.new(2)
	k.box(1, Vector3(0, 0.15, 0), Vector3(1.3, 0.3, 1.3), 0.06)
	k.box(1, Vector3(0, 0.55, 0), Vector3(1.0, 0.5, 1.0), 0.04)
	k.box(1, Vector3(0, 0.84, 0), Vector3(1.2, 0.08, 1.2), 0.03)
	var y0: float = 0.88
	# legs, torso, cape, head, raised arm
	for sx: float in [-0.14, 0.14]:
		k.cyl(0, 0.11, 0.8, 10, Color.WHITE, Transform3D(Basis.IDENTITY, Vector3(sx, y0, 0)), 0.03)
	k.lathe(0, [Vector2(0.0, y0 + 0.78), Vector2(0.27, y0 + 0.8), Vector2(0.3, y0 + 1.1), Vector2(0.38, y0 + 1.5), Vector2(0.3, y0 + 1.62), Vector2(0.0, y0 + 1.66)], 12)
	k.cyl(0, 0.13, 0.18, 10, Color.WHITE, Transform3D(Basis.IDENTITY, Vector3(0, y0 + 1.6, 0)))
	k.blob(0, Vector3(0, y0 + 1.9, 0), Vector3(0.19, 0.23, 0.2), 1.1, 0.03, Color.WHITE, Color.WHITE)
	k.box(0, Vector3(0, y0 + 1.15, -0.2), Vector3(0.7, 1.1, 0.06), 0.02, Color.WHITE, Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-8.0)), Vector3.ZERO))
	k.cyl(0, 0.08, 0.7, 8, Color.WHITE, Transform3D(Basis(Vector3.BACK, deg_to_rad(-155.0)), Vector3(0.36, y0 + 1.5, 0)))
	k.cyl(0, 0.08, 0.6, 8, Color.WHITE, Transform3D(Basis(Vector3.BACK, deg_to_rad(20.0)), Vector3(-0.38, y0 + 1.45, 0)))
	return k.build([ArtMats.get_mat("marble_white"), ArtMats.get_mat("marble_black")])


static func _build_potted_plant(v: int) -> ArrayMesh:
	var k: MeshKit = MeshKit.new(3)
	k.lathe(0, [Vector2(0, 0), Vector2(0.2, 0), Vector2(0.3, 0.55), Vector2(0.34, 0.62), Vector2(0.3, 0.64), Vector2(0.0, 0.58)], 14)
	var lo: Color = Color("1b4a2c")
	var hi: Color = Color("4f9a50")
	for i: int in 7:
		var a: float = float(i) / 7.0 * TAU + v
		var lean: float = 0.35 + 0.1 * float(i % 3)
		var base: Vector3 = Vector3(0, 0.55, 0)
		var tip: Vector3 = base + Vector3(cos(a) * lean * 1.2, 0.9 + 0.35 * (i % 3), sin(a) * lean * 1.2)
		var pts: Array = []
		for s: int in 6:
			var t: float = float(s) / 5.0
			pts.append(base.lerp(tip, t) + Vector3(0, -0.18 * t * t, 0) * 0)
		k.tube(2, pts, 0.02, 5, Color("3c2a1a"))
		k.blob(1, tip, Vector3(0.38, 0.26, 0.38), float(i) * 1.3 + v, 0.2, lo, hi, 5, 8)
	k.blob(1, Vector3(0, 1.45, 0), Vector3(0.5, 0.4, 0.5), 9.0 + v, 0.2, lo, hi, 5, 8)
	return k.build([ArtMats.paint(Color("a8553a"), 0.0, 0.7), ArtMats.get_mat("leaf"), ArtMats.get_mat("vertex_paint")])


static func _build_chandelier(_v: int) -> ArrayMesh:
	# Hangs from y=0 (ceiling) down to about -1.6. Brass rings, glowing bulbs, crystal drops.
	var k: MeshKit = MeshKit.new(3)
	k.tube(0, [Vector3(0, 0, 0), Vector3(0, -0.5, 0)], 0.02, 5)
	k.cyl(0, 0.12, 0.05, 10, Color.WHITE, Transform3D(Basis.IDENTITY, Vector3(0, -0.05, 0)))
	k.lathe(0, [Vector2(0, -0.7), Vector2(0.14, -0.75), Vector2(0.2, -0.95), Vector2(0.08, -1.1), Vector2(0.0, -1.15)], 10)
	for ring: int in 2:
		var R: float = 0.9 - ring * 0.35
		var y: float = -0.95 - ring * 0.12
		k.torus(0, R, 0.025, 28, 5, Color.WHITE, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, y, 0)))
		for i: int in 8 - ring * 2:
			var a: float = float(i) / (8 - ring * 2) * TAU
			var p: Vector3 = Vector3(cos(a) * R, y, sin(a) * R)
			k.cyl(0, 0.03, 0.12, 6, Color.WHITE, Transform3D(Basis.IDENTITY, p + Vector3(0, 0.0, 0)))
			k.blob(1, p + Vector3(0, 0.17, 0), Vector3(0.05, 0.08, 0.05), float(i), 0.0, Color.WHITE, Color.WHITE, 3, 6)
			k.lathe(2, [Vector2(0.0, y - 0.04), Vector2(0.035, y - 0.1), Vector2(0.02, y - 0.25), Vector2(0.0, y - 0.32)], 6, Color.WHITE, Transform3D(Basis.IDENTITY, Vector3(p.x, 0, p.z)))
	# spokes
	for i: int in 8:
		var a: float = float(i) / 8.0 * TAU
		k.tube(0, [Vector3(0, -0.95, 0), Vector3(cos(a) * 0.9, -0.95, sin(a) * 0.9)], 0.015, 4)
	return k.build([ArtMats.get_mat("brass"), ArtMats.get_mat("lamp_warm"), ArtMats.get_mat("glass")])


static func _build_museum_bench(_v: int) -> ArrayMesh:
	var k: MeshKit = MeshKit.new(3)
	k.box(0, Vector3(0, 0.4, 0), Vector3(2.0, 0.14, 0.7), 0.05)
	k.box(1, Vector3(0, 0.2, 0), Vector3(1.8, 0.36, 0.5), 0.04)
	for sx: float in [-0.85, 0.85]:
		k.box(2, Vector3(sx, 0.2, 0), Vector3(0.06, 0.38, 0.6), 0.02)
	return k.build([ArtMats.get_mat("velvet"), ArtMats.get_mat("marble_black"), ArtMats.get_mat("brass")])


static func _build_display_case(_v: int) -> ArrayMesh:
	# 1.2 x 1.2 base 0.9 high, glass hood 0.9 high, glowing pad inside.
	var k: MeshKit = MeshKit.new(4)
	k.box(0, Vector3(0, 0.45, 0), Vector3(1.2, 0.9, 1.2), 0.03)
	k.box(3, Vector3(0, 0.93, 0), Vector3(1.28, 0.06, 1.28), 0.02)
	k.box(2, Vector3(0, 0.97, 0), Vector3(0.9, 0.03, 0.9), 0.01)
	# little exhibits
	k.cyl(3, 0.08, 0.28, 10, Color.WHITE, Transform3D(Basis.IDENTITY, Vector3(-0.2, 0.99, 0.1)), 0.02)
	k.blob(3, Vector3(0.2, 1.1, -0.1), Vector3(0.14, 0.12, 0.14), 2.0, 0.1, Color.WHITE, Color.WHITE, 5, 8)
	k.box(1, Vector3(0, 1.43, 0), Vector3(1.16, 0.88, 1.16), 0.02)
	return k.build([ArtMats.get_mat("marble_black"), ArtMats.get_mat("glass"), ArtMats.get_mat("lamp_warm"), ArtMats.get_mat("brass")])


static func _build_vault_ring(_v: int) -> ArrayMesh:
	# A steel wheel + bolt ring to stand on a vault door, facing +Z, radius ~1.6, origin at the centre.
	var k: MeshKit = MeshKit.new(2)
	k.torus(0, 1.5, 0.12, 40, 10)
	k.torus(0, 1.1, 0.06, 32, 6)
	k.cyl(0, 0.35, 0.2, 16, Color.WHITE, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0, 0.0)), 0.04)
	for i: int in 3:
		var a: float = float(i) / 3.0 * PI
		k.box(0, Vector3.ZERO, Vector3(2.2, 0.1, 0.08), 0.02, Color.WHITE, Transform3D(Basis(Vector3.BACK, a), Vector3(0, 0, 0.04)))
	for i: int in 12:
		var a: float = float(i) / 12.0 * TAU
		k.cyl(1, 0.07, 0.1, 8, Color.WHITE, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(cos(a) * 1.5, sin(a) * 1.5, 0.1)))
	return k.build([ArtMats.get_mat("steel"), ArtMats.get_mat("brass")])
