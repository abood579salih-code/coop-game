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
	pm.spread = 2.0
	pm.initial_velocity_min = 20.0
	pm.initial_velocity_max = 26.0
	pm.gravity = Vector3(0, -4, 0)
	process_material = pm
	var q: QuadMesh = QuadMesh.new()
	q.size = Vector2(0.012, 0.55)
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_color = Color(0.62, 0.72, 0.95, 0.22)
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	m.disable_receive_shadows = true
	m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA # no giant streaks right at the lens
	m.distance_fade_min_distance = 2.5
	m.distance_fade_max_distance = 6.0
	q.material = m
	draw_pass_1 = q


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
	emitting = enabled_by_preset and not inside
	visible = emitting
	global_position = Vector3(p.x, p.y + 11.0, p.z)
