extends SceneTree
## Renders the Fusion Book wall in the Morgue with two fusions found (Forward+ needs a display; software Vulkan works):
##   VK_ICD_FILENAMES=/usr/share/vulkan/icd.d/lvp_icd.json xvfb-run -a -s "-screen 0 1600x900x24" godot --path game --rendering-driver vulkan \
##     --resolution 1600x900 -s res://hq/tools/screenshot_fusion_book.gd -- /abs/out/dir
## Same script-free greybox + HqBuilder set-up as screenshot_hq.gd.

const SCENE: String = "res://hq/hq_greybox.tscn"

var _out: String
var _cam: Camera3D


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else OS.get_user_data_dir()
	DirAccess.make_dir_recursive_absolute(_out)
	await process_frame
	Meta.save_path = "user://fusion_book_shots_profile.json"
	Meta.set_profile(MetaProfile.fresh(1700000000))
	FusionBook.discover(Meta.profile(), "elevator", ["Ann", "Bob"], 1789000000)
	FusionBook.discover(Meta.profile(), "elevator", ["Cy", "Di"], 1789050000)
	FusionBook.discover(Meta.profile(), "pocket_rocket", ["Cy", "Di"], 1789200000)
	var hq: Node3D = (load(SCENE) as PackedScene).instantiate() as Node3D
	root.add_child(hq)
	var refs: Dictionary = HqBuilder.build(hq)
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("0b1020")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("5a5566")
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we: WorldEnvironment = WorldEnvironment.new()
	we.environment = env
	hq.add_child(we)
	(refs["fusion_board"] as FusionBookBoard).set_profile(Meta.profile())
	_cam = Camera3D.new()
	_cam.far = 400.0
	hq.add_child(_cam)
	_cam.make_current()
	for i: int in 30:
		await process_frame
	await _shot("fusion_book_wall", Vector3(-8.6, 1.7, 0.4), Vector3(-13.3, 2.0, 0.0), 62.0)
	await _shot("fusion_book_close", Vector3(-10.9, 1.9, 0.1), Vector3(-13.3, 2.05, 0.0), 50.0)
	quit(0)


func _shot(shot_name: String, from: Vector3, at: Vector3, fov: float) -> void:
	_cam.fov = fov
	_cam.position = from
	_cam.look_at(at)
	for i: int in 25:
		await process_frame
	await RenderingServer.frame_post_draw
	var img: Image = root.get_viewport().get_texture().get_image()
	img.save_png(_out.path_join(shot_name + ".png"))
	print("shot ", shot_name)
