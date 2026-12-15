extends World
## Temporary test level: flat 40x40 floor, a few boxes, a ramp, a lever and a hazard pad.

const BOXES: Array[Dictionary] = [
	{"name": "Floor", "pos": Vector3(0, -0.5, 0), "size": Vector3(40, 1, 40), "color_name": "gray"},
	{"name": "RailN", "pos": Vector3(0, 0.5, -20.25), "size": Vector3(40.5, 1, 0.5), "color_name": "navy"},
	{"name": "RailS", "pos": Vector3(0, 0.5, 20.25), "size": Vector3(40.5, 1, 0.5), "color_name": "navy"},
	{"name": "RailW", "pos": Vector3(-20.25, 0.5, 0), "size": Vector3(0.5, 1, 40.5), "color_name": "navy"},
	{"name": "RailE", "pos": Vector3(20.25, 0.5, 0), "size": Vector3(0.5, 1, 40.5), "color_name": "navy"},
	{"name": "BoxGold", "pos": Vector3(8, 0.5, -8), "size": Vector3(2, 1, 2), "color_name": "gold"},
	{"name": "BoxNavy", "pos": Vector3(-8, 1, -10), "size": Vector3(3, 2, 3), "color_name": "navy"},
	{"name": "BoxRed", "pos": Vector3(12, 0.75, -4), "size": Vector3(4, 1.5, 2), "color_name": "red"},
	{"name": "Ramp", "pos": Vector3(-12, 0.9, 6), "size": Vector3(5, 0.4, 8), "color_name": "gold", "rot": Vector3(-15, 0, 0)},
	{"name": "Step1", "pos": Vector3(14, 0.4, 8), "size": Vector3(3, 0.8, 3), "color_name": "blue"},
	{"name": "Step2", "pos": Vector3(14, 0.9, 11.5), "size": Vector3(3, 1.8, 3), "color_name": "green"},
	{"name": "Step3", "pos": Vector3(14, 1.4, 15), "size": Vector3(3, 2.8, 3), "color_name": "purple"},
]


func _build() -> void:
	LevelBuilder.build(self, BOXES)
	var lever: Lever = Lever.new()
	lever.name = "Lever"
	lever.position = Vector3(-1, 0, 2)
	add_child(lever)
	var pad: HazardPad = HazardPad.new()
	pad.name = "HazardPad"
	pad.position = Vector3(3, 0.05, 2)
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(2, 1, 2)
	shape.shape = box
	pad.add_child(shape)
	var mi: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = Vector3(2, 0.1, 2)
	mi.mesh = bm
	mi.position.y = -0.4
	mi.material_override = Mats.get_mat("orange")
	pad.add_child(mi)
	add_child(pad)
