class_name FusionBurstVFX
extends PowerVFX
## High-five fusion: a comic "POW" starburst in both players' colours, two-colour confetti
## and a shockwave. Spawn at the midpoint between the two players.
##     FusionBurstVFX.play_fusion(parent, midpoint, color_a, color_b)
##     FusionBurstVFX.play_fail(parent, midpoint)   # unknown combo: grey puff + dizzy stars

const SCENE_PATH: String = "res://vfx/fusion_burst_vfx.tscn"

var color_b: Color = Color("3a86ff")
var _fail: bool = false


static func play_fusion(parent: Node, at: Vector3, a: Color, b: Color) -> FusionBurstVFX:
	var fx: FusionBurstVFX = PowerVFX.spawn(load(SCENE_PATH), parent, at) as FusionBurstVFX
	fx.color_b = b
	fx.play(a)
	return fx


static func play_fail(parent: Node, at: Vector3) -> FusionBurstVFX:
	var fx: FusionBurstVFX = PowerVFX.spawn(load(SCENE_PATH), parent, at) as FusionBurstVFX
	fx._fail = true
	fx.play(Color("8d99ae"))
	return fx


func _ready() -> void:
	lifetime = 1.3


func _on_play() -> void:
	if _fail:
		_play_fail()
		return
	_starburst()
	burst_ring(5.0, 0.7, tint)
	burst_ring(3.5, 0.55, color_b, 16.0)
	var pm: ParticleProcessMaterial = ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.3
	pm.direction = Vector3.UP
	pm.spread = 75.0
	pm.initial_velocity_min = 4.0
	pm.initial_velocity_max = 7.0
	pm.damping_min = 1.5
	pm.damping_max = 2.5
	pm.gravity = Vector3(0, -6, 0)
	pm.scale_min = 0.5
	pm.scale_max = 1.0
	var g: Gradient = Gradient.new()
	g.set_color(0, tint)
	g.set_color(1, color_b)
	g.add_point(0.66, Color(1, 1, 1, 1))
	g.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	var gt: GradientTexture1D = GradientTexture1D.new()
	gt.gradient = g
	pm.color_initial_ramp = gt
	burst(56, 1.2, pm, 0.12, false, Vector3(0, 1.4, 0))
	# bright additive flash core
	var pm2: ParticleProcessMaterial = ParticleProcessMaterial.new()
	pm2.direction = Vector3.UP
	pm2.spread = 180.0
	pm2.initial_velocity_min = 5.0
	pm2.initial_velocity_max = 8.0
	pm2.damping_min = 14.0
	pm2.damping_max = 18.0
	pm2.gravity = Vector3.ZERO
	pm2.color = Color(1, 1, 0.85, 1)
	pm2.color_ramp = fade_ramp(Color(1, 1, 1, 1))
	burst(24, 0.4, pm2, 0.18, true, Vector3(0, 1.4, 0))


func _starburst() -> void:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(2.6, 2.6)
	mi.mesh = quad
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-2, -2, -2), Vector3(4, 4, 4))
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = preload("res://vfx/shaders/starburst.gdshader")
	m.set_shader_parameter("color_a", tint)
	m.set_shader_parameter("color_b", color_b)
	mi.material_override = m
	mi.position.y = 1.5
	add_child(mi)
	var tw: Tween = create_tween()
	tw.tween_method(func(v: float) -> void: m.set_shader_parameter("progress", v), 0.0, 1.0, 0.9)
	tw.tween_callback(mi.queue_free)


func _play_fail() -> void:
	burst_ring(1.6, 0.4, Color(1, 1, 1, 0.5), 10.0)
	var pm: ParticleProcessMaterial = ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	pm.emission_ring_axis = Vector3.UP
	pm.emission_ring_radius = 0.5
	pm.emission_ring_inner_radius = 0.4
	pm.emission_ring_height = 0.0
	pm.direction = Vector3.UP
	pm.spread = 20.0
	pm.initial_velocity_min = 0.5
	pm.initial_velocity_max = 1.0
	pm.gravity = Vector3.ZERO
	pm.orbit_velocity_min = 0.8
	pm.orbit_velocity_max = 1.0
	pm.color = Color("ffd23f")
	pm.color_ramp = fade_ramp(Color(1, 1, 1, 1))
	burst(6, 1.1, pm, 0.2, true, Vector3(0, 1.6, 0))
	var pm2: ParticleProcessMaterial = ParticleProcessMaterial.new()
	pm2.direction = Vector3(1, 0.2, 0)
	pm2.spread = 180.0
	pm2.flatness = 0.8
	pm2.initial_velocity_min = 1.5
	pm2.initial_velocity_max = 2.5
	pm2.damping_min = 3.0
	pm2.damping_max = 4.0
	pm2.gravity = Vector3.ZERO
	pm2.color = Color("b8b8c0")
	burst(10, 0.6, pm2, 0.35, false, Vector3(0, 0.2, 0))
