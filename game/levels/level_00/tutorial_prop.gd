class_name TutorialProp
extends Interactable
## A thing in Orientation Day that a hero presses E on: a lever, a button, the cone, the rope, the shutter.
## All logic lives in Level00 (host side): can_interact asks Level00.prop_can_use, interact calls Level00.prop_used.
## `kind` says what it is; `index` tells levers in a bank apart. Visuals are a simple mesh + label made in _ready.

var kind: StringName = &""
var index: int = 0
var size: Vector3 = Vector3(0.4, 1.1, 0.4)
var color_name: String = "red"
var label_text: String = ""

var mesh: MeshInstance3D
var label: Label3D


func _ready() -> void:
	super()
	mesh = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = size
	mesh.mesh = bm
	mesh.position.y = size.y * 0.5
	mesh.material_override = Mats.get_mat(color_name)
	add_child(mesh)
	if label_text != "":
		label = Label3D.new()
		label.text = label_text
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.pixel_size = 0.006
		label.font_size = 40
		label.outline_size = 8
		label.position.y = size.y + 0.5
		add_child(label)


func _level() -> Level00:
	return get_parent() as Level00


func can_interact(player: Node3D) -> bool:
	var lv: Level00 = _level()
	return lv != null and player is Player and lv.prop_can_use(self, player as Player)


func interact(player: Node3D) -> void:
	var lv: Level00 = _level()
	if lv != null:
		lv.prop_used(self, player as Player)


func set_color(c: String) -> void:
	color_name = c
	if mesh != null:
		mesh.material_override = Mats.get_mat(c)
