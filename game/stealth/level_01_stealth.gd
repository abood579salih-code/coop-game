class_name Level01Stealth
extends RefCounted
## Places the first three stealth interactables in Level 1 (docs/design/STEALTH_HEIST_V2.md, build order step 2). Runs on every peer
## with identical names so the interactables' RPC paths match. Coordinates: world x = col*2+1, z = row*2+1, ground floor y = 0.
##   Barricade   : in the Gift Shop doorway d_lob_gift (cell 30,5 = 61, 11). The shop is a dead-end side room with no objective in it.
##   Flagstones  : Atrium of Me, north-east floor beside the walkway, 4 x 4 m centred on (45, 0, 10): away from the d_atr_lob (53, 21) route.
##   Terminal    : Security Office (upper floor) at TERMINAL_AT, see SecurityTerminal.
##   Fuse box    : Lobby north wall east of the shop door, (67, 1.6, 12.2) on the lobby face, lights = room_lights near it.
##   Inside man  : InsideManSeal (seal barriers, breaker on the lobby east wall, maglock key in the gallery) + the per-slot spawn table below.

const BARRICADE_FALLBACK: Vector3 = Vector3(61.0, 0.0, 11.0)
const FLAGSTONES_AT: Vector3 = Vector3(45.0, 0.0, 10.0)
const FUSE_BOX_AT: Vector3 = Vector3(67.0, 1.6, 12.2)
## Security Office (upper floor, cols 1-12 x rows 1-8 = x 2..26, z 2..18, y 6): terminal against the north wall, clear of the back stair at the west end.
const TERMINAL_AT: Vector3 = Vector3(14.0, 6.0, 4.0)
const LOBBY_LIGHT_AT: Vector3 = Vector3(66.0, 4.5, 20.0)

## Spawn slots (Player.color_index = join order). Floor positions with y = floor + 1 like the SpawnPoints markers. Every spot was checked on the
## greybox: floor under it, no collider within a 0.45 m capsule, and a navmesh route to the lobby (67, 0, 25).
## Slot 0 is the old S0 marker. The street spots are 14 m or more from Doorman Dale (67, 41), outside his 14 m view range.
const SLOT_DOCK: int = 0
const SLOT_GARDEN: int = 1
const SLOT_ALLEY: int = 2
const SLOT_INSIDE: int = 3
const SPAWN_SLOTS: Array[Dictionary] = [
	{"name": "Loading dock, front street", "pos": Vector3(5.0, 1.0, 53.0)},       # street, south of the dock shutter; in via the front door
	{"name": "Garden, east street", "pos": Vector3(75.0, 1.0, 53.0)},             # street east end; front door is 16 m away
	{"name": "Back alley, west", "pos": Vector3(3.0, 1.0, 43.0)},                 # street west end beside the dock; dock vent / front door
	{"name": "Security office, inside man", "pos": Vector3(14.0, 7.0, 9.0)},      # upper floor, 5 m south of the terminal (14, 6, 4)
]
## Which slots are used, in join order, for 1..4 players. The inside man (slot 3) only exists with 3 or 4 players.
const SLOT_ORDER: Dictionary = {
	1: [SLOT_DOCK], 2: [SLOT_DOCK, SLOT_GARDEN], 3: [SLOT_DOCK, SLOT_GARDEN, SLOT_INSIDE], 4: [SLOT_DOCK, SLOT_GARDEN, SLOT_ALLEY, SLOT_INSIDE],
}
## Smallest group that has an inside man.
const INSIDE_MAN_MIN_PLAYERS: int = 3


## Slots in use for `player_count` players (clamped to 1..4).
static func slots_for_count(player_count: int) -> Array:
	return SLOT_ORDER[clampi(player_count, 1, 4)]


## Slot of the player with join index `color_index` in a group of `player_count`.
static func slot_for(color_index: int, player_count: int) -> int:
	var slots: Array = slots_for_count(player_count)
	return int(slots[posmod(color_index, slots.size())])


static func spawn_for(color_index: int, player_count: int) -> Vector3:
	return (SPAWN_SLOTS[slot_for(color_index, player_count)]["pos"] as Vector3)


## Peer id of the inside man for the registry `players` ({peer: {"color_index": int}}), 0 when there is none (fewer than 3 players).
static func inside_man_peer(players: Dictionary) -> int:
	if players.size() < INSIDE_MAN_MIN_PLAYERS:
		return 0
	for peer: Variant in players:
		if slot_for(int((players[peer] as Dictionary).get("color_index", 0)), players.size()) == SLOT_INSIDE:
			return int(peer)
	return 0


## True while the inside man stays locked in (see InsideManSeal).
static func sealed_after(breaker_done: bool, key_done: bool) -> bool:
	return not (breaker_done and key_done)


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
	var sec_door: Vector3 = level.call("_connection_pos", "d_sec_ante") if level.has_method("_connection_pos") else Vector3.ZERO
	InsideManSeal.install(level, sec_door)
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
