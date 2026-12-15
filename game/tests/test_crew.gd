extends SceneTree

func _initialize() -> void:
	await process_frame
	var first_mesh: Mesh = null
	for i in 4:
		var actor: Node = load("res://player/player.tscn").instantiate()
		actor.name = str(i + 2)
		actor.color_index = i
		if i == 1:
			var starting: Array[StringName] = [&"", &"phase"]
			actor.power_slots = starting
		root.add_child(actor)
		var crew = actor.get_node("Body/Crew")
		assert(actor.crew == crew)
		assert(actor.get_node("Body").mesh == null)
		assert(crew.accent != null)
		assert(crew.accent.get_surface_override_material(0) is BaseMaterial3D)
		assert(not crew.accent.get_surface_override_material(0).vertex_color_use_as_albedo)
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
		# Phase fades every piece, shrink/grow scales the Body node the model hangs from, knockout tilts it.
		actor.phasing = true
		for piece: MeshInstance3D in crew.find_children("*", "MeshInstance3D", true, false):
			assert(is_equal_approx(piece.transparency, 0.6))
		actor.phasing = false
		assert(is_zero_approx((crew.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).transparency))
		actor.body_scale = 2.0
		assert(actor.get_node("Body").scale.is_equal_approx(Vector3.ONE * 2.0))
		actor.body_scale = 1.0
		crew.play_high_five()
		assert(crew.animator.current_animation == &"high_five")
		# models share mesh resources between players
		if i == 0:
			first_mesh = crew.find_child("Body", true, false).mesh
		actor.free()
	# a second showoff instance shares the mesh and the accent material with the first
	var again: Node = load("res://player/player.tscn").instantiate()
	again.name = "9"
	again.color_index = 0
	root.add_child(again)
	assert(again.crew.find_child("Body", true, false).mesh == first_mesh)
	again.free()
	print("PASS test_crew")
	quit()
