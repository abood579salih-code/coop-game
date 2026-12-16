class_name LaserGrid
extends Area3D
## Host knocks out any player who touches it, unless they are a Pocket Rocket passenger (laser_immune_until_msec).

const KO_TIME: float = 4.0

var raises_alarm: bool = false ## level 01: walking through a laser also raises the alarm by one (docs/design/FUN_AND_DIFFICULTY.md 5b)
var max_alarm: int = 2


static func create(grid_name: String, size: Vector3) -> LaserGrid:
	var g: LaserGrid = LaserGrid.new()
	g.name = grid_name
	var cs: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	cs.shape = box
	g.add_child(cs)
	var mi: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.9, 0.1, 0.2, 0.35)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.emission_enabled = true
	mat.emission = Color(0.9, 0.1, 0.2)
	mi.material_override = mat
	g.add_child(mi)
	return g


func _ready() -> void:
	add_to_group(&"laser_grid")
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node3D) -> void:
	if not multiplayer.is_server():
		return
	var p: Player = body as Player
	if p == null:
		return
	if Time.get_ticks_msec() < p.laser_immune_until_msec:
		Log.event("laser_ignored", {"id": p.peer_id})
		return
	Log.event("laser_triggered", {"id": p.peer_id})
	Sfx.play_at(&"laser_zap", p.global_position)
	p.knock_out(KO_TIME)
	if raises_alarm:
		var laser_stats: RunStats = RunStats.of(get_tree())
		if laser_stats != null:
			laser_stats.add(p.peer_id, &"alarm_raised")
		GuardSetup.raise_alarm(mini(Game.alarm_level + 1, max_alarm))
