class_name EscapeCar
extends EscapeRide
## The planted getaway car waits near the lair exit. Interact (GETAWAY) to be driven to extraction in a few seconds.


static func create(node_name: String, from: Vector3, to: Vector3) -> EscapeCar:
	var c: EscapeCar = EscapeCar.new()
	c.name = node_name
	c.kind = "car"
	c.ride_from = from
	c.ride_to = to
	c.ride_time = 4.0
	c._single_use_at_a_time = true
	return c


func _ready() -> void:
	super()
	prompt = "Hop in the getaway car"
	interact_range = 4.0
	vehicle = Node3D.new()
	vehicle.name = "CarBody"
	var mi: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = Vector3(2.0, 1.0, 4.0)
	mi.mesh = bm
	mi.position.y = 0.6
	mi.material_override = Mats.get_mat("red")
	vehicle.add_child(mi)
	var cabin: MeshInstance3D = MeshInstance3D.new()
	var cm: BoxMesh = BoxMesh.new()
	cm.size = Vector3(1.8, 0.7, 2.0)
	cabin.mesh = cm
	cabin.position = Vector3(0, 1.4, 0.2)
	cabin.material_override = Mats.get_mat("navy")
	vehicle.add_child(cabin)
	add_child(vehicle)
	vehicle.visible = false
	Game.planted_escape_changed.connect(func(id: String) -> void: vehicle.visible = id == "car")
	vehicle.visible = Game.planted_escape == "car"
