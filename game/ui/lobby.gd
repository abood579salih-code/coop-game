class_name Lobby
extends CanvasLayer
## Crew lobby: shown after Host / Join, on top of the level that is already loaded behind it (the network handshake needs
## the level first). Lists the connected players live (Net.players). While it is up Game.lobby_hold keeps everyone frozen
## and the guards asleep; the host's Start button releases the hold for every peer, which closes the lobby everywhere.
## Only started from the menu: --host / --join / bot runs never show it.

signal leave_requested

var _list: VBoxContainer
var _status: Label
var _start: Button
var _hosting: bool = false


func setup(hosting: bool) -> void:
	_hosting = hosting


func _ready() -> void:
	layer = 60
	name = "Lobby"
	var root: Control = Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	var dim: ColorRect = ColorRect.new()
	dim.color = Color("0f1a3a", 0.82)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)
	var panel: PanelContainer = PanelContainer.new()
	center.add_child(panel)
	var box: VBoxContainer = VBoxContainer.new()
	box.custom_minimum_size = Vector2(420, 0)
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	var title: Label = Label.new()
	title.text = "CREW LOBBY"
	title.theme_type_variation = &"TitleLabel"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	_status = Label.new()
	_status.theme_type_variation = &"SubtleLabel"
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_status)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 6)
	box.add_child(_list)
	_start = Button.new()
	_start.text = "Start heist"
	_start.pressed.connect(_on_start)
	box.add_child(_start)
	var leave: Button = Button.new()
	leave.text = "Leave"
	leave.theme_type_variation = &"GhostButton"
	leave.pressed.connect(func() -> void: leave_requested.emit())
	box.add_child(leave)
	Net.player_joined.connect(_refresh_arg)
	Net.player_left.connect(_refresh_arg_id)
	Game.lobby_hold_changed.connect(_on_hold_changed)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_refresh()
	(func() -> void:
		if is_instance_valid(_start) and _start.visible:
			_start.grab_focus()).call_deferred()


func _exit_tree() -> void:
	if Net.player_joined.is_connected(_refresh_arg):
		Net.player_joined.disconnect(_refresh_arg)
	if Net.player_left.is_connected(_refresh_arg_id):
		Net.player_left.disconnect(_refresh_arg_id)
	if Game.lobby_hold_changed.is_connected(_on_hold_changed):
		Game.lobby_hold_changed.disconnect(_on_hold_changed)


func _process(_delta: float) -> void:
	if not _hosting and Net.is_online and not Net.players.is_empty() and not Game.lobby_hold:
		_on_hold_changed(false) # the host is not holding a lobby (or already started): straight into the level
		return
	_refresh() # cheap (at most 4 rows) and catches a connection that is still being set up


func _on_start() -> void:
	if Net.is_host():
		Game.set_lobby_hold(false)


func _on_hold_changed(hold: bool) -> void:
	if not hold:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		queue_free()


func _refresh_arg(_id: int, _info: Dictionary) -> void:
	_refresh()


func _refresh_arg_id(_id: int) -> void:
	_refresh()


func _refresh() -> void:
	var connected: bool = Net.is_online and not Net.players.is_empty()
	_start.visible = _hosting
	_start.disabled = not connected
	if _hosting:
		_status.text = "Friends join with your IP and port %d. Press Start when the crew is here." % int(Cli.get_int("port", Net.DEFAULT_PORT))
	elif connected:
		_status.text = "Connected. Waiting for the host to start the heist..."
	else:
		_status.text = "Connecting..."
	var names: Array[String] = []
	var colors: Array[Color] = []
	var ids: Array = Net.players.keys()
	ids.sort()
	for id: int in ids:
		var info: Dictionary = Net.players[id]
		names.append(("%s (host)" % info["name"]) if id == 1 else String(info["name"]))
		colors.append(Mats.player_mat(int(info["color_index"])).albedo_color)
	var key: String = "|".join(names)
	if _list.has_meta("key") and _list.get_meta("key") == key + _status.text:
		return
	_list.set_meta("key", key + _status.text)
	for c: Node in _list.get_children():
		c.queue_free()
	for i: int in Net.MAX_PLAYERS:
		var row: Label = Label.new()
		if i < names.size():
			row.text = "  " + names[i]
			row.add_theme_color_override("font_color", colors[i].lightened(0.25))
		else:
			row.text = "  waiting for a player..."
			row.theme_type_variation = &"SubtleLabel"
		_list.add_child(row)
