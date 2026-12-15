class_name DisplayCase
extends Gadget
## A glass display case around a prize or power canister. Two ways in:
##  - QUIET: gate `listen_gate` opens (lever L1, card reader K1, ...). Every peer sees the gate open locally and lowers
##    the glass itself; no RPC needed.
##  - LOUD: interact to smash it. Alarm +1 (capped at `max_alarm`), a noise of `noise_radius` m for the guards, shards,
##    flash, camera shake.
## Either way the case then opens its own gate `case_gate` (give the canister inside that gate id) on every peer.
## `glass_node`: an existing glass body from the level (e.g. the greybox's Gate_case_shrink) to hide instead of building
## our own. Signal (host): smashed(by_peer).

signal smashed(by_peer: int)

const LISTEN_TICK: float = 0.25

@export var case_gate: String = ""
@export var listen_gate: String = ""
@export var size: Vector3 = Vector3(1.2, 1.4, 1.2)
@export var max_alarm: int = 3
@export var noise_radius: float = 18.0
@export var plaque: String = ""

var glass_node: Node3D
var is_open: bool = false
var was_smashed: bool = false

var _glass: Node3D
var _accum: float = 0.0


func _ready() -> void:
	super()
	prompt = "Smash the glass (LOUD)"
	interact_range = maxf(size.x, size.z) * 0.5 + 1.4
	if glass_node == null:
		_glass = StaticBody3D.new()
		_glass.name = "Glass"
		var cs: CollisionShape3D = CollisionShape3D.new()
		var bs: BoxShape3D = BoxShape3D.new()
		bs.size = size
		cs.shape = bs
		cs.position.y = size.y * 0.5
		_glass.add_child(cs)
		var glass_mat: StandardMaterial3D = GadgetFx.mat(Color(0.7, 0.9, 1.0, 0.22))
		glass_mat.roughness = 0.05
		glass_mat.metallic_specular = 1.0
		GadgetFx.box(_glass, size, Vector3(0, size.y * 0.5, 0), glass_mat)
		GadgetFx.box(_glass, Vector3(size.x + 0.04, 0.06, size.z + 0.04), Vector3(0, size.y, 0), GadgetFx.mat(Color("f5b800")))
		add_child(_glass)
	else:
		_glass = glass_node
	if plaque != "":
		var l: Label3D = Label3D.new()
		l.text = plaque
		l.pixel_size = 0.003
		l.width = 420.0
		l.autowrap_mode = TextServer.AUTOWRAP_WORD
		l.position = Vector3(0, 0.25, size.z * 0.5 + 0.03)
		add_child(l)


func can_interact(player: Node3D) -> bool:
	var p: Player = player as Player
	return not is_open and p != null and not p.knocked_out and not GateLink.is_open(self, listen_gate)


func interact(player: Node3D) -> void:
	var p: Player = player as Player
	Log.event("case_smashed", {"case": case_gate, "by": p.peer_id})
	_smash.rpc(p.peer_id)
	smashed.emit(p.peer_id)
	Game.set_alarm_level(maxi(Game.alarm_level, mini(Game.alarm_level + 1, max_alarm)))
	Game.report_noise(global_position, noise_radius)


@rpc("authority", "call_local", "reliable")
func _smash(_by: int) -> void:
	if is_open:
		return
	was_smashed = true
	var c: Vector3 = global_position + Vector3(0, size.y * 0.5, 0)
	GadgetFx.play_at(self, &"glass_smash", c, 3.0)
	GadgetFx.burst(self, c, Color(0.75, 0.95, 1.0, 0.85), 48, 6.5, 0.12, 1.1, 180.0, -14.0)
	GadgetFx.burst(self, c, Color("ffffff"), 16, 3.0, 0.05, 0.5, 180.0, -3.0, 2.0)
	GadgetFx.flash(self, c, Color(0.8, 0.95, 1.0), 4.0, 0.3, 6.0)
	shake_near(c, 0.45, 14.0)
	_open_local(true)


func _physics_process(delta: float) -> void:
	if is_open or listen_gate == "":
		return
	_accum += delta
	if _accum < LISTEN_TICK:
		return
	_accum = 0.0
	if GateLink.is_open(self, listen_gate):
		GadgetFx.play_at(self, &"card_pickup", global_position + Vector3(0, size.y, 0), -2.0, 0.7)
		_open_local(false)


func _open_local(loud: bool) -> void:
	is_open = true
	prompt = "Open"
	GateLink.open(self, case_gate)
	if _glass != null:
		for c: Node in _glass.get_children():
			if c is CollisionShape3D:
				(c as CollisionShape3D).set_deferred("disabled", true)
		if loud or not GadgetFx.enabled() or _glass == glass_node:
			_glass.visible = false
		else: # quiet: the glass sinks into the plinth
			var tw: Tween = _glass.create_tween()
			tw.tween_property(_glass, "position:y", -size.y, 0.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			tw.tween_callback(func() -> void: _glass.visible = false)
	Log.event("case_open", {"case": case_gate, "loud": loud})


func _sync_to(peer: int) -> void:
	if is_open and was_smashed:
		_smash.rpc_id(peer, 0)
