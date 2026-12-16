class_name Level01StoryCells
extends RefCounted
## Holding Cells (ground, x 68..78, z 2..10): steel bunks, a bucket, a toilet, tally marks and scratched jokes on the wall, a mop.
## The middle of the floor (door lane) stays empty so a downed hero can be carried in.

const S = preload("res://art/dress/level01_storyprops.gd")


static func build(_holder: Node3D) -> void:
	var up: float = PI * 0.5
	S.put("bunk", 0, Vector3(70.4, 0, 3.15), 0.0, 1.0, 1.0)
	S.put("bunk", 0, Vector3(76.4, 0, 3.15), 0.0, 1.0, 1.0)
	S.put("toilet", 0, Vector3(73.4, 0, 2.3), 0.0, 1.0, 0.5)
	S.put("bucket", 0, Vector3(69.0, 0, 8.9), 0.0, 1.0, 0.3)
	S.put("mop_bucket", 0, Vector3(77.2, 0, 9.0), 2.6, 1.0, 0.4)
	S.put("tally", 0, Vector3(68.05, 1.5, 6.2), up, 1.0, 0.0, S.H_FREE)
	S.put("tally", 2, Vector3(68.05, 1.2, 7.8), up, 1.0, 0.0, S.H_FREE)
	S.label("DAY 9: STILL NO HERO\nDAY 10: HE TALKS TOO MUCH", Vector3(68.06, 2.2, 5.0), up, 0.06, Color("3a3a3a"), 9.0)
	S.label("GARY OWES ME 5 BUCKS", Vector3(68.06, 0.55, 8.2), up, 0.05, Color("3a3a3a"), 8.0)
	S.label("ESCAPE PLAN\n1. DIG\n2. ???\n3. PROFIT", Vector3(77.94, 1.7, 6.0), -up, 0.09, Color("2f3a3a"), 10.0)
	S.label(":)", Vector3(77.94, 0.7, 4.5), -up, 0.18, Color("3a3a3a"), 8.0)
	S.sign("WANTED:\nHEROES\n(for questions)", Vector3(72.0, 2.4, 9.93), PI, 3, 3, 0.07, Color("f4cc58"), 9.0)
	S.put("cctv", 0, Vector3(77.88, 5.0, 9.88), PI * 1.25, 1.0, 0.2, S.H_WALL)
