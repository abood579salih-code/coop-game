extends World
## Gray-box test room for every power and fusion. Spawn row at the south (z = 12), walls at z = 4, goal zones at z = 0.
## Columns (x): -9.5 phase wall | -7.5 vent (0.5 m) | 8.5 doodle wall (6..9) | 10 doorway (1 m) | 13.5 heavy door.
## Spawns: (-9.5,12) (-7.5,12) (8.5,12) (10,12): two pairs, 2 m / 1.5 m apart so a high-five works without walking.
## Phase floor (elevator) under the first two spawns, laser grid at x = 10, z = -6, crate for Stretch/Swap.
## Pedestals for all six powers at z = 7.5.

const WALL_T: float = 0.6

const BOXES: Array[Dictionary] = [
	{"name": "FloorN", "pos": Vector3(0, -0.5, -6), "size": Vector3(40, 1, 28), "color_name": "gray"},
	{"name": "FloorSW", "pos": Vector3(-16.5, -0.5, 12), "size": Vector3(7, 1, 8), "color_name": "gray"},
	{"name": "FloorSE", "pos": Vector3(7.5, -0.5, 12), "size": Vector3(25, 1, 8), "color_name": "gray"},
	{"name": "PhaseFloor", "pos": Vector3(-9, -0.2, 12), "size": Vector3(8, 0.4, 8), "color_name": "purple"},
	{"name": "LowerFloor", "pos": Vector3(0, -5.5, 0), "size": Vector3(40, 1, 40), "color_name": "dark"},
	{"name": "RailN", "pos": Vector3(0, 1.5, -20.25), "size": Vector3(40.5, 3, 0.5), "color_name": "navy"},
	{"name": "RailS", "pos": Vector3(0, 1.5, 16.25), "size": Vector3(40.5, 3, 0.5), "color_name": "navy"},
	{"name": "RailW", "pos": Vector3(-20.25, 1.5, -2), "size": Vector3(0.5, 3, 36.5), "color_name": "navy"},
	{"name": "RailE", "pos": Vector3(20.25, 1.5, -2), "size": Vector3(0.5, 3, 36.5), "color_name": "navy"},
	{"name": "WallFarW", "pos": Vector3(-16, 2.5, 4), "size": Vector3(8, 5, WALL_T), "color_name": "navy"},
	{"name": "PhaseWall", "pos": Vector3(-10.5, 2.5, 4), "size": Vector3(3, 5, WALL_T), "color_name": "purple"},
	{"name": "VentL", "pos": Vector3(-8.375, 2.5, 4), "size": Vector3(1.25, 5, WALL_T), "color_name": "navy"},
	{"name": "VentR", "pos": Vector3(-6.625, 2.5, 4), "size": Vector3(1.25, 5, WALL_T), "color_name": "navy"},
	{"name": "VentTop", "pos": Vector3(-7.5, 2.75, 4), "size": Vector3(0.5, 4.5, WALL_T), "color_name": "navy"},
	{"name": "WallMid", "pos": Vector3(0, 2.5, 4), "size": Vector3(12, 5, WALL_T), "color_name": "navy"},
	{"name": "WallPostA", "pos": Vector3(9.25, 2.5, 4), "size": Vector3(0.5, 5, WALL_T), "color_name": "navy"},
	{"name": "DoorLintel", "pos": Vector3(10, 3.7, 4), "size": Vector3(1, 2.6, WALL_T), "color_name": "navy"},
	{"name": "WallPostB", "pos": Vector3(11.25, 2.5, 4), "size": Vector3(1.5, 5, WALL_T), "color_name": "navy"},
	{"name": "WallFarE", "pos": Vector3(17.5, 2.5, 4), "size": Vector3(5, 5, WALL_T), "color_name": "navy"},
]
const PEDESTALS: Array[Dictionary] = [
	{"power": &"shrink", "x": -5.0}, {"power": &"grow", "x": -3.0}, {"power": &"stretch", "x": -1.0},
	{"power": &"phase", "x": 1.0}, {"power": &"swap", "x": 3.0}, {"power": &"doodle", "x": 5.0},
]
const ZONES: Array[Dictionary] = [
	{"name": "phase_end", "pos": Vector3(-9.5, 1.5, 0), "size": Vector3(4, 3, 3)},
	{"name": "vent_end", "pos": Vector3(-7.5, 1.5, 0), "size": Vector3(2, 3, 3)},
	{"name": "doodle_end", "pos": Vector3(7.5, 1.5, 0), "size": Vector3(4, 3, 3)},
	{"name": "door_end", "pos": Vector3(10, 1.5, 0), "size": Vector3(2, 3, 3)},
	{"name": "heavy_end", "pos": Vector3(13.5, 1.5, 0), "size": Vector3(2, 3, 3)},
	{"name": "rocket_end", "pos": Vector3(10, 1.5, -11), "size": Vector3(4, 3, 4)},
	{"name": "lower_room", "pos": Vector3(-9, -3.5, 12), "size": Vector3(8, 3, 8)},
]


func _build() -> void:
	var geo: Node3D = LevelBuilder.build(self, BOXES)
	geo.get_node("PhaseWall").add_to_group(&"phaseable")
	geo.get_node("PhaseFloor").add_to_group(&"phase_floor")

	var doodle: DoodleWall = DoodleWall.create("DoodleWall", 3, 5, WALL_T, "gold")
	doodle.position = Vector3(7.5, 0, 4)
	add_child(doodle)

	var door: HeavyDoor = HeavyDoor.create("vault_door_heavy", Vector3(3, 5, WALL_T), Vector3(3.2, 0, 0))
	door.position = Vector3(13.5, 2.5, 3.35)
	add_child(door)

	add_child(LaserGrid.create("LaserGrid", Vector3(4, 3, 1)))
	get_node("LaserGrid").position = Vector3(10, 1.5, -6)

	for def: Dictionary in PEDESTALS:
		var ped: PowerPedestal = PowerPedestal.new()
		ped.power_id = def["power"]
		ped.name = "Pedestal_%s" % String(def["power"])
		ped.position = Vector3(float(def["x"]), 0, 7.5)
		add_child(ped)

	for z: Dictionary in ZONES:
		var area: LabZone = LabZone.new()
		area.name = String(z["name"])
		area.position = z["pos"]
		var cs: CollisionShape3D = CollisionShape3D.new()
		var box: BoxShape3D = BoxShape3D.new()
		box.size = z["size"]
		cs.shape = box
		area.add_child(cs)
		add_child(area)

	_add_crate(Vector3(0, 0.6, -8))


func _add_crate(pos: Vector3) -> void:
	var crate: RigidBody3D = RigidBody3D.new()
	crate.name = "Crate"
	crate.position = pos
	crate.mass = 8.0
	crate.add_to_group(&"stretchable")
	crate.add_to_group(&"swappable")
	var cs: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(1.2, 1.2, 1.2)
	cs.shape = box
	crate.add_child(cs)
	var mi: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = box.size
	mi.mesh = bm
	mi.material_override = Mats.get_mat("orange")
	crate.add_child(mi)
	# Host simulates, clients just follow the replicated transform.
	var sync: MultiplayerSynchronizer = MultiplayerSynchronizer.new()
	sync.name = "Sync"
	var cfg: SceneReplicationConfig = SceneReplicationConfig.new()
	for prop: String in [".:position", ".:rotation"]:
		cfg.add_property(NodePath(prop))
		cfg.property_set_replication_mode(NodePath(prop), SceneReplicationConfig.REPLICATION_MODE_ALWAYS)
	sync.replication_config = cfg
	crate.add_child(sync)
	add_child(crate)
	if not Net.is_host():
		crate.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
		crate.freeze = true


## Logs whenever a player enters, on every peer (so tests can check both sides saw the same thing).
class LabZone extends Area3D:
	func _ready() -> void:
		body_entered.connect(func(b: Node3D) -> void:
			var p: Player = b as Player
			if p != null:
				Log.event("lab_zone", {"zone": String(name), "id": p.peer_id}))
