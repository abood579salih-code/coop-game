extends SceneTree

func _initialize() -> void:
	await process_frame
	for i in 4:
		var actor: Node = load("res://player/player.tscn").instantiate()
		actor.name = str(i + 2)
		actor.color_index = i
		if i == 1:
			var starting: Array[StringName] = [&"", &"phase"]
			actor.power_slots = starting
		root.add_child(actor)
		var crew := actor.get_node("Body/Crew")
		var animator: AnimationPlayer = crew.animator
		for clip: StringName in [&"idle", &"run", &"jump", &"high_five"]:
			assert(animator.has_animation(clip))
			animator.play(clip)
			animator.advance(animator.current_animation_length / 2.0)
		var count := 0
		var checked_lods := false
		for piece: MeshInstance3D in crew.find_children("*", "MeshInstance3D", true, false):
			assert(piece.skin != null)
			if piece.name == &"Body":
				checked_lods = piece.mesh.get("_surfaces")[0].has("lods")
			count += piece.mesh.surface_get_array_index_len(0) / 3
		print("crew ", i, " triangles ", count)
		assert(checked_lods)
		assert(count > 9000 and count < 30000)
		if i == 1:
			assert(not crew.beanie.visible)
			actor.clear_power(1)
			assert(crew.beanie.visible)
			actor.give_power(0, &"doodle")
			assert(not crew.beanie.visible)
			actor.give_power(1, &"phase")
			actor.clear_power(0)
			assert(not crew.beanie.visible)
			actor.clear_power(1)
			assert(crew.beanie.visible)
		actor.free()
	print("PASS test_crew")
	quit()
