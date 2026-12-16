class_name Level01StoryLobby
extends RefCounted
## Lobby (ground, x 54..78, z 12..38): desk clutter, ticket-turnstile signage, a coat check, the opening-night buffet, balloons, a
## velvet queue, brochure racks and the welcome mat. Leaves the door lanes (front door to turnstile, atrium door to desk) open.

const S = preload("res://art/dress/level01_storyprops.gd")


static func build(_holder: Node3D) -> void:
	var up: float = PI * 0.5
	# reception desk (the gameplay box is at 63,21, 5 x 1 x 1; top at y = 1.1)
	S.put("desk_set", 0, Vector3(61.6, 1.1, 21.1), 0.0, 1.0, 0.0, S.H_FREE)
	S.put("desk_set", 0, Vector3(64.6, 1.1, 21.1), 0.3, 0.9, 0.0, S.H_FREE)
	S.label("DESK DARLENE\n(talk to me)", Vector3(63.0, 0.66, 21.515), 0.0, 0.075, Color("f4cc58"), 10.0, 5.0)
	# turnstile signage: on the partitions and on a board
	S.sign("STAFF ONLY BEYOND THIS POINT\nand heroes, apparently", Vector3(59.0, 1.55, 27.13), 0.0, 2, 3, 0.09, Color("f4cc58"), 12.0)
	S.sign("NO PHOTOS\nexcept of The Collector", Vector3(72.0, 1.55, 27.13), 0.0, 1, 2, 0.07, Color("f4f4f0"), 10.0)
	S.put("sandwich_board", 1, Vector3(62.0, 0, 30.6), 0.2, 1.0, 0.4)
	S.label("TICKETS $50\nHEROES FREE\n(they paid already)", Vector3(62.0 + 0.04, 0.52, 30.6 + 0.19), 0.2, 0.06, Color("151515"), 10.0)
	# visitor queue: red posts and ropes either side of the front door lane
	var qz: Array[float] = [30.5, 32.5, 34.5, 36.5]
	for side: float in [63.4, 68.9]:
		for i: int in qz.size():
			S.put("post", 2, Vector3(side, 0, qz[i]), 0.0, 1.0, 0.1, S.H_WALL)
			if i + 1 < qz.size():
				S.rope(Vector3(side, 0, qz[i]), Vector3(side, 0, qz[i + 1]))
	S.put("mat", 0, Vector3(67.0, 0, 37.0), 0.0, 1.0, 0.0, S.H_FREE)
	S.put("mat", 1, Vector3(60.5, 0, 36.9), 0.1, 1.0, 0.0, S.H_FREE)
	S.put("exit_sign", 0, Vector3(67.0, 3.3, 37.92), PI, 1.0, 0.0, S.H_WALL)
	# coat check on the east wall (the display case sits at z 33)
	if S.put("counter", 1, Vector3(75.6, 0, 29.8), -up, 1.0, 1.0):
		S.put("coat_rack", 0, Vector3(77.2, 0, 29.8), -up, 1.0, 0.0, S.H_FREE)
		S.sign("COAT CHECK\nyour cape too: $2", Vector3(77.96, 3.0, 29.8), -up, 2, 3, 0.11, Color("f4cc58"), 12.0)
	# gala buffet by the cell door, balloons either side
	if S.put("buffet", 0, Vector3(68.0, 0, 14.9), 0.0, 1.0, 1.6):
		S.put("balloons", 0, Vector3(65.4, 0, 13.4), 0.0, 1.0, 0.45)
		S.put("balloons", 3, Vector3(70.7, 0, 13.4), 0.0, 1.0, 0.45)
		S.label("TAKE ONE\n(he counted)", Vector3(68.0, 0.78 + 0.05, 15.35), 0.0, 0.045, Color("2a2118"), 6.0)
	S.sign("OPENING NIGHT GALA\nFREE CANAPES*   *not free", Vector3(68.0, 3.4, 12.08), 0.0, 2, 3, 0.1, Color("f4cc58"), 16.0)
	for bp: Vector3 in [Vector3(55.4, 0, 12.9), Vector3(77.0, 0, 25.6), Vector3(55.4, 0, 36.6)]:
		S.put("balloons", int(bp.x + bp.z) % 6, bp, 0.0, 1.0, 0.45)
	for cp: Vector3 in [Vector3(60.0, 0, 15.5), Vector3(70.0, 0, 18.5), Vector3(58.0, 0, 33.0), Vector3(73.0, 0, 35.5)]:
		S.put("confetti", int(cp.x * 3.0) % 5, cp, S.rand() * TAU, 1.0, 0.0, S.H_FREE)
	# brochure racks and fire safety on the atrium-side wall, cameras
	S.put("brochure_rack", 0, Vector3(54.11, 0, 31.2), up, 1.0, 0.3, S.H_WALL | S.H_ROUTE)
	S.put("brochure_rack", 0, Vector3(54.11, 0, 16.6), up, 1.0, 0.3, S.H_WALL | S.H_ROUTE)
	S.sign("FREE BROCHURES\n(a few pages are about him)", Vector3(54.08, 2.3, 31.2), up, 1, 0, 0.06, Color("2a2118"), 9.0)
	S.put("fire_ext", 0, Vector3(54.08, 0, 26.2), up, 1.0, 0.2, S.H_WALL | S.H_ROUTE)
	S.put("cctv", 0, Vector3(54.12, 5.0, 12.12), PI * 0.25, 1.0, 0.2, S.H_WALL)
	S.put("cctv", 0, Vector3(77.88, 5.0, 12.12), -PI * 0.25, 1.0, 0.2, S.H_WALL)
	S.put("cctv", 0, Vector3(54.12, 5.0, 37.88), PI * 0.75, 1.0, 0.2, S.H_WALL)
