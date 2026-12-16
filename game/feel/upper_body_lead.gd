class_name UpperBodyLead
extends SkeletonModifier3D
## Turns the spine, chest and head about the vertical axis AFTER the animation has played, so the upper body is already
## facing where the hero is going while the hips catch up (turn-in-place lead, reverse pivot). Pure cosmetic: it only
## touches local bone rotations on the visual skeleton. `yaw` (radians) is set each frame by CrewVisual from PlayerFeel.

const SHARES := {&"Spine": 0.3, &"Chest": 0.4, &"Neck": 0.1, &"Head": 0.2}
var yaw: float = 0.0
var _bones: Array[int] = []
var _weights: Array[float] = []


func _ready() -> void:
	var sk: Skeleton3D = get_parent() as Skeleton3D
	if sk == null:
		return
	for n: StringName in SHARES:
		var i: int = sk.find_bone(n)
		if i >= 0:
			_bones.append(i)
			_weights.append(SHARES[n])


func _process_modification() -> void:
	if absf(yaw) < 0.002:
		return
	var sk: Skeleton3D = get_skeleton()
	if sk == null:
		return
	for j: int in _bones.size():
		var b: int = _bones[j]
		var parent: int = sk.get_bone_parent(b)
		var parent_rot: Quaternion = sk.get_bone_global_pose(parent).basis.get_rotation_quaternion() if parent >= 0 else Quaternion.IDENTITY
		var global_rot: Quaternion = sk.get_bone_global_pose(b).basis.get_rotation_quaternion()
		var twisted: Quaternion = Quaternion(Vector3.UP, yaw * _weights[j]) * global_rot
		sk.set_bone_pose_rotation(b, parent_rot.inverse() * twisted)
