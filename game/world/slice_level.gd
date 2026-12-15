extends World
## Vertical-slice level: "what you do on the way in decides how you get out".
## RIDE_IN: street (z 0..60, spawn at z 56) with two plantable escapes. Entering the lair (z < -1) switches to CAPER.
## Lair (x -16..16, z -30..0): floor 1 (y 0) hall -> guard corridor -> back room with the ramp up; floor 2 (y 5) vault
## (z -20..-10) with the prize and the six power pedestals, and the landing (z -10..0) behind a wall; roof (y 10).
## The vault is sealed from the landing wall at z = -10: laser-guarded 1 m doorway (x 12), vent (x -8.5, Shrink),
## phase wall (x -16..-12, Phase), doodle wall (x -3..1, Doodle), heavy door (x 4..7, Grow); a swappable/stretchable crate
## beyond the laser (Swap, Stretch); phase floor patch in the vault floor drops to floor 1 (Phase). The landing holds the
## ramp to the roof and the zipline. Long way out: ramp down (x 12), west to the gap at x -12, east to the gap at x 12,
## west to the door. Extraction is on the street at (-6, 0, 42).
## Test helper (host or client with --test-log): --warps=t:x,y,z;t:x,y,z teleports the LOCAL player at bot-clock time t.
## --no-guards leaves guards out (pass it to every peer).

const T: float = 0.6
const EXTRACTION: Vector3 = Vector3(-6, 0, 42)
const CAR_SPOT: Vector3 = Vector3(-8, 0, 8)
const ZIP_SPOT: Vector3 = Vector3(14, 6, 16)
const ROOF_ANCHOR: Vector3 = Vector3(-6, 10, -2)
const PRIZE_POS: Vector3 = Vector3(0, 5, -18.5)
const FALL_Y: float = -6.0
const TICK: float = 0.2
const ALARM_COOLDOWN: float = 20.0
const PEDESTALS: Array[Dictionary] = [
	{"power": &"shrink", "x": -12.0}, {"power": &"grow", "x": -9.0}, {"power": &"stretch", "x": -6.0},
	{"power": &"phase", "x": 4.0}, {"power": &"swap", "x": 6.5}, {"power": &"doodle", "x": 9.0},
]

var prize: VaultPrize
var collapse: Collapse

var _geo: Node3D
var _label: Label
var _hud_accum: float = 0.0
var _tick_accum: float = 0.0
var _alarm_idle: float = 0.0
var _rescued: Dictionary = {}
var _warps: Array[Dictionary] = []
var _warp_clock: float = 0.0
var _vault_nodes: Array[Node3D] = []
var _cable: MeshInstance3D


static func _b(n: String, x0: float, x1: float, y0: float, y1: float, z0: float, z1: float, color: String = "gray") -> Dictionary:
	return {"name": n, "pos": Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5, (z0 + z1) * 0.5),
		"size": Vector3(x1 - x0, y1 - y0, z1 - z0), "color_name": color}


static func _ramp(n: String, center: Vector3, width: float, length: float, pitch_deg: float, color: String) -> Dictionary:
	return {"name": n, "pos": center, "size": Vector3(width, 0.4, length), "rot": Vector3(pitch_deg, 0, 0), "color_name": color}


func _boxes() -> Array[Dictionary]:
	var b: Array[Dictionary] = []
	# Street, rails, basement under the lair (catches fallen players).
	b.append(_b("Street", -20, 20, -1, 0, 0, 60, "dark"))
	b.append(_b("RailW", -20.5, -20, 0, 3, -0.6, 60.5, "navy"))
	b.append(_b("RailE", 20, 20.5, 0, 3, -0.6, 60.5, "navy"))
	b.append(_b("RailS", -20.5, 20.5, 0, 3, 60, 60.5, "navy"))
	b.append(_b("RailNW", -20.5, -16, 0, 3, -0.6, 0, "navy"))
	b.append(_b("RailNE", 16, 20.5, 0, 3, -0.6, 0, "navy"))
	b.append(_b("Basement", -40, 40, -13, -12, -50, 20, "dark"))
	# Building opposite the lair with a ramp to its roof (the zipline anchor spot is up there).
	b.append(_b("OppBuilding", 8, 20, 0, 6, 8, 24, "gray"))
	b.append(_ramp("OppRamp", Vector3(6.5, 2.85, 18), 3.0, 13.42, 26.57, "gold"))
	b.append(_b("StreetCrateA", -14, -12, 0, 1.2, 28, 30, "orange"))
	b.append(_b("StreetCrateB", 3, 5, 0, 1.2, 36, 38, "orange"))
	# Lair floors. Floor 1 sections and floor 2 sections can collapse separately.
	b.append(_b("F1_Back", -16, 16, -1, 0, -30, -20))
	b.append(_b("F1_Mid", -16, 16, -1, 0, -20, -10))
	b.append(_b("F1_Hall", -16, 16, -1, 0, -10, 0))
	b.append(_b("F2_VaultL", -16, -4, 4.5, 5, -20, -10))
	b.append(_b("F2_VaultR", 2, 16, 4.5, 5, -20, -10))
	b.append(_b("F2_VaultN", -4, 2, 4.5, 5, -20, -16))
	b.append(_b("PhasePatch", -4, 2, 4.5, 5, -16, -10, "purple"))
	b.append(_b("F2_Landing", -16, 16, 4.5, 5, -10, 0))
	b.append(_b("Roof_Back", -16, 16, 9.5, 10, -30, -10, "dark"))
	b.append(_b("Roof_Front", -11, 16, 9.5, 10, -10, 0, "dark"))
	# Exterior walls (door is 3 m wide, 3.2 m high).
	b.append(_b("WallW", -16, -15.4, 0, 10, -30, 0, "navy"))
	b.append(_b("WallE", 15.4, 16, 0, 10, -30, 0, "navy"))
	b.append(_b("WallBack", -16, 16, 0, 10, -30, -29.4, "navy"))
	b.append(_b("WallFrontL", -16, -1.5, 0, 10, -0.6, 0, "navy"))
	b.append(_b("WallFrontR", 1.5, 16, 0, 10, -0.6, 0, "navy"))
	b.append(_b("DoorLintel", -1.5, 1.5, 3.2, 10, -0.6, 0, "gold"))
	# Floor 1 interior walls: hall|corridor (gap x 10..14), corridor|back room (gap x -14..-10).
	b.append(_b("W1a", -16, 10, 0, 5, -10.3, -9.7, "navy"))
	b.append(_b("W1b", 14, 16, 0, 5, -10.3, -9.7, "navy"))
	b.append(_b("W2a", -16, -14, 0, 5, -20.3, -19.7, "navy"))
	b.append(_b("W2b", -10, 16, 0, 5, -20.3, -19.7, "navy"))
	# Floor 2 wall between vault and landing (z -10): see the header for what each piece is.
	b.append(_b("DivPhase", -16, -12, 5, 10, -10.3, -9.7, "purple"))
	b.append(_b("DivA", -12, -8.75, 5, 10, -10.3, -9.7, "navy"))
	b.append(_b("VentTop", -8.75, -8.25, 5.5, 10, -10.3, -9.7, "navy"))
	b.append(_b("DivB", -8.25, -3, 5, 10, -10.3, -9.7, "navy"))
	b.append(_b("DivC", 1, 4, 5, 10, -10.3, -9.7, "navy"))
	b.append(_b("DivD", 7, 11.5, 5, 10, -10.3, -9.7, "navy"))
	b.append(_b("DoorwayLintel", 11.5, 12.5, 7.4, 10, -10.3, -9.7, "navy"))
	b.append(_b("DivE", 12.5, 16, 5, 10, -10.3, -9.7, "navy"))
	# Ramps: floor 1 back room up to the vault (east), landing up to the roof (west).
	b.append(_ramp("RampToVault", Vector3(12, 2.32, -24.7), 3.0, 10.65, -28.0, "gold"))
	b.append(_ramp("RampToRoof", Vector3(-14, 7.32, -5.25), 3.0, 10.74, 27.76, "gold"))
	return b


func _build() -> void:
	_geo = LevelBuilder.build(self, _boxes())
	_geo.get_node("PhasePatch").add_to_group(&"phase_floor")
	_geo.get_node("PhasePatch").add_to_group(&"phaseable")
	_geo.get_node("DivPhase").add_to_group(&"phaseable")

	var doodle: DoodleWall = DoodleWall.create("DoodleWall", 4, 5, T, "gold")
	doodle.position = Vector3(-1, 5, -10)
	add_child(doodle)
	var door: HeavyDoor = HeavyDoor.create("vault_door_heavy", Vector3(3, 5, T), Vector3(3.2, 0, 0))
	door.position = Vector3(5.5, 7.5, -9.45)
	add_child(door)
	var laser: LaserGrid = LaserGrid.create("LaserGrid", Vector3(3, 3, 2))
	laser.position = Vector3(12, 6.5, -11.3)
	add_child(laser)
	_add_crate(Vector3(14.5, 5.6, -7))

	for def: Dictionary in PEDESTALS:
		var ped: PowerPedestal = PowerPedestal.new()
		ped.power_id = def["power"]
		ped.name = "Pedestal_%s" % String(def["power"])
		ped.position = Vector3(float(def["x"]), 5, -18.5)
		add_child(ped)
		_vault_nodes.append(ped)
	prize = VaultPrize.new()
	prize.name = "VaultPrize"
	prize.position = PRIZE_POS
	add_child(prize)

	_build_street()
	if not Cli.has("no-guards"):
		_build_guards()
	_build_collapse()
	_build_hud()
	Game.planted_escape_changed.connect(_on_planted)
	Game.alarm_level_changed.connect(func(level: int) -> void: Log.event("alarm", {"level": level}))
	if Log.enabled and Cli.has("warps"):
		_parse_warps(Cli.get_value("warps"))


func _build_street() -> void:
	var zip_spot: EscapeSpot = EscapeSpot.new()
	zip_spot.name = "SpotZipline"
	zip_spot.kind = "zipline"
	zip_spot.position = ZIP_SPOT
	add_child(zip_spot)
	var car_spot: EscapeSpot = EscapeSpot.new()
	car_spot.name = "SpotCar"
	car_spot.kind = "car"
	car_spot.position = CAR_SPOT
	add_child(car_spot)

	var zip: EscapeZipline = EscapeZipline.create("ZiplineRide", ROOF_ANCHOR, EXTRACTION)
	zip.position = ROOF_ANCHOR
	add_child(zip)
	var car: EscapeCar = EscapeCar.create("CarRide", CAR_SPOT + Vector3(0, 0.3, 0), EXTRACTION + Vector3(0, 0.3, 0))
	car.position = CAR_SPOT
	add_child(car)

	_cable = MeshInstance3D.new()
	_cable.name = "ZiplineCable"
	var a: Vector3 = ROOF_ANCHOR + Vector3(0, 1.5, 0)
	var e: Vector3 = EXTRACTION + Vector3(0, 5.5, 0)
	var cm: CylinderMesh = CylinderMesh.new()
	cm.top_radius = 0.05
	cm.bottom_radius = 0.05
	cm.height = a.distance_to(e)
	_cable.mesh = cm
	_cable.material_override = Mats.get_mat("orange")
	_cable.transform = Transform3D(Basis.looking_at((e - a).normalized(), Vector3.UP) * Basis(Vector3.RIGHT, PI * 0.5), (a + e) * 0.5)
	add_child(_cable)
	_cable.visible = false
	var mast: MeshInstance3D = MeshInstance3D.new()
	var mm: BoxMesh = BoxMesh.new()
	mm.size = Vector3(0.4, 5.5, 0.4)
	mast.mesh = mm
	mast.position = EXTRACTION + Vector3(0, 2.75, 0)
	mast.material_override = Mats.get_mat("orange")
	add_child(mast)
	var pad: MeshInstance3D = MeshInstance3D.new()
	var pm: BoxMesh = BoxMesh.new()
	pm.size = Vector3(8, 0.1, 8)
	pad.mesh = pm
	pad.position = EXTRACTION + Vector3(0, 0.05, 0)
	pad.material_override = Mats.get_mat("gold")
	add_child(pad)
	var label: Label3D = Label3D.new()
	label.text = "EXTRACTION"
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position = EXTRACTION + Vector3(0, 2.5, 0)
	label.pixel_size = 0.012
	add_child(label)


func _build_guards() -> void:
	var defs: Array[Dictionary] = [
		{"name": "Guard_hall", "wps": [Vector3(-8, 0, -2), Vector3(-8, 0, -8)]},
		{"name": "Guard_corridor", "wps": [Vector3(-13, 0, -15), Vector3(13, 0, -15)]},
		{"name": "Guard_vault", "wps": [Vector3(-10, 5, -14), Vector3(9, 5, -14)]},
	]
	var scene: PackedScene = load("res://world/guard.tscn")
	for d: Dictionary in defs:
		var g: Guard = scene.instantiate() as Guard
		g.name = String(d["name"])
		g.waypoints = PackedVector3Array(d["wps"])
		g.alarm_target = PRIZE_POS
		g.position = g.waypoints[0]
		add_child(g)


func _build_collapse() -> void:
	collapse = Collapse.new()
	collapse.name = "Collapse"
	add_child(collapse)
	var vault: Array[Node3D] = [_geo.get_node("F2_VaultL"), _geo.get_node("F2_VaultR"), _geo.get_node("F2_VaultN"), _geo.get_node("PhasePatch")]
	vault.append_array(_vault_nodes)
	var secs: Array[Dictionary] = [
		{"name": "F1_Back", "at": 0.45, "nodes": [_geo.get_node("F1_Back")]},
		{"name": "F2_Landing", "at": 0.50, "nodes": [_geo.get_node("F2_Landing")]},
		{"name": "F1_Mid", "at": 0.62, "nodes": [_geo.get_node("F1_Mid")]},
		{"name": "F2_Vault", "at": 0.78, "nodes": vault},
		{"name": "F1_Hall", "at": 0.92, "nodes": [_geo.get_node("F1_Hall")]},
	]
	collapse.setup(secs)


func _build_hud() -> void:
	var layer: CanvasLayer = CanvasLayer.new()
	layer.name = "SliceHud"
	_label = Label.new()
	_label.position = Vector2(16, 120)
	_label.add_theme_font_size_override("font_size", 20)
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.add_theme_constant_override("outline_size", 6)
	layer.add_child(_label)
	add_child(layer)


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


func _on_planted(id: String) -> void:
	_cable.visible = id == "zipline"
	Log.event("escape_state", {"planted": id})


# --- per-frame ------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	_tick_warps(delta)
	_hud_accum += delta
	if _hud_accum >= 0.1:
		_hud_accum = 0.0
		_update_hud()
	if not (not Net.is_online or multiplayer.is_server()):
		return
	_tick_accum += delta
	if _tick_accum >= TICK:
		_tick_accum = 0.0
		_host_tick()


func _update_hud() -> void:
	var s: String = "Phase: %s\nEscape planted: %s\nAlarm: %d" % [Game.phase_name(), Game.planted_escape if Game.planted_escape != "" else "none", Game.alarm_level]
	if Game.phase == Game.Phase.GETAWAY:
		s += "\nCOLLAPSE: %d s" % int(ceilf(Game.collapse_time_left))
	if prize != null and prize.carrier != 0:
		s += "\nPrize: %s" % Net.get_player_name(prize.carrier)
	_label.text = s


func _host_tick() -> void:
	var players: Array[Player] = []
	for n: Node in get_tree().get_nodes_in_group(&"players"):
		var p: Player = n as Player
		if p != null:
			players.append(p)
	match Game.phase:
		Game.Phase.RIDE_IN:
			for p: Player in players:
				if p.global_position.z < -1.0 and absf(p.global_position.x) < 15.4 and p.global_position.y < 4.0:
					Log.event("lair_entered", {"by": p.peer_id})
					Game.set_phase(Game.Phase.CAPER)
					break
		Game.Phase.CAPER:
			_alarm_idle += TICK
			if Game.alarm_level > 0 and _alarm_idle >= ALARM_COOLDOWN:
				_alarm_idle = 0.0
				Game.set_alarm_level(Game.alarm_level - 1)
		Game.Phase.GETAWAY:
			for p: Player in players:
				if p.carried_id != VaultPrize.CARRY_ID:
					continue
				var flat: Vector2 = Vector2(p.global_position.x - EXTRACTION.x, p.global_position.z - EXTRACTION.z)
				if flat.length() <= 5.0 and p.global_position.y < 4.0:
					Log.event("extracted", {"by": p.peer_id, "escape": Game.planted_escape})
					Game.set_phase(Game.Phase.WON)
					break
	for p: Player in players:
		if p.global_position.y < FALL_Y and Time.get_ticks_msec() - int(_rescued.get(p.peer_id, -10000)) > 3000:
			_rescued[p.peer_id] = Time.get_ticks_msec()
			Log.event("fell_out", {"id": p.peer_id})
			p.powers.rpc_teleport.rpc_id(p.peer_id, Vector3(randf_range(-3.0, 3.0), 1.0, 4.0))
			p.knock_out(5.0)


# --- test warps -----------------------------------------------------------------

func _parse_warps(spec: String) -> void:
	for part: String in spec.split(";", false):
		var bits: PackedStringArray = part.split(":", false)
		if bits.size() != 2:
			continue
		var c: PackedStringArray = bits[1].split(",", false)
		if c.size() != 3:
			continue
		_warps.append({"t": float(bits[0]), "pos": Vector3(float(c[0]), float(c[1]), float(c[2]))})
	_warps.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["t"]) < float(b["t"]))


func _tick_warps(delta: float) -> void:
	if _warps.is_empty():
		return
	var me: Player = null
	for n: Node in get_tree().get_nodes_in_group(&"players"):
		var p: Player = n as Player
		if p != null and p.is_multiplayer_authority():
			me = p
	if me == null:
		return
	_warp_clock += delta
	while not _warps.is_empty() and float(_warps[0]["t"]) <= _warp_clock:
		var w: Dictionary = _warps.pop_front()
		me.global_position = w["pos"]
		me.velocity = Vector3.ZERO
		Log.event("test_warp", {"id": me.peer_id, "x": w["pos"].x, "y": w["pos"].y, "z": w["pos"].z})
