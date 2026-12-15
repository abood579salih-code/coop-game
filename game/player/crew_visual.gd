extends Node3D
## All visual state comes from existing player fields. Body still owns knockout tilt.
const MODELS: Array[PackedScene] = [
	preload("res://assets/models/crew/showoff.glb"),
	preload("res://assets/models/crew/heavy.glb"),
	preload("res://assets/models/crew/menace.glb"),
	preload("res://assets/models/crew/pro.glb"),
]

var actor: Player
var animator: AnimationPlayer
var beanie: MeshInstance3D


func setup(player: Player) -> void:
	actor = player
	name = "Crew"
	position.y = -0.9
	var model := MODELS[posmod(actor.color_index, MODELS.size())].instantiate() as Node3D
	add_child(model)
	animator = model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	beanie = model.find_child("Beanie", true, false) as MeshInstance3D
	actor.power_slots_changed.connect(refresh_outfit)
	refresh_outfit()
	for clip: StringName in [&"idle", &"run"]:
		animator.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	animator.play(&"idle")


func refresh_outfit() -> void:
	if beanie:
		beanie.visible = actor.power_slots.count(&"") == actor.power_slots.size()


func _process(_delta: float) -> void:
	if actor.knocked_out:
		animator.pause()
		return
	var clip: StringName = &"idle"
	if absf(actor.velocity.y) > 0.15:
		clip = &"jump"
	elif Vector2(actor.velocity.x, actor.velocity.z).length_squared() > 0.04:
		clip = &"run"
	if animator.assigned_animation != clip:
		animator.play(clip, 0.10)
	elif not animator.is_playing() and clip != &"jump":
		animator.play(clip)
