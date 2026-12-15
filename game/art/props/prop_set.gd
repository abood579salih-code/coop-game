class_name PropSet
extends RefCounted
## Procedural stand-ins for the museum and vault pieces that replaced gray-box primitives (pedestals, the prize, canister
## vials, switch and keypad housings, the reception desk). Same contract as PropFactory: origin at the feet (keypad: at the
## panel centre), Y up, metres, no collision. PropFactory.mesh() falls back here, and EnvAssets swaps in a glb by id first.

static func build(kind: String, variant: int) -> ArrayMesh:
	match kind:
		"pickup_pedestal": return _pickup_pedestal()
		"plinth_step": return _plinth_step()
		"prize_pedestal": return _prize_pedestal()
		"prize_gem": return _prize_gem()
		"power_vial": return _power_vial()
		"switch_stand": return _switch_stand()
		"keypad_panel": return _keypad_panel()
		"reception_desk": return _reception_desk(variant)
		"fire_escape_rail": return _fire_escape_rail(variant)
		"shelf_unit": return _shelf_unit(variant)
		"column": return _column(variant)
		"water_tower": return _water_tower(variant)
	return null


static func _m(n: String) -> Material:
	return ArtMats.get_mat(n)


## 1.2 x 1.0 x 1.2 marble pedestal (the gray-box pedestal's footprint): plinth, panelled shaft with brass inlay, collar, cap.
static func _pickup_pedestal() -> ArrayMesh:
	var k: MeshKit = MeshKit.new(2)
	k.box(0, Vector3(0, 0.07, 0), Vector3(1.2, 0.14, 1.2), 0.025)
	k.box(0, Vector3(0, 0.49, 0), Vector3(0.96, 0.7, 0.96), 0.03)
	for a: int in 4:
		var b: Basis = Basis(Vector3.UP, a * PI * 0.5)
		k.box(1, Vector3(0, 0.49, 0.485), Vector3(0.5, 0.46, 0.012), 0.004, Color.WHITE, Transform3D(b, Vector3.ZERO))
		k.box(1, Vector3(0, 0.49, 0.482), Vector3(0.58, 0.54, 0.006), 0.0, Color.WHITE, Transform3D(b, Vector3.ZERO))
	k.box(1, Vector3(0, 0.86, 0), Vector3(1.02, 0.03, 1.02), 0.008)
	k.box(0, Vector3(0, 0.935, 0), Vector3(1.2, 0.13, 1.2), 0.03)
	return k.build([_m("marble_black"), _m("brass")])


## 2.4 x 0.4 x 2.4 two-step plinth under the prize.
static func _plinth_step() -> ArrayMesh:
	var k: MeshKit = MeshKit.new(2)
	k.box(0, Vector3(0, 0.1, 0), Vector3(2.4, 0.2, 2.4), 0.04)
	k.box(0, Vector3(0, 0.3, 0), Vector3(2.0, 0.2, 2.0), 0.04)
	k.box(1, Vector3(0, 0.205, 0), Vector3(2.04, 0.012, 2.04), 0.004)
	k.box(1, Vector3(0, 0.399, 0), Vector3(2.0, 0.006, 2.0), 0.0)
	return k.build([_m("marble_black"), _m("brass")])


## 1.2 x 0.8 x 1.2 pedestal with a glass dome (1.2 m tall) standing on it: slot 2 glass.
static func _prize_pedestal() -> ArrayMesh:
	var k: MeshKit = MeshKit.new(3)
	k.box(0, Vector3(0, 0.06, 0), Vector3(1.2, 0.12, 1.2), 0.02)
	k.box(0, Vector3(0, 0.4, 0), Vector3(0.98, 0.56, 0.98), 0.03)
	k.box(1, Vector3(0, 0.68, 0), Vector3(1.02, 0.025, 1.02), 0.008)
	k.box(0, Vector3(0, 0.74, 0), Vector3(1.2, 0.12, 1.2), 0.025)
	# brass collar ring and bevelled glass dome
	var dome: Array = []
	var r: float = 0.46
	dome.append(Vector2(r + 0.02, 0.8))
	dome.append(Vector2(r + 0.02, 0.88))
	for i: int in 11:
		var a: float = float(i) / 10.0 * PI * 0.5
		dome.append(Vector2(cos(a) * r, 0.88 + sin(a) * 1.0))
	k.lathe(1, [Vector2(r + 0.05, 0.8), Vector2(r + 0.05, 0.86), Vector2(r, 0.89), Vector2(r - 0.03, 0.86), Vector2(r - 0.03, 0.8)], 24)
	k.lathe(2, dome, 24)
	return k.build([_m("marble_black"), _m("brass"), _m("glass")])


## The artefact under the dome: a faceted gold crown-jewel on a brass cradle. Origin at the gem centre.
static func _prize_gem() -> ArrayMesh:
	var k: MeshKit = MeshKit.new(2)
	var prof: Array = [Vector2(0.0, -0.42), Vector2(0.18, -0.2), Vector2(0.36, 0.0), Vector2(0.4, 0.08), Vector2(0.3, 0.2), Vector2(0.15, 0.3), Vector2(0.0, 0.32)]
	k.lathe(0, prof, 8, Color.WHITE, Transform3D.IDENTITY, false)
	k.lathe(1, [Vector2(0.0, -0.62), Vector2(0.3, -0.62), Vector2(0.34, -0.56), Vector2(0.12, -0.5), Vector2(0.07, -0.4), Vector2(0.0, -0.4)], 16)
	for a: int in 4:
		var ang: float = a * PI * 0.5 + PI * 0.25
		k.limb(1, Vector3(cos(ang) * 0.12, -0.46, sin(ang) * 0.12), Vector3(cos(ang) * 0.32, -0.12, sin(ang) * 0.32), 0.018, 0.012, 6)
	return k.build([_m("prize_gold"), _m("brass")])


## Glass vial with brass caps around the glowing power core (the original mesh stays as the core). Origin at the core centre.
static func _power_vial() -> ArrayMesh:
	var k: MeshKit = MeshKit.new(2)
	var h: float = 0.4
	k.lathe(0, [Vector2(0.29, -h), Vector2(0.3, -h + 0.03), Vector2(0.3, h - 0.03), Vector2(0.29, h)], 14)
	k.lathe(1, [Vector2(0.0, -h - 0.1), Vector2(0.34, -h - 0.1), Vector2(0.36, -h - 0.04), Vector2(0.31, -h + 0.0), Vector2(0.0, -h + 0.0)], 14)
	k.lathe(1, [Vector2(0.0, h), Vector2(0.31, h), Vector2(0.36, h + 0.04), Vector2(0.34, h + 0.1), Vector2(0.0, h + 0.1)], 14)
	k.lathe(1, [Vector2(0.0, h + 0.1), Vector2(0.08, h + 0.12), Vector2(0.0, h + 0.2)], 10)
	return k.build([_m("glass"), _m("brass")])


## Wall lever housing standing on the floor (origin at the foot): cast-iron box, brass plate with a slot, pull handle.
static func _switch_stand() -> ArrayMesh:
	var k: MeshKit = MeshKit.new(2)
	k.box(0, Vector3(0, 0.45, 0), Vector3(0.44, 0.9, 0.44), 0.035)
	k.box(0, Vector3(0, 0.03, 0), Vector3(0.56, 0.06, 0.56), 0.015)
	k.box(0, Vector3(0, 0.93, 0), Vector3(0.5, 0.07, 0.5), 0.02)
	for a: int in 4:
		var b: Basis = Basis(Vector3.UP, a * PI * 0.5)
		k.box(1, Vector3(0, 0.58, 0.222), Vector3(0.3, 0.4, 0.012), 0.004, Color.WHITE, Transform3D(b, Vector3.ZERO))
		k.box(0, Vector3(0, 0.6, 0.229), Vector3(0.05, 0.26, 0.012), 0.0, Color.WHITE, Transform3D(b, Vector3.ZERO))
	# handle: a short arm from the top plate, forward and up, with a brass ball
	k.limb(0, Vector3(0, 0.95, 0), Vector3(0.0, 1.22, 0.1), 0.026, 0.02, 8)
	k.lathe(1, [Vector2(0.0, -0.06), Vector2(0.05, -0.03), Vector2(0.06, 0.0), Vector2(0.05, 0.04), Vector2(0.0, 0.065)], 10, Color.WHITE, Transform3D(Basis.IDENTITY, Vector3(0, 1.265, 0.115)))
	return k.build([_m("painted_dark"), _m("brass")])


## Keypad plate for a wall (0.5 x 0.6 x 0.15, centred): dark housing, brass bezel, lit screen, 12 keys, both faces.
static func _keypad_panel() -> ArrayMesh:
	var k: MeshKit = MeshKit.new(3)
	k.box(0, Vector3.ZERO, Vector3(0.5, 0.6, 0.15), 0.025)
	for side: float in [1.0, -1.0]:
		var z: float = 0.077 * side
		k.box(1, Vector3(0, 0, z), Vector3(0.44, 0.54, 0.008), 0.004)
		k.box(2, Vector3(0, 0.19, z * 1.04), Vector3(0.3, 0.1, 0.006), 0.0)
		for r: int in 4:
			for c: int in 3:
				k.box(0, Vector3((c - 1) * 0.1, 0.07 - r * 0.085, z * 1.12), Vector3(0.075, 0.06, 0.012), 0.008)
	return k.build([_m("painted_dark"), _m("brass"), _m("light_strip_cool")])


## Reception desk 5 x 1.1 x 1.0 (long axis X), symmetric: panelled body, marble top, brass kick and foot rail.
static func _reception_desk(_v: int) -> ArrayMesh:
	var k: MeshKit = MeshKit.new(3)
	k.box(0, Vector3(0, 0.52, 0), Vector3(4.96, 0.96, 0.94), 0.02)
	k.box(2, Vector3(0, 0.05, 0), Vector3(4.98, 0.1, 0.96), 0.01)
	k.box(1, Vector3(0, 1.06, 0), Vector3(5.0, 0.08, 1.0), 0.025)
	for side: float in [1.0, -1.0]:
		var z: float = 0.475 * side
		for i: int in 8:
			var x: float = -2.1 + i * 0.6
			k.box(0, Vector3(x, 0.55, z), Vector3(0.5, 0.72, 0.03), 0.01)
			k.box(2, Vector3(x, 0.55, z + 0.016 * side), Vector3(0.54, 0.76, 0.004), 0.0)
	return k.build([_m("wood"), _m("marble_black"), _m("brass")])


## Fire-escape platform railing + balusters for a w x d landing (variant = w*10 + d, e.g. 22 = 2 x 2): origin at the floor.
static func _fire_escape_rail(v: int) -> ArrayMesh:
	var w: float = floorf(float(v) / 10.0)
	var d: float = float(v % 10)
	var k: MeshKit = MeshKit.new(1)
	var hw: float = w * 0.5
	var hd: float = d * 0.5
	for sx: float in [-1.0, 1.0]:
		k.box(0, Vector3(sx * hw, 0.5, 0), Vector3(0.05, 1.0, d), 0.01)
	for sz: float in [-1.0, 1.0]:
		k.box(0, Vector3(0, 0.5, sz * hd), Vector3(w, 1.0, 0.05), 0.01)
	var n: int = int(w / 0.14)
	for i: int in n + 1:
		var x: float = -hw + float(i) / n * w
		for sz: float in [-1.0, 1.0]:
			k.box(0, Vector3(x, 0.5, sz * hd), Vector3(0.02, 0.92, 0.02), 0.0)
	return k.build([_m("painted_dark")])


## Gift shop shelf unit 1 x 2 x 4 (long axis Z): wooden uprights, shelves and boxed goods.
static func _shelf_unit(_v: int) -> ArrayMesh:
	var k: MeshKit = MeshKit.new(3)
	k.box(0, Vector3(0, 1.0, -1.97), Vector3(0.96, 1.96, 0.06), 0.01)
	k.box(0, Vector3(0, 1.0, 1.97), Vector3(0.96, 1.96, 0.06), 0.01)
	k.box(0, Vector3(0, 1.0, 0), Vector3(0.04, 1.96, 3.9), 0.005)
	for i: int in 5:
		k.box(0, Vector3(0, 0.1 + i * 0.45, 0), Vector3(0.94, 0.04, 3.9), 0.008)
	var colors: Array[Color] = [Color("a8473a"), Color("2d5fa8"), Color("e0a21c"), Color("e8e3da"), Color("3f9c70")]
	for i: int in 4:
		for j: int in 11:
			var s: float = 0.28 + 0.1 * float((i * 7 + j * 3) % 3)
			for side: float in [-1.0, 1.0]:
				k.box(1, Vector3(side * 0.24, 0.16 + i * 0.45 + s * 0.5, -1.75 + j * 0.35), Vector3(0.3, s, 0.26), 0.012, colors[(i + j + int(side)) % colors.size()])
	return k.build([_m("wood"), _m("vertex_paint")])


## Free column 5.5 m tall (floor to the mezzanine soffit): square plinth, torus base, tapered shaft with 16 flutes (lathe
## with a fluted radius), Ionic-style capital with volutes and abacus. 0.62 m diameter at the base.
static func _column(_v: int) -> ArrayMesh:
	var k: MeshKit = MeshKit.new(2)
	var h: float = 5.5
	k.box(0, Vector3(0, 0.15, 0), Vector3(0.84, 0.3, 0.84), 0.03)
	k.lathe(0, [Vector2(0.0, 0.3), Vector2(0.38, 0.3), Vector2(0.4, 0.34), Vector2(0.38, 0.38), Vector2(0.33, 0.4), Vector2(0.31, 0.42)], 20)
	# fluted shaft: 16 flutes as alternating facets (flat-shaded lathe at 32 segments with an alternating radius is not possible,
	# so the flutes are thin dark grooves: boxes standing in the surface)
	k.lathe(0, [Vector2(0.31, 0.42), Vector2(0.295, 1.5), Vector2(0.27, 4.2), Vector2(0.255, h - 0.7)], 32)
	for i: int in 16:
		var a: float = float(i) / 16.0 * TAU
		var dir: Vector3 = Vector3(cos(a), 0, sin(a))
		var base_r: float = 0.285
		k.box(0, dir * (base_r - 0.008) + Vector3(0, 2.5, 0), Vector3(0.02, 4.0, 0.02), 0.0, Color(0.72, 0.7, 0.66, 1.0), Transform3D(Basis(Vector3.UP, -a), Vector3.ZERO))
	k.lathe(0, [Vector2(0.255, h - 0.7), Vector2(0.27, h - 0.66), Vector2(0.3, h - 0.62)], 20)
	# capital
	k.lathe(0, [Vector2(0.3, h - 0.62), Vector2(0.36, h - 0.55), Vector2(0.44, h - 0.45), Vector2(0.46, h - 0.38)], 20)
	for sx: float in [-1.0, 1.0]:
		for dz: float in [-1.0, 1.0]:
			k.torus(0, 0.075, 0.035, 14, 6, Color.WHITE, Transform3D(Basis(Vector3.RIGHT, PI * 0.5) * Basis(Vector3.FORWARD, 0.0), Vector3(sx * 0.4, h - 0.38, dz * 0.0)))
	k.box(0, Vector3(0, h - 0.18, 0), Vector3(0.9, 0.12, 0.9), 0.02)
	k.box(1, Vector3(0, h - 0.27, 0), Vector3(0.74, 0.04, 0.74), 0.01)
	return k.build([_m("limestone"), _m("brass")])


## Water tower for rooftops: tank on a steel frame with a conical cap, origin at the roof. About 3.2 m wide, 6 m tall.
static func _water_tower(_v: int) -> ArrayMesh:
	var k: MeshKit = MeshKit.new(3)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			k.limb(0, Vector3(sx * 1.3, 0, sz * 1.3), Vector3(sx * 1.1, 2.6, sz * 1.1), 0.07, 0.06, 6)
	for y: float in [0.8, 1.7]:
		for sx: float in [-1.0, 1.0]:
			k.box(0, Vector3(sx * 1.2, y, 0), Vector3(0.05, 0.05, 2.5), 0.0)
			k.box(0, Vector3(0, y, sx * 1.2), Vector3(2.5, 0.05, 0.05), 0.0)
	k.box(0, Vector3(0, 2.6, 0), Vector3(2.8, 0.14, 2.8), 0.03)
	k.cyl(1, 1.45, 2.4, 20, Color.WHITE, Transform3D(Basis.IDENTITY, Vector3(0, 2.68, 0)), 0.05)
	for y: float in [3.0, 3.6, 4.2, 4.8]:
		k.lathe(0, [Vector2(1.44, y), Vector2(1.5, y + 0.02), Vector2(1.5, y + 0.06), Vector2(1.44, y + 0.08)], 20)
	k.lathe(2, [Vector2(1.55, 5.08), Vector2(1.2, 5.5), Vector2(0.6, 5.95), Vector2(0.0, 6.2)], 20)
	return k.build([_m("painted_dark"), _m("wood"), _m("gravel")])
