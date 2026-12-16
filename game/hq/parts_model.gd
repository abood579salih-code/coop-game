class_name PartsModel
extends RefCounted
## Builds a small 3D model from a Meta "parts" list (trophies.json, cosmetics.json). Part dictionary:
## {shape: box|sphere|cylinder|cone|capsule|torus, size, pos, rot (degrees), color (#rrggbb or "$flair"), rough, metal, glow}.
## Sizes: box = full extents; sphere = radii; cylinder = [diameter x, height, diameter z]; cone/capsule = [radius, height];
## torus = [outer diameter, tube radius]. Placeholder: primitives are the data format here, real hat/trophy art replaces them.


static func build(parts: Array, flair: Color = Color("f5b800")) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "PartsModel"
	for pd: Variant in parts:
		var p: Dictionary = pd
		var mi: MeshInstance3D = MeshInstance3D.new()
		var sz: Array = p.get("size", [0.1, 0.1, 0.1])
		var a: float = float(sz[0]) if sz.size() > 0 else 0.1
		var b: float = float(sz[1]) if sz.size() > 1 else a
		var c: float = float(sz[2]) if sz.size() > 2 else a
		var scale_xyz: Vector3 = Vector3.ONE
		match String(p.get("shape", "box")):
			"sphere":
				var m: SphereMesh = SphereMesh.new()
				m.radius = 0.5
				m.height = 1.0
				m.radial_segments = 20
				m.rings = 10
				mi.mesh = m
				scale_xyz = Vector3(maxf(a, 0.001) * 2.0, maxf(b, 0.001) * 2.0, maxf(c, 0.001) * 2.0)
			"cylinder":
				var m: CylinderMesh = CylinderMesh.new()
				m.top_radius = 0.5
				m.bottom_radius = 0.5
				m.height = 1.0
				m.radial_segments = 24
				mi.mesh = m
				scale_xyz = Vector3(a, b, c if c > 0.0 else a)
			"cone":
				var m: CylinderMesh = CylinderMesh.new()
				m.top_radius = 0.0
				m.bottom_radius = a
				m.height = b
				m.radial_segments = 20
				mi.mesh = m
			"capsule":
				var m: CapsuleMesh = CapsuleMesh.new()
				m.radius = a
				m.height = maxf(b, a * 2.0)
				mi.mesh = m
			"torus":
				var m: TorusMesh = TorusMesh.new()
				m.outer_radius = a * 0.5
				m.inner_radius = maxf(a * 0.5 - b * 2.0, 0.001)
				mi.mesh = m
			_:
				var m: BoxMesh = BoxMesh.new()
				m.size = Vector3(a, b, c if c > 0.0 else a)
				mi.mesh = m
		mi.scale = scale_xyz
		var pos: Array = p.get("pos", [0, 0, 0])
		mi.position = Vector3(float(pos[0]), float(pos[1]), float(pos[2]))
		var rot: Array = p.get("rot", [0, 0, 0])
		mi.rotation_degrees = Vector3(float(rot[0]), float(rot[1]), float(rot[2]))
		var mat: StandardMaterial3D = StandardMaterial3D.new()
		var col: String = String(p.get("color", "#cccccc"))
		mat.albedo_color = flair if col == "$flair" else Color(col)
		mat.roughness = float(p.get("rough", 0.6))
		mat.metallic = float(p.get("metal", 0.0))
		var glow: float = float(p.get("glow", 0.0))
		if glow > 0.0:
			mat.emission_enabled = true
			mat.emission = mat.albedo_color
			mat.emission_energy_multiplier = glow * 4.0
		mi.material_override = mat
		root.add_child(mi)
	return root


## Largest dimension of a built model (for fitting it on a shelf or case).
static func extent(model: Node3D) -> float:
	var box: AABB = AABB()
	var first: bool = true
	for ch: Node in model.get_children():
		if ch is MeshInstance3D:
			var mi: MeshInstance3D = ch as MeshInstance3D
			var bb: AABB = mi.transform * mi.mesh.get_aabb()
			box = bb if first else box.merge(bb)
			first = false
	return maxf(box.size.x, maxf(box.size.y, box.size.z))
