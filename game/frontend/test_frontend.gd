extends Node
## Headless walk through the FrontEndFlow state machine with fake data. Run:
##   godot --headless --path game res://frontend/test_frontend.tscn
## Exit code 0 = all checks passed.

var _fails: int = 0
var _flow: FrontEndFlow
var _log: Array[String] = []


func _check(cond: bool, what: String) -> void:
	if cond:
		print("  ok   ", what)
	else:
		_fails += 1
		printerr("  FAIL ", what)


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	print("front end flow test")
	Net.shutdown()
	Net.local_name = "Tester"
	Game.level_name = "level_01"
	_flow = FrontEndFlow.new()
	_flow.min_card_time = 0.0
	_flow.results_delay = 0.05
	add_child(_flow)
	_flow.wipe.instant = true
	_flow.host_requested.connect(func(n: String, p: int) -> void: _log.append("host:%s:%d" % [n, p]))
	_flow.join_requested.connect(func(n: String, ip: String, p: int) -> void: _log.append("join:%s:%s:%d" % [n, ip, p]))
	_flow.start_level_requested.connect(func(l: String) -> void:
		_log.append("start:" + l)
		_flow.on_level_ready.call_deferred())
	_flow.level_exit_requested.connect(func() -> void: _log.append("exit"))
	_flow.lobby_left.connect(func() -> void: _log.append("left"))
	_flow.quit_requested.connect(func() -> void: _log.append("quit"))

	await _flow.show_front()
	_check(_flow.state == FrontEndFlow.State.TITLE and _flow.screen is TitleScreen, "boots into the title")
	var title: TitleScreen = _flow.screen as TitleScreen
	title.play_pressed.emit()
	await _settle()
	_check(_flow.state == FrontEndFlow.State.MENU and _flow.screen is HostJoinScreen, "PLAY opens host/join")
	var menu: HostJoinScreen = _flow.screen as HostJoinScreen
	menu.back_pressed.emit()
	await _settle()
	_check(_flow.state == FrontEndFlow.State.TITLE, "BACK returns to title")
	_flow.show_menu()
	await _settle()
	menu = _flow.screen as HostJoinScreen
	(menu.find_child("LevelPicker", true, false) as OptionButton).select(0) # Level 01 (first-launch default is the tutorial)
	(menu.find_child("PortField", true, false) as LineEdit).text = "7000"
	(menu.find_child("NameField", true, false) as LineEdit).text = "Ada"
	(menu.find_child("HostButton", true, false) as Button).pressed.emit()
	await _settle()
	_check(_log.has("host:Ada:7000"), "host_requested carries name and port")
	_check(Game.level_name == "level_01", "mission choice kept in Game.level_name")
	_check(_flow.state == FrontEndFlow.State.LOBBY and _flow.screen is LobbyScreen, "host goes to the lobby")

	# offline lobby: one hero, START enabled
	var lobby: LobbyScreen = _flow.screen as LobbyScreen
	_check(lobby.slots.size() == 1 and lobby.can_start(), "offline lobby: 1 slot, can start")
	# 1 to 4 players with fake data
	for n: int in [1, 2, 3, 4]:
		var fake: Array = []
		for i: int in n:
			fake.append({"id": i + 1, "name": "Hero%d" % (i + 1), "color_index": i, "ready": i == 0 or i < n - 1, "is_host": i == 0, "is_local": i == 0})
		_flow.roster_override = fake
		_flow._refresh_lobby()
		await get_tree().process_frame
		_check(lobby.slots.size() == n, "lobby renders %d player(s)" % n)
		_check(lobby.find_child("Slot%d" % n, true, false) != null, "slot %d exists" % n)
		_check(lobby.can_start() == fake.all(func(s: Dictionary) -> bool: return s["ready"] or s["is_host"]), "START enabled only when all ready (n=%d)" % n)
	# 4th player not ready -> start disabled; ready -> enabled
	var four: Array = []
	for i: int in 4:
		four.append({"id": i + 1, "name": "H%d" % i, "color_index": i, "ready": i < 3, "is_host": i == 0, "is_local": i == 0})
	_flow.roster_override = four
	_flow._refresh_lobby()
	_check(not lobby.can_start() and (lobby.find_child("StartButton", true, false) as Button).disabled, "4 players, one not ready: START disabled")
	four[3]["ready"] = true
	_flow._refresh_lobby()
	_check(lobby.can_start() and not (lobby.find_child("StartButton", true, false) as Button).disabled, "all ready: START enabled")
	# guest view
	_flow.roster_override = four
	lobby.set_roster(four, false)
	_check((lobby.find_child("ReadyButton", true, false) as Button).visible and not (lobby.find_child("StartButton", true, false) as Button).visible, "guest sees READY, not START")

	# START -> LOADING -> IN_GAME
	_flow.roster_override = []
	_flow._refresh_lobby()
	(lobby.find_child("StartButton", true, false) as Button).pressed.emit()
	await get_tree().create_timer(0.1).timeout
	_check(_flow.state == FrontEndFlow.State.LOADING and _flow.screen is LoadingCard, "START shows the loading card")
	await _until(func() -> bool: return _flow.state == FrontEndFlow.State.IN_GAME, 3.0)
	_check(_log.has("start:level_01"), "start_level_requested(level_01) emitted")
	_check(_flow.state == FrontEndFlow.State.IN_GAME and _flow.screen == null, "on_level_ready() leaves the game visible")

	# results: win then newspaper then back to lobby
	await _flow.show_results(FrontEndFlow.make_summary({"result": "won", "players": [{"name": "Ada"}], "max_alarm": 2}, "level_01"))
	_check(_flow.state == FrontEndFlow.State.RESULTS and _flow.screen is VictoryScreen, "win shows VictoryScreen")
	(_flow.screen as VictoryScreen).newspaper_pressed.emit()
	await _settle()
	_check(_flow.screen is NewspaperDebrief, "READ ALL ABOUT IT shows the newspaper")
	(_flow.screen as NewspaperDebrief).continue_pressed.emit()
	await _settle()
	_check(_flow.state == FrontEndFlow.State.LOBBY and _log.has("exit"), "newspaper continue returns to lobby and asks main to free the level")
	# loss: retry restarts the level
	_log.clear()
	await _flow.show_results(FrontEndFlow.make_summary({"result": "busted"}, "level_01"))
	_check(_flow.screen is BustedScreen, "loss shows BustedScreen")
	(_flow.screen as BustedScreen).retry_pressed.emit()
	await _until(func() -> bool: return _flow.state == FrontEndFlow.State.IN_GAME, 3.0)
	_check(_log.has("start:level_01"), "TRY AGAIN restarts the level")
	# auto results from Game.phase_changed
	Game.run_summary = {"result": "collapsed", "players": [{"name": "Ada"}]}
	Game.phase = Game.Phase.LOST
	Game.phase_changed.emit(Game.Phase.LOST)
	await _until(func() -> bool: return _flow.state == FrontEndFlow.State.RESULTS, 3.0)
	_check(_flow.screen is BustedScreen, "Game.phase_changed(LOST) opens the loss screen by itself")
	(_flow.screen as BustedScreen).lobby_pressed.emit()
	await _settle()
	_check(_flow.state == FrontEndFlow.State.LOBBY and Game.phase == Game.Phase.RIDE_IN, "BACK TO LOBBY resets Game.phase")
	# leave
	(_flow.screen as LobbyScreen).leave_pressed.emit()
	_check(_log.has("left"), "LEAVE emits lobby_left")
	# join path
	_flow.show_menu()
	await _settle()
	menu = _flow.screen as HostJoinScreen
	(menu.find_child("IpField", true, false) as LineEdit).text = "10.0.0.5"
	(menu.find_child("JoinButton", true, false) as Button).pressed.emit()
	await _settle()
	_check(_log.has("join:Ada:10.0.0.5:7777"), "join_requested carries name, ip, port")
	# wipe really animates when not instant (<0.5 s)
	_flow.wipe.instant = false
	var t0: int = Time.get_ticks_msec()
	await _flow.wipe.wipe_to(func() -> void: pass)
	var ms: int = Time.get_ticks_msec() - t0
	_check(ms < 600, "comic wipe round trip %d ms (< 0.6 s)" % ms)
	print("front end flow test: ", "PASS" if _fails == 0 else "%d FAILED" % _fails)
	get_tree().quit(0 if _fails == 0 else 1)


func _settle() -> void:
	for i: int in 4:
		await get_tree().process_frame


func _until(cond: Callable, timeout: float) -> void:
	var t: float = 0.0
	while not cond.call() and t < timeout:
		await get_tree().create_timer(0.05).timeout
		t += 0.05
