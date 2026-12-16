class_name StoryPropsOutdoor
extends RefCounted
## Terrace, roof and street props.

const K = preload("res://art/props/story_kit.gd")


static func build(kind: String, v: int) -> MeshKit:
	match kind:
		"patio_table": return _patio_table(v)
		"patio_chair": return _patio_chair(v)
		"umbrella": return _umbrella(v)
		"string_lights": return _string_lights(v)
		"gala_cake": return _gala_cake(v)
		"patio_heater": return _patio_heater(v)
		"ice_bucket": return _ice_bucket(v)
		"vent_pipe": return _vent_pipe(v)
		"ac_unit": return _ac_unit(v)
		"antenna": return _antenna(v)
		"water_tank": return _water_tank(v)
		"deck_chair": return _deck_chair(v)
		"sat_dish": return _sat_dish(v)
		"cooler": return _cooler(v)
		"chimney": return _chimney(v)
		"bus_shelter": return _bus_shelter(v)
		"mailbox": return _mailbox(v)
		"parking_meter": return _parking_meter(v)
		"poster_pillar": return _poster_pillar(v)
		"food_cart": return _food_cart(v)
		"trash_bags": return _trash_bags(v)
		"searchlight": return _searchlight(v)
		"red_carpet": return _red_carpet(v)
		"street_planter": return _street_planter(v)
		"laundry_cart": return _laundry_cart(v)
		"poster": return _poster(v)
		"festoon_pole": return _festoon_pole(v)
	return null


## Round patio table 0.9 dia x 0.74 with a cloth, a candle jar, two half-drunk flutes; v 1 has a spilled bottle.
static func _patio_table(v: int) -> MeshKit:
	var k: MeshKit = K.kit()
	K.cy(k, K.P, 0, 0, 0, 0.22, 0.03, Color("2a2a2e"), 12)
	K.cy(k, K.P, 0, 0.03, 0, 0.035, 0.68, Color("2a2a2e"), 8)
	K.cy(k, K.P, 0, 0.7, 0, 0.46, 0.03, Color("2a2a2e"), 18, 0.01)
	k.lathe(K.M, [Vector2(0, 0.745), Vector2(0.5, 0.745), Vector2(0.52, 0.68), Vector2(0.5, 0.5), Vector2(0.0, 0.5)], 18, Color("f4f0e4"))
	K.cy(k, K.GLS, 0.05, 0.745, 0.1, 0.04, 0.07, Color("f0c880"), 8)
	K.cy(k, K.WARM, 0.05, 0.8, 0.1, 0.012, 0.005, Color.WHITE, 6)
	for s: float in [-1.0, 1.0]:
		K.cy(k, K.GLS, -0.12, 0.745, s * 0.14, 0.025, 0.14, Color("f0e8b0"), 8)
	if v == 1:
		k.cyl(K.GLS, 0.035, 0.28, 8, Color("2a6a3a"), Transform3D(Basis(Vector3.BACK, PI * 0.5) * Basis(Vector3.UP, 0.4), Vector3(0.25, 0.78, -0.15)))
		K.blk(k, K.M, 0.3, 0.745, -0.1, 0.2, 0.004, 0.14, Color("e8d890"), 0.0)
	return k


## Metal bistro chair 0.45 x 0.45 x 0.85, seat 0.45, back +/- 0.8 behind (front +Z); v 0 green, 1 white.
static func _patio_chair(v: int) -> MeshKit:
	var k: MeshKit = K.kit()
	var c: Color = Color("2f6a4a") if v == 0 else Color("e8e8e4")
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			K.blk(k, K.P, sx * 0.2, 0, sz * 0.2, 0.025, 0.45 if sz > 0.0 else 0.85, 0.025, c, 0.003)
	K.blk(k, K.P, 0, 0.45, 0, 0.44, 0.03, 0.44, c, 0.01)
	K.blk(k, K.P, 0, 0.62, -0.2, 0.42, 0.18, 0.02, c, 0.008)
	K.blk(k, K.P, 0, 0.8, -0.2, 0.44, 0.03, 0.03, c, 0.008)
	return k


## Parasol: pole 2.4 m, 2.6 m wide eight-panel canopy in two colours, a gold finial. v selects colours (0 red/white, 1 navy/gold).
static func _umbrella(v: int) -> MeshKit:
	var k: MeshKit = K.kit()
	var a: Color = [Color("c8283a"), Color("1b2a5e")][v % 2]
	var b: Color = [Color("f4f0e4"), K.GOLD][v % 2]
	K.cy(k, K.P, 0, 0, 0, 0.3, 0.06, Color("4a4a50"), 14)
	K.cy(k, K.P, 0, 0.06, 0, 0.03, 2.3, Color("e8e3da"), 8)
	for i: int in 8:
		var a0: float = float(i) / 8.0 * TAU
		var a1: float = float(i + 1) / 8.0 * TAU
		var c: Color = a if i % 2 == 0 else b
		var top: Vector3 = Vector3(0, 2.62, 0)
		var p0: Vector3 = Vector3(cos(a0) * 1.3, 2.18, sin(a0) * 1.3)
		var p1: Vector3 = Vector3(cos(a1) * 1.3, 2.18, sin(a1) * 1.3)
		var m: Vector3 = Vector3(cos((a0 + a1) * 0.5) * 0.7, 2.5, sin((a0 + a1) * 0.5) * 0.7)
		k.tri(K.M, top, p0, m, c, Vector3.UP)
		k.tri(K.M, top, m, p1, c, Vector3.UP)
		k.tri(K.M, m, p0, p1, c, Vector3.UP)
		k.tri(K.M, top, m, p0, c.darkened(0.3), Vector3.DOWN)
		k.tri(K.M, top, p1, m, c.darkened(0.3), Vector3.DOWN)
		k.tri(K.M, m, p1, p0, c.darkened(0.3), Vector3.DOWN)
	K.sph(k, K.P, Vector3(0, 2.66, 0), 0.04, K.GOLD)
	return k


## String of festoon lights, 4 m span along +X from the origin (hanging 2.6 m high at both ends), 9 warm bulbs on a sagging wire.
static func _string_lights(v: int) -> MeshKit:
	var k: MeshKit = K.kit()
	var span: float = 4.0 + 1.0 * float(v)
	var pts: Array = []
	for i: int in 13:
		var t: float = float(i) / 12.0
		pts.append(Vector3(span * t, -0.35 * sin(t * PI), 0))
	k.tube(K.M, pts, 0.008, 4, Color("1a1a1a"))
	for i: int in 10:
		var t: float = (float(i) + 0.5) / 10.0
		var c: Vector3 = Vector3(span * t, -0.35 * sin(t * PI) - 0.07, 0)
		K.sph(k, K.WARM, c, 0.04, Color.WHITE)
	return k


## Half-eaten three-tier gala cake 0.6 dia x 0.5 on a stand: pink and cream tiers, a wedge cut out, a gold "1", candles, a fork
## stuck in the top and a crown topper (the Collector insisted). Origin on the table top.
static func _gala_cake(_v: int) -> MeshKit:
	var k: MeshKit = K.kit()
	K.cy(k, K.P, 0, 0, 0, 0.32, 0.03, Color("d9d9d4"), 16)
	K.cy(k, K.P, 0, 0.03, 0, 0.06, 0.1, Color("d9d9d4"), 8)
	K.cy(k, K.P, 0, 0.13, 0, 0.34, 0.02, Color("d9d9d4"), 18)
	var tiers: Array[Array] = [[0.28, 0.15, Color("f4c8d4")], [0.2, 0.14, Color("f8f0e0")], [0.13, 0.12, Color("f4c8d4")]]
	var y: float = 0.15
	for t: Array in tiers:
		K.cy(k, K.M, 0, y, 0, float(t[0]), float(t[1]), t[2], 18, 0.02)
		K.cy(k, K.M, 0, y + float(t[1]) - 0.02, 0, float(t[0]) + 0.012, 0.03, Color("ffffff"), 18)
		y += float(t[1])
	# the missing wedge: dark sponge showing, cut faces
	K.blk(k, K.M, 0.2, 0.15, 0.0, 0.18, 0.15, 0.26, Color("b88a5a"), 0.01)
	K.blk(k, K.M, 0.2, 0.3, 0.0, 0.12, 0.14, 0.2, Color("b88a5a"), 0.01)
	K.blk(k, K.M, 0.2, 0.28, 0.0, 0.14, 0.02, 0.2, Color("f4f4f0"), 0.0)
	for i: int in 5:
		var a: float = float(i) / 5.0 * TAU
		K.cy(k, K.M, cos(a) * 0.09, y, sin(a) * 0.09, 0.008, 0.07, Color("f4f4f0"), 5)
		K.cy(k, K.WARM, cos(a) * 0.09, y + 0.07, sin(a) * 0.09, 0.008, 0.015, Color.WHITE, 5)
	K.cy(k, K.P, -0.1, y, 0.04, 0.012, 0.1, Color("c8ccd2"), 6)
	K.blkt(k, K.P, Vector3(0.2, 0.18, 0.28), Vector3(0.03, 0.01, 0.16), Basis.IDENTITY, Color("c8ccd2"), 0.0)
	K.cy(k, K.P, 0.0, y, 0.0, 0.05, 0.05, K.GOLD, 8)
	return k


## Gas patio heater 0.7 dia hood on a 2.2 m pole with a heavy round foot (glowing red ring under the hood).
static func _patio_heater(_v: int) -> MeshKit:
	var k: MeshKit = K.kit()
	K.cy(k, K.P, 0, 0, 0, 0.3, 0.05, Color("2a2a2e"), 14)
	K.cy(k, K.P, 0, 0.05, 0, 0.1, 0.8, Color("c8ccd2"), 12, 0.02)
	K.cy(k, K.P, 0, 0.85, 0, 0.035, 1.35, Color("c8ccd2"), 8)
	k.lathe(K.P, [Vector2(0.0, 2.35), Vector2(0.16, 2.3), Vector2(0.36, 2.1), Vector2(0.3, 2.08), Vector2(0.0, 2.15)], 16, Color("c8ccd2"))
	k.torus(K.RED, 0.19, 0.012, 14, 4, Color.WHITE, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 2.07, 0)))
	return k


## Ice bucket on a stand 0.3 dia x 1.0 with two champagne bottles (one popped), v 0.
static func _ice_bucket(_v: int) -> MeshKit:
	var k: MeshKit = K.kit()
	for i: int in 3:
		var a: float = float(i) / 3.0 * TAU
		k.tube(K.P, [Vector3(0, 0.7, 0), Vector3(cos(a) * 0.2, 0.0, sin(a) * 0.2)], 0.012, 4, Color("c8ccd2"))
	k.lathe(K.P, [Vector2(0, 0.7), Vector2(0.14, 0.7), Vector2(0.17, 1.0), Vector2(0.15, 1.0), Vector2(0.0, 0.74)], 14, Color("c8ccd2"))
	K.ball(k, K.M, Vector3(0, 0.98, 0), Vector3(0.14, 0.05, 0.14), Color("e8f4ff"), 0.2, 3.0)
	for s: float in [-1.0, 1.0]:
		var lean: Basis = Basis(Vector3.BACK, s * 0.25)
		K.blkt(k, K.GLS, Vector3(s * 0.05, 1.12, 0), Vector3(0.075, 0.34, 0.075), lean, Color("2a4a2a"), 0.02)
		K.blkt(k, K.P, Vector3(s * 0.06 + s * 0.04, 1.3, 0), Vector3(0.035, 0.08, 0.035), lean, K.GOLD, 0.005)
	return k


## Roof vent: a 0.45 dia pipe 1.1 m tall with a rain cap on struts (v 0), or a mushroom ventilator 0.9 dia (v 1).
static func _vent_pipe(v: int) -> MeshKit:
	var k: MeshKit = K.kit()
	if v == 0:
		K.cy(k, K.P, 0, 0, 0, 0.26, 0.12, Color("6a7078"), 14)
		K.cy(k, K.P, 0, 0.1, 0, 0.2, 0.9, Color("9aa0a8"), 14)
		for i: int in 4:
			var a: float = float(i) / 4.0 * TAU
			K.blk(k, K.P, cos(a) * 0.17, 1.0, sin(a) * 0.17, 0.03, 0.2, 0.03, Color("6a7078"), 0.0)
		k.lathe(K.P, [Vector2(0.0, 1.32), Vector2(0.3, 1.2), Vector2(0.34, 1.18), Vector2(0.0, 1.22)], 14, Color("9aa0a8"))
	else:
		K.cy(k, K.P, 0, 0, 0, 0.35, 0.1, Color("6a7078"), 14)
		K.cy(k, K.P, 0, 0.1, 0, 0.16, 0.5, Color("9aa0a8"), 12)
		k.lathe(K.P, [Vector2(0.0, 0.9), Vector2(0.2, 0.86), Vector2(0.45, 0.66), Vector2(0.48, 0.58), Vector2(0.0, 0.62)], 16, Color("b8bec6"))
	return k


## Rooftop air-conditioning unit 1.3 x 0.9 x 1.0: louvred sides, a fan grille on top with blades, a cable stub, a service panel;
## v 1 has a panel hanging open and a bird's nest on top.
static func _ac_unit(v: int) -> MeshKit:
	var k: MeshKit = K.kit()
	var body: Color = Color("c8ccd2")
	K.blk(k, K.P, 0, 0.12, 0, 1.3, 0.88, 0.9, body, 0.04)
	for sx: float in [-1.0, 1.0]:
		K.blk(k, K.P, sx * 0.55, 0, 0.3, 0.12, 0.12, 0.12, Color("55585e"), 0.01)
		K.blk(k, K.P, sx * 0.55, 0, -0.3, 0.12, 0.12, 0.12, Color("55585e"), 0.01)
	for i: int in 9:
		K.blk(k, K.P, 0, 0.28 + 0.08 * float(i), 0.452, 1.1, 0.012, 0.012, Color("7a8088"), 0.0)
	k.cyl(K.P, 0.33, 0.04, 16, Color("23262c"), Transform3D(Basis.IDENTITY, Vector3(0, 1.0, 0)))
	for i: int in 3:
		K.blkt(k, K.P, Vector3(0, 1.02, 0), Vector3(0.56, 0.01, 0.07), Basis(Vector3.UP, float(i) / 3.0 * PI + 0.3), Color("55585e"), 0.0)
	K.blk(k, K.P, 0.35, 0.5, 0.455, 0.3, 0.3, 0.012, Color("a8aeb6") if v == 0 else Color("7a8088"), 0.004)
	if v == 1:
		K.blkt(k, K.P, Vector3(0.6, 0.5, 0.58), Vector3(0.3, 0.3, 0.012), Basis(Vector3.UP, 1.2), Color("a8aeb6"), 0.004)
		K.ball(k, K.M, Vector3(-0.3, 1.1, 0.1), Vector3(0.14, 0.06, 0.14), Color("6a5a3a"), 0.3, 2.0)
	k.tube(K.M, [Vector3(-0.6, 0.3, 0.2), Vector3(-0.9, 0.05, 0.3), Vector3(-1.4, 0.02, 0.5)], 0.02, 5, Color("1a1a1a"))
	return k


## TV and radio mast 5.0 m: a thin pole on a tripod foot, three dipole cross-bars, a guy wire to each leg, a red tip lamp.
static func _antenna(_v: int) -> MeshKit:
	var k: MeshKit = K.kit()
	for i: int in 3:
		var a: float = float(i) / 3.0 * TAU
		k.tube(K.P, [Vector3(cos(a) * 0.6, 0.0, sin(a) * 0.6), Vector3(0, 1.0, 0)], 0.02, 5, Color("7a8088"))
		k.tube(K.M, [Vector3(cos(a) * 1.6, 0.0, sin(a) * 1.6), Vector3(0, 3.8, 0)], 0.004, 3, Color("2a2a2e"))
	K.cy(k, K.P, 0, 0.0, 0, 0.04, 5.0, Color("b8bec6"), 8)
	for i: int in 4:
		var y: float = 2.2 + 0.7 * float(i)
		var w: float = 1.3 - 0.22 * float(i)
		K.blkt(k, K.P, Vector3(0, y, 0), Vector3(w, 0.025, 0.025), Basis(Vector3.UP, float(i) * 0.4), Color("b8bec6"), 0.0)
	K.sph(k, K.RED, Vector3(0, 5.06, 0), 0.05, Color.WHITE)
	return k


## Water tank 1.8 dia x 2.2 on a steel stand (legs 1.1 m, ladder), wooden slats, iron hoops, conical lid; v 0.
static func _water_tank(_v: int) -> MeshKit:
	var k: MeshKit = K.kit()
	for i: int in 4:
		var a: float = float(i) / 4.0 * TAU + PI * 0.25
		K.blk(k, K.P, cos(a) * 0.75, 0, sin(a) * 0.75, 0.09, 1.2, 0.09, Color("3a3e46"), 0.01)
	K.cy(k, K.P, 0, 1.2, 0, 0.95, 0.08, Color("3a3e46"), 16)
	K.cy(k, K.M, 0, 1.28, 0, 0.9, 1.9, Color("8a6a46"), 20)
	for yy: float in [1.4, 2.0, 2.6]:
		K.cy(k, K.P, 0, yy, 0, 0.915, 0.05, Color("2a2a2e"), 20)
	k.lathe(K.M, [Vector2(0.0, 3.55), Vector2(0.92, 3.18), Vector2(0.0, 3.18)], 20, Color("5a4a3a"))
	K.cy(k, K.P, 0.0, 3.5, 0.0, 0.05, 0.1, Color("2a2a2e"), 8)
	for sz: float in [-0.2, 0.2]:
		K.blk(k, K.P, 1.02, 0.0, sz, 0.03, 3.1, 0.03, Color("3a3e46"), 0.0)
	for i: int in 12:
		K.blk(k, K.P, 1.02, 0.25 + 0.25 * float(i), 0.0, 0.03, 0.03, 0.4, Color("3a3e46"), 0.0)
	return k


## Striped canvas deck chair, folded open: 0.6 w x 1.0 deep x 0.9 high, wooden frame, blue-white stripes, a half-read newspaper.
static func _deck_chair(_v: int) -> MeshKit:
	var k: MeshKit = K.kit()
	var back: Basis = Basis(Vector3.RIGHT, -0.5)
	for sx: float in [-1.0, 1.0]:
		K.blkt(k, K.M, Vector3(sx * 0.28, 0.48, -0.3), Vector3(0.04, 1.0, 0.04), back, K.WOOD_L, 0.005)
		K.blkt(k, K.M, Vector3(sx * 0.28, 0.2, 0.28), Vector3(0.04, 0.4, 0.04), Basis(Vector3.RIGHT, 0.35), K.WOOD_L, 0.005)
		K.blk(k, K.M, sx * 0.28, 0.4, 0.0, 0.04, 0.04, 0.9, K.WOOD_L, 0.005)
	for i: int in 10:
		var c: Color = Color("2f6fd6") if i % 2 == 0 else Color("f4f4f0")
		var t: float = float(i) / 9.0
		var p: Vector3 = Vector3(0, 0.82 - 0.45 * t if t < 0.55 else 0.5 - 0.3 * (t - 0.55), -0.55 + 1.0 * t)
		K.blkt(k, K.M, p, Vector3(0.52, 0.01, 0.1), Basis(Vector3.RIGHT, -0.9 if t < 0.55 else 0.1), c, 0.0)
	K.blkt(k, K.M, Vector3(0.0, 0.52, 0.45), Vector3(0.3, 0.01, 0.2), Basis(Vector3.RIGHT, 0.2) * Basis(Vector3.UP, 0.3), Color("e8e3d0"), 0.0)
	return k


## Satellite dish 1.2 dia on a pole (0.9 m), aimed up and to +Z, with a feed arm.
static func _sat_dish(_v: int) -> MeshKit:
	var k: MeshKit = K.kit()
	K.cy(k, K.P, 0, 0, 0, 0.2, 0.04, Color("3a3e46"), 10)
	K.cy(k, K.P, 0, 0.04, 0, 0.035, 0.85, Color("9aa0a8"), 8)
	var tilt: Basis = Basis(Vector3.RIGHT, -0.9)
	k.lathe(K.P, [Vector2(0.0, 0.0), Vector2(0.3, 0.04), Vector2(0.6, 0.14), Vector2(0.58, 0.15), Vector2(0.0, 0.02)], 18, Color("e8ecf0"), Transform3D(tilt, Vector3(0, 1.1, 0.1)))
	k.tube(K.P, [Vector3(0, 1.1, 0.1), tilt * Vector3(0, 0.4, 0.0) + Vector3(0, 1.1, 0.1)], 0.012, 4, Color("3a3e46"))
	K.sph(k, K.P, tilt * Vector3(0, 0.42, 0.0) + Vector3(0, 1.1, 0.1), 0.04, Color("3a3e46"))
	return k


## Picnic cooler 0.6 x 0.35 x 0.4 with a lid, a rope handle and a stripe; v colour 0 red, 1 blue.
static func _cooler(v: int) -> MeshKit:
	var k: MeshKit = K.kit()
	var c: Color = [Color("c8283a"), Color("2f6fd6")][v % 2]
	K.blk(k, K.P, 0, 0, 0, 0.6, 0.34, 0.36, c, 0.03)
	K.blk(k, K.P, 0, 0.34, 0, 0.62, 0.06, 0.38, Color("f4f4f0"), 0.02)
	k.tube(K.M, [Vector3(-0.2, 0.4, 0), Vector3(-0.2, 0.52, 0), Vector3(0.2, 0.52, 0), Vector3(0.2, 0.4, 0)], 0.012, 4, Color("e8d8a0"))
	return k


## Brick chimney stack 0.8 x 0.8 x 2.0 with a stepped cap and two flue pots, soot streaks (dark vertical strips).
static func _chimney(_v: int) -> MeshKit:
	var k: MeshKit = K.kit()
	K.blk(k, K.M, 0, 0, 0, 0.8, 1.9, 0.8, Color("8a4a3a"), 0.01)
	for i: int in 7:
		K.blk(k, K.M, 0, 0.25 * float(i) + 0.2, 0.0, 0.82, 0.012, 0.82, Color("5a3a30"), 0.0)
	K.blk(k, K.M, 0, 1.9, 0, 0.96, 0.08, 0.96, Color("a8a49a"), 0.01)
	K.blk(k, K.M, 0, 1.98, 0, 0.88, 0.06, 0.88, Color("b8b4aa"), 0.01)
	for s: float in [-1.0, 1.0]:
		K.cy(k, K.M, s * 0.2, 2.04, 0, 0.1, 0.4, Color("b8663a"), 10, 0.01)
	return k


## Bus shelter 2.6 w x 1.2 d x 2.5: glass back and sides in a steel frame, a roof with an ad panel (lit), a bench, a timetable. The
## open side faces +Z. v 0.
static func _bus_shelter(_v: int) -> MeshKit:
	var k: MeshKit = K.kit()
	var fr: Color = Color("3a3e46")
	for sx: float in [-1.0, 1.0]:
		K.blk(k, K.P, sx * 1.28, 0, -0.55, 0.06, 2.4, 0.06, fr, 0.005)
		K.blk(k, K.P, sx * 1.28, 0, 0.55, 0.06, 2.4, 0.06, fr, 0.005)
		k.box(K.GLS, Vector3(sx * 1.28, 1.2, 0), Vector3(0.012, 2.2, 1.0), 0.0, Color("a8d8ff"))
	k.box(K.GLS, Vector3(0, 1.2, -0.55), Vector3(2.5, 2.2, 0.012), 0.0, Color("a8d8ff"))
	K.blk(k, K.P, 0, 2.4, 0, 2.7, 0.1, 1.3, fr, 0.02)
	K.blk(k, K.SCR, 1.0, 1.0, -0.535, 0.8, 1.1, 0.006, Color.WHITE, 0.0)
	K.blk(k, K.M, -0.8, 1.3, -0.53, 0.5, 0.35, 0.006, Color("f4f4f0"), 0.0) # timetable
	K.blk(k, K.P, -0.4, 0.4, -0.3, 1.4, 0.05, 0.4, Color("8a6a46"), 0.01)
	for sx: float in [-1.0, 1.0]:
		K.blk(k, K.P, -0.4 + sx * 0.6, 0.0, -0.3, 0.05, 0.4, 0.35, fr, 0.005)
	return k


## US-style mailbox 0.5 x 0.45 x 1.1 on a post: blue, rounded top, eagle sticker, flag; v 0.
static func _mailbox(_v: int) -> MeshKit:
	var k: MeshKit = K.kit()
	K.blk(k, K.P, 0, 0, 0, 0.5, 0.3, 0.45, Color("23262c"), 0.02)
	K.blk(k, K.P, 0, 0.3, 0, 0.46, 0.7, 0.42, Color("2a4fa8"), 0.05)
	K.blk(k, K.P, 0, 0.74, 0.215, 0.36, 0.04, 0.012, Color("111111"), 0.0)
	K.blk(k, K.M, 0, 0.9, 0.215, 0.18, 0.1, 0.006, Color("f4f4f0"), 0.0)
	return k


## Parking meter 0.2 x 0.2 x 1.3: steel pole, a rounded head with a dial and a coin slot, a red "EXPIRED" flag.
static func _parking_meter(_v: int) -> MeshKit:
	var k: MeshKit = K.kit()
	K.cy(k, K.P, 0, 0, 0, 0.03, 1.0, Color("55585e"), 8)
	K.blk(k, K.P, 0, 1.0, 0, 0.18, 0.3, 0.14, Color("3a3e46"), 0.05)
	K.blk(k, K.M, 0, 1.12, 0.072, 0.12, 0.1, 0.008, Color("f4f4f0"), 0.0)
	K.blk(k, K.RED, 0.0, 1.15, 0.078, 0.06, 0.03, 0.006, Color.WHITE, 0.0)
	K.blk(k, K.P, 0, 1.05, 0.072, 0.02, 0.06, 0.006, Color("111111"), 0.0)
	return k


## Morris poster column 1.2 dia x 3.0 with a domed cap; the shaft is plastered in layered flyers in loud colours.
static func _poster_pillar(_v: int) -> MeshKit:
	var k: MeshKit = K.kit()
	K.cy(k, K.P, 0, 0, 0, 0.62, 0.3, Color("2a4a3a"), 18)
	K.cy(k, K.M, 0, 0.3, 0, 0.55, 2.2, Color("e8e0c8"), 18)
	for i: int in 14:
		var a: float = float(i) / 14.0 * TAU
		var y: float = 0.6 + 0.12 * float(i % 4) + 0.4 * float(i % 3)
		K.blkt(k, K.M, Vector3(cos(a) * 0.553, y + 0.3, sin(a) * 0.553), Vector3(0.38, 0.55 + 0.05 * float(i % 3), 0.01), Basis(Vector3.UP, -a + PI * 0.5), K.BRIGHT[i % K.BRIGHT.size()], 0.0)
	k.lathe(K.P, [Vector2(0.0, 2.9), Vector2(0.58, 2.52), Vector2(0.6, 2.5), Vector2(0.0, 2.5)], 18, Color("2a4a3a"))
	K.sph(k, K.P, Vector3(0, 2.98, 0), 0.07, K.GOLD)
	return k


## Street-food cart 1.6 x 0.8 x 1.3 with a striped awning and two wheels: a hot-dog cart selling "borrowed" sausages; front +Z.
static func _food_cart(_v: int) -> MeshKit:
	var k: MeshKit = K.kit()
	K.blk(k, K.P, 0, 0.3, 0, 1.5, 0.6, 0.8, Color("c8283a"), 0.04)
	K.blk(k, K.P, 0, 0.9, 0, 1.56, 0.05, 0.84, Color("c8ccd2"), 0.01)
	for s: float in [-1.0, 1.0]:
		k.cyl(K.P, 0.3, 0.06, 14, Color("1a1a1a"), Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(s * 0.8 + 0.03, 0.3, 0.0)))
	K.blk(k, K.P, 0.0, 0.0, -0.55, 0.06, 0.5, 0.9, Color("3a3e46"), 0.005) # towbar
	for sx: float in [-1.0, 1.0]:
		K.blk(k, K.P, sx * 0.76, 0.9, 0.36, 0.04, 1.2, 0.04, Color("c8ccd2"), 0.005)
	for i: int in 8:
		var c: Color = Color("f4f0e4") if i % 2 == 0 else Color("2a6a3a")
		K.blkt(k, K.M, Vector3(-0.7 + 0.2 * float(i), 2.12, 0.38), Vector3(0.2, 0.01, 0.75), Basis(Vector3.RIGHT, -0.18), c, 0.0)
	for i: int in 4:
		k.cyl(K.M, 0.025, 0.2, 8, Color("c8603a"), Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(-0.3 + 0.2 * float(i) + 0.1, 0.96, 0.0)))
	K.blk(k, K.GLS, 0.4, 0.95, 0.15, 0.5, 0.26, 0.28, Color("d8f0ff"), 0.01)
	K.cy(k, K.P, -0.45, 0.95, 0.05, 0.14, 0.22, Color("9aa0a8"), 12)
	return k


## Black bin bags: 5 slumped sacks 0.4 high piled against a wall and one spilling a pizza box; v 0.
static func _trash_bags(_v: int) -> MeshKit:
	var k: MeshKit = K.kit()
	var spots: Array[Vector3] = [Vector3(0, 0.2, 0), Vector3(0.45, 0.18, 0.08), Vector3(-0.42, 0.18, 0.1), Vector3(0.18, 0.5, 0.0), Vector3(-0.15, 0.46, 0.02)]
	for i: int in spots.size():
		K.ball(k, K.M, spots[i], Vector3(0.24, 0.2, 0.22), Color("17171a"), 0.14, float(i))
		K.blk(k, K.M, spots[i].x, spots[i].y + 0.17, spots[i].z, 0.03, 0.06, 0.03, Color("2a2a2e"), 0.0)
	K.blkt(k, K.M, Vector3(0.62, 0.04, 0.3), Vector3(0.36, 0.04, 0.34), Basis(Vector3.UP, 0.6), Color("c9a46a"), 0.004)
	return k


## Gala searchlight on a tripod 2.0 m: a big round lamp housing aimed at the sky, a warm lens.
static func _searchlight(_v: int) -> MeshKit:
	var k: MeshKit = K.kit()
	for i: int in 3:
		var a: float = float(i) / 3.0 * TAU
		k.tube(K.P, [Vector3(0, 1.3, 0), Vector3(cos(a) * 0.5, 0.0, sin(a) * 0.5)], 0.02, 5, Color("2a2a2e"))
	K.cy(k, K.P, 0, 1.3, 0, 0.05, 0.3, Color("2a2a2e"), 8)
	var tilt: Basis = Basis(Vector3.RIGHT, -1.25)
	k.cyl(K.P, 0.32, 0.5, 16, Color("23262c"), Transform3D(tilt, Vector3(0, 1.7, -0.2)), 0.03)
	k.cyl(K.WARM, 0.27, 0.02, 16, Color.WHITE, Transform3D(tilt, Vector3(0, 1.7, -0.2) + tilt * Vector3(0, 0.5, 0)))
	return k


## Red carpet runner 2.4 wide x 4.0 long, 1.5 cm thick, gold edge stripes; lie along Z. v 0.
static func _red_carpet(_v: int) -> MeshKit:
	var k: MeshKit = K.kit()
	K.blk(k, K.M, 0, 0, 0, 2.4, 0.015, 4.0, Color("a81c2c"), 0.004)
	for sx: float in [-1.0, 1.0]:
		K.blk(k, K.M, sx * 1.05, 0.015, 0, 0.1, 0.005, 4.0, K.GOLD, 0.0)
	return k


## Big stone street planter 1.2 x 1.2 x 0.9 with a clipped bush ball; v 0.
static func _street_planter(_v: int) -> MeshKit:
	var k: MeshKit = K.kit()
	K.blk(k, K.M, 0, 0, 0, 1.1, 0.75, 1.1, Color("8a847a"), 0.05)
	K.blk(k, K.M, 0, 0.7, 0, 1.2, 0.1, 1.2, Color("a8a298"), 0.03)
	K.ball(k, K.M, Vector3(0, 1.35, 0), Vector3(0.55, 0.55, 0.55), Color("2f6a32"), 0.1, 4.0)
	K.cy(k, K.M, 0, 0.8, 0, 0.05, 0.3, Color("5a3a22"), 6)
	return k


## Wire laundry cart 0.8 x 0.6 x 0.95 on four castors, full of folded sheets and one red cape sticking out.
static func _laundry_cart(_v: int) -> MeshKit:
	var k: MeshKit = K.kit()
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			K.blk(k, K.P, sx * 0.38, 0.0, sz * 0.28, 0.035, 0.95, 0.035, Color("c8ccd2"), 0.003)
			K.cy(k, K.P, sx * 0.38, 0.0, sz * 0.28, 0.04, 0.06, Color("1a1a1a"), 8)
	for y: float in [0.5, 0.94]:
		K.blk(k, K.P, 0, y, 0.28, 0.78, 0.02, 0.02, Color("c8ccd2"), 0.0)
		K.blk(k, K.P, 0, y, -0.28, 0.78, 0.02, 0.02, Color("c8ccd2"), 0.0)
		K.blk(k, K.P, 0.38, y, 0, 0.02, 0.02, 0.56, Color("c8ccd2"), 0.0)
		K.blk(k, K.P, -0.38, y, 0, 0.02, 0.02, 0.56, Color("c8ccd2"), 0.0)
	K.blk(k, K.P, 0, 0.1, 0, 0.76, 0.02, 0.56, Color("9aa0a8"), 0.0)
	for i: int in 4:
		K.blk(k, K.M, 0, 0.12 + 0.17 * float(i), 0.0, 0.7, 0.15, 0.5, [Color("f4f4f0"), Color("a8c8e0"), Color("f0e8d0"), Color("c8d8c0")][i], 0.04)
	K.blkt(k, K.M, Vector3(0.2, 0.9, 0.0), Vector3(0.25, 0.02, 0.3), Basis(Vector3.BACK, 0.4), Color("c8283a"), 0.004)
	return k


## Wall poster, 0.6 x 0.9 centred at the origin facing +Z: v 0 gala flyer (navy/gold), 1 "MISSING HERO" (yellow), 2 "WANTED: FUN" (red).
static func _poster(v: int) -> MeshKit:
	var k: MeshKit = K.kit()
	var cols: Array[Color] = [Color("1b2a5e"), Color("f2d840"), Color("b82a2a")]
	k.box(K.M, Vector3.ZERO, Vector3(0.6, 0.9, 0.008), 0.0, Color("f4f0e4"))
	k.box(K.M, Vector3(0, 0, 0.005), Vector3(0.56, 0.86, 0.004), 0.0, cols[v % 3])
	k.box(K.M, Vector3(0, 0.12, 0.009), Vector3(0.36, 0.3, 0.004), 0.0, Color("f0cfa8") if v != 2 else K.GOLD)
	for i: int in 4:
		k.box(K.M, Vector3(0.06 * (float(i) - 1.5), -0.22, 0.009), Vector3(0.05, 0.02, 0.003), 0.0, Color("f4f0e4"))
	return k


## Festoon pole 2.7 m: a steel pole in a concrete-filled tyre base, a cross-arm and an eye hook at the top for the string lights.
static func _festoon_pole(_v: int) -> MeshKit:
	var k: MeshKit = K.kit()
	k.torus(K.P, 0.2, 0.09, 14, 6, Color("17171a"), Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0.09, 0)))
	K.cy(k, K.M, 0, 0.0, 0, 0.22, 0.16, Color("8a8a84"), 12)
	K.cy(k, K.P, 0, 0.16, 0, 0.03, 2.5, Color("2a2a2e"), 8)
	K.blk(k, K.P, 0, 2.6, 0, 0.3, 0.03, 0.03, Color("2a2a2e"), 0.0)
	K.sph(k, K.P, Vector3(0, 2.7, 0), 0.035, Color("c8ccd2"))
	return k
