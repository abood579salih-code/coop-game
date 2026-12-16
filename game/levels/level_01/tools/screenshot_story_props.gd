extends Node3D
## One screenshot per room of the dressed Level 01 (story props). Needs a display (xvfb) and a GPU driver (lavapipe works):
##   VK_ICD_FILENAMES=/usr/share/vulkan/icd.d/lvp_icd.json xvfb-run -a godot --rendering-driver vulkan --resolution 1600x900 \
##     --path game res://levels/level_01/tools/screenshot_story_props.tscn -- --out=/abs/dir [--only=gallery,dock]
## Runs the real World pipeline (LevelDressing + LevelLighting) on the level scene, then flies a camera to each room.

const SCENE: String = "res://levels/level_01/level_01.tscn"
## id: [camera position, look-at target, fov]
const SHOTS: Dictionary = {
	"gallery": [Vector3(24.5, 1.7, 21.5), Vector3(8, 1.1, 7), 78.0],
	"gallery_b": [Vector3(3.6, 1.7, 8.0), Vector3(20, 1.3, 16), 78.0],
	"dock": [Vector3(11.0, 1.7, 27.2), Vector3(22, 1.0, 34), 80.0],
	"dock_b": [Vector3(21.0, 1.7, 36.5), Vector3(5, 1.0, 29), 80.0],
	"atrium": [Vector3(40, 1.7, 12.5), Vector3(40, 3.0, 2), 80.0],
	"atrium_b": [Vector3(31.5, 1.7, 30.5), Vector3(44, 2.0, 16), 78.0],
	"giftshop": [Vector3(55.4, 1.7, 9.6), Vector3(63, 1.1, 5), 80.0],
	"cells": [Vector3(70.0, 1.7, 9.4), Vector3(75, 1.0, 3), 80.0],
	"lobby": [Vector3(66.0, 1.7, 36.5), Vector3(70, 1.3, 28), 80.0],
	"lobby_b": [Vector3(59.0, 1.7, 24.5), Vector3(70, 1.3, 14), 78.0],
	"security": [Vector3(5.0, 7.7, 14.0), Vector3(13, 6.9, 4), 78.0],
	"security_b": [Vector3(6.0, 7.7, 9.5), Vector3(20, 6.8, 16), 78.0],
	"anteroom": [Vector3(29.2, 7.7, 3.6), Vector3(46, 7.0, 7), 78.0],
	"mezzanine": [Vector3(30, 7.7, 13.5), Vector3(46, 7.0, 34), 78.0],
	"vault": [Vector3(56, 7.7, 24.5), Vector3(70, 7.0, 7), 78.0],
	"vault_b": [Vector3(76.5, 7.7, 24.5), Vector3(58, 7.0, 8), 78.0],
	"terrace": [Vector3(55, 7.7, 29.2), Vector3(75, 7.0, 36), 78.0],
	"roof": [Vector3(4, 14.0, 20), Vector3(14, 12.4, 10), 70.0],
	"roof_b": [Vector3(50, 14.0, 14), Vector3(70, 12.4, 6), 70.0],
	"street": [Vector3(24, 2.2, 54), Vector3(48, 1.6, 42), 78.0],
	"street_b": [Vector3(70, 2.2, 54), Vector3(60, 1.6, 41), 78.0],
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
