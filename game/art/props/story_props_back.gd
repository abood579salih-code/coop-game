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
