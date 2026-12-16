extends SceneTree
## Retargets Quaternius Universal Animation Library (UAL1/UAL2 Standard, CC0) locomotion clips onto the 19-bone crew
## rig (tools/blender/rig_meshy.py) and saves one AnimationLibrary per hero to game/assets/anims/.
##
## The source FBX files are NOT in the repo (about 24 MB each). To rebuild:
##   mkdir -p /tmp/ual_proj/src /tmp/ual_proj/crew && echo 'config_version=5' > /tmp/ual_proj/project.godot
##   curl -L -o /tmp/ual_proj/src/UAL1_Standard.fbx https://raw.githubusercontent.com/IAFahim/humanoid-clips/main/com.humanoid.clips/Models/UAL1_Standard.fbx
##   curl -L -o /tmp/ual_proj/src/UAL2_Standard.fbx https://raw.githubusercontent.com/IAFahim/humanoid-clips/main/com.humanoid.clips/Models/UAL2_Standard.fbx
##   cp game/assets/models/crew/*.glb /tmp/ual_proj/crew/
##   (cd /tmp/ual_proj && godot --headless --import)
##   (cd /tmp/ual_proj && godot --headless -s <repo>/tools/anim/retarget_ual.gd -- <repo>/game/assets/anims)
##
## Method: world-space delta retarget. Both rigs face -Z with Y up once the FBX Armature node's basis is applied.
## For every mapped bone, the source's world rotation change away from a reference pose is copied onto the target's
## rest: G_t(t) = G_s(t) * (C * R_s)^-1 * R_t, where C swings the source rest bone direction onto the target rest
## bone direction (the source rests in a T-pose, the crew in an A-pose, so without C the arms would hang 45 degrees
## off). Hips translation is scaled by the hip-height ratio; ground clips get a constant vertical offset so the
## lowest foot reaches the rig's rest foot height. Each clip stores its measured ground speed (m/s at the hero's own
## scale, from the stance foot's backward speed) as metadata `authored_speed`.

const HEROES: Array[String] = ["showoff", "heavy", "menace", "professional"]
## crew clip name -> [source file, source clip, loop, trim start (s), trim end (s, 0 = to the end), kind, speed]
## kind: "ground" = constant hips offset so the lowest foot touches the floor; "air" = hips never rise above the rest
## height (the body already flies with physics; the clip only poses the limbs); "" = as authored.
## speed: 0 = measure the authored ground speed from the stance foot; -1 = the jog's stride per cycle at this
## clip's cycle length. The UAL `Sprint` holds the planted ankle still and then sweeps it in two frames, so its
## stance cannot be measured; its foot spread matches the jog's (1.09 vs 1.15 m), so for showoff
## 5.1 m/s x 0.933 s / 0.667 s = 7.1 m/s.
const CLIPS := {
	&"walk": ["UAL1", "Walk", true, 0.0, 0.0, "ground", 0.0],
	&"jog": ["UAL1", "Jog_Fwd", true, 0.0, 0.0, "ground", 0.0],
	&"sprint": ["UAL1", "Sprint", true, 0.0, 0.0, "ground", -1.0],
	&"crouch_idle": ["UAL1", "Crouch_Idle", true, 0.0, 0.0, "ground", 0.0],
	&"crouch_walk": ["UAL1", "Crouch_Fwd", true, 0.0, 0.0, "ground", 0.0],
	# Jump_Start opens in a 40 cm crouch that is over by 0.07 s; the take-off crouch stays procedural (PlayerFeel).
	&"jump_start": ["UAL1", "Jump_Start", false, 0.067, 0.8, "air", 0.0],
	&"fall": ["UAL1", "Jump", true, 0.0, 0.0, "air", 0.0],
	# Jump_Land drops the hips 50 cm: used only for long falls; ordinary landings keep the procedural knee bend.
	&"land_hard": ["UAL1", "Jump_Land", false, 0.0, 0.9, "", 0.0],
	&"slide": ["UAL2", "Slide", true, 0.0, 0.0, "", 0.0],
}
## crew bone -> [source bone, source bone the direction points at, crew bone the direction points at]
## (an empty direction pair means: reuse the parent's reference correction).
const MAP := {
	&"Hips": ["pelvis", "spine_03", "Chest"],
	&"Spine": ["spine_01", "spine_03", "Chest"],
	&"Chest": ["spine_03", "neck_01", "Neck"],
	&"Neck": ["neck_01", "Head", "Head"],
	&"Head": ["Head", "", ""],
	&"RightShoulder": ["clavicle_r", "upperarm_r", "RightUpperArm"],
	&"RightUpperArm": ["upperarm_r", "lowerarm_r", "RightLowerArm"],
	&"RightLowerArm": ["lowerarm_r", "hand_r", "RightHand"],
	&"RightHand": ["hand_r", "", ""],
	&"LeftShoulder": ["clavicle_l", "upperarm_l", "LeftUpperArm"],
	&"LeftUpperArm": ["upperarm_l", "lowerarm_l", "LeftLowerArm"],
	&"LeftLowerArm": ["lowerarm_l", "hand_l", "LeftHand"],
	&"LeftHand": ["hand_l", "", ""],
	&"RightUpperLeg": ["thigh_r", "calf_r", "RightLowerLeg"],
	&"RightLowerLeg": ["calf_r", "foot_r", "RightFoot"],
	&"RightFoot": ["foot_r", "", ""],
	&"LeftUpperLeg": ["thigh_l", "calf_l", "LeftLowerLeg"],
	&"LeftLowerLeg": ["calf_l", "foot_l", "LeftFoot"],
	&"LeftFoot": ["foot_l", "", ""],
}
const FPS := 30.0
const SKEL_PATH := "CrewRig/Skeleton3D"


class Src:
	var sk: Skeleton3D
	var ap: AnimationPlayer
	var arm: Quaternion ## skeleton -> world (the FBX Armature node's basis)
	var rest_g: Array[Transform3D] = [] ## world-space global rest per bone


func _init() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var out_dir: String = args[0] if args.size() > 0 else "/tmp/ual_out"
	DirAccess.make_dir_recursive_absolute(out_dir)
	var src: Dictionary = {}
	var keep: Array[Node] = []
	for f: String in ["UAL1", "UAL2"]:
		var root: Node = (load("res://src/%s_Standard.fbx" % f) as PackedScene).instantiate()
		keep.append(root)
		var s := Src.new()
		s.sk = root.find_children("*", "Skeleton3D", true, false)[0]
		s.ap = root.find_children("*", "AnimationPlayer", true, false)[0]
		s.arm = _world_of(s.sk).basis.get_rotation_quaternion()
		var w: Transform3D = _world_of(s.sk)
		for i: int in s.sk.get_bone_count():
			s.rest_g.append(w * s.sk.get_bone_global_rest(i))
		src[f] = s
	for hero: String in HEROES:
		var model: Node = (load("res://crew/%s.glb" % hero) as PackedScene).instantiate()
		var tsk: Skeleton3D = model.find_children("*", "Skeleton3D", true, false)[0]
		var lib := AnimationLibrary.new()
		var report: PackedStringArray = []
		for clip: StringName in CLIPS:
			var spec: Array = CLIPS[clip]
			var a: Animation = _retarget(src[spec[0]], spec, tsk)
			if float(spec[6]) < 0.0 and lib.has_animation(&"jog"):
				var jog: Animation = lib.get_animation(&"jog")
				a.set_meta(&"authored_speed", snappedf(float(jog.get_meta(&"authored_speed")) * jog.length / a.length, 0.01))
			lib.add_animation(clip, a)
			report.append("%s %.2fs v=%.2f" % [clip, a.length, float(a.get_meta(&"authored_speed", 0.0))])
		var path: String = out_dir.path_join("crew_locomotion_%s.res" % hero)
		var err: int = ResourceSaver.save(lib, path, ResourceSaver.FLAG_COMPRESS)
		print(hero, " -> ", path, " err=", err, " | ", ", ".join(report))
		model.free()
	for n: Node in keep:
		n.free()
	quit()


static func _world_of(n: Node) -> Transform3D:
	var t := Transform3D.IDENTITY
	while n != null and n is Node3D:
		t = (n as Node3D).transform * t
		n = n.get_parent()
	return t


## Source world-space global transforms of every bone at time `t`.
static func _src_pose(s: Src, a: Animation, tracks: Dictionary, t: float) -> Array[Transform3D]:
	var sk: Skeleton3D = s.sk
	var out: Array[Transform3D] = []
	var w: Transform3D = _world_of(sk)
	var local: Array[Transform3D] = []
	for i: int in sk.get_bone_count():
		var r: Transform3D = sk.get_bone_rest(i)
		var q: Quaternion = r.basis.get_rotation_quaternion()
		var p: Vector3 = r.origin
		var n: String = sk.get_bone_name(i)
		if tracks.has(n + ":rot"):
			q = a.rotation_track_interpolate(tracks[n + ":rot"], t)
		if tracks.has(n + ":pos"):
			p = a.position_track_interpolate(tracks[n + ":pos"], t)
		local.append(Transform3D(Basis(q), p))
	for i: int in sk.get_bone_count():
		var par: int = sk.get_bone_parent(i)
		local[i] = (local[par] * local[i]) if par >= 0 else local[i]
	for i: int in sk.get_bone_count():
		out.append(w * local[i])
	return out


static func _arc(from: Vector3, to: Vector3) -> Quaternion:
	if from.length() < 0.0001 or to.length() < 0.0001:
		return Quaternion.IDENTITY
	return Quaternion(from.normalized(), to.normalized())


func _retarget(s: Src, spec: Array, tsk: Skeleton3D) -> Animation:
	var src_anim: Animation = s.ap.get_animation("Armature|" + String(spec[1]))
	var tracks: Dictionary = {}
	for i: int in src_anim.get_track_count():
		var bn: String = String(src_anim.track_get_path(i)).get_slice(":", 1)
		match src_anim.track_get_type(i):
			Animation.TYPE_ROTATION_3D: tracks[bn + ":rot"] = i
			Animation.TYPE_POSITION_3D: tracks[bn + ":pos"] = i
	var sk: Skeleton3D = s.sk
	# Reference corrections C per crew bone (world-space swing from source rest direction to crew rest direction).
	var corr: Dictionary = {}
	var t_rest_g: Dictionary = {}
	for b: StringName in MAP:
		t_rest_g[b] = tsk.get_bone_global_rest(tsk.find_bone(b))
	for b: StringName in MAP:
		var m: Array = MAP[b]
		if m[1] == "":
			corr[b] = corr[tsk.get_bone_name(tsk.get_bone_parent(tsk.find_bone(b)))]
			continue
		var sd: Vector3 = s.rest_g[sk.find_bone(m[1])].origin - s.rest_g[sk.find_bone(m[0])].origin
		var td: Vector3 = (t_rest_g[m[2]] as Transform3D).origin - (t_rest_g[b] as Transform3D).origin
		corr[b] = _arc(sd, td)
	var pelvis: int = sk.find_bone("pelvis")
	var src_hip_h: float = s.rest_g[pelvis].origin.y
	var t_hips: int = tsk.find_bone(&"Hips")
	var t_hip_rest: Vector3 = tsk.get_bone_global_rest(t_hips).origin
	var k: float = t_hip_rest.y / src_hip_h
	var start: float = float(spec[3])
	var end: float = float(spec[4]) if float(spec[4]) > 0.0 else src_anim.length
	var n: int = maxi(1, int(round((end - start) * FPS)))
	var length: float = n / FPS
	# Sample all frames as crew-local rotations + hips position.
	var frames: Array = []
	for f: int in n + 1:
		var t: float = minf(start + f * (end - start) / n, src_anim.length)
		var g: Array[Transform3D] = _src_pose(s, src_anim, tracks, t)
		var tg: Dictionary = {}
		var rot: Dictionary = {}
		for i: int in tsk.get_bone_count():
			var b: StringName = tsk.get_bone_name(i)
			var m: Array = MAP[b]
			var si: int = sk.find_bone(m[0])
			var gs: Quaternion = g[si].basis.get_rotation_quaternion()
			var rs: Quaternion = s.rest_g[si].basis.get_rotation_quaternion()
			var rt: Quaternion = (t_rest_g[b] as Transform3D).basis.get_rotation_quaternion()
			tg[b] = (gs * ((corr[b] as Quaternion) * rs).inverse() * rt).normalized()
			var par: int = tsk.get_bone_parent(i)
			rot[b] = ((tg[tsk.get_bone_name(par)] as Quaternion).inverse() * tg[b]).normalized() if par >= 0 else tg[b]
		var hp: Vector3 = t_hip_rest + (g[pelvis].origin - s.rest_g[pelvis].origin) * k
		if spec[5] == "air":
			hp.y = minf(hp.y, t_hip_rest.y)
		frames.append({"rot": rot, "hips": hp})
	# Ground clips: constant vertical offset so the lowest foot touches the rest foot height.
	var foot_rest_h: float = tsk.get_bone_global_rest(tsk.find_bone(&"RightFoot")).origin.y
	var feet: Array = []
	var min_h: float = 99.0
	for fr: Dictionary in frames:
		var fp: Dictionary = _crew_feet(tsk, fr)
		feet.append(fp)
		min_h = minf(min_h, minf(fp["R"].y, fp["L"].y))
	var dy: float = (foot_rest_h - min_h) if spec[5] == "ground" else 0.0
	# Authored ground speed: for each foot, the backward distance it covers while within 3 cm of its own lowest
	# point, over the time it spends there (the stance sweep; a planted foot slides toward +Z as the rig faces -Z).
	var dist: float = 0.0
	var time: float = 0.0
	for side: String in ["R", "L"]:
		var low: float = 99.0
		for fp: Dictionary in feet:
			low = minf(low, (fp[side] as Vector3).y)
		for f: int in n:
			var p0: Vector3 = feet[f][side]
			var p1: Vector3 = feet[f + 1][side]
			if p0.y - low < 0.03 and p1.y - low < 0.03:
				dist += p1.z - p0.z
				time += 1.0 / FPS
	var speed: float = float(spec[6]) if float(spec[6]) > 0.0 else (dist / time if time > 0.0 and spec[5] == "ground" else 0.0)
	var a := Animation.new()
	a.length = length
	a.loop_mode = Animation.LOOP_LINEAR if bool(spec[2]) else Animation.LOOP_NONE
	a.set_meta(&"authored_speed", snappedf(maxf(speed, 0.0), 0.01))
	a.set_meta(&"source", "Quaternius UAL %s / %s (CC0)" % [spec[0], spec[1]])
	var pt: int = a.add_track(Animation.TYPE_POSITION_3D)
	a.track_set_path(pt, NodePath(SKEL_PATH + ":Hips"))
	var rtracks: Dictionary = {}
	for i: int in tsk.get_bone_count():
		var b: StringName = tsk.get_bone_name(i)
		var tr: int = a.add_track(Animation.TYPE_ROTATION_3D)
		a.track_set_path(tr, NodePath(SKEL_PATH + ":" + String(b)))
		rtracks[b] = tr
	for f: int in n + 1:
		var t: float = f / FPS
		var fr: Dictionary = frames[f]
		a.position_track_insert_key(pt, t, fr["hips"] + Vector3(0, dy, 0))
		for b: StringName in rtracks:
			a.rotation_track_insert_key(rtracks[b], t, fr["rot"][b])
	return a


## Crew foot joint positions (model space) for one sampled frame (forward kinematics on the crew rest offsets).
static func _crew_feet(tsk: Skeleton3D, fr: Dictionary) -> Dictionary:
	var g: Dictionary = {}
	for i: int in tsk.get_bone_count():
		var b: StringName = tsk.get_bone_name(i)
		var par: int = tsk.get_bone_parent(i)
		var local := Transform3D(Basis(fr["rot"][b] as Quaternion), fr["hips"] if par < 0 else tsk.get_bone_rest(i).origin)
		g[i] = (g[par] as Transform3D) * local if par >= 0 else local
	return {"R": (g[tsk.find_bone(&"RightFoot")] as Transform3D).origin, "L": (g[tsk.find_bone(&"LeftFoot")] as Transform3D).origin}
