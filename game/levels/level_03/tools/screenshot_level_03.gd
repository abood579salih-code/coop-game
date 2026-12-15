extends SceneTree
## Renders preview images of the level 03 greybox. Needs a display (use xvfb-run on a server):
##   xvfb-run -a godot --path game --rendering-driver opengl3 --resolution 1600x900 \
##     -s res://levels/level_03/tools/screenshot_level_03.gd -- /absolute/output/dir

const SCENE: String = "res://levels/level_03/level_03_greybox.tscn"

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

	await _plan("plan_deck", 11.0)
	await _plan("plan_hull", 4.0)
	await _plan("plan_gut", -5.0)
	await _shot("quay", Vector3(60, 14, 70), Vector3(30, 3, 30), 60.0, 999.0)
	await _shot("cutaway", Vector3(110, 30, 80), Vector3(44, -6, 18), 50.0, 4.0)
	await _shot("yard", Vector3(6, 8.2, 34), Vector3(40, 6.5, 24), 75.0, 999.0)
	await _shot("ribhall", Vector3(29, -1.3, 16), Vector3(52, -1.0, 4), 75.0, 4.0)
	await _shot("stomach", Vector3(48, -9.5, 34), Vector3(20, -12.5, 14), 75.0, -5.0)
	await _shot("vault", Vector3(54, -10.3, 15), Vector3(64, -11, 6), 75.0, -5.0)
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
	_cam.size = 62.0
	_cam.position = Vector3(44, 60, 26)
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
