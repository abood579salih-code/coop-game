class_name RainFX
extends GPUParticles3D
## Light drizzle: thin additive streaks that follow the camera, only while it is outdoors (outside every `interior` box).
## GPU particles, one draw call, no lights, no shadows. Built by LightingRig.add_rain(); visible only on presets with rain.

var interior: Array[AABB] = []
var enabled_by_preset: bool = true


func _init() -> void:
	name = "RainFX"
	amount = 1600
	lifetime = 0.9
	preprocess = 1.0
	local_coords = false
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visibility_aabb = AABB(Vector3(-20, -14, -20), Vector3(40, 28, 40))
	var pm: ParticleProcessMaterial = ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(15, 0.2, 15)
	pm.direction = Vector3(0.08, -1, 0.04)
	pm.spread = 2.5
	pm.initial_velocity_min = 19.0
	pm.initial_velocity_max = 27.0
	pm.gravity = Vector3(0, -4, 0)
	pm.scale_min = 0.55 # varied streak lengths (the quad is 1 m tall)
	pm.scale_max = 1.55
	process_material = pm
	var q: QuadMesh = QuadMesh.new()
	q.size = Vector2(0.035, 0.9)
	var sm: ShaderMaterial = ShaderMaterial.new()
	sm.shader = _streak_shader()
	q.material = sm
	draw_pass_1 = q
	_splash = _make_splashes()
	add_child(_splash)


static var _streak_sh: Shader
static var _splash_sh: Shader
var _splash: GPUParticles3D
var _ground_t: float = 0.0
var _ground_y: float = 0.0
var _ground_ok: bool = false


## Tapered streak: thin at the tail, brighter and wider at the head, soft edges, length varies with the particle scale,
## faded near the lens and with distance (far drops melt into the mist instead of popping).
static func _streak_shader() -> Shader:
	if _streak_sh == null:
		_streak_sh = Shader.new()
		_streak_sh.code = """shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled;
uniform vec4 tint : source_color = vec4(0.66, 0.76, 1.0, 1.0);
uniform float strength = 0.5;
varying float v_len;
void vertex() {
	v_len = length(MODEL_MATRIX[1].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], MODEL_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}
void fragment() {
	float y = UV.y; // 0 tail (top) .. 1 head (bottom)
	float x = abs(UV.x * 2.0 - 1.0);
	float w = mix(0.2, 1.0, y);
	float body = smoothstep(w, w * 0.25, x);
	float along = pow(y, 1.7) * (1.0 - smoothstep(0.92, 1.0, y));
	float d = -VERTEX.z;
	float dist = smoothstep(1.2, 3.5, d) * (1.0 - smoothstep(14.0, 30.0, d));
	float vary = clamp(0.45 + 0.55 * (v_len - 0.5), 0.25, 1.1);
	ALBEDO = tint.rgb;
	ALPHA = body * along * dist * vary * strength;
}
"""
	return _streak_sh


static func _splash_shader() -> Shader:
	if _splash_sh == null:
		_splash_sh = Shader.new()
		_splash_sh.code = """shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled;
uniform vec4 tint : source_color = vec4(0.7, 0.8, 1.0, 1.0);
varying float v_age;
void vertex() { v_age = COLOR.a; }
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float ring = smoothstep(0.62, 0.8, r) * (1.0 - smoothstep(0.8, 0.95, r));
	float dist = 1.0 - smoothstep(6.0, 14.0, -VERTEX.z);
	ALBEDO = tint.rgb;
	ALPHA = ring * v_age * v_age * dist * 0.3;
}
"""
	return _splash_sh


## Ripple rings on the ground round the player: expanding, fading quads on one draw call.
func _make_splashes() -> GPUParticles3D:
	var g: GPUParticles3D = GPUParticles3D.new()
	g.name = "RainSplashes"
	g.top_level = true
	g.amount = 240
	g.lifetime = 0.45
	g.preprocess = 0.5
	g.local_coords = false
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.visibility_aabb = AABB(Vector3(-14, -1, -14), Vector3(28, 3, 28))
	var pm: ParticleProcessMaterial = ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(10, 0.0, 10)
	pm.gravity = Vector3.ZERO
	pm.initial_velocity_min = 0.0
	pm.initial_velocity_max = 0.0
	pm.scale_min = 0.5
	pm.scale_max = 1.2
	var cur: Curve = Curve.new()
	cur.add_point(Vector2(0, 0.18))
	cur.add_point(Vector2(1, 1.0))
	var ct: CurveTexture = CurveTexture.new()
	ct.curve = cur
	pm.scale_curve = ct
	var gr: Gradient = Gradient.new()
	gr.set_color(0, Color(1, 1, 1, 1.0))
	gr.set_color(1, Color(1, 1, 1, 0.0))
	var gt: GradientTexture1D = GradientTexture1D.new()
	gt.gradient = gr
	pm.color_ramp = gt
	g.process_material = pm
	var qm: QuadMesh = QuadMesh.new()
	qm.size = Vector2(0.3, 0.3)
	qm.orientation = PlaneMesh.FACE_Y
	var sm: ShaderMaterial = ShaderMaterial.new()
	sm.shader = _splash_shader()
	qm.material = sm
	g.draw_pass_1 = qm
	return g


func _process(delta: float) -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return
	var p: Vector3 = cam.global_position
	var inside: bool = false
	for b: AABB in interior:
		if b.has_point(p):
			inside = true
			break
	emitting = enabled_by_preset and not inside
	visible = emitting
	global_position = Vector3(p.x, p.y + 11.0, p.z)
	_update_splashes(p, delta)


func _update_splashes(p: Vector3, delta: float) -> void:
	_ground_t -= delta
	if _ground_t <= 0.0:
		_ground_t = 0.2
		var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
		var qy: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.3, 0), p + Vector3(0, -40.0, 0))
		var hit: Dictionary = space.intersect_ray(qy)
		_ground_ok = not hit.is_empty()
		if _ground_ok:
			_ground_y = (hit["position"] as Vector3).y + 0.02
	_splash.emitting = emitting and _ground_ok
	_splash.visible = _splash.emitting
	_splash.global_position = Vector3(p.x, _ground_y, p.z)
