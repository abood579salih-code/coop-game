class_name PhaseVFX
extends PowerVFX
## Phase: the player goes ghostly. A flickering fresnel shell with scanlines plus drifting wisps.
## set_active(true/false) for the whole phase duration (fades in/out over 0.2 s).
## play(color) for the "whoosh" when phasing starts or when passing through a wall.
## Tip for the behaviour: also lower the player mesh alpha or hide it; this effect only adds the shell.

@export var shell_radius: float = 0.55
@export var shell_height: float = 1.9

var _shell: MeshInstance3D
var _mat: ShaderMaterial
var _wisps: GPUParticles3D
var _strength: float = 0.0
var _tween: Tween


func _ready() -> void:
	lifetime = 0.6
	var cap: CapsuleMesh = CapsuleMesh.new()
	cap.radius = shell_radius
	cap.height = shell_height
	cap.radial_segments = 16
	cap.rings = 6
	_shell = MeshInstance3D.new()
	_shell.mesh = cap
	_shell.position.y = shell_height * 0.5
	_shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mat = ShaderMaterial.new()
	_mat.shader = preload("res://vfx/shaders/phase.gdshader")
	_mat.set_shader_parameter("strength", 0.0)
	_shell.material_override = _mat
	_shell.visible = false
	add_child(_shell)

	var pm: ParticleProcessMaterial = ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(shell_radius, shell_height * 0.4, shell_radius)
	pm.direction = Vector3.UP
	pm.spread = 15.0
	pm.initial_velocity_min = 0.3
	pm.initial_velocity_max = 0.7
	pm.gravity = Vector3.ZERO
	pm.turbulence_enabled = false
	pm.scale_min = 0.5
	pm.scale_max = 1.0
	pm.color_ramp = fade_ramp(Color(1, 1, 1, 0.9))
	_wisps = make_particles(16, 1.0, pm, 0.16, spark_material(true))
	_wisps.position.y = shell_height * 0.5
	_wisps.local_coords = false
	add_child(_wisps)


func _on_active_changed(on: bool) -> void:
	_mat.set_shader_parameter("tint", tint)
	_wisps.process_material.color = tint
	_wisps.emitting = on
	if _tween:
		_tween.kill()
	_shell.visible = true
	_tween = create_tween()
	_tween.tween_method(_set_strength, _strength, 1.0 if on else 0.0, 0.2)
	if not on:
		_tween.tween_callback(func() -> void: _shell.visible = false)


func _set_strength(v: float) -> void:
	_strength = v
	_mat.set_shader_parameter("strength", v)


func _on_play() -> void:
	var pm: ParticleProcessMaterial = ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.4
	pm.direction = Vector3.UP
	pm.spread = 180.0
	pm.flatness = 0.5
	pm.initial_velocity_min = 2.5
	pm.initial_velocity_max = 4.0
	pm.damping_min = 6.0
	pm.damping_max = 8.0
	pm.gravity = Vector3.ZERO
	pm.color = tint
	pm.color_ramp = fade_ramp(Color(1, 1, 1, 1))
	burst(24, 0.45, pm, 0.14, true, Vector3(0, 1.0, 0))
	burst_ring(2.4, 0.4, tint, 18.0, 1.0)


func play(color: Color = Color(0, 0, 0, 0)) -> void:
	# Phase's whoosh happens while the shell is up, so don't free the node. Bursts clean themselves.
	if color.a > 0.0:
		tint = color
	_on_play()
