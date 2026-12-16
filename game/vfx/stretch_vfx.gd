class_name StretchVFX
extends PowerVFX
## Stretch: a rubbery arm from the player to a reach point.
## set_active(true) shows the arm; call set_endpoints(from, to) every frame while active (world space).
## play(color) at the moment of release/snap: the arm wobbles, speed lines and a "boing" ring at the hand.
## The effect node itself can sit anywhere (e.g. as a child of the player).

const ARM_RADIUS: float = 0.26 ## was 0.13: reads at 8-10 m
const HAND_RADIUS: float = 0.42
const BOING_SIZE: float = 3.2 ## boing ring plane size in metres (was 1.2)

var _arm: MeshInstance3D
var _hand_mi: MeshInstance3D
var _hand_mat: ShaderMaterial
var _mat: ShaderMaterial
var _hand: Vector3 = Vector3.ZERO
var _wobble: float = 0.0


func _ready() -> void:
	lifetime = 0.9
	var cyl: CylinderMesh = CylinderMesh.new()
	cyl.top_radius = ARM_RADIUS
	cyl.bottom_radius = ARM_RADIUS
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
	# fat rubber glove at the end of the arm
	var sph: SphereMesh = SphereMesh.new()
	sph.radius = HAND_RADIUS
	sph.height = HAND_RADIUS * 2.0
	sph.radial_segments = 16
	sph.rings = 8
	_hand_mi = MeshInstance3D.new()
	_hand_mi.mesh = sph
	_hand_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_hand_mat = ShaderMaterial.new()
	_hand_mat.shader = _mat.shader
	_hand_mat.set_shader_parameter("limb", 0.0)
	_hand_mi.material_override = _hand_mat
	_hand_mi.top_level = true
	_hand_mi.visible = false
	add_child(_hand_mi)
	set_process(false)


func set_endpoints(from: Vector3, to: Vector3) -> void:
	_hand = to
	_hand_mi.global_position = to
	var d: Vector3 = to - from
	var length: float = maxf(d.length(), 0.01)
	var basis_z: Vector3 = -d / length
	var up: Vector3 = Vector3.UP if absf(basis_z.y) < 0.95 else Vector3.RIGHT
	var b: Basis = Basis.looking_at(-basis_z, up)
	_arm.global_transform = Transform3D(Basis(b.x, b.y, b.z * length), from)


func _on_active_changed(on: bool) -> void:
	_mat.set_shader_parameter("tint", tint)
	_hand_mat.set_shader_parameter("tint", tint)
	_arm.visible = on
	_hand_mi.visible = on
	set_process(on or _wobble > 0.0)


func play(color: Color = Color(0, 0, 0, 0)) -> void:
	# Stretch's snap is used mid-life, so it must not free the arm node. Override base.
	if color.a > 0.0:
		tint = color
	_on_play()


func _on_play() -> void:
	_mat.set_shader_parameter("tint", tint)
	_hand_mat.set_shader_parameter("tint", tint)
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
	var p: GPUParticles3D = burst(14, 0.4, pm, 0.2, true, at)
	get_tree().create_timer(0.6, false).timeout.connect(p.queue_free)
	# boing rings: three crossed planes so one always faces the camera, whatever the angle
	var tw: Tween = create_tween().set_parallel(true)
	for rot: Vector3 in [Vector3(PI * 0.5, 0, 0), Vector3(0, 0, PI * 0.5), Vector3.ZERO]:
		var ring_holder: Node3D = Node3D.new()
		add_child(ring_holder)
		ring_holder.position = at
		ring_holder.rotation = rot
		var mi: MeshInstance3D = MeshInstance3D.new()
		var plane: PlaneMesh = PlaneMesh.new()
		plane.size = Vector2(BOING_SIZE, BOING_SIZE)
		mi.mesh = plane
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var m: ShaderMaterial = ShaderMaterial.new()
		m.shader = preload("res://vfx/shaders/ring.gdshader")
		m.set_shader_parameter("tint", tint.lerp(Color.WHITE, 0.35))
		m.set_shader_parameter("segments", 8.0)
		m.set_shader_parameter("thickness", 0.28)
		m.set_shader_parameter("fade_start", 0.8) # holds most of its 0.7 s life, still bright half a second after the snap
		m.set_shader_parameter("gain", 3.0)
		mi.material_override = m
		ring_holder.add_child(mi)
		tw.tween_method(func(v: float) -> void: m.set_shader_parameter("progress", v), 0.0, 1.0, 0.7)
		tw.tween_callback(ring_holder.queue_free).set_delay(0.7)


func _process(delta: float) -> void:
	_wobble = maxf(_wobble - delta * 1.6, 0.0)
	_mat.set_shader_parameter("wobble", _wobble)
	_hand_mi.scale = Vector3.ONE * (1.0 + 0.35 * _wobble * absf(sin(_wobble * 18.0))) # hand squishes on the snap
	if _wobble <= 0.0 and not _active:
		set_process(false)
