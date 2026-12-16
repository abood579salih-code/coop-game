class_name GrowVFX
extends PowerVFX
## Grow: ground-shaking shockwave, a fan of dust puffs and a few rocks kicked up.
## play(color) on activate. stomp() for each footstep while giant (small dust + ring).
## set_active(true) makes stomp() fire automatically every `stomp_interval` seconds
## (use it if the behaviour has no footstep event).

@export var stomp_interval: float = 0.45

var _stomp_timer: Timer


func _ready() -> void:
	lifetime = 1.4
	_stomp_timer = Timer.new()
	_stomp_timer.wait_time = stomp_interval
	_stomp_timer.timeout.connect(stomp)
	add_child(_stomp_timer)


func _on_play() -> void:
	# Shockwave must still be clearly on screen ~0.35 s after play: big, thick, bright, holds before it fades (about 0.65 s).
	burst_ring(6.5, 0.65, tint.lerp(Color.WHITE, 0.1), 0.0, 0.06, 0.3, 0.7, 2.3, Tween.TRANS_QUAD)
	burst_ring(4.0, 0.55, tint, 14.0, 0.08, 0.2, 0.6, 1.5, Tween.TRANS_QUAD)
	_dust(22, 4.5, 1.1)
	# rocks: small dark blobs with gravity
	var pm: ParticleProcessMaterial = ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	pm.emission_ring_axis = Vector3.UP
	pm.emission_ring_radius = 0.8
	pm.emission_ring_inner_radius = 0.4
	pm.emission_ring_height = 0.0
	pm.direction = Vector3.UP
	pm.spread = 25.0
	pm.initial_velocity_min = 4.5
	pm.initial_velocity_max = 7.0
	pm.gravity = Vector3(0, -14, 0)
	pm.scale_min = 0.5
	pm.scale_max = 1.0
	pm.color = Color("2b2d42")
	burst(8, 0.9, pm, 0.3, false, Vector3(0, 0.1, 0))


## One footstep while giant. Cheap: 8 particles + one ring.
func stomp() -> void:
	burst_ring(1.8, 0.35, Color(1, 1, 1, 0.6), 0.0, 0.05, 0.12, 0.0, 1.2)
	var d: GPUParticles3D = _dust(8, 2.0, 0.4)
	get_tree().create_timer(1.2, false).timeout.connect(func() -> void: # stomp() can run for as long as the giant walks
		if is_instance_valid(d):
			d.queue_free())


func _dust(amount: int, speed: float, size: float) -> GPUParticles3D:
	var pm: ParticleProcessMaterial = ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	pm.emission_ring_axis = Vector3.UP
	pm.emission_ring_radius = 0.6
	pm.emission_ring_inner_radius = 0.5
	pm.emission_ring_height = 0.0
	pm.direction = Vector3(1, 0.15, 0)
	pm.spread = 180.0
	pm.flatness = 0.85
	pm.initial_velocity_min = speed * 0.6
	pm.initial_velocity_max = speed
	pm.damping_min = speed * 1.2
	pm.damping_max = speed * 1.6
	pm.gravity = Vector3(0, 0.4, 0)
	pm.scale_min = 0.6
	pm.scale_max = 1.3
	var sc: Curve = Curve.new()
	sc.add_point(Vector2(0, 0.4))
	sc.add_point(Vector2(0.3, 1.0))
	sc.add_point(Vector2(1, 0.0))
	var sct: CurveTexture = CurveTexture.new()
	sct.curve = sc
	pm.scale_curve = sct
	pm.color = Color("d9cbb0")
	return burst(amount, 0.8, pm, size, false, Vector3(0, 0.15, 0))


func _on_active_changed(on: bool) -> void:
	if on:
		_stomp_timer.wait_time = stomp_interval
		_stomp_timer.start()
	else:
		_stomp_timer.stop()
