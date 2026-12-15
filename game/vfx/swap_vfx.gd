class_name SwapVFX
extends PowerVFX
## Swap: a cartoon "poof" at both ends and a dotted arc that zips between them.
## Use the static helper; it spawns, plays and frees itself:
##     SwapVFX.play_swap(get_tree().current_scene, pos_a, pos_b, color)
## (or instantiate swap_vfx.tscn under any node and call play_between(a, b, color)).

const SCENE_PATH: String = "res://vfx/swap_vfx.tscn"
const DOTS: int = 18

var _a: Vector3
var _b: Vector3


static func play_swap(parent: Node, a: Vector3, b: Vector3, color: Color) -> SwapVFX:
	var fx: SwapVFX = (load(SCENE_PATH) as PackedScene).instantiate() as SwapVFX
	parent.add_child(fx)
	fx.play_between(a, b, color)
	return fx


func play_between(a: Vector3, b: Vector3, color: Color) -> void:
	_a = a
	_b = b
	global_position = a
	play(color)


func _ready() -> void:
	lifetime = 0.8


func _on_play() -> void:
	_poof(to_local(_a))
	_poof(to_local(_b))
	_arc()


func _poof(at: Vector3) -> void:
	var pm: ParticleProcessMaterial = ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.35
	pm.direction = Vector3.UP
	pm.spread = 180.0
	pm.initial_velocity_min = 1.2
	pm.initial_velocity_max = 2.2
	pm.damping_min = 4.0
	pm.damping_max = 5.0
	pm.gravity = Vector3(0, 0.6, 0)
	pm.scale_min = 0.7
	pm.scale_max = 1.3
	var sc: Curve = Curve.new()
	sc.add_point(Vector2(0, 0.5))
	sc.add_point(Vector2(0.25, 1.0))
	sc.add_point(Vector2(1, 0.0))
	var sct: CurveTexture = CurveTexture.new()
	sct.curve = sc
	pm.scale_curve = sct
	var g: Gradient = Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, tint)
	g.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	var gt: GradientTexture1D = GradientTexture1D.new()
	gt.gradient = g
	pm.color_initial_ramp = gt
	burst(12, 0.5, pm, 0.45, false, at + Vector3(0, 0.9, 0))


func _arc() -> void:
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(0.16, 0.16)
	quad.material = spark_material(true)
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = quad
	mm.instance_count = DOTS
	var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)
	var la: Vector3 = to_local(_a) + Vector3(0, 1.0, 0)
	var lb: Vector3 = to_local(_b) + Vector3(0, 1.0, 0)
	var mid: Vector3 = (la + lb) * 0.5 + Vector3(0, 0.6 + la.distance_to(lb) * 0.15, 0)
	mmi.custom_aabb = AABB(la, Vector3.ZERO).expand(lb).expand(mid).grow(0.5)
	var pts: PackedVector3Array = PackedVector3Array()
	for i: int in DOTS:
		var t: float = float(i) / float(DOTS - 1)
		pts.append(la.lerp(mid, t).lerp(mid.lerp(lb, t), t))
	var tw: Tween = create_tween()
	# a bright head runs a->b, dots behind it fade; then everything fades
	tw.tween_method(func(head: float) -> void:
		for i: int in DOTS:
			var t: float = float(i) / float(DOTS - 1)
			var k: float = clampf(1.0 - (head - t) * 2.5, 0.0, 1.0) if t <= head else 0.0
			mm.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * (0.6 + k)), pts[i]))
			mm.set_instance_color(i, Color(tint.r, tint.g, tint.b, k))
	, 0.0, 1.4, 0.35)
	tw.tween_callback(mmi.queue_free)
