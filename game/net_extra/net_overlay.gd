extends CanvasLayer
## F3 toggles a small connection readout in the top-right corner: ping, packet loss and bandwidth.
## On the host the ping/loss shown is the worst of all clients. Refreshes twice a second.

var _label: Label
var _accum: float = 0.0
var _last_sent: int = 0
var _last_recv: int = 0


func _ready() -> void:
	layer = 90
	visible = false
	_label = Label.new()
	_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_label.offset_left = -330.0
	_label.offset_top = 8.0
	_label.offset_right = -8.0
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.add_theme_constant_override("outline_size", 4)
	add_child(_label)


func _unhandled_input(event: InputEvent) -> void:
	var k: InputEventKey = event as InputEventKey
	if k != null and k.pressed and not k.echo and k.keycode == KEY_F3:
		visible = not visible


func _process(delta: float) -> void:
	if not visible:
		return
	_accum += delta
	if _accum < 0.5:
		return
	var s: Dictionary = NetGuard.stats(false)
	if not Net.is_online:
		_label.text = "Offline"
		return
	var ping: int = s["ping_ms"]
	var color: Color = Color.LIGHT_GREEN if ping < 90 else (Color.YELLOW if ping < 180 else Color.ORANGE_RED)
	_label.add_theme_color_override("font_color", color)
	_label.text = "%s · ping %d ms · loss %.1f%% · %d peer(s)" % ["HOST" if Net.is_host() else "CLIENT", ping, s["loss_pct"], s["peers"]]
	_accum = 0.0
