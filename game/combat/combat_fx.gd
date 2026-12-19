class_name CombatFx
extends RefCounted
## Cheap cosmetic effects for combat: tracer, spark, flame wall, burst ring, Bulwark box. All static, nothing replicated.


static func _unshaded(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	return m


## Shared resources: one mesh per shape and one unshaded material per colour, reused by every shot.
static var _mat_cache: Dictionary = {}
static var _tracer_mesh: BoxMesh
static var _spark_mesh: SphereMesh


static func _shared_mat(c: Color) -> StandardMaterial3D:
	var m: StandardMaterial3D = _mat_cache.get(c)
	if m == null:
		m = _unshaded(c)
		_mat_cache[c] = m
	return m


static func _root(tree: SceneTree) -> Node:
	return tree.current_scene if tree.current_scene != null else tree.root


static func _free_after(tree: SceneTree, n: Node, seconds: float) -> void:
	tree.create_timer(seconds).timeout.connect(func() -> void:
		if is_instance_valid(n):
			n.queue_free())


## Thin emissive line for 0.08 s plus a tiny spark where it ends.
static func tracer(tree: SceneTree, from: Vector3, to: Vector3, color: Color, _element: StringName = &"") -> void:
	var len: float = from.distance_to(to)
	if len < 0.05:
		return
	var m := MeshInstance3D.new()
	if _tracer_mesh == null:
		_tracer_mesh = BoxMesh.new()
		_tracer_mesh.size = Vector3(0.04, 0.04, 1.0) # stretched to length via node scale
	m.mesh = _tracer_mesh
	m.material_override = _shared_mat(color)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_root(tree).add_child(m)
	m.global_position = (from + to) * 0.5
	m.look_at(to, Vector3.UP if absf((to - from).normalized().y) < 0.99 else Vector3.RIGHT)
	m.scale = Vector3(1.0, 1.0, len)
	_free_after(tree, m, 0.08)
	spark(tree, to, color)


static func spark(tree: SceneTree, at: Vector3, color: Color) -> void:
	var p := CPUParticles3D.new()
	if _spark_mesh == null:
		_spark_mesh = SphereMesh.new()
		_spark_mesh.radius = 0.03
		_spark_mesh.height = 0.06
	p.mesh = _spark_mesh
	p.material_override = _shared_mat(color)
	p.amount = 6
	p.lifetime = 0.25
	p.one_shot = true
	p.explosiveness = 1.0
	p.direction = Vector3.UP
	p.spread = 80.0
	p.initial_velocity_min = 1.5
	p.initial_velocity_max = 3.0
	p.gravity = Vector3(0, -9.0, 0)
	_root(tree).add_child(p)
	p.global_position = at
	p.emitting = true
	_free_after(tree, p, 0.6)


## A glowing translucent slab plus a few flame emitters, `length` m along `right`.
static func flame_wall(tree: SceneTree, centre: Vector3, right: Vector3, seconds: float, length: float) -> void:
	var root := Node3D.new()
	_root(tree).add_child(root)
	root.global_position = centre
	root.look_at(centre + right.cross(Vector3.UP), Vector3.UP) # local X runs along the wall
	var slab := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(length, 1.6, 0.25)
	var mat := _unshaded(Color(1.0, 0.45, 0.1, 0.35))
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	box.material = mat
	slab.mesh = box
	slab.position.y = 0.8
	slab.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(slab)
	for i: int in 3:
		var p := CPUParticles3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(0.35, 0.35)
		q.material = _unshaded(Color(1.0, 0.6, 0.15, 0.8))
		p.mesh = q
		p.amount = 14
		p.lifetime = 0.7
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		p.emission_box_extents = Vector3(length / 6.0, 0.05, 0.1)
		p.direction = Vector3.UP
		p.spread = 15.0
		p.initial_velocity_min = 1.0
		p.initial_velocity_max = 2.0
		p.gravity = Vector3.ZERO
		p.position = Vector3((float(i) - 1.0) * length / 3.0, 0.1, 0.0)
		root.add_child(p)
		p.emitting = true
	_free_after(tree, root, seconds)


## Tide Slick: a flat translucent blue disc on the floor for `seconds`.
static func puddle(tree: SceneTree, at: Vector3, diameter: float, seconds: float) -> void:
	var m := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = diameter * 0.5
	c.bottom_radius = diameter * 0.5
	c.height = 0.04
	var mat := _unshaded(Color(0.25, 0.55, 1.0, 0.45))
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	c.material = mat
	m.mesh = c
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_root(tree).add_child(m)
	m.global_position = Vector3(at.x, at.y + 0.03, at.z)
	_free_after(tree, m, seconds)


## Expanding ring + flash for Flare / Slam.
static func burst(tree: SceneTree, at: Vector3, radius: float, color: Color) -> void:
	var m := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = radius
	s.height = radius * 2.0
	var mat := _unshaded(Color(color.r, color.g, color.b, 0.3))
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	s.material = mat
	m.mesh = s
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_root(tree).add_child(m)
	m.global_position = at
	_free_after(tree, m, 0.25)
	spark(tree, at, color)


## Stone Bulwark: a 4 x 1.2 x 0.6 m static box on the world layer, in group "cover", meta "hp".
static func make_bulwark(node_name: String, pos: Vector3, yaw: float) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.name = node_name
	b.collision_layer = 1
	b.collision_mask = 0
	b.add_to_group(&"cover")
	b.set_meta(&"hp", ElementDefs.BULWARK_HP)
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = ElementDefs.BULWARK_SIZE
	cs.shape = shape
	b.add_child(cs)
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = ElementDefs.BULWARK_SIZE
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.5, 0.42, 0.34)
	mat.roughness = 0.95
	box.material = mat
	mi.mesh = box
	b.add_child(mi)
	b.position = pos
	b.rotation.y = yaw
	return b
