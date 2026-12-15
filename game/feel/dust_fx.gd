class_name DustFx
extends RefCounted
## Cheap one-shot dust puffs (landing, slide, mantle, hard stomps). A fixed pool of GPUParticles3D under one node on
## the scene root, one shared process material and one shared quad mesh/material. Does nothing headless.
## Usage: DustFx.puff(tree, world_pos, strength 0..1, scale).

const POOL: int = 8
const AMOUNT: int = 10

static var _host: Node3D
static var _next: int = 0
static var _mat: ParticleProcessMaterial
static var _mesh: QuadMesh


static func available() -> bool:
	return DisplayServer.get_name() != "headless"


static func puff(tree: SceneTree, pos: Vector3, strength: float = 0.5, body_scale: float = 1.0, dir: Vector3 = Vector3.ZERO) -> void:
	if not available() or tree == null or tree.root == null:
		return
	var host: Node3D = _get_host(tree)
	if host == null or not host.is_inside_tree():
		return
	var p: GPUParticles3D = host.get_child(_next) as GPUParticles3D
	_next = (_next + 1) % POOL
	p.global_position = pos + Vector3.UP * 0.05
	p.scale = Vector3.ONE * clampf(body_scale, 0.4, 2.5) * lerpf(0.7, 1.3, clampf(strength, 0.0, 1.0))
	p.amount_ratio = clampf(0.4 + strength, 0.3, 1.0)
	if dir.length() > 0.01:
		p.global_transform.basis = Basis.looking_at(dir.normalized(), Vector3.UP).scaled(p.scale)
	p.restart()
	p.emitting = true


static func _get_host(tree: SceneTree) -> Node3D:
	if _host != null and is_instance_valid(_host):
		return _host
	_host = Node3D.new()
	_host.name = "DustFx"
	_host.top_level = true
	_make_shared()
	for i: int in POOL:
		var p: GPUParticles3D = GPUParticles3D.new()
		p.amount = AMOUNT
		p.lifetime = 0.55
		p.one_shot = true
		p.emitting = false
		p.explosiveness = 0.9
		p.local_coords = false
		p.process_material = _mat
		p.draw_pass_1 = _mesh
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		p.visibility_aabb = AABB(Vector3(-3, -1, -3), Vector3(6, 4, 6))
		_host.add_child(p)
	tree.root.add_child.call_deferred(_host)
	return _host


static func _make_shared() -> void:
	_mat = ParticleProcessMaterial.new()
	_mat.direction = Vector3(0, 0.4, 0)
	_mat.spread = 80.0
	_mat.initial_velocity_min = 0.8
	_mat.initial_velocity_max = 2.0
	_mat.gravity = Vector3(0, -0.6, 0)
	_mat.damping_min = 2.0
	_mat.damping_max = 3.5
	_mat.scale_min = 0.5
	_mat.scale_max = 1.1
	var curve: Curve = Curve.new()
	curve.add_point(Vector2(0, 0.4))
	curve.add_point(Vector2(0.35, 1.0))
	curve.add_point(Vector2(1, 1.6))
	var ct: CurveTexture = CurveTexture.new()
	ct.curve = curve
	_mat.scale_curve = ct
	var ramp: Gradient = Gradient.new()
	ramp.set_color(0, Color(0.78, 0.76, 0.72, 0.55))
	ramp.set_color(1, Color(0.78, 0.76, 0.72, 0.0))
	var gt: GradientTexture1D = GradientTexture1D.new()
	gt.gradient = ramp
	_mat.color_ramp = gt
	var sm: StandardMaterial3D = StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.vertex_color_use_as_albedo = true
	sm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	sm.albedo_color = Color(1, 1, 1, 1)
	_mesh = QuadMesh.new()
	_mesh.size = Vector2(0.45, 0.45)
	_mesh.material = sm
