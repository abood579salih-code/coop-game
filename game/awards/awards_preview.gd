extends Node
## Preview: a fake 4-player show built from fake stats through the real picker.
## Run: godot --path game res://awards/awards_preview.tscn
## Screenshots (needs a renderer): xvfb-run -a -s "-screen 0 1280x720x24" godot --path game --rendering-driver opengl3 --resolution 1280x720 res://awards/awards_preview.tscn -- --shots=/abs/dir

var _show: AwardsShow


func _ready() -> void:
	var snapshot: Dictionary = {
		1: {"prize_dropped": 4.0, "distance_m": 310.0, "times_spotted": 2.0, "times_caught": 1.0},
		2: {"big_guy_head_s": 42.0, "distance_m": 120.0, "falls": 1.0, "times_spotted": 1.0},
		3: {"fusions_ok": 3.0, "falls": 6.0, "distance_m": 240.0, "times_spotted": 4.0},
		4: {"big_guy_legs_s": 60.0, "distance_m": 400.0, "prize_carry_s": 20.0},
	}
	var players: Array = [
		{"peer_id": 1, "name": "Mabel", "color_index": 0},
		{"peer_id": 2, "name": "Dexter", "color_index": 1},
		{"peer_id": 3, "name": "Priya", "color_index": 2},
		{"peer_id": 4, "name": "Bartholomew", "color_index": 3},
	]
	var results: Array[Dictionary] = AwardPicker.pick(snapshot, players, AwardPicker.load_awards(), 7)
	_show = AwardsShow.new()
	add_child(_show)
	_show.finished.connect(_on_finished)
	_show.start_local(results)
	var dir: String = ""
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			dir = a.trim_prefix("--shots=")
	if not dir.is_empty():
		_shoot(dir)


func _on_finished() -> void:
	print("awards preview finished")
	if not OS.get_cmdline_user_args().is_empty():
		get_tree().quit()


func _shoot(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	await get_tree().create_timer(1.6).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(dir.path_join("awards_card_1.png"))
	await get_tree().create_timer(3.0).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(dir.path_join("awards_card_2.png"))
	get_tree().quit()
