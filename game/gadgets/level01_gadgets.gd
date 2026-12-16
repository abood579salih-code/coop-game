class_name Level01Gadgets
extends RefCounted
## Drops the heist gadgets into Level 01 "Opening Night". One line in Level01._build(), after everything else:
##     Level01Gadgets.install(self)
## It reads the greybox markers (same groups and metadata as the rest of level_01.gd) and:
##  - replaces the keypad GateSwitch (Switch_k1) with a CodeKeypad, puts CodeMonitors on the `code_display` marker
##    (security office) and lockdown TVs in the lobby and atrium;
##  - puts a Keycard on the front desk (`keycard` marker), a CardReader at K1 (gallery cases) and one at the turnstile;
##  - wraps both gallery cases in DisplayCases (smashable; they also open with lever L1 / reader K1 through the
##    `gallery_cases` gate) and re-gates the two case canisters on their own case (`case_shrink`, `case_stretch`);
##  - adds the ZiplineRide (terrace plant spot -> across the street) and the GetawayCar (dock alley -> east end of the
##    street); arriving with the Centerpiece = WON. The planted escape's walk-in exit zone stops counting (the ride is the
##    payoff); the long way still does.
## Every value below is a placement for the greybox; tune them in one place here.

const ZIP_END: Vector3 = Vector3(75, 3.2, 53) ## above Gala Street, in front of the hotel opposite
const CAR_PATH: Array[Vector3] = [Vector3(9, 0, 43), Vector3(14, 0, 48), Vector3(46, 0, 48), Vector3(66, 0, 48)]
const CAR_TIME: float = 5.0
const TURNSTILE_READER: Vector3 = Vector3(63, 1.3, 28.2)
const TVS: Array[Vector3] = [Vector3(66, 4.0, 13.2), Vector3(40, 4.0, 3.2)] ## lobby, atrium (lockdown code TVs)
const KEYPAD_FACING_DEG: float = -90.0 ## k1 is on the anteroom's east wall, facing west
const KEYPAD_WALL_X: float = 51.9


static func install(level: Level01) -> Dictionary:
	var made: Dictionary = {}
	made["keypad"] = _vault(level)
	made["cards"] = _cards(level)
	made["cases"] = _cases(level)
	made["rides"] = _rides(level)
	Log.event("gadgets_installed", made)
	return made


static func _markers(level: Node, group: StringName) -> Array[Marker3D]:
	var out: Array[Marker3D] = []
	for n: Node in level.get_tree().get_nodes_in_group(group):
		if level.is_ancestor_of(n) and n is Marker3D:
			out.append(n as Marker3D)
	return out


static func _drop_proxy(m: Node) -> void:
	var proxy: Node = m.get_node_or_null("Proxy")
	if proxy != null:
		proxy.queue_free()


static func _vault(level: Level01) -> int:
	var count: int = 0
	for m: Marker3D in _markers(level, &"keypad"):
		var id: String = str(m.get_meta("id"))
		var old: Node = level.get_node_or_null("Switch_%s" % id)
		if old != null: # the placeholder that opened the vault without a code
			level.remove_child(old)
			old.queue_free()
		var k: CodeKeypad = CodeKeypad.new()
		k.name = "Keypad_%s" % id
		k.gate_id = str(m.get_meta("target"))
		k.position = Vector3(KEYPAD_WALL_X, m.global_position.y, m.global_position.z)
		k.rotation.y = deg_to_rad(KEYPAD_FACING_DEG)
		k.max_alarm = 2 # level 01 caps the alarm at lockdown
		level.add_child(k)
		_drop_proxy(m)
		count += 1
	for m: Marker3D in _markers(level, &"code_display"):
		var mon: CodeMonitor = CodeMonitor.new()
		mon.name = "CodeMonitor_%s" % str(m.get_meta("id"))
		mon.position = m.global_position + Vector3(0, -0.3, 0.2)
		level.add_child(mon)
		_drop_proxy(m)
	for i: int in TVS.size():
		var tv: CodeMonitor = CodeMonitor.new()
		tv.name = "LockdownTV_%d" % i
		tv.tv_only = true
		tv.screens = 1
		tv.position = TVS[i]
		level.add_child(tv)
	return count


static func _cards(level: Level01) -> int:
	var count: int = 0
	for m: Marker3D in _markers(level, &"keycard"):
		var c: Keycard = Keycard.new()
		c.name = "Keycard_%s" % str(m.get_meta("id"))
		c.position = m.global_position
		level.add_child(c)
		_drop_proxy(m)
		count += 1
	for m: Marker3D in _markers(level, &"card_reader"):
		var r: CardReader = CardReader.new()
		r.name = "Reader_%s" % str(m.get_meta("id"))
		r.gate_id = str(m.get_meta("target"))
		r.label = "CASE RELEASE"
		r.position = Vector3(m.global_position.x, m.global_position.y, 2.1) # on the gallery's north wall
		level.add_child(r)
		_drop_proxy(m)
		count += 1
	var t: CardReader = CardReader.new()
	t.name = "Reader_turnstile"
	t.gate_id = "turnstile"
	t.position = TURNSTILE_READER
	level.add_child(t)
	return count + 1


static func _cases(level: Level01) -> int:
	var count: int = 0
	for g: Node in level.get_tree().get_nodes_in_group(&"gate"):
		if not level.is_ancestor_of(g) or String(g.get_meta("gate_id", "")) != "gallery_cases":
			continue
		var power: String = String(g.name).trim_prefix("Gate_case_") # Gate_case_shrink -> shrink
		var dc: DisplayCase = DisplayCase.new()
		dc.name = "Case_%s" % power
		dc.glass_node = g as Node3D
		dc.case_gate = "case_%s" % power
		dc.listen_gate = "gallery_cases"
		dc.max_alarm = 2
		var gp: Vector3 = (g as Node3D).global_position
		dc.position = Vector3(gp.x, 0.0, gp.z)
		level.add_child(dc)
		var can: Level01Canister = level.get_node_or_null("Canister_%s" % power) as Level01Canister
		if can != null:
			can.gate_id = dc.case_gate
		count += 1
	return count


static func _rides(level: Level01) -> int:
	var count: int = 0
	for m: Marker3D in _markers(level, &"escape_plant"):
		var escape: String = str(m.get_meta("escape"))
		if escape == "zipline":
			var z: ZiplineRide = ZiplineRide.new()
			z.name = "ZiplineRide"
			z.position = m.global_position
			z.end_point = ZIP_END
			level.add_child(z)
			z.rider_arrived.connect(_arrived.bind(level, "zipline"))
			count += 1
		elif escape == "getaway_car":
			var car: GetawayCar = GetawayCar.new()
			car.name = "GetawayTruck"
			car.path = PackedVector3Array(CAR_PATH)
			car.position = CAR_PATH[0]
			car.drive_time = CAR_TIME
			car.always_visible = true # the parked ice-cream truck IS the getaway truck (the street dresser no longer stands a second one there)
			level.add_child(car)
			car.rider_arrived.connect(_arrived.bind(level, "getaway_car"))
			count += 1
	# The ride is the payoff now: walking into the planted escape's zone no longer wins; the long way still does.
	var keep: Array[Dictionary] = []
	for e: Dictionary in level._exits:
		if not bool(e["needs_plant"]):
			keep.append(e)
	level._exits = keep
	return count


static func _arrived(peer: int, level: Level01, escape: String) -> void:
	if Game.phase != Game.Phase.GETAWAY:
		return
	for n: Node in level.get_tree().get_nodes_in_group(&"players"):
		var p: Player = n as Player
		if p != null and p.peer_id == peer and p.carried_id == VaultPrize.CARRY_ID:
			Log.event("extracted", {"by": peer, "escape": escape})
			Game.stat_set("exit", escape)
			Game.set_phase(Game.Phase.WON)
			return
