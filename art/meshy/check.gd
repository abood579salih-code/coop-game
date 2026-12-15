extends SceneTree

# Run after importing the four static GLBs at the root of a scratch project.
func _initialize() -> void:
	for hero in ["showoff", "heavy", "menace", "professional"]:
		var scene: Node = load("res://" + hero + ".glb").instantiate()
		var meshes := scene.find_children("*", "MeshInstance3D", true, false)
		var piece := meshes[0] as MeshInstance3D
		var material := piece.mesh.surface_get_material(0) as StandardMaterial3D
		var bounds := piece.transform
		var box := bounds * piece.mesh.get_aabb()
		var faces: int = piece.mesh.surface_get_array_index_len(0) / 3
		print(hero, " ", faces, " faces, bounds ", box, " color ", material.albedo_texture.get_size(), " normal ",material.normal_enabled)
		if faces > 39000 or abs(box.position.y) > 0.01 or material.albedo_texture.get_width() != 2048:
			quit(1)
			return
		scene.free()
	print("PASS static models")
	quit()
