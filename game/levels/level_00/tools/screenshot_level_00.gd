extends SceneTree
## Renders preview images of the greybox. Needs a display (use xvfb-run on a server):
##   xvfb-run -a godot --path game --rendering-driver opengl3 --resolution 1600x900 \
##     -s res://levels/level_00/tools/screenshot_level_00.gd -- /absolute/output/dir

const SCENE: String = "res://levels/level_00/level_00_greybox.tscn"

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
	await _plan("plan_upper", 11.0)
	await _shot("cutaway", Vector3(36, 62, 92), Vector3(36, 0, 20), 50.0, 5.5)
	await _shot("carpark", Vector3(70, 3.0, 40), Vector3(30, 1.5, 38), 70.0, 999.0)
	await _shot("sneak", Vector3(12, 4.5, 20), Vector3(6, 1.0, 6), 75.0, 999.0)
	await _shot("gym", Vector3(44, 3.0, 32), Vector3(28, 6.0, 16), 80.0, 999.0)
	await _shot("crafts", Vector3(52, 3.5, 16), Vector3(66, 1.5, 5), 75.0, 999.0)
	await _shot("bay_office", Vector3(52, 13, 36), Vector3(62, 4, 24), 70.0, 11.0)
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
	_cam.size = 50.0
	_cam.position = Vector3(36, 60, 22)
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
