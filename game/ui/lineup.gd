extends Control
## Transparent animated crew portrait for the menu.

const MODELS: Array[PackedScene] = [
	preload("res://assets/models/crew/showoff.glb"),
	preload("res://assets/models/crew/heavy.glb"),
	preload("res://assets/models/crew/menace.glb"),
	preload("res://assets/models/crew/professional.glb"),
]
var viewport: SubViewport
var camera: Camera3D
var stage: Node3D
var figures: Array[Node3D] = []
var elapsed := 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	viewport = SubViewport.new()
	viewport.transparent_bg = true
	viewport.own_world_3d = true
	viewport.msaa_3d = Viewport.MSAA_2X
	viewport.size = Vector2i(690, 490)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	var portrait := TextureRect.new()
	portrait.texture = viewport.get_texture()
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_SCALE
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(portrait)
	portrait.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stage = Node3D.new()
	viewport.add_child(stage)
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	stage.add_child(camera)
	camera.position = Vector3(0, 1.26, 6)
	camera.look_at(Vector3(0, 1.09, 0))
	_add_light(Vector3(-3, 4, 4), Color(0.68, 0.83, 1.0), 1.5)
	_add_light(Vector3(3, 2.8, 1), Color(1.0, 0.49, 0.22), 2.2)
	_add_light(Vector3(-2, 3, -3), Color(0.18, 0.62, 1.0), 2.8)
	var env := WorldEnvironment.new()
	var settings := Environment.new()
	settings.background_mode = Environment.BG_COLOR
	settings.background_color = Color(0, 0, 0, 0)
	settings.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	settings.ambient_light_color = Color(0.65, 0.74, 0.88)
	settings.ambient_light_energy = 0.65
	env.environment = settings
	stage.add_child(env)
	# The central figures stand forward while the outer figures turn inward.
	var xs := [-1.13, -0.39, 0.40, 1.13]
	var zs := [-0.33, 0.18, 0.25, -0.27]
	var turns := [0.30, -0.10, 0.12, -0.35]
	for i in 4:
		var pivot := Node3D.new()
		stage.add_child(pivot)
		var model := MODELS[i].instantiate() as Node3D
		pivot.add_child(model)
		var bounds := AABB()
		var first := true
		for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			var box: AABB = pivot.global_transform.affine_inverse() * mesh.global_transform * mesh.get_aabb()
			bounds = box if first else bounds.merge(box)
			first = false
		if not first and bounds.size.y > 0.001:
			var factor := 2.0 / bounds.size.y
			model.scale *= factor
			model.position = Vector3(-bounds.get_center().x, -bounds.position.y, -bounds.get_center().z) * factor
		pivot.position = Vector3(xs[i], -0.05 if i in [0, 3] else 0.0, zs[i])
		# Gameplay characters face negative Z.
		pivot.rotation.y = PI + turns[i]
		figures.append(pivot)
		var anim := model.find_child("AnimationPlayer", true, false) as AnimationPlayer
		if anim and anim.has_animation("idle"):
			anim.get_animation("idle").loop_mode = Animation.LOOP_LINEAR
			anim.play("idle")
			anim.seek(float(i) * 0.37, true)
	resized.connect(_fit)
	_fit()

func _add_light(at: Vector3, tint: Color, power: float) -> void:
	var light := OmniLight3D.new()
	light.position = at
	light.light_color = tint
	light.light_energy = power * 3.0
	light.omni_range = 12.0
	stage.add_child(light)

func _fit() -> void:
	if not camera or size.x < 2 or size.y < 2:
		return
	var aspect := size.x / size.y
	viewport.size = Vector2i(maxi(2, roundi(size.x)), maxi(2, roundi(size.y)))
	camera.size = maxf(1.65, 3.38 / aspect)

func _process(delta: float) -> void:
	elapsed += delta
	for i in figures.size():
		var pivot := figures[i]
		pivot.position.y = (-0.05 if i in [0, 3] else 0.0) + sin(elapsed * 1.1 + i * 1.6) * 0.012
