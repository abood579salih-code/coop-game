class_name PlayerReadability
extends RefCounted
## Hooks that make characters pop from the night backgrounds. Call from player/character code (not wired by the
## rendering stream, see docs/GRAPHICS.md "Hooks"):
##   PlayerReadability.apply(model_root, player_color)          rim light overlay on every mesh under model_root
##   PlayerReadability.add_fill_light(player_node, player_color) small shadowless cool-warm fill on the character
## Cost: one extra draw call per character mesh surface (overlay) and one shadowless omni per character.

const RIM_SHADER: Shader = preload("res://render/rim_overlay.gdshader")

static var _cache: Dictionary = {}


## Sets material_overlay on every MeshInstance3D under `root`: a fresnel rim in a pale tint of `color`.
## strength 0 removes it. Idempotent. Skips headless runs.
static func apply(root: Node, color: Color = Color(0.7, 0.85, 1.0), strength: float = 1.0) -> void:
	if DisplayServer.get_name() == "headless" or root == null:
		return
	var mat: ShaderMaterial = _material(color, strength)
	var nodes: Array[Node] = root.find_children("*", "MeshInstance3D", true, false)
	if root is MeshInstance3D:
		nodes.append(root)
	for n: Node in nodes:
		var mi: MeshInstance3D = n as MeshInstance3D
		if mi.has_meta("no_rim"):
			continue
		mi.material_overlay = mat if strength > 0.0 else null


## A tiny fill light that keeps a character's face and body readable in dark corners. Returns the light (already a child).
static func add_fill_light(player: Node3D, color: Color = Color(0.85, 0.9, 1.0), energy: float = 0.7) -> OmniLight3D:
	if DisplayServer.get_name() == "headless" or player == null:
		return null
	var l: OmniLight3D = OmniLight3D.new()
	l.name = "ReadabilityFill"
	l.position = Vector3(0.0, 1.9, 0.9)
	l.light_color = color.lerp(Color.WHITE, 0.6)
	l.light_energy = energy
	l.omni_range = 4.5
	l.omni_attenuation = 1.5
	l.shadow_enabled = false
	l.light_specular = 0.2
	l.distance_fade_enabled = true
	l.distance_fade_begin = 30.0
	l.distance_fade_length = 10.0
	player.add_child(l)
	return l


static func _material(color: Color, strength: float) -> ShaderMaterial:
	var key: String = "%s_%.2f" % [color.to_html(false), strength]
	if _cache.has(key):
		return _cache[key]
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = RIM_SHADER
	m.set_shader_parameter("rim_color", Color(color.r * 0.5 + 0.5, color.g * 0.5 + 0.5, color.b * 0.5 + 0.5))
	m.set_shader_parameter("strength", strength)
	_cache[key] = m
	return m
