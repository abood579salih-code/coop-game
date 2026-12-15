class_name EscapeSpot
extends Interactable
## A place on the street where the heroes plant their way out (RIDE_IN only, and only ONE escape can be planted).
## kind = "zipline" (rooftop anchor) or "car" (getaway car parking spot). The host sets Game.planted_escape.

@export var kind: String = "zipline"

var _pad: MeshInstance3D
var _mat: StandardMaterial3D
var _label: Label3D


func _ready() -> void:
	super()
	interact_range = 3.5
	prompt = "Plant the zipline anchor" if kind == "zipline" else "Reserve the getaway car"
	_mat = StandardMaterial3D.new()
	_pad = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = Vector3(2.5, 0.1, 2.5) if kind == "car" else Vector3(1.2, 0.3, 1.2)
	_pad.mesh = bm
	_pad.position.y = 0.05
	_pad.material_override = _mat
	add_child(_pad)
	_label = Label3D.new()
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.position.y = 2.0
	_label.pixel_size = 0.01
	add_child(_label)
	Game.planted_escape_changed.connect(_refresh)
	_refresh(Game.planted_escape)


func can_interact(_player: Node3D) -> bool:
	return Game.phase == Game.Phase.RIDE_IN and Game.planted_escape == ""


func interact(player: Node3D) -> void:
	var p: Player = player as Player
	Game.set_planted_escape(kind)
	Log.event("escape_planted", {"kind": kind, "by": p.peer_id})


func _refresh(planted: String) -> void:
	var nice: String = "ZIPLINE ANCHOR" if kind == "zipline" else "GETAWAY CAR"
	if planted == kind:
		_mat.albedo_color = Mats.PALETTE["green"]
		_label.text = nice + "\nPLANTED"
	elif planted != "":
		_mat.albedo_color = Mats.PALETTE["dark"]
		_label.text = nice + "\n(not used)"
	else:
		_mat.albedo_color = Mats.PALETTE["gold"]
		_label.text = nice + "\nplant here"
