class_name StoryPropsCommon
extends RefCounted
## Props used by several rooms: sign plates, stanchion posts, balloons, confetti, crates, pallets, extinguishers, cameras.

const K = preload("res://art/props/story_kit.gd")


static func build(kind: String, v: int) -> MeshKit:
	match kind:
		"plate": return _plate(v)
		"post": return _post(v)
		"balloons": return _balloons(v)
		"confetti": return _confetti(v)
		"crate": return _crate(v)
		"pallet": return _pallet(v)
		"fire_ext": return _fire_ext(v)
		"exit_sign": return _exit_sign(v)
		"cctv": return _cctv(v)
		"sandwich_board": return _sandwich(v)
		"barrel": return _barrel(v)
		"bin_small": return _bin_small(v)
		"mug": return _mug(v)
		"plush": return _plush(v)
		"wall_clock": return _wall_clock(v)
	return null


## Sign plate: 0 small 0.5x0.3, 1 medium 1.0x0.5, 2 large 1.6x0.8, 3 board 0.7x1.0 (v = size * 10 + tone). Centred, 3 cm deep,
## face towards +Z; brass screws in the corners. Tones: cream, hazard yellow, red, navy, chalkboard, white, green.
static func _plate(v: int) -> MeshKit:
	var k: MeshKit = K.kit()
	var sz: int = v / 10
	var tone: int = v % 10
	var dims: Array[Vector2] = [Vector2(0.5, 0.3), Vector2(1.0, 0.5), Vector2(1.6, 0.8), Vector2(0.7, 1.0), Vector2(2.4, 1.0)]
	var d: Vector2 = dims[clampi(sz, 0, dims.size() - 1)]
	var fills: Array[Color] = [Color("efe5c8"), Color("f2c418"), Color("b82a2a"), Color("1d2b57"), Color("23302b"), Color("f2f2ee"), Color("2f8f55")]
	var rims: Array[Color] = [K.GOLD, Color("222222"), Color("f0e0c0"), K.GOLD, K.WOOD, Color("8a8a8a"), Color("f2f2ee")]
	k.box(K.P, Vector3.ZERO, Vector3(d.x, d.y, 0.03), 0.008, rims[tone])
	k.box(K.M, Vector3(0, 0, 0.012), Vector3(d.x - 0.05, d.y - 0.05, 0.012), 0.004, fills[tone])
	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			K.cy(k, K.P, sx * (d.x * 0.5 - 0.03), sy * (d.y * 0.5 - 0.03), 0.015, 0.008, 0.016, K.GOLD, 6)
	return k


## Thin stanchion post (0.07 m radius, no collision) with a brass ball top; v 0 brass, 1 chrome, 2 red-painted.
static func _post(v: int) -> MeshKit:
	var k: MeshKit = K.kit()
	var col: Color = [K.GOLD, Color("cfd6de"), Color("a82828")][clampi(v, 0, 2)]
	k.lathe(K.P, [Vector2(0, 0), Vector2(0.17, 0), Vector2(0.18, 0.025), Vector2(0.14, 0.05), Vector2(0.04, 0.09), Vector2(0.03, 0.86), Vector2(0.05, 0.9), Vector2(0.06, 0.94), Vector2(0.0, 0.97)], 12, col)
	return k


## Balloon bunch on ribbons, v = colour scheme. Origin at the weight on the floor; balloons float 1.9..2.5 m up.
static func _balloons(v: int) -> MeshKit:
	var k: MeshKit = K.kit()
	K.cy(k, K.P, 0, 0, 0, 0.08, 0.06, Color("c9a227"), 8)
	var cols: Array[Color] = [Color("d93a3a"), Color("f0c020"), Color("2f6fd6"), Color("e86aa8"), Color("3aa86a"), Color("f2f2ee")]
	for i: int in 7:
		var a: float = float(i) * 2.4 + float(v)
		var top: Vector3 = Vector3(cos(a) * 0.28, 1.95 + 0.16 * float(i % 3), sin(a) * 0.28)
		k.tube(K.M, [Vector3(0, 0.06, 0), Vector3(top.x * 0.5, 1.0, top.z * 0.5), top - Vector3(0, 0.26, 0)], 0.004, 4, Color("d8d8d8"))
		K.ball(k, K.P, top, Vector3(0.14, 0.17, 0.14), cols[(i + v) % cols.size()])
		K.blk(k, K.P, top.x, top.y - 0.19, top.z, 0.03, 0.03, 0.03, cols[(i + v) % cols.size()].darkened(0.3), 0.0)
	return k


## Confetti litter patch: ~70 tiny coloured flakes scattered in a disc of radius 0.9 on the floor (v seeds it).
static func _confetti(v: int) -> MeshKit:
	var k: MeshKit = K.kit()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 900 + v
	for i: int in 70:
		var a: float = rng.randf() * TAU
		var r: float = sqrt(rng.randf()) * 0.95
		var c: Vector3 = Vector3(cos(a) * r, 0.012 + rng.randf() * 0.004, sin(a) * r)
		var w: float = rng.randf_range(0.03, 0.06)
		var ang: float = rng.randf() * TAU
		var d1: Vector3 = Vector3(cos(ang), 0, sin(ang)) * w * 0.5
		var d2: Vector3 = Vector3(-sin(ang), 0, cos(ang)) * w * 0.25
		var col: Color = K.BRIGHT[rng.randi() % K.BRIGHT.size()]
		k.quad(K.M, c - d1 - d2, c + d1 - d2, c + d1 + d2, c - d1 + d2, col, Vector3.UP)
	return k


## Wooden shipping crate, v selects size/colour: 0 0.9 cube, 1 1.2x0.8x0.8 long, 2 0.6 small, 3 1.0 tall 1.2. Slats, corner
## posts, rope handles. Always stencilled by the caller with a Label3D where it is meant to be read.
static func _crate(v: int) -> MeshKit:
	var k: MeshKit = K.kit()
	var dims: Array[Vector3] = [Vector3(0.9, 0.9, 0.9), Vector3(1.2, 0.8, 0.8), Vector3(0.6, 0.6, 0.6), Vector3(1.0, 1.2, 1.0)]
	var d: Vector3 = dims[v % 4]
	var tint: Array[Color] = [Color("b98a52"), Color("a47a46"), Color("c49a62"), Color("8f6a3e")]
	var w: Color = tint[v % 4]
	K.blk(k, K.M, 0, 0, 0, d.x, d.y, d.z, w, 0.01)
	var post: Color = w.darkened(0.3)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			K.blk(k, K.M, sx * (d.x * 0.5 - 0.035), 0, sz * (d.z * 0.5 - 0.035), 0.075, d.y, 0.075, post, 0.006)
	for yy: float in [0.0, d.y - 0.07]:
		K.blk(k, K.M, 0, yy, d.z * 0.5 + 0.004, d.x - 0.1, 0.07, 0.02, post, 0.004)
		K.blk(k, K.M, 0, yy, -d.z * 0.5 - 0.004, d.x - 0.1, 0.07, 0.02, post, 0.004)
		K.blk(k, K.M, d.x * 0.5 + 0.004, yy, 0, 0.02, 0.07, d.z - 0.1, post, 0.004)
		K.blk(k, K.M, -d.x * 0.5 - 0.004, yy, 0, 0.02, 0.07, d.z - 0.1, post, 0.004)
	# diagonal brace on the front
	var ang: float = atan2(d.y - 0.14, d.x - 0.14)
	K.blkt(k, K.M, Vector3(0, d.y * 0.5, d.z * 0.5 + 0.006), Vector3(sqrt((d.x - 0.14) * (d.x - 0.14) + (d.y - 0.14) * (d.y - 0.14)), 0.07, 0.014), Basis(Vector3.BACK, ang), post, 0.003)
	# a plank gap and stencil strip
	K.blk(k, K.M, 0, d.y * 0.62, d.z * 0.5 + 0.003, d.x - 0.2, 0.012, 0.004, w.darkened(0.55), 0.0)
	return k


## Pallet 1.2 x 0.15 x 1.0 (v 1 = broken: a missing slat and one leaning plank).
static func _pallet(v: int) -> MeshKit:
	var k: MeshKit = K.kit()
	var w: Color = Color("b48a50")
	for i: int in 3:
		K.blk(k, K.M, -0.54 + 0.54 * float(i), 0, 0, 0.12, 0.09, 1.0, w.darkened(0.15), 0.006)
	for i: int in 7:
		if v == 1 and i == 3:
			continue
		K.blk(k, K.M, -0.54 + 0.18 * float(i), 0.09, 0, 0.15, 0.025, 1.0, w, 0.004)
	if v == 1:
		K.blkt(k, K.M, Vector3(0.25, 0.2, 0.52), Vector3(0.15, 0.025, 0.9), Basis(Vector3.RIGHT, 0.5), w.darkened(0.2), 0.003)
	return k


## Red extinguisher on a wall bracket: origin on the floor (bracket at 0.9 m), 0.55 m tall at y 0.7..1.25, sign above.
static func _fire_ext(_v: int) -> MeshKit:
	var k: MeshKit = K.kit()
	K.cy(k, K.P, 0, 0.7, 0.05, 0.075, 0.42, Color("c4251f"), 12, 0.02)
	K.cy(k, K.P, 0, 1.12, 0.05, 0.03, 0.06, Color("222222"), 8)
	K.blk(k, K.P, 0, 1.17, 0.05, 0.1, 0.02, 0.025, Color("222222"), 0.005)
	K.blk(k, K.P, 0, 0.88, 0.0, 0.17, 0.04, 0.02, Color("333333"), 0.004)
	k.tube(K.P, [Vector3(0.03, 1.12, 0.07), Vector3(0.1, 1.0, 0.1), Vector3(0.09, 0.84, 0.09)], 0.008, 5, Color("151515"))
	K.face(k, K.M, -0.1, 1.45, 0.1, 1.65, 0.014, Color("c4251f"))
	K.face(k, K.M, -0.07, 1.48, 0.07, 1.62, 0.016, Color("f4f4f0"))
	return k


## Exit sign over a door: green lamp box 0.5 x 0.2, hangs at origin (centre), facing +Z.
static func _exit_sign(_v: int) -> MeshKit:
	var k: MeshKit = K.kit()
	k.box(K.P, Vector3.ZERO, Vector3(0.5, 0.2, 0.08), 0.01, Color("1a1a1a"))
	k.box(K.GRN, Vector3(0, 0, 0.042), Vector3(0.46, 0.16, 0.006), 0.0)
	K.blk(k, K.P, 0, 0.1, -0.02, 0.03, 0.06, 0.03, Color("222222"), 0.0)
	return k


## CCTV dome camera on a bracket, 0.25 m, origin at the wall mount point, looks along +Z.
static func _cctv(_v: int) -> MeshKit:
	var k: MeshKit = K.kit()
	k.box(K.P, Vector3(0, 0, 0.02), Vector3(0.12, 0.12, 0.04), 0.01, Color("c8ccd2"))
	k.box(K.P, Vector3(0, 0, 0.16), Vector3(0.05, 0.05, 0.2), 0.01, Color("c8ccd2"))
	k.box(K.P, Vector3(0, -0.02, 0.3), Vector3(0.12, 0.11, 0.26), 0.02, Color("e6e8ea"))
	k.cyl(K.GLS, 0.045, 0.02, 8, Color("152030"), Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, -0.02, 0.435)))
	k.box(K.RED, Vector3(0.04, 0.025, 0.431), Vector3(0.012, 0.012, 0.006), 0.0)
	return k


## A-frame sandwich board, 0.6 wide x 1.0 high, two chalkboard faces (front +Z) on wooden legs; v 0 chalk, 1 yellow, 2 navy.
static func _sandwich(v: int) -> MeshKit:
	var k: MeshKit = K.kit()
	var panel: Color = [Color("23302b"), Color("f2c418"), Color("1d2b57")][clampi(v, 0, 2)]
	for s: float in [1.0, -1.0]:
		var b: Basis = Basis(Vector3.RIGHT, s * -0.2)
		K.blkt(k, K.M, Vector3(0, 0.5, s * 0.14), Vector3(0.6, 0.9, 0.025), b, K.WOOD, 0.008)
		K.blkt(k, K.M, Vector3(0, 0.5, s * 0.148 + (0.012 * s)), Vector3(0.52, 0.78, 0.01), b, panel, 0.003)
	K.blk(k, K.P, 0, 0.93, 0, 0.62, 0.05, 0.1, Color("6a4a2a"), 0.01)
	return k


## 200 l oil drum 0.58 dia x 0.88 high with rolling hoops; v colour: 0 blue, 1 red, 2 green, 3 rusty grey.
static func _barrel(v: int) -> MeshKit:
	var k: MeshKit = K.kit()
	var col: Color = [Color("2f5fb0"), Color("b02a24"), Color("2f8a58"), Color("7a7468")][v % 4]
	K.cy(k, K.P, 0, 0, 0, 0.29, 0.88, col, 14, 0.02)
	for yy: float in [0.2, 0.45, 0.7]:
		K.cy(k, K.P, 0, yy, 0, 0.298, 0.035, col.darkened(0.25), 14)
	K.cy(k, K.P, 0.1, 0.88, 0.05, 0.04, 0.02, Color("222222"), 8)
	return k


## Small plastic waste bin 0.28 dia x 0.36 high (office bin), with a crumpled paper or two.
static func _bin_small(_v: int) -> MeshKit:
	var k: MeshKit = K.kit()
	k.lathe(K.P, [Vector2(0, 0), Vector2(0.12, 0), Vector2(0.15, 0.36), Vector2(0.13, 0.36), Vector2(0.0, 0.05)], 12, Color("3a3f48"))
	K.ball(k, K.M, Vector3(0.03, 0.38, 0.02), Vector3(0.06, 0.05, 0.06), Color("f0ece0"), 0.3, 3.0)
	K.ball(k, K.M, Vector3(-0.05, 0.36, -0.03), Vector3(0.05, 0.05, 0.05), Color("e6e0d0"), 0.3, 5.0)
	return k


## Mug 0.09 dia x 0.1 high with handle; v colour index.
static func _mug(v: int) -> MeshKit:
	var k: MeshKit = K.kit()
	var col: Color = K.BRIGHT[v % K.BRIGHT.size()]
	k.lathe(K.M, [Vector2(0, 0), Vector2(0.04, 0), Vector2(0.045, 0.1), Vector2(0.038, 0.1), Vector2(0.0, 0.01)], 10, col)
	k.tube(K.M, [Vector3(0.044, 0.085, 0), Vector3(0.075, 0.08, 0), Vector3(0.075, 0.03, 0), Vector3(0.043, 0.02, 0)], 0.007, 4, col)
	return k


## Plush toy 0.3 m (v 0 bear, 1 caped hero doll, 2 tiny Collector doll with a gold crown).
static func _plush(v: int) -> MeshKit:
	var k: MeshKit = K.kit()
	var fur: Color = [Color("a8773d"), Color("2f6fd6"), Color("e9c9a0")][v % 3]
	K.ball(k, K.M, Vector3(0, 0.1, 0), Vector3(0.09, 0.1, 0.08), fur)
	K.ball(k, K.M, Vector3(0, 0.25, 0), Vector3(0.075, 0.07, 0.07), fur.lightened(0.1))
	for s: float in [-1.0, 1.0]:
		K.ball(k, K.M, Vector3(s * 0.065, 0.31, 0), Vector3(0.03, 0.03, 0.02), fur)
		K.ball(k, K.M, Vector3(s * 0.1, 0.13, 0.02), Vector3(0.035, 0.07, 0.035), fur)
		K.blk(k, K.M, s * 0.03, 0.26, 0.062, 0.014, 0.014, 0.01, Color("111111"), 0.0)
	if v == 1:
		K.blkt(k, K.M, Vector3(0, 0.15, -0.075), Vector3(0.2, 0.2, 0.01), Basis(Vector3.RIGHT, 0.12), Color("d93a3a"), 0.003)
	if v == 2:
		K.cy(k, K.P, 0, 0.315, 0, 0.055, 0.04, K.GOLD, 8)
		K.blk(k, K.M, 0, 0.225, 0.07, 0.07, 0.012, 0.01, Color("3a2a1a"), 0.0) # moustache
	return k


## Round wall clock 0.5 m with a face at the origin looking +Z; v 0 plain, 1 stuck at 8:00 (gala o'clock).
static func _wall_clock(_v: int) -> MeshKit:
	var k: MeshKit = K.kit()
	k.cyl(K.P, 0.25, 0.05, 20, Color("1a1a1a"), Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0, 0.05)))
	k.cyl(K.M, 0.22, 0.01, 20, Color("f2eee0"), Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0, 0.054)))
	K.blkt(k, K.P, Vector3(0, 0.07, 0.06), Vector3(0.012, 0.15, 0.006), Basis.IDENTITY, Color("111111"), 0.0)
	K.blkt(k, K.P, Vector3(-0.05, 0.0, 0.062), Vector3(0.1, 0.012, 0.006), Basis.IDENTITY, Color("111111"), 0.0)
	return k
