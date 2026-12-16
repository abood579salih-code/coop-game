extends Node
## Screenshots of every front-end screen. Run (see docs/FRONTEND_FLOW.md):
##   xvfb-run -a -s "-screen 0 1600x900x24" godot --path game --rendering-driver opengl3 --resolution 1600x900 \
##     res://frontend/shoot_frontend.tscn -- --out=/tmp/fe
## Options: --only=name1,name2 (title, menu, lobby1, lobby3, lobby4, wipe, loading, win, newspaper, loss)

var _out: String = "user://fe_shots"
var _only: PackedStringArray = PackedStringArray()
var _flow: FrontEndFlow


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
		elif a.begins_with("--only="):
			_only = a.substr(7).split(",")
	DirAccess.make_dir_recursive_absolute(_out)
	call_deferred("_run")


func _want(n: String) -> bool:
	return _only.is_empty() or _only.has(n)


func _run() -> void:
	Net.shutdown()
	Net.local_name = "Kiko"
	Game.level_name = "level_01"
	_flow = FrontEndFlow.new()
	_flow.min_card_time = 0.0
	add_child(_flow)
	_flow.wipe.instant = true
	_flow.start_level_requested.connect(func(_l: String) -> void: pass) # never completes: the card stays up for the shot
	if _want("title"):
		await _flow.show_title()
		await _wait(5.0)
		await _shot("title")
	await _flow.show_menu()
	await _wait(0.6)
	if _want("menu"):
		await _shot("menu")
	var names: Array = ["Kiko", "Moth", "Dr. Dee", "Rook"]
	for n: int in [1, 3, 4]:
		if not _want("lobby%d" % n):
			continue
		var fake: Array = []
		for i: int in n:
			fake.append({"id": i + 1, "name": names[i], "color_index": i, "ready": i != n - 1 or n == 1, "is_host": i == 0, "is_local": i == 0})
		if n == 4:
			fake[3]["ready"] = true
		_flow.roster_override = fake
		_flow.port = 7777
		await _flow.show_lobby()
		await _wait(0.9)
		await _shot("lobby%d" % n)
	_flow.roster_override = []
	if _want("wipe"):
		_flow.wipe.instant = false
		var wp: TransitionWipe = _flow.wipe
		wp._reveal_phase = false
		wp.progress = 0.55
		await _wait(0.1)
		await _shot("wipe_mid")
		wp.progress = 0.0
		_flow.wipe.instant = true
	if _want("loading"):
		_flow.roster_override = [{"id": 1, "name": "Kiko", "color_index": 0}, {"id": 2, "name": "Moth", "color_index": 1}, {"id": 3, "name": "Dr. Dee", "color_index": 2}]
		_flow.show_loading("level_01")
		await _wait(1.6)
		await _shot("loading")
	_flow.roster_override = []
	var summary: RunSummary = RunSummary.demo(true, 4, 1)
	if _want("win"):
		await _flow.show_results(summary)
		await _wait(0.5)
		(_flow.screen as EndScreenBase).skip_to_end()
		await _wait(0.5)
		await _shot("win")
	if _want("newspaper"):
		(_flow.screen as VictoryScreen).newspaper_pressed.emit()
		await _wait(0.8)
		(_flow.screen as EndScreenBase).skip_to_end()
		await _wait(0.5)
		await _shot("newspaper")
	if _want("loss"):
		await _flow.show_results(RunSummary.demo(false, 3, 1))
		await _wait(0.5)
		(_flow.screen as EndScreenBase).skip_to_end()
		await _wait(0.5)
		await _shot("loss")
	print("shoot_frontend: done ", _out)
	_flow.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	get_tree().quit(0)


func _wait(sec: float) -> void:
	var t: float = 0.0
	while t < sec:
		await get_tree().process_frame
		t += get_process_delta_time()


func _shot(label: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	var path: String = _out.path_join(label + ".png")
	img.save_png(path)
	print("shot ", path, " ", img.get_size())
