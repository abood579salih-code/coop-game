class_name PowerVFX
extends Node3D
## Base for every power effect in game/vfx/. Cosmetic only: never touches gameplay,
## never replicates. Every peer spawns its own copy when it sees the power fire.
##
## Two ways to use an effect:
##   One-shot:  PowerVFX.spawn(SCENE, parent, pos).play(color)   (frees itself)
##   Sustained: var fx := SCENE.instantiate(); player.add_child(fx); fx.set_active(true) ... set_active(false)
##
## Budget: every effect uses unshaded, additive or alpha billboards, no shadows, no lights,
## and at most ~96 GPU particles live at once. Worst case 4 players x 2 effects stays far
## below 1 ms of GPU time on an RTX 4060 laptop.

signal finished

## How long a one-shot lasts before the node frees itself. Subclasses set it.
@export var lifetime: float = 1.0
## Player / power colour. play() overrides it when given a colour.
@export var tint: Color = Color("f5b800")

var _active: bool = false


## Instance an effect scene under parent at a world position. Returns it so you can call play().
static func spawn(scene: PackedScene, parent: Node, world_pos: Vector3) -> PowerVFX:
	var fx: PowerVFX = scene.instantiate() as PowerVFX
	parent.add_child(fx)
	fx.global_position = world_pos
	return fx


## Anticipation flash (about 0.12 s): a quick white ring plus a few converging sparks, then it frees itself.
## Reuse before an impact effect; pure cosmetic, nothing waits for it.
static func windup(parent: Node, world_pos: Vector3, color: Color, radius: float = 1.4, time: float = 0.12, gain: float = 2.0, thickness: float = 0.12) -> PowerVFX:
	var fx: PowerVFX = PowerVFX.new()
	parent.add_child(fx)
	fx.global_position = world_pos
	fx.burst_ring(radius, time, Color(1, 1, 1, 0.9), 0.0, 0.08, thickness, 0.0, gain)
	fx.burst_ring(radius * 0.6, time, color, 12.0, 0.1, thickness, 0.0, gain)
	var pm: ParticleProcessMaterial = ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = radius * 0.8
	pm.direction = Vector3.UP
	pm.spread = 180.0
	pm.radial_accel_min = -12.0
	pm.radial_accel_max = -8.0
	pm.gravity = Vector3.ZERO
	pm.color = color
	pm.color_ramp = fade_ramp(Color(1, 1, 1, 1))
	fx.burst(6, time + 0.05, pm, 0.12, true, Vector3(0, 0.6, 0))
	fx._free_after(time + 0.35)
	return fx


## Fire the one-shot part of the effect, then queue_free after lifetime.
func play(color: Color = Color(0, 0, 0, 0)) -> void:
	if color.a > 0.0:
		tint = color
	_on_play()
	_free_after(lifetime)


## Turn the looping part (aura, trail) on or off. Safe to call repeatedly.
func set_active(on: bool) -> void:
	if on == _active:
		return
	_active = on
	_on_active_changed(on)


func is_active() -> bool:
	return _active


# --- for subclasses -------------------------------------------------------

func _on_play() -> void:
	pass


func _on_active_changed(_on: bool) -> void:
	pass


func _free_after(seconds: float) -> void:
	var t: SceneTreeTimer = get_tree().create_timer(seconds, false)
	t.timeout.connect(func() -> void:
		finished.emit()
		queue_free())


## Shared helper: build a GPUParticles3D with a soft round billboard and the given material.
static func make_particles(amount: int, life: float, pmat: ParticleProcessMaterial, draw_size: float, shader_mat: ShaderMaterial) -> GPUParticles3D:
	var p: GPUParticles3D = GPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.process_material = pmat
	p.emitting = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(Vector3(-4, -1, -4), Vector3(8, 6, 8))
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(draw_size, draw_size)
	quad.material = shader_mat
	p.draw_pass_1 = quad
	return p


static func spark_material(blend_add: bool = true) -> ShaderMaterial:
	var key: String = "add" if blend_add else "mix"
	if _spark_cache.has(key):
		return _spark_cache[key]
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = load("res://vfx/shaders/spark_add.gdshader" if blend_add else "res://vfx/shaders/spark_mix.gdshader")
	_spark_cache[key] = m
	return m


static var _spark_cache: Dictionary = {}


## Colour ramp from c to transparent, used by most particle systems.
static func fade_ramp(c: Color, c_end: Color = Color(1, 1, 1, 0)) -> GradientTexture1D:
	var g: Gradient = Gradient.new()
	g.set_color(0, c)
	g.set_color(1, c_end)
	var t: GradientTexture1D = GradientTexture1D.new()
	t.gradient = g
	t.width = 32
	return t


## Shared helper: flat ground ring that expands from 0 to `radius` over `time`.
## Each call makes its own material because progress is animated per instance.
func burst_ring(radius: float, time: float, color: Color, segments: float = 0.0, y: float = 0.05, thickness: float = 0.12, fade_start: float = 0.0, gain: float = 2.0, trans: Tween.TransitionType = Tween.TRANS_CUBIC) -> void:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(radius * 2.0, radius * 2.0)
	mi.mesh = plane
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = preload("res://vfx/shaders/ring.gdshader")
	m.set_shader_parameter("tint", color)
	m.set_shader_parameter("segments", segments)
	m.set_shader_parameter("thickness", thickness)
	m.set_shader_parameter("fade_start", fade_start)
	m.set_shader_parameter("gain", gain)
	mi.material_override = m
	mi.position.y = y
	add_child(mi)
	var tw: Tween = create_tween()
	tw.tween_method(func(v: float) -> void: m.set_shader_parameter("progress", v), 0.0, 1.0, time).set_ease(Tween.EASE_OUT).set_trans(trans)
	tw.tween_callback(mi.queue_free)


## Shared helper: a one-shot burst of particles. Returns the node (already emitting).
func burst(amount: int, life: float, pmat: ParticleProcessMaterial, size: float, additive: bool = true, at: Vector3 = Vector3.ZERO) -> GPUParticles3D:
	var p: GPUParticles3D = make_particles(amount, life, pmat, size, spark_material(additive))
	p.one_shot = true
	p.explosiveness = 1.0
	p.position = at
	add_child(p)
	p.emitting = true
	return p
