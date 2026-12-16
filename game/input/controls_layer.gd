class_name ControlsLayer
extends Node
## One node that brings the controls work into the game. main.gd adds it once in _ready():
##     add_child(ControlsLayer.new())
## It is named "Controls" so its PingChat child has the same node path on every peer.
## It: applies saved key bindings, shows PromptHud and PingChat, opens the PauseMenu on Esc during a heist,
## and swaps the local player's PlayerInput for GatedPlayerInput (menus block input, toggle sprint/crouch).

const PAUSE_LAYER: int = 20

var prompts: PromptHud
var ping_chat: PingChat
var _pause_layer: CanvasLayer
var _pause: PauseMenu = null


func _init() -> void:
	name = "Controls"


func _ready() -> void:
	Bindings.ensure_loaded()
	FeelSettings.ensure_loaded()
	prompts = PromptHud.new()
	prompts.name = "Prompts"
	add_child(prompts)
	ping_chat = PingChat.new()
	ping_chat.name = "PingChat"
	add_child(ping_chat)
	_pause_layer = CanvasLayer.new()
	_pause_layer.layer = PAUSE_LAYER
	add_child(_pause_layer)
	if Cli.has("controls-selftest") and Log.enabled:
		var t: ControlsSelfTest = ControlsSelfTest.new()
		t.layer = self
		add_child(t)


func _process(_delta: float) -> void:
	var me: Player = PromptHud.find_local_player(get_tree())
	if me == null:
		if _pause != null:
			_pause.queue_free()
			_pause = null
		InputGate.clear()
		return
	upgrade_input(me)
	_hide_old_power_line()


## Replace a plain PlayerInput with GatedPlayerInput (bots and already-gated inputs are left alone).
static func upgrade_input(p: Player) -> void:
	var src: InputSource = p.input_source
	if src == null or src is GatedPlayerInput or not (src is PlayerInput):
		return
	var g: GatedPlayerInput = GatedPlayerInput.new()
	g.name = "Input"
	p.add_child(g)
	p.input_source = g
	src.queue_free()


func _input(event: InputEvent) -> void:
	if _pause != null or not event.is_action_pressed(&"ui_cancel"):
		return
	if PromptHud.find_local_player(get_tree()) == null:
		return
	if ping_chat.chat_open:
		ping_chat.close_chat()
		get_viewport().set_input_as_handled()
		return
	get_viewport().set_input_as_handled()
	open_pause()


func open_pause() -> PauseMenu:
	if _pause != null:
		return _pause
	_pause = PauseMenu.new()
	_pause.name = "Pause"
	_pause.closed.connect(func() -> void: _pause = null)
	_pause.leave_requested.connect(_leave)
	_pause_layer.add_child(_pause)
	Sfx.play(&"ui_open", -6.0)
	return _pause


func is_paused() -> bool:
	return _pause != null


func _leave() -> void:
	_pause = null
	InputGate.clear()
	var main: Node = get_parent()
	if main != null and main.has_method(&"leave_heist"):
		main.call(&"leave_heist")
	elif main != null and main.has_method(&"_show_menu"):
		main.call(&"_show_menu") # until main.gd has a public leave_heist(); see game/input/README.md
	else:
		Net.shutdown()


## The old HUD line "[1] Shrink READY   [2] empty" is replaced by the slot panels in PromptHud.
func _hide_old_power_line() -> void:
	var p: Node = get_parent()
	if p == null:
		return
	for c: Node in p.get_children():
		if c is Hud:
			var line: CanvasItem = c.get_node_or_null("Powers") as CanvasItem
			if line != null and line.visible:
				line.visible = false
