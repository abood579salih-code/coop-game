class_name Level01StoryShop
extends RefCounted
## Gift Shop (ground, x 54..66, z 2..10): plush heroes and mugs on top of the shelves, a spinner rack, a till counter, a cardboard
## Collector for selfies, a clearance bin, a T-shirt rack and a lot of unrealistic signage. The shelf units and the door to the
## window lane are left alone.

const S = preload("res://art/dress/level01_storyprops.gd")


static func build(_holder: Node3D) -> void:
	var up: float = PI * 0.5
	for sx: float in [56.5, 60.0, 63.5]:
		S.put("shelf_top", 0, Vector3(sx, 2.0, 5.0), 0.0 if sx != 63.5 else PI, 1.0, 0.0, S.H_FREE)
	S.put("spinner_rack", 0, Vector3(58.3, 0, 8.7), 0.0, 1.0, 0.35)
	S.put("spinner_rack", 0, Vector3(64.3, 0, 9.2), 0.0, 1.0, 0.35)
	S.label("POSTCARDS\n$4 (he took the photos\nfrom your phone)", Vector3(58.3, 1.95, 8.7), 0.0, 0.05, Color("f4e9c9"), 8.0, 5.0)
	# till counter on the east wall: front faces the room
	if S.put("counter", 0, Vector3(65.35, 0, 7.0), -up, 1.0, 0.9):
		S.put("shop_till", 0, Vector3(65.35, 1.03, 7.7), -up, 1.0, 0.0, S.H_FREE)
		for i: int in 5:
			S.put("mug", i, Vector3(65.3, 1.03, 6.0 + 0.2 * float(i)), 0.0, 1.0, 0.0, S.H_FREE)
		S.put("plush", 2, Vector3(65.4, 1.03, 6.35), -up, 1.4, 0.0, S.H_FREE)
		S.label("CASH ONLY\nCards accepted\nif signed by The Collector", Vector3(65.04, 0.58, 7.0), -up, 0.06, Color("f4e9c9"), 8.0)
	S.put("cutout", 0, Vector3(55.8, 0, 8.9), S.facing(Vector3(55.8, 0, 8.9), Vector3(61, 0, 10.5)), 1.0, 0.45)
	S.sign("SELFIE WITH THE COLLECTOR\n$20  (he insists)", Vector3(55.0, 2.2, 10.05), PI, 1, 3, 0.07, Color("f4cc58"), 10.0)
	S.put("clearance_bin", 0, Vector3(55.0, 0, 5.0), up, 1.0, 0.5)
	S.label("CLEARANCE\nEVERYTHING MUST GO\n(he will not let it)", Vector3(55.0, 1.33, 5.0 + 0.012), 0.0, 0.05, Color("fff4d0"), 9.0, 4.0)
	S.put("tshirt_rack", 0, Vector3(65.0, 0, 3.4), up, 1.0, 0.6)
	for pp: Array in [[56.0, 7.9, 0], [57.6, 8.4, 1], [58.9, 7.7, 2], [62.2, 8.0, 0]]:
		S.put("plush", int(pp[2]), Vector3(float(pp[0]), 0.0, float(pp[1])), S.rand() * TAU, 1.3, 0.0, S.H_FREE)
	S.sign("EXIT THROUGH THE GIFT SHOP\nis mandatory", Vector3(61.0, 4.0, 9.93), PI, 2, 3, 0.1, Color("f4cc58"), 14.0)
	S.sign("NO REFUNDS\nNO HEROES\nNO LOOKING AT THE WINDOW", Vector3(57.4, 3.4, 2.05), 0.0, 1, 2, 0.07, Color("f4f4f0"), 10.0)
	S.put("fire_ext", 0, Vector3(54.08, 0, 9.4), up, 1.0, 0.2, S.H_WALL | S.H_ROUTE)
	S.put("cctv", 0, Vector3(65.88, 5.0, 2.12), -PI * 0.25, 1.0, 0.2, S.H_WALL)
