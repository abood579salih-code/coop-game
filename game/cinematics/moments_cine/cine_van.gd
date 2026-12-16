class_name CineVan
extends Node3D
## The crew's getaway van as a cinematic prop (navy, gold stripes, cab = local +X, feet-centre origin, 5.6 x 2.9 x 2.5 m):
## a bevelled body with wheel arches, glass with a tint and reflections, clear-coated paint, mirrors, a roof rack, four
## wheels that really roll (travel()), a sliding side door over a warm interior, headlight beams and tail-light glow.
## No collision, no gameplay. About 1.5k triangles.

const WHEEL_R: float = 0.42
const WHEEL_X: Array[float] = [-1.55, 1.5]

var door_open: float = 0.0: set = set_door_open
var lights: float = 1.0: set = set_lights
var body: Node3D ## rolls and pitches inside the rig so wheels-on-ground yaw stays on the rig itself
var _door: Node3D
var _beams: Array[MeshInstance3D] = []
var _head: SpotLight3D
var _cabin: OmniLight3D
var _flares: Array[MeshInstance3D] = []
var _wheels: Array[Node3D] = []
var _solid: Array[MeshInstance3D] = [] ## meshes that make up the solid van (for solid_aabb)
var _side: float = 1.0


## door_side: +1 = door on local +Z, -1 = local -Z. `kind` / `variant` are kept for call compatibility (the model is built here).
static func make(parent: Node, door_side: float = 1.0, _kind: String = "laundry_van", _variant: int = 1) -> CineVan:
	var v: CineVan = CineVan.new()
	v.name = "CineVan"
	v._side = door_side
	parent.add_child(v)
	v.body = Node3D.new()
	v.add_child(v.body)
	var shell: MeshInstance3D = MeshInstance3D.new()
	shell.name = "Shell"
	shell.mesh = v._shell_mesh()
	shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	v.body.add_child(shell)
	v._solid.append(shell)
	# wheels (tyre + rim, one mesh) hang off pivots so they can roll
	var wmesh: ArrayMesh = v._wheel_mesh()
	for sz: float in [-1.0, 1.0]:
		for wx: float in WHEEL_X:
			var piv: Node3D = Node3D.new()
			piv.position = Vector3(wx, WHEEL_R, sz * 1.0)
			v.body.add_child(piv)
			var w: MeshInstance3D = MeshInstance3D.new()
			w.mesh = wmesh
			w.rotation.y = 0.0 if sz > 0.0 else PI
			w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			piv.add_child(w)
			v._wheels.append(piv)
			v._solid.append(w)
	# doorway: dark warm interior, then the sliding panel over it
	var z: float = door_side * 1.236
	var inside: MeshInstance3D = CineKit.box(v.body, Vector3(1.5, 1.75, 0.02), Vector3(-0.45, 1.5, z), CineKit.glow_mat(Color(0.16, 0.09, 0.04), 1.6))
	inside.name = "Doorway"
	v._door = Node3D.new()
	v._door.position = Vector3(-0.45, 1.5, door_side * 1.275)
	v.body.add_child(v._door)
	var panel: MeshInstance3D = CineKit.box(v._door, Vector3(1.56, 1.8, 0.05), Vector3.ZERO, v._paint(Color("2a3f86")))
	v._solid.append(panel)
	v._solid.append(CineKit.box(v._door, Vector3(1.56, 0.34, 0.06), Vector3(0, -0.35, 0), v._paint(Color("f5b800"))))
	v._solid.append(CineKit.box(v._door, Vector3(0.08, 0.3, 0.09), Vector3(0.6, 0.0, 0), CineKit.flat_mat(Color(0.8, 0.8, 0.85), 0.25, 0.95)))
	v._cabin = CineKit.omni(v.body, Vector3(-0.45, 1.6, door_side * 1.5), Color(1.0, 0.72, 0.4), 0.0, 4.5)
	for sz: float in [-1.0, 1.0]:
		var b: MeshInstance3D = CineKit.beam(v.body, 12.0, 0.12, 1.1, Color(1.0, 0.93, 0.75, 0.12), 0.25)
		var pivot: Node3D = CineKit.beam_pivot(b)
		pivot.position = Vector3(2.62, 0.82, sz * 0.8)
		pivot.rotation = Vector3(-0.03, -PI * 0.5, 0)
		v._beams.append(b)
		v._flares.append(CineKit.billboard(v.body, 0.9, Color(1.0, 0.92, 0.72, 0.75), Vector3(2.64, 0.82, sz * 0.8)))
		v._flares.append(CineKit.billboard(v.body, 0.55, Color(1.0, 0.12, 0.08, 0.7), Vector3(-2.64, 0.95, sz * 0.9)))
	v._head = CineKit.spot(v.body, Vector3(2.8, 0.9, 0), Vector3(12, 0.0, 0), Color(1.0, 0.93, 0.78), 6.0, 22.0, 34.0)
	v.set_lights(1.0)
	return v


## Clear-coated metallic paint.
func _paint(c: Color, metallic: float = 0.55, rough: float = 0.32) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = c
	m.metallic = metallic
	m.roughness = rough
	m.clearcoat_enabled = true
	m.clearcoat = 1.0
	m.clearcoat_roughness = 0.07
	return m


func _glass() -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = Color(0.05, 0.09, 0.14, 0.62)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.metallic = 0.85
	m.roughness = 0.04
	return m


func _shell_mesh() -> ArrayMesh:
	# slots: 0 paint, 1 glass, 2 chrome, 3 headlight lens, 4 tail lamp, 5 gold stripe, 6 chassis / arch black, 7 rack steel
	var k: MeshKit = MeshKit.new(8)
	k.box(0, Vector3(-0.6, 1.62, 0), Vector3(3.8, 2.2, 2.4), 0.16) # cargo box
	k.box(0, Vector3(1.9, 1.2, 0), Vector3(1.4, 1.35, 2.3), 0.2) # cab + bonnet
	k.box(0, Vector3(1.5, 1.98, 0), Vector3(0.95, 0.1, 2.25), 0.04) # cab roof
	k.box(6, Vector3(0, 0.52, 0), Vector3(5.2, 0.36, 2.2), 0.08) # chassis sill
	# glass: raked windscreen, cab side windows, small rear windows
	k.box(1, Vector3(2.46, 1.58, 0), Vector3(0.05, 0.72, 1.96), 0.01, Color.WHITE, Transform3D(Basis(Vector3.BACK, deg_to_rad(-16.0)), Vector3.ZERO))
	for sz: float in [-1.0, 1.0]:
		k.box(1, Vector3(1.95, 1.58, sz * 1.16), Vector3(0.92, 0.62, 0.04), 0.01)
		k.box(5, Vector3(-0.6, 1.1, sz * 1.21), Vector3(3.7, 0.3, 0.03), 0.01)
		k.box(5, Vector3(-0.6, 2.22, sz * 1.21), Vector3(3.7, 0.07, 0.03), 0.01)
		k.box(3, Vector3(2.58, 0.9, sz * 0.82), Vector3(0.08, 0.2, 0.34), 0.03) # headlamp lens
		k.box(2, Vector3(2.57, 0.9, sz * 0.82), Vector3(0.05, 0.26, 0.4), 0.02) # chrome bezel
		k.box(4, Vector3(-2.52, 1.0, sz * 0.95), Vector3(0.06, 0.46, 0.2), 0.02) # tail lamp
		# mirror on an arm
		k.box(6, Vector3(2.38, 1.6, sz * 1.27), Vector3(0.06, 0.06, 0.2), 0.0)
		k.box(6, Vector3(2.38, 1.66, sz * 1.38), Vector3(0.1, 0.26, 0.1), 0.03)
		for wx: float in WHEEL_X:
			# wheel arch: dark recess behind the tyre plus a flared lip
			k.cyl(6, 0.56, 0.12, 20, Color.WHITE, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(wx, WHEEL_R, sz * 1.14)))
			k.torus(6, 0.56, 0.05, 20, 6, Color.WHITE, Transform3D(Basis.IDENTITY, Vector3(wx, WHEEL_R, sz * 1.19)))
	# bumpers, grille, plate
	k.box(2, Vector3(2.7, 0.46, 0), Vector3(0.14, 0.17, 2.3), 0.05)
	k.box(2, Vector3(-2.7, 0.46, 0), Vector3(0.14, 0.17, 2.3), 0.05)
	k.box(6, Vector3(2.62, 0.72, 0), Vector3(0.06, 0.2, 0.75), 0.02)
	k.box(7, Vector3(-2.63, 0.8, 0), Vector3(0.04, 0.14, 0.5), 0.0)
	# roof rack: two rails, three crossbars on posts, a lashed roll
	for sz: float in [-0.95, 0.95]:
		k.box(7, Vector3(-0.6, 2.86, sz), Vector3(3.3, 0.05, 0.05), 0.0)
	for rx: float in [-2.0, -0.6, 0.8]:
		k.box(7, Vector3(rx, 2.86, 0), Vector3(0.05, 0.05, 1.95), 0.0)
		for sz: float in [-0.95, 0.95]:
			k.box(7, Vector3(rx, 2.8, sz), Vector3(0.05, 0.1, 0.05), 0.0)
	k.cyl(6, 0.14, 1.5, 10, Color.WHITE, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(-1.3, 3.02, 0)))
	return k.build([_paint(Color("2a3f86")), _glass(), CineKit.flat_mat(Color(0.85, 0.86, 0.9), 0.2, 0.95),
		CineKit.glow_mat(Color(1.0, 0.95, 0.8), 2.5), CineKit.glow_mat(Color(1.0, 0.12, 0.08), 1.8),
		_paint(Color("f5b800"), 0.3, 0.3), CineKit.flat_mat(Color(0.05, 0.055, 0.07), 0.55, 0.3), CineKit.flat_mat(Color(0.5, 0.52, 0.58), 0.35, 0.9)])


func _wheel_mesh() -> ArrayMesh:
	# one wheel, axis +Z, outer face towards +Z
	var k: MeshKit = MeshKit.new(3) # 0 tyre, 1 rim, 2 hub
	var rot: Transform3D = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO)
	k.cyl(0, WHEEL_R, 0.3, 20, Color.WHITE, rot, 0.07)
	k.cyl(1, 0.26, 0.31, 16, Color.WHITE, Transform3D(rot.basis, Vector3(0, 0, 0.005)))
	k.cyl(2, 0.1, 0.34, 8, Color.WHITE, Transform3D(rot.basis, Vector3(0, 0, 0.01)))
	for i: int in 5: # lug nuts
		var a: float = TAU * float(i) / 5.0
		k.box(2, Vector3(cos(a) * 0.17, sin(a) * 0.17, 0.17), Vector3(0.05, 0.05, 0.03), 0.0)
	return k.build([CineKit.flat_mat(Color(0.03, 0.03, 0.035), 0.9), CineKit.flat_mat(Color(0.62, 0.64, 0.7), 0.3, 0.9), CineKit.flat_mat(Color(0.2, 0.2, 0.24), 0.4, 0.8)])


func set_door_open(k: float) -> void:
	door_open = clampf(k, 0.0, 1.0)
	_door.position.x = -0.45 - 1.5 * door_open
	_door.position.z = _side * (1.275 + 0.07 * minf(door_open * 6.0, 1.0))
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
	# lean about the tyres that stay on the road: lift the body so the low side never sinks into the ground
	body.position.y = absf(sin(roll)) * 1.0 + absf(sin(pitch)) * 1.55


## Roll the wheels for `metres` driven forwards (towards the cab, +X of the van).
func travel(metres: float) -> void:
	for w: Node3D in _wheels:
		w.rotation.z = -metres / WHEEL_R


## World-space centre of the open doorway (where the crew jumps from / dives into).
func door_point() -> Vector3:
	return body.global_transform * Vector3(-0.45, 0.75, _side * 1.35)


## Unit vector pointing out of the door, in world space.
func door_normal() -> Vector3:
	return (body.global_transform.basis * Vector3(0, 0, _side)).normalized()


## World AABB of the solid van (shell, wheels, door), conservative while it rolls and pitches on its springs.
func solid_aabb() -> AABB:
	return CineKit.meshes_aabb(_solid)


## The solid shell as an oriented box: [Transform3D (world, centred), Vector3 size]. Tighter than solid_aabb() while the van yaws and rolls.
func oriented_box() -> Array:
	var b: AABB = _solid[0].get_aabb()
	return [Transform3D(body.global_transform.basis, body.global_transform * (b.position + b.size * 0.5)), b.size]
