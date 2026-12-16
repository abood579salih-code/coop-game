extends Node
## Run AFTER the main.gd wiring from docs/FRONTEND_FLOW.md is applied. Boots the real main scene, drives the front end through
## title -> menu -> lobby -> START -> level -> results -> lobby and checks the level really loads and unloads.
##   godot --headless --path game res://frontend/test_wiring.tscn -- --no-wipe

var _fails: int = 0


func _check(cond: bool, what: String) -> void:
	if cond:
		print("  ok   ", what)
	else:
		_fails += 1
		printerr("  FAIL ", what)


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	print("front end wiring test")
	var main: Node = (load("res://main.tscn") as PackedScene).instantiate()
	add_child(main)
	await get_tree().process_frame
	var flow: FrontEndFlow = main.get("_flow") as FrontEndFlow
	_check(flow != null, "main has a FrontEndFlow (_flow)")
	if flow == null:
		get_tree().quit(1)
		return
	flow.min_card_time = 0.0
	flow.results_delay = 0.1
	await _until(func() -> bool: return flow.state == FrontEndFlow.State.TITLE, 2.0)
	_check(flow.state == FrontEndFlow.State.TITLE, "game boots into the title screen")
	flow.show_menu()
	await _until(func() -> bool: return flow.state == FrontEndFlow.State.MENU, 2.0)
	Game.level_name = "test_level"
	var menu: HostJoinScreen = flow.screen as HostJoinScreen
	(menu.find_child("PortField", true, false) as LineEdit).text = "7922"
	(menu.find_child("HostButton", true, false) as Button).pressed.emit()
	await _until(func() -> bool: return flow.state == FrontEndFlow.State.LOBBY, 2.0)
	_check(Net.is_host() and Net.players.size() == 1, "HOST opened the network (Net.host) and the lobby shows 1 player")
	_check(main.get("_level") == null, "no level is loaded while in the lobby")
	(flow.screen as LobbyScreen).start_pressed.emit()
	await _until(func() -> bool: return flow.state == FrontEndFlow.State.IN_GAME, 15.0)
	_check(flow.state == FrontEndFlow.State.IN_GAME and main.get("_level") != null, "START loaded the level through the card")
	await get_tree().create_timer(0.5).timeout
	Game.run_summary = {"result": "won", "players": [{"name": Net.local_name}]}
	Game.phase = Game.Phase.WON
	Game.phase_changed.emit(Game.Phase.WON)
	await _until(func() -> bool: return flow.state == FrontEndFlow.State.RESULTS, 5.0)
	_check(flow.screen is VictoryScreen, "winning shows the victory screen by itself")
	flow.return_to_lobby()
	await _until(func() -> bool: return flow.state == FrontEndFlow.State.LOBBY, 3.0)
	_check(main.get("_level") == null and Net.is_host(), "back in the lobby: level freed, network still up")
	(flow.screen as LobbyScreen).leave_pressed.emit()
	await _until(func() -> bool: return flow.state == FrontEndFlow.State.MENU, 3.0)
	_check(not Net.is_online, "LEAVE shut the network down and shows the menu")
	print("front end wiring test: ", "PASS" if _fails == 0 else "%d FAILED" % _fails)
	main.queue_free()
	await get_tree().process_frame
	get_tree().quit(0 if _fails == 0 else 1)


func _until(cond: Callable, timeout: float) -> void:
	var t: float = 0.0
	while not cond.call() and t < timeout:
		await get_tree().create_timer(0.05).timeout
		t += 0.05
