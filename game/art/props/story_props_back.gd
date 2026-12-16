class_name StoryPropsBack
extends RefCounted
## Loading dock, security office, laser hall and holding cell props (the working side of the museum).

const K = preload("res://art/props/story_kit.gd")


static func build(kind: String, v: int) -> MeshKit:
	match kind:
		"forklift": return _forklift(v)
		"hand_truck": return _hand_truck(v)
		"tarp_pile": return _tarp_pile(v)
		"tyres": return _tyres(v)
		"trolley": return _trolley(v)
		"rack": return _rack(v)
		"water_cooler": return _water_cooler(v)
		"notice_board": return _notice_board(v)
		"break_table": return _break_table(v)
		"monitor_desk": return _monitor_desk(v)
		"office_chair": return _office_chair(v)
		"kitchenette": return _kitchenette(v)
		"pizza_box": return _pizza_box(v)
		"lockers": return _lockers(v)
		"filing_cabinet": return _filing_cabinet(v)
		"office_plant": return _office_plant(v)
		"laser_housing": return _laser_housing(v)
		"guard_hat": return _guard_hat(v)
		"rail_banner": return _rail_banner(v)
		"planter_box": return _planter_box(v)
		"cable_run": return _cable_run(v)
		"vending_machine": return _vending_machine(v)
		"sofa": return _sofa(v)
		"long_table": return _long_table(v)
	return null


## Forklift 1.15 wide x 2.5 long x 2.1 high, forks along +Z. Origin on the floor between the axles.
static func _forklift(_v: int) -> MeshKit:
	var k: MeshKit = K.kit()
	var yel: Color = Color("f0b400")
	var blk: Color = Color("1c1c1e")
	K.blk(k, K.P, 0, 0.18, -0.2, 1.0, 0.45, 1.6, yel, 0.06) # chassis
	K.blk(k, K.P, 0, 0.35, -0.95, 1.0, 0.7, 0.5, blk, 0.08) # counterweight
	K.blk(k, K.P, 0, 0.63, -0.95, 1.02, 0.05, 0.52, yel, 0.02)
	K.blk(k, K.M, 0, 0.62, -0.25, 0.5, 0.1, 0.5, Color("2a2a2e"), 0.03) # seat base
	K.blk(k, K.M, 0, 0.72, -0.5, 0.5, 0.5, 0.1, Color("2a2a2e"), 0.03) # seat back
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 0.0]:
			K.blk(k, K.P, sx * 0.47, 0.6, 0.15 + sz * 0.75 + (0.0 if sz == 0.0 else -0.05), 0.05, 1.5 if sz == 0.0 else 1.45, 0.05, blk, 0.005)
	K.blk(k, K.P, 0, 2.08, -0.62, 1.0, 0.04, 1.0, blk, 0.01) # overhead guard
	K.blk(k, K.P, 0, 1.78, 0.18, 0.04, 0.04, 0.6, blk, 0.0) # steering column
	K.cy(k, K.P, 0, 1.12, 0.22, 0.14, 0.02, blk, 14) # wheel (flat disc)
	for sx: float in [-1.0, 1.0]: # wheels
		k.cyl(K.P, 0.33, 0.24, 14, Color("0e0e10"), Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(sx * 0.62 + 0.12, 0.33, 0.45)))
		k.cyl(K.P, 0.26, 0.22, 12, Color("0e0e10"), Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(sx * 0.62 + 0.11, 0.26, -0.95)))
	# mast: two rails, carriage and two forks
	for sx: float in [-1.0, 1.0]:
		K.blk(k, K.P, sx * 0.38, 0.0, 0.92, 0.1, 2.3, 0.12, blk, 0.01)
		K.blk(k, K.P, sx * 0.34, 0.06, 1.0, 0.1, 0.06, 1.15, Color("55585e"), 0.01)
	K.blk(k, K.P, 0, 0.14, 1.02, 0.9, 0.5, 0.06, Color("55585e"), 0.01)
	K.blk(k, K.P, 0, 1.6, 0.92, 0.9, 0.08, 0.08, blk, 0.01)
	# the odd bit: a hard hat on the seat and a coffee cup on the guard
	K.ball(k, K.P, Vector3(0.0, 0.75, -0.22), Vector3(0.14, 0.09, 0.14), Color("f2f2ee"))
	K.cy(k, K.M, 0.3, 2.12, -0.8, 0.04, 0.1, Color("f2f2ee"), 8)
	return k


## Sack truck 0.5 wide x 1.25 high, leaning back; red frame, nose plate, two rubber wheels.
static func _hand_truck(_v: int) -> MeshKit:
	var k: MeshKit = K.kit()
	var red: Color = Color("c8283a")
	var lean: Basis = Basis(Vector3.RIGHT, -0.16)
	for sx: float in [-1.0, 1.0]:
		K.blkt(k, K.P, Vector3(sx * 0.21, 0.62, -0.05), Vector3(0.035, 1.25, 0.035), lean, red, 0.004)
	for yy: float in [0.35, 0.7, 1.1]:
		K.blkt(k, K.P, Vector3(0, yy, -0.05 - (yy - 0.6) * 0.16), Vector3(0.42, 0.03, 0.03), lean, red, 0.004)
	K.blk(k, K.P, 0, 0.0, 0.08, 0.44, 0.02, 0.22, Color("55585e"), 0.004)
	for sx: float in [-1.0, 1.0]:
		k.cyl(K.P, 0.1, 0.05, 12, Color("0e0e10"), Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(sx * 0.27, 0.1, -0.16)))
	return k


## Blue tarp thrown over a lump 1.6 x 1.0 x 1.1 of stuff, tied with orange rope; a red cape corner and a glove poke out.
static func _tarp_pile(_v: int) -> MeshKit:
	var k: MeshKit = K.kit()
	var blue: Color = Color("2f6fb5")
	K.ball(k, K.M, Vector3(0, 0.45, 0), Vector3(0.8, 0.46, 0.55), blue, 0.18, 2.0)
	K.ball(k, K.M, Vector3(-0.3, 0.7, 0.05), Vector3(0.4, 0.4, 0.38), blue.lightened(0.05), 0.2, 4.0)
	K.ball(k, K.M, Vector3(0.45, 0.35, 0.1), Vector3(0.38, 0.32, 0.4), blue.darkened(0.05), 0.2, 6.0)
	for i: int in 3: # skirt folds
		K.blkt(k, K.M, Vector3(-0.55 + 0.55 * float(i), 0.12, 0.5), Vector3(0.4, 0.22, 0.05), Basis(Vector3.RIGHT, 0.3), blue.darkened(0.12), 0.02)
	k.tube(K.M, [Vector3(-0.8, 0.45, 0.1), Vector3(-0.4, 0.78, 0.35), Vector3(0.2, 0.75, 0.38), Vector3(0.8, 0.38, 0.12)], 0.016, 5, Color("e8761c"))
	K.blkt(k, K.M, Vector3(0.78, 0.12, 0.42), Vector3(0.3, 0.2, 0.03), Basis(Vector3.RIGHT, 0.5) * Basis(Vector3.UP, 0.3), Color("c8283a"), 0.008)
	K.ball(k, K.M, Vector3(-0.78, 0.1, 0.35), Vector3(0.07, 0.05, 0.08), Color("f4cc20"), 0.2, 9.0)
	return k


## Stack of 4 tyres (0.65 dia x 0.21 each), slightly out of true; v = how many (2..5).
static func _tyres(v: int) -> MeshKit:
	var k: MeshKit = K.kit()
	var n: int = clampi(v, 2, 5)
	for i: int in n:
		var off: Vector3 = Vector3(sin(float(i) * 2.3) * 0.025, 0.105 + 0.205 * float(i), cos(float(i) * 1.7) * 0.025)
		k.torus(K.P, 0.22, 0.105, 16, 8, Color("17171a"), Transform3D(Basis(Vector3.RIGHT, PI * 0.5) * Basis(Vector3.BACK, float(i) * 0.7), off))
	return k


## Platform trolley 1.2 x 0.7, deck at 0.2, push bar to 0.95, four castors, loaded with three cartons.
static func _trolley(_v: int) -> MeshKit:
	var k: MeshKit = K.kit()
	K.blk(k, K.P, 0, 0.14, 0, 1.2, 0.05, 0.7, Color("3a5a9a"), 0.01)
	K.blk(k, K.P, -0.58, 0.19, 0, 0.04, 0.75, 0.66, Color("2a2a2e"), 0.01)
	K.blk(k, K.P, -0.58, 0.9, 0, 0.05, 0.05, 0.66, Color("2a2a2e"), 0.01)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			k.cyl(K.P, 0.06, 0.04, 8, Color("0e0e10"), Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(sx * 0.5 + 0.02, 0.06, sz * 0.28)))
	K.blk(k, K.M, 0.12, 0.19, 0.0, 0.6, 0.36, 0.55, K.CARD, 0.01)
	K.blk(k, K.M, 0.12, 0.55, 0.05, 0.45, 0.3, 0.4, K.CARD_D, 0.01)
	return k


## Steel shelving 1.8 w x 0.5 d x 2.0 h (back at -Z): blue uprights, orange beams, cartons, tins and a lonely trophy on the top shelf.
static func _rack(v: int) -> MeshKit:
	var k: MeshKit = K.kit()
	var up: Color = Color("2a4f9a")
	var beam: Color = Color("e8761c")
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			K.blk(k, K.P, sx * 0.88, 0, sz * 0.22, 0.05, 2.0, 0.05, up, 0.004)
	var shelf_y: Array[float] = [0.25, 0.8, 1.35, 1.9]
	for sy: float in shelf_y:
		K.blk(k, K.P, 0, sy, 0, 1.76, 0.035, 0.5, beam, 0.004)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 31 + v
	for i: int in 3:
		var x: float = -0.75
		while x < 0.7:
			var w: float = rng.randf_range(0.25, 0.5)
			var h: float = rng.randf_range(0.2, 0.42)
			var c: Color = [K.CARD, K.CARD_D, Color("d9c08a"), Color("e8e3da"), Color("3f9c70")][rng.randi() % 5]
			K.blk(k, K.M, x + w * 0.5, shelf_y[i] + 0.035, rng.randf_range(-0.04, 0.04), w, h, 0.38, c, 0.01)
			K.blk(k, K.M, x + w * 0.5, shelf_y[i] + 0.035 + h * 0.55, 0.192, w * 0.7, 0.012, 0.004, Color("1a1a1a"), 0.0) # tape/label stripe
			x += w + rng.randf_range(0.03, 0.1)
	K.cy(k, K.P, -0.4, 1.935, 0, 0.1, 0.05, K.GOLD, 10)
	K.cy(k, K.P, -0.4, 1.985, 0, 0.025, 0.2, K.GOLD, 8)
	K.ball(k, K.P, Vector3(-0.4, 2.26, 0), Vector3(0.09, 0.08, 0.09), K.GOLD.lightened(0.1))
	return k


## Office water cooler 0.34 x 0.34 x 1.1 with a blue bottle on top (glass slot).
static func _water_cooler(_v: int) -> MeshKit:
	var k: MeshKit = K.kit()
	K.blk(k, K.P, 0, 0, 0, 0.34, 0.95, 0.34, Color("e9edf2"), 0.03)
	K.blk(k, K.P, 0, 0.55, 0.172, 0.2, 0.1, 0.02, Color("2a2a2e"), 0.004)
	K.blk(k, K.P, -0.05, 0.64, 0.19, 0.04, 0.06, 0.05, Color("3a6fe0"), 0.004)
	K.blk(k, K.P, 0.05, 0.64, 0.19, 0.04, 0.06, 0.05, Color("d93a3a"), 0.004)
	k.cyl(K.GLS, 0.13, 0.4, 14, Color("6ab0ff"), Transform3D(Basis.IDENTITY, Vector3(0, 0.95, 0)), 0.02)
	k.cyl(K.P, 0.06, 0.04, 10, Color("6ab0ff"), Transform3D(Basis.IDENTITY, Vector3(0, 1.35, 0)))
	return k


## Notice board with frame, facing +Z, centred at the origin. v 0 cork with pinned papers (1.2 x 0.9), 1 whiteboard (1.6 x 1.0),
## 2 chalkboard menu (1.0 x 0.8).
static func _notice_board(v: int) -> MeshKit:
	var k: MeshKit = K.kit()
	var dims: Array[Vector2] = [Vector2(1.2, 0.9), Vector2(1.6, 1.0), Vector2(1.0, 0.8)]
	var d: Vector2 = dims[clampi(v, 0, 2)]
	var fill: Color = [Color("b88a54"), Color("f4f4f0"), Color("22302a")][clampi(v, 0, 2)]
	var frame: Color = [K.WOOD_D, Color("9aa0a8"), K.WOOD][clampi(v, 0, 2)]
	k.box(K.P, Vector3.ZERO, Vector3(d.x, d.y, 0.04), 0.01, frame)
	k.box(K.M, Vector3(0, 0, 0.012), Vector3(d.x - 0.06, d.y - 0.06, 0.02), 0.004, fill)
	if v == 0:
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = 17
		for i: int in 8:
			var px: float = -d.x * 0.5 + 0.2 + float(i % 4) * 0.28 + rng.randf_range(-0.03, 0.03)
			var py: float = 0.18 - float(i / 4) * 0.4 + rng.randf_range(-0.03, 0.03)
			var tilt: float = rng.randf_range(-0.12, 0.12)
			k.box(K.M, Vector3.ZERO, Vector3(0.2, 0.27, 0.004), 0.0, [Color("f4f4f0"), Color("f2e8a0"), Color("f0b8c0"), Color("bfe0f0")][i % 4], Transform3D(Basis(Vector3.BACK, tilt), Vector3(px, py, 0.026)))
			K.sph(k, K.P, Vector3(px, py + 0.11, 0.03), 0.012, Color("c8283a"))
	if v == 1:
		K.blk(k, K.P, 0, -d.y * 0.5 - 0.01, 0.03, d.x - 0.2, 0.03, 0.06, Color("9aa0a8"), 0.004)
		for i: int in 4:
			k.cyl(K.M, 0.012, 0.12, 6, [Color("2a4fa8"), Color("c8283a"), Color("1a1a1a"), Color("3aa86a")][i], Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(-0.2 + 0.1 * float(i) + 0.06, -d.y * 0.5 + 0.03, 0.065)))
	return k


## Round break-room table 0.9 dia (v 0) with two stools, a thermos and a half-eaten sandwich on a plate.
static func _break_table(_v: int) -> MeshKit:
	var k: MeshKit = K.kit()
	K.cy(k, K.P, 0, 0.0, 0, 0.2, 0.03, Color("2a2a2e"), 12)
	K.cy(k, K.P, 0, 0.03, 0, 0.04, 0.68, Color("9aa0a8"), 8)
	K.cy(k, K.P, 0, 0.71, 0, 0.45, 0.035, Color("e9dfc6"), 20, 0.01)
	for s: float in [-1.0, 1.0]:
		K.cy(k, K.P, s * 0.68, 0.0, 0.1, 0.17, 0.44, Color("c8283a") if s < 0.0 else Color("2f6fd6"), 12, 0.02)
	K.cy(k, K.P, 0.18, 0.745, -0.1, 0.05, 0.26, Color("9aa0a8"), 10, 0.01)
	K.cy(k, K.M, -0.1, 0.745, 0.12, 0.13, 0.012, Color("f4f4f0"), 14)
	K.blk(k, K.M, -0.1, 0.757, 0.12, 0.13, 0.03, 0.1, Color("d9b878"), 0.012)
	K.blk(k, K.M, -0.1, 0.787, 0.12, 0.12, 0.012, 0.09, Color("7ab04a"), 0.004)
	return k


## Guard's monitor desk 3.4 w x 0.8 d x 0.76: steel desk, a bank of six CRT-ish screens (cool glow), keyboard, headset, a donut tower
## and a mug; front +Z (the seat side), screens face +Z too.
static func _monitor_desk(_v: int) -> MeshKit:
	var k: MeshKit = K.kit()
	K.blk(k, K.P, 0, 0.72, 0, 3.4, 0.04, 0.8, Color("5a606c"), 0.01)
	for sx: float in [-1.0, 1.0]:
		K.blk(k, K.P, sx * 1.6, 0, 0, 0.12, 0.72, 0.7, Color("4a5060"), 0.01)
	K.blk(k, K.P, 0, 0.1, -0.33, 3.2, 0.5, 0.03, Color("4a5060"), 0.005)
	for i: int in 6:
		var row: int = i / 3
		var xx: float = -1.0 + 0.9 * float(i % 3) + (-0.0)
		var scr_y: float = 0.76 + 0.34 * float(row)
		K.blk(k, K.P, xx, scr_y, -0.2 - 0.12 * float(row), 0.5, 0.34, 0.18, Color("1a1a1e"), 0.03)
		K.blk(k, K.SCR, xx, scr_y + 0.03, -0.108 - 0.12 * float(row), 0.44, 0.27, 0.004, Color.WHITE, 0.0)
	K.blk(k, K.M, -0.1, 0.76, 0.18, 0.5, 0.025, 0.16, Color("2a2a2e"), 0.008) # keyboard
	K.blk(k, K.M, 0.45, 0.76, 0.2, 0.07, 0.04, 0.1, Color("2a2a2e"), 0.01) # mouse
	k.torus(K.P, 0.09, 0.014, 12, 4, Color("1a1a1a"), Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(-1.1, 0.8, 0.15)))
	for i: int in 4: # donut tower on a plate
		k.torus(K.M, 0.05, 0.022, 10, 5, [Color("e8a0b8"), Color("c88a50"), Color("f4e0b0"), Color("8a5a3a")][i], Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(1.2, 0.78 + 0.045 * float(i), 0.1)))
	K.cy(k, K.M, 1.2, 0.76, 0.1, 0.1, 0.015, Color("f4f4f0"), 12)
	K.cy(k, K.M, 0.9, 0.76, 0.2, 0.04, 0.1, Color("c8283a"), 10)
	return k


## Swivel office chair 0.55 x 0.55 x 1.0 (seat at 0.5), five-star base on castors; v 0 black mesh, 1 red.
static func _office_chair(v: int) -> MeshKit:
	var k: MeshKit = K.kit()
	var c: Color = Color("2a2a2e") if v == 0 else Color("a82828")
	for i: int in 5:
		var a: float = float(i) / 5.0 * TAU
		K.blkt(k, K.P, Vector3(cos(a) * 0.14, 0.07, sin(a) * 0.14), Vector3(0.3, 0.025, 0.04), Basis(Vector3.UP, -a), Color("3a3a40"), 0.004)
		K.blk(k, K.P, cos(a) * 0.27, 0.0, sin(a) * 0.27, 0.04, 0.05, 0.04, Color("0e0e10"), 0.01)
	K.cy(k, K.P, 0, 0.07, 0, 0.025, 0.36, Color("9aa0a8"), 8)
	K.blk(k, K.M, 0, 0.43, 0, 0.5, 0.09, 0.5, c, 0.04)
	K.blkt(k, K.M, Vector3(0, 0.78, -0.24), Vector3(0.46, 0.55, 0.07), Basis(Vector3.RIGHT, 0.12), c, 0.03)
	for sx: float in [-1.0, 1.0]:
		K.blk(k, K.P, sx * 0.27, 0.5, 0.0, 0.03, 0.2, 0.3, Color("3a3a40"), 0.005)
	return k


## Kitchenette counter 1.8 x 0.6 x 0.95 with a sink, a drip coffee machine (red lamp on), mugs and a kettle; front +Z.
static func _kitchenette(_v: int) -> MeshKit:
	var k: MeshKit = K.kit()
	K.blk(k, K.M, 0, 0, 0, 1.8, 0.9, 0.6, Color("e8e3da"), 0.02)
	K.blk(k, K.P, 0, 0.9, 0.0, 1.84, 0.04, 0.64, Color("6a5238"), 0.01)
	K.blk(k, K.P, 0.5, 0.9, 0.0, 0.5, 0.03, 0.4, Color("aeb4bc"), 0.005)
	for i: int in 3:
		K.blk(k, K.M, -0.6 + 0.6 * float(i), 0.08, 0.302, 0.5, 0.7, 0.008, Color("c8bfae"), 0.004)
		K.blk(k, K.P, -0.6 + 0.6 * float(i), 0.7, 0.31, 0.12, 0.02, 0.02, K.GOLD, 0.0)
	K.blk(k, K.P, -0.55, 0.94, -0.18, 0.26, 0.38, 0.22, Color("1a1a1e"), 0.03) # coffee machine
	K.blk(k, K.P, -0.55, 0.94, 0.0, 0.2, 0.02, 0.16, Color("2a2a2e"), 0.004)
	k.cyl(K.GLS, 0.07, 0.18, 10, Color("4a2a1a"), Transform3D(Basis.IDENTITY, Vector3(-0.55, 0.96, -0.02)))
	K.blk(k, K.RED, -0.43, 1.18, -0.07, 0.03, 0.03, 0.01, Color.WHITE, 0.0)
	for i: int in 4:
		k.cyl(K.M, 0.04, 0.1, 10, K.BRIGHT[(i * 2) % K.BRIGHT.size()], Transform3D(Basis.IDENTITY, Vector3(-0.15 + 0.12 * float(i), 0.94, -0.12)))
	k.lathe(K.P, [Vector2(0, 0), Vector2(0.09, 0), Vector2(0.08, 0.17), Vector2(0.03, 0.22), Vector2(0, 0.22)], 10, Color("c8ccd2"), Transform3D(Basis.IDENTITY, Vector3(0.8, 0.94, -0.05)))
	return k


## Cold pizza box 0.4 x 0.04 x 0.4 on a desk, lid open with three slices left and a bite taken from one. Origin on the surface.
static func _pizza_box(_v: int) -> MeshKit:
	var k: MeshKit = K.kit()
	K.blk(k, K.M, 0, 0, 0, 0.4, 0.035, 0.4, Color("c9a46a"), 0.004)
	K.blkt(k, K.M, Vector3(0, 0.15, -0.26), Vector3(0.4, 0.3, 0.012), Basis(Vector3.RIGHT, -0.15), Color("c9a46a").lightened(0.06), 0.003)
	K.cy(k, K.M, 0, 0.035, 0, 0.17, 0.012, Color("e8b040"), 16)
	for i: int in 5: # missing slices cut as dark gaps
		var a: float = float(i) / 8.0 * TAU + 0.5
		K.blkt(k, K.M, Vector3(cos(a) * 0.09, 0.05, sin(a) * 0.09), Vector3(0.17, 0.006, 0.01), Basis(Vector3.UP, -a), Color("c9a46a"), 0.0)
	for i: int in 3:
		var a: float = float(i) * 0.9 + 1.3
		K.sph(k, K.M, Vector3(cos(a) * 0.09, 0.055, sin(a) * 0.09), 0.028, Color("b02a24"))
	return k


## Row of six steel lockers 1.8 w x 0.45 d x 1.9 (front +Z): vents, handles, name plates, one door ajar with a cape in it.
static func _lockers(_v: int) -> MeshKit:
	var k: MeshKit = K.kit()
	for i: int in 6:
		var x: float = -0.75 + 0.3 * float(i)
		var col: Color = Color("3a5a8a") if i % 2 == 0 else Color("4a6a9a")
		var ajar: bool = i == 4
		K.blk(k, K.P, x, 0.0, 0.0, 0.3, 1.9, 0.44, Color("2a2e38"), 0.004)
		if ajar:
			K.blkt(k, K.P, Vector3(x + 0.12, 0.95, 0.5), Vector3(0.012, 1.85, 0.28), Basis(Vector3.UP, 1.1), col, 0.003)
			K.blk(k, K.M, x, 0.7, 0.05, 0.14, 1.0, 0.2, Color("c8283a"), 0.03)
		else:
			K.blk(k, K.P, x, 0.025, 0.22, 0.284, 1.85, 0.012, col, 0.003)
			for j: int in 4:
				K.blk(k, K.P, x, 1.5 + 0.06 * float(j), 0.23, 0.18, 0.012, 0.004, Color("1a1c22"), 0.0)
			K.blk(k, K.P, x + 0.09, 1.0, 0.232, 0.02, 0.12, 0.02, Color("c8ccd2"), 0.004)
			K.blk(k, K.M, x, 1.7, 0.232, 0.1, 0.05, 0.004, Color("f4f4f0"), 0.0)
	return k


## Steel filing cabinet 0.45 x 0.6 x 1.3, three drawers, one open with folders; front +Z.
static func _filing_cabinet(_v: int) -> MeshKit:
	var k: MeshKit = K.kit()
	K.blk(k, K.P, 0, 0, 0, 0.45, 1.3, 0.6, Color("7a8088"), 0.02)
	for i: int in 3:
		var y: float = 0.06 + 0.4 * float(i)
		if i == 1:
			K.blk(k, K.P, 0, y, 0.52, 0.4, 0.3, 0.06, Color("8a9098"), 0.006)
			for j: int in 5:
				K.blk(k, K.M, -0.14 + 0.07 * float(j), y + 0.3, 0.52, 0.02, 0.2, 0.2, [Color("e8d890"), Color("f4f4f0"), Color("a8c8e0")][j % 3], 0.0)
		else:
			K.blk(k, K.P, 0, y, 0.302, 0.4, 0.34, 0.01, Color("8a9098"), 0.004)
			K.blk(k, K.P, 0, y + 0.22, 0.314, 0.12, 0.02, 0.015, Color("2a2a2e"), 0.004)
	return k


## Sad office plant: a 0.3 m pot with a leggy ficus, a few brown leaves dropped around it.
static func _office_plant(_v: int) -> MeshKit:
	var k: MeshKit = K.kit()
	k.lathe(K.P, [Vector2(0, 0), Vector2(0.12, 0), Vector2(0.17, 0.3), Vector2(0.0, 0.28)], 12, Color("a8553a"))
	K.cy(k, K.M, 0, 0.3, 0, 0.02, 0.7, Color("5a3a22"), 6)
	for i: int in 6:
		var a: float = float(i) * 1.05
		K.ball(k, K.M, Vector3(cos(a) * 0.14, 0.7 + 0.1 * float(i % 3), sin(a) * 0.14), Vector3(0.12, 0.05, 0.08), Color("3f7a32") if i % 3 != 2 else Color("8a7a32"), 0.1, float(i))
	for i: int in 3:
		K.blk(k, K.M, 0.2 + 0.07 * float(i), 0.0, 0.12 - 0.1 * float(i), 0.06, 0.005, 0.04, Color("7a6a2a"), 0.0)
	return k


## Laser emitter column on a wall: dark housing 0.3 w x 1.9 h x 0.2 d (origin on the floor, back at z 0, front +Z) with three red
## lenses at the beam heights 0.6 / 1.1 / 1.6, a hazard stripe base, status LED and a cable duct going up.
static func _laser_housing(_v: int) -> MeshKit:
	var k: MeshKit = K.kit()
	K.blk(k, K.P, 0, 0.0, 0.1, 0.3, 1.9, 0.2, Color("23262c"), 0.02)
	for yy: float in [0.6, 1.1, 1.6]:
		K.cy(k, K.P, 0, yy - 0.06, 0.2, 0.065, 0.02, Color("0e0e10"), 12)
		k.cyl(K.RED, 0.04, 0.012, 10, Color.WHITE, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, yy, 0.226)))
	K.blk(k, K.P, 0, 0.0, 0.1, 0.32, 0.14, 0.21, Color("f2c418"), 0.01)
	K.blk(k, K.P, 0, 0.0, 0.2, 0.2, 0.14, 0.012, Color("1a1a1a"), 0.0)
	K.blk(k, K.GRN, 0.1, 1.78, 0.201, 0.03, 0.03, 0.006, Color.WHITE, 0.0)
	K.blk(k, K.P, 0, 1.9, 0.05, 0.1, 0.5, 0.06, Color("3a3e46"), 0.01)
	return k


## A guard's peaked cap dropped on the floor, tipped on its side: 0.3 dia, black with a gold badge and a shiny peak.
static func _guard_hat(_v: int) -> MeshKit:
	var k: MeshKit = K.kit()
	var tilt: Basis = Basis(Vector3.RIGHT, 1.15) * Basis(Vector3.UP, 0.3)
	k.cyl(K.M, 0.15, 0.12, 14, Color("1c2434"), Transform3D(tilt, Vector3(0, 0.15, 0)), 0.02)
	k.cyl(K.M, 0.16, 0.025, 14, Color("1c2434").lightened(0.1), Transform3D(tilt, Vector3(0, 0.16, 0.0)))
	K.blkt(k, K.P, Vector3(0.0, 0.05, 0.22), Vector3(0.26, 0.012, 0.15), Basis(Vector3.RIGHT, 0.15), Color("0e0e10"), 0.004)
	K.sph(k, K.P, Vector3(0.0, 0.17, 0.14), 0.03, K.GOLD)
	return k


## Banner for a mezzanine rail: 1.8 w x 1.4 h, hangs from the rail over the void; navy, gold trim, a crown, tassels, front +Z,
## origin at the top centre. Text is added by the caller.
static func _rail_banner(_v: int) -> MeshKit:
	var k: MeshKit = K.kit()
	k.box(K.M, Vector3(0, -0.7, 0), Vector3(1.8, 1.4, 0.02), 0.004, Color("1b2a5e"))
	k.box(K.M, Vector3(0, -0.04, 0.012), Vector3(1.8, 0.07, 0.008), 0.0, K.GOLD)
	k.box(K.M, Vector3(0, -1.36, 0.012), Vector3(1.8, 0.07, 0.008), 0.0, K.GOLD)
	k.cyl(K.P, 0.2, 0.06, 10, K.GOLD, Transform3D(Basis.IDENTITY, Vector3(0, -0.5, 0.014)))
	for i: int in 5:
		k.box(K.P, Vector3(-0.16 + 0.08 * float(i), -0.38, 0.016), Vector3(0.05, 0.1, 0.012), 0.0, K.GOLD)
	for i: int in 8:
		K.blk(k, K.M, -0.8 + 0.23 * float(i), -1.5, 0.0, 0.05, 0.1, 0.012, K.GOLD, 0.0)
	return k


## Long wooden planter 1.6 x 0.4 x 0.45 with a clipped hedge and a few flowers; v 0 spring pink, 1 red, 2 white.
static func _planter_box(v: int) -> MeshKit:
	var k: MeshKit = K.kit()
	K.blk(k, K.M, 0, 0, 0, 1.6, 0.42, 0.4, K.WOOD, 0.02)
	K.blk(k, K.M, 0, 0.38, 0, 1.64, 0.04, 0.44, K.WOOD_D, 0.01)
	for i: int in 4:
		K.bush(k, K.M, -0.6 + 0.4 * float(i), 0.4, 0.0, 0.22, float(i) + float(v) * 3.0)
	var fc: Color = [Color("e86aa8"), Color("d93a3a"), Color("f4f4f0")][v % 3]
	for i: int in 6:
		K.sph(k, K.M, Vector3(-0.7 + 0.28 * float(i), 0.78 + 0.05 * float(i % 2), 0.12 * (-1.0 if i % 2 == 0 else 1.0)), 0.04, fc)
	return k


## Cable run 2.4 m on the floor: a black rubber cover strip with a yellow stripe; v 1 = a loose coiled cable loop.
static func _cable_run(v: int) -> MeshKit:
	var k: MeshKit = K.kit()
	if v == 0:
		K.blk(k, K.M, 0, 0, 0, 2.4, 0.03, 0.14, Color("1a1a1e"), 0.012)
		K.blk(k, K.M, 0, 0.03, 0, 2.38, 0.004, 0.03, Color("f2c418"), 0.0)
	else:
		k.torus(K.M, 0.22, 0.018, 18, 5, Color("1a1a1e"), Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0.02, 0)))
		k.torus(K.M, 0.18, 0.018, 18, 5, Color("1a1a1e"), Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.02, 0.045, 0)))
	return k


## Snack vending machine 0.9 x 0.8 x 1.85, front +Z: a lit glass window with rows of colourful packets, a keypad, a coin slot and
## a dispense flap; one packet is stuck mid-fall.
static func _vending_machine(_v: int) -> MeshKit:
	var k: MeshKit = K.kit()
	K.blk(k, K.P, 0, 0, 0, 0.9, 1.85, 0.8, Color("b82a2a"), 0.04)
	K.blk(k, K.SCR, -0.09, 0.45, 0.402, 0.58, 1.25, 0.006, Color.WHITE, 0.0)
	for r: int in 5:
		for c: int in 4:
			var col: Color = K.BRIGHT[(r * 3 + c) % K.BRIGHT.size()]
			if r == 2 and c == 1:
				K.blkt(k, K.M, Vector3(-0.27 + 0.14 * float(c), 1.05 - 0.22 * float(r) + 0.05, 0.37), Vector3(0.1, 0.16, 0.03), Basis(Vector3.BACK, 0.5), col, 0.003)
			else:
				K.blk(k, K.M, -0.37 + 0.14 * float(c), 1.15 - 0.22 * float(r) - 0.1, 0.37, 0.1, 0.16, 0.03, col, 0.003)
	K.blk(k, K.P, 0.34, 0.9, 0.402, 0.16, 0.5, 0.02, Color("2a2a2e"), 0.005)
	for i: int in 6:
		K.blk(k, K.P, 0.3 + 0.04 * float(i % 2) * 2.0, 1.2 - 0.07 * float(i / 2), 0.414, 0.03, 0.03, 0.006, Color("c8ccd2"), 0.0)
	K.blk(k, K.P, 0.34, 0.6, 0.402, 0.1, 0.03, 0.01, Color("111111"), 0.0)
	K.blk(k, K.P, 0.0, 0.1, 0.402, 0.6, 0.2, 0.02, Color("2a2a2e"), 0.01)
	K.blk(k, K.M, 0.0, 1.78, 0.404, 0.6, 0.06, 0.004, Color("f4f4f0"), 0.0)
	return k


## Two-seat office sofa 2.0 x 0.9 x 0.85, front +Z, worn green fabric with a sag, a crumpled blanket and a pillow.
static func _sofa(_v: int) -> MeshKit:
	var k: MeshKit = K.kit()
	var c: Color = Color("4a6a52")
	K.blk(k, K.M, 0, 0.08, 0, 2.0, 0.3, 0.9, c.darkened(0.2), 0.05)
	K.blk(k, K.M, 0, 0.0, 0, 1.9, 0.1, 0.8, Color("1a1a1e"), 0.01)
	for s: float in [-1.0, 1.0]:
		K.blk(k, K.M, s * 0.45, 0.38, 0.1, 0.9, 0.14, 0.72, c, 0.05)
		K.blk(k, K.M, s * 0.45, 0.4, -0.3, 0.9, 0.5, 0.22, c.lightened(0.04), 0.06)
	for s: float in [-1.0, 1.0]:
		K.blk(k, K.M, s * 0.96, 0.08, 0.0, 0.16, 0.6, 0.9, c.darkened(0.1), 0.05)
	K.ball(k, K.M, Vector3(-0.4, 0.58, 0.12), Vector3(0.38, 0.1, 0.28), Color("c8b898"), 0.25, 3.0)
	K.blk(k, K.M, 0.55, 0.52, 0.05, 0.4, 0.14, 0.3, Color("a82828"), 0.06)
	return k


## Long briefing table 3.0 x 1.1 x 0.75 in pale wood with a laid-out floor plan of the museum, coloured pins and two mugs.
static func _long_table(_v: int) -> MeshKit:
	var k: MeshKit = K.kit()
	K.blk(k, K.M, 0, 0.7, 0, 3.0, 0.05, 1.1, K.WOOD_L, 0.012)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			K.blk(k, K.M, sx * 1.4, 0, sz * 0.48, 0.07, 0.7, 0.07, K.WOOD_D, 0.005)
	K.blk(k, K.M, 0, 0.75, 0, 1.8, 0.006, 0.9, Color("e8e4d4"), 0.0)
	K.blk(k, K.M, 0.0, 0.756, 0.0, 1.6, 0.004, 0.7, Color("3a5a8a"), 0.0)
	for i: int in 9:
		K.blk(k, K.M, -0.7 + 0.18 * float(i % 5) * 1.0, 0.76, -0.22 + 0.2 * float(i / 5) + 0.03 * float(i % 3), 0.14, 0.01, 0.1, Color("f4f4f0"), 0.0)
		K.sph(k, K.P, Vector3(-0.7 + 0.18 * float(i % 5), 0.79, -0.2 + 0.2 * float(i / 5)), 0.015, K.BRIGHT[i % K.BRIGHT.size()])
	for i: int in 2:
		k.cyl(K.M, 0.04, 0.1, 10, K.BRIGHT[i + 2], Transform3D(Basis.IDENTITY, Vector3(1.1 + 0.15 * float(i), 0.75, 0.2 - 0.3 * float(i))))
	return k
