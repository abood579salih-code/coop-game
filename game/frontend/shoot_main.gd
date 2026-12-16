extends Node
## Boots the real main.tscn (no args, like tools/play.bat), shoots the title, then presses PLAY and HOST and shoots the lobby.
##   VK_ICD_FILENAMES=... xvfb-run -a -s "-screen 0 1600x900x24" godot --path game --rendering-driver vulkan --resolution 1600x900 \
##     res://frontend/shoot_main.tscn -- --out=/tmp/fe
var _out: String = "/tmp/fe"


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
	DirAccess.make_dir_recursive_absolute(_out)
	var main: Node = (load("res://main.tscn") as PackedScene).instantiate()
	add_child(main)
	await get_tree().create_timer(7.0).timeout
	_shot("title")
	var flow: FrontEndFlow = main.get("_flow") as FrontEndFlow
	await flow.show_menu()
	await get_tree().create_timer(1.0).timeout
	flow._on_host_pressed("Kiko", 7911) # same path as pressing HOST
	await get_tree().create_timer(2.5).timeout
	_shot("lobby")
	Net.shutdown()
	get_tree().quit(0)


func _shot(n: String) -> void:
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_out, n])
