class_name Level01StoryAnteroom
extends RefCounted
## Laser Hall (upper, x 28..52, z 2..10): emitter housings with red lenses at the three beam heights, warning signs, cameras, a
## dropped guard hat, cables and a mop bucket. The beams themselves are the level's own (x = 37, z 2..10).

const S = preload("res://art/dress/level01_storyprops.gd")
const Y: float = 6.0


static func build(_holder: Node3D) -> void:
	var up: float = PI * 0.5
	S.put("laser_housing", 0, Vector3(37.0, Y, 2.0), 0.0, 1.0, 0.0, S.H_WALL)
	S.put("laser_housing", 0, Vector3(37.0, Y, 10.0), PI, 1.0, 0.0, S.H_WALL)
	S.sign("DANGER: LASERS\ndo not touch, lick or limbo", Vector3(32.5, Y + 1.9, 2.05), 0.0, 2, 1, 0.1, Color("151515"), 14.0)
	S.sign("DANGER: LASERS\ndo not touch, lick or limbo", Vector3(41.5, Y + 1.9, 2.05), 0.0, 2, 1, 0.1, Color("151515"), 14.0)
	S.sign("MIND THE BEAMS\nthey are hot", Vector3(33.5, Y + 1.9, 9.95), PI, 1, 2, 0.08, Color("f4f4f0"), 12.0)
	S.sign("SECURITY\nMonitor Mo is on break\n(always)", Vector3(28.08, Y + 4.4, 7.0), up, 1, 0, 0.07, Color("2a2118"), 10.0)
	S.sign("THE VAULT\nauthorised persons only\n(and persistent ones)", Vector3(51.92, Y + 4.4, 7.0), -up, 2, 3, 0.1, Color("f4cc58"), 12.0)
	S.put("guard_hat", 0, Vector3(35.4, Y, 8.7), 2.2, 1.0, 0.3)
	S.label("lost: 1 hat\n(guard: no longer here)", Vector3(35.4, Y + 0.02, 9.2), 0.0, 0.04, Color("f4e9c9"), 6.0)
	S.put("cable_run", 0, Vector3(44.5, Y, 2.35), 0.0, 1.0, 0.2, S.H_WALL)
	S.put("cable_run", 1, Vector3(46.5, Y, 8.8), 0.0, 1.0, 0.4)
	S.put("mop_bucket", 0, Vector3(29.4, Y, 9.0), 0.7, 1.0, 0.4)
	S.put("wet_sign", 0, Vector3(30.8, Y, 8.8), 0.4, 1.0, 0.3)
	S.put("fire_ext", 0, Vector3(51.93, Y, 2.9), -up, 1.0, 0.2, S.H_WALL | S.H_ROUTE)
	S.put("cctv", 0, Vector3(28.12, Y + 5.0, 2.12), PI * 0.25, 1.0, 0.2, S.H_WALL)
	S.put("cctv", 0, Vector3(51.88, Y + 5.0, 9.88), PI * 1.25, 1.0, 0.2, S.H_WALL)
