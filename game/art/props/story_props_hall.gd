class_name StoryPropsHall
extends RefCounted
## Atrium, lobby, gift shop, holding cell and vault props.

const K = preload("res://art/props/story_kit.gd")


static func build(kind: String, v: int) -> MeshKit:
	match kind:
		"banner": return _banner(v)
		"donation_box": return _donation_box(v)
		"info_kiosk": return _info_kiosk(v)
		"plaque_stand": return _plaque_stand(v)
		"brochure_rack": return _brochure_rack(v)
		"coat_rack": return _coat_rack(v)
		"counter": return _counter(v)
		"buffet": return _buffet(v)
		"desk_set": return _desk_set(v)
		"mat": return _mat(v)
		"spinner_rack": return _spinner_rack(v)
		"shop_till": return _shop_till(v)
		"clearance_bin": return _clearance_bin(v)
		"shelf_top": return _shelf_top(v)
		"tshirt_rack": return _tshirt_rack(v)
		"bunk": return _bunk(v)
		"bucket": return _bucket(v)
		"toilet": return _toilet(v)
		"mop_bucket": return _mop_bucket(v)
		"tally": return _tally(v)
		"deposit_wall": return _deposit_wall(v)
		"cash_crate": return _cash_crate(v)
		"money_bag": return _money_bag(v)
		"gold_stack": return _gold_stack(v)
	return null


## Self-portrait banner 1.6 w x 2.8 h, centred at the origin, front +Z (v 0). Navy cloth, gold sunburst, the Collector's grinning
## face with crown and moustache, purple collar, medals, tassels; a rod with brass finials on top.
static func _banner(_v: int) -> MeshKit:
	var k: MeshKit = K.kit()
	var navy: Color = Color("1b2a5e")
	var gold: Color = K.GOLD
	k.box(K.M, Vector3.ZERO, Vector3(1.6, 2.8, 0.025), 0.004, navy)
	for sx: float in [-1.0, 1.0]:
		k.box(K.M, Vector3(sx * 0.74, 0, 0.012), Vector3(0.07, 2.7, 0.01), 0.0, gold)
	k.box(K.M, Vector3(0, 1.3, 0.012), Vector3(1.6, 0.07, 0.01), 0.0, gold)
	k.box(K.M, Vector3(0, -1.3, 0.012), Vector3(1.6, 0.07, 0.01), 0.0, gold)
	for i: int in 12: # sunburst behind the head
		var a: float = float(i) / 12.0 * TAU
		k.box(K.M, Vector3(0, 0, 0), Vector3(1.0, 0.05, 0.006), 0.0, gold.darkened(0.25), Transform3D(Basis(Vector3.BACK, a), Vector3(0, 0.35, 0.016)))
	K.ball(k, K.M, Vector3(0, 0.3, 0.03), Vector3(0.36, 0.44, 0.025), Color("f0cfa8"))
	for sx: float in [-1.0, 1.0]:
		K.ball(k, K.M, Vector3(sx * 0.14, 0.4, 0.052), Vector3(0.07, 0.045, 0.01), Color("ffffff"))
		K.ball(k, K.M, Vector3(sx * 0.14, 0.4, 0.062), Vector3(0.025, 0.03, 0.008), Color("1a1a1a"))
		k.box(K.M, Vector3(0, 0, 0), Vector3(0.17, 0.03, 0.01), 0.0, Color("3a2210"), Transform3D(Basis(Vector3.BACK, sx * -0.25), Vector3(sx * 0.14, 0.49, 0.06)))
		k.box(K.M, Vector3(0, 0, 0), Vector3(0.26, 0.05, 0.012), 0.0, Color("3a2210"), Transform3D(Basis(Vector3.BACK, sx * 0.28), Vector3(sx * 0.12, 0.2, 0.062)))
	K.blk(k, K.M, 0, 0.1, 0.058, 0.3, 0.05, 0.008, Color("fafafa"), 0.0) # the grin
	K.blk(k, K.M, 0, 0.115, 0.064, 0.3, 0.012, 0.004, Color("5a1a1a"), 0.0)
	k.cyl(K.P, 0.3, 0.09, 12, gold, Transform3D(Basis.IDENTITY, Vector3(0, 0.66, 0.03)))
	for i: int in 5:
		k.box(K.P, Vector3(-0.24 + 0.12 * float(i), 0.78, 0.03), Vector3(0.07, 0.15, 0.02), 0.0, gold.lightened(0.12))
	for sx: float in [-1.0, 1.0]:
		k.box(K.M, Vector3(0, 0, 0), Vector3(0.5, 0.3, 0.02), 0.004, Color("5a2a7a"), Transform3D(Basis(Vector3.BACK, sx * 0.5), Vector3(sx * 0.28, -0.2, 0.034)))
	for i: int in 3:
		K.sph(k, K.P, Vector3(-0.2 + 0.2 * float(i), -0.5, 0.05), 0.05, gold.lightened(0.1))
	for i: int in 7:
		K.blk(k, K.M, -0.7 + 0.233 * float(i), -1.5, 0.0, 0.05, 0.12, 0.02, gold, 0.0)
	k.cyl(K.P, 0.02, 1.74, 8, Color("5a3a22"), Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(0.87, 1.42, 0.02)))
	for sx: float in [-1.0, 1.0]:
		K.sph(k, K.P, Vector3(sx * 0.88, 1.42, 0.02), 0.045, gold)
	return k


## Acrylic donation box on a 0.7 m stand: 0.42 cube of glass with a coin slot, a hand of gold coins inside, a red heart sticker.
static func _donation_box(_v: int) -> MeshKit:
	var k: MeshKit = K.kit()
	K.blk(k, K.P, 0, 0, 0, 0.45, 0.72, 0.45, Color("1d2b57"), 0.03)
	K.blk(k, K.P, 0, 0.72, 0, 0.5, 0.04, 0.5, K.GOLD, 0.01)
	k.box(K.GLS, Vector3(0, 0.99, 0), Vector3(0.42, 0.42, 0.42), 0.01, Color("a8d8ff"))
	K.blk(k, K.P, 0, 1.2, 0, 0.3, 0.02, 0.04, Color("111111"), 0.0)
	for i: int in 8:
		k.cyl(K.P, 0.035, 0.012, 10, K.GOLD, Transform3D(Basis(Vector3.RIGHT, 0.2 * float(i % 3)), Vector3(-0.12 + 0.07 * float(i % 4), 0.77 + 0.014 * float(i / 4), -0.08 + 0.1 * float(i % 3))))
	return k


## Info kiosk 0.9 x 0.5 x 1.7: dark body, a bright screen on a tilt, a leaflet shelf and a big "i" lamp on top.
static func _info_kiosk(_v: int) -> MeshKit:
	var k: MeshKit = K.kit()
	K.blk(k, K.P, 0, 0, 0, 0.9, 1.2, 0.5, Color("1d2b57"), 0.05)
	K.blkt(k, K.P, Vector3(0, 1.3, 0.04), Vector3(0.8, 0.5, 0.06), Basis(Vector3.RIGHT, -0.35), Color("1a1a1a"), 0.02)
	K.blkt(k, K.SCR, Vector3(0, 1.3, 0.074), Vector3(0.72, 0.42, 0.008), Basis(Vector3.RIGHT, -0.35), Color("ffffff"), 0.0)
	K.blk(k, K.P, 0, 1.55, 0.0, 0.9, 0.2, 0.4, Color("1d2b57"), 0.04)
	K.ball(k, K.M, Vector3(0, 1.8, 0), Vector3(0.14, 0.1, 0.14), K.GOLD)
	K.blk(k, K.P, 0, 0.55, 0.255, 0.7, 0.05, 0.1, Color("c8ccd2"), 0.01)
	for i: int in 5:
		K.blk(k, K.M, -0.28 + 0.14 * float(i), 0.6, 0.255, 0.1, 0.16, 0.01, K.BRIGHT[i], 0.0)
	return k


## Brass lectern plaque on a pole: 0.9 high, a slanted 0.6 x 0.4 plate (text added by the caller), round base.
static func _plaque_stand(_v: int) -> MeshKit:
	var k: MeshKit = K.kit()
	K.cy(k, K.P, 0, 0, 0, 0.2, 0.04, K.GOLD, 14)
	K.cy(k, K.P, 0, 0.04, 0, 0.03, 0.78, K.GOLD, 8)
	K.blkt(k, K.P, Vector3(0, 0.95, 0.0), Vector3(0.64, 0.4, 0.04), Basis(Vector3.RIGHT, -0.7), Color("5a3a1a"), 0.01)
	K.blkt(k, K.P, Vector3(0, 0.957, 0.01), Vector3(0.6, 0.36, 0.02), Basis(Vector3.RIGHT, -0.7), Color("d4aa3c"), 0.005)
	return k


## Wall brochure rack 0.7 w x 0.14 d x 1.4 h (back at z 0): three tilted trays with a pile of leaflets each.
static func _brochure_rack(_v: int) -> MeshKit:
	var k: MeshKit = K.kit()
	K.blk(k, K.P, 0, 0.35, 0.01, 0.7, 1.4, 0.02, K.WOOD_D, 0.004)
	for i: int in 3:
		var y: float = 0.5 + 0.4 * float(i)
		K.blkt(k, K.P, Vector3(0, y, 0.09), Vector3(0.68, 0.03, 0.16), Basis(Vector3.RIGHT, 0.35), K.WOOD, 0.004)
		for j: int in 4:
			K.blkt(k, K.M, Vector3(-0.24 + 0.16 * float(j), y + 0.13, 0.065), Vector3(0.12, 0.2, 0.004), Basis(Vector3.RIGHT, -0.12), K.BRIGHT[(i + j * 2) % K.BRIGHT.size()], 0.0)
	return k


## Coat-check rail 2.4 m on two feet with ten coats and a few hats; front +Z.
static func _coat_rack(_v: int) -> MeshKit:
	var k: MeshKit = K.kit()
	for sx: float in [-1.0, 1.0]:
		K.blk(k, K.P, sx * 1.1, 0, 0, 0.05, 1.7, 0.05, Color("2a2a2e"), 0.004)
		K.blk(k, K.P, sx * 1.1, 0, 0, 0.06, 0.03, 0.5, Color("2a2a2e"), 0.004)
	k.cyl(K.P, 0.015, 2.3, 8, Color("c8ccd2"), Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(1.15, 1.6, 0)))
	var coats: Array[Color] = [Color("2a2a32"), Color("5a3a2a"), Color("7a2a2a"), Color("3a4a5a"), Color("c8b898"), Color("2a3a2a")]
	for i: int in 10:
		var x: float = -0.98 + 0.218 * float(i)
		var c: Color = coats[i % coats.size()]
		K.blk(k, K.M, x, 0.55, 0, 0.18, 1.05, 0.14, c, 0.05)
		K.ball(k, K.M, Vector3(x, 1.6, 0), Vector3(0.095, 0.05, 0.07), c)
	K.ball(k, K.M, Vector3(0.5, 1.7, 0.0), Vector3(0.13, 0.08, 0.13), Color("c8283a"))
	return k


## Wooden counter 2.0 x 0.6 x 1.05 with a brass foot rail and a marble top; front +Z. v 1 = longer (3.0).
static func _counter(v: int) -> MeshKit:
	var k: MeshKit = K.kit()
	var w: float = 2.0 if v == 0 else 3.0
	K.blk(k, K.M, 0, 0, 0, w, 0.98, 0.6, K.WOOD, 0.02)
	K.blk(k, K.P, 0, 0.98, 0.02, w + 0.06, 0.05, 0.68, Color("23232a"), 0.015)
	for i: int in int(w / 0.5):
		K.blk(k, K.M, -w * 0.5 + 0.25 + 0.5 * float(i), 0.12, 0.302, 0.4, 0.74, 0.008, K.WOOD_D, 0.003)
	k.cyl(K.P, 0.025, w - 0.2, 8, K.GOLD, Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(w * 0.5 - 0.1, 0.12, 0.36)))
	return k


## Gala buffet 3.0 x 0.9 x 0.78 under a white cloth: silver chafing domes, a punch bowl with cups, fruit, canapé trays, a tiny
## ice sculpture of the Collector (half melted). Front +Z.
static func _buffet(_v: int) -> MeshKit:
	var k: MeshKit = K.kit()
	K.blk(k, K.M, 0, 0, 0, 2.9, 0.78, 0.8, Color("f4f4ee"), 0.03)
	K.blk(k, K.M, 0, 0.74, 0, 3.0, 0.04, 0.9, Color("fcfcf8"), 0.012)
	for i: int in 9: # cloth pleats
		K.blk(k, K.M, -1.2 + 0.3 * float(i), 0.02, 0.405, 0.16, 0.7, 0.012, Color("e0e0d8"), 0.004)
	for i: int in 3: # chafing dishes
		var x: float = -1.2 + 0.5 * float(i)
		K.blk(k, K.P, x, 0.78, 0.0, 0.4, 0.06, 0.28, Color("c8ccd2"), 0.01)
		k.blob(K.P, Vector3(x, 0.9, 0), Vector3(0.2, 0.12, 0.16), 1.0, 0.0, Color("9aa0a8"), Color("e8ecf0"), 5, 10)
	K.cy(k, K.P, 0.35, 0.78, 0.0, 0.2, 0.18, Color("e8ecf0"), 14, 0.02) # punch bowl
	k.cyl(K.GLS, 0.2, 0.2, 14, Color("e85a8a"), Transform3D(Basis.IDENTITY, Vector3(0.35, 0.96, 0)))
	for i: int in 6:
		K.cy(k, K.M, 0.7 + 0.07 * float(i % 3), 0.78, -0.1 + 0.1 * float(i / 3), 0.03, 0.08, Color("f4f4f0"), 8)
	for i: int in 7: # fruit platter
		K.sph(k, K.M, Vector3(1.0 + 0.09 * float(i % 4), 0.82 + 0.03 * float(i / 4), -0.06 + 0.14 * float(i / 4)), 0.045, [Color("d93a3a"), Color("f0b020"), Color("7ab04a"), Color("8a3aa0")][i % 4])
	K.blk(k, K.P, 1.25, 0.78, 0.25, 0.3, 0.02, 0.22, Color("c8ccd2"), 0.005)
	for i: int in 6:
		K.blk(k, K.M, 1.15 + 0.06 * float(i % 3), 0.8, 0.2 + 0.06 * float(i / 3), 0.05, 0.03, 0.05, Color("d9b878"), 0.008)
	# the ice sculpture
	K.blk(k, K.GLS, -1.35, 0.78, 0.0, 0.34, 0.1, 0.34, Color("c8e8ff"), 0.01)
	k.box(K.GLS, Vector3(-1.35, 1.2, 0.0), Vector3(0.22, 0.68, 0.14), 0.04, Color("d8f0ff"))
	k.box(K.GLS, Vector3(-1.35, 1.58, 0.0), Vector3(0.28, 0.07, 0.14), 0.02, Color("d8f0ff"))
	return k


## Reception desk set at origin (on the desk top): brass bell, name plate, phone, lamp and a stamp pad. Front +Z.
static func _desk_set(_v: int) -> MeshKit:
	var k: MeshKit = K.kit()
	k.blob(K.P, Vector3(-0.5, 0.06, 0), Vector3(0.07, 0.06, 0.07), 1.0, 0.0, K.GOLD.darkened(0.2), K.GOLD, 5, 10)
	K.cy(k, K.P, -0.5, 0.0, 0, 0.09, 0.015, Color("2a2a2e"), 12)
	K.blk(k, K.P, 0.0, 0.0, 0.2, 0.3, 0.06, 0.06, K.GOLD, 0.01)
	K.blk(k, K.P, 0.2, 0.0, -0.1, 0.22, 0.07, 0.2, Color("2a2a2e"), 0.02)
	K.blk(k, K.P, 0.2, 0.07, -0.1, 0.18, 0.04, 0.06, Color("2a2a2e"), 0.012)
	K.cy(k, K.P, 0.62, 0.0, -0.05, 0.08, 0.02, Color("2a2a2e"), 10)
	k.tube(K.P, [Vector3(0.62, 0.02, -0.05), Vector3(0.62, 0.3, -0.05), Vector3(0.52, 0.42, -0.05)], 0.01, 5, Color("2a2a2e"))
	K.blkt(k, K.WARM, Vector3(0.5, 0.42, -0.05), Vector3(0.12, 0.05, 0.1), Basis(Vector3.BACK, 0.5), Color.WHITE, 0.0)
	K.blk(k, K.M, -0.1, 0.0, -0.2, 0.18, 0.04, 0.12, Color("5a1a1a"), 0.01)
	K.blk(k, K.M, -0.1, 0.04, -0.2, 0.15, 0.01, 0.09, Color("8a1a1a"), 0.0)
	return k


## Floor mat 2.2 x 1.2 (red with a gold border), 2 cm thick; v 1 = small 1.0 x 0.6 coir mat.
static func _mat(v: int) -> MeshKit:
	var k: MeshKit = K.kit()
	var d: Vector2 = Vector2(2.2, 1.2) if v == 0 else Vector2(1.0, 0.6)
	K.blk(k, K.M, 0, 0, 0, d.x, 0.02, d.y, K.GOLD if v == 0 else Color("6a5238"), 0.006)
	K.blk(k, K.M, 0, 0.01, 0, d.x - 0.12, 0.012, d.y - 0.12, Color("8a1d2a") if v == 0 else Color("8a7048"), 0.004)
	return k


## Postcard spinner 0.5 dia x 1.75: a pole on a round foot, three rings of tilted cards in colours.
static func _spinner_rack(_v: int) -> MeshKit:
	var k: MeshKit = K.kit()
	K.cy(k, K.P, 0, 0, 0, 0.22, 0.04, Color("2a2a2e"), 14)
	K.cy(k, K.P, 0, 0.04, 0, 0.02, 1.5, Color("9aa0a8"), 8)
	for r: int in 3:
		var y: float = 0.45 + 0.4 * float(r)
		for i: int in 8:
			var a: float = float(i) / 8.0 * TAU + float(r) * 0.4
			K.blkt(k, K.M, Vector3(cos(a) * 0.19, y + 0.12, sin(a) * 0.19), Vector3(0.13, 0.19, 0.004), Basis(Vector3.UP, -a + PI * 0.5) * Basis(Vector3.RIGHT, -0.14), K.BRIGHT[(i + r) % K.BRIGHT.size()], 0.0)
		k.torus(K.P, 0.17, 0.008, 14, 4, Color("9aa0a8"), Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, y, 0)))
	K.ball(k, K.P, Vector3(0, 1.58, 0), Vector3(0.05, 0.05, 0.05), K.GOLD)
	return k


## Till and bell for the counter top (origin on the counter): till 0.4 x 0.35 x 0.3 with a screen and an open drawer, a bell, a
## stack of Collector mugs and a card reader.
static func _shop_till(_v: int) -> MeshKit:
	var k: MeshKit = K.kit()
	K.blk(k, K.P, -0.3, 0.0, 0.0, 0.42, 0.18, 0.38, Color("c8ccd2"), 0.03)
	K.blkt(k, K.P, Vector3(-0.3, 0.3, -0.08), Vector3(0.3, 0.2, 0.04), Basis(Vector3.RIGHT, -0.3), Color("1a1a1a"), 0.01)
	K.blkt(k, K.SCR, Vector3(-0.3, 0.3, -0.058), Vector3(0.26, 0.16, 0.006), Basis(Vector3.RIGHT, -0.3), Color.WHITE, 0.0)
	K.blk(k, K.P, -0.3, 0.0, 0.26, 0.36, 0.03, 0.14, Color("8a8f98"), 0.004) # drawer
	for i: int in 4:
		K.blk(k, K.M, -0.4 + 0.07 * float(i), 0.03, 0.27, 0.06, 0.012, 0.1, [Color("6ab04a"), Color("e8e0c0")][i % 2], 0.0)
	k.blob(K.P, Vector3(0.2, 0.05, 0.05), Vector3(0.06, 0.05, 0.06), 1.0, 0.0, K.GOLD.darkened(0.2), K.GOLD, 5, 10)
	K.blk(k, K.P, 0.5, 0.0, -0.05, 0.1, 0.16, 0.06, Color("2a2a2e"), 0.01)
	for i: int in 3:
		k.cyl(K.M, 0.04, 0.1, 10, K.GOLD if i != 1 else Color("1d2b57"), Transform3D(Basis.IDENTITY, Vector3(0.75, 0.1 * float(i), -0.05)))
	return k


## Clearance bin 1.1 x 0.6 x 0.8: wire basket on legs full of plush toys and mugs, a red sticker sign on a stick.
static func _clearance_bin(_v: int) -> MeshKit:
	var k: MeshKit = K.kit()
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			K.blk(k, K.P, sx * 0.52, 0, sz * 0.27, 0.035, 0.8, 0.035, Color("c8ccd2"), 0.003)
	for y: float in [0.5, 0.8]:
		K.blk(k, K.P, 0, y, 0.27, 1.07, 0.02, 0.02, Color("c8ccd2"), 0.0)
		K.blk(k, K.P, 0, y, -0.27, 1.07, 0.02, 0.02, Color("c8ccd2"), 0.0)
		K.blk(k, K.P, 0.52, y, 0, 0.02, 0.02, 0.52, Color("c8ccd2"), 0.0)
		K.blk(k, K.P, -0.52, y, 0, 0.02, 0.02, 0.52, Color("c8ccd2"), 0.0)
	K.blk(k, K.P, 0, 0.5, 0, 1.04, 0.015, 0.54, Color("9aa0a8"), 0.0)
	for i: int in 12:
		var c: Color = K.BRIGHT[i % K.BRIGHT.size()]
		K.ball(k, K.M, Vector3(-0.42 + 0.17 * float(i % 6), 0.66 + 0.06 * float(i / 6), -0.12 + 0.24 * float(i / 6)), Vector3(0.1, 0.1, 0.1), c, 0.12, float(i))
	K.blk(k, K.P, 0.0, 0.8, 0.0, 0.015, 0.55, 0.015, Color("c8ccd2"), 0.0)
	K.blk(k, K.M, 0.0, 1.2, 0.0, 0.5, 0.26, 0.02, Color("d02a2a"), 0.004)
	return k


## Row of goods for the top of a 4 m shelf (along Z): a mug pyramid, three plush heroes, a framed Collector photo; origin at the
## shelf centre on the top (y = 2.0).
static func _shelf_top(_v: int) -> MeshKit:
	var k: MeshKit = K.kit()
	for i: int in 3: # mug pyramid (3 + 2 + 1)
		for j: int in 3 - i:
			var c: Color = K.BRIGHT[(i + j) % K.BRIGHT.size()]
			k.cyl(K.M, 0.045, 0.1, 10, c, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.1 * float(i), -1.6 + 0.1 * float(j) + 0.05 * float(i))))
	for i: int in 3:
		var z: float = -0.5 + 0.55 * float(i)
		var fur: Color = [Color("2f6fd6"), Color("d93a3a"), Color("f0c020")][i]
		K.ball(k, K.M, Vector3(0, 0.28, z), Vector3(0.2, 0.28, 0.18), fur, 0.05, float(i))
		K.ball(k, K.M, Vector3(0, 0.68, z), Vector3(0.17, 0.16, 0.16), Color("f0cfa8"), 0.05, float(i) + 3.0)
		K.blk(k, K.M, 0, 0.1, z - 0.18, 0.34, 0.5, 0.02, Color("c8283a") if i != 1 else Color("2a4fa8"), 0.01) # cape
	K.blk(k, K.M, 0.0, 0.0, 1.5, 0.05, 0.4, 0.5, K.WOOD, 0.01)
	K.blk(k, K.M, 0.03, 0.03, 1.5, 0.01, 0.34, 0.44, Color("7a3a8a"), 0.0)
	return k


## Clothes rack 1.2 wide x 1.6: a rail with ten souvenir T-shirts (print block in the middle), on a tripod foot.
static func _tshirt_rack(_v: int) -> MeshKit:
	var k: MeshKit = K.kit()
	K.cy(k, K.P, 0, 0, 0, 0.3, 0.03, Color("2a2a2e"), 12)
	K.cy(k, K.P, 0, 0.03, 0, 0.02, 1.55, Color("9aa0a8"), 8)
	k.cyl(K.P, 0.012, 1.1, 8, Color("9aa0a8"), Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(0.55, 1.5, 0)))
	for i: int in 8:
		var x: float = -0.5 + 0.14 * float(i)
		var c: Color = K.BRIGHT[i % K.BRIGHT.size()]
		K.blk(k, K.M, x, 0.8, 0, 0.12, 0.65, 0.2, c, 0.03)
		K.blk(k, K.M, x, 0.98, 0.101, 0.07, 0.1, 0.004, Color("f4f4f0"), 0.0)
	return k


## Steel bunk bed 2.0 x 0.9 x 1.75: two bare frames with thin grey mattresses, one rumpled blanket, a ladder at the end.
static func _bunk(_v: int) -> MeshKit:
	var k: MeshKit = K.kit()
	var steel: Color = Color("5a606c")
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			K.blk(k, K.P, sx * 0.97, 0, sz * 0.42, 0.06, 1.75, 0.06, steel, 0.004)
	for y: float in [0.3, 1.15]:
		K.blk(k, K.P, 0, y, 0, 2.0, 0.05, 0.9, steel, 0.006)
		K.blk(k, K.M, 0, y + 0.05, 0, 1.9, 0.1, 0.8, Color("8a8f98"), 0.03)
	K.ball(k, K.M, Vector3(-0.4, 1.34, 0.0), Vector3(0.45, 0.07, 0.36), Color("6a7a5a"), 0.1, 3.0) # blanket
	K.blk(k, K.M, 0.82, 1.25, 0.0, 0.3, 0.07, 0.4, Color("e8e3da"), 0.03) # pillow
	for i: int in 4: # ladder
		K.blk(k, K.P, 1.02, 0.28 * float(i + 1), 0.0, 0.03, 0.03, 0.4, steel, 0.0)
	K.blk(k, K.P, 1.02, 0.0, -0.2, 0.03, 1.2, 0.03, steel, 0.0)
	K.blk(k, K.P, 1.02, 0.0, 0.2, 0.03, 1.2, 0.03, steel, 0.0)
	return k


## Grey slop bucket 0.32 dia x 0.34 with a handle (cell "facilities").
static func _bucket(_v: int) -> MeshKit:
	var k: MeshKit = K.kit()
	k.lathe(K.P, [Vector2(0, 0), Vector2(0.14, 0), Vector2(0.17, 0.34), Vector2(0.155, 0.34), Vector2(0.0, 0.04)], 12, Color("8a8f98"))
	k.torus(K.P, 0.16, 0.008, 12, 4, Color("5a606c"), Transform3D(Basis(Vector3.BACK, 0.0) * Basis(Vector3.RIGHT, 0.0), Vector3(0, 0.34, 0)))
	return k


## Steel cell toilet 0.4 x 0.5 x 0.45 and a basin on the wall behind (back at -Z).
static func _toilet(_v: int) -> MeshKit:
	var k: MeshKit = K.kit()
	var s: Color = Color("aeb4bc")
	K.blk(k, K.P, 0, 0.0, 0.0, 0.4, 0.45, 0.45, s, 0.05)
	K.blk(k, K.P, 0, 0.45, 0.02, 0.36, 0.03, 0.38, Color("8a9098"), 0.01)
	K.blk(k, K.P, 0, 0.45, -0.22, 0.36, 0.4, 0.1, s, 0.03)
	K.blk(k, K.P, 0.62, 0.8, -0.2, 0.4, 0.16, 0.3, s, 0.05) # basin
	K.cy(k, K.P, 0.62, 0.5, -0.2, 0.025, 0.3, s, 6)
	return k


## Janitor's bucket on wheels (yellow, with a wringer) and a mop leaning in it; 0.4 x 0.5 x 1.3.
static func _mop_bucket(_v: int) -> MeshKit:
	var k: MeshKit = K.kit()
	K.blk(k, K.P, 0, 0.06, 0, 0.36, 0.34, 0.46, Color("f0c020"), 0.05)
	K.blk(k, K.P, 0, 0.0, 0, 0.36, 0.06, 0.46, Color("2a2a2e"), 0.01)
	K.blk(k, K.P, 0.19, 0.38, 0.0, 0.03, 0.14, 0.4, Color("2f6fd6"), 0.004)
	K.blk(k, K.P, 0, 0.4, -0.23, 0.3, 0.1, 0.03, Color("2f6fd6"), 0.004)
	var lean: Basis = Basis(Vector3.RIGHT, 0.12) * Basis(Vector3.BACK, 0.18)
	K.blkt(k, K.M, Vector3(-0.04, 0.78, 0.04), Vector3(0.028, 1.3, 0.028), lean, K.WOOD_L, 0.004)
	K.ball(k, K.M, Vector3(-0.17, 0.4, 0.0), Vector3(0.12, 0.09, 0.1), Color("e8e3da"), 0.25, 5.0)
	return k


## Prisoner tally on a wall, back at z 0 facing +Z, 0.9 x 0.5: groups of four strokes and a slash, a few groups of five, a
## smiley, and one stroke that is clearly a cheat. v 0..2 vary the count.
static func _tally(v: int) -> MeshKit:
	var k: MeshKit = K.kit()
	var ink: Color = Color("2a2418")
	var groups: int = 4 + v
	for g: int in groups:
		var x0: float = -0.4 + 0.19 * float(g % 5)
		var y0: float = 0.12 - 0.22 * float(g / 5)
		for i: int in 4:
			K.blk(k, K.M, x0 + 0.035 * float(i), y0 - 0.08, 0.0, 0.008, 0.16, 0.004, ink, 0.0)
		K.blkt(k, K.M, Vector3(x0 + 0.05, y0, 0.002), Vector3(0.16, 0.008, 0.004), Basis(Vector3.BACK, -0.6), ink, 0.0)
	return k


## Safe-deposit wall 3.0 w x 2.4 h x 0.3 deep, back at z 0 facing +Z: a steel frame with 10 x 8 drawers, brass pulls and number
## plates, two drawers hanging open with gold peeking out, a polished rail along the front.
static func _deposit_wall(_v: int) -> MeshKit:
	var k: MeshKit = K.kit()
	var steel: Color = Color("6c7480")
	K.blk(k, K.P, 0, 0, 0.14, 3.0, 2.4, 0.28, Color("3a4048"), 0.02)
	for cx: int in 10:
		for ry: int in 8:
			var x: float = -1.35 + 0.3 * float(cx)
			var y: float = 0.1 + 0.285 * float(ry)
			var open: bool = (cx == 3 and ry == 2) or (cx == 7 and ry == 5)
			K.blk(k, K.P, x, y, 0.29 + (0.2 if open else 0.0), 0.27, 0.25, 0.012 + (0.0), steel.lightened(0.05 * float((cx + ry) % 3)), 0.006)
			K.blk(k, K.P, x, y + 0.1, 0.305 + (0.2 if open else 0.0), 0.08, 0.012, 0.012, K.GOLD, 0.0)
			if open:
				K.blk(k, K.P, x, y, 0.2, 0.25, 0.02, 0.2, steel.darkened(0.2), 0.0)
				K.blk(k, K.P, x - 0.1, y, 0.2, 0.012, 0.2, 0.2, steel.darkened(0.2), 0.0)
				K.blk(k, K.P, x + 0.1, y, 0.2, 0.012, 0.2, 0.2, steel.darkened(0.2), 0.0)
				K.blk(k, K.P, x, y + 0.02, 0.35, 0.18, 0.05, 0.1, K.GOLD, 0.01)
	return k


## Wooden cash crate 0.9 x 0.5 x 0.6 with the lid ajar and banknote bundles inside; the "contributions" box. v 1 has no lid.
static func _cash_crate(v: int) -> MeshKit:
	var k: MeshKit = K.kit()
	K.blk(k, K.M, 0, 0, 0, 0.9, 0.5, 0.6, Color("a47a46"), 0.01)
	K.blk(k, K.M, 0, 0.0, 0.305, 0.86, 0.06, 0.012, K.WOOD_D, 0.0)
	K.blk(k, K.M, 0, 0.44, 0.305, 0.86, 0.06, 0.012, K.WOOD_D, 0.0)
	for i: int in 8:
		var c: Color = [Color("5a9a5a"), Color("6aaa6a"), Color("4a8a4a")][i % 3]
		K.blk(k, K.M, -0.32 + 0.16 * float(i % 5), 0.5, -0.12 + 0.2 * float(i / 5), 0.14, 0.07, 0.16, c, 0.01)
		K.blk(k, K.M, -0.32 + 0.16 * float(i % 5), 0.5, -0.12 + 0.2 * float(i / 5), 0.145, 0.03, 0.05, Color("f2e8c0"), 0.003)
	if v == 0:
		K.blkt(k, K.M, Vector3(0.0, 0.86, -0.2), Vector3(0.9, 0.04, 0.6), Basis(Vector3.RIGHT, 0.9), Color("b98a52"), 0.006)
	return k


## Burlap money sack 0.4 high tied at the neck with a gold $ patch; v 1 slumps over.
static func _money_bag(v: int) -> MeshKit:
	var k: MeshKit = K.kit()
	var cloth: Color = Color("b8a070")
	K.ball(k, K.M, Vector3(0, 0.2, 0), Vector3(0.24, 0.2, 0.22), cloth, 0.1, 2.0 + float(v))
	K.ball(k, K.M, Vector3(0, 0.38, 0), Vector3(0.09, 0.1, 0.09), cloth.darkened(0.1), 0.1, 5.0)
	k.cyl(K.M, 0.075, 0.03, 8, Color("7a5a2a"), Transform3D(Basis.IDENTITY, Vector3(0, 0.34, 0)))
	K.ball(k, K.M, Vector3(0, 0.5, 0), Vector3(0.14, 0.07, 0.12), cloth, 0.2, 9.0)
	K.blk(k, K.P, 0, 0.14, 0.2, 0.12, 0.12, 0.01, K.GOLD, 0.0)
	return k


## Gold ingot pyramid 0.9 x 0.4 deep: 4 + 3 + 2 + 1 bars of 0.22 x 0.07 x 0.12... with chunky chamfered ends.
static func _gold_stack(_v: int) -> MeshKit:
	var k: MeshKit = K.kit()
	for row: int in 4:
		var n: int = 4 - row
		for i: int in n:
			var x: float = (float(i) - float(n - 1) * 0.5) * 0.25
			K.blk(k, K.P, x, 0.09 * float(row), 0.0, 0.23, 0.09, 0.14, K.GOLD.lightened(0.05 * float(row % 2)), 0.025)
	return k
