class_name CrewVisual
extends Node3D
## Rigged hero model, child of the player's Body node (Body still owns scale, knockout tilt and Big Guy hiding).
## One model per color_index, so every peer picks the same one. Meshes are shared (one resource per model); only
## the Skeleton3D and AnimationPlayer are per instance. The accent piece (scarf / beanie / hair / cape) is tinted
## to the player's canonical colour with a material cached per (model, colour).

const MODELS: Array[PackedScene] = [
	preload("res://assets/models/crew/showoff.glb"),
	preload("res://assets/models/crew/heavy.glb"),
	preload("res://assets/models/crew/menace.glb"),
	preload("res://assets/models/crew/pro.glb"),
]
const ACCENTS: Array[String] = ["Scarf", "Beanie", "Hair", "Cape"]
const FOOT_OFFSET: float = -0.9 ## Body origin sits at the capsule centre
const ACCENT_SHADE: float = 0.9 ## slightly darker than the UI/VFX colour so it reads as cloth

static var _accent_mats: Dictionary = {}

var actor: Player
var animator: AnimationPlayer
var beanie: MeshInstance3D ## the heavy's beanie: shown only while both power slots are empty
var accent: MeshInstance3D
var _pieces: Array[MeshInstance3D] = []
var _clip: StringName = &""
var _hf_until_msec: int = 0
var _on_screen: bool = true


## Returns false (and leaves nothing behind) if the model could not be loaded, so Player keeps its capsule.
func setup(player: Player) -> bool:
	actor = player
	name = "Crew"
	var idx: int = posmod(actor.color_index, MODELS.size())
	var scene: PackedScene = MODELS[idx]
	if scene == null:
		return false
	var model: Node3D = scene.instantiate() as Node3D
	if model == null:
		return false
	animator = model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if animator == null or not animator.has_animation(&"idle"):
		model.free()
		return false
	position.y = FOOT_OFFSET
	add_child(model)
	for n: Node in model.find_children("*", "MeshInstance3D", true, false):
		_pieces.append(n as MeshInstance3D)
	accent = model.find_child(ACCENTS[idx], true, false) as MeshInstance3D
	beanie = model.find_child("Beanie", true, false) as MeshInstance3D
	_tint_accent(idx)
	for c: StringName in [&"idle", &"run"]:
		animator.get_animation(c).loop_mode = Animation.LOOP_LINEAR
	animator.get_animation(&"jump").loop_mode = Animation.LOOP_NONE
	animator.get_animation(&"high_five").loop_mode = Animation.LOOP_NONE
	actor.power_slots_changed.connect(refresh_outfit)
	refresh_outfit()
	animator.play(&"idle")
	_clip = &"idle"
	if DisplayServer.get_name() == "headless":
		animator.active = false # no renderer: skip skeleton updates; tests step the animator by hand
		set_process(false)
	else:
		var vis: VisibleOnScreenNotifier3D = VisibleOnScreenNotifier3D.new()
		vis.aabb = AABB(Vector3(-1.2, 0.0, -1.2), Vector3(2.4, 2.2, 2.4))
		vis.screen_entered.connect(_set_on_screen.bind(true))
		vis.screen_exited.connect(_set_on_screen.bind(false))
		add_child(vis)
	return true


func _tint_accent(idx: int) -> void:
	if accent == null:
		return
	var key: int = idx * 16 + posmod(actor.color_index, Mats.PLAYER_COLORS.size())
	if not _accent_mats.has(key):
		var src: BaseMaterial3D = accent.mesh.surface_get_material(0) as BaseMaterial3D
		var m: BaseMaterial3D = src.duplicate() as BaseMaterial3D if src != null else StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = false
		m.albedo_color = Mats.player_mat(actor.color_index).albedo_color * ACCENT_SHADE
		m.albedo_color.a = 1.0
		_accent_mats[key] = m
	accent.set_surface_override_material(0, _accent_mats[key])


func refresh_outfit() -> void:
	if beanie != null:
		beanie.visible = actor.power_slots.count(&"") == actor.power_slots.size()


## Phase: same 60% see-through as the old capsule.
func set_phase(on: bool) -> void:
	for p: MeshInstance3D in _pieces:
		p.transparency = 0.6 if on else 0.0


func play_high_five() -> void:
	if animator == null:
		return
	_hf_until_msec = Time.get_ticks_msec() + int(animator.get_animation(&"high_five").length * 1000.0)
	_set_clip(&"high_five", 0.08)


func _set_on_screen(on: bool) -> void:
	_on_screen = on
	animator.active = on


func _set_clip(clip: StringName, blend: float) -> void:
	_clip = clip
	animator.play(clip, blend)


func _process(_delta: float) -> void:
	if not _on_screen or not actor.is_visible_in_tree():
		return
	if actor.knocked_out:
		if animator.is_playing():
			animator.pause()
		return
	if _clip == &"high_five" and Time.get_ticks_msec() < _hf_until_msec:
		return
	var clip: StringName = &"idle"
	if absf(actor.velocity.y) > 0.15 and not actor.is_on_floor():
		clip = &"jump"
	elif actor.velocity.x * actor.velocity.x + actor.velocity.z * actor.velocity.z > 0.04:
		clip = &"run"
	if clip != _clip or not animator.is_playing():
		if clip != &"jump" or clip != _clip:
			_set_clip(clip, 0.10)
