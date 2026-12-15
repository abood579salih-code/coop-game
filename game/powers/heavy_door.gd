class_name HeavyDoor
extends AnimatableBody3D
## "vault_door_heavy": a host-moved sliding door only a Grown player can push. Position replicates via a synchronizer.

const PUSH_STEP: float = 0.03 ## metres per accepted push request (requests come once per physics tick)

var slide: Vector3 = Vector3(3.2, 0, 0) ## travel from closed to open, local to the start position
var _start: Vector3 = Vector3.ZERO
var _t: float = 0.0
var _logged_quarter: int = 0


static func create(door_name: String, size: Vector3, slide_vec: Vector3) -> HeavyDoor:
	var d: HeavyDoor = HeavyDoor.new()
	d.name = door_name
	d.slide = slide_vec
	var cs: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	cs.shape = box
	d.add_child(cs)
	var mi: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = Mats.get_mat("red")
	d.add_child(mi)
	return d


func _ready() -> void:
	add_to_group(&"heavy")
	_start = position
	var sync: MultiplayerSynchronizer = MultiplayerSynchronizer.new()
	sync.name = "Sync"
	var cfg: SceneReplicationConfig = SceneReplicationConfig.new()
	cfg.add_property(NodePath(".:position"))
	cfg.property_set_replication_mode(NodePath(".:position"), SceneReplicationConfig.REPLICATION_MODE_ON_CHANGE)
	sync.replication_config = cfg
	add_child(sync)


@rpc("any_peer", "call_local", "unreliable")
func request_push() -> void:
	if not multiplayer.is_server():
		return
	var sender: int = multiplayer.get_remote_sender_id()
	if sender == 0:
		sender = 1
	var p: Player = null
	for n: Node in get_tree().get_nodes_in_group(&"players"):
		if (n as Player).peer_id == sender:
			p = n as Player
	if p == null or p.body_scale < 2.0 or p.global_position.distance_to(global_position) > 8.0:
		return
	if _t >= 1.0:
		return
	_t = minf(_t + PUSH_STEP / maxf(slide.length(), 0.01), 1.0)
	position = _start + slide * _t
	if _t >= 1.0:
		Sfx.play_at(&"door_open", global_position)
		Log.event("heavy_door_open", {"by": sender})
	elif int(_t * 4.0) > _logged_quarter:
		_logged_quarter = int(_t * 4.0)
		Log.event("heavy_door_moved", {"by": sender, "t": snappedf(_t, 0.01)})
