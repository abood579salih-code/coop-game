extends SceneTree
## Renders preview images of the greybox. Needs a display (use xvfb-run on a server):
##   xvfb-run -a godot --path game --rendering-driver opengl3 --resolution 1600x900 \
##     -s res://levels/level_02/tools/screenshot_level_02.gd -- /absolute/output/dir

const SCENE: String = "res://levels/level_02/level_02_greybox.tscn"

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
	_cam.far = 500.0
	root.add_child(_cam)
	_cam.make_current()
	await process_frame

	await _plan("plan_ground", -999.0, 4.0)
	await _plan("plan_upper", 5.0, 10.0)
	await _plan("plan_roof", 11.0, 999.0)
	await _shot("cutaway", Vector3(130, 70, 100), Vector3(44, 2, 26), 50.0, 10.0)
	await _shot("street_front", Vector3(70, 22, 112), Vector3(44, 5, 40), 60.0, 999.0)
	await _shot("grand_hall", Vector3(40, 1.7, 22), Vector3(44, 9, 10), 85.0, 999.0)
	await _shot("tower", Vector3(44, 46, 46), Vector3(44, 12, 14), 55.0, 999.0)
	await _shot("vault", Vector3(84, 7.7, 22), Vector3(72, 7, 12), 80.0, 999.0)
	quit(0)


## Shows only meshes whose origin is between `low` and `cut` metres (a floor-plan slice or a roof-off cutaway).
func _slice(node: Node, cut: float, low: float = -999.0) -> void:
	if node is GeometryInstance3D:
		var y: float = (node as Node3D).global_position.y
		(node as GeometryInstance3D).visible = y < cut and y >= low
	for child: Node in node.get_children():
		_slice(child, cut, low)


func _plan(file_name: String, low: float, cut: float) -> void:
	_slice(_level, cut, low)
	_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	_cam.size = 66.0
	_cam.position = Vector3(44, 80, 30)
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
