class_name CrewVisual
extends Node3D
## Rigged hero model (GPT's Meshy crew), child of the player's Body node. Body still owns scale, knockout tilt and
## Big Guy hiding; PlayerFeel scales/leans this node and NetInterpolator moves Body. One model per color_index so every
## peer picks the same one. The player's canonical colour shows through a rim overlay (PlayerReadability) and the
## name label; the single-texture models are not repainted.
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
var model: Node3D
var lead: UpperBodyLead ## upper-body turn lead, fed from PlayerFeel.lead_yaw
var _phased := false
var view_fade := 0.0 ## camera-proximity transparency from Player.set_view_fade; combined with Phase by max()
var _special_time := 0.0
var _length: float
var _on_screen := true


## Returns false (and leaves nothing behind) if the model could not be loaded, so Player keeps its capsule.
func setup(player: Player) -> bool:
	actor = player
	index = posmod(actor.color_index, MODELS.size())
	name = "Crew"
	position.y = -0.9
	model = MODELS[index].instantiate() as Node3D if MODELS[index] != null else null
	if model == null:
		return false
	animator = model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	var skeletons: Array[Node] = model.find_children("*", "Skeleton3D", true, false)
	if animator == null or skeletons.is_empty() or not animator.has_animation(&"idle"):
		model.free()
		return false
	add_child(model)
	skeleton = skeletons[0] as Skeleton3D
	for clip: StringName in [&"idle", &"run", &"walk", &"jog", &"sprint", &"fall", &"crouch_idle", &"crouch_walk", &"knocked_out"]:
		if animator.has_animation(clip):
			animator.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	lead = UpperBodyLead.new()
	lead.name = "UpperBodyLead"
	skeleton.add_child(lead)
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
	# Rim light in the player's colour on the hero body mesh only (extras are tiny and unshadowed).
	PlayerReadability.apply(model, Mats.player_mat(actor.color_index).albedo_color)
	CharacterQuality.apply(model, &"crew")
	if DisplayServer.get_name() != "headless":
		# Off-screen players do not need skeleton updates.
		var vis := VisibleOnScreenNotifier3D.new()
		vis.aabb = AABB(Vector3(-1.2, 0.0, -1.2), Vector3(2.4, 2.2, 2.4))
		vis.screen_entered.connect(_set_on_screen.bind(true))
		vis.screen_exited.connect(_set_on_screen.bind(false))
		add_child(vis)
	return true


func _set_on_screen(on: bool) -> void:
	_on_screen = on
	animator.active = on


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
	set_phase(actor.phasing)


## Phase: 60% see-through on every piece (called by Player.phasing and after outfit changes).
func set_phase(on: bool) -> void:
	_phased = on
	for obj: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		obj.transparency = maxf(0.6 if on else 0.0, view_fade)


## High-five pose, triggered by the host's high_five RPC (Player.play_high_five_anim) on every peer.
func play_high_five() -> void:
	if animator != null:
		_special(&"high_five")


func _special(clip: StringName) -> void:
	animator.speed_scale = 1.0
	animator.play(clip, 0.08)
	_special_time = animator.get_animation(clip).length - 0.09


func _process(delta: float) -> void:
	var next: StringName = actor.powers.fusion_def.id if actor.powers.fusion_def != null else &""
	if fusion != next:
		fusion = next
		regalia.fuse(fusion)
		if fusion != &"":
			_special(&"high_five")
	if actor.knocked_out:
		_special_time = 0
		_shot_left = 0.0
		_was_down = true
		if has_clip(&"knocked_out"):
			animator.speed_scale = 1.0
			if animator.assigned_animation != &"knocked_out":
				animator.play(&"knocked_out", 0.2)
		else:
			animator.pause()
		return
	if _was_down:
		_was_down = false
		animator.speed_scale = 1.0
		if has_clip(&"get_up"):
			_start_shot(&"get_up", 0.1)
		elif animator.assigned_animation != &"": 
			animator.play()
	if _special_time > 0:
		_special_time -= delta
		return
	if not _on_screen or not actor.is_visible_in_tree():
		return
	_locomotion(delta)


# --- locomotion ---------------------------------------------------------------
# Clip names the system picks up when GPT's task 019 lands (all optional, each falls back to what exists today):
# walk jog sprint start stop turn_180 jump_start fall land_soft land_hard crouch_idle crouch_walk slide mantle.
# Today only idle/run/jump exist: `run` is played at speed / run_clip_speed so the feet match the ground, slower for a
# walk and faster for a sprint; the body language (lean, start/stop pitch, upper-body lead, camera bob, dust) is procedural.
const ONE_SHOT_MIN_SPEED := {&"stop": 5.0}
var _loco: StringName = &"idle"
var _grounded_prev := true
var _air_time := 0.0
var _shot_left := 0.0
var _shot_clip: StringName = &""
var _speed_prev := 0.0
var _was_down := false


func has_clip(clip: StringName) -> bool:
	return animator != null and animator.has_animation(clip)


func _locomotion(delta: float) -> void:
	var m: MovementTuning = actor.tuning
	var feel: PlayerFeel = actor.feel
	var grounded: bool = feel.grounded if feel != null else actor.is_on_floor()
	var speed: float = Vector2(actor.velocity.x, actor.velocity.z).length() / MovementTuning.speed_scale_for(actor.body_scale)
	if lead != null:
		lead.yaw = feel.lead_yaw if feel != null else 0.0
	var have: Array = []
	for c: StringName in [&"walk", &"jog", &"sprint", &"crouch_idle", &"crouch_walk"]:
		if has_clip(c):
			have.append(c)
	# One-shots (stop, turn, land) finish, then locomotion resumes.
	if _shot_left > 0.0:
		_shot_left -= delta
		if actor.mantling or actor.sliding or not grounded or speed > 2.5:
			_shot_left = 0.0
		else:
			return
	if grounded and not _grounded_prev and has_clip(&"land_soft") and speed < 3.0:
		var hard: bool = _air_time > 0.75 and has_clip(&"land_hard")
		_start_shot(&"land_hard" if hard else &"land_soft", 0.1)
	elif grounded and _grounded_prev and speed < 1.0 and _speed_prev > ONE_SHOT_MIN_SPEED[&"stop"] and has_clip(&"stop"):
		_start_shot(&"stop", 0.12)
	elif grounded and speed < 1.0 and _speed_prev < 1.0 and has_clip(&"turn_180") and feel != null and not actor.crouching \
			and absf(angle_difference(actor.rotation.y, actor.face_yaw_target)) > 2.2 and actor.is_multiplayer_authority():
		_start_shot(&"turn_180", 0.1)
	_grounded_prev = grounded
	_air_time = 0.0 if grounded else _air_time + delta
	_speed_prev = speed
	if _shot_left > 0.0:
		return
	var clip: StringName
	var rate: float = 1.0
	if actor.mantling and has_clip(&"mantle"):
		clip = &"mantle"
	elif actor.sliding and has_clip(&"slide"):
		clip = &"slide"
	elif not grounded and absf(actor.velocity.y) > 0.15:
		if has_clip(&"fall") and (actor.velocity.y < 1.0 or not has_clip(&"jump_start")):
			clip = &"fall"
		elif has_clip(&"jump_start") and actor.velocity.y >= 1.0:
			clip = &"jump_start"
		else:
			clip = &"jump"
	elif actor.sliding or actor.mantling:
		clip = &"idle" # pose comes from PlayerFeel's pitch
	else:
		var pick: Dictionary = Gait.pick_ground(speed, actor.crouching, have, m, _loco)
		clip = pick["clip"]
		rate = pick["rate"]
	var fade: float = m.xfade_air if clip in [&"jump", &"jump_start", &"fall", &"mantle"] else m.xfade_loco
	if animator.assigned_animation != clip:
		_play_loop(clip, fade)
	elif not animator.is_playing() and clip != &"jump":
		animator.play(clip)
	animator.speed_scale = rate
	_loco = clip


func _start_shot(clip: StringName, fade: float) -> void:
	_shot_clip = clip
	var a: Animation = animator.get_animation(clip)
	animator.speed_scale = 1.0
	animator.play(clip, fade)
	_shot_left = a.length
	_loco = clip


## Crossfade to a looping clip, carrying the gait phase between two cyclic clips so the feet do not restart.
func _play_loop(clip: StringName, fade: float) -> void:
	var cyc: Array = [&"run", &"walk", &"jog", &"sprint", &"crouch_walk"]
	var phase: float = -1.0
	var cur: StringName = animator.assigned_animation
	if cur in cyc and clip in cyc and animator.current_animation_length > 0.0:
		phase = animator.current_animation_position / animator.current_animation_length
	animator.play(clip, fade)
	if phase >= 0.0:
		animator.seek(phase * animator.get_animation(clip).length, false)
