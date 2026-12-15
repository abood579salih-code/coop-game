extends Node
## Offline preview: fake 4 peers, real PerkDeck + session + UI. Local player is peer 1; the others lock in on a timer.
## Run: godot --path game res://phone_booth/phone_booth_preview.tscn
## Screenshots (needs a renderer): xvfb-run -a -s "-screen 0 1280x720x24" godot --path game --rendering-driver opengl3 \
##   --resolution 1280x720 res://phone_booth/phone_booth_preview.tscn -- --shots=/abs/dir

var _session: PhoneBoothSession
var _ui: PhoneBoothUI


func _ready() -> void:
	_session = PhoneBoothSession.new()
	_session.name = "PhoneBoothSession"
	add_child(_session)
	_ui = PhoneBoothUI.new()
	add_child(_ui)
	_ui.player_info = {
		1: {"name": "Mabel", "color_index": 0}, 2: {"name": "Dexter", "color_index": 1},
		3: {"name": "Priya", "color_index": 2}, 4: {"name": "Bartholomew", "color_index": 3},
	}
	_ui.bind(_session)
	_session.closed.connect(func(r: Array) -> void: print("phone booth results: ", JSON.stringify(r)))
	var opts: Dictionary = {
		"juice": {1: 135, 2: 60, 3: 20, 4: 200},
		"powers": {1: {"phase": 1, "shrink": 2}, 2: {"swap": 1}, 3: {"stretch": 2}, 4: {"doodle": 1}},
		"owned": {1: ["juice_box"]},
	}
	_session.open([1, 2, 3, 4], 2024, opts)
	var shots: String = ""
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			shots = a.trim_prefix("--shots=")
	if shots.is_empty():
		# Interactive: bots lock in over the next seconds.
		for i: int in 3:
			get_tree().create_timer(4.0 + 3.0 * i).timeout.connect(_bot_lock.bind(i + 2))
	else:
		_shoot(shots)


func _bot_lock(peer: int) -> void:
	if _session.is_open:
		_session.pick(peer, peer % 3)
		_session.confirm(peer)


func _snap(dir: String, name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(dir.path_join(name))


func _shoot(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	await get_tree().create_timer(0.8).timeout
	await _snap(dir, "phone_booth_1_fresh.png")
	# Local player: take card 3 (key 3), level Phase, curse Shrink.
	_session.pick(1, 2)
	_session.level_power(1, "phase")
	_session.take_cursed(1, "shrink")
	_session.pick(2, 0)
	_session.confirm(2)
	_session.pick(4, 1)
	_session.confirm(4)
	await get_tree().create_timer(0.5).timeout
	await _snap(dir, "phone_booth_2_choosing.png")
	_session.tick(9.0)
	_session.confirm(1)
	await get_tree().create_timer(0.3).timeout
	await _snap(dir, "phone_booth_3_locked.png")
	get_tree().quit()
