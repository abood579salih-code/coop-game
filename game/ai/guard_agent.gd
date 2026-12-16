class_name GuardAgent
extends Node3D
## Gray-box body for one guard, the same on every peer. Holds no logic: GuardManager pushes state into it.
## Swap it for a real model by setting GuardManager.agent_scene to a scene whose root has these three methods.

const MARKS: Array = ["", "?", "!", "?", "", "@"] # indexed by GuardBrain.State

static var _mesh: CapsuleMesh
static var _nose: BoxMesh
static var _mat: StandardMaterial3D

## Set false (before add_child) to keep the gray-box capsule, e.g. in tests that only need the API.
var use_rigged_visual: bool = DisplayServer.get_name() != "headless"

var _mark: Label3D
var _speech: Label3D
var _speech_left: float = 0.0
var _last_state: int = -1
## 0..1 suspicion, read by the HUD (ui/hud/guard_eyes.gd) through the `guard_agents` group.
var suspicion_view: float = 0.0

func _ready() -> void:
	add_to_group(&"guard_agents")
	if _mesh == null: # one mesh + one material shared by every guard
		_mat = StandardMaterial3D.new()
		_mat.albedo_color = Color(0.25, 0.3, 0.55)
		_mesh = CapsuleMesh.new()
		_mesh.radius = 0.4
		_mesh.height = 1.8
		_mesh.material = _mat
		_nose = BoxMesh.new()
		_nose.size = Vector3(0.2, 0.2, 0.5)
		_nose.material = _mat
	var body := MeshInstance3D.new()
	body.mesh = _mesh
	body.position.y = 0.9
	add_child(body)
	var nose := MeshInstance3D.new() # shows which way the guard faces
	nose.mesh = _nose
	nose.position = Vector3(0.0, 1.5, -0.5)
	add_child(nose)
	# Interim rigged body (crew GLB). On failure the gray-box capsule stays, same pattern as Player._setup_crew.
	if use_rigged_visual and GuardVisual.attach(self):
		body.hide()
		nose.hide()
	elif use_rigged_visual:
		push_warning("guard visual failed to load for %s, using capsule" % name)
	_mark = _label(2.3, 96)
	_speech = _label(2.8, 40)

func set_guard_state(new_state: int, suspicion: float) -> void:
	suspicion_view = suspicion
	if new_state != _last_state:
		_last_state = new_state
		_mark.text = MARKS[new_state] if new_state < MARKS.size() else ""

func show_bark(_bark_id: StringName, line: String) -> void:
	_speech.text = line
	_speech_left = 3.0

func tick(delta: float) -> void:
	if _speech_left > 0.0:
		_speech_left -= delta
		if _speech_left <= 0.0:
			_speech.text = ""

func _label(y: float, size: int) -> Label3D:
	var l := Label3D.new()
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.font_size = size
	l.position.y = y
	l.no_depth_test = true
	add_child(l)
	return l
