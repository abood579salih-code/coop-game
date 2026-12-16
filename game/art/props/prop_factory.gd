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
	var m: ArrayMesh = EnvAssets.mesh("%s_%d" % [kind, variant])
	if m == null:
		m = EnvAssets.mesh(kind)
	if m != null: # a delivered glb wins over the procedural stand-in
		_cache[key] = m
		return m
	match kind:
		"streetlamp": m = _build_streetlamp(variant)
		"bench": m = _build_bench(variant)
		"trash_bin": m = _build_trash_bin(variant)
		"hydrant": m = _build_hydrant(variant)
		"bollard": m = _build_bollard(variant)
		"cone": m = _build_cone(variant)
		"tree": m = _build_tree(variant)
		"car": m = _build_car(variant)
		"laundry_van": m = _build_laundry_van(variant)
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
		"phone_booth": m = BoothProps.build(variant)
		_:
			m = PropSet.build(kind, variant)
			if m == null:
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
	# fluted cast base with collar, bolts, tapered pole with a ring band, bracket arm and a domed cobra head
	k.lathe(0, [Vector2(0, 0), Vector2(0.24, 0), Vector2(0.24, 0.05), Vector2(0.2, 0.09), Vector2(0.16, 0.3), Vector2(0.15, 0.5), Vector2(0.19, 0.54), Vector2(0.19, 0.6), Vector2(0.12, 0.66), Vector2(0.095, 0.72)], 16, dark, Transform3D.IDENTITY, true)
	for bi: int in 4:
		var ba: float = TAU * float(bi) / 4.0 + 0.4
		k.cyl(0, 0.022, 0.035, 6, dark, Transform3D(Basis.IDENTITY, Vector3(cos(ba) * 0.2, 0.05, sin(ba) * 0.2)))
	k.lathe(0, [Vector2(0.095, 0.72), Vector2(0.078, 1.6), Vector2(0.07, 3.2), Vector2(0.062, 5.55)], 12, dark, Transform3D.IDENTITY, true)
	k.lathe(0, [Vector2(0.075, 1.28), Vector2(0.095, 1.3), Vector2(0.095, 1.36), Vector2(0.075, 1.38)], 12, dark, Transform3D.IDENTITY, true)
	k.lathe(0, [Vector2(0.06, 5.5), Vector2(0.1, 5.54), Vector2(0.1, 5.68), Vector2(0.065, 5.74), Vector2(0.0, 5.76)], 12, dark, Transform3D.IDENTITY, true)
	var pts: Array = []
	for i: int in 11:
		var t: float = float(i) / 10.0
		pts.append(Vector3(1.4 * t, 5.62 + 0.38 * sin(t * PI * 0.5) - 0.07 * t * t, 0))
	k.tube(0, pts, 0.05, 8, dark)
	# curved brace under the arm
	var br: Array = []
	for i: int in 7:
		var t2: float = float(i) / 6.0
		br.append(Vector3(0.05 + 0.75 * t2, 5.15 + 0.5 * t2 * t2 * t2 + 0.15 * t2, 0))
	k.tube(0, br, 0.022, 6, dark)
	# head: tapered housing, rounded cap, rim, glowing lens, visor
	k.box(0, Vector3(1.5, 5.86, 0), Vector3(1.0, 0.13, 0.36), 0.05)
	k.lathe(0, [Vector2(0.0, 0.0), Vector2(0.17, 0.0), Vector2(0.16, 0.07), Vector2(0.08, 0.12), Vector2(0.0, 0.13)], 10, dark, Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(1.0, 5.86, 0)), true)
	k.lathe(0, [Vector2(0.0, 0.0), Vector2(0.17, 0.0), Vector2(0.16, 0.07), Vector2(0.08, 0.12), Vector2(0.0, 0.13)], 10, dark, Transform3D(Basis(Vector3.BACK, -PI * 0.5), Vector3(2.0, 5.86, 0)), true)
	k.box(0, Vector3(1.5, 5.74, 0), Vector3(0.94, 0.07, 0.4), 0.025)
	k.box(0, Vector3(1.5, 5.675, 0), Vector3(0.98, 0.025, 0.44), 0.01)
	k.box(1, Vector3(1.5, 5.652, 0), Vector3(0.84, 0.03, 0.3), 0.008)
	k.box(0, Vector3(1.5, 5.97, 0), Vector3(0.5, 0.04, 0.2), 0.015)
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
	# ribbed steel drum on a foot ring, rolled rim, domed lid with a handle, two straps, vent slots
	k.lathe(0, [Vector2(0, 0.04), Vector2(0.26, 0.04), Vector2(0.285, 0.08), Vector2(0.3, 0.12), Vector2(0.305, 0.3), Vector2(0.325, 0.32), Vector2(0.305, 0.34),
		Vector2(0.31, 0.55), Vector2(0.33, 0.57), Vector2(0.31, 0.59), Vector2(0.325, 0.8), Vector2(0.345, 0.86), Vector2(0.35, 0.9)], 18, Color.WHITE, Transform3D.IDENTITY, true)
	k.lathe(0, [Vector2(0.35, 0.9), Vector2(0.375, 0.91), Vector2(0.385, 0.94), Vector2(0.37, 0.98), Vector2(0.3, 1.02), Vector2(0.18, 1.06), Vector2(0.07, 1.08), Vector2(0.0, 1.085)], 18, Color.WHITE, Transform3D.IDENTITY, true)
	k.torus(1, 0.075, 0.016, 12, 5, Color.WHITE, Transform3D(Basis.IDENTITY, Vector3(0, 1.09, 0)))
	k.cyl(1, 0.345, 0.04, 18, Color.WHITE, Transform3D(Basis.IDENTITY, Vector3(0, 0.44, 0)), 0.012)
	k.cyl(1, 0.325, 0.04, 18, Color.WHITE, Transform3D(Basis.IDENTITY, Vector3(0, 0.74, 0)), 0.012)
	k.cyl(1, 0.3, 0.05, 18, Color.WHITE, Transform3D(Basis.IDENTITY, Vector3(0, 0.1, 0)), 0.012)
	for vi: int in 6:
		var va: float = TAU * float(vi) / 6.0
		k.box(1, Vector3(cos(va) * 0.35, 0.82, sin(va) * 0.35), Vector3(0.03, 0.1, 0.03), 0.006, Color.WHITE, Transform3D(Basis(Vector3.UP, -va), Vector3.ZERO))
	return k.build([ArtMats.paint(Color("2f4a3c"), 0.5, 0.4), ArtMats.get_mat("chrome")])


static func _build_hydrant(_v: int) -> ArrayMesh:
	var k: MeshKit = MeshKit.new(2)
	# fluted-looking cast barrel: base flange with bolts, neck rings, dome bonnet with a pentagon nut; three nozzles with caps and chains
	k.lathe(0, [Vector2(0, 0), Vector2(0.17, 0), Vector2(0.19, 0.03), Vector2(0.19, 0.07), Vector2(0.14, 0.11), Vector2(0.125, 0.14), Vector2(0.12, 0.5), Vector2(0.135, 0.52), Vector2(0.15, 0.55),
		Vector2(0.15, 0.6), Vector2(0.125, 0.63), Vector2(0.115, 0.66), Vector2(0.14, 0.68), Vector2(0.14, 0.7), Vector2(0.11, 0.73), Vector2(0.08, 0.78), Vector2(0.03, 0.82), Vector2(0.0, 0.83)], 16, Color.WHITE, Transform3D.IDENTITY, true)
	for bi: int in 6:
		var ba: float = TAU * float(bi) / 6.0
		k.cyl(1, 0.018, 0.025, 6, Color.WHITE, Transform3D(Basis.IDENTITY, Vector3(cos(ba) * 0.165, 0.07, sin(ba) * 0.165)))
	k.cyl(1, 0.05, 0.05, 5, Color.WHITE, Transform3D(Basis.IDENTITY, Vector3(0, 0.82, 0)))
	for sx: float in [-1.0, 1.0]: # side nozzles along X with a collar, cap and chain
		var rot: Basis = Basis(Vector3.BACK, -PI * 0.5 * sx)
		k.cyl(0, 0.075, 0.2, 12, Color.WHITE, Transform3D(rot, Vector3(0.1 * sx, 0.4, 0)), 0.01)
		k.cyl(0, 0.09, 0.03, 12, Color.WHITE, Transform3D(rot, Vector3(0.26 * sx, 0.4, 0)), 0.008)
		k.cyl(1, 0.082, 0.05, 12, Color.WHITE, Transform3D(rot, Vector3(0.285 * sx, 0.4, 0)), 0.012)
		k.box(1, Vector3(0.335 * sx, 0.4, 0), Vector3(0.025, 0.03, 0.03), 0.006)
		var ch: Array = []
		for ci: int in 6:
			var ct: float = float(ci) / 5.0
			ch.append(Vector3(0.14 * sx + 0.01 * sx * ct, 0.5 - 0.13 * sin(ct * PI) - 0.03 * ct, 0.075 + 0.0 * ct))
		k.tube(1, ch, 0.006, 4)
	var rotz: Basis = Basis(Vector3.RIGHT, PI * 0.5) # pumper nozzle towards +Z
	k.cyl(0, 0.1, 0.18, 14, Color.WHITE, Transform3D(rotz, Vector3(0, 0.34, 0.08)), 0.012)
	k.cyl(0, 0.115, 0.03, 14, Color.WHITE, Transform3D(rotz, Vector3(0, 0.34, 0.24)), 0.008)
	k.cyl(1, 0.105, 0.05, 14, Color.WHITE, Transform3D(rotz, Vector3(0, 0.34, 0.265)), 0.014)
	return k.build([ArtMats.paint(Color("c3262e"), 0.3, 0.4), ArtMats.get_mat("brass")])


static func _build_bollard(_v: int) -> ArrayMesh:
	var k: MeshKit = MeshKit.new(2)
	# cast bollard: flanged foot with bolts, tapered shaft, collar grooves, domed cap with a seam, two reflective bands
	k.lathe(0, [Vector2(0, 0), Vector2(0.15, 0), Vector2(0.16, 0.03), Vector2(0.15, 0.06), Vector2(0.12, 0.1), Vector2(0.11, 0.2), Vector2(0.105, 0.8), Vector2(0.12, 0.83), Vector2(0.135, 0.85),
		Vector2(0.135, 0.89), Vector2(0.12, 0.91), Vector2(0.115, 0.93), Vector2(0.105, 0.95), Vector2(0.075, 0.99), Vector2(0.035, 1.02), Vector2(0.0, 1.025)], 16, Color.WHITE, Transform3D.IDENTITY, true)
	for bi: int in 4:
		var ba: float = TAU * float(bi) / 4.0 + PI * 0.25
		k.cyl(0, 0.016, 0.022, 6, Color.WHITE, Transform3D(Basis.IDENTITY, Vector3(cos(ba) * 0.135, 0.05, sin(ba) * 0.135)))
	k.cyl(1, 0.112, 0.05, 16, Color.WHITE, Transform3D(Basis.IDENTITY, Vector3(0, 0.62, 0)), 0.01)
	k.cyl(1, 0.109, 0.035, 16, Color.WHITE, Transform3D(Basis.IDENTITY, Vector3(0, 0.45, 0)), 0.008)
	return k.build([ArtMats.paint(Color("232938"), 0.6, 0.4), ArtMats.get_mat("brass")])


static func _build_cone(_v: int) -> ArrayMesh:
	var k: MeshKit = MeshKit.new(3)
	k.box(2, Vector3(0, 0.02, 0), Vector3(0.42, 0.04, 0.42), 0.015)
	k.lathe(0, [Vector2(0.17, 0.04), Vector2(0.15, 0.2), Vector2(0.1, 0.45), Vector2(0.035, 0.62), Vector2(0.0, 0.64)], 12)
	k.lathe(1, [Vector2(0.152, 0.22), Vector2(0.172, 0.22), Vector2(0.14, 0.37), Vector2(0.123, 0.37)], 12)
	return k.build([ArtMats.paint(Color("f0620c"), 0.0, 0.5), ArtMats.paint(Color("e8ecf0"), 0.0, 0.4), ArtMats.paint(Color("f0620c"), 0.0, 0.6)])


static func _build_tree(v: int) -> ArrayMesh:
	# Street tree: dark tapered trunk with limbs, crown of foliage cards in clumps (smoothed spherical normals, wind in the
	# shader). v 0 = deep green, v 1 = rust-coloured plane tree.
	var k: MeshKit = MeshKit.new(2)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 311 + v * 17
	# trunk: flared root collar, slight bark ridges via a bumpy profile, tapering into the crown; buttress roots
	k.lathe(0, [Vector2(0, 0), Vector2(0.4, 0), Vector2(0.34, 0.1), Vector2(0.255, 0.3), Vector2(0.215, 0.55), Vector2(0.2, 0.9), Vector2(0.185, 1.4), Vector2(0.165, 1.9), Vector2(0.15, 2.4),
		Vector2(0.13, 2.9), Vector2(0.11, 3.3), Vector2(0.0, 3.45)], 12)
	for ri: int in 5:
		var ra: float = TAU * float(ri) / 5.0 + rng.randf() * 0.5
		var rd: Vector3 = Vector3(cos(ra), 0, sin(ra))
		k.limb(0, rd * 0.12 + Vector3(0, 0.55, 0), rd * (0.55 + rng.randf() * 0.2) + Vector3(0, 0.02, 0), 0.07, 0.03, 6)
	var lo: Color = Color(0.02, 0.07, 0.03)
	var hi: Color = Color(0.17, 0.38, 0.08)
	if v == 1:
		lo = Color(0.06, 0.018, 0.012)
		hi = Color(0.40, 0.15, 0.03)
	var crown: Vector3 = Vector3(0, 4.5, 0)
	var clumps: Array = [
		[Vector3(0.0, 4.7, 0.0), 1.5], [Vector3(-1.25, 3.9, 0.5), 1.1], [Vector3(1.25, 4.0, -0.4), 1.15],
		[Vector3(0.2, 5.8, 0.2), 1.0], [Vector3(-0.7, 5.0, -1.05), 0.95], [Vector3(0.8, 5.0, 1.05), 0.95], [Vector3(0.0, 3.5, 0.0), 0.8]]
	for cl: Array in clumps:
		var cc: Vector3 = cl[0]
		var r: float = cl[1]
		var base: Vector3 = Vector3(0, 2.4 + rng.randf() * 0.5, 0)
		var tip: Vector3 = cc - Vector3(0, r * 0.4, 0)
		var mid: Vector3 = base.lerp(tip, 0.55) + Vector3(rng.randf_range(-0.12, 0.12), 0.08, rng.randf_range(-0.12, 0.12))
		k.limb(0, base, mid, 0.085, 0.055, 7)
		k.limb(0, mid, tip, 0.055, 0.022, 6)
		for bi: int in 2: # twigs fanning into the clump
			var bd: Vector3 = Vector3(rng.randfn(), rng.randf_range(0.1, 0.8), rng.randfn()).normalized()
			k.limb(0, mid, tip + bd * r * 0.55, 0.03, 0.012, 5)
		_leaf_clump(k, 1, cc, r, int(15.0 * r * r) + 12, crown, 2.2, lo, hi, rng, 1.2, 2.5, 3.5)
		_leaf_clump(k, 1, cc, r * 1.12, int(6.0 * r * r) + 4, crown, 2.2, lo, hi, rng, 0.62, 2.5, 3.5) # small outer leaf cards: broken-up silhouette
	return k.build([ArtMats.get_mat("bark"), ArtMats.get_mat("foliage")])


## A clump of foliage cards round `cc` (radius r): spherical smoothed normals relative to `crown`, darker towards the
## inside, wind weight rising with height (`y0`, `span`).
static func _leaf_clump(k: MeshKit, slot: int, cc: Vector3, r: float, n: int, crown: Vector3, crown_r: float, lo: Color, hi: Color,
		rng: RandomNumberGenerator, card_size: float, y0: float, span: float) -> void:
	for i: int in n:
		var dir: Vector3 = Vector3(rng.randfn(), rng.randfn() * 0.8, rng.randfn()).normalized()
		var pos: Vector3 = cc + dir * r * (0.45 + 0.55 * rng.randf())
		var smooth_n: Vector3 = ((pos - crown).normalized() * 0.65 + dir * 0.35 + Vector3(0, 0.25, 0)).normalized()
		var cn: Vector3 = (dir + Vector3(0, 0.35, 0)).normalized()
		var rt: Vector3 = cn.cross(Vector3.UP)
		if rt.length() < 0.1:
			rt = Vector3.RIGHT
		rt = rt.normalized()
		var up: Vector3 = rt.cross(cn).normalized()
		var roll: float = rng.randf() * TAU
		var rr: Vector3 = rt * cos(roll) + up * sin(roll)
		var uu: Vector3 = -rt * sin(roll) + up * cos(roll)
		var t: float = clampf(0.45 + 0.5 * smooth_n.y + rng.randf_range(-0.2, 0.2), 0.0, 1.0)
		var inner: float = clampf((pos - crown).length() / crown_r, 0.0, 1.0)
		var col: Color = lo.lerp(hi, t * (0.3 + 0.7 * inner)) * rng.randf_range(0.8, 1.25)
		var sz: float = card_size * rng.randf_range(0.8, 1.12)
		k.card(slot, pos, rr, uu, sz, sz, smooth_n, col, clampf((pos.y - y0) / span, 0.1, 1.0))


static func _build_car(v: int) -> ArrayMesh:
	# v: 0..5 sedan in CAR_COLORS[v]; 10..15 van/SUV in CAR_COLORS[v-10]. Forward is +X, length along X. Lofted bodies (VehicleKit).
	var van: bool = v >= 10
	var idx: int = (v - 10 if van else v) % CAR_COLORS.size()
	return VehicleKit.build_car(VehicleKit.CAR_SUV if van else VehicleKit.CAR_SEDAN, CAR_COLORS[idx], idx % 2 == 1)


static func _build_laundry_van(v: int) -> ArrayMesh:
	# The gameplay LaundryVan box (5 x 2.6 x 2.4, origin at its feet-centre): a box van, cab towards +X. The box keeps the collision.
	return VehicleKit.build_box_van(v)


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
	k.pane(1, Vector3(-w * 0.12, 1.45, 0.075), Vector3.RIGHT, Vector3.BACK, w * 0.5, 1.9, float(v % 97) * 0.01 + 0.011)
	k.box(3, Vector3(w * 0.26, 1.45, 0.06), Vector3(w * 0.2, 1.9, 0.02), 0.0)
	k.box(0, Vector3(w * 0.1, 1.2, 0.07), Vector3(0.06, 2.4, 0.04), 0.01)
	var stripes: int = maxi(4, int(w * 0.9))
	for i: int in stripes:
		var sw: float = w * 0.9 / stripes
		var x: float = -w * 0.45 + sw * (i + 0.5)
		k.box(2, Vector3(x, 3.05, 0.55), Vector3(sw * 0.98, 0.06, 1.2), 0.01, Color.WHITE, Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-14.0)), Vector3.ZERO) if i % 2 == 0 else Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-14.0)), Vector3.ZERO))
	return k.build([ArtMats.get_mat("painted_dark"), ArtMats.get_mat("window_shop"), ArtMats.paint(Color("7a1c2a"), 0.0, 0.8), ArtMats.get_mat("window_dark")])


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
	var fw: float = 0.13
	# deep gilded frame: wide outer moulding, a stepped inner lip and a thin sight edge (shadow lines on every side)
	k.box(0, Vector3(0, h * 0.5 + fw * 0.5, 0.0), Vector3(w + fw * 2, fw, 0.075), 0.02)
	k.box(0, Vector3(0, -h * 0.5 - fw * 0.5, 0.0), Vector3(w + fw * 2, fw, 0.075), 0.02)
	k.box(0, Vector3(-w * 0.5 - fw * 0.5, 0, 0.0), Vector3(fw, h, 0.075), 0.02)
	k.box(0, Vector3(w * 0.5 + fw * 0.5, 0, 0.0), Vector3(fw, h, 0.075), 0.02)
	k.box(0, Vector3(0, h * 0.5 + fw * 0.5, 0.0), Vector3(w + fw * 1.2, fw * 0.5, 0.11), 0.02)
	k.box(0, Vector3(0, -h * 0.5 - fw * 0.5, 0.0), Vector3(w + fw * 1.2, fw * 0.5, 0.11), 0.02)
	k.box(0, Vector3(-w * 0.5 - fw * 0.5, 0, 0.0), Vector3(fw * 0.5, h + fw * 0.2, 0.11), 0.02)
	k.box(0, Vector3(w * 0.5 + fw * 0.5, 0, 0.0), Vector3(fw * 0.5, h + fw * 0.2, 0.11), 0.02)
	k.box(0, Vector3(0, h * 0.5 + 0.015, 0.0), Vector3(w + 0.04, 0.03, 0.05), 0.0)
	k.box(0, Vector3(0, -h * 0.5 - 0.015, 0.0), Vector3(w + 0.04, 0.03, 0.05), 0.0)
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
	# The Collector in triumph: 10.5 m figure on a tiered plinth (marble, brass crown and belt). Fits the atrium statue's
	# collision boxes (plinth 6 x 1.5 m, body y 1.5..7.5, head 7.5..9.5, crown 9.5..10.5, raised arms at x = +-2.2).
	# The gallery and lair statues bake the same mesh at 26%. Faces +Z.
	var k: MeshKit = MeshKit.new(3) # 0 marble white, 1 marble black, 2 brass
	var X: Basis = Basis.IDENTITY
	# plinth: three tiers and a plaque
	k.box(1, Vector3(0, 0.2, 0), Vector3(6.0, 0.4, 6.0), 0.08)
	k.box(1, Vector3(0, 0.8, 0), Vector3(5.3, 0.8, 5.3), 0.05)
	k.box(1, Vector3(0, 1.36, 0), Vector3(5.8, 0.28, 5.8), 0.07)
	k.box(2, Vector3(0, 0.85, 2.66), Vector3(2.0, 0.55, 0.06), 0.02)
	k.box(2, Vector3(0, 1.52, 0), Vector3(5.9, 0.05, 5.9), 0.01)
	var y0: float = 1.5
	# boots and legs
	for sx: float in [-0.55, 0.55]:
		k.blob(0, Vector3(sx, y0 + 0.2, 0.25), Vector3(0.5, 0.22, 0.8), 1.0 + sx, 0.03, Color.WHITE, Color.WHITE, 6, 10)
		k.limb(0, Vector3(sx, y0 + 0.35, 0.0), Vector3(sx * 0.9, y0 + 2.9, 0.0), 0.46, 0.4, 10)
	# kilt with pleats, belt, buckle
	var kilt: Array = [Vector2(0.0, y0 + 1.55), Vector2(1.35, y0 + 1.6), Vector2(1.45, y0 + 1.95), Vector2(1.3, y0 + 2.5), Vector2(1.08, y0 + 3.05), Vector2(0.0, y0 + 3.1)]
	k.lathe(0, kilt, 20, Color.WHITE, Transform3D(Basis.from_scale(Vector3(1.0, 1.0, 0.72)), Vector3.ZERO))
	for i: int in 12:
		var a: float = float(i) / 12.0 * TAU
		k.limb(0, Vector3(cos(a) * 1.0, y0 + 1.6, sin(a) * 0.72), Vector3(cos(a) * 1.16, y0 + 2.8, sin(a) * 0.83), 0.07, 0.05, 5)
	k.cyl(2, 1.12, 0.3, 20, Color.WHITE, Transform3D(Basis.from_scale(Vector3(1.0, 1.0, 0.72)), Vector3(0, y0 + 3.0, 0)), 0.05)
	k.box(2, Vector3(0, y0 + 3.15, 0.84), Vector3(0.55, 0.45, 0.14), 0.04)
	# torso: breastplate lathe (broad chest, tapering waist), pecs, collar
	var torso: Array = [Vector2(0.0, y0 + 3.2), Vector2(1.0, y0 + 3.25), Vector2(1.08, y0 + 3.9), Vector2(1.3, y0 + 4.8), Vector2(1.5, y0 + 5.35), Vector2(1.3, y0 + 5.8), Vector2(0.6, y0 + 6.0), Vector2(0.0, y0 + 6.05)]
	k.lathe(0, torso, 22, Color.WHITE, Transform3D(Basis.from_scale(Vector3(1.0, 1.0, 0.68)), Vector3.ZERO))
	for sx: float in [-0.55, 0.55]:
		k.blob(0, Vector3(sx, y0 + 4.8, 0.62), Vector3(0.62, 0.45, 0.4), 2.0 + sx, 0.03, Color.WHITE, Color.WHITE, 7, 12)
	for r: int in 3: # abdominal rows
		for sx: float in [-0.27, 0.27]:
			k.blob(0, Vector3(sx, y0 + 3.7 + r * 0.33, 0.7), Vector3(0.24, 0.15, 0.14), float(r) + sx * 5.0, 0.02, Color.WHITE, Color.WHITE, 5, 8)
	k.cyl(0, 0.34, 0.5, 12, Color.WHITE, Transform3D(Basis.IDENTITY, Vector3(0, y0 + 5.85, 0)), 0.04)
	k.torus(2, 0.55, 0.07, 22, 6, Color.WHITE, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, y0 + 5.65, 0.05)))
	# shoulders, arms raised in triumph: upper arm out, forearm up, fists
	for sx: float in [-1.0, 1.0]:
		k.blob(0, Vector3(sx * 1.5, y0 + 5.4, 0.0), Vector3(0.62, 0.55, 0.6), 4.0 + sx, 0.03, Color.WHITE, Color.WHITE, 7, 12)
		k.limb(0, Vector3(sx * 1.55, y0 + 5.4, 0.0), Vector3(sx * 2.2, y0 + 6.0, 0.1), 0.4, 0.31, 10)
		k.blob(0, Vector3(sx * 1.9, y0 + 5.75, 0.12), Vector3(0.38, 0.34, 0.36), 5.0 + sx, 0.03, Color.WHITE, Color.WHITE, 6, 10)
		k.limb(0, Vector3(sx * 2.2, y0 + 6.0, 0.1), Vector3(sx * 2.2, y0 + 7.65, 0.05), 0.31, 0.27, 10)
		k.torus(2, 0.3, 0.05, 14, 5, Color.WHITE, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(sx * 2.2, y0 + 6.55, 0.08)))
		k.blob(0, Vector3(sx * 2.2, y0 + 7.95, 0.05), Vector3(0.36, 0.34, 0.34), 6.0 + sx, 0.04, Color.WHITE, Color.WHITE, 6, 10)
	# head: skull, jaw, brow, nose, ears, swept hair; crown
	var hc: Vector3 = Vector3(0, y0 + 7.1, 0)
	k.blob(0, hc + Vector3(0, 0.05, -0.05), Vector3(0.74, 0.88, 0.8), 7.0, 0.015, Color.WHITE, Color.WHITE, 9, 16)
	k.blob(0, hc + Vector3(0, -0.52, 0.22), Vector3(0.58, 0.4, 0.5), 8.0, 0.015, Color.WHITE, Color.WHITE, 7, 12)
	k.blob(0, hc + Vector3(0, -0.8, 0.5), Vector3(0.22, 0.18, 0.2), 9.0, 0.01, Color.WHITE, Color.WHITE, 5, 8)
	k.limb(0, hc + Vector3(-0.42, 0.28, 0.6), hc + Vector3(0.42, 0.28, 0.6), 0.11, 0.11, 8)
	k.limb(0, hc + Vector3(0, 0.22, 0.66), hc + Vector3(0, -0.28, 0.92), 0.1, 0.09, 7)
	k.limb(0, hc + Vector3(-0.2, -0.5, 0.72), hc + Vector3(0.22, -0.46, 0.72), 0.045, 0.045, 5)
	for sx: float in [-1.0, 1.0]:
		k.blob(0, hc + Vector3(sx * 0.74, 0.0, -0.05), Vector3(0.1, 0.22, 0.14), 10.0 + sx, 0.01, Color.WHITE, Color.WHITE, 5, 8)
		k.blob(0, hc + Vector3(sx * 0.24, 0.12, 0.7), Vector3(0.14, 0.1, 0.1), 11.0 + sx, 0.01, Color.WHITE, Color.WHITE, 4, 7)
	for i: int in 5:
		k.blob(0, hc + Vector3((float(i) - 2.0) * 0.25, 0.62, 0.0), Vector3(0.28, 0.2, 0.5), 12.0 + i, 0.04, Color.WHITE, Color.WHITE, 5, 8)
	k.blob(0, hc + Vector3(0, 0.38, -0.5), Vector3(0.8, 0.55, 0.45), 13.0, 0.03, Color.WHITE, Color.WHITE, 6, 12)
	var cr: Array = [Vector2(0.8, y0 + 7.95), Vector2(0.95, y0 + 8.0), Vector2(1.0, y0 + 8.4), Vector2(0.9, y0 + 8.5), Vector2(0.78, y0 + 8.45)]
	k.lathe(2, cr, 20)
	for i: int in 9:
		var a: float = float(i) / 9.0 * TAU
		var base: Vector3 = Vector3(cos(a) * 0.95, y0 + 8.35, sin(a) * 0.95)
		var ht: float = 0.55 + 0.25 * float(i % 2)
		k.limb(2, base, base + Vector3(cos(a) * 0.1, ht, sin(a) * 0.1), 0.15, 0.03, 6)
		k.blob(2, base + Vector3(cos(a) * 0.1, ht + 0.04, sin(a) * 0.1), Vector3(0.07, 0.07, 0.07), float(i), 0.0, Color.WHITE, Color.WHITE, 4, 6)
	# cape: folded sheet behind the shoulders, both faces
	var gw: int = 12
	var gh: int = 14
	var grid: Array = []
	for j: int in gh + 1:
		var v: float = float(j) / gh
		var row: Array = []
		for i: int in gw + 1:
			var u: float = float(i) / gw - 0.5
			var wd: float = lerpf(2.7, 4.3, v)
			var fold: float = 0.16 * sin(u * 13.0 + v * 2.5) * (0.25 + v)
			row.append(Vector3(u * wd, y0 + 5.7 - v * 4.9 + 0.12 * absf(u) * v, -0.75 - 0.95 * pow(v, 1.3) + fold))
		grid.append(row)
	for j: int in gh:
		for i: int in gw:
			var a: Vector3 = grid[j][i]
			var b: Vector3 = grid[j][i + 1]
			var c: Vector3 = grid[j + 1][i + 1]
			var d: Vector3 = grid[j + 1][i]
			var nn: Vector3 = (b - a).cross(d - a).normalized()
			if nn.z > 0.0:
				nn = -nn
			for side: float in [1.0, -1.0]:
				k.tri_n(0, a, b, c, nn * side, nn * side, nn * side, Color.WHITE, Color.WHITE, Color.WHITE)
				k.tri_n(0, a, c, d, nn * side, nn * side, nn * side, Color.WHITE, Color.WHITE, Color.WHITE)
	k.torus(2, 0.4, 0.06, 18, 5, Color.WHITE, Transform3D(Basis.IDENTITY, Vector3(0, y0 + 5.6, -0.62)))
	X = Basis.IDENTITY
	return k.build([ArtMats.get_mat("marble_white"), ArtMats.get_mat("marble_black"), ArtMats.get_mat("brass")])


static func _build_potted_plant(v: int) -> ArrayMesh:
	var k: MeshKit = MeshKit.new(3)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 29 + v
	k.lathe(0, [Vector2(0, 0), Vector2(0.2, 0), Vector2(0.3, 0.55), Vector2(0.34, 0.62), Vector2(0.3, 0.64), Vector2(0.0, 0.58)], 14)
	var lo: Color = Color(0.015, 0.07, 0.03)
	var hi: Color = Color(0.09, 0.24, 0.07)
	var top: Vector3 = Vector3(0, 1.4, 0)
	for i: int in 7:
		var a: float = float(i) / 7.0 * TAU + v
		var lean: float = 0.35 + 0.1 * float(i % 3)
		var base: Vector3 = Vector3(0, 0.55, 0)
		var tip: Vector3 = base + Vector3(cos(a) * lean * 1.2, 0.9 + 0.35 * (i % 3), sin(a) * lean * 1.2)
		k.limb(2, base, tip, 0.028, 0.014, 5, Color("3c2a1a"))
		_leaf_clump(k, 1, tip, 0.3, 9, top, 1.0, lo, hi, rng, 0.62, 0.5, 1.6)
	_leaf_clump(k, 1, Vector3(0, 1.45, 0), 0.45, 16, top, 1.0, lo, hi, rng, 0.7, 0.5, 1.6)
	return k.build([ArtMats.paint(Color("a8553a"), 0.0, 0.7), ArtMats.get_mat("foliage"), ArtMats.get_mat("vertex_paint")])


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
