extends Node
func snap(tag: String) -> void:
	await get_tree().create_timer(1.1).timeout
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		img.save_png("res://../docs/screens/"+tag+".png")
	print("CHECK ",tag)

func _ready() -> void:
	var main = preload("res://main.tscn").instantiate()
	add_child(main)
	if "--pair" in OS.get_cmdline_user_args():
		await pair(main, "--guest" in OS.get_cmdline_user_args())
		return
	await snap("title")
	main._menu._setup(false)
	await snap("host")
	main._menu.port.text = "29756"
	main._menu._submit()
	await snap("lobby")
	main._start_crew()
	await get_tree().create_timer(0.4).timeout
	Game.set_phase(Game.Phase.WON)
	await snap("won")
	main._hud._finale._button.pressed.emit()
	await get_tree().process_frame
	main._menu._setup(true)
	await snap("join")
	main._menu._setup(false)
	main._menu.port.text = "29756"
	main._menu._submit()
	main._start_crew()
	Game.set_phase(Game.Phase.LOST)
	await snap("lost")
	main._hud._finale._button.pressed.emit()
	await get_tree().create_timer(0.3).timeout
	get_tree().quit()

func pair(main: Node, guest: bool) -> void:
	main._menu._setup(guest)
	main._menu.port.text = "29757"
	main._menu.nickname.text = "Guest" if guest else "Boss"
	main._menu._submit()
	for i in 200:
		if Net.players.size() == 2:
			break
		await get_tree().create_timer(0.05).timeout
	assert(Net.players.size() == 2 and main._waiting)
	print("CHECK two players")
	if not guest:
		await get_tree().create_timer(1.2).timeout
		main._start_crew()
		await get_tree().create_timer(1.0).timeout
		Game.set_phase(Game.Phase.WON)
	for i in 100:
		if Game.phase == Game.Phase.WON:
			break
		await get_tree().create_timer(0.05).timeout
	assert(not main._waiting and main._hud._finale.won)
	print("CHECK multiplayer win")
	if not guest:
		await get_tree().create_timer(1.0).timeout
	main._hud._finale._button.pressed.emit()
	await get_tree().process_frame
	assert(main._menu and not Net.is_online)
	print("CHECK returned")
	get_tree().quit()
