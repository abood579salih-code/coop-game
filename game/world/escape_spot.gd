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
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.no_depth_test = false
	_mat.disable_receive_shadows = true
	_pad = MeshInstance3D.new()
	_pad.name = "Pad"
	var ring: TorusMesh = TorusMesh.new() # a thin flat ring on the ground, not a solid box
	var r: float = 1.5 if kind == "car" else 0.7
	ring.outer_radius = r + 0.06
	ring.inner_radius = r - 0.06
	ring.rings = 32
	ring.ring_segments = 4
	_pad.mesh = ring
	_pad.scale = Vector3(1.0, 0.04, 1.0)
	_pad.position.y = 0.04
	_pad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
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


func _tint(c: Color) -> void:
	c.a = 0.5
	_mat.albedo_color = c


func _refresh(planted: String) -> void:
	var nice: String = "ZIPLINE ANCHOR" if kind == "zipline" else "GETAWAY CAR"
	if planted == kind:
		_tint(Mats.PALETTE["green"])
		_label.text = nice + "\nPLANTED"
	elif planted != "":
		_tint(Mats.PALETTE["dark"])
		_label.text = nice + "\n(not used)"
	else:
		_tint(Mats.PALETTE["gold"])
		_label.text = nice + "\nplant here"
