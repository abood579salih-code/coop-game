class_name CineVan
extends Node3D
## The crew's getaway van as a cinematic prop: PropFactory "laundry_van" variant 1 (navy, gold stripes; cab = local +X)
## plus a sliding side door, a warm interior, headlight beams and tail-light glow. No collision, no gameplay.

var door_open: float = 0.0: set = set_door_open
var lights: float = 1.0: set = set_lights
var body: Node3D ## rolls and pitches inside the rig so wheels-on-ground yaw stays on the rig itself
var _door: Node3D
var _beams: Array[MeshInstance3D] = []
var _head: SpotLight3D
var _cabin: OmniLight3D
var _flares: Array[MeshInstance3D] = []
var _side: float = 1.0


## door_side: +1 = door on local +Z, -1 = local -Z.
static func make(parent: Node, door_side: float = 1.0, kind: String = "laundry_van", variant: int = 1) -> CineVan:
	var v: CineVan = CineVan.new()
	v.name = "CineVan"
	v._side = door_side
	parent.add_child(v)
	v.body = Node3D.new()
	v.add_child(v.body)
	CineKit.prop(v.body, kind, variant, Vector3.ZERO, 0.0, true)
	# doorway: dark warm interior, then the sliding panel over it
	var z: float = door_side * 1.215
	var inside: MeshInstance3D = CineKit.box(v.body, Vector3(1.5, 1.75, 0.02), Vector3(-0.45, 1.5, z), CineKit.glow_mat(Color(0.16, 0.09, 0.04), 1.6))
	inside.name = "Doorway"
	v._door = Node3D.new()
	v._door.position = Vector3(-0.45, 1.5, door_side * 1.245)
	v.body.add_child(v._door)
	CineKit.box(v._door, Vector3(1.56, 1.8, 0.05), Vector3.ZERO, CineKit.art("painted_navy", Color("2a3f86")))
	CineKit.box(v._door, Vector3(1.56, 0.34, 0.06), Vector3(0, -0.35, 0), CineKit.flat_mat(Color("f5b800"), 0.4, 0.2))
	CineKit.box(v._door, Vector3(0.08, 0.3, 0.09), Vector3(0.6, 0.0, 0), CineKit.flat_mat(Color(0.8, 0.8, 0.85), 0.3, 0.9))
	v._cabin = CineKit.omni(v.body, Vector3(-0.45, 1.6, door_side * 1.5), Color(1.0, 0.72, 0.4), 0.0, 4.5)
	for sz: float in [-1.0, 1.0]:
		var b: MeshInstance3D = CineKit.beam(v.body, 10.0, 0.14, 1.25, Color(1.0, 0.93, 0.75, 0.2), 0.25)
		var pivot: Node3D = CineKit.beam_pivot(b)
		pivot.position = Vector3(2.5, 0.95, sz * 0.8)
		pivot.rotation = Vector3(-0.03, -PI * 0.5, 0)
		v._beams.append(b)
		v._flares.append(CineKit.billboard(v.body, 1.1, Color(1.0, 0.92, 0.72, 0.9), Vector3(2.56, 0.95, sz * 0.8)))
		v._flares.append(CineKit.billboard(v.body, 0.7, Color(1.0, 0.12, 0.08, 0.8), Vector3(-2.56, 0.95, sz * 0.9)))
	v._head = CineKit.spot(v.body, Vector3(2.7, 1.0, 0), Vector3(12, 0.0, 0), Color(1.0, 0.93, 0.78), 6.0, 22.0, 34.0)
	v.set_lights(1.0)
	return v


func set_door_open(k: float) -> void:
	door_open = clampf(k, 0.0, 1.0)
	_door.position.x = -0.45 - 1.5 * door_open
	_door.position.z = _side * (1.245 + 0.07 * minf(door_open * 6.0, 1.0))
	_cabin.light_energy = 2.2 * door_open


func set_lights(k: float) -> void:
	lights = k
	for b: MeshInstance3D in _beams:
		CineKit.beam_power(b, k)
	for f: MeshInstance3D in _flares:
		f.scale = Vector3.ONE * maxf(k, 0.001)
	_head.light_energy = 6.0 * k


## Wheels-on-ground pose: position + heading on the rig, roll (about the travel axis) and pitch on the body.
func pose(pos: Vector3, yaw: float, roll: float = 0.0, pitch: float = 0.0) -> void:
	position = pos
	rotation = Vector3(0, yaw, 0)
	body.rotation = Vector3(roll, 0, pitch)


## World-space centre of the open doorway (where the crew jumps from / dives into).
func door_point() -> Vector3:
	return body.global_transform * Vector3(-0.45, 0.75, _side * 1.3)
