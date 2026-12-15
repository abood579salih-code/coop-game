class_name Menu
extends Control
## Minimal start menu: name, port, Host, or IP + Join.

signal host_requested(player_name: String, port: int)
signal join_requested(player_name: String, ip: String, port: int)

var _name: LineEdit
var _ip: LineEdit
var _port: LineEdit


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var box: VBoxContainer = VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	box.custom_minimum_size = Vector2(320, 0)
	box.position -= Vector2(160, 120)
	add_child(box)
	var title: Label = Label.new()
	title.text = "CAPERS"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 40)
	box.add_child(title)
	_name = _field(box, "Name", Net.local_name)
	_port = _field(box, "Port", str(Net.DEFAULT_PORT))
	var host: Button = Button.new()
	host.text = "Host"
	host.pressed.connect(func() -> void: host_requested.emit(_name.text.strip_edges(), _port_value()))
	box.add_child(host)
	_ip = _field(box, "Host IP", "127.0.0.1")
	var join: Button = Button.new()
	join.text = "Join"
	join.pressed.connect(func() -> void: join_requested.emit(_name.text.strip_edges(), _ip.text.strip_edges(), _port_value()))
	box.add_child(join)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _field(parent: Control, label: String, value: String) -> LineEdit:
	var l: Label = Label.new()
	l.text = label
	parent.add_child(l)
	var e: LineEdit = LineEdit.new()
	e.text = value
	parent.add_child(e)
	return e


func _port_value() -> int:
	return int(_port.text) if _port.text.is_valid_int() else Net.DEFAULT_PORT
