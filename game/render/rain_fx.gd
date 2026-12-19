class_name RainFX
extends Node3D
## Layered rain, only while the camera is outdoors (outside every `interior` box). All GPU particles, no shadows:
##  - FAR: many faint, short streaks over a wide box (the sheet of rain you see across the street).
##  - NEAR: fewer, longer, brighter streaks near the lens. Vertex-lit, so lamps and headlights light them (rain "catches" the light).
##  Streaks stretch along their fall direction (align-y billboards) with random length and opacity per drop.
##  - RIPPLES: expanding rings on the ground around the camera (puddle impacts).
## Built by LightingRig.add_rain(); `enabled_by_preset` is switched by the graphics preset.

var interior: Array[AABB] = []
var enabled_by_preset: bool = true
var ground_y: float = 0.03

var _far: GPUParticles3D
var _near: GPUParticles3D
var _ripples: GPUParticles3D

const RIPPLE_SHADER: String = """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;
varying float life;
void vertex() { life = INSTANCE_CUSTOM.y; }
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float ring = 1.0 - smoothstep(0.0, 0.16, abs(r - life));
	ALBEDO = vec3(0.72, 0.82, 1.0);
	ALPHA = ring * (1.0 - life) * 0.4 * step(r, 1.0);
}
"""


func _init() -> void:
	name = "RainFX"
	_far = _streaks("RainFar", 2400, 0.95, Vector3(26, 0.2, 26), Vector2(0.010, 0.62), 0.45, 1.5,
			Color(0.62, 0.72, 0.95, 0.16), Color(0.75, 0.85, 1.0, 0.45), false, 21.0, 27.0)
	_near = _streaks("RainNear", 450, 0.9, Vector3(9, 0.2, 9), Vector2(0.016, 0.9), 0.6, 1.7,
			Color(0.75, 0.82, 1.0, 0.18), Color(0.85, 0.90, 1.0, 0.42), true, 22.0, 28.0)
	_ripples = _ripple_emitter()
	add_child(_far)
	add_child(_near)
	add_child(_ripples)


func _streaks(nm: String, count: int, life: float, extents: Vector3, size: Vector2, smin: float, smax: float,
		c0: Color, c1: Color, lit: bool, vmin: float, vmax: float) -> GPUParticles3D:
	var g: GPUParticles3D = GPUParticles3D.new()
	g.name = nm
	g.amount = count
	g.lifetime = life
	g.preprocess = 1.0
	g.local_coords = false
	g.fixed_fps = 45 # cap simulation cost; streaks are fast enough that the step is not visible
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.visibility_aabb = AABB(-extents - Vector3(2, 14, 2), extents * 2.0 + Vector3(4, 28, 4))
	var pm: ParticleProcessMaterial = ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = extents
	pm.direction = Vector3(0.14, -1, 0.06) # wind lean; the streaks align to this
	pm.spread = 3.0
	pm.initial_velocity_min = vmin
	pm.initial_velocity_max = vmax
	pm.gravity = Vector3(0, -3, 0)
	pm.particle_flag_align_y = true
	pm.scale_min = smin
	pm.scale_max = smax
	# Random opacity per drop.
	var grad: Gradient = Gradient.new()
	grad.set_color(0, c0)
	grad.set_color(1, c1)
	var tex: GradientTexture1D = GradientTexture1D.new()
	tex.gradient = grad
	pm.color_initial_ramp = tex
	g.process_material = pm
	var q: QuadMesh = QuadMesh.new()
	q.size = size
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.disable_receive_shadows = true
	m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA # no giant streaks at the lens
	m.distance_fade_min_distance = 1.5
	m.distance_fade_max_distance = 4.0
	if lit:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
		m.albedo_color = Color(1, 1, 1)
		m.emission_enabled = true
		m.emission = Color(0.45, 0.52, 0.7)
		m.emission_energy_multiplier = 0.5
	else:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	q.material = m
	g.draw_pass_1 = q
	return g


func _ripple_emitter() -> GPUParticles3D:
	var g: GPUParticles3D = GPUParticles3D.new()
	g.name = "Ripples"
	g.amount = 260
	g.lifetime = 0.7
	g.preprocess = 1.0
	g.local_coords = false
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.visibility_aabb = AABB(Vector3(-16, -2, -16), Vector3(32, 4, 32))
	var pm: ParticleProcessMaterial = ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(14, 0.0, 14)
	pm.gravity = Vector3.ZERO
	pm.initial_velocity_min = 0.0
	pm.initial_velocity_max = 0.0
	pm.scale_min = 0.18
	pm.scale_max = 0.5
	g.process_material = pm
	var q: QuadMesh = QuadMesh.new()
	q.size = Vector2(1, 1)
	q.orientation = PlaneMesh.FACE_Y
	var sh: Shader = Shader.new()
	sh.code = RIPPLE_SHADER
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = sh
	q.material = m
	g.draw_pass_1 = q
	return g


func _process(_delta: float) -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return
	var p: Vector3 = cam.global_position
	var inside: bool = false
	for b: AABB in interior:
		if b.has_point(p):
			inside = true
			break
	var on: bool = enabled_by_preset and not inside
	_far.emitting = on
	_near.emitting = on
	_ripples.emitting = on
	visible = on
	# The streak boxes ride above the camera; ripples sit on the ground under it.
	_far.global_position = Vector3(p.x, p.y + 11.0, p.z)
	_near.global_position = Vector3(p.x, p.y + 8.0, p.z)
	_ripples.global_position = Vector3(p.x, ground_y, p.z)
