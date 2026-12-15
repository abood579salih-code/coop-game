extends Node3D
## Standalone preview of the display jar and the three pets. Run: godot --path game res://jar/jar_lab.tscn
## Controls: 1/2/3 pick cat / goldfish / vacuum, J jar yourself (peer 1), K smash it open (hold), WASD + mouse-free
## chase camera follows the pet, Space jump, E ability.   --shots=<dir> writes screenshots and quits (needs a renderer).

var jars: JarSystem
var cam: Camera3D
var _station: JarStation
var _station2: JarStation
var _lab_pets: Dictionary = {}
var _loot: RigidBody3D
var _laser: JarLabProps.LaserProp
var _pet_pick: int = 0
var _jumps: int = 0
var _acts: int = 0
var _yaw: float = 0.0
var _smash_hold: float = 0.0


func _ready() -> void:
	_build_room()
	jars = JarSystem.new()
	jars.local_presentation = false
	jars.attach(self)
	jars.freed.connect(func(p: int, by: int) -> void: print("freed ", p, " by ", by))
	cam = Camera3D.new()
	cam.fov = 60.0
	add_child(cam)
	cam.global_position = Vector3(0, 4.2, 9.5)
	cam.look_at(Vector3(0, 0.8, 0.0))
	cam.make_current()
	if Cli.has("shots"):
		_run_shots.call_deferred()


func _physics_process(delta: float) -> void:
	if Cli.has("shots"):
		return
	if Input.is_action_just_pressed(&"jump"):
		_jumps += 1
	if Input.is_action_just_pressed(&"interact"):
		_acts += 1
	if Input.is_key_pressed(KEY_1) or Input.is_key_pressed(KEY_2) or Input.is_key_pressed(KEY_3):
		var pick: int = 0 if Input.is_key_pressed(KEY_1) else (1 if Input.is_key_pressed(KEY_2) else 2)
		if pick != _pet_pick and not jars.is_jarred(1):
			_pet_pick = pick
			jars.pet_id_override = JarData.pet_ids()[pick]
	if Input.is_key_pressed(KEY_J) and not jars.is_jarred(1):
		jars.host_jar(1, 0, "You")
	if Input.is_key_pressed(KEY_K) and jars.is_jarred(1):
		_smash_hold = 0.3
	if _smash_hold > 0.0:
		_smash_hold -= delta
		jars.register_hold(2, _station)
	var move: Vector2 = Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
	jars.feed_input(1, move, _yaw, _jumps, _acts)
	var pet: Pet = jars.pet_of(1)
	if pet != null and jars.is_jarred(1):
		cam.global_position = cam.global_position.lerp(pet.global_position + Vector3(0, 3.4, 5.5), 1.0 - exp(-4.0 * delta))
		cam.look_at(pet.global_position + Vector3(0, 0.4, 0))


func _build_room() -> void:
	var env: WorldEnvironment = WorldEnvironment.new()
	var e: Environment = Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("1a1f35")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("9aa4d0")
	e.ambient_light_energy = 0.45
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e
	add_child(env)
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 25, 0)
	sun.light_energy = 0.6
	sun.shadow_enabled = true
	add_child(sun)
	var spot: OmniLight3D = OmniLight3D.new()
	spot.position = Vector3(-4.5, 3.2, 0.5)
	spot.omni_range = 7.0
	spot.light_color = Color("ffe9b0")
	spot.light_energy = 0.15
	add_child(spot)
	_box_static("Floor", Vector3(0, -0.1, 0), Vector3(16, 0.2, 12), Color("3a3f55"))
	_box_static("WallBack", Vector3(0, 1.75, -6), Vector3(16, 3.5, 0.3), Color("3d4670"))
	_box_static("WallLeft", Vector3(-8, 1.75, 0), Vector3(0.3, 3.5, 12), Color("353d63"))
	_box_static("WallRight", Vector3(8, 1.75, 0), Vector3(0.3, 3.5, 12), Color("353d63"))
	# Counter the cat jumps on, with things to swat.
	_box_static("Counter", Vector3(4.5, 0.45, -4.5), Vector3(3.0, 0.9, 1.0), Color("a9774a"))
	add_child(JarLabProps.make_vase(Vector3(3.9, 1.1, -4.5)))
	add_child(JarLabProps.make_vase(Vector3(4.6, 1.1, -4.5), Color("e63946")))
	add_child(JarLabProps.make_vase(Vector3(5.2, 1.1, -4.5), Color("52b788")))
	_laser = JarLabProps.LaserProp.new()
	_laser.name = "Laser"
	_laser.position = Vector3(7.7, 0.6, 2.5)
	add_child(_laser)
	_loot = JarLabProps.make_loot(Vector3(-1.5, 0.3, 1.5))
	add_child(_loot)
	_station = JarStation.new()
	_station.name = "Jar1"
	_station.position = Vector3(-4.5, 0.0, -2.5)
	_station.rotation.y = deg_to_rad(20.0)
	add_child(_station)
	_station2 = JarStation.new()
	_station2.name = "Jar2"
	_station2.position = Vector3(-4.5, 0.0, 1.8)
	_station2.rotation.y = deg_to_rad(40.0)
	add_child(_station2)
	# One of each pet standing around for the preview.
	var x: float = -1.0
	for id: StringName in JarData.pet_ids():
		var pet: Pet = Pet.new()
		pet.name = "Display_%s" % id
		pet.simulate = false
		add_child(pet)
		pet.setup(id)
		pet.position = Vector3(x, 0.0, 0.0)
		pet.state = Pet.State.CONTROLLED
		pet.face_yaw = PI # face the camera
		pet.visual.rotation.y = PI
		_lab_pets[id] = pet
		var lbl: Label3D = Label3D.new()
		lbl.text = String(pet.cfg.get("name", id))
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.pixel_size = 0.005
		lbl.position = Vector3(0, 1.7, 0)
		lbl.outline_size = 8
		pet.add_child(lbl)
		x += 2.2


func _box_static(n: String, pos: Vector3, size: Vector3, color: Color) -> void:
	var sb: StaticBody3D = StaticBody3D.new()
	sb.name = n
	sb.position = pos
	var cs: CollisionShape3D = CollisionShape3D.new()
	var sh: BoxShape3D = BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	sb.add_child(cs)
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = PetVisual._box(size.x, size.y, size.z)
	mi.material_override = PetVisual.mat(color, 0.85)
	sb.add_child(mi)
	add_child(sb)


# --- screenshots ------------------------------------------------------------------

func _shot(path: String, from: Vector3, at: Vector3) -> void:
	cam.global_position = from
	cam.look_at(at)
	for i: int in 8:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(path)
	print("shot ", path)


func _run_shots() -> void:
	var dir: String = Cli.get_value("shots", "user://shots")
	DirAccess.make_dir_recursive_absolute(dir)
	await get_tree().create_timer(0.6).timeout
	jars.host_jar(1, 0, "Dana")
	await get_tree().create_timer(0.3).timeout
	# Lab pets are display copies; the jarred player's pet stays in its bed for these shots.
	await _shot(dir.path_join("jar_room.png"), Vector3(0.5, 3.8, 9.0), Vector3(-1.0, 0.9, -0.5))
	await _shot(dir.path_join("jar_closeup.png"), Vector3(-2.6, 1.9, 1.4), Vector3(-4.5, 1.3, -2.5))
	_station.set_smash_progress(0.8)
	await _shot(dir.path_join("jar_cracking.png"), Vector3(-2.4, 1.8, 0.8), Vector3(-4.5, 1.3, -2.5))
	_station.set_smash_progress(0.0)
	var cat: Pet = _lab_pets[&"cat"] as Pet
	var fish: Pet = _lab_pets[&"goldfish"] as Pet
	var vac: Pet = _lab_pets[&"robot_vacuum"] as Pet
	await _shot(dir.path_join("pet_cat.png"), cat.global_position + Vector3(-1.4, 0.9, 1.9), cat.global_position + Vector3(0, 0.3, 0))
	cat.visual.play_act()
	await _shot(dir.path_join("pet_cat_swat.png"), cat.global_position + Vector3(1.6, 0.8, 1.7), cat.global_position + Vector3(0, 0.3, 0))
	await _shot(dir.path_join("pet_goldfish.png"), fish.global_position + Vector3(-1.3, 1.0, 2.2), fish.global_position + Vector3(0, 0.6, 0))
	await _shot(dir.path_join("pet_vacuum.png"), vac.global_position + Vector3(-1.2, 0.9, 1.8), vac.global_position + Vector3(0, 0.15, 0))
	vac.visual.carrying = true
	await _shot(dir.path_join("pet_lineup.png"), Vector3(0.0, 1.7, 5.2), Vector3(0.0, 0.5, 0.0))
	get_tree().quit()
