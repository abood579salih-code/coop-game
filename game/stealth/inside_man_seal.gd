class_name InsideManSeal
extends Node
## Level 1 inside man (docs/design/STEALTH_HEIST_V2.md, "Spawns and inside man"). With 3 or 4 players the one in spawn slot 3 starts locked in the
## security office: two barriers (the d_sec_ante door and the back-stair mouth) are solid, their element abilities are off (Player.sealed)
## and the SecurityTerminal's pips regen faster. The seal drops when BOTH the service-area breaker (an ElementInteractable `breaker`) has been hit and the
## MaglockKey (gallery wing) has been taken. With fewer than 3 players nothing is sealed and nothing else changes.
## Must exist with the same name/path on every peer (Level01Stealth.install). The state is host-owned and broadcast with an RPC (not MoveSync);
## every peer pushes it onto the Player nodes. Late joiners are not synced (slice), like the other stealth interactables.

const NODE_NAME: String = "InsideManSeal"
const START_DELAY: float = 1.5
const FLAG_PERIOD: float = 0.5
const SEAL_HEIGHT: float = 3.5
const SEAL_THICK: float = 0.4

const BREAKER_AT: Vector3 = Vector3(77.5, 1.2, 33.0)  ## lobby east wall, service side (no basement in the level data)
const KEY_AT: Vector3 = Vector3(20.0, 0.0, 16.0)      ## gallery wing, on a plinth
const DOOR_FALLBACK: Vector3 = Vector3(27.0, 6.0, 7.0) ## d_sec_ante
const STAIR_SEAL_AT: Vector3 = Vector3(4.0, 6.0, 17.0) ## across the back-stair mouth (x 2..6)

var sealed: bool = false      ## every peer, from the RPC
var inside_peer: int = 0      ## every peer, from the RPC
var breaker_done: bool = false ## host
var key_done: bool = false     ## host

var _barriers: Array[StaticBody3D] = []
var _flag_t: float = 0.0


## True while the inside man is still locked in: released only when both the breaker and the key are done.
static func sealed_after(breaker_done_: bool, key_done_: bool) -> bool:
	return Level01Stealth.sealed_after(breaker_done_, key_done_)


## Builds the seal, the breaker and the key under `level`. door_pos = d_sec_ante marker position (Vector3.ZERO = fallback).
static func install(level: Node3D, door_pos: Vector3) -> InsideManSeal:
	var s: InsideManSeal = InsideManSeal.new()
	s.name = NODE_NAME
	level.add_child(s)
	s._add_barrier("Seal_Door", (door_pos if door_pos != Vector3.ZERO else DOOR_FALLBACK), Vector3(SEAL_THICK, SEAL_HEIGHT, 2.4))
	s._add_barrier("Seal_Stair", STAIR_SEAL_AT, Vector3(4.4, SEAL_HEIGHT, SEAL_THICK))
	s._add_hint("Hint_Door", (door_pos if door_pos != Vector3.ZERO else DOOR_FALLBACK) + Vector3(0.0, 1.6, 0.0))
	s._add_hint("Hint_Stair", STAIR_SEAL_AT + Vector3(0.0, 1.6, -0.5))
	var br: ElementInteractable = ElementInteractable.make(&"breaker", "Breaker_Service")
	br.position = BREAKER_AT
	level.add_child(br)
	br.triggered.connect(s._on_breaker)
	var key: MaglockKey = MaglockKey.new()
	key.name = MaglockKey.NODE_NAME
	key.position = KEY_AT
	level.add_child(key)
	key.taken.connect(s._on_key)
	return s


func _ready() -> void:
	_apply_barriers(false)
	if multiplayer.is_server():
		get_tree().create_timer(START_DELAY).timeout.connect(_host_start)


func _add_barrier(n: String, centre_floor: Vector3, size: Vector3) -> void:
	var b: StaticBody3D = StaticBody3D.new()
	b.name = n
	b.collision_layer = 1
	b.collision_mask = 0
	var cs: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	cs.shape = box
	b.add_child(cs)
	var mi: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = size
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = Color(0.7, 0.12, 0.12, 0.85)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bm.material = m
	mi.mesh = bm
	b.add_child(mi)
	add_child(b)
	b.global_position = centre_floor + Vector3(0.0, size.y * 0.5, 0.0)
	_barriers.append(b)


func _add_hint(n: String, pos: Vector3) -> void:
	var h: SealHint = SealHint.new()
	h.name = n
	h.seal = self
	add_child(h)
	h.global_position = pos


func _apply_barriers(on: bool) -> void:
	for b: StaticBody3D in _barriers:
		b.visible = on
		b.collision_layer = 1 if on else 0


# --- host --------------------------------------------------------------------------------------------------------------

func _host_start() -> void:
	if not multiplayer.is_server(): # re-check at fire time: _ready can run before a client's peer is attached (is_server() is true while offline)
		return
	var net: Node = get_tree().root.get_node_or_null("Net") # autoload by name, so tests that load Level01Stealth still compile
	var peer: int = Level01Stealth.inside_man_peer(net.get("players") if net != null else {})
	if Cli.has("spawn-legacy") and not Cli.has("inside-man"):
		return # scenario tests keep the old spawns, so nobody is locked in
	if peer == 0 and Cli.has("inside-man"): # test helper: seal the host alone (solo smoke runs)
		peer = 1
	if peer == 0:
		return # fewer than 3 players: no seal, nothing else changes
	_rpc_set_sealed.rpc(peer, true)
	StealthEvents.say(get_tree(), "Inside man sealed in.")


func _on_breaker(_kind: StringName) -> void:
	if not multiplayer.is_server():
		return
	breaker_done = true
	_check_release()


func _on_key(_peer: int) -> void:
	if not multiplayer.is_server():
		return
	key_done = true
	_check_release()


func _check_release() -> void:
	if sealed and not sealed_after(breaker_done, key_done):
		_rpc_set_sealed.rpc(inside_peer, false)
		StealthEvents.say(get_tree(), "Door unlocked.")


@rpc("authority", "call_local", "reliable")
func _rpc_set_sealed(peer: int, on: bool) -> void:
	sealed = on
	inside_peer = peer
	_apply_barriers(on)
	_push_flags()
	Log.event("inside_man", {"peer": peer, "sealed": on})
	var t: SecurityTerminal = get_parent().get_node_or_null(SecurityTerminal.NODE_NAME) as SecurityTerminal
	if t != null:
		t.regen_s = SecurityTerminal.SEALED_REGEN_S if on else SecurityTerminal.REGEN_S


func _physics_process(delta: float) -> void:
	_flag_t -= delta
	if _flag_t <= 0.0:
		_flag_t = FLAG_PERIOD
		_push_flags() # the inside man's Player may spawn on a client after the RPC arrived


func _push_flags() -> void:
	for n: Node in get_tree().get_nodes_in_group(&"players"):
		if n.get("sealed") != null: # a Player (duck typed: Player pulls in autoloads that tests under -s do not have)
			n.set("sealed", sealed and int(n.get("peer_id")) == inside_peer)
