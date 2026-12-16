extends SceneTree
## Run headless for assertions or with -- --crew-preview for a rendered contact sheet.
var actors: Array[Node] = []
var camera: Camera3D
var failed := false

func check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		printerr("FAIL ", message)


func _initialize() -> void:
	await process_frame
	var scene: PackedScene = load("res://player/player.tscn")
	for i in 4:
		var actor: Node = scene.instantiate()
		actor.name = str(i+2)
		actor.color_index = i
		root.add_child(actor)
		actors.append(actor)
		actor.position.x = (1.5-i)*1.44
		for label in actor.find_children("*","Label3D",true,false):
			label.hide()
		var crew := actor.get_node("Body/Crew")
		var animator: AnimationPlayer = crew.animator
		for clip in [&"idle",&"run",&"jump",&"power_up",&"high_five"]:
			check(animator.has_animation(clip), "missing " + clip)
			animator.play(clip)
			animator.advance(animator.current_animation_length*.5)
		animator.play(&"idle")
		var hero := crew.find_child("Hero",true,false) as MeshInstance3D
		var mesh := hero.mesh as ArrayMesh
		print(i, " ", mesh.surface_get_array_index_len(0)/3, " triangles, ", crew.skeleton.get_bone_count(), " bones")
		check(hero.skin != null and mesh.get("_surfaces")[0].has("lods"),"skin or LOD")
		check(hero.mesh.surface_get_material(0).albedo_texture.get_width()==2048,"texture")
		check(not crew.powered,"base state")
	if "--crew-preview" in OS.get_cmdline_user_args():
		await preview()
	var heavy := actors[1].get_node("Body/Crew")
	for actor in actors:
		actor.clear_power(0)
		actor.clear_power(1)
	await create_timer(.85).timeout
	check(heavy.hair._beanie.visible,"base hat")
	for actor in actors:
		var crew := actor.get_node("Body/Crew")
		for power: StringName in [&"phase",&"shrink",&"grow",&"doodle",&"stretch",&"swap"]:
			actor.give_power(0,power)
			actor.give_power(1,power)
			check(crew.powered and crew.arms[0]._display.visible and crew.arms[1]._display.visible,"both arms")
			actor.clear_power(0)
			check(crew.powered and not crew.arms[0]._display.visible,"one arm")
		actor.phasing = true
		actor.set_body_scale(.55)
	await create_timer(1.0).timeout
	check(not heavy.hair._beanie.visible,"beanie removed")
	for strand in heavy.hair._locs:
		check(strand.pivot.visible and strand.amount>.90,"loc falls")
	for actor in actors:
		actor.phasing = false
		actor.set_body_scale(1.0)
		actor.clear_power(1)
		actor.knocked_out = true
		actor.knocked_out = false
	await create_timer(.85).timeout
	check(heavy.hair._beanie.visible and not heavy.hair._locs[0].pivot.visible, "restore hat")
	for id: StringName in [&"pocket_rocket",&"big_door",&"elevator"]:
		actors[0].powers.fusion_begin(id,&"grow",3,1.0)
		await process_frame
		await process_frame
		var visual := actors[0].get_node("Body/Crew")
		check(visual.regalia.halo.visible and visual.fusion==id,"fusion "+id)
		actors[0].powers._end_fusion()
		await process_frame
		await process_frame
		check(not visual.regalia.halo.visible,"expiry")
	# Player integration: crew sits under Body (scale / knockout pivot), Phase fades every piece, play_high_five hook,
	# and the second showoff shares the mesh resource with the first.
	for actor in actors:
		var crew := actor.get_node("Body/Crew")
		check(actor.crew == crew and actor.get_node("Body").mesh == null, "crew under Body")
		actor.phasing = true
		for piece: MeshInstance3D in crew.find_children("*", "MeshInstance3D", true, false):
			check(is_equal_approx(piece.transparency, 0.6), "phase fade")
		actor.phasing = false
		actor.set_body_scale(2.0)
		check(actor.get_node("Body").scale.is_equal_approx(Vector3.ONE * 2.0), "body scale pivot")
		actor.set_body_scale(1.0)
		crew.play_high_five()
		check(crew.animator.current_animation == &"high_five", "high five hook")
		# Quaternius UAL locomotion clips are merged into every hero's animator with their measured speeds.
		for clip: StringName in Gait.REAL_CLIPS:
			check(crew.has_clip(clip), "%s has locomotion clip %s" % [crew.model.name, clip])
		check(float(crew._authored.get(&"jog", 0.0)) > 3.0 and float(crew._authored.get(&"walk", 0.0)) > 0.3, "authored speeds read from the library")
		check(crew.animator.has_animation(&"run") and crew.animator.has_animation(&"idle"), "glb clips kept")
	var again: Node = scene.instantiate()
	again.name = "9"
	again.color_index = 0
	root.add_child(again)
	check(again.get_node("Body/Crew").find_child("Hero", true, false).mesh == actors[0].get_node("Body/Crew").find_child("Hero", true, false).mesh, "shared mesh")
	again.free()
	print("FAIL test_meshy_crew" if failed else "PASS test_meshy_crew")
	quit(1 if failed else 0)


func snap(file: String) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var dir := ProjectSettings.globalize_path("res://../docs/crew")
	DirAccess.make_dir_recursive_absolute(dir+"/frames")
	image.save_png(dir+"/"+file+".png")


func preview() -> void:
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(1560, 660)
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.background_color = Color("26334d")
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color("eef1ff")
	world.environment.ambient_light_energy = .68
	root.add_child(world)
	for angle: Vector3 in [Vector3(-30,155,0),Vector3(-40,-30,0)]:
		var light := DirectionalLight3D.new()
		root.add_child(light)
		light.rotation_degrees = angle
		light.light_energy = 1.1
	camera = Camera3D.new()
	root.add_child(camera)
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.size=2.48
	camera.position=Vector3(0,1.07,-5)
	camera.look_at(Vector3(0,1.07,0))
	camera.current=true
	await create_timer(.4).timeout
	await snap("base")
	if "--hair-film" in OS.get_cmdline_user_args():
		var start := camera.position
		var heavy: Node = actors[1]
		root.size = Vector2i(720,720)
		camera.position = Vector3(.72,1.62,-5)
		camera.size = 1.34
		for frame in 96:
			if frame == 15:
				heavy.give_power(0,&"grow")
				heavy.give_power(1,&"phase")
			if frame == 69:
				heavy.clear_power(0)
				heavy.clear_power(1)
			heavy.rotation.y = .36*sin(frame*TAU/96.0)
			await snap("frames/heavy%03d" % frame)
		heavy.rotation.y = 0
		root.size = Vector2i(1560,660)
		camera.position = start
		camera.size=2.48
	var pairs := [["stretch","swap"],["grow","phase"],["doodle","shrink"],["phase","swap"]]
	for i in 4:
		for slot in 2:
			actors[i].give_power(slot,StringName(pairs[i][slot]))
	await create_timer(.33).timeout
	await snap("burst")
	await create_timer(1.1).timeout
	await snap("charged")
	camera.position.z = 5
	camera.look_at(Vector3(0,1.07,0))
	await snap("rear")
	for actor in actors:
		actor.powers.fusion_begin(&"pocket_rocket",&"shrink",2,5.0)
	await create_timer(.36).timeout
	await snap("fusion")
	for actor in actors:
		actor.powers._end_fusion()
		actor.velocity = Vector3(0,0,-6)
	camera.position.z = -5
	camera.look_at(Vector3(0,1.07,0))
	await create_timer(.8).timeout
	await snap("run")
