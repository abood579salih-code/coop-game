extends SceneTree
## Saves a PNG of every example scene. Needs a real renderer (not --headless):
##   xvfb-run -s "-screen 0 1280x720x24" godot --path game --rendering-driver opengl3 -s res://ui_theme/tools/screenshot_examples.gd -- --out=/tmp/ui_shots

const SCENES: Array[String] = ["main_menu", "host_join", "lobby", "hud_example", "pause_menu", "results"]


func _initialize() -> void:
	var out: String = "user://ui_shots"
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
	DirAccess.make_dir_recursive_absolute(out)
	root.size = Vector2i(1280, 720)
	for s: String in SCENES:
		var node: Node = (load("res://ui_theme/examples/%s.tscn" % s) as PackedScene).instantiate()
		root.add_child(node)
		for i: int in 20:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s.png" % [out, s])
		print("shot ", s)
		node.queue_free()
		await process_frame
	quit(0)
