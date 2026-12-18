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
const PEEK_TILT: float = 0.25 ## radians about the forward axis at full lean
const RADII := [0.071, 0.113, 0.076, 0.061]
## Quaternius UAL locomotion clips retargeted per hero (tools/anim/retarget_ual.gd); optional, same order as MODELS.
const LOCO_LIBS: Array[String] = [
	"res://assets/anims/crew_locomotion_showoff.res",
	"res://assets/anims/crew_locomotion_heavy.res",
	"res://assets/anims/crew_locomotion_menace.res",
	"res://assets/anims/crew_locomotion_professional.res",
]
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
var pose: CrewPose ## procedural layer after the clips (lead, arm swing, hips/IK, torso), fed from PlayerFeel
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
	CrewVisual.add_locomotion_clips(animator, LOCO_LIBS[index])
	for c: StringName in Gait.REAL_CLIPS:
		if has_clip(c):
			_authored[c] = float(animator.get_animation(c).get_meta(&"authored_speed", 0.0))
	for clip: StringName in [&"idle", &"run", &"walk", &"jog", &"sprint", &"fall", &"crouch_idle", &"crouch_walk", &"knocked_out"]:
		if animator.has_animation(clip):
			animator.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	var hero: MeshInstance3D = model.find_child("Hero", true, false) as MeshInstance3D
	if hero != null:
		CrewVisual.relax_shoulder_weights(hero, skeleton)
	pose = CrewPose.new()
	pose.name = "CrewPose"
	skeleton.add_child(pose)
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


## Tilt the whole model about its forward axis when peeking out of cover (Player.lean is replicated, so every peer sees it).
func _apply_peek_tilt(delta: float) -> void:
	if model == null or actor == null:
		return
	var want: float = -clampf(actor.lean, -1.0, 1.0) * PEEK_TILT if not actor.knocked_out else 0.0
	model.rotation.z = lerpf(model.rotation.z, want, 1.0 - exp(-12.0 * delta))


func _special(clip: StringName) -> void:
	animator.speed_scale = 1.0
	animator.play(clip, 0.08)
	_special_time = animator.get_animation(clip).length - 0.09


func _process(delta: float) -> void:
	_apply_peek_tilt(delta)
	if pose != null:
		pose.active = not actor.knocked_out
		pose.special = _special_time > 0.0
		if pose.special:
			_run_w = 0.0
			pose.run_weight = 0.0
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
# Clip names the system picks up (all optional, each falls back to what exists): walk jog sprint start stop turn_180
# jump_start fall land_soft land_hard crouch_idle crouch_walk slide mantle. walk/jog/sprint/crouch_idle/crouch_walk/
# jump_start/fall/land_hard/slide come from the Quaternius UAL libraries in assets/anims (add_locomotion_clips); the
# glbs' own `run` stays the fallback and the fast-crouch clip. Each ground clip plays at speed / its measured authored
# speed so the feet match the ground; lean, upper-body lead, landing knee bend and IK stay procedural (CrewPose).
const ONE_SHOT_MIN_SPEED := {&"stop": 5.0}
var _loco: StringName = &"idle"
var _grounded_prev := true
var _air_time := 0.0
var _shot_left := 0.0
var _shot_clip: StringName = &""
var _speed_prev := 0.0
var _was_down := false
var _air_pos := 0.12 ## normalised time shown in the jump clip (follows Gait.air_clip_pos)
var _run_w := 0.0 ## smoothed run-layer weight for CrewPose
var _amp := 1.0 ## smoothed stride amplitude for CrewPose
var _authored: Dictionary = {} ## clip -> measured authored ground speed (m/s) from the library metadata
var crouch_clip_w := 0.0 ## 0..1 smoothed: a real crouch clip is playing, so PlayerFeel's procedural crouch is faded out


## Add the hero's retargeted locomotion clips to the model's default animation library (the imported library is
## shared by every instance of the glb, so this runs once per model). Clips the glb already has are kept.
## Returns the names added.
static func add_locomotion_clips(ap: AnimationPlayer, path: String) -> Array[StringName]:
	var added: Array[StringName] = []
	if ap == null or path == "" or not ResourceLoader.exists(path) or not ap.has_animation_library(&""):
		return added
	var lib: AnimationLibrary = load(path) as AnimationLibrary
	var dst: AnimationLibrary = ap.get_animation_library(&"")
	if lib == null:
		return added
	for n: StringName in lib.get_animation_list():
		if not dst.has_animation(n):
			dst.add_animation(n, lib.get_animation(n))
			added.append(n)
	return added


func has_clip(clip: StringName) -> bool:
	return animator != null and animator.has_animation(clip)


func _locomotion(delta: float) -> void:
	var m: MovementTuning = actor.tuning
	var feel: PlayerFeel = actor.feel
	var grounded: bool = feel.grounded if feel != null else actor.is_on_floor()
	var speed: float = Vector2(actor.velocity.x, actor.velocity.z).length() / MovementTuning.speed_scale_for(actor.body_scale)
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
			_feed_pose(_shot_clip, speed, delta)
			return
	var hard_land: bool = _air_time > m.land_clip_air_time and has_clip(&"land_hard")
	if grounded and not _grounded_prev and (hard_land or has_clip(&"land_soft")) and speed < 3.0:
		_start_shot(&"land_hard" if hard_land else &"land_soft", 0.1)
	elif grounded and _grounded_prev and speed < 1.0 and _speed_prev > ONE_SHOT_MIN_SPEED[&"stop"] and has_clip(&"stop"):
		_start_shot(&"stop", 0.12)
	elif grounded and speed < 1.0 and _speed_prev < 1.0 and has_clip(&"turn_180") and feel != null and not actor.crouching \
			and absf(angle_difference(actor.rotation.y, actor.face_yaw_target)) > 2.2 and actor.is_multiplayer_authority():
		_start_shot(&"turn_180", 0.1)
	_grounded_prev = grounded
	_air_time = 0.0 if grounded else _air_time + delta
	_speed_prev = speed
	if _shot_left > 0.0:
		_feed_pose(_shot_clip, speed, delta)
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
		var pick: Dictionary = Gait.pick_ground(speed, actor.crouching, have, m, _loco, _authored)
		clip = pick["clip"]
		rate = pick["rate"]
	var fade: float = m.xfade_air if clip in [&"jump", &"jump_start", &"fall", &"mantle"] else Gait.crossfade_time(animator.assigned_animation, clip, m)
	if animator.assigned_animation != clip:
		_play_loop(clip, fade)
	elif not animator.is_playing() and clip != &"jump":
		animator.play(clip)
	animator.speed_scale = rate
	if clip == &"jump":
		# The one `jump` clip is posed from the vertical speed (push-off, tuck at the apex, legs reaching down when
		# falling) instead of the clock, so long falls never end in the standing pose mid-air.
		var v0: float = m.jump_velocity * MovementTuning.jump_scale_for(actor.body_scale)
		var want: float = Gait.air_clip_pos(actor.velocity.y, v0)
		_air_pos = 0.12 if _loco != &"jump" else lerpf(_air_pos, want, 1.0 - exp(-10.0 * delta))
		animator.seek(_air_pos * animator.get_animation(&"jump").length, false)
	_loco = clip
	_feed_pose(clip, speed, delta)


## Inputs for CrewPose from the replicated state (every peer computes the same pose).
func _feed_pose(clip: StringName, speed: float, delta: float) -> void:
	if pose == null:
		return
	var m: MovementTuning = actor.tuning
	var feel: PlayerFeel = actor.feel
	var running: bool = clip == &"run"
	var real: bool = clip in Gait.REAL_CLIPS
	crouch_clip_w = move_toward(crouch_clip_w, 1.0 if clip in [&"crouch_idle", &"crouch_walk"] else 0.0, delta / maxf(m.xfade_loco, 0.01))
	_run_w = lerpf(_run_w, 1.0 if running else 0.0, 1.0 - exp(-12.0 * delta))
	if running and animator.current_animation_length > 0.0:
		pose.phase = animator.current_animation_position / animator.current_animation_length
	# Short strides below the clip's slowest rate; back to full amplitude only once the run has faded out.
	var amp: float = Gait.stride_amp(speed, m.run_clip_speed, m.run_rate_min) if (running or _run_w > 0.05) else 1.0
	_amp = lerpf(_amp, amp, 1.0 - exp(-14.0 * delta))
	pose.stride_amp = _amp
	pose.run_weight = _run_w
	pose.speed = speed
	# Carrying or turning hard: the arms swing less (they hold the load / balance the turn).
	# Real clips keep most of their own arm swing; the cap still guards the shoulder cap (no clavicle weights).
	var swing: float = 0.85 if real else 0.62
	pose.arm_swing_max = deg_to_rad(45.0 if real else 34.0)
	if actor.carried_id != &"":
		swing = 0.3
	if feel != null:
		swing *= clampf(1.0 - absf(feel.lead_yaw) * 0.6, 0.55, 1.0)
		pose.lead_yaw = feel.lead_yaw
		# The real crouch clips already crouch, and land_hard already absorbs the landing: drop those procedural parts.
		var land_k: float = 1.0 if clip == &"land_hard" else 0.0
		pose.hips_drop = maxf(feel.hips_drop - feel.crouch_drop_part * crouch_clip_w - feel.land_drop_part * land_k, 0.0)
		pose.torso_pitch = feel.torso_pitch - feel.crouch_torso_part * crouch_clip_w - feel.land_torso_part * land_k
		pose.head_counter = feel.body_lean
		pose.arm_raise = feel.arm_raise
	pose.arm_swing = swing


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


## The crew rigs (tools/blender/rig_meshy.py) have no clavicle weights and skin the shoulder cap to UpperArm up to
## ~9 cm above the shoulder joint, so every arm swing rotates the top of the shoulder off the torso (the "popping"
## shoulder). Move most of that UpperArm weight above the joint onto Chest, fading out toward the outside of the
## arm so the deltoid still follows the arm. Done once per mesh in the RenderingServer skin buffer (keeps LODs);
## returns the new skin buffer (16 bytes a vertex: 4 x u16 bind index, 4 x unorm16 weight), or an empty one when
## the mesh is not that rig or was already done.
static func relax_shoulder_weights(mi: MeshInstance3D, sk: Skeleton3D) -> PackedByteArray:
	var mesh: ArrayMesh = mi.mesh as ArrayMesh
	var skin: Skin = mi.skin
	if mesh == null or skin == null or mesh.has_meta(&"shoulders_relaxed") or mesh.get_surface_count() != 1:
		return PackedByteArray()
	mesh.set_meta(&"shoulders_relaxed", true)
	var bind: Dictionary = {}
	for b: int in skin.get_bind_count():
		bind[String(skin.get_bind_name(b))] = b
	if not (bind.has("Chest") and bind.has("RightUpperArm") and bind.has("LeftUpperArm")) or sk.find_bone(&"RightShoulder") < 0:
		return PackedByteArray() # a different rig: leave it alone
	var surf: Dictionary = RenderingServer.mesh_get_surface(mesh.get_rid(), 0)
	var data: PackedByteArray = surf.get("skin_data", PackedByteArray())
	var verts: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	if verts.size() == 0 or data.size() != verts.size() * 16:
		return PackedByteArray()
	var chest: int = bind["Chest"]
	var shoulder_bind: int = bind.get("RightShoulder", -1)
	var arms: Dictionary = {
		bind["RightUpperArm"]: sk.get_bone_global_rest(sk.find_bone(&"RightUpperArm")).origin,
		bind["LeftUpperArm"]: sk.get_bone_global_rest(sk.find_bone(&"LeftUpperArm")).origin,
	}
	var size: float = absf((arms[bind["RightUpperArm"]] as Vector3).y) / 1.391 # shoulder height relative to showoff
	var changed: int = 0
	for i: int in verts.size():
		var o: int = i * 16
		var slot: int = -1
		var joint: Vector3 = Vector3.ZERO
		for k: int in 4:
			var bi: int = data.decode_u16(o + k * 2)
			if bi == shoulder_bind and data.decode_u16(o + 8 + k * 2) > 0:
				slot = -2 # the rig weights its clavicle after all: not the rig this fixes
				break
			if arms.has(bi) and data.decode_u16(o + 8 + k * 2) > 0:
				slot = k
				joint = arms[bi]
		if slot == -2:
			return PackedByteArray()
		if slot < 0:
			continue
		var v: Vector3 = verts[i]
		var h: float = (v.y - joint.y) / size
		if h <= 0.0 or signf(v.x) != signf(joint.x):
			continue
		var outside: float = smoothstep(absf(joint.x), absf(joint.x) + 0.06 * size, absf(v.x))
		var keep: float = lerpf(lerpf(1.0, 0.3, smoothstep(0.0, 0.08, h)), 1.0, outside)
		if keep >= 0.999:
			continue
		var w: Array[float] = []
		var bones: Array[int] = []
		for k: int in 4:
			bones.append(data.decode_u16(o + k * 2))
			w.append(data.decode_u16(o + 8 + k * 2) / 65535.0)
		var moved: float = w[slot] * (1.0 - keep)
		w[slot] -= moved
		var cs: int = -1
		for k: int in 4:
			if bones[k] == chest and w[k] > 0.0:
				cs = k
		if cs < 0:
			# Chest is not among the four influences: replace the smallest other one (its weight goes to Chest too).
			var low: float = 2.0
			for k: int in 4:
				if k != slot and w[k] < low:
					low = w[k]
					cs = k
			moved += w[cs]
			w[cs] = 0.0
			bones[cs] = chest
		w[cs] += moved
		var total: float = w[0] + w[1] + w[2] + w[3]
		for k: int in 4:
			data.encode_u16(o + k * 2, bones[k])
			data.encode_u16(o + 8 + k * 2, int(round(w[k] / total * 65535.0)))
		changed += 1
	if changed > 0:
		RenderingServer.mesh_surface_update_skin_region(mesh.get_rid(), 0, 0, data)
	return data
