class_name Greeter
extends Interactable
## A friendly dummy who demands a handshake as the suit gets close. Arms must shake within `window` seconds,
## otherwise suspicion +25. Re-arms once the suit has walked away. Gray-box guard stand-in.

@export var trigger_radius: float = 6.0
@export var window: float = 4.0

var demanding: bool = false
var done: bool = false
var _left: float = 0.0
var _label: Label3D


func _ready() -> void:
	super()
	prompt = "Shake hands"
	var body: MeshInstance3D = MeshInstance3D.new()
	var cm: CapsuleMesh = CapsuleMesh.new()
	cm.radius = 0.4
	cm.height = 1.8
	body.mesh = cm
	body.position.y = 0.9
	body.material_override = Mats.get_mat("orange")
	add_child(body)
	_label = Label3D.new()
	_label.text = "Greeter"
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.position.y = 2.4
	_label.pixel_size = 0.008
	_label.no_depth_test = true
	add_child(_label)


func _physics_process(delta: float) -> void:
	if not multiplayer.is_server():
		return
	var suit: BigGuy = BigGuy.find(self)
	if suit == null or suit.occupants.is_empty() or suit.busted:
		if demanding:
			_set_demand.rpc(false, "Greeter")
		return
	var d: float = Vector2(suit.global_position.x - global_position.x, suit.global_position.z - global_position.z).length()
	if done:
		if d > trigger_radius + 3.0:
			done = false
		return
	if not demanding:
		if d < trigger_radius:
			_left = window
			_set_demand.rpc(true, "SHAKE MY HAND!")
			suit.say_hint("Greeter wants a handshake! Arms: interact (%.0f s)" % window, window)
			Log.event("greeter_demand", {"window": window})
		return
	_left -= delta
	if _left <= 0.0:
		done = true
		_set_demand.rpc(false, "Rude.")
		suit.add_suspicion(BigGuyRules.HANDSHAKE_PENALTY, "handshake_failed")
		Log.event("handshake_failed")


func can_interact(player: Node3D) -> bool:
	var p: Player = player as Player
	return demanding and p != null and p.suit != null and p.suit.has_role(p.peer_id, BigGuyRoles.ARMS)


func interact(player: Node3D) -> void:
	if not demanding:
		return
	done = true
	_set_demand.rpc(false, "Pleasure!")
	var suit: BigGuy = BigGuy.find(self)
	suit.say_hint("Firm handshake. Nice.", 1.5)
	Log.event("handshake_ok", {"by": (player as Player).peer_id, "left": snappedf(_left, 0.1)})


@rpc("authority", "call_local", "reliable")
func _set_demand(on: bool, text: String) -> void:
	demanding = on
	_label.text = text
