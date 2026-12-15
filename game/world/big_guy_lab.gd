extends World
## Gray-box test room for the Big Guy. Everything runs along -Z.
## Start room (z 14..-6): the suit at (0,0,0), spawns right next to it. Corridor x -4..4 from z = -6:
##   Greeter (2.2, -10) | keycard reader (-3.2, -21.4) + door at z = -22 | Checkpoint (1.5, -30) + barrier at z = -32
##   goal zone at z = -42 (logs big_guy_goal).

const BOXES: Array[Dictionary] = [
	{"name": "Floor", "pos": Vector3(0, -0.5, -18), "size": Vector3(30, 1, 64), "color_name": "gray"},
	{"name": "WallW", "pos": Vector3(-12, 2, 4), "size": Vector3(1, 4, 21), "color_name": "navy"},
	{"name": "WallE", "pos": Vector3(12, 2, 4), "size": Vector3(1, 4, 21), "color_name": "navy"},
	{"name": "WallS", "pos": Vector3(0, 2, 14.5), "size": Vector3(25, 4, 1), "color_name": "navy"},
	{"name": "EntryW", "pos": Vector3(-8.5, 2, -6), "size": Vector3(7, 4, 1), "color_name": "navy"},
	{"name": "EntryE", "pos": Vector3(8.5, 2, -6), "size": Vector3(7, 4, 1), "color_name": "navy"},
	{"name": "CorridorW", "pos": Vector3(-4.5, 2, -28), "size": Vector3(1, 4, 44), "color_name": "navy"},
	{"name": "CorridorE", "pos": Vector3(4.5, 2, -28), "size": Vector3(1, 4, 44), "color_name": "navy"},
	{"name": "WallEnd", "pos": Vector3(0, 2, -50.5), "size": Vector3(10, 4, 1), "color_name": "navy"},
]


func _build() -> void:
	LevelBuilder.build(self, BOXES)

	var suit: BigGuy = (load("res://big_guy/big_guy.tscn") as PackedScene).instantiate() as BigGuy
	suit.name = "BigGuy"
	suit.position = Vector3(0, 0, 0)
	add_child(suit)

	var greeter: Greeter = Greeter.new()
	greeter.name = "Greeter"
	greeter.position = Vector3(2.2, 0, -10)
	add_child(greeter)

	var door: StaticBody3D = StaticBody3D.new()
	door.name = "KeycardDoor"
	door.position = Vector3(0, 2, -22)
	var door_mesh: MeshInstance3D = MeshInstance3D.new()
	var dm: BoxMesh = BoxMesh.new()
	dm.size = Vector3(8, 4, 0.5)
	door_mesh.mesh = dm
	door_mesh.material_override = Mats.get_mat("gold")
	door.add_child(door_mesh)
	var cs: CollisionShape3D = CollisionShape3D.new()
	var bs: BoxShape3D = BoxShape3D.new()
	bs.size = dm.size
	cs.shape = bs
	door.add_child(cs)
	add_child(door)

	var reader: KeycardReader = KeycardReader.new()
	reader.name = "KeycardReader"
	reader.position = Vector3(-3.2, 0, -21.4)
	reader.door = door
	add_child(reader)

	var checkpoint: Checkpoint = Checkpoint.new()
	checkpoint.name = "Checkpoint"
	checkpoint.position = Vector3(1.5, 0, -30)
	add_child(checkpoint)

	var goal: LabGoal = LabGoal.new()
	goal.name = "Goal"
	goal.position = Vector3(0, 1.5, -42)
	var gcs: CollisionShape3D = CollisionShape3D.new()
	var gbs: BoxShape3D = BoxShape3D.new()
	gbs.size = Vector3(8, 3, 4)
	gcs.shape = gbs
	goal.add_child(gcs)
	var gm: MeshInstance3D = MeshInstance3D.new()
	var gbm: BoxMesh = BoxMesh.new()
	gbm.size = Vector3(8, 0.1, 4)
	gm.mesh = gbm
	gm.position.y = -1.45
	gm.material_override = Mats.get_mat("green")
	goal.add_child(gm)
	add_child(goal)


## End of the corridor: logs when the suit (or anybody) arrives.
class LabGoal extends Area3D:
	func _ready() -> void:
		body_entered.connect(func(b: Node3D) -> void:
			if b is BigGuy:
				Log.event("big_guy_goal", {"suspicion": snappedf((b as BigGuy).suspicion, 0.1)}))
