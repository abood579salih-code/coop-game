class_name KeypadUI
extends CanvasLayer
## The keypad panel on the typing player's screen. Digits by mouse, number row or numpad; Backspace deletes, Enter sends,
## Esc closes. While it is open the player's input source is swapped for an idle one (no walking or powers while typing)
## and the mouse is freed; both are restored on close. Closes itself on success, on a knock-out, or 1 s after a wrong code.
## Test helper (only with --test-log): --pad-entry=known types the code this peer read off a monitor (CodeMonitor.known_code),
## --pad-entry=123 types that; the entry is sent 0.4 s after the panel opens.

var keypad: CodeKeypad
var player: Player
var entry: String = ""

var _saved_input: InputSource
var _saved_mouse: Input.MouseMode = Input.MOUSE_MODE_VISIBLE
var _display: Label
var _status: Label
var _closing: bool = false
var _auto: bool = false


func setup(p_keypad: CodeKeypad, p_player: Player) -> void:
	keypad = p_keypad
	player = p_player


func _ready() -> void:
	layer = 20
	_saved_input = player.input_source
	player.input_source = MutedInput.new(_saved_input)
	_saved_input.set_process_input(false) # PlayerInput re-captures the mouse on any click otherwise
	_saved_mouse = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_build()
	Log.event("pad_opened", {"lock": keypad.lock_id, "by": player.peer_id})
	if Log.enabled and Cli.has("pad-entry"):
		_auto = true
		var want: String = Cli.get_value("pad-entry")
		if want == "known":
			want = CodeMonitor.known_code(keypad.lock_id)
		var tw: Tween = create_tween()
		tw.tween_interval(0.4)
		tw.tween_callback(func() -> void:
			if want == "":
				Log.event("pad_no_code", {"lock": keypad.lock_id})
				close()
				return
			entry = want
			_send())


func _build() -> void:
	var root: Control = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)
	var dim: ColorRect = ColorRect.new()
	dim.color = Color(0, 0, 0, 0.35)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	var panel: PanelContainer = PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.custom_minimum_size = Vector2(300, 420)
	panel.position = Vector2(-150, -210)
	root.add_child(panel)
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)
	var title: Label = Label.new()
	title.text = "VAULT KEYPAD"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	_display = Label.new()
	_display.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_display.add_theme_font_size_override("font_size", 44)
	box.add_child(_display)
	var grid: GridContainer = GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	box.add_child(grid)
	for key: String in ["1", "2", "3", "4", "5", "6", "7", "8", "9", "CLR", "0", "OK"]:
		var b: Button = Button.new()
		b.text = key
		b.custom_minimum_size = Vector2(84, 56)
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(_on_key.bind(key))
		grid.add_child(b)
	_status = Label.new()
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.text = "Esc to step away"
	box.add_child(_status)
	_redraw()


func _on_key(key: String) -> void:
	if _closing:
		return
	match key:
		"CLR":
			entry = ""
		"OK":
			_send()
			return
		_:
			if entry.length() < keypad.digits:
				entry += key
	keypad.local_press()
	_redraw()


func _unhandled_input(event: InputEvent) -> void:
	var k: InputEventKey = event as InputEventKey
	if k == null or not k.pressed or k.echo:
		return
	get_viewport().set_input_as_handled()
	if k.keycode == KEY_ESCAPE:
		close()
	elif k.keycode == KEY_BACKSPACE:
		entry = entry.left(maxi(entry.length() - 1, 0))
		_redraw()
	elif k.keycode == KEY_ENTER or k.keycode == KEY_KP_ENTER:
		_send()
	elif k.keycode >= KEY_0 and k.keycode <= KEY_9:
		_on_key(str(k.keycode - KEY_0))
	elif k.keycode >= KEY_KP_0 and k.keycode <= KEY_KP_9:
		_on_key(str(k.keycode - KEY_KP_0))


func _redraw() -> void:
	var s: String = ""
	for i: int in keypad.digits:
		s += (entry[i] if i < entry.length() else "_") + " "
	_display.text = s.strip_edges()


func _send() -> void:
	if _closing or entry.length() != keypad.digits:
		return
	_status.text = "..."
	keypad.submit(entry)


## Called by the keypad's feedback broadcast.
func show_result(ok: bool) -> void:
	if _closing:
		return
	_status.text = "ACCESS GRANTED" if ok else "WRONG CODE"
	_display.modulate = Color("52b788") if ok else Color("e63946")
	_closing = true
	var tw: Tween = create_tween()
	tw.tween_interval(0.6 if ok else 0.9)
	tw.tween_callback(func() -> void:
		if ok or _auto:
			close()
		else:
			_closing = false
			entry = ""
			_display.modulate = Color.WHITE
			_status.text = "Try again (or Esc)"
			_redraw())


func _process(_delta: float) -> void:
	if not is_instance_valid(player) or player.knocked_out or not is_instance_valid(keypad) or (keypad.solved and not _closing):
		close()


func close() -> void:
	if not is_queued_for_deletion():
		queue_free()


## Restores the player's input and the mouse however the panel goes away (closed, player or level freed).
func _exit_tree() -> void:
	if is_instance_valid(player) and player.input_source is MutedInput:
		var muted: MutedInput = player.input_source as MutedInput
		player.input_source = muted.inner
		muted.free()
	if is_instance_valid(_saved_input):
		_saved_input.set_process_input(true)
	Input.mouse_mode = _saved_mouse
