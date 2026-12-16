class_name CodeMonitor
extends Node3D
## A bank of security monitors that shows the code of the CodeKeypad with the same `lock_id`. Each peer draws the code
## only while ITS OWN player is within `read_range` (or the code is public after lockdown, or for `solo_linger` seconds
## after leaving when only one player is in the run). `tv_only` monitors (lair TVs) are blank until the code goes public.
## Reading is remembered per peer in `known_code(lock_id)` (used by the test auto-typist, and handy for a HUD hint).

const GROUP: StringName = &"code_monitor"
const TICK: float = 0.1

@export var lock_id: String = "vault"
@export var read_range: float = 3.0
@export var screens: int = 3
@export var tv_only: bool = false
@export var solo_linger: float = 15.0

static var _known: Dictionary = {}

var _labels: Array[Label3D] = []
var _hint: Label3D
var _accum: float = 0.0
var _linger_left: float = 0.0
var _showing: bool = false
var _keypad: CodeKeypad


## The last code the local player read for `lock_id` ("" if never).
static func known_code(id: String) -> String:
	return str(_known.get(id, ""))


static func forget_all() -> void:
	_known.clear()


func _ready() -> void:
	add_to_group(GROUP)
	var n: int = maxi(1, screens)
	for i: int in n:
		var x: float = (float(i) - float(n - 1) * 0.5) * 0.9
		var screen: Node3D = Node3D.new()
		screen.position = Vector3(x, 0.0, 0.0)
		add_child(screen)
		GadgetFx.box(screen, Vector3(0.8, 0.55, 0.12), Vector3.ZERO, GadgetFx.mat(Color("2b2d42")))
		GadgetFx.box(screen, Vector3(0.7, 0.45, 0.02), Vector3(0, 0, 0.065), GadgetFx.mat(Color("0d3b2e"), 0.6))
		var l: Label3D = Label3D.new()
		l.pixel_size = 0.005
		l.font_size = 30
		l.modulate = Color("7dffb0")
		l.outline_size = 0
		l.position = Vector3(0, 0, 0.08)
		screen.add_child(l)
		_labels.append(l)
	_hint = Label3D.new()
	_hint.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_hint.pixel_size = 0.006
	_hint.position = Vector3(0, 0.55, 0)
	_hint.text = "" if tv_only else "CAMERA FEED\n(get closer to read)"
	_hint.modulate = Color(1, 1, 1, 0.7)
	add_child(_hint)
	refresh(false)


func _keypad_node() -> CodeKeypad:
	if _keypad != null and is_instance_valid(_keypad):
		return _keypad
	if not is_inside_tree():
		return null
	for n: Node in get_tree().get_nodes_in_group(CodeKeypad.KEYPADS):
		var k: CodeKeypad = n as CodeKeypad
		if k != null and k.lock_id == lock_id:
			_keypad = k
	return _keypad


func _physics_process(delta: float) -> void:
	_accum += delta
	if _accum < TICK:
		return
	var step: float = _accum
	_accum = 0.0
	var k: CodeKeypad = _keypad_node()
	if k == null or k.code == "":
		return
	var near: bool = false
	if not tv_only:
		for n: Node in get_tree().get_nodes_in_group(&"players"):
			var p: Player = n as Player
			if p != null and p.is_multiplayer_authority() and p.global_position.distance_to(global_position) <= read_range:
				near = true
	if near and Net.players.size() <= 1:
		_linger_left = solo_linger
	elif _linger_left > 0.0:
		_linger_left -= step
	var show: bool = k.public or near or _linger_left > 0.0
	if show and (near or k.public) and known_code(lock_id) != k.code:
		_known[lock_id] = k.code
		Log.event("code_read", {"lock": lock_id, "public": k.public, "monitor": String(name)})
	if show != _showing:
		_showing = show
		refresh(false)


## Redraws the screens. `glitch` = the code just changed (lockdown): flash the screens.
func refresh(glitch: bool) -> void:
	var k: CodeKeypad = _keypad_node()
	var text: String = ""
	if k != null and k.code != "" and _showing:
		text = " ".join(k.code.split(""))
	elif k != null and k.solved:
		text = "OPEN"
	for i: int in _labels.size():
		var l: Label3D = _labels[i]
		if text == "":
			l.text = "NO SIGNAL" if tv_only else ["CAM 1", "CAM 2", "CAM 3", "CAM 4"][i % 4]
			l.modulate = Color(0.5, 0.8, 0.6, 0.6)
		else:
			l.text = text if i == _labels.size() / 2 or (k != null and k.public) else "VAULT"
			l.modulate = Color("ffd166") if k != null and k.public else Color("7dffb0")
	if _hint != null:
		_hint.visible = not tv_only and not _showing
	if glitch:
		for l: Label3D in _labels:
			GadgetFx.pop(l, 0.35, 0.4)
		GadgetFx.flash(self, global_position + Vector3(0, 0, 0.6), Color("ffd166"), 2.0, 0.6, 4.0)
