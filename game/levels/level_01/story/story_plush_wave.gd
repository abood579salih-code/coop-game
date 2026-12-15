class_name StoryPlushWave
extends Node3D
## Comedy beat 10: the gift shop shelves fall and a wave of plush Collectors pours out. Cosmetic and local on every peer
## (same seed, so roughly the same pile everywhere). Plush only collide with the world (layer 1) on their own layer, so
## they never block or push players. Freed after LIFETIME seconds.

const COUNT: int = 36
const LIFETIME: float = 25.0
const LAYER_BIT: int = 1 << 9 ## physics layer 10, nothing else uses it

static var _mesh_body: CapsuleMesh
static var _mesh_head: SphereMesh
static var _mat_body: StandardMaterial3D
static var _mat_head: StandardMaterial3D
static var _shape: SphereShape3D


## `area` is the XZ rect (metres) to rain over, `y` the floor height; `push` the direction they spill toward.
func spawn(area: Rect2, y: float, push: Vector3, seed: int = 80) -> int:
	_ensure_shared()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed
	for i: int in COUNT:
		var rb: RigidBody3D = RigidBody3D.new()
		rb.collision_layer = LAYER_BIT
		rb.collision_mask = 1 | LAYER_BIT
		rb.mass = 0.3
		var cs: CollisionShape3D = CollisionShape3D.new()
		cs.shape = _shape
		rb.add_child(cs)
		var body: MeshInstance3D = MeshInstance3D.new()
		body.mesh = _mesh_body
		body.material_override = _mat_body
		rb.add_child(body)
		var head: MeshInstance3D = MeshInstance3D.new()
		head.mesh = _mesh_head
		head.material_override = _mat_head
		head.position.y = 0.22
		rb.add_child(head)
		add_child(rb)
		rb.global_position = Vector3(rng.randf_range(area.position.x, area.end.x), y + rng.randf_range(1.5, 4.5),
			rng.randf_range(area.position.y, area.end.y))
		rb.rotation = Vector3(rng.randf() * TAU, rng.randf() * TAU, 0.0)
		rb.linear_velocity = push * rng.randf_range(2.0, 6.0) + Vector3(rng.randf_range(-1.5, 1.5), 0.0, rng.randf_range(-1.5, 1.5))
		rb.angular_velocity = Vector3(rng.randf_range(-6, 6), rng.randf_range(-6, 6), rng.randf_range(-6, 6))
	get_tree().create_timer(LIFETIME).timeout.connect(queue_free)
	return COUNT


static func _ensure_shared() -> void:
	if _shape != null:
		return
	_shape = SphereShape3D.new()
	_shape.radius = 0.2
	_mesh_body = CapsuleMesh.new()
	_mesh_body.radius = 0.14
	_mesh_body.height = 0.38
	_mesh_head = SphereMesh.new()
	_mesh_head.radius = 0.12
	_mesh_head.height = 0.24
	_mat_body = StandardMaterial3D.new()
	_mat_body.albedo_color = Color("9d4edd")
	_mat_head = StandardMaterial3D.new()
	_mat_head.albedo_color = Color("f5b800")
