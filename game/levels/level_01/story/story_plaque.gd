class_name StoryPlaque
extends Node3D
## A brass plaque in The Collector's voice (comedy beat 2). Visible text on a small brass plate; when the LOCAL player
## first walks within READ_RANGE, `read` fires once so the director can show it as a caption. Local only, no network.

signal read(plaque_id: String, text: String)

const READ_RANGE: float = 2.6
const CHECK_INTERVAL: float = 0.25

var plaque_id: String = ""
var text: String = ""
var is_sign: bool = false ## the "No launching people" sign: a tall post instead of a wall plate

var _done: bool = false
var _accum: float = 0.0

static var _brass: StandardMaterial3D
static var _post: StandardMaterial3D


func _ready() -> void:
	if _brass == null:
		_brass = StandardMaterial3D.new()
		_brass.albedo_color = Color("b8862b")
		_brass.metallic = 0.8
		_brass.roughness = 0.35
		_post = StandardMaterial3D.new()
		_post.albedo_color = Color("2b2d42")
	var plate: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = Vector3(1.5, 0.7, 0.05) if is_sign else Vector3(0.9, 0.34, 0.04)
	plate.mesh = bm
	plate.material_override = _post if is_sign else _brass
	add_child(plate)
	if is_sign:
		var pole: MeshInstance3D = MeshInstance3D.new()
		var cm: CylinderMesh = CylinderMesh.new()
		cm.top_radius = 0.04
		cm.bottom_radius = 0.04
		cm.height = position.y
		pole.mesh = cm
		pole.position = Vector3(0.0, -position.y * 0.5, -0.04)
		pole.material_override = _post
		add_child(pole)
	var label: Label3D = Label3D.new()
	label.text = text
	label.font_size = 30 if is_sign else 26
	label.pixel_size = 0.004 if is_sign else 0.0022
	label.width = 350.0 if is_sign else 400.0
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.modulate = Color("f4f6fa") if is_sign else Color("2a1a05")
	label.outline_size = 0
	label.position = Vector3(0.0, 0.0, 0.03)
	add_child(label)


func _process(delta: float) -> void:
	if _done:
		return
	_accum += delta
	if _accum < CHECK_INTERVAL:
		return
	_accum = 0.0
	var me: Node3D = local_player(get_tree())
	if me != null and me.global_position.distance_to(global_position) <= READ_RANGE:
		_done = true
		read.emit(plaque_id, text)


## This peer's own player (multiplayer authority), or null.
static func local_player(tree: SceneTree) -> Node3D:
	for n: Node in tree.get_nodes_in_group(&"players"):
		if n is Node3D and n.is_multiplayer_authority():
			return n as Node3D
	return null
