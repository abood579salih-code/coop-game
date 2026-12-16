class_name JarStation
extends Interactable
## The villain's display jar on a plinth, with a brass plaque reading SLIGHT WEAR. A level places one (or several)
## anywhere; JarSystem puts a downed hero inside and teammates smash the glass (hold interact). Visuals are primitive
## meshes; replace `Visual` with a model via `model_path` (see README). Facing: the plaque side is local +Z.

const JAR_GROUP: StringName = &"jar_station"
const PLAQUE_TEXT: String = "SLIGHT WEAR"
const GLASS_HEIGHT: float = 2.0
const GLASS_RADIUS: float = 0.62
const PLINTH_HEIGHT: float = 0.8

@export var model_path: String = "" ## optional PackedScene replacing the plinth + jar (keep the occupant and plaque nodes)

var occupied: bool = false
var occupant_peer: int = 0
var smash_progress: float = 0.0 ## 0..1, replicated by JarSystem for the cracks and the wobble
var system: Node = null ## the JarSystem that owns the smash rules

var _visual: Node3D
var _occupant: Node3D
var _glass: Node3D
var _name_label: Label3D
var _cracks: Array[MeshInstance3D] = []
var _bed: Node3D
var _t: float = 0.0
var _shards: CPUParticles3D


func _ready() -> void:
	super()
	prompt = "Smash the jar (hold)"
	interact_range = 2.6
	add_to_group(JAR_GROUP)
	_build()


## Where this jar's pet sleeps and returns to.
func bed_point() -> Vector3:
	return to_global(Vector3(1.7, 0.0, 1.5))


func can_interact(by: Node3D) -> bool:
	if not occupied:
		return false
	var p: Player = by as Player
	return p == null or (not p.knocked_out and p.peer_id != occupant_peer)


## Host: a tap starts the smash; JarSystem keeps it going while the player's client reports the key held.
func interact(by: Node3D) -> void:
	var p: Player = by as Player
	if system != null and p != null and system.has_method("register_hold"):
		system.call("register_hold", p.peer_id, self)


func set_occupant(peer_id: int, color_index: int, display_name: String) -> void:
	occupied = true
	occupant_peer = peer_id
	set_smash_progress(0.0)
	if _occupant != null:
		_occupant.visible = true
		var tint: StandardMaterial3D = PetVisual.mat(Mats.PALETTE[Mats.PLAYER_COLORS[color_index % Mats.PLAYER_COLORS.size()]])
		for part: String in ["torso", "arm_l", "arm_r"]:
			((_occupant.get_node(part)) as MeshInstance3D).material_override = tint
		_name_label.text = display_name
		_name_label.visible = true
	if _glass != null:
		_glass.visible = true
	_refresh_cracks()


func clear_occupant(shattered: bool) -> void:
	var was: bool = occupied
	occupied = false
	occupant_peer = 0
	if _occupant != null:
		_occupant.visible = false
		_name_label.visible = false
	set_smash_progress(0.0)
	if shattered and was:
		_shatter()
	elif _glass != null:
		_glass.visible = true # quietly revived by the old revive: the jar just opens and closes again


func set_smash_progress(p: float) -> void:
	smash_progress = clampf(p, 0.0, 1.0)
	_refresh_cracks()


func _process(delta: float) -> void:
	_t += delta
	if _visual == null:
		return
	if occupied and smash_progress > 0.0:
		var amp: float = 0.012 + smash_progress * 0.05
		_visual.position = Vector3(sin(_t * 55.0), 0.0, cos(_t * 47.0)) * amp
	else:
		_visual.position = _visual.position.lerp(Vector3.ZERO, 1.0 - exp(-14.0 * delta))
	if _occupant != null and occupied:
		_occupant.position.y = PLINTH_HEIGHT + 0.07 + sin(_t * 1.6) * 0.03
		_occupant.rotation.y = sin(_t * 0.8) * 0.3
		var panic: float = 1.0 + smash_progress * 4.0
		(_occupant.get_node("arm_l") as Node3D).rotation.z = 0.5 + sin(_t * 3.0 * panic) * 0.35
		(_occupant.get_node("arm_r") as Node3D).rotation.z = -0.5 - sin(_t * 3.0 * panic + 1.0) * 0.35


func _refresh_cracks() -> void:
	for i: int in _cracks.size():
		_cracks[i].visible = occupied and smash_progress > float(i + 1) / float(_cracks.size() + 1)


# --- visuals -------------------------------------------------------------------

func _build() -> void:
	_visual = Node3D.new()
	_visual.name = "Visual"
	add_child(_visual)
	var marble: StandardMaterial3D = PetVisual.mat(Color("cfc6ae"), 0.5)
	var brass: StandardMaterial3D = PetVisual.mat(Color("d4a73a"), 0.28, 0.9)
	var velvet: StandardMaterial3D = PetVisual.mat(Color("7a1f2b"), 0.95)
	var dark: StandardMaterial3D = PetVisual.mat(Color("23212b"), 0.5)
	# Custom model path: use it instead of the primitives below.
	if not model_path.is_empty() and ResourceLoader.exists(model_path):
		var res: Resource = load(model_path)
		if res is PackedScene:
			_visual.add_child((res as PackedScene).instantiate())
	if _visual.get_child_count() == 0:
		_prim(_visual, "plinth", PetVisual._box(1.5, PLINTH_HEIGHT, 1.5), marble, Vector3(0, PLINTH_HEIGHT * 0.5, 0))
		_prim(_visual, "plinth_cap", PetVisual._box(1.62, 0.07, 1.62), brass, Vector3(0, PLINTH_HEIGHT + 0.035, 0))
		_prim(_visual, "plinth_foot", PetVisual._box(1.66, 0.1, 1.66), marble, Vector3(0, 0.05, 0))
		_prim(_visual, "cushion", PetVisual._cyl(0.5, 0.55, 0.08), velvet, Vector3(0, PLINTH_HEIGHT + 0.11, 0))
		_glass = Node3D.new()
		_glass.name = "Glass"
		_visual.add_child(_glass)
		_prim(_glass, "glass", PetVisual._cyl(GLASS_RADIUS, GLASS_RADIUS, GLASS_HEIGHT, 28), PetVisual.glass_mat(Color(0.7, 0.9, 1.0, 0.2)), Vector3(0, PLINTH_HEIGHT + 0.15 + GLASS_HEIGHT * 0.5, 0))
		_prim(_glass, "dome", PetVisual._sphere(GLASS_RADIUS), PetVisual.glass_mat(Color(0.7, 0.9, 1.0, 0.2)), Vector3(0, PLINTH_HEIGHT + 0.15 + GLASS_HEIGHT, 0), Vector3.ZERO, Vector3(1, 0.55, 1))
		_prim(_glass, "knob", PetVisual._sphere(0.07), brass, Vector3(0, PLINTH_HEIGHT + 0.15 + GLASS_HEIGHT + GLASS_RADIUS * 0.55, 0))
		_prim(_glass, "collar", PetVisual._cyl(GLASS_RADIUS + 0.04, GLASS_RADIUS + 0.04, 0.08, 28), brass, Vector3(0, PLINTH_HEIGHT + 0.19, 0))
	# Plaque: brass plate on the plinth front.
	var plaque: Node3D = Node3D.new()
	plaque.name = "Plaque"
	plaque.position = Vector3(0, PLINTH_HEIGHT * 0.5, 0.76)
	_visual.add_child(plaque)
	_prim(plaque, "plate", PetVisual._box(1.1, 0.26, 0.03), brass, Vector3.ZERO)
	for sx: int in [-1, 1]:
		_prim(plaque, "screw%d" % sx, PetVisual._sphere(0.02), dark, Vector3(0.5 * sx, 0.0, 0.02))
	var text: Label3D = Label3D.new()
	text.name = "PlaqueText"
	text.text = PLAQUE_TEXT
	text.font_size = 44
	text.pixel_size = 0.0028
	text.modulate = Color("3b2a08")
	text.outline_size = 0
	text.position = Vector3(0, 0.0, 0.021)
	plaque.add_child(text)
	# The hero in the jar: a small pouty figure pressing on the glass.
	_occupant = Node3D.new()
	_occupant.name = "Occupant"
	_occupant.position = Vector3(0, PLINTH_HEIGHT + 0.15, 0)
	_occupant.visible = false
	add_child(_occupant)
	var skin: StandardMaterial3D = PetVisual.mat(Color("f2c9a0"))
	_prim(_occupant, "torso", PetVisual._capsule(0.2, 0.75), PetVisual.mat(Color.WHITE), Vector3(0, 0.62, 0))
	_prim(_occupant, "head", PetVisual._sphere(0.17), skin, Vector3(0, 1.16, 0))
	for s: int in [-1, 1]:
		_prim(_occupant, "eye%d" % s, PetVisual._sphere(0.025), dark, Vector3(0.065 * s, 1.2, -0.15))
		_prim(_occupant, "brow%d" % s, PetVisual._box(0.07, 0.012, 0.01), dark, Vector3(0.065 * s, 1.25, -0.155), Vector3(0, 0, -18.0 * s))
		var arm: MeshInstance3D = _prim(_occupant, "arm_l" if s < 0 else "arm_r", PetVisual._capsule(0.06, 0.5), PetVisual.mat(Color.WHITE), Vector3(0.3 * s, 0.85, -0.05), Vector3(0, 0, 25.0 * s))
		arm.name = "arm_l" if s < 0 else "arm_r"
	_prim(_occupant, "mouth", PetVisual._box(0.07, 0.014, 0.01), dark, Vector3(0, 1.1, -0.16))
	_name_label = Label3D.new()
	_name_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_name_label.pixel_size = 0.006
	_name_label.position = Vector3(0, PLINTH_HEIGHT + GLASS_HEIGHT + 0.75, 0)
	_name_label.outline_size = 10
	_name_label.no_depth_test = true
	_name_label.visible = false
	add_child(_name_label)
	# Crack decals (thin brass-less lines on the front of the glass), revealed as smash progress climbs.
	var crack_mat: StandardMaterial3D = PetVisual.mat(Color(1, 1, 1, 0.9), 0.2)
	crack_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var crack_specs: Array = [[0.0, 1.3, 0.5, 28.0], [0.1, 1.0, 0.45, -35.0], [-0.12, 1.7, 0.4, 70.0]]
	for spec: Array in crack_specs:
		var cr: MeshInstance3D = _prim(_visual, "crack%d" % _cracks.size(), PetVisual._box(float(spec[2]), 0.012, 0.01), crack_mat, Vector3(float(spec[0]), PLINTH_HEIGHT + float(spec[1]), GLASS_RADIUS * 0.98), Vector3(0, 0, float(spec[3])))
		cr.visible = false
		_cracks.append(cr)
	_build_bed()
	_build_shards()


func _build_bed() -> void:
	_bed = Node3D.new()
	_bed.name = "PetBed"
	_bed.position = Vector3(1.7, 0.0, 1.5)
	add_child(_bed)
	_prim(_bed, "bed_base", PetVisual._cyl(0.62, 0.66, 0.14, 24), PetVisual.mat(Color("7a1f2b"), 0.95), Vector3(0, 0.07, 0))
	_prim(_bed, "bed_pillow", PetVisual._cyl(0.46, 0.5, 0.1, 24), PetVisual.mat(Color("f2d8a7"), 0.95), Vector3(0, 0.17, 0))
	var tag: Label3D = Label3D.new()
	tag.text = "PET"
	tag.font_size = 40
	tag.pixel_size = 0.004
	tag.rotation_degrees = Vector3(-90, 0, 0)
	tag.position = Vector3(0, 0.23, 0.33)
	tag.modulate = Color("7a1f2b")
	_bed.add_child(tag)


func _build_shards() -> void:
	_shards = CPUParticles3D.new()
	_shards.name = "Shards"
	_shards.emitting = false
	_shards.one_shot = true
	_shards.amount = 48
	_shards.lifetime = 1.4
	_shards.explosiveness = 1.0
	var shard: BoxMesh = BoxMesh.new()
	shard.size = Vector3(0.09, 0.09, 0.012)
	var sm: StandardMaterial3D = PetVisual.glass_mat(Color(0.8, 0.95, 1.0, 0.7))
	_shards.mesh = shard
	_shards.material_override = sm
	_shards.direction = Vector3(0, 1, 0)
	_shards.spread = 70.0
	_shards.initial_velocity_min = 2.5
	_shards.initial_velocity_max = 5.5
	_shards.gravity = Vector3(0, -12, 0)
	_shards.angular_velocity_min = -400.0
	_shards.angular_velocity_max = 400.0
	_shards.position = Vector3(0, PLINTH_HEIGHT + 1.1, 0)
	add_child(_shards)


func _shatter() -> void:
	if _shards != null:
		_shards.restart()
		_shards.emitting = true
	if _glass != null:
		_glass.visible = false
		get_tree().create_timer(2.2).timeout.connect(func() -> void:
			if is_instance_valid(self) and _glass != null and not occupied:
				_glass.visible = true)
	Sfx.play(&"high_five", 3.0, 1.6)
	Sfx.play(&"fusion_fail", -6.0, 1.8)


func _prim(parent: Node3D, key: String, mesh: Mesh, material: Material, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = key
	mi.mesh = mesh
	mi.material_override = material
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.scale = scl
	parent.add_child(mi)
	return mi
