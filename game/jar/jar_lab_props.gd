class_name JarLabProps
extends RefCounted
## Little props for the lab and the tests: a laser emitter that a goldfish splash shorts out, a loot item the vacuum
## carries, and a vase the cat knocks off a counter. They show the documented hooks a level prop implements.


## A laser prop. Level lasers/cameras only need `splash_short_out(pet)` and the group `jar_splashable`.
class LaserProp extends Node3D:
	var shorted_left: float = 0.0
	var _beam: MeshInstance3D
	var _spark: CPUParticles3D

	func _ready() -> void:
		add_to_group(Pet.GROUP_SPLASHABLE)
		var box: MeshInstance3D = MeshInstance3D.new()
		var bm: BoxMesh = BoxMesh.new()
		bm.size = Vector3(0.3, 0.3, 0.3)
		box.mesh = bm
		box.material_override = PetVisual.mat(Color("2b2d42"), 0.4, 0.5)
		add_child(box)
		_beam = MeshInstance3D.new()
		var cm: CylinderMesh = CylinderMesh.new()
		cm.top_radius = 0.03
		cm.bottom_radius = 0.03
		cm.height = 4.0
		_beam.mesh = cm
		var m: StandardMaterial3D = StandardMaterial3D.new()
		m.albedo_color = Color(1, 0.1, 0.1)
		m.emission_enabled = true
		m.emission = Color(1, 0.1, 0.1)
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_beam.material_override = m
		_beam.rotation_degrees = Vector3(0, 0, 90)
		_beam.position = Vector3(-2.15, 0, 0)
		add_child(_beam)

	func is_active() -> bool:
		return shorted_left <= 0.0

	## Documented hook: the goldfish calls this on every node in group jar_splashable within its splash radius.
	func splash_short_out(_pet: Node3D) -> void:
		shorted_left = 6.0
		_beam.visible = false

	func _process(delta: float) -> void:
		if shorted_left > 0.0:
			shorted_left -= delta
			if shorted_left <= 0.0:
				_beam.visible = true


## A small loot item for the vacuum.
static func make_loot(pos: Vector3) -> RigidBody3D:
	var rb: RigidBody3D = RigidBody3D.new()
	rb.name = "Loot"
	rb.mass = 0.4
	rb.collision_layer = 1
	rb.collision_mask = 1
	var cs: CollisionShape3D = CollisionShape3D.new()
	var sh: SphereShape3D = SphereShape3D.new()
	sh.radius = 0.14
	cs.shape = sh
	rb.add_child(cs)
	var mi: MeshInstance3D = MeshInstance3D.new()
	var sm: SphereMesh = SphereMesh.new()
	sm.radius = 0.14
	sm.height = 0.28
	mi.mesh = sm
	mi.material_override = PetVisual.mat(Color("ffd23f"), 0.2, 0.9)
	rb.add_child(mi)
	rb.add_to_group(Pet.GROUP_CARRYABLE)
	rb.position = pos
	return rb


## A knockable vase (RigidBody3D in group jar_knockable).
static func make_vase(pos: Vector3, color: Color = Color("3a86ff")) -> RigidBody3D:
	var rb: RigidBody3D = RigidBody3D.new()
	rb.name = "Vase"
	rb.mass = 0.6
	rb.collision_layer = 1
	rb.collision_mask = 1
	var cs: CollisionShape3D = CollisionShape3D.new()
	var sh: CylinderShape3D = CylinderShape3D.new()
	sh.radius = 0.12
	sh.height = 0.4
	cs.shape = sh
	rb.add_child(cs)
	var mi: MeshInstance3D = MeshInstance3D.new()
	var cm: CylinderMesh = CylinderMesh.new()
	cm.top_radius = 0.08
	cm.bottom_radius = 0.12
	cm.height = 0.4
	mi.mesh = cm
	mi.material_override = PetVisual.mat(color, 0.4)
	rb.add_child(mi)
	rb.add_to_group(Pet.GROUP_KNOCKABLE)
	rb.position = pos
	return rb
