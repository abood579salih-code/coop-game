extends Node
## Two-process lobby check over real ENet (used by docs/FRONTEND_FLOW.md, step "online lobby test"):
##   godot --headless --path game res://frontend/net_probe.tscn -- --role=host --port=7911 &
##   godot --headless --path game res://frontend/net_probe.tscn -- --role=client --port=7911
## Prints PROBE lines; exit code 0 when the lobby roster, the ready flag and the synchronized start all worked.

var role: String = "host"
var port: int = 7911
var _flow: FrontEndFlow
var _started: bool = false


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--role="):
			role = a.substr(7)
		elif a.begins_with("--port="):
			port = int(a.substr(7))
	call_deferred("_run")


func _run() -> void:
	Net.shutdown()
	Net.local_name = "Host" if role == "host" else "Guest"
	Game.level_name = "test_level"
	_flow = FrontEndFlow.new()
	_flow.min_card_time = 0.0
	add_child(_flow)
	_flow.wipe.instant = true
	_flow.start_level_requested.connect(func(l: String) -> void:
		_started = true
		print("PROBE %s start_level_requested %s" % [role, l])
		_flow.on_level_ready.call_deferred())
	get_tree().create_timer(25.0).timeout.connect(func() -> void:
		printerr("PROBE %s TIMEOUT" % role)
		get_tree().quit(2))
	if role == "host":
		Net.host(port)
	else:
		await get_tree().create_timer(0.8).timeout
		Net.join("127.0.0.1", port)
	await _flow.show_lobby()
	if role == "host":
		while Net.players.size() < 2:
			await get_tree().create_timer(0.1).timeout
		print("PROBE host sees %d players" % Net.players.size())
		var lobby: LobbyScreen = _flow.screen as LobbyScreen
		var t: float = 0.0
		while not lobby.can_start() and t < 15.0:
			await get_tree().create_timer(0.1).timeout
			t += 0.1
		print("PROBE host can_start=%s ready=%d/%d" % [lobby.can_start(), lobby.ready_count(), lobby.slots.size()])
		if not lobby.can_start():
			get_tree().quit(3)
			return
		_flow._on_start_pressed()
	else:
		while Net.players.size() < 2:
			await get_tree().create_timer(0.1).timeout
		print("PROBE client sees %d players" % Net.players.size())
		_flow._on_ready_toggled(true)
	while not _started or _flow.state != FrontEndFlow.State.IN_GAME:
		await get_tree().create_timer(0.1).timeout
	print("PROBE %s in game" % role)
	await get_tree().create_timer(1.0).timeout
	_flow.queue_free()
	await get_tree().process_frame
	get_tree().quit(0)
