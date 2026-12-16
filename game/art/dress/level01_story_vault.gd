class_name Level01StoryVault
extends RefCounted
## The Vault (upper, x 54..78, z 2..26): plinths with the "real" artifacts behind ropes, crates of "contributions", sacks and gold,
## a wall of deposit boxes, chandeliers. Leaves the pedestals, the centerpiece and the door-to-pedestal lanes alone.

const S = preload("res://art/dress/level01_storyprops.gd")
const Y: float = 6.0
const REAL: Array[Array] = [
	["THE REAL CAPE\n(the other one was a copy)", 1], ["VALOR'S SHIELD\nthe good one", 0], ["BOLT BOY'S BOLT\nstill warm", 4], ["GOLDEN FIST\nmint condition", 6],
	["THE IRON-ISH HELMET\nunbent", 2], ["MIGHTY MAX'S BOOTS\nsized up", 3], ["LADY LIGHTNING'S\nGOGGLES", 5], ["HIS CROWN\n(spare)", 7],
]


static func build(_holder: Node3D) -> void:
	var up: float = PI * 0.5
	var spots: Array[Array] = [[55.8, 12.6, up], [55.8, 19.4, up], [55.8, 24.0, up], [76.2, 12.6, -up], [76.2, 19.4, -up], [76.2, 24.0, -up], [60.0, 24.4, PI], [70.0, 24.4, PI]]
	for i: int in spots.size():
		var sp: Array = spots[i]
		var pos: Vector3 = Vector3(float(sp[0]), Y, float(sp[1]))
		if not S.put_solid("plinth", 0, pos, float(sp[2]), 1.0, 0.75):
			continue
		var art: Array = REAL[i]
		S.put("artifact", int(art[1]), pos + Vector3(0, 1.06, 0), float(sp[2]), 1.0, 0.0, S.H_FREE)
		var fwd: Vector3 = Vector3(sin(float(sp[2])), 0, cos(float(sp[2])))
		S.sign(String(art[0]), pos + fwd * 0.465 + Vector3(0, 0.62, 0), float(sp[2]), 0, 3, 0.034, Color("f4cc58"), 10.0)
		var h: float = 1.05
		var c: Array[Vector3] = [pos + Vector3(-h, 0, -h), pos + Vector3(h, 0, -h), pos + Vector3(h, 0, h), pos + Vector3(-h, 0, h)]
		for k: int in 4:
			S.put("post", 2, c[k], 0.0, 1.0, 0.1, S.H_FREE)
			S.rope(c[k], c[(k + 1) % 4])
	# the "contributions": crates stacked in the corners, sacks and gold at their feet
	S.put("cash_crate", 0, Vector3(76.3, Y, 3.7), -0.2, 1.0, 0.7)
	S.put("cash_crate", 1, Vector3(76.4, Y + 0.5, 3.7), 0.15, 1.0, 0.0, S.H_FREE)
	S.label("CONTRIBUTIONS\n(voluntary)", Vector3(75.82, Y + 0.28, 3.7 + 0.1), -up - 0.2, 0.07, Color("2a1808"), 9.0)
	S.put("cash_crate", 0, Vector3(55.6, Y, 3.6), 0.3, 1.0, 0.7)
	S.put("cash_crate", 1, Vector3(56.9, Y, 3.5), -0.2, 1.0, 0.6)
	S.label("DONATIONS\n(involuntary)", Vector3(55.8, Y + 0.28, 4.0), 0.3, 0.07, Color("2a1808"), 9.0)
	S.put("money_bag", 0, Vector3(74.7, Y, 4.0), 0.0, 1.3, 0.3)
	S.put("money_bag", 1, Vector3(75.2, Y, 5.0), 0.8, 1.1, 0.3)
	S.put("money_bag", 0, Vector3(57.4, Y, 4.8), 0.4, 1.2, 0.3)
	S.put("gold_stack", 0, Vector3(77.0, Y, 7.2), -up, 1.2, 0.6)
	S.put("gold_stack", 0, Vector3(55.2, Y, 9.0), up, 1.0, 0.6)
	S.label("TOTALLY NOT\nSTOLEN GOLD", Vector3(76.62, Y + 0.28, 7.2), -up, 0.06, Color("f4cc58"), 8.0, 4.0)
	# the deposit wall on the north wall, either side of the pedestals' lane
	S.put("deposit_wall", 0, Vector3(61.9, Y, 2.0), 0.0, 1.0, 0.0, S.H_WALL)
	S.put("deposit_wall", 0, Vector3(70.1, Y, 2.0), 0.0, 1.0, 0.0, S.H_WALL)
	S.sign("VAULT\nall contents borrowed\nplease do not ask from whom", Vector3(66.0, Y + 2.4, 2.06), 0.0, 2, 3, 0.1, Color("f4cc58"), 16.0)
	S.put_pf("chandelier", 0, Vector3(65.0, 11.7, 12.0), 0.0, 1.3, 0.0, S.H_FREE)
	S.put_pf("chandelier", 0, Vector3(65.0, 11.7, 21.5), 0.0, 1.3, 0.0, S.H_FREE)
	S.put("cctv", 0, Vector3(77.88, Y + 5.0, 2.12), -PI * 0.25, 1.0, 0.2, S.H_WALL)
	S.put("cctv", 0, Vector3(54.12, Y + 5.0, 25.88), PI * 0.75, 1.0, 0.2, S.H_WALL)
