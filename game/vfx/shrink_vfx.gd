class_name ShrinkVFX
extends PowerVFX
## Shrink: sparkles get sucked into the player, a dashed ring closes in, then a little "pop".
## play(color) on activate AND on deactivate (it reads as "size change" both ways).
## set_active(true) while small: a faint sparkle trail so tiny players stay visible.

var _trail: GPUParticles3D


func _ready() -> void:
	lifetime = 0.9
	var pm: ParticleProcessMaterial = ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.25
	pm.direction = Vector3.UP
	pm.spread = 180.0
	pm.initial_velocity_min = 0.1
	pm.initial_velocity_max = 0.3
	pm.gravity = Vector3(0, -0.3, 0)
	pm.scale_min = 0.5
	pm.scale_max = 1.0
	pm.color_ramp = fade_ramp(Color(1, 1, 1, 1))
	_trail = make_particles(12, 0.7, pm, 0.1, spark_material(true))
	_trail.position.y = 0.2
	_trail.local_coords = false
	add_child(_trail)


func _on_play() -> void:
	_trail.process_material.color = tint
	# 1) sparks on a sphere shell pulled hard into the centre
	var pm: ParticleProcessMaterial = ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE_SURFACE
	pm.emission_sphere_radius = 1.1
	pm.radial_accel_min = -14.0
	pm.radial_accel_max = -10.0
	pm.gravity = Vector3.ZERO
	pm.scale_min = 0.6
	pm.scale_max = 1.2
	pm.color = tint
	pm.color_ramp = fade_ramp(Color(1, 1, 1, 1), Color(1, 1, 1, 0.2))
	burst(36, 0.4, pm, 0.12, true, Vector3(0, 0.9, 0))
	# 2) dashed ring closing in
	_closing_ring()
	# 3) pop puff at the end
	get_tree().create_timer(0.38, false).timeout.connect(_pop)


func _closing_ring() -> void:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(2.6, 2.6)
	mi.mesh = plane
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = preload("res://vfx/shaders/ring.gdshader")
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("segments", 10.0)
	mi.material_override = m
	mi.position.y = 0.05
	add_child(mi)
	var tw: Tween = create_tween()
	# ring shader fades as progress grows, so drive scale instead and keep progress near the rim
	m.set_shader_parameter("progress", 0.85)
	tw.tween_property(mi, "scale", Vector3(0.05, 1, 0.05), 0.38).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_BACK)
	tw.tween_callback(mi.queue_free)


func _pop() -> void:
	if not is_inside_tree():
		return
	var pm: ParticleProcessMaterial = ParticleProcessMaterial.new()
	pm.direction = Vector3.UP
	pm.spread = 180.0
	pm.initial_velocity_min = 1.0
	pm.initial_velocity_max = 2.0
	pm.damping_min = 4.0
	pm.damping_max = 6.0
	pm.gravity = Vector3.ZERO
	pm.scale_min = 0.6
	pm.scale_max = 1.0
	pm.color = Color(1, 1, 1, 1)
	pm.color_ramp = fade_ramp(Color(1, 1, 1, 1))
	burst(8, 0.35, pm, 0.25, false, Vector3(0, 0.4, 0))


func _on_active_changed(on: bool) -> void:
	_trail.process_material.color = tint
	_trail.emitting = on
