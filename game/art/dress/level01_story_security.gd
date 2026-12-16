class_name Level01StorySecurity
extends RefCounted
## Security Office (upper, x 2..26, z 2..18): Monitor Mo's desk bank in front of the code display, a cold pizza box, mugs, a coffee
## corner, lockers, a shift roster, a lost-and-found board and a sad plant. Keeps the stair-top to door line and the lever clear.

const S = preload("res://art/dress/level01_storyprops.gd")
const Y: float = 6.0


static func build(_holder: Node3D) -> void:
	var up: float = PI * 0.5
	# Mo's desk: screens face south, the chair is tucked in at his patrol stop
	S.put("monitor_desk", 0, Vector3(10.0, Y, 3.65), 0.0, 1.0, 0.0, S.H_FREE)
	S.put("office_chair", 0, Vector3(10.6, Y, 5.0), PI + 0.35, 1.0, 0.0, S.H_FREE)
	S.put("pizza_box", 0, Vector3(8.5, Y + 0.76, 3.9), 0.3, 1.0, 0.0, S.H_FREE)
	for i: int in 3:
		S.put("mug", i + 1, Vector3(11.6 + 0.12 * float(i), Y + 0.76, 3.95 - 0.06 * float(i)), 0.0, 1.0, 0.0, S.H_FREE)
	S.put("mug", 5, Vector3(7.9, Y + 0.76, 3.6), 0.0, 1.0, 0.0, S.H_FREE)
	S.label("WORLD'S OKAYEST\nSECURITY GUARD", Vector3(10.0, Y + 0.45, 4.05 + 0.0), 0.0, 0.08, Color("f4cc58"), 9.0, 5.0)
	S.put("bin_small", 0, Vector3(12.7, Y, 4.5), 0.0, 1.0, 0.0, S.H_FREE)
	S.put("filing_cabinet", 0, Vector3(3.0, Y, 2.4), 0.0, 1.0, 0.45)
	S.put("filing_cabinet", 0, Vector3(3.6, Y, 2.4), 0.0, 1.0, 0.45)
	# coffee corner on the west wall
	if S.put("kitchenette", 0, Vector3(2.4, Y, 11.4), up, 1.0, 1.0):
		S.label("COFFEE: 1 TOKEN\n(Mo has 40)", Vector3(2.7, Y + 1.5, 11.4), up, 0.07, Color("f4e9c9"), 8.0, 5.0)
	S.put("water_cooler", 0, Vector3(2.6, Y, 8.6), up, 1.0, 0.4)
	# lockers on the east wall (cape in the open one)
	S.put("lockers", 0, Vector3(25.72, Y, 13.0), -up, 1.0, 1.0)
	S.put("lockers", 0, Vector3(25.72, Y, 15.0), -up, 1.0, 1.0)
	S.sign("STAFF LOCKERS\nno capes. no, really.", Vector3(25.96, Y + 2.6, 14.0), -up, 1, 1, 0.07, Color("151515"), 9.0)
	# shift roster on the south wall, lost and found on the east
	S.put("notice_board", 1, Vector3(14.0, Y + 1.8, 17.94), PI, 1.0, 0.0, S.H_WALL)
	S.label("SHIFT ROSTER\nDale  doorman (sneezes every 30 s)\nDarlene  desk (talks to everyone)\nGary  walks. that's it.\nShelly  statue appreciation\nMo  monitors (snack break: always)", Vector3(14.0, Y + 1.8, 17.9), PI, 0.07, Color("1a1a40"), 9.0)
	S.put("notice_board", 0, Vector3(25.95, Y + 1.9, 10.0), -up, 1.0, 0.0, S.H_WALL)
	S.label("LOST AND FOUND\n1 hero cape (claimed)\n1 sidekick (unclaimed)", Vector3(25.92, Y + 1.9, 10.0), -up, 0.06, Color("1a1208"), 8.0)
	S.put("office_plant", 0, Vector3(3.0, Y, 13.4), 0.0, 1.0, 0.4)
	S.put("office_plant", 0, Vector3(24.6, Y, 3.4), 0.0, 1.0, 0.4)
	S.put("fire_ext", 0, Vector3(25.93, Y, 5.6), -up, 1.0, 0.2, S.H_WALL | S.H_ROUTE)
	S.put("cctv", 0, Vector3(25.88, Y + 5.0, 2.12), -PI * 0.25, 1.0, 0.2, S.H_WALL)
	S.put("cctv", 0, Vector3(25.88, Y + 5.0, 17.88), PI * 1.25, 1.0, 0.2, S.H_WALL)
	# lounge and briefing corner on the south and east side
	S.put("vending_machine", 0, Vector3(22.6, Y, 17.45), PI, 1.0, 0.6)
	S.label("SNACKS $1\n(Mo owes $212)", Vector3(22.6, Y + 1.92, 17.02), PI, 0.07, Color("f4e9c9"), 9.0, 5.0)
	S.put("sofa", 0, Vector3(18.6, Y, 17.3), PI, 1.0, 1.1)
	if S.put("long_table", 0, Vector3(19.0, Y, 12.4), 0.0, 1.0, 1.7):
		for i: int in 3:
			S.put("office_chair", i % 2, Vector3(17.9 + 1.1 * float(i), Y, 11.35), 0.1 * float(i), 1.0, 0.0, S.H_FREE)
			S.put("office_chair", (i + 1) % 2, Vector3(17.9 + 1.1 * float(i), Y, 13.45), PI - 0.1 * float(i), 1.0, 0.0, S.H_FREE)
		S.label("TONIGHT'S PLAN\n1. sit    2. snack\n3. ignore the alarm", Vector3(19.0, Y + 0.76, 12.4), 0.0, 0.06, Color("f4f4f0"), 8.0, 4.0, -1.5708)
	S.sign("NO HEROES BEYOND THIS POINT\n(we checked. twice.)", Vector3(26.0 - 0.1, Y + 3.9, 7.0), -up, 1, 2, 0.07, Color("f4f4f0"), 10.0)
