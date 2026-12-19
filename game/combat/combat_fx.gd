class_name CombatFx
extends RefCounted
## Cheap cosmetic effects for combat: tracer, spark, flame wall, burst ring, Bulwark box. All static, nothing replicated.


const CAP_SHORT: int = 24 ## max live tracers / sparks / bursts
const CAP_LONG: int = 8 ## max live flame walls / puddles

static var _mats: Dictionary = {} ## "colour|alpha" -> shared unshaded StandardMaterial3D
static var _meshes: Dictionary = {} ## kind -> shared unit mesh (scaled per use, so no Mesh resource per effect)
static var _live: Dictionary = {} ## kind -> Array of live effect nodes (oldest first)


static func _unshaded(c: Color, alpha: bool = false) -> StandardMaterial3D:
	var key: String = "%s|%s" % [c.to_html(true), alpha]
	var m: StandardMaterial3D = _mats.get(key) as StandardMaterial3D
	if m == null:
		m = StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = c
		if alpha:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mats[key] = m
	return m


static func _mesh(kind: StringName, mat: Material) -> Mesh:
	var key: String = "%s|%d" % [kind, mat.get_instance_id()]
	var m: Mesh = _meshes.get(key) as Mesh
	if m == null:
		match kind:
			&"box":
				m = BoxMesh.new()
			&"sphere":
				m = SphereMesh.new() # radius 0.5, height 1: unit diameter
			&"cyl":
				var c := CylinderMesh.new()
				c.top_radius = 0.5
				c.bottom_radius = 0.5
				c.height = 1.0
				m = c
			&"quad":
				var q := QuadMesh.new()
				q.size = Vector2(0.35, 0.35)
				m = q
			_:
				var sp := SphereMesh.new()
				sp.radius = 0.03
				sp.height = 0.06
				m = sp
		m.material = mat
		_meshes[key] = m
	return m


## Remember a live effect under `kind`; past `cap` the oldest is freed (bounds nodes and GPU instances).
static func _track(kind: StringName, n: Node, cap: int) -> void:
	var arr: Array = _live.get(kind, [])
	var keep: Array = []
	for o: Variant in arr:
		if is_instance_valid(o):
			keep.append(o)
	keep.append(n)
	while keep.size() > cap:
		var old: Node = keep.pop_front() as Node
		if is_instance_valid(old):
			if old.get_parent() != null:
				old.get_parent().remove_child(old)
			old.queue_free()
	_live[kind] = keep


static func _root(tree: SceneTree) -> Node:
	return tree.current_scene if tree.current_scene != null else tree.root


static func _free_after(tree: SceneTree, n: Node, seconds: float) -> void:
	var id: int = n.get_instance_id() # an id, not the node: the cap may free it first
	tree.create_timer(seconds).timeout.connect(func() -> void:
		var o: Object = instance_from_id(id)
		if o != null:
			(o as Node).queue_free())


## Thin emissive line for 0.08 s plus a tiny spark where it ends.
static func tracer(tree: SceneTree, from: Vector3, to: Vector3, color: Color, _element: StringName = &"") -> void:
	var len: float = from.distance_to(to)
	if len < 0.05:
		return
	var m := MeshInstance3D.new()
	m.mesh = _mesh(&"box", _unshaded(color))
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_root(tree).add_child(m)
	m.global_position = (from + to) * 0.5
	m.look_at(to, Vector3.UP if absf((to - from).normalized().y) < 0.99 else Vector3.RIGHT)
	m.scale = Vector3(0.04, 0.04, len)
	_track(&"tracer", m, CAP_SHORT)
	_free_after(tree, m, 0.08)
	spark(tree, to, color)


static func spark(tree: SceneTree, at: Vector3, color: Color) -> void:
	var p := CPUParticles3D.new()
	p.mesh = _mesh(&"spark", _unshaded(color))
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
	_track(&"spark", p, CAP_SHORT)
	_free_after(tree, p, 0.6)


## A glowing translucent slab plus a few flame emitters, `length` m along `right`.
static func flame_wall(tree: SceneTree, centre: Vector3, right: Vector3, seconds: float, length: float) -> void:
	var root := Node3D.new()
	_root(tree).add_child(root)
	root.global_position = centre
	root.look_at(centre + right.cross(Vector3.UP), Vector3.UP) # local X runs along the wall
	var slab := MeshInstance3D.new()
	slab.mesh = _mesh(&"box", _unshaded(Color(1.0, 0.45, 0.1, 0.35), true))
	slab.scale = Vector3(length, 1.6, 0.25)
	slab.position.y = 0.8
	slab.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(slab)
	var qmesh: Mesh = _mesh(&"quad", _unshaded(Color(1.0, 0.6, 0.15, 0.8)))
	for i: int in 3:
		var p := CPUParticles3D.new()
		p.mesh = qmesh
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
	_track(&"wall", root, CAP_LONG)
	_free_after(tree, root, seconds)


## Tide Slick: a flat translucent blue disc on the floor for `seconds`.
static func puddle(tree: SceneTree, at: Vector3, diameter: float, seconds: float) -> void:
	var m := MeshInstance3D.new()
	m.mesh = _mesh(&"cyl", _unshaded(Color(0.25, 0.55, 1.0, 0.45), true))
	m.scale = Vector3(diameter, 0.04, diameter)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_root(tree).add_child(m)
	m.global_position = Vector3(at.x, at.y + 0.03, at.z)
	_track(&"puddle", m, CAP_LONG)
	_free_after(tree, m, seconds)


## Expanding ring + flash for Flare / Slam.
static func burst(tree: SceneTree, at: Vector3, radius: float, color: Color) -> void:
	var m := MeshInstance3D.new()
	m.mesh = _mesh(&"sphere", _unshaded(Color(color.r, color.g, color.b, 0.3), true))
	m.scale = Vector3.ONE * (radius * 2.0)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_root(tree).add_child(m)
	m.global_position = at
	_track(&"burst", m, CAP_SHORT)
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
