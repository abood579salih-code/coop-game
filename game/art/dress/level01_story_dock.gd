class_name Level01StoryDock
extends RefCounted
## Loading Dock (ground, x 2..26, z 26..38): stencilled crates on pallets, a forklift, hand truck, tarp over "specimens", tyres,
## drums, steel racks, a delivery log and a break corner. Keeps the aisle (x 11.3..14.7) and the lever and vent lanes clear.

const S = preload("res://art/dress/level01_storyprops.gd")
const CRATE_DIM: Array[Vector3] = [Vector3(0.9, 0.9, 0.9), Vector3(1.2, 0.8, 0.8), Vector3(0.6, 0.6, 0.6), Vector3(1.0, 1.2, 1.0)]


static func build(_holder: Node3D) -> void:
	var up: float = PI * 0.5
	# crate piles: [kind, variant, local x, y, z, local yaw, label]
	_pile(Vector3(24.5, 0, 29.8), -up, 0, [["crate", 0, -0.05, 0.115, 0.0, 0.0, "FRAGILE\n(his ego)"], ["crate", 2, 0.05, 1.015, 0.02, 0.2, "THIS WAY UP\n(it is)"]])
	_pile(Vector3(24.5, 0, 33.4), -up, 0, [["crate", 3, 0.0, 0.115, 0.0, 0.0, "TOTALLY NOT\nSTOLEN"], ["crate", 0, 0.02, 1.315, 0.0, -0.12, "BORROWED\nFROM: HEROES"]])
	_pile(Vector3(18.0, 0, 26.95), 0.0, 1, [["crate", 1, -0.1, 0.115, 0.0, 0.0, "HEAVY\n(emotionally)"], ["crate", 2, 0.35, 0.115, 0.15, 0.4, "FRAGILE"], ["crate", 2, -0.1, 0.915, 0.0, 0.15, "THIS WAY UP"]])
	_pile(Vector3(9.8, 0, 33.6), 0.3, 0, [["crate", 0, 0.0, 0.115, 0.0, 0.0, "HANDLE WITH\nCARE (his)"], ["crate", 2, 0.0, 1.015, 0.0, 0.5, "CAPES\n(not his)"]])
	_pile(Vector3(3.2, 0, 27.6), up, 0, [["crate", 1, 0.0, 0.0, 0.0, 0.0, "SPECIMEN 41\nreal cape"], ["crate", 0, 0.0, 0.8, 0.0, 0.1, "OPEN ME\nAND FACE\nTHE FEE"]])
	S.put("forklift", 0, Vector3(17.6, 0, 31.0), 1.25, 1.0, 1.4)
	S.put("hand_truck", 0, Vector3(9.4, 0, 26.35), 0.15, 1.0, 0.4, S.H_ROUTE)
	S.put("rack", 0, Vector3(5.3, 0, 26.3), 0.0, 1.0, 1.0)
	S.put("rack", 1, Vector3(7.3, 0, 26.3), 0.0, 1.0, 1.0)
	S.put("tarp_pile", 0, Vector3(3.5, 0, 30.4), up, 1.0, 1.0)
	S.label("DO NOT OPEN\nNOT CAPES", Vector3(3.35, 1.25, 30.4) + Vector3(0.3, 0, 0), up, 0.07, Color("f4f4f0"), 9.0, 6.0)
	S.put("tyres", 4, Vector3(3.1, 0, 33.4), 0.0, 1.0, 0.45)
	S.put("tyres", 3, Vector3(24.9, 0, 36.9), 0.0, 1.0, 0.45)
	S.put("barrel", 0, Vector3(23.4, 0, 37.2), 0.0, 1.0, 0.35)
	S.put("barrel", 1, Vector3(24.1, 0, 36.0), 0.0, 1.0, 0.35)
	S.put("barrel", 3, Vector3(22.8, 0, 36.3), 0.0, 1.0, 0.35)
	S.put("trolley", 0, Vector3(8.6, 0, 30.2), 0.5, 1.0, 0.8)
	S.put("water_cooler", 0, Vector3(2.8, 0, 28.0), up, 1.0, 0.3)
	S.put("break_table", 0, Vector3(18.0, 0, 36.4), 0.0, 1.0, 0.9)
	S.put("fire_ext", 0, Vector3(25.93, 0, 27.0), -up, 1.0, 0.2, S.H_WALL | S.H_ROUTE)
	S.put_pf("cone", 0, Vector3(23.2, 0, 34.6), 0.0, 1.0, 0.25)
	S.put_pf("cone", 0, Vector3(19.0, 0, 35.2), 0.0, 1.0, 0.25)
	S.put("cctv", 0, Vector3(25.88, 5.0, 26.12), PI * 1.25, 1.0, 0.2, S.H_WALL)
	S.put("cctv", 0, Vector3(2.12, 5.0, 37.88), PI * 0.25 - 0.0, 1.0, 0.2, S.H_WALL)
	# delivery log on the west wall, safety score over the lever corner, shutter instructions
	S.put("notice_board", 0, Vector3(2.08, 1.7, 32.0), up, 1.0, 0.0, S.H_WALL)
	S.label("DELIVERY LOG\n08:00  1 cape (borrowed)\n09:30  12 boots (borrowed)\n11:00  3 hats (borrowed)\n11:05  1 ego (his own)", Vector3(2.12, 1.7, 32.0) + Vector3(0.0, -0.02, 0), up, 0.065, Color("1a1208"), 10.0)
	S.sign("SAFETY FIRST\n0 days since a hero\nwas borrowed", Vector3(2.1, 2.9, 36.2), up, 1, 1, 0.09, Color("151515"), 14.0)
	S.sign("HARD HATS REQUIRED\nalso capes, also dignity", Vector3(17.0, 3.4, 26.04), 0.0, 2, 1, 0.1, Color("151515"), 16.0)
	S.sign("DOCK 1\nDELIVERIES ONLY\nNo heroes, no complaints", Vector3(13.0, 4.1, 37.92), PI, 2, 2, 0.1, Color("f4f4f0"), 16.0)


## One pallet pile: local offsets are rotated by yaw about the pile origin. `pallet` 0 = whole, 1 = broken.
static func _pile(pos: Vector3, yaw: float, pallet: int, items: Array) -> void:
	if not S.put("pallet", pallet, pos, yaw + 0.0, 1.0, 0.8):
		return
	var rot: Basis = Basis(Vector3.UP, yaw)
	for it: Array in items:
		var local: Vector3 = Vector3(float(it[2]), float(it[3]), float(it[4]))
		var wp: Vector3 = pos + rot * local
		var cy: float = yaw + float(it[5])
		S.put(String(it[0]), int(it[1]), wp, cy, 1.0, 0.0, S.H_WALL)
		var d: Vector3 = CRATE_DIM[int(it[1]) % 4]
		var out: Vector3 = Vector3(sin(cy), 0, cos(cy))
		S.label(String(it[6]), wp + Vector3(0, d.y * 0.55, 0) + out * (d.z * 0.5 + 0.012), cy, minf(0.1, d.x * 0.13), Color("2a1808"), 10.0)
