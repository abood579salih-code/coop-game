class_name Level01StoryGallery
extends RefCounted
## Hall of Borrowed Glory (ground, x 2..26, z 2..24): fake famous-hero artifacts on plinths behind velvet ropes with wall labels,
## a cracked BORROWED plaque over the east door, the Collector's own spotlight podium, benches, a guest book, fire safety.

const S = preload("res://art/dress/level01_storyprops.gd")

const ARTIFACTS: Array[Array] = [
	["CAPTAIN VALOR'S\nSHIELD\nborrowed (no return date)", 0], ["LADY LIGHTNING'S\nSUIT, worn once\nby a mannequin", 1],
	["THE IRON-ISH\nHELMET\nreal dent!", 2], ["MIGHTY MAX'S\nBOOTS\nsize: enormous", 3],
	["BOLT BOY'S BOLT\nstill warm\n(do not lick)", 4], ["PROF. ZAP'S\nGOGGLES\nlent by force", 5],
	["THE GOLDEN FIST\nof Justice\nthumbs not included", 6], ["THE COLLECTOR'S\nOWN CROWN\n(not borrowed)", 7],
]
## plinth centre x, z, which artifact, yaw the front faces
const SPOTS: Array[Array] = [
	[4.8, 8.4, 0, 1.5708], [23.2, 8.4, 1, -1.5708], [8.4, 18.6, 3, 0.0], [18.2, 18.6, 4, 0.0],
	[4.8, 11.2, 2, 1.5708], [23.2, 11.2, 5, -1.5708], [23.2, 18.4, 6, -1.5708], [14.0, 6.0, 7, 0.0],
]


static func build(holder: Node3D) -> void:
	var up: float = PI * 0.5
	for i: int in SPOTS.size():
		var sp: Array = SPOTS[i]
		var pos: Vector3 = Vector3(float(sp[0]), 0.0, float(sp[1]))
		var yaw: float = float(sp[3])
		if not S.put_solid("plinth", 0, pos, yaw, 1.0, 0.75):
			continue
		var art: Array = ARTIFACTS[int(sp[2])]
		S.put("artifact", int(sp[2]), pos + Vector3(0, 1.06, 0), yaw, 1.0, 0.0, S.H_WALL)
		var fwd: Vector3 = Vector3(sin(yaw), 0, cos(yaw))
		S.sign(String(art[0]), pos + fwd * 0.465 + Vector3(0, 0.62, 0), yaw, 0, 0, 0.034, Color("2a2118"), 11.0)
		_rope_square(pos, 1.05)
	# velvet rope queue guiding to the Hall's title wall: a short run along the east door
	_podium()
	_benches()
	_wall_pieces(up)
	var fx: Vector3 = Vector3(10.6, 0.0, 20.4)
	S.put("wet_sign", 0, fx, 0.6, 1.0, 0.3)
	S.put("guestbook", 0, Vector3(21.4, 0.0, 10.4), -0.6, 1.0, 0.4)
	S.label("PLEASE SIGN\n(he reads them all)", Vector3(21.4, 1.55, 10.4), -0.6, 0.05, Color("f4e9c9"), 9.0, 6.0)
	S.put("mannequin", 1, Vector3(6.0, 0.0, 14.6), 0.9, 1.0, 0.45)
	S.put("mannequin", 1, Vector3(22.6, 0.0, 14.6), -0.9, 1.0, 0.45)
	S.label("SUPER-SUIT No.4\n(she wants it back)", Vector3(6.0, 2.0, 14.6), 0.9, 0.05, Color("f4e9c9"), 9.0, 6.0)
	S.put("fire_ext", 0, Vector3(25.93, 0.0, 19.6), -up, 1.0, 0.2, S.H_WALL | S.H_ROUTE)
	S.put("cctv", 0, Vector3(2.12, 5.0, 2.12), PI * 0.25, 1.0, 0.2, S.H_WALL)
	S.put("cctv", 0, Vector3(25.88, 5.0, 2.12), -PI * 0.25, 1.0, 0.2, S.H_WALL)
	S.put("cctv", 0, Vector3(25.88, 5.0, 23.88), PI * 1.25, 1.0, 0.2, S.H_WALL)


static func _rope_square(c: Vector3, h: float) -> void:
	var corners: Array[Vector3] = [c + Vector3(-h, 0, -h), c + Vector3(h, 0, -h), c + Vector3(h, 0, h), c + Vector3(-h, 0, h)]
	for i: int in 4:
		S.put("post", 0, corners[i], 0.0, 1.0, 0.1, S.H_WALL)
		# leave the front rope off one side so the rope run reads as a barrier, not a cage
		S.rope(corners[i] + Vector3(0, 0.0, 0), corners[(i + 1) % 4], 0.92)


static func _podium() -> void:
	var p: Vector3 = Vector3(20.2, 0.0, 4.6)
	if S.put("podium", 0, p, 2.6, 1.0, 0.5):
		S.put("spot_stand", 0, Vector3(22.4, 0.0, 4.0), 2.9, 1.0, 0.4)
		S.label("THE COLLECTOR\nspeaks (a lot)", p + Vector3(sin(2.6) * 0.2, 0.62, cos(2.6) * 0.2), 2.6, 0.055, Color("f0c020"), 10.0, 6.0)
		S.put("post", 0, Vector3(18.4, 0.0, 6.4), 0.0, 1.0, 0.1, S.H_WALL)
		S.put("post", 0, Vector3(22.6, 0.0, 6.4), 0.0, 1.0, 0.1, S.H_WALL)
		S.rope(Vector3(18.4, 0.0, 6.4), Vector3(22.6, 0.0, 6.4))


static func _benches() -> void:
	S.put_solid("museum_bench", 0, Vector3(8.8, 0.0, 22.6), 0.0, 1.0, 1.2)
	S.put_solid("museum_bench", 0, Vector3(18.6, 0.0, 22.6), 0.0, 1.0, 1.2)
	S.put_solid("museum_bench", 0, Vector3(14.0, 0.0, 4.4), 0.0, 1.0, 1.2)


static func _wall_pieces(up: float) -> void:
	# cracked plaque over the east door (to the atrium), title over the dock door, exit sign over both
	S.put("brass_plaque", 0, Vector3(25.92, 4.35, 13.0), -up, 1.0, 0.0, S.H_WALL)
	S.label("BORROWED", Vector3(25.9, 4.38, 13.0), -up, 0.2, Color("3a2506"), 22.0)
	S.label("(permanently)", Vector3(25.9, 4.08, 13.0), -up, 0.07, Color("3a2506"), 14.0)
	S.sign("HALL OF BORROWED GLORY", Vector3(13.0, 4.35, 23.92), PI, 2, 3, 0.15, Color("f4cc58"), 24.0)
	S.put("exit_sign", 0, Vector3(13.0, 3.3, 23.9), PI, 1.0, 0.0, S.H_WALL)
	S.sign("PLEASE DO NOT TOUCH\nThe Collector has touched\neverything already", Vector3(2.1, 1.75, 11.9), up, 1, 0, 0.07, Color("2a2118"), 10.0)
