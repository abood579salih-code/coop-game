extends Node
## Run: godot --headless --path game res://tests/lobby_check.tscn  (needs the autoloads, so not a test_*.gd). The crew lobby lists Net.players, Start is host-only, and releasing Game.lobby_hold closes it. Fade is instant headless.


func _ready() -> void:
	var f: int = 0
	Net.players = {1: {"name": "Host", "color_index": 0}, 7: {"name": "Pal", "color_index": 2}}
	var net_was_online: bool = Net.is_online
	Net.is_online = true
	var lobby: Lobby = Lobby.new()
	lobby.setup(true)
	add_child(lobby)
	await get_tree().process_frame
	await get_tree().process_frame
	var labels: Array[String] = []
	for n: Node in lobby.find_children("*", "Label", true, false):
		labels.append((n as Label).text)
	if not labels.any(func(t: String) -> bool: return t.contains("Host (host)")):
		f += 1
		print("  FAIL: host row missing ", labels)
	if not labels.any(func(t: String) -> bool: return t.contains("Pal")):
		f += 1
		print("  FAIL: client row missing")
	if not labels.any(func(t: String) -> bool: return t.contains("waiting for a player")):
		f += 1
		print("  FAIL: empty slot row missing")
	Game.lobby_hold = true
	var guest: Lobby = Lobby.new()
	guest.setup(false)
	add_child(guest)
	await get_tree().process_frame
	var starts: int = 0
	for b: Node in guest.find_children("*", "Button", true, false):
		if (b as Button).text == "Start heist" and (b as Button).visible:
			starts += 1
	if starts != 0:
		f += 1
		print("  FAIL: guest sees a Start button")
	Game._apply_lobby_hold(true)
	Game._apply_lobby_hold(false)
	await get_tree().process_frame
	if is_instance_valid(lobby) and not lobby.is_queued_for_deletion():
		f += 1
		print("  FAIL: lobby stayed open after the hold ended")
	var fade: Fade = Fade.new()
	add_child(fade)
	await fade.cover()
	await fade.reveal()
	Net.players = {}
	Net.is_online = net_was_online
	Game.lobby_hold = false
	print("PASS lobby_check" if f == 0 else "FAIL lobby_check (%d)" % f)
	get_tree().quit(1 if f > 0 else 0)
