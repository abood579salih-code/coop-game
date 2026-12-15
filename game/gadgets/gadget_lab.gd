class_name GadgetLab
extends World
## Test bench for every heist gadget (`--level=gadget_lab`): vault keypad + monitors (+ a lockdown TV), keycard + reader,
## two display cases (one to smash, one opened by the reader), a zipline and the getaway truck. Doubles as the reference
## for how a level wires them (see README.md). Gates here are plain boxes in group "gate" with meta gate_id.
## Test helpers: --lab-getaway-at=T (host: seconds after the level loads, switch to GETAWAY), plus the gadget helpers.

const GATE_GROUP: StringName = &"gate"
const BOXES: Array[Dictionary] = [
	{"name": "Floor", "pos": Vector3(0, -0.5, 10), "size": Vector3(80, 1, 80), "color_name": "gray"},
	{"name": "SecurityDesk", "pos": Vector3(-10, 0.5, -11), "size": Vector3(4, 1, 1), "color_name": "navy"},
	{"name": "VaultWall", "pos": Vector3(10, 2, -11.5), "size": Vector3(8, 4, 0.5), "color_name": "navy"},
	{"name": "Plinth_A", "pos": Vector3(6, 0.4, 6), "size": Vector3(1.2, 0.8, 1.2), "color_name": "dark"},
	{"name": "Plinth_B", "pos": Vector3(10, 0.4, 6), "size": Vector3(1.2, 0.8, 1.2), "color_name": "dark"},
	{"name": "ZipTower", "pos": Vector3(-20, 1, -2), "size": Vector3(3, 2, 3), "color_name": "navy"},
]

var _gates_open: Dictionary = {}
var _clock: float = 0.0
var _getaway_at: float = -1.0


func set_gate_open(gate_id: String, open: bool) -> void:
	_gates_open[gate_id] = open
	for g: Node in get_tree().get_nodes_in_group(GATE_GROUP):
		if is_ancestor_of(g) and String(g.get_meta("gate_id", "")) == gate_id:
			(g as Node3D).visible = not open
			for c: Node in g.get_children():
				if c is CollisionShape3D:
					(c as CollisionShape3D).set_deferred("disabled", open)
	Log.event("gate", {"id": gate_id, "open": open})


func is_gate_open(gate_id: String) -> bool:
	return bool(_gates_open.get(gate_id, false))


func _build() -> void:
	LevelBuilder.build(self, BOXES)
	_gate("vault_door", Vector3(10, 1.5, -13), Vector3(3, 3, 0.4))
	_gate("staff_door", Vector3(-10, 1.5, 16), Vector3(3, 3, 0.4))

	# Vault code: one reads at the monitors, the other types 20 m away. A TV that only shows the code at lockdown.
	var keypad: CodeKeypad = CodeKeypad.new()
	keypad.name = "VaultKeypad"
	keypad.position = Vector3(10, 1.3, -11.2)
	add_child(keypad)
	var mon: CodeMonitor = CodeMonitor.new()
	mon.name = "Monitors"
	mon.position = Vector3(-10, 1.4, -11.2)
	add_child(mon)
	var tv: CodeMonitor = CodeMonitor.new()
	tv.name = "LobbyTV"
	tv.tv_only = true
	tv.screens = 1
	tv.position = Vector3(0, 2.5, -11.2)
	add_child(tv)

	# Keycard and reader: the reader opens the quiet display case (B) through gate lab_cases.
	var card: Keycard = Keycard.new()
	card.name = "StaffCard"
	card.position = Vector3(-10, 1.0, 5)
	add_child(card)
	var reader: CardReader = CardReader.new()
	reader.name = "CaseReader"
	reader.gate_id = "lab_cases"
	reader.position = Vector3(-10, 1.3, 12)
	add_child(reader)

	for spec: Array in [["CaseA", Vector3(6, 0.8, 6), "case_a", ""], ["CaseB", Vector3(10, 0.8, 6), "case_b", "lab_cases"]]:
		var dc: DisplayCase = DisplayCase.new()
		dc.name = spec[0]
		dc.position = spec[1]
		dc.case_gate = spec[2]
		dc.listen_gate = spec[3]
		dc.size = Vector3(1.0, 1.2, 1.0)
		dc.plaque = "EXHIBIT %s. Do not touch. Especially you." % String(spec[2]).right(1).to_upper()
		add_child(dc)

	var zip: ZiplineRide = ZiplineRide.new()
	zip.name = "Zipline"
	zip.position = Vector3(-20, 2, 0)
	zip.end_point = Vector3(-20, 4.5, 34)
	zip.need_plant = ""
	add_child(zip)
	zip.rider_arrived.connect(_on_arrived.bind("zipline"))

	var car: GetawayCar = GetawayCar.new()
	car.name = "GetawayCar"
	car.path = PackedVector3Array([Vector3(20, 0, 0), Vector3(20, 0, 22), Vector3(28, 0, 34)])
	car.position = Vector3(20, 0, 0)
	car.need_plant = ""
	add_child(car)
	car.rider_arrived.connect(_on_arrived.bind("car"))

	Game.alarm_level_changed.connect(func(level: int) -> void: Log.event("alarm", {"level": level}))
	Net.player_joined.connect(_on_joined)
	if Log.enabled and Cli.has("lab-getaway-at"):
		_getaway_at = float(Cli.get_value("lab-getaway-at"))
	TestWarps.install(self)
	if Cli.has("lab-shot"):
		var shots: Node = (load("res://gadgets/tools/lab_shots.gd") as GDScript).new()
		shots.set("out_dir", Cli.get_value("lab-shot"))
		add_child(shots)


func _gate(id: String, pos: Vector3, size: Vector3) -> void:
	var b: StaticBody3D = StaticBody3D.new()
	b.name = "Gate_%s" % id
	b.position = pos
	b.set_meta("gate_id", id)
	b.add_to_group(GATE_GROUP)
	var cs: CollisionShape3D = CollisionShape3D.new()
	var bs: BoxShape3D = BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	b.add_child(cs)
	GadgetFx.box(b, size, Vector3.ZERO, Mats.get_mat("red"))
	add_child(b)


func _on_joined(peer_id: int, _info: Dictionary) -> void:
	if not Net.is_host() or peer_id == 1:
		return
	var ids: Array = []
	for id: String in _gates_open:
		if _gates_open[id]:
			ids.append(id)
	if not ids.is_empty():
		_sync_gates.rpc_id(peer_id, ids)


@rpc("authority", "call_remote", "reliable")
func _sync_gates(ids: Array) -> void:
	for id: Variant in ids:
		set_gate_open(str(id), true)


func _on_arrived(peer: int, kind: String) -> void:
	for n: Node in get_tree().get_nodes_in_group(&"players"):
		var p: Player = n as Player
		if p != null and p.peer_id == peer:
			Log.event("lab_extracted", {"id": peer, "kind": kind, "prize": p.carried_id == VaultPrize.CARRY_ID})


func _physics_process(delta: float) -> void:
	if _getaway_at < 0.0 or not (not Net.is_online or multiplayer.is_server()):
		return
	_clock += delta
	if _clock >= _getaway_at and Game.phase != Game.Phase.GETAWAY:
		_getaway_at = -1.0
		Game.set_phase(Game.Phase.GETAWAY)
