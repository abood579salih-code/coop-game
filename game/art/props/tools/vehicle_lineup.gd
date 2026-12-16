extends Node3D
## Lit studio lineup of every procedural vehicle + street trees, one PNG per vehicle (3/4 front, 3/4 rear) so the models can be
## judged without the night street. Needs a display (xvfb) and a GPU driver (lavapipe works):
##   VK_ICD_FILENAMES=/usr/share/vulkan/icd.d/lvp_icd.json xvfb-run -a godot --rendering-driver vulkan --resolution 1280x720 \
##     --path game res://art/props/tools/vehicle_lineup.tscn -- --out=/abs/dir

const SHOTS: Array = [["car", 0, "sedan"], ["car", 10, "van"], ["car", 20, "delivery"], ["laundry_van", 0, "laundry"],
	["laundry_van", 1, "crew_van"], ["laundry_van", 2, "icecream"], ["tree", 0, "tree"], ["tree", 1, "tree_rust"]]


func _ready() -> void:
	var out: String = "/tmp/vehicle_lineup"
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
	DirAccess.make_dir_recursive_absolute(out)
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.55, 0.62, 0.72)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.6, 0.7)
	env.ambient_light_energy = 0.8
	var we: WorldEnvironment = WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, -35, 0)
	sun.light_energy = 1.4
	sun.shadow_enabled = true
	add_child(sun)
	var ground: MeshInstance3D = MeshInstance3D.new()
	var pm: PlaneMesh = PlaneMesh.new()
	pm.size = Vector2(60, 60)
	ground.mesh = pm
	var gm: StandardMaterial3D = StandardMaterial3D.new()
	gm.albedo_color = Color(0.16, 0.16, 0.18)
	ground.material_override = gm
	add_child(ground)
	var cam: Camera3D = Camera3D.new()
	cam.fov = 40.0
	add_child(cam)
	cam.make_current()
	for s: Array in SHOTS:
		var mi: MeshInstance3D = PropFactory.instance(String(s[0]), int(s[1]))
		add_child(mi)
		var tri: int = 0
		for i: int in mi.mesh.get_surface_count():
			tri += (mi.mesh.surface_get_arrays(i)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
		var big: float = 1.0 if String(s[0]) != "tree" else 1.6
		for view: Array in [["f", Vector3(6.5, 2.6, 6.5) * big], ["r", Vector3(-6.5, 2.6, 6.5) * big], ["s", Vector3(0.5, 1.6, 8.5) * big]]:
			cam.global_position = view[1]
			cam.look_at(Vector3(0, 1.0 if String(s[0]) != "tree" else 3.0, 0))
			for i: int in 4:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/%s_%s.png" % [out, s[2], view[0]])
		print("[lineup] ", s[2], " tris=", tri, " surfaces=", mi.mesh.get_surface_count())
		mi.queue_free()
	get_tree().quit(0)
