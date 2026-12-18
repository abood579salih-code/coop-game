class_name ShaderWarmup
extends RefCounted
## Loading-time shader warm-up: draws one of every power VFX scene (game/vfx/*.tscn) and a few common materials for two frames
## so the driver compiles their pipelines before the first power fires, instead of hitching mid-fight. Everything is freed after.
## Skipped when headless (no renderer, and tests must stay fast). Call without await: World._ready does.

const VFX_SCENES: Array[String] = [
	"res://vfx/shrink_vfx.tscn", "res://vfx/grow_vfx.tscn", "res://vfx/stretch_vfx.tscn", "res://vfx/phase_vfx.tscn",
	"res://vfx/swap_vfx.tscn", "res://vfx/doodle_vfx.tscn", "res://vfx/fusion_burst_vfx.tscn",
]
const FRAMES: int = 2
## Used when no camera exists yet: far below the level, so nothing visible ever shows it.
const FALLBACK_POS: Vector3 = Vector3(0.0, -400.0, 0.0)


static func run(world: Node) -> void:
	if DisplayServer.get_name() == "headless" or world == null or not world.is_inside_tree():
		return
	var tree: SceneTree = world.get_tree()
	var root: Node3D = Node3D.new()
	root.name = "ShaderWarmup"
	world.add_child(root)
	# Pipelines only compile when drawn, so park the bits a metre in front of the current camera when there is one, tiny.
	var cam: Camera3D = world.get_viewport().get_camera_3d()
	root.global_position = FALLBACK_POS if cam == null else cam.global_position - cam.global_basis.z * 1.0
	for path: String in VFX_SCENES:
		if not ResourceLoader.exists(path):
			continue
		var scene: PackedScene = load(path) as PackedScene
		var fx: Node = scene.instantiate() if scene != null else null
		if fx == null:
			continue
		root.add_child(fx)
		if fx is Node3D:
			(fx as Node3D).scale = Vector3.ONE * 0.01
		if fx.has_method("set_active"):
			fx.call("set_active", true)
	for mesh: MeshInstance3D in _material_probes():
		root.add_child(mesh)
	for i: int in FRAMES:
		await tree.process_frame
	if is_instance_valid(root):
		root.queue_free()


## Tiny meshes with the materials most scenes use: lit opaque, alpha, emissive, and an unshaded additive billboard.
static func _material_probes() -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	var opaque: StandardMaterial3D = StandardMaterial3D.new()
	var alpha: StandardMaterial3D = StandardMaterial3D.new()
	alpha.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var glow: StandardMaterial3D = StandardMaterial3D.new()
	glow.emission_enabled = true
	glow.emission = Color(1.0, 0.8, 0.2)
	var add: StandardMaterial3D = StandardMaterial3D.new()
	add.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	add.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	add.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	for m: StandardMaterial3D in [opaque, alpha, glow, add]:
		var mi: MeshInstance3D = MeshInstance3D.new()
		var box: BoxMesh = BoxMesh.new()
		box.size = Vector3.ONE * 0.01
		mi.mesh = box
		mi.material_override = m
		out.append(mi)
	return out
