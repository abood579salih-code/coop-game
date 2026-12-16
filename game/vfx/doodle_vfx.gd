class_name DoodleVFX
extends PowerVFX
## Doodle: drawn objects look hand-drawn in crayon. The outline "boils" like hand animation.
## draw_in(mesh_instance)  : apply the crayon look and reveal it bottom-to-top (0.4 s) + pencil shavings.
## erase(mesh_instance)    : speckled dissolve (0.6 s) + eraser crumbs. Call ~0.6 s before the object is freed
##                           (Doodle objects last 10 s, so call erase at 9.4 s).
## play(color)             : just the scribble burst (e.g. on the player's hand when drawing).
## Put one DoodleVFX node anywhere in the level (or under the doodled object) and call these on it.

func _ready() -> void:
	lifetime = 0.8


func make_material(ink_color: Color = Color("1b1b2e"), is_box: bool = true) -> ShaderMaterial:
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = preload("res://vfx/shaders/scribble.gdshader")
	m.set_shader_parameter("ink", ink_color)
	m.set_shader_parameter("fill", Color("fff4d6"))
	m.set_shader_parameter("reveal", 0.0)
	m.set_shader_parameter("atlas", Vector2(3, 2) if is_box else Vector2(1, 1))
	return m


func draw_in(target: GeometryInstance3D, duration: float = 0.4) -> void:
	var is_box: bool = target is MeshInstance3D and (target as MeshInstance3D).mesh is BoxMesh
	var m: ShaderMaterial = make_material(Color("1b1b2e"), is_box)
	target.material_override = m
	var tw: Tween = target.create_tween()
	tw.tween_method(func(v: float) -> void: m.set_shader_parameter("reveal", v), 0.0, 1.0, duration)
	_crumbs(target.global_position, tint, true)


func erase(target: GeometryInstance3D, duration: float = 0.6) -> void:
	var m: ShaderMaterial = target.material_override as ShaderMaterial
	if m == null or m.shader != preload("res://vfx/shaders/scribble.gdshader"):
		m = make_material()
		m.set_shader_parameter("reveal", 1.0)
		target.material_override = m
	var tw: Tween = target.create_tween()
	tw.tween_method(func(v: float) -> void: m.set_shader_parameter("dissolve", v), 0.0, 1.0, duration)
	_crumbs(target.global_position, Color("f2a6b6"), false)


## Many meshes at once (e.g. the cells of a doodled door): one shared crayon tween and ONE crumb burst at the centre.
## `on_done` runs when the reveal finishes (use it to restore the original material).
func draw_in_group(targets: Array, duration: float = 0.4, on_done: Callable = Callable()) -> void:
	_group_fx(targets, duration, on_done, true)


## Group version of erase(): speckled dissolve, then `on_done` (use it to hide the meshes).
func erase_group(targets: Array, duration: float = 0.35, on_done: Callable = Callable()) -> void:
	_group_fx(targets, duration, on_done, false)


func _group_fx(targets: Array, duration: float, on_done: Callable, drawing: bool) -> void:
	var mats: Array[ShaderMaterial] = []
	var centre: Vector3 = Vector3.ZERO
	for t: Variant in targets:
		var g: GeometryInstance3D = t as GeometryInstance3D
		if g == null or not is_instance_valid(g):
			continue
		var m: ShaderMaterial = make_material(Color("1b1b2e"), g is MeshInstance3D and (g as MeshInstance3D).mesh is BoxMesh)
		m.set_shader_parameter("reveal", 0.0 if drawing else 1.0)
		g.material_override = m
		mats.append(m)
		centre += g.global_position
	if mats.is_empty():
		if on_done.is_valid():
			on_done.call()
		return
	_crumbs(centre / float(mats.size()), tint if drawing else Color("f2a6b6"), drawing)
	var tw: Tween = create_tween()
	tw.tween_method(func(v: float) -> void:
		for m: ShaderMaterial in mats:
			m.set_shader_parameter("reveal" if drawing else "dissolve", v)
	, 0.0, 1.0, duration)
	if on_done.is_valid():
		tw.tween_callback(on_done)


func _on_play() -> void:
	_crumbs(global_position + Vector3(0, 1.0, 0), tint, true)


func _crumbs(world_at: Vector3, color: Color, shavings: bool) -> void:
	var pm: ParticleProcessMaterial = ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.5
	pm.direction = Vector3.UP
	pm.spread = 70.0 if shavings else 180.0
	pm.initial_velocity_min = 1.5
	pm.initial_velocity_max = 3.0
	pm.gravity = Vector3(0, -7, 0)
	pm.angular_velocity_min = -360.0
	pm.angular_velocity_max = 360.0
	pm.scale_min = 0.5
	pm.scale_max = 1.0
	var g: Gradient = Gradient.new()
	g.set_color(0, color)
	g.set_color(1, Color("1b1b2e") if shavings else Color("f7f7f7"))
	g.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	var gt: GradientTexture1D = GradientTexture1D.new()
	gt.gradient = g
	pm.color_initial_ramp = gt
	var p: GPUParticles3D = burst(16, 0.7, pm, 0.09, false, to_local(world_at))
	get_tree().create_timer(1.0, false).timeout.connect(p.queue_free)
