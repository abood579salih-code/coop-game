class_name Level01StoryMezzanine
extends RefCounted
## Mezzanine (upper, x 28..52, z 12..38; the void x 32..48, z 16..34): "100% borrowed" banners draped over the void rails (read from
## the atrium floor too), planters along the outer wall, benches, vitrines in the corners.

const S = preload("res://art/dress/level01_storyprops.gd")
const Y: float = 6.0
const LINES: Array[String] = ["THE COLLECTOR\n100% BORROWED", "THE COLLECTOR\nPURELY MINE", "MUSEUM OF ME\nOPEN LATE", "BORROWED WITH LOVE\n(his)"]


static func build(_holder: Node3D) -> void:
	var up: float = PI * 0.5
	var n: int = 0
	var rail_top: float = Y + 1.1
	# banners hang on the void side of each rail
	for bx: float in [36.0, 44.0]:
		_banner(Vector3(bx, rail_top, 16.04), 0.0, n)
		n += 1
		_banner(Vector3(bx, rail_top, 33.96), PI, n)
		n += 1
	for bz: float in [22.0, 28.0]:
		_banner(Vector3(31.94, rail_top, bz), up, n)
		n += 1
		_banner(Vector3(48.06, rail_top, bz), -up, n)
		n += 1
	S.put("planter_box", 0, Vector3(34.0, Y, 12.4), 0.0, 1.0, 0.7)
	S.put("planter_box", 1, Vector3(47.0, Y, 12.4), 0.0, 1.0, 0.7)
	S.put("planter_box", 2, Vector3(28.4, Y, 22.0), up, 1.0, 0.7)
	S.put("planter_box", 0, Vector3(28.4, Y, 28.5), up, 1.0, 0.7)
	S.put("planter_box", 1, Vector3(51.6, Y, 20.0), -up, 1.0, 0.7)
	S.put_solid("museum_bench", 0, Vector3(28.7, Y, 25.2), up, 1.0, 1.2)
	S.put_solid("museum_bench", 0, Vector3(51.3, Y, 25.4), up, 1.0, 1.2)
	S.put_solid("display_case", 0, Vector3(29.3, Y, 13.2), 0.0, 1.0, 1.1)
	S.put_solid("display_case", 0, Vector3(50.7, Y, 13.2), 0.0, 1.0, 1.1)
	S.sign("MEZZANINE\nbest view of the Atrium of Me\n(best view of me)", Vector3(35.0, Y + 3.0, 12.06), 0.0, 2, 3, 0.1, Color("f4cc58"), 14.0)
	S.put("exit_sign", 0, Vector3(51.92, Y + 3.3, 33.0), -up, 1.0, 0.0, S.H_WALL)
	S.put("fire_ext", 0, Vector3(28.07, Y, 19.2), up, 1.0, 0.2, S.H_WALL | S.H_ROUTE)
	S.put("cctv", 0, Vector3(28.12, Y + 5.0, 12.12), PI * 0.25, 1.0, 0.2, S.H_WALL)
	S.put("cctv", 0, Vector3(51.88, Y + 5.0, 12.12), -PI * 0.25, 1.0, 0.2, S.H_WALL)


static func _banner(pos: Vector3, yaw: float, n: int) -> void:
	S.put("rail_banner", 0, pos, yaw, 1.0, 0.0, S.H_FREE)
	var fwd: Vector3 = Vector3(sin(yaw), 0, cos(yaw))
	S.label(LINES[n % LINES.size()], pos + fwd * 0.016 + Vector3(0, -0.85, 0), yaw, 0.1, Color("f4cc58"), 22.0, 4.0)
