extends SceneTree
## Renders preview images of the greybox. Needs a display (use xvfb-run on a server):
##   xvfb-run -a godot --path game --rendering-driver opengl3 --resolution 1600x900 \
##     -s res://levels/level_01/tools/screenshot_level_01.gd -- /absolute/output/dir

const SCENE: String = "res://levels/level_01/level_01_greybox.tscn"

var _level: Node3D
var _cam: Camera3D
var _out: String


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else OS.get_user_data_dir()
	DirAccess.make_dir_recursive_absolute(_out)
	_level = (load(SCENE) as PackedScene).instantiate() as Node3D
	root.add_child(_level)
	_cam = Camera3D.new()
	_cam.far = 400.0
	root.add_child(_cam)
	_cam.make_current()
	await process_frame

	await _plan("plan_ground", 4.0)
	await _plan("plan_upper", 10.0)
	await _shot("street_front", Vector3(96, 20, 78), Vector3(44, 5, 30), 60.0, 999.0)
	await _shot("cutaway", Vector3(96, 50, 80), Vector3(40, 2, 22), 50.0, 10.0)
	await _shot("atrium", Vector3(31, 1.7, 33), Vector3(41, 6.5, 23), 80.0, 999.0)
	await _shot("gallery", Vector3(23, 1.7, 20), Vector3(10, 1.2, 6), 75.0, 999.0)
	await _shot("vault", Vector3(57, 7.7, 22), Vector3(66, 7.2, 14), 75.0, 999.0)
	await _shot("lobby", Vector3(67, 1.7, 36), Vector3(62, 1.5, 20), 75.0, 999.0)
	await _shot("laser_hall", Vector3(30, 7.7, 6), Vector3(52, 7.0, 6), 70.0, 999.0)
	quit(0)


## Hides every mesh whose origin is above `cut` metres (a floor-plan slice or a roof-off cutaway).
func _slice(node: Node, cut: float) -> void:
	if node is GeometryInstance3D:
		(node as GeometryInstance3D).visible = (node as Node3D).global_position.y < cut
	for child: Node in node.get_children():
		_slice(child, cut)


func _plan(file_name: String, cut: float) -> void:
	_slice(_level, cut)
	_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	_cam.size = 64.0
	_cam.position = Vector3(42, 60, 26)
	_cam.rotation_degrees = Vector3(-90, 0, 0)
	await _save(file_name)


func _shot(file_name: String, from: Vector3, target: Vector3, fov: float, cut: float) -> void:
	_slice(_level, cut)
	_cam.projection = Camera3D.PROJECTION_PERSPECTIVE
	_cam.fov = fov
	_cam.position = from
	_cam.look_at(target)
	await _save(file_name)


func _save(file_name: String) -> void:
	for i: int in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var path: String = _out.path_join(file_name + ".png")
	root.get_texture().get_image().save_png(path)
	print("saved ", path)
