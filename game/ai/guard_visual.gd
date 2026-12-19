class_name GuardVisual
extends Node3D
## Interim rigged guard body: one of the crew GLBs, tinted to a uniform navy uniform, plus a procedural cap, badge and
## flashlight. Child of a GuardAgent (which keeps its labels, collision-free gameplay API and capsule fallback).
## Replace with GPT's guard models (gpt-tasks 011) by setting GuardManager.agent_scene, or by changing MODELS below.
## Plays idle when still and run (slowed) when moving; speed is read from how far the agent moved, no locomotion system.
const MODELS: Array[PackedScene] = [
	preload("res://assets/models/crew/professional.glb"),
	preload("res://assets/models/crew/menace.glb"),
]
const HEIGHT := 1.85
const HEAD_LIFT := [0.19, 0.26] ## crown height above the head joint per MODELS entry (menace's head sits lower)
const UNIFORM := Color(0.45, 0.5, 0.65)
const DESAT := 0.9
const RUN_SPEED := 4.0 ## m/s that plays the run clip at full speed
const MOVE_EPS := 0.25 ## m/s below this is standing
const LIGHT_RANGE := 8.0
## Desaturates the crew texture toward its luma, then multiplies by the uniform navy. Cheaper than a second pass.
const UNIFORM_SHADER := """
shader_type spatial;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 base_color : source_color = vec4(1.0);
uniform vec3 tint = vec3(0.45, 0.5, 0.65);
uniform float desat = 0.9;
uniform float rough = 0.7;
uniform vec3 uv_scale = vec3(1.0);
uniform vec3 uv_offset = vec3(0.0);
void fragment() {
	vec4 t = texture(albedo_tex, UV * uv_scale.xy + uv_offset.xy) * base_color;
	float l = dot(t.rgb, vec3(0.299, 0.587, 0.114));
	ALBEDO = mix(t.rgb, vec3(l), desat) * tint * 1.6;
	ROUGHNESS = rough;
	SPECULAR = 0.3;
}
"""

var model: Node3D
var _model_index := 0
var animator: AnimationPlayer
var skeleton: Skeleton3D
var flashlight: SpotLight3D
var _prev := Vector3.ZERO
var _have_prev := false
var _speed := 0.0
var _moving := false


## Builds the visual under `agent`; returns false (leaving nothing behind) if the model or rig is unusable.
static func attach(agent: Node3D) -> bool:
	var v := GuardVisual.new()
	agent.add_child(v)
	if v.setup(absi(String(agent.name).hash())):
		return true
	agent.remove_child(v)
	v.free()
	return false


func setup(seed_value: int) -> bool:
	name = "GuardVisual"
	_model_index = seed_value % MODELS.size()
	var scene: PackedScene = MODELS[_model_index]
	model = scene.instantiate() as Node3D if scene != null else null
	if model == null:
		return false
	animator = model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	var skeletons: Array[Node] = model.find_children("*", "Skeleton3D", true, false)
	if animator == null or skeletons.is_empty() or not animator.has_animation(&"idle"):
		model.free()
		model = null
		return false
	skeleton = skeletons[0] as Skeleton3D
	add_child(model)
	for clip: StringName in [&"idle", &"run", &"walk"]:
		if animator.has_animation(clip):
			animator.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	_fit_height()
	_tint(seed_value)
	_add_cap()
	_add_badge()
	_add_flashlight()
	CharacterQuality.apply(model, &"guard")
	animator.play(&"idle")
	animator.seek(float(seed_value % 100) / 100.0 * animator.get_animation(&"idle").length) # de-sync idles
	return true


func _process(delta: float) -> void:
	if animator == null or delta <= 0.0:
		return
	var p: Vector3 = global_position
	if _have_prev:
		var d: Vector3 = p - _prev
		d.y = 0.0
		_speed = lerpf(_speed, d.length() / delta, minf(1.0, 8.0 * delta))
	_prev = p
	_have_prev = true
	var want: bool = _speed > MOVE_EPS
	if want != _moving or animator.current_animation == &"":
		_moving = want
		var clip: StringName = _move_clip() if _moving else &"idle"
		animator.play(clip, 0.2)
	if _moving:
		animator.speed_scale = clampf(_speed / RUN_SPEED, 0.4, 1.2)
	else:
		animator.speed_scale = 1.0


## Head turn: no head-bone override here (the animation player owns the pose), so the model yaws by half the
## offset and the flashlight follows the full offset.
func set_look_offset(v: float) -> void:
	if model != null:
		model.rotation.y = v * 0.5
	if flashlight != null:
		flashlight.rotation.y = v


func _move_clip() -> StringName:
	return &"walk" if animator.has_animation(&"walk") else &"run"


## Scales the model so the whole mesh stands HEIGHT tall with its feet on the agent origin.
func _fit_height() -> void:
	var box := AABB()
	var first := true
	for n: Node in model.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		var b: AABB = (model.global_transform.affine_inverse() * mi.global_transform) * mi.get_aabb()
		box = b if first else box.merge(b)
		first = false
	if first or box.size.y < 0.01:
		return
	var s: float = HEIGHT / box.size.y
	model.scale = Vector3.ONE * s
	model.position.y = -box.position.y * s


func _tint(seed_value: int) -> void:
	var h: float = float(seed_value % 7) / 7.0 # per guard variation, stable across peers
	var tint := UNIFORM
	tint.h = fposmod(tint.h + (h - 0.5) * 0.04, 1.0)
	var k: float = 0.9 + 0.2 * float((seed_value / 7) % 5) / 4.0
	tint = Color(tint.r * k, tint.g * k, tint.b * k)
	var shader := Shader.new()
	shader.code = UNIFORM_SHADER
	for n: Node in model.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		for s: int in mi.mesh.get_surface_count():
			var src: Material = mi.get_surface_override_material(s)
			if src == null:
				src = mi.mesh.surface_get_material(s)
			var base := src as StandardMaterial3D
			if base == null:
				continue
			# A new per-surface material; the shared GLB material is read, never edited.
			var mat := ShaderMaterial.new()
			mat.shader = shader
			mat.set_shader_parameter(&"albedo_tex", base.albedo_texture)
			mat.set_shader_parameter(&"base_color", base.albedo_color)
			mat.set_shader_parameter(&"tint", Vector3(tint.r, tint.g, tint.b))
			mat.set_shader_parameter(&"uv_scale", base.uv1_scale) # the GLB importer bakes a UV scale into the material
			mat.set_shader_parameter(&"uv_offset", base.uv1_offset)
			mat.set_shader_parameter(&"desat", DESAT)
			mat.set_shader_parameter(&"rough", maxf(base.roughness, 0.7))
			mi.set_surface_override_material(s, mat)


## World-ish scale of skeleton space relative to the guard (model fit scale times any Armature scale).
func _skel_scale() -> float:
	return model.scale.y * (model.global_transform.affine_inverse() * skeleton.global_transform).basis.get_scale().y


func _find_bone(parts: Array[String]) -> int:
	for part: String in parts:
		for i: int in skeleton.get_bone_count():
			if skeleton.get_bone_name(i).to_lower().contains(part):
				return i
	return -1


## A node that rides a bone but is positioned in the skeleton's rest space (same trick as CrewVisual._mount).
func _mount(bone: int) -> Node3D:
	var attach := BoneAttachment3D.new()
	skeleton.add_child(attach)
	attach.bone_name = skeleton.get_bone_name(bone)
	var anchor := Node3D.new()
	attach.add_child(anchor)
	anchor.transform = skeleton.get_bone_global_rest(bone).affine_inverse()
	return anchor


func _mat(color: Color, metal: float = 0.0, rough: float = 0.7) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metal
	m.roughness = rough
	return m


func _add_cap() -> void:
	var bone: int = _find_bone(["head"])
	if bone < 0:
		return
	var anchor: Node3D = _mount(bone)
	var head: Vector3 = skeleton.get_bone_global_rest(bone).origin
	var skel_scale: float = _skel_scale()
	var inv: float = 1.0 / maxf(skel_scale, 0.001)
	var cap_color := Color(0.1, 0.12, 0.2)
	var crown := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.105 * inv
	cm.bottom_radius = 0.115 * inv
	cm.height = 0.1 * inv
	cm.radial_segments = 16
	cm.material = _mat(cap_color)
	crown.mesh = cm
	crown.position = Vector3(head.x, head.y + float(HEAD_LIFT[_model_index]) * inv, head.z) # head joint is at the jaw; crown sits on the skull
	crown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	anchor.add_child(crown)
	var brim := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 0.1 * inv
	bm.bottom_radius = 0.1 * inv
	bm.height = 0.012 * inv
	bm.radial_segments = 16
	bm.material = _mat(cap_color.darkened(0.2), 0.0, 0.4)
	brim.mesh = bm
	brim.scale = Vector3(1.0, 1.0, 1.0)
	brim.position = Vector3(0.0, -0.045 * inv, -0.09 * inv)
	brim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	crown.add_child(brim)
	var band := MeshInstance3D.new() # gold cap badge
	var qm := SphereMesh.new()
	qm.radius = 0.016 * inv
	qm.height = 0.032 * inv
	qm.material = _mat(Color(0.9, 0.72, 0.2), 0.8, 0.3)
	band.mesh = qm
	band.position = Vector3(0.0, 0.0, -0.11 * inv)
	band.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	crown.add_child(band)


func _add_badge() -> void:
	var bone: int = _find_bone(["chest", "spine"])
	if bone < 0:
		return
	var anchor: Node3D = _mount(bone)
	var rest: Vector3 = skeleton.get_bone_global_rest(bone).origin
	var inv: float = 1.0 / maxf(_skel_scale(), 0.001)
	var badge := MeshInstance3D.new()
	var m := SphereMesh.new()
	m.radius = 0.04 * inv
	m.height = 0.03 * inv
	m.material = _mat(Color(0.9, 0.72, 0.2), 0.8, 0.3)
	badge.mesh = m
	badge.position = rest + Vector3(0.1 * inv, 0.02 * inv, 0.15 * inv)
	badge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	anchor.add_child(badge)


func _add_flashlight() -> void:
	var bone: int = _find_bone(["righthand", "hand"])
	if bone >= 0:
		var anchor: Node3D = _mount(bone)
		var inv: float = 1.0 / maxf(_skel_scale(), 0.001)
		var body := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.032 * inv
		cm.bottom_radius = 0.025 * inv
		cm.height = 0.2 * inv
		cm.radial_segments = 8
		cm.material = _mat(Color(0.12, 0.12, 0.13), 0.6, 0.4)
		body.mesh = cm
		body.position = skeleton.get_bone_global_rest(bone).origin
		body.rotation.x = deg_to_rad(90.0)
		body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		anchor.add_child(body)
	# The beam stays on the agent (not the swinging hand) so it points where the vision cone points: local -Z.
	flashlight = SpotLight3D.new()
	flashlight.name = "Flashlight"
	flashlight.shadow_enabled = false
	flashlight.spot_range = LIGHT_RANGE
	flashlight.spot_angle = 32.0
	flashlight.light_energy = 1.2
	flashlight.light_color = Color(1.0, 0.95, 0.8)
	flashlight.position = Vector3(0.25, 1.2, -0.3)
	add_child(flashlight)
