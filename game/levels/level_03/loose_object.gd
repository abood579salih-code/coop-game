class_name LooseObject
extends RigidBody3D
## Something the tilt slides: a food crate, the lifeboat, the sandwich cart. The host simulates it (the space's gravity
## vector is tilted by Gerald, so it slides on its own) and sends position + rotation at 10 Hz; clients freeze it and
## interpolate. Food crates can be picked up (one hand: Player.carried_id = "food_<id>") through a FoodHandle child.

const SNAP_INTERVAL: float = 0.1

var object_id: String = ""
var home: Vector3 = Vector3.ZERO
var size: Vector3 = Vector3.ONE
var color: Color = Color("fb8500")
var is_food: bool = false

var _snap_accum: float = 0.0
var _net_pos: Vector3
var _net_rot: Quaternion
var _mesh: MeshInstance3D
var _shape: CollisionShape3D


func _ready() -> void:
	home = global_position
	_net_pos = global_position
	_net_rot = quaternion
	mass = 40.0 if is_food else 300.0
	physics_material_override = PhysicsMaterial.new()
	physics_material_override.friction = 0.25 ## Gerald's insides are slick
	can_sleep = false
	_shape = CollisionShape3D.new()
	var bs: BoxShape3D = BoxShape3D.new()
	bs.size = size
	_shape.shape = bs
	_shape.position.y = size.y * 0.5
	add_child(_shape)
	_mesh = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = size
	_mesh.mesh = bm
	_mesh.position.y = size.y * 0.5
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = color
	_mesh.material_override = mat
	add_child(_mesh)
	var label: Label3D = Label3D.new()
	label.text = object_id.trim_prefix("food_").to_upper()
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.pixel_size = 0.006
	label.position.y = size.y + 0.4
	add_child(label)


func _is_host() -> bool:
	return not Net.is_online or multiplayer.is_server()


## Every peer: show or hide it (picked up, eaten). Hidden objects have no collision and do not simulate.
func set_present(present: bool, at: Vector3) -> void:
	visible = present
	_shape.set_deferred("disabled", not present)
	global_position = at
	_net_pos = at
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	if _is_host():
		set_deferred("freeze", not present)


func _physics_process(delta: float) -> void:
	if not _is_host():
		if not freeze:
			freeze = true # clients only show the host's simulation
		global_position = global_position.lerp(_net_pos, minf(1.0, delta * 12.0))
		quaternion = quaternion.slerp(_net_rot, minf(1.0, delta * 12.0))
		return
	if global_position.y < -40.0: # fell out of the world: back home
		set_present(true, home)
	_snap_accum += delta
	if _snap_accum >= SNAP_INTERVAL and Net.is_online and visible:
		_snap_accum = 0.0
		_rpc_pose.rpc(global_position, quaternion)


@rpc("authority", "call_remote", "unreliable_ordered")
func _rpc_pose(pos: Vector3, rot: Quaternion) -> void:
	_net_pos = pos
	_net_rot = rot


@rpc("authority", "call_local", "reliable")
func rpc_present(present: bool, at: Vector3) -> void:
	set_present(present, at)
