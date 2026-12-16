class_name CharacterQuality
extends RefCounted
## Cheap, safe visual polish for character models (crew, Big Guy, future guards). Call once after the model is in the
## tree and after PlayerReadability.apply. Never touches skeletons, animation, albedo textures or the GLB files.
##   CharacterQuality.apply(model, &"crew")   roles: &"crew", &"guard", &"boss" (boss skips distance culling)
## What it does per MeshInstance3D: body shadows on, no baked GI contribution, distance cull with a fade (crew and
## guards), LOD bias 1.0, and on StandardMaterial3D surfaces a de-plastic pass (roughness floor, lower specular, a
## little rim and backlight). Materials are duplicated per surface before any edit; the albedo texture is never changed.
## See docs/CHARACTER_PIPELINE.md.

const CULL_ROLES: Array[StringName] = [&"crew", &"guard"]
const CULL_RANGE := 60.0
const CULL_MARGIN := 5.0
const ROUGHNESS_FLOOR := 0.55
const SPECULAR := 0.35
const RIM := 0.25
const RIM_TINT := 0.5
const BACKLIGHT := Color(0.18, 0.14, 0.12)


static func apply(model: Node3D, role: StringName = &"crew") -> void:
	if model == null:
		return
	var nodes: Array[Node] = model.find_children("*", "MeshInstance3D", true, false)
	if model is MeshInstance3D:
		nodes.append(model)
	for n: Node in nodes:
		var mi: MeshInstance3D = n as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		mi.lod_bias = 1.0
		if role in CULL_ROLES:
			mi.visibility_range_end = CULL_RANGE
			mi.visibility_range_end_margin = CULL_MARGIN
			mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		if mi.mesh == null or mi.has_meta("no_quality"):
			continue
		for s: int in mi.mesh.get_surface_count():
			_polish_surface(mi, s)


static func _polish_surface(mi: MeshInstance3D, surface: int) -> void:
	var src: Material = mi.get_surface_override_material(surface)
	if src == null:
		src = mi.mesh.surface_get_material(surface)
	var base: StandardMaterial3D = src as StandardMaterial3D
	if base == null or base.has_meta("quality_done"):
		return
	var mat: StandardMaterial3D = base.duplicate() as StandardMaterial3D
	mat.roughness = maxf(mat.roughness, ROUGHNESS_FLOOR)
	mat.metallic_specular = minf(mat.metallic_specular, SPECULAR)
	mat.rim_enabled = true
	mat.rim = RIM
	mat.rim_tint = RIM_TINT
	mat.backlight_enabled = true
	mat.backlight = BACKLIGHT
	mat.set_meta("quality_done", true)
	mi.set_surface_override_material(surface, mat)
