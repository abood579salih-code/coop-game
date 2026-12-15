class_name StretchVFX
extends PowerVFX
## Stretch: a rubbery arm from the player to a reach point.
## set_active(true) shows the arm; call set_endpoints(from, to) every frame while active (world space).
## play(color) at the moment of release/snap: the arm wobbles, speed lines and a "boing" ring at the hand.
## The effect node itself can sit anywhere (e.g. as a child of the player).

var _arm: MeshInstance3D
var _mat: ShaderMaterial
var _hand: Vector3 = Vector3.ZERO
var _wobble: float = 0.0


func _ready() -> void:
	lifetime = 0.8
	var cyl: CylinderMesh = CylinderMesh.new()
	cyl.top_radius = 0.13
	cyl.bottom_radius = 0.13
	cyl.height = 1.0
	cyl.radial_segments = 8
	cyl.rings = 12
	_arm = MeshInstance3D.new()
	# rotate the cylinder so it runs from 0 to -Z (1 m), then scale z to length
	var am: ArrayMesh = ArrayMesh.new()
	var arrays: Array = cyl.get_mesh_arrays()
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var norms: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	for i: int in verts.size():
		var v: Vector3 = verts[i]
		verts[i] = Vector3(v.x, v.z, -(v.y + 0.5))
		var n: Vector3 = norms[i]
		norms[i] = Vector3(n.x, n.z, -n.y)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TANGENT] = null
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_arm.mesh = am
	_arm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mat = ShaderMaterial.new()
	_mat.shader = preload("res://vfx/shaders/rubber.gdshader")
	_arm.material_override = _mat
	_arm.top_level = true
	_arm.visible = false
	add_child(_arm)
	set_process(false)


func set_endpoints(from: Vector3, to: Vector3) -> void:
	_hand = to
	var d: Vector3 = to - from
	var length: float = maxf(d.length(), 0.01)
	var basis_z: Vector3 = -d / length
	var up: Vector3 = Vector3.UP if absf(basis_z.y) < 0.95 else Vector3.RIGHT
	var b: Basis = Basis.looking_at(-basis_z, up)
	_arm.global_transform = Transform3D(Basis(b.x, b.y, b.z * length), from)


func _on_active_changed(on: bool) -> void:
	_mat.set_shader_parameter("tint", tint)
	_arm.visible = on
	set_process(on or _wobble > 0.0)


func play(color: Color = Color(0, 0, 0, 0)) -> void:
	# Stretch's snap is used mid-life, so it must not free the arm node. Override base.
	if color.a > 0.0:
		tint = color
	_on_play()


func _on_play() -> void:
	_mat.set_shader_parameter("tint", tint)
	_wobble = 1.0
	set_process(true)
	var at: Vector3 = to_local(_hand)
	var pm: ParticleProcessMaterial = ParticleProcessMaterial.new()
	pm.direction = Vector3.UP
	pm.spread = 180.0
	pm.flatness = 0.6
	pm.initial_velocity_min = 3.0
	pm.initial_velocity_max = 4.5
	pm.damping_min = 8.0
	pm.damping_max = 10.0
	pm.gravity = Vector3.ZERO
	pm.scale_min = 0.6
	pm.scale_max = 1.0
	pm.color = Color(1, 1, 1, 1)
	pm.color_ramp = fade_ramp(Color(1, 1, 1, 1))
	var p: GPUParticles3D = burst(14, 0.3, pm, 0.1, true, at)
	get_tree().create_timer(0.6, false).timeout.connect(p.queue_free)
	var ring_holder: Node3D = Node3D.new()
	add_child(ring_holder)
	ring_holder.position = at
	ring_holder.rotation.x = PI * 0.5
	var mi: MeshInstance3D = MeshInstance3D.new()
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(1.2, 1.2)
	mi.mesh = plane
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = preload("res://vfx/shaders/ring.gdshader")
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("segments", 8.0)
	mi.material_override = m
	ring_holder.add_child(mi)
	var tw: Tween = create_tween()
	tw.tween_method(func(v: float) -> void: m.set_shader_parameter("progress", v), 0.0, 1.0, 0.3)
	tw.tween_callback(ring_holder.queue_free)


func _process(delta: float) -> void:
	_wobble = maxf(_wobble - delta * 1.6, 0.0)
	_mat.set_shader_parameter("wobble", _wobble)
	if _wobble <= 0.0 and not _active:
		set_process(false)
