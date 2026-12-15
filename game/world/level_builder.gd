class_name LevelBuilder
## Builds static gray-box geometry from data, so levels are arrays of dictionaries, not hand-made scenes.
## Entry: {"pos": Vector3 (box center), "size": Vector3, "color_name": String, "rot": Vector3 degrees (optional),
##         "name": String (optional)}


static func build(parent: Node3D, boxes: Array[Dictionary]) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "Geometry"
	var meshes: Dictionary = {}
	var shapes: Dictionary = {}
	for i: int in boxes.size():
		var b: Dictionary = boxes[i]
		var size: Vector3 = b["size"]
		if not meshes.has(size):
			var m: BoxMesh = BoxMesh.new()
			m.size = size
			meshes[size] = m
			var s: BoxShape3D = BoxShape3D.new()
			s.size = size
			shapes[size] = s
		var body: StaticBody3D = StaticBody3D.new()
		body.name = String(b.get("name", "Box%d" % i))
		body.position = b["pos"]
		body.rotation_degrees = b.get("rot", Vector3.ZERO)
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = meshes[size]
		mi.material_override = Mats.get_mat(String(b.get("color_name", "gray")))
		body.add_child(mi)
		var cs: CollisionShape3D = CollisionShape3D.new()
		cs.shape = shapes[size]
		body.add_child(cs)
		root.add_child(body)
	parent.add_child(root)
	return root
