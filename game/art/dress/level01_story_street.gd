class_name Level01StoryStreet
extends RefCounted
## Gala Street (z 40..56): the red carpet to the front door with posts, searchlights and balloons, a bus shelter, posters on the
## facade, a poster pillar, mailbox, parking meters, a hot-dog cart, bags by the dock, laundry kit by the van. Reserves what the
## street dresser already placed (trees, lamps, cars, benches) so nothing overlaps it.

const S = preload("res://art/dress/level01_storyprops.gd")


static func build(_holder: Node3D) -> void:
	# what StreetDresser put there (see its _lamps/_trees/_furniture/_cars)
	for x: float in [4, 9, 16, 21, 28, 33, 40, 45, 52, 57, 64, 69, 76]:
		S.reserve(Vector3(x, 0.0, 41.0), 1.3)
	for x: float in [8, 13, 20, 25, 32, 37, 44, 49, 56, 61, 68, 73]:
		S.reserve(Vector3(x, 0.0, 55.1), 1.3)
	for x: float in [6, 20, 34, 48, 62, 76]:
		S.reserve(Vector3(x, 0.0, 43.7), 0.9)
	for x: float in [13, 27, 41, 55, 69]:
		S.reserve(Vector3(x, 0.0, 53.3), 0.9)
	for c: Array in [[9.0, 45.6], [22.0, 45.6], [58.0, 45.6], [48.0, 45.6], [14.0, 51.4], [34.0, 51.4], [70.0, 51.4], [41.0, 47.0], [9.0, 43.0]]:
		S.reserve(Vector3(float(c[0]), 0.0, float(c[1])), 3.2)
	for x: float in [12, 38, 64]:
		S.reserve(Vector3(x, 0.0, 41.5), 1.4)
	for x: float in [18, 49, 80]:
		S.reserve(Vector3(x, 0.0, 43.8), 0.8)
	S.reserve(Vector3(25.0, 0.0, 53.0), 1.0) # news box
	var walk: Callable = func(x: float, z: float) -> Vector3: return Vector3(x, StreetDresser.ground_y(Vector3(x, 0.0, z)), z)
	# the red carpet from the front door (x 67) to the kerb, chrome posts, searchlights, balloons, planters
	S.put("red_carpet", 0, walk.call(67.0, 42.25) + Vector3(0, 0.002, 0), 0.0, 1.0, 0.0, S.H_FREE)
	for sx: float in [65.4, 68.6]:
		for z: float in [40.9, 42.5, 44.0]:
			S.put("post", 1, walk.call(sx, z), 0.0, 1.0, 0.1, S.H_FREE)
		S.rope(walk.call(sx, 40.9) + Vector3(0, 0, 0), walk.call(sx, 42.5))
		S.rope(walk.call(sx, 42.5), walk.call(sx, 44.0))
	S.put("searchlight", 0, walk.call(62.4, 42.6), 0.4, 1.0, 0.0, S.H_FREE)
	S.put("searchlight", 0, walk.call(71.6, 42.6), -0.4, 1.0, 0.0, S.H_FREE)
	S.put("balloons", 2, walk.call(64.0, 41.4), 0.0, 1.0, 0.0, S.H_FREE)
	S.put("balloons", 5, walk.call(70.0, 41.4), 0.0, 1.0, 0.0, S.H_FREE)
	S.put("street_planter", 0, walk.call(62.6, 40.9), 0.0, 1.0, 0.0, S.H_FREE)
	S.put("street_planter", 0, walk.call(71.4, 40.9), 0.0, 1.0, 0.0, S.H_FREE)
	S.put("sandwich_board", 2, walk.call(60.6, 43.0), 0.3, 1.0, 0.0, S.H_FREE)
	S.label("GALA TONIGHT!\nRed carpet: heroes\nuse the other door", walk.call(60.6, 43.0) + Vector3(0.04, 0.52, 0.19), 0.3, 0.055, Color("f4e9c9"), 14.0)
	# bus shelter, pillar, mailbox, meters
	S.put("bus_shelter", 0, walk.call(48.4, 41.6), 0.0, 1.0, 1.5)
	S.put("poster_pillar", 0, walk.call(35.4, 42.3), 0.0, 1.0, 0.7)
	S.put("mailbox", 0, walk.call(24.6, 42.0), 0.0, 1.0, 0.4)
	for x: float in [24.0, 31.0, 62.0]:
		S.put("parking_meter", 0, walk.call(x, 43.5), 0.0, 1.0, 0.3)
	S.put("food_cart", 0, walk.call(29.0, 54.5), PI, 1.0, 1.1)
	S.label("HOT DOGS $9\n(borrowed sausages)", walk.call(29.0, 54.5) + Vector3(0, 1.45, -0.42), PI, 0.07, Color("f4f4f0"), 12.0, 5.0)
	S.put("trash_bags", 0, walk.call(1.4, 41.4), 0.4, 1.0, 0.7)
	S.put("trash_bags", 0, walk.call(18.6, 41.2), 2.0, 1.0, 0.7)
	S.put("laundry_cart", 0, walk.call(36.6, 46.2), 0.5, 1.0, 0.5, S.H_FREE)
	S.put("crate", 2, walk.call(44.7, 45.9), 0.2, 1.0, 0.0, S.H_FREE)
	S.put("crate", 0, walk.call(44.9, 47.0), -0.1, 1.0, 0.0, S.H_FREE)
	S.label("LAUNDRY\n(not stolen)", walk.call(44.9, 47.0) + Vector3(0, 0.5, 0.46), -0.1, 0.09, Color("2a1808"), 14.0)
	# posters on the facade between the windows (x gaps 29.2..32.8, 35.2..38.8, 41.2..44.8, 47.2..50.8)
	var words: Array[String] = ["GALA TONIGHT\n8 PM\nheroes welcome*\n*to donate", "MISSING:\nONE HERO\nIf found, do NOT\nreturn", "WANTED:\nFUN\nreward: none"]
	var xs: Array[float] = [30.4, 31.7, 36.4, 37.7, 42.4, 43.7, 48.4, 49.7]
	for i: int in xs.size():
		var v: int = i % 3
		S.put("poster", v, Vector3(xs[i], 1.9, 40.08), 0.0, 1.0, 0.0, S.H_WALL | S.H_FREE)
		S.label(words[v], Vector3(xs[i], 1.82, 40.092), 0.0, 0.045, Color("f4f0e4") if v != 1 else Color("1a1a1a"), 11.0)
