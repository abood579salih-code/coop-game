class_name CardReader
extends Gadget
## Wall card reader. A hero holding a Keycard with `card_id` ("" = any card) swipes it to open gate `gate_id` for everyone
## (turnstile, gallery cases, staff door). Without the card it buzzes red (and logs card_denied). Opens once.
## Signal (host): opened(by_peer).

signal opened(by_peer: int)

@export var card_id: String = "staff"
@export var gate_id: String = ""
@export var label: String = "STAFF ONLY"

var is_open: bool = false

var _led: MeshInstance3D
var _body: Node3D


func _ready() -> void:
	super()
	prompt = "Swipe keycard"
	interact_range = 2.0
	_body = Node3D.new()
	add_child(_body)
	GadgetFx.box(_body, Vector3(0.22, 0.34, 0.08), Vector3.ZERO, GadgetFx.mat(Color("2b2d42")))
	GadgetFx.box(_body, Vector3(0.04, 0.22, 0.05), Vector3(0.07, -0.02, 0.05), GadgetFx.mat(Color("111111")))
	_led = GadgetFx.box(_body, Vector3(0.1, 0.05, 0.03), Vector3(-0.04, 0.12, 0.05), GadgetFx.mat(Color("e63946"), 2.0))
	var tag: Label3D = Label3D.new()
	tag.text = label
	tag.pixel_size = 0.003
	tag.position = Vector3(0, -0.24, 0.05)
	_body.add_child(tag)


func can_interact(player: Node3D) -> bool:
	var p: Player = player as Player
	return not is_open and p != null and not p.knocked_out


func interact(player: Node3D) -> void:
	var p: Player = player as Player
	var card: Keycard = Keycard.held_by(get_tree(), p.peer_id, card_id)
	if card == null:
		Log.event("card_denied", {"reader": String(name), "by": p.peer_id})
		_denied.rpc()
		return
	Log.event("card_swiped", {"reader": String(name), "by": p.peer_id, "gate": gate_id})
	_open.rpc(p.peer_id)
	opened.emit(p.peer_id)


@rpc("authority", "call_local", "reliable")
func _denied() -> void:
	_led.material_override = GadgetFx.mat(Color("e63946"), 4.0)
	GadgetFx.play_at(self, &"card_denied", global_position)
	GadgetFx.pop(_body, 0.15, 0.25)
	var tw: Tween = create_tween()
	tw.tween_interval(0.3)
	tw.tween_callback(func() -> void:
		if not is_open:
			_led.material_override = GadgetFx.mat(Color("e63946"), 2.0))


@rpc("authority", "call_local", "reliable")
func _open(by: int) -> void:
	is_open = true
	prompt = "Unlocked"
	GateLink.open(self, gate_id)
	_led.material_override = GadgetFx.mat(Color("52b788"), 3.0)
	GadgetFx.play_at(self, &"card_swipe", global_position)
	GadgetFx.flash(self, global_position + global_basis.z * 0.3, Color("52b788"), 1.5, 0.4, 3.0)
	GadgetFx.pop(_body, 0.2, 0.3)
	Log.event("reader_open", {"reader": String(name), "by": by, "gate": gate_id})


func _sync_to(peer: int) -> void:
	if is_open:
		_open.rpc_id(peer, 0)
