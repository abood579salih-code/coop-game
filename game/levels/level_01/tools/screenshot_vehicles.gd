extends Node3D
## Street vehicle shots of Level 01 (before/after vehicle art). Needs a display (xvfb) and a GPU driver (lavapipe works):
##   VK_ICD_FILENAMES=/usr/share/vulkan/icd.d/lvp_icd.json xvfb-run -a godot --rendering-driver vulkan --resolution 1600x900 \
##     --path game res://levels/level_01/tools/screenshot_vehicles.tscn -- --out=/abs/dir [--only=gallery,dock]
## Runs the real World pipeline (LevelDressing + LevelLighting) on the level scene, then flies a camera to each room.

const SCENE: String = "res://levels/level_01/level_01.tscn"
## id: [camera position, look-at target, fov]
const SHOTS: Dictionary = {
	"truck": [Vector3(15.5, 1.7, 50.0), Vector3(9, 1.4, 43.5), 70.0],
	"truck_b": [Vector3(2.5, 1.7, 47.5), Vector3(9, 1.4, 43.5), 70.0],
	"van": [Vector3(47.5, 1.7, 52.5), Vector3(41, 1.4, 47), 70.0],
	"van_b": [Vector3(35.5, 1.6, 44.5), Vector3(41, 1.4, 47), 70.0],
	"cars": [Vector3(29.0, 1.6, 47.5), Vector3(22, 1.0, 45.6), 70.0],
	"street": [Vector3(24, 2.2, 54), Vector3(48, 1.6, 42), 78.0],
	"street_c": [Vector3(4, 2.6, 52), Vector3(30, 1.6, 47), 70.0],
}

var _cam: Camera3D
var _out: String = "/tmp/story_shots"
var _only: PackedStringArray = PackedStringArray()


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
		elif a.begins_with("--only="):
			_only = a.substr(7).split(",")
	DirAccess.make_dir_recursive_absolute(_out)
	Game.level_name = "level_01"
	var lv: Node3D = (load(SCENE) as PackedScene).instantiate() as Node3D
	add_child(lv)
	_cam = Camera3D.new()
	_cam.far = 400.0
	add_child(_cam)
	_cam.make_current()
	for i: int in 20:
		await get_tree().process_frame
	var vp: Viewport = get_viewport()
	_hide_overlays(get_tree().root)
	print("[shots] nodes=", Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	for id: String in SHOTS:
		if not _only.is_empty() and not (id in _only or id.trim_suffix("_b") in _only):
			continue
		var s: Array = SHOTS[id]
		_cam.fov = s[2]
		_cam.global_position = s[0]
		_cam.look_at(s[1])
		for i: int in 6:
			await get_tree().process_frame
		_hide_overlays(get_tree().root)
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var info: String = "draws=%d prims=%d" % [int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)), int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))]
		vp.get_texture().get_image().save_png(_out.path_join(id + ".png"))
		print("[shots] ", id, " ", info)
	get_tree().quit(0)


## The level's intro card, subtitles and HUD live on CanvasLayers; hide them so the shots show the set only.
func _hide_overlays(n: Node) -> void:
	for c: Node in n.get_children():
		if c is CanvasLayer:
			(c as CanvasLayer).visible = false
		elif c is Control and c.get_parent() == get_tree().root:
			(c as Control).visible = false
		else:
			_hide_overlays(c)
