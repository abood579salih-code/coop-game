class_name Level01Stealth
extends RefCounted
## Places the first three stealth interactables in Level 1 (docs/design/STEALTH_HEIST_V2.md, build order step 2). Runs on every peer
## with identical names so the interactables' RPC paths match. Coordinates: world x = col*2+1, z = row*2+1, ground floor y = 0.
##   Barricade   : in the Gift Shop doorway d_lob_gift (cell 30,5 = 61, 11). The shop is a dead-end side room with no objective in it.
##   Flagstones  : Atrium of Me, north-east floor beside the walkway, 4 x 4 m centred on (45, 0, 10): away from the d_atr_lob (53, 21) route.
##   Terminal    : Security Office (upper floor) at TERMINAL_AT, see SecurityTerminal.
##   Fuse box    : Lobby north wall east of the shop door, (67, 1.6, 12.2) on the lobby face, lights = room_lights near it.

const BARRICADE_FALLBACK: Vector3 = Vector3(61.0, 0.0, 11.0)
const FLAGSTONES_AT: Vector3 = Vector3(45.0, 0.0, 10.0)
const FUSE_BOX_AT: Vector3 = Vector3(67.0, 1.6, 12.2)
## Security Office (upper floor, cols 1-12 x rows 1-8 = x 2..26, z 2..18, y 6): terminal against the north wall, clear of the back stair at the west end.
const TERMINAL_AT: Vector3 = Vector3(14.0, 6.0, 4.0)
const LOBBY_LIGHT_AT: Vector3 = Vector3(66.0, 4.5, 20.0)


static func install(level: Node3D) -> void:
	if level == null or level.get_node_or_null("StealthEvents") != null:
		return
	var ev: StealthEvents = StealthEvents.new()
	ev.name = StealthEvents.NODE_NAME
	level.add_child(ev)
	var door: Vector3 = BARRICADE_FALLBACK
	if level.has_method("_connection_pos"):
		var m: Vector3 = level.call("_connection_pos", "d_lob_gift")
		if m != Vector3.ZERO:
			door = Vector3(m.x, 0.0, m.z)
	_place(level, ElementInteractable.make(&"barricade", "Barricade_GiftShop"), door + Vector3(0.0, 1.0, 0.0))
	_place(level, ElementInteractable.make(&"flagstones", "Flagstones_Atrium"), FLAGSTONES_AT + Vector3(0.0, 0.03, 0.0))
	_place(level, ElementInteractable.make(&"fuse_box", "FuseBox_Lobby"), FUSE_BOX_AT)
	_lights(level)
	_terminal(level)
	var director: EventDirector = EventDirector.new()
	director.name = EventDirector.NODE_NAME
	level.add_child(director)


## Security terminal (camera wall + 3 pips). door_positions feeds its "lock a door" power with the lockdown shutter doors.
static func _terminal(level: Node3D) -> void:
	var t: SecurityTerminal = SecurityTerminal.new()
	t.name = SecurityTerminal.NODE_NAME
	t.position = TERMINAL_AT
	if level.has_method("_connection_pos"):
		for id: String in SecurityTerminal.DOOR_IDS:
			var m: Vector3 = level.call("_connection_pos", id)
			if m != Vector3.ZERO:
				t.door_positions[id] = m
	level.add_child(t)


static func _place(level: Node3D, n: ElementInteractable, pos: Vector3) -> void:
	n.position = pos
	level.add_child(n)


## One extra lobby light in the group, plus any existing OmniLight within blackout range of the fuse box.
static func _lights(level: Node3D) -> void:
	var l: OmniLight3D = OmniLight3D.new()
	l.name = "LobbyLight"
	l.omni_range = 16.0
	l.light_energy = 1.2
	l.position = LOBBY_LIGHT_AT
	l.add_to_group(ElementInteractable.LIGHTS_GROUP)
	level.add_child(l)
	for n: Node in level.find_children("*", "OmniLight3D", true, false):
		var o: OmniLight3D = n as OmniLight3D
		if o != l and o.global_position.distance_to(FUSE_BOX_AT) <= ElementInteractable.BLACKOUT_RADIUS:
			o.add_to_group(ElementInteractable.LIGHTS_GROUP)
