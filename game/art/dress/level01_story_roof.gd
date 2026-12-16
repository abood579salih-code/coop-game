class_name Level01StoryRoof
extends RefCounted
## Roof (y 12): vents, air-conditioning units, antennae, a water tank, a guards' secret deck-chair corner, cables, dishes and
## chimneys, placed only on the real roof slabs, away from the skylight and the hatch-to-skylight lane.

const S = preload("res://art/dress/level01_storyprops.gd")
const Y: float = 12.0
## roof slabs (x0, z0, x1, z1): the museum roof surfaces (Roof_0 .. Roof_13 in the level)
const SLABS: Array[Rect2] = [Rect2(2, 2, 24, 16), Rect2(28, 2, 24, 8), Rect2(54, 2, 24, 24), Rect2(28, 12, 12, 8), Rect2(42, 12, 10, 8), Rect2(28, 20, 8, 16), Rect2(44, 20, 8, 18), Rect2(36, 28, 8, 10)]


static func on_roof(p: Vector3, margin: float) -> bool:
	for r: Rect2 in SLABS:
		if r.grow(-margin).has_point(Vector2(p.x, p.z)):
			return true
	return false


static func build(_holder: Node3D) -> void:
	S.reserve(Vector3(40.0, Y, 24.0), 5.2) # skylight hole and its frame
	for x: float in [8.0, 18.0, 30.0, 44.0, 70.0]: # the existing rooftop units at z 3.4
		S.reserve(Vector3(x, Y, 3.4), 2.0)
	var lanes: Array[Array] = [[29.0, 37.0, 36.0, 27.0, Y, 1.6], [36.0, 27.0, 40.0, 24.0, Y, 2.0]]
	for ln: Array in lanes:
		S.add_lane(float(ln[0]), float(ln[1]), float(ln[2]), float(ln[3]), float(ln[4]), float(ln[5]))
	var ac: Array[Array] = [[6.0, 6.5, 0.2, 0], [14.5, 11.0, 1.6, 1], [22.5, 14.8, 0.0, 0], [34.0, 6.5, 3.1, 0], [48.0, 6.0, 0.4, 1], [60.0, 6.0, 0.0, 0], [72.0, 12.0, 1.57, 1],
		[58.0, 21.5, 0.0, 0], [70.0, 22.0, 3.1, 0], [33.0, 17.0, 0.0, 1], [47.0, 16.5, 1.0, 0], [31.0, 31.0, 0.0, 0], [48.0, 32.0, 0.0, 0]]
	for a: Array in ac:
		var p: Vector3 = Vector3(float(a[0]), Y, float(a[1]))
		if on_roof(p, 1.0):
			S.put("ac_unit", int(a[3]), p, float(a[2]), 1.0, 0.9)
	var vents: Array[Array] = [[4.5, 4.5, 0], [9.5, 14.5, 1], [24.0, 6.5, 0], [16.0, 16.5, 0], [32.0, 8.5, 1], [41.0, 8.4, 0], [50.0, 8.2, 0], [56.0, 10.0, 1], [66.0, 14.0, 0],
		[75.0, 5.0, 0], [76.0, 16.0, 1], [60.0, 24.0, 0], [49.5, 26.0, 0], [31.0, 24.0, 1], [40.5, 36.0, 0], [34.0, 34.5, 0], [30.5, 14.5, 0]]
	for vtx: Array in vents:
		var p: Vector3 = Vector3(float(vtx[0]), Y, float(vtx[1]))
		if on_roof(p, 0.6):
			S.put("vent_pipe", int(vtx[2]), p, 0.0, 1.0, 0.4)
	for a: Array in [[4.0, 3.6], [76.0, 3.6], [50.6, 18.6], [30.0, 22.0]]:
		var p: Vector3 = Vector3(float(a[0]), Y, float(a[1]))
		if on_roof(p, 0.9):
			S.put("antenna", 0, p, 0.0, 1.0, 0.7)
	S.put("water_tank", 0, Vector3(23.0, Y, 15.8), 0.0, 1.0, 1.1)
	# the guards' secret chill corner
	S.put("deck_chair", 0, Vector3(9.6, Y, 15.0), 0.2, 1.0, 0.6)
	S.put("deck_chair", 0, Vector3(11.4, Y, 15.2), -0.1, 1.0, 0.6)
	S.put("cooler", 1, Vector3(12.7, Y, 15.4), 0.3, 1.0, 0.4)
	S.label("GUARDS ONLY\nthis never happened", Vector3(10.5, Y + 1.3, 16.6), PI, 0.07, Color("f4e9c9"), 12.0, 5.0)
	S.put("sat_dish", 0, Vector3(46.0, Y, 17.2), -0.8, 1.0, 0.5)
	S.put("sat_dish", 0, Vector3(75.0, Y, 22.5), 2.8, 1.0, 0.5)
	for c: Array in [[3.6, 16.4], [52.6 - 1.2, 6.0], [74.0, 24.4]]:
		var p: Vector3 = Vector3(float(c[0]), Y, float(c[1]))
		if on_roof(p, 0.8):
			S.put("chimney", 0, p, 0.0, 1.0, 0.6)
	for cr: Array in [[7.0, 4.4, 0], [16.0, 4.4, 0], [38.0, 5.0, 0], [62.0, 4.6, 0], [20.0, 13.0, 0], [68.0, 20.0, 0]]:
		var p: Vector3 = Vector3(float(cr[0]), Y, float(cr[1]))
		if on_roof(p, 0.8):
			S.put("cable_run", int(cr[2]), p, 0.0, 1.0, 0.0, S.H_FREE)
