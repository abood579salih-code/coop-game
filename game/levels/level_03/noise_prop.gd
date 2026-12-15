class_name NoiseProp
extends Interactable
## A bell, gong, horn or pipe (adds noise and steers Gerald toward it), or a lullaby valve (`valve` = true: lowers the
## meter once, then jams). Host validates, Level03 applies. The 4 s hold of the design is a single press for now.

var level: Level03
var noise: float = 12.0
var valve: bool = false
var jam_s: float = 90.0
var label_text: String = ""

var _jam_left: float = 0.0
var _label: Label3D


func _ready() -> void:
	super()
	interact_range = 2.5
	prompt = ("Turn the lullaby valve" if valve else "Ring it (+%d noise)" % int(noise))
	_label = Label3D.new()
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.pixel_size = 0.006
	_label.position.y = 2.3
	_label.text = label_text
	add_child(_label)


func can_interact(_player: Node3D) -> bool:
	return _jam_left <= 0.0 and level != null and level.valves_alive()


func interact(player: Node3D) -> void:
	var p: Player = player as Player
	if valve:
		level.gerald.add_noise(noise, global_position, "valve")
		_set_jammed.rpc(jam_s)
	else:
		level.gerald.add_noise(noise, global_position, String(name))
		Game.report_noise(global_position, 18.0)
		_set_jammed.rpc(1.5)
	Log.event("noise_prop", {"name": String(name), "by": p.peer_id})


@rpc("authority", "call_local", "reliable")
func _set_jammed(seconds: float) -> void:
	_jam_left = seconds
	_label.text = "%s (jammed)" % label_text if valve else "%s  DONNNG" % label_text


func _process(delta: float) -> void:
	if _jam_left > 0.0:
		_jam_left -= delta
		if _jam_left <= 0.0:
			_label.text = label_text
