class_name Level01StoryTerrace
extends RefCounted
## Statue Terrace (upper, outdoor, x 54..78, z 28..38): the opening-night after-party. Patio tables with parasols, planters on the
## parapet, festoon lights, a half-eaten gala cake, an ice bucket, patio heaters. The door-to-zipline lane stays open.

const S = preload("res://art/dress/level01_storyprops.gd")
const Y: float = 6.0


static func build(_holder: Node3D) -> void:
	var up: float = PI * 0.5
	var tables: Array[Vector3] = [Vector3(60.0, Y, 30.6), Vector3(66.5, Y, 30.6), Vector3(72.5, Y, 30.6)]
	for i: int in tables.size():
		var t: Vector3 = tables[i]
		if not S.put("patio_table", i % 2, t, 0.0, 1.0, 0.8):
			continue
		S.put("umbrella", i % 2, t, 0.0, 1.0, 0.0, S.H_FREE)
		S.put("patio_chair", i % 2, t + Vector3(-0.75, 0, 0.1), up, 1.0, 0.0, S.H_FREE)
		S.put("patio_chair", 1 - i % 2, t + Vector3(0.78, 0, -0.2), -up + 0.3, 1.0, 0.0, S.H_FREE)
		S.put("patio_chair", i % 2, t + Vector3(0.1, 0, 0.85), PI + 0.4, 1.0, 0.0, S.H_FREE)
	if S.put("patio_table", 0, Vector3(76.0, Y, 31.2), 0.0, 1.0, 0.8):
		S.put("gala_cake", 0, Vector3(76.0, Y + 0.745, 31.2), 0.0, 1.0, 0.0, S.H_FREE)
		S.label("OPENING NIGHT\n(he ate half)", Vector3(76.0, Y + 0.12, 31.2 + 0.52), 0.0, 0.05, Color("f4f4f0"), 8.0)
	S.put("ice_bucket", 0, Vector3(56.2, Y, 36.0), 0.0, 1.0, 0.4)
	S.put("patio_heater", 0, Vector3(57.6, Y, 29.5), 0.0, 1.0, 0.4)
	S.put("patio_heater", 0, Vector3(75.0, Y, 29.4), 0.0, 1.0, 0.4)
	for i: int in 4:
		S.put("planter_box", i % 3, Vector3(60.0 + 3.7 * float(i), Y, 37.55), 0.0, 1.0, 0.7)
	S.put("planter_box", 1, Vector3(77.55, Y, 33.9), up, 1.0, 0.7)
	S.put("planter_box", 0, Vector3(77.55, Y, 36.0), up, 1.0, 0.7)
	# festoon lights: four poles along z 29.0 with strings between them, one cross string to the tables
	var px: Array[float] = [55.6, 61.8, 68.0, 74.2]
	for i: int in px.size():
		S.put("festoon_pole", 0, Vector3(px[i], Y, 29.2), 0.0, 1.0, 0.3)
		if i + 1 < px.size():
			S.put("string_lights", 2, Vector3(px[i], Y + 2.65, 29.2), 0.0, 1.0, 0.0, S.H_FREE)
	for cp: Vector3 in [Vector3(63.0, Y, 33.2), Vector3(69.0, Y, 31.0), Vector3(58.0, Y, 33.8), Vector3(73.0, Y, 33.6)]:
		S.put("confetti", int(cp.x) % 5, cp, S.rand() * TAU, 1.0, 0.0, S.H_FREE)
	S.put("balloons", 1, Vector3(64.5, Y, 31.9), 0.0, 1.0, 0.45)
	S.put("balloons", 4, Vector3(70.4, Y, 32.2), 0.0, 1.0, 0.45)
	S.put("cooler", 0, Vector3(55.4, Y, 35.0), 0.4, 1.0, 0.4)
	S.sign("STATUE TERRACE\nplease do not feed the statue\n(he is not real. he is mine.)", Vector3(66.0, Y + 2.3, 28.06), 0.0, 2, 3, 0.1, Color("f4cc58"), 14.0)
	S.put("fire_ext", 0, Vector3(54.07, Y, 29.5), up, 1.0, 0.2, S.H_WALL | S.H_ROUTE)
