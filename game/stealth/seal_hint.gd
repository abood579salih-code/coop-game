class_name SealHint
extends Interactable
## Lock indicator on an InsideManSeal barrier: a red (sealed) / green (open) lamp, a prompt, and a one-time banner line for the local player
## the first time they come within HINT_RANGE of it. Built on every peer by InsideManSeal.install; `seal.sealed` is already synced by its RPC.

const HINT_RANGE: float = 3.0
const HINT_TEXT: String = "Sealed. Hit breaker (east lobby), take gallery key."
const RED: Color = Color(1.0, 0.12, 0.1)
const GREEN: Color = Color(0.2, 1.0, 0.3)

var seal: InsideManSeal
var _lamp_mat: StandardMaterial3D
var _said: bool = false
var _was_sealed: bool = false


func _ready() -> void:
	super()
	interact_range = HINT_RANGE
	prompt = "Locked. Needs the breaker hit and the maglock key."
	var lamp: MeshInstance3D = MeshInstance3D.new()
	var sm: SphereMesh = SphereMesh.new()
	sm.radius = 0.12
	sm.height = 0.24
	_lamp_mat = StandardMaterial3D.new()
	_lamp_mat.emission_enabled = true
	_lamp_mat.emission_energy_multiplier = 2.0
	sm.material = _lamp_mat
	lamp.mesh = sm
	add_child(lamp)
	_paint(true)


func can_interact(_player: Node3D) -> bool:
	return seal != null and seal.sealed


func interact(_player: Node3D) -> void:
	StealthEvents.say(get_tree(), HINT_TEXT)


func _paint(sealed: bool) -> void:
	var c: Color = RED if sealed else GREEN
	_lamp_mat.albedo_color = c
	_lamp_mat.emission = c


func _process(_delta: float) -> void:
	if seal == null:
		return
	if seal.sealed != _was_sealed:
		_was_sealed = seal.sealed
		_paint(_was_sealed)
	if _said or not seal.sealed:
		return
	for n: Node in get_tree().get_nodes_in_group(&"players"):
		var p: Node3D = n as Node3D
		if p != null and p.is_multiplayer_authority() and p.global_position.distance_to(global_position) <= HINT_RANGE:
			_said = true
			EventBanner.post(HINT_TEXT, false)
			return
