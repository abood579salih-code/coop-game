class_name Level01StoryAtrium
extends RefCounted
## Atrium of Me (ground, x 28..52, z 2..38): giant self-portrait banners, donation boxes, an info kiosk, a plaque for the colossus,
## and the leftovers of the opening-night gala (confetti, balloons, sandwich boards).

const S = preload("res://art/dress/level01_storyprops.gd")


static func build(_holder: Node3D) -> void:
	var up: float = PI * 0.5
	# the big one over the north wall, two on the west wall, one on the east wall (paintings and doors left alone)
	_banner(Vector3(40.0, 3.4, 2.12), 0.0, 1.4, "THE COLLECTOR\nSELF-PORTRAIT No. 1\n(he sat for it twice)")
	_banner(Vector3(28.12, 3.0, 19.0), up, 1.0, "SELF-PORTRAIT No. 7\n(flattering)")
	_banner(Vector3(28.12, 3.0, 24.5), up, 1.0, "SELF-PORTRAIT No. 12\n(very flattering)")
	_banner(Vector3(51.88, 3.0, 15.5), -up, 1.0, "SELF-PORTRAIT No. 31\n(obviously)")
	_banner(Vector3(51.88, 3.0, 24.5), -up, 1.0, "ATRIUM OF ME\nadmission: your attention")
	S.put("donation_box", 0, Vector3(30.3, 0, 10.2), up, 1.0, 0.4)
	S.sign("DONATE TO THE COLLECTOR\n(for his collection)", Vector3(30.3, 0.36, 10.2) + Vector3(0.24, 0, 0), up, 0, 0, 0.034, Color("2a2118"), 8.0)
	S.put("donation_box", 0, Vector3(50.6, 0, 17.6), -up, 1.0, 0.4)
	S.sign("DONATE TO THE COLLECTOR\n(he needs more things)", Vector3(50.6, 0.36, 17.6) + Vector3(-0.24, 0, 0), -up, 0, 0, 0.034, Color("2a2118"), 8.0)
	S.put("info_kiosk", 0, Vector3(45.6, 0, 11.6), PI, 1.0, 0.7)
	S.label("INFORMATION\nask The Collector", Vector3(45.6, 1.56, 11.6 - 0.26), PI, 0.06, K_GOLD(), 9.0, 6.0)
	# plaque in front of the colossus
	if S.put("plaque_stand", 0, Vector3(40.0, 0, 27.5), 0.0, 1.0, 0.35, S.H_FREE):
		S.label("THE COLLECTOR\n(borrowed from himself)\nGOLD, 100% real*\n*gold-coloured", Vector3(40.0, 0.96, 27.5 + 0.02) + Vector3(0, 0.0, 0.0), 0.0, 0.045, Color("2a1a04"), 9.0, 0.0, -0.7)
	# gala leftovers
	for cp: Vector3 in [Vector3(36.4, 0, 18.8), Vector3(44.2, 0, 30.4), Vector3(33.0, 0, 26.0), Vector3(46.4, 0, 9.4), Vector3(41.0, 0, 33.4), Vector3(31.0, 0, 17.8), Vector3(38.0, 0, 6.8), Vector3(48.0, 0, 18.4)]:
		S.put("confetti", int(cp.x + cp.z) % 5, cp, S.rand() * TAU, 1.0, 0.0, S.H_FREE)
	for bp: Vector3 in [Vector3(30.2, 0, 4.0), Vector3(49.8, 0, 4.0), Vector3(30.6, 0, 35.4), Vector3(46.8, 0, 36.2)]:
		S.put("balloons", int(bp.x) % 6, bp, 0.0, 1.0, 0.45)
	S.put("sandwich_board", 2, Vector3(36.4, 0, 33.6), 0.1, 1.0, 0.4)
	S.label("OPENING NIGHT\nGALA 8PM\nDress code: borrowed", Vector3(36.4, 0.52, 33.6 + 0.19), 0.1, 0.06, Color("f4e9c9"), 9.0)
	S.put("sandwich_board", 0, Vector3(30.8, 0, 28.4), up + 0.2, 1.0, 0.4)
	S.label("PHOTOS WELCOME\n(all rights: his)", Vector3(30.8 + 0.19, 0.52, 28.4), up + 0.2, 0.06, Color("f4f4f0"), 9.0)
	S.put_solid("museum_bench", 0, Vector3(29.1, 0, 22.0), up, 1.0, 1.2)
	S.put_solid("museum_bench", 0, Vector3(50.9, 0, 25.4), up, 1.0, 1.2)
	S.put("fire_ext", 0, Vector3(51.93, 0, 13.0), -up, 1.0, 0.2, S.H_WALL | S.H_ROUTE)
	S.put("exit_sign", 0, Vector3(51.92, 3.3, 21.0), -up, 1.0, 0.0, S.H_WALL)
	S.put("cctv", 0, Vector3(28.12, 5.0, 2.12), PI * 0.25, 1.0, 0.2, S.H_WALL)
	S.put("cctv", 0, Vector3(51.88, 5.0, 2.12), -PI * 0.25, 1.0, 0.2, S.H_WALL)


static func K_GOLD() -> Color:
	return Color("f0c020")


static func _banner(pos: Vector3, yaw: float, scale: float, caption: String) -> void:
	if not S.free_at(Vector3(pos.x, 0.0, pos.z), 0.3, S.H_WALL | S.H_ROUTE):
		S.dropped.append("banner@%.1f,%.1f" % [pos.x, pos.z])
		return
	S.put("banner", 0, pos, yaw, scale, 0.0, S.H_FREE)
	var fwd: Vector3 = Vector3(sin(yaw), 0, cos(yaw))
	S.label(caption, pos + fwd * (0.03 * scale) + Vector3(0, -1.0 * scale, 0), yaw, 0.075 * scale, Color("f4cc58"), 20.0, 4.0)
