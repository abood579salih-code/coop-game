class_name StoryPropsMuseum
extends RefCounted
## Gallery, atrium, lobby, gift shop, cells and vault props.

const K = preload("res://art/props/story_kit.gd")


static func build(kind: String, v: int) -> MeshKit:
	match kind:
		"artifact": return _artifact(v)
		"podium": return _podium(v)
		"wet_sign": return _wet_sign(v)
		"guestbook": return _guestbook(v)
		"brass_plaque": return _brass_plaque(v)
		"mannequin": return _mannequin(v)
		"cutout": return _cutout(v)
		"spot_stand": return _spot_stand(v)
	return null


## Fake famous-hero artifacts, origin on the plinth top (y = 1.06). v: 0 round shield, 1 caped mannequin, 2 helmet, 3 golden
## boots, 4 lightning bolt, 5 goggles and gloves, 6 golden gauntlet, 7 the Collector's own crown on a cushion.
static func _artifact(v: int) -> MeshKit:
	var k: MeshKit = K.kit()
	match v:
		0:
			var rot: Basis = Basis(Vector3.RIGHT, PI * 0.5)
			var rings: Array = [[0.42, Color("c8283a"), 0.0], [0.34, Color("f2f2ee"), 0.012], [0.26, Color("c8283a"), 0.024], [0.18, Color("2a4fa8"), 0.036]]
			for r: Array in rings:
				k.cyl(K.P, float(r[0]), 0.03 + float(r[2]), 24, r[1], Transform3D(rot, Vector3(0, 0.55, 0.03)))
			k.cyl(K.P, 0.18, 0.05, 24, Color("2a4fa8"), Transform3D(rot, Vector3(0, 0.55, 0.075)))
			# five-point star: five thin diamonds
			for i: int in 5:
				var a: float = float(i) / 5.0 * TAU + PI * 0.5
				K.blkt(k, K.P, Vector3(cos(a) * 0.07, 0.55 + sin(a) * 0.07, 0.108), Vector3(0.045, 0.16, 0.008), Basis(Vector3.BACK, a - PI * 0.5), Color("f2f2ee"), 0.0)
			K.blkt(k, K.P, Vector3(0, 0.12, -0.06), Vector3(0.08, 0.28, 0.04), Basis(Vector3.RIGHT, -0.3), Color("2b2b2b"), 0.01)
			K.blk(k, K.P, 0, 0.0, 0, 0.3, 0.03, 0.2, Color("2b2b2b"), 0.01)
		1:
			K.blk(k, K.P, 0, 0, 0, 0.36, 0.03, 0.3, Color("1a1a1a"), 0.01)
			K.cy(k, K.P, 0, 0.03, 0, 0.018, 0.36, Color("1a1a1a"), 8)
			K.blk(k, K.M, 0, 0.38, 0, 0.34, 0.58, 0.2, Color("efe2c8"), 0.07)
			K.ball(k, K.M, Vector3(0, 1.05, 0), Vector3(0.085, 0.11, 0.09), Color("efe2c8"))
			# the cape: three pleated panels from the shoulders, with a gold clasp
			for i: int in 3:
				var cx: float = -0.17 + 0.17 * float(i)
				K.blkt(k, K.M, Vector3(cx, 0.62, -0.17 - 0.015 * float(i % 2)), Vector3(0.17, 0.95, 0.02), Basis(Vector3.RIGHT, -0.16 + 0.05 * float(i % 2)), Color("c8283a").lightened(0.1 * float(i % 2)), 0.004)
			K.blk(k, K.P, 0, 0.88, 0.1, 0.06, 0.06, 0.02, K.GOLD, 0.01)
		2:
			K.blk(k, K.P, 0, 0, 0, 0.3, 0.03, 0.3, Color("2b2b2b"), 0.01)
			K.cy(k, K.P, 0, 0.03, 0, 0.02, 0.38, Color("2b2b2b"), 8)
			K.ball(k, K.P, Vector3(0, 0.62, 0), Vector3(0.23, 0.23, 0.25), Color("2a4fa8"))
			K.blk(k, K.P, 0, 0.7, 0.0, 0.03, 0.2, 0.34, K.GOLD, 0.01)
			K.blk(k, K.P, 0, 0.58, 0.215, 0.3, 0.07, 0.05, Color("10151c"), 0.015)
		3:
			for s: float in [-1.0, 1.0]:
				K.blk(k, K.P, s * 0.17, 0.0, 0.0, 0.14, 0.46, 0.15, K.GOLD, 0.03)
				K.blk(k, K.P, s * 0.17, 0.0, 0.1, 0.14, 0.1, 0.28, K.GOLD, 0.03)
				K.blk(k, K.P, s * 0.17, 0.46, 0.0, 0.18, 0.1, 0.2, K.GOLD.lightened(0.15), 0.025)
				K.blk(k, K.P, s * 0.17, 0.0, 0.1, 0.15, 0.02, 0.29, Color("7a5a14"), 0.005)
		4:
			var zig: Array = [Vector3(0.12, 1.0, 0), Vector3(-0.05, 0.62, 0), Vector3(0.1, 0.6, 0), Vector3(-0.12, 0.12, 0)]
			for i: int in 3:
				var a: Vector3 = zig[i]
				var b: Vector3 = zig[i + 1]
				var d: Vector3 = b - a
				K.blkt(k, K.P, (a + b) * 0.5, Vector3(0.12, d.length(), 0.06), Basis(Vector3.BACK, -atan2(d.x, d.y)), Color("f4cc20"), 0.012)
			K.blk(k, K.P, 0, 0, 0, 0.34, 0.04, 0.24, Color("2b2b2b"), 0.01)
		5:
			K.blk(k, K.M, 0, 0, 0, 0.5, 0.02, 0.3, Color("c8283a"), 0.005)
			for s: float in [-1.0, 1.0]:
				K.cy(k, K.GLS, s * 0.09, 0.15, 0.05, 0.075, 0.1, Color("7ad0ff"), 12)
				K.cyz(k, K.P, Vector3(s * 0.09, 0.2, 0.0), 0.085, 0.12, Color("8a5a2a"), 12)
				K.blk(k, K.M, s * 0.2, 0.02, -0.05, 0.1, 0.05, 0.14, Color("2a2a2a"), 0.02)
			K.blk(k, K.M, 0, 0.17, -0.02, 0.18, 0.025, 0.02, Color("2a2a2a"), 0.005)
		6:
			K.blk(k, K.P, 0, 0, 0, 0.3, 0.03, 0.3, Color("2b2b2b"), 0.01)
			K.blk(k, K.P, 0, 0.03, 0, 0.2, 0.3, 0.2, K.GOLD, 0.04)
			K.blk(k, K.P, 0, 0.33, 0, 0.26, 0.3, 0.22, K.GOLD.lightened(0.1), 0.05)
			for i: int in 4:
				K.blk(k, K.P, -0.09 + 0.06 * float(i), 0.5, 0.09, 0.052, 0.22, 0.08, K.GOLD.lightened(0.18), 0.02)
			K.blk(k, K.P, 0.17, 0.4, 0.0, 0.06, 0.14, 0.08, K.GOLD.lightened(0.18), 0.02)
		7:
			K.blk(k, K.M, 0, 0, 0, 0.5, 0.12, 0.4, Color("8a1d2a"), 0.05)
			K.ball(k, K.M, Vector3(0, 0.12, 0), Vector3(0.22, 0.04, 0.17), Color("a82838"))
			k.torus(K.P, 0.15, 0.025, 20, 6, K.GOLD, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0.2, 0)))
			for i: int in 9:
				var a: float = float(i) / 9.0 * TAU
				K.blkt(k, K.P, Vector3(cos(a) * 0.15, 0.28, sin(a) * 0.15), Vector3(0.05, 0.16, 0.025), Basis(Vector3.UP, -a + PI * 0.5), K.GOLD.lightened(0.1), 0.006)
				K.sph(k, K.P, Vector3(cos(a) * 0.15, 0.37, sin(a) * 0.15), 0.017, Color("d93a3a") if i % 3 == 0 else K.GOLD)
	return k


## Lectern 0.6 wide x 0.5 deep x 1.15 high with a slanted top, a goose-neck mic and a brass crest; front is +Z.
static func _podium(_v: int) -> MeshKit:
	var k: MeshKit = K.kit()
	K.blk(k, K.M, 0, 0, 0, 0.56, 0.1, 0.42, K.WOOD_D, 0.015)
	K.blk(k, K.M, 0, 0.1, 0, 0.48, 0.85, 0.34, K.WOOD, 0.02)
	K.blkt(k, K.M, Vector3(0, 1.0, 0), Vector3(0.62, 0.05, 0.52), Basis(Vector3.RIGHT, -0.28), K.WOOD_D, 0.012)
	K.cy(k, K.P, 0, 0.55, 0.176, 0.07, 0.006, K.GOLD, 14)
	K.blk(k, K.P, 0, 0.5, 0.177, 0.05, 0.1, 0.008, K.GOLD, 0.0)
	k.tube(K.P, [Vector3(0.18, 1.02, 0.0), Vector3(0.18, 1.18, 0.0), Vector3(0.12, 1.28, 0.1), Vector3(0.06, 1.28, 0.15)], 0.006, 5, Color("151515"))
	K.sph(k, K.P, Vector3(0.05, 1.28, 0.16), 0.022, Color("1a1a1a"))
	return k


## Yellow "wet floor" A-frame 0.3 x 0.65 high.
static func _wet_sign(_v: int) -> MeshKit:
	var k: MeshKit = K.kit()
	for s: float in [1.0, -1.0]:
		var b: Basis = Basis(Vector3.RIGHT, s * -0.25)
		K.blkt(k, K.P, Vector3(0, 0.33, s * 0.1), Vector3(0.3, 0.6, 0.02), b, Color("f2c418"), 0.008)
		K.blkt(k, K.P, Vector3(0, 0.34, s * 0.108), Vector3(0.14, 0.22, 0.004), b, Color("151515"), 0.0)
	K.blk(k, K.P, 0, 0.6, 0, 0.3, 0.04, 0.04, Color("f2c418"), 0.01)
	return k


## Visitor book on a 1.0 m pedestal with an open ledger and a chained pen; faces +Z.
static func _guestbook(_v: int) -> MeshKit:
	var k: MeshKit = K.kit()
	K.cy(k, K.P, 0, 0, 0, 0.17, 0.05, Color("2b2b2b"), 12)
	K.cy(k, K.P, 0, 0.05, 0, 0.05, 0.85, K.GOLD, 10)
	K.blkt(k, K.M, Vector3(0, 0.96, 0), Vector3(0.56, 0.03, 0.4), Basis(Vector3.RIGHT, -0.3), Color("6a1c24"), 0.01)
	K.blkt(k, K.M, Vector3(0, 0.985, 0), Vector3(0.5, 0.012, 0.34), Basis(Vector3.RIGHT, -0.3), Color("f2ead2"), 0.0)
	K.blkt(k, K.M, Vector3(0, 0.99, 0.0), Vector3(0.006, 0.014, 0.34), Basis(Vector3.RIGHT, -0.3), Color("7a6a50"), 0.0)
	k.tube(K.P, [Vector3(0.3, 0.98, 0.1), Vector3(0.36, 0.94, 0.14), Vector3(0.36, 0.7, 0.14)], 0.004, 4, Color("999999"))
	return k


## Brass wall plaque, origin at its centre, 1.6 x 0.55, face +Z, with a crack running through it and four screws.
## v 0 = BORROWED (cracked), 1 = clean.
static func _brass_plaque(v: int) -> MeshKit:
	var k: MeshKit = K.kit()
	k.box(K.P, Vector3.ZERO, Vector3(1.7, 0.62, 0.05), 0.02, Color("5a3a1a"))
	k.box(K.P, Vector3(0, 0, 0.022), Vector3(1.6, 0.52, 0.02), 0.01, Color("b8902e"))
	k.box(K.P, Vector3(0, 0, 0.034), Vector3(1.5, 0.42, 0.006), 0.004, Color("cfa63c"))
	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			K.cy(k, K.P, sx * 0.76, sy * 0.25, 0.034, 0.018, 0.012, Color("7a5a14"), 8)
	if v == 0:
		var pts: Array = [Vector3(-0.18, 0.26, 0.04), Vector3(-0.1, 0.12, 0.04), Vector3(-0.2, -0.02, 0.04), Vector3(-0.06, -0.12, 0.04), Vector3(-0.14, -0.26, 0.04)]
		for i: int in pts.size() - 1:
			var a: Vector3 = pts[i]
			var b: Vector3 = pts[i + 1]
			var d: Vector3 = b - a
			K.blkt(k, K.P, (a + b) * 0.5, Vector3(0.012, d.length(), 0.006), Basis(Vector3.BACK, -atan2(d.x, d.y)), Color("1c1208"), 0.0)
	return k


## Shop-window style mannequin 1.75 m: torso, neck, bald head, limbs on a base plate; v 0 plain, 1 wears a cape and a mask.
static func _mannequin(v: int) -> MeshKit:
	var k: MeshKit = K.kit()
	var skin: Color = Color("e6dccb")
	K.cy(k, K.P, 0, 0, 0, 0.22, 0.03, Color("222222"), 12)
	K.cy(k, K.P, 0, 0.03, 0, 0.02, 0.8, Color("222222"), 8)
	K.blk(k, K.M, 0, 0.78, 0, 0.3, 0.6, 0.18, skin, 0.07)
	for s: float in [-1.0, 1.0]:
		K.blk(k, K.M, s * 0.1, 0.1, 0, 0.1, 0.72, 0.1, skin, 0.03)
		K.blkt(k, K.M, Vector3(s * 0.23, 1.2, 0), Vector3(0.08, 0.5, 0.08), Basis(Vector3.BACK, s * 0.12), skin, 0.03)
	K.blk(k, K.M, 0, 1.38, 0, 0.07, 0.1, 0.07, skin, 0.02)
	K.ball(k, K.M, Vector3(0, 1.58, 0), Vector3(0.1, 0.14, 0.11), skin)
	if v == 1:
		K.blk(k, K.M, 0, 1.54, 0.09, 0.2, 0.06, 0.03, Color("c8283a"), 0.01)
		K.blkt(k, K.M, Vector3(0, 1.0, -0.14), Vector3(0.46, 1.0, 0.025), Basis(Vector3.RIGHT, -0.1), Color("2a4fa8"), 0.006)
		K.blk(k, K.P, 0, 0.92, 0.0, 0.34, 0.07, 0.2, Color("f4cc20"), 0.02)
	return k


## Cardboard standee, 1.8 m, front +Z. v 0 = the Collector waving (crown, cape, big moustache), v 1 = a tiny hero "your face here".
static func _cutout(v: int) -> MeshKit:
	var k: MeshKit = K.kit()
	var card: Color = Color("c9a46a")
	K.blk(k, K.M, 0, 0, -0.15, 0.3, 0.03, 0.4, K.CARD_D, 0.005)
	K.blkt(k, K.M, Vector3(0, 0.55, -0.09), Vector3(0.06, 1.1, 0.03), Basis(Vector3.RIGHT, 0.12), K.CARD_D, 0.004)
	if v == 0:
		K.blk(k, K.M, 0, 0.05, 0, 0.6, 1.0, 0.025, Color("5a2a6a"), 0.006) # robe
		K.blk(k, K.M, 0, 0.9, 0, 0.64, 0.5, 0.025, Color("7a3a8a"), 0.006)
		K.blk(k, K.M, 0, 0.05, 0.014, 0.3, 0.9, 0.006, Color("8a1d2a"), 0.0) # cape lining stripe
		K.blk(k, K.M, 0, 0.98, 0.014, 0.18, 0.22, 0.008, Color("f0c020"), 0.0) # medal sash
		K.ball(k, K.M, Vector3(0, 1.55, 0.0), Vector3(0.2, 0.22, 0.015), Color("f0cfa8"))
		K.blk(k, K.M, 0, 1.5, 0.012, 0.28, 0.06, 0.006, Color("2a1a10"), 0.0) # moustache
		K.blk(k, K.M, 0, 1.58, 0.012, 0.24, 0.04, 0.006, Color("f4f4f0"), 0.0) # smug eyes
		K.cy(k, K.P, 0, 1.72, 0, 0.14, 0.1, K.GOLD, 10)
		for i: int in 5:
			K.blk(k, K.P, -0.12 + 0.06 * float(i), 1.8, 0, 0.045, 0.08, 0.02, K.GOLD, 0.0)
		K.blkt(k, K.M, Vector3(0.43, 1.35, 0), Vector3(0.1, 0.48, 0.025), Basis(Vector3.BACK, -0.7), Color("5a2a6a"), 0.004) # waving arm
		K.ball(k, K.M, Vector3(0.62, 1.58, 0), Vector3(0.07, 0.07, 0.015), Color("f0cfa8"))
	else:
		K.blk(k, K.M, 0, 0.0, 0, 0.5, 1.1, 0.025, Color("2a4fa8"), 0.006)
		K.blk(k, K.M, 0, 1.1, 0, 0.5, 0.45, 0.025, Color("c8283a"), 0.006)
		K.blk(k, K.M, 0, 1.6, 0, 0.5, 0.4, 0.025, card, 0.006) # empty face hole
		K.blk(k, K.M, 0, 1.64, 0.014, 0.34, 0.3, 0.006, Color("1a1a1a"), 0.0)
	return k


## Photographer's stand with a big warm spotlight, 2.1 m tall, head aimed along +Z and tilted down; for the Collector's podium.
static func _spot_stand(_v: int) -> MeshKit:
	var k: MeshKit = K.kit()
	for i: int in 3:
		var a: float = float(i) / 3.0 * TAU + 0.4
		k.tube(K.P, [Vector3(0, 1.5, 0), Vector3(cos(a) * 0.3, 0.0, sin(a) * 0.3)], 0.014, 5, Color("2a2a2a"))
	K.cy(k, K.P, 0, 1.4, 0, 0.025, 0.7, Color("2a2a2a"), 8)
	var tilt: Basis = Basis(Vector3.RIGHT, 0.45)
	K.blkt(k, K.P, Vector3(0, 2.1, 0.1), Vector3(0.34, 0.34, 0.32), tilt, Color("1c1c20"), 0.04)
	K.blkt(k, K.WARM, Vector3(0, 2.07, 0.27), Vector3(0.26, 0.26, 0.012), tilt, Color.WHITE, 0.0)
	for s: float in [-1.0, 1.0]:
		K.blk(k, K.P, s * 0.2, 2.0, 0.06, 0.03, 0.22, 0.04, Color("2a2a2a"), 0.005)
	return k
