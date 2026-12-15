class_name ShotTour
extends Node
## Screenshot tour for visual review. Added by main.gd when --shot-tour=<out dir> is given (host mode).
## Reads viewpoints from res://../tools/shots/<level>.json (or --shots=<file>), renders each, saves PNGs, quits.
## Run with a real renderer (see docs/MASTER_PROMPT.md "Seeing your work"); tools/shots.sh wraps it.

const SETTLE_FRAMES: int = 6

var out_dir: String = ""
## --perf-log: print draw calls, primitives and objects per viewpoint (see docs/PERFORMANCE.md).
var perf_log: bool = Cli.has("perf-log")


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	# Let the level, lighting and the local player spawn settle.
	await get_tree().create_timer(1.5).timeout
	var shots_file: String = Cli.get_value("shots", ProjectSettings.globalize_path("res://").path_join("../tools/shots/%s.json" % Game.level_name))
	var shots: Array = []
	if FileAccess.file_exists(shots_file):
		shots = JSON.parse_string(FileAccess.get_file_as_string(shots_file))
	if shots.is_empty():
		shots = [{"name": "player_view", "player_view": true}]
	var cam: Camera3D = Camera3D.new()
	cam.far = 600.0
	add_child(cam)
	for s: Dictionary in shots:
		if s.get("player_view", false):
			var vp_cam: Camera3D = get_viewport().get_camera_3d()
			if vp_cam != null and vp_cam != cam:
				vp_cam.make_current()
		else:
			var f: Array = s["from"]
			var a: Array = s["at"]
			cam.fov = float(s.get("fov", 70.0))
			cam.position = Vector3(f[0], f[1], f[2])
			cam.look_at(Vector3(a[0], a[1], a[2]))
			cam.make_current()
		for i: int in SETTLE_FRAMES:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var img: Image = get_viewport().get_texture().get_image()
		var path: String = out_dir.path_join("%s.png" % s["name"])
		img.save_png(path)
		print("shot ", path)
		if perf_log:
			# Monitors report the frame that was just drawn. Format is parsed by tools/perf_shots.sh.
			print("perf %s quality=%s draws=%d prims=%d objects=%d" % [s["name"], Gfx.preset,
				int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
				int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)),
				int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME))])
	get_tree().quit(0)
