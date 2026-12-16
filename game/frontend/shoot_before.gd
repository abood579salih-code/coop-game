extends Node
## Screenshot of today's plain Menu (game/ui/menu.gd) for before/after comparisons.
##   xvfb-run -a -s "-screen 0 1600x900x24" godot --path game --rendering-driver opengl3 --resolution 1600x900 res://frontend/shoot_before.tscn -- --out=/tmp/fe

func _ready() -> void:
	var out: String = "user://fe_shots"
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
	DirAccess.make_dir_recursive_absolute(out)
	add_child(Menu.new())
	for i: int in 30:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out.path_join("before_menu.png"))
	get_tree().quit(0)
