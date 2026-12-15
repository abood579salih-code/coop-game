extends Node3D
## Visuals only. The existing Body pivot owns scale, disguise visibility and knockout tilt.
const Gauntlet = preload("res://player/power_gauntlet.gd")
const Hair = preload("res://player/heavy_hair.gd")
const Regalia = preload("res://player/crew_regalia.gd")
const MODELS: Array[PackedScene] = [
	preload("res://assets/models/crew/showoff.glb"),
	preload("res://assets/models/crew/heavy.glb"),
	preload("res://assets/models/crew/menace.glb"),
	preload("res://assets/models/crew/professional.glb"),
]
const RADII := [0.071, 0.113, 0.076, 0.061]
var actor: Player
var animator: AnimationPlayer
var skeleton: Skeleton3D
var hair: Hair
var regalia: Regalia
var arms: Array[Gauntlet] = []
var index: int
var powered := false
var fusion: StringName = &""
var _phased := false
var _special_time := 0.0
var _length: float


func setup(player: Player) -> void:
	actor = player
	index = posmod(actor.color_index, MODELS.size())
	position.y = -0.9
	var model := MODELS[index].instantiate() as Node3D
	add_child(model)
	animator = model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	skeleton = model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	for clip: StringName in [&"idle", &"run"]:
		animator.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	animator.play(&"idle")
	var head := _mount(&"Head")
	var chest := _mount(&"Chest")
	if index == 1:
		hair = Hair.new()
		head.add_child(hair)
		hair.setup()
	regalia = Regalia.new()
	add_child(regalia)
	regalia.setup(index, head, chest)
	for side: String in ["Right", "Left"]:
		var socket := _mount(side + "LowerArm")
		var elbow := _rest(side + "LowerArm").origin
		var wrist := _rest(side + "Hand").origin
		_length = elbow.distance_to(wrist)
		var arm := Gauntlet.new()
		socket.add_child(arm)
		arm.transform = Transform3D(Basis(Quaternion(Vector3.DOWN, (wrist-elbow).normalized())), elbow)
		arms.append(arm)
	actor.power_slots_changed.connect(_refresh)
	_refresh(true)


func _rest(joint: StringName) -> Transform3D:
	return skeleton.get_bone_global_rest(skeleton.find_bone(joint))


func _mount(joint: StringName) -> Node3D:
	var attach := BoneAttachment3D.new()
	skeleton.add_child(attach)
	attach.bone_name = joint
	var anchor := Node3D.new()
	attach.add_child(anchor)
	anchor.transform = _rest(joint).affine_inverse()
	return anchor


func _refresh(instant := false) -> void:
	var was := powered
	powered = false
	for i in 2:
		var id := actor.power_slots[i]
		powered = powered or id != &""
		arms[i].setup(id, _length, RADII[index], 1.0 if i == 0 else -1.0)
	if hair:
		hair.set_powered(powered, instant)
	regalia.equip(actor.power_slots, instant)
	if powered and not was and not instant and fusion == &"":
		_special(&"power_up")
	_phase()


func _phase() -> void:
	_phased = actor.phasing
	for obj: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		obj.transparency = 0.6 if _phased else 0.0


func _special(clip: StringName) -> void:
	animator.play(clip, 0.08)
	_special_time = animator.get_animation(clip).length - 0.09


func _process(delta: float) -> void:
	if _phased != actor.phasing:
		_phase()
	var next: StringName = actor.powers.fusion_def.id if actor.powers.fusion_def != null else &""
	if fusion != next:
		fusion = next
		regalia.fuse(fusion)
		if fusion != &"":
			_special(&"high_five")
	if actor.knocked_out:
		_special_time = 0
		animator.pause()
		return
	if _special_time > 0:
		_special_time -= delta
		return
	var clip: StringName = &"idle"
	if absf(actor.velocity.y) > 0.15:
		clip = &"jump"
	elif actor.velocity.length_squared() > 0.09:
		clip = &"run"
	if animator.assigned_animation != clip:
		animator.play(clip, 0.1)
	elif not animator.is_playing() and clip != &"jump":
		animator.play(clip)
