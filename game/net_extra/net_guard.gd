extends Node
## NetGuard (autoload): everything that makes online play survive real networks, kept out of Net.gd.
## - Join handshake: the client sends {protocol version, level, rejoin token, name}; the host answers welcome(level)
##   or a readable rejection (wrong version, lobby full). A client that picked another level switches to the host's.
## - Friendly messages for every way a connection ends (last_message, shown by the menu).
## - Graceful host exit: clients are told "the host ended the game" instead of waiting for a timeout.
## - Rejoin: if a client drops mid-heist it reconnects by itself (3 tries). The host keeps each leaver's colour,
##   position and powers (by token, else by name) and gives them back on rejoin.
## - ENet timeouts tightened (a dead peer is noticed in <= 8 s instead of up to 30 s) and a connect timeout.
## - Net stats: F3 overlay (ping, loss, kbps) and a `net_stats` test-log line every 5 s.
## Hooks in core files: Net.join/_on_connected_to_server/_register/_add_player/shutdown, main.gd (two signals).

## The host's level differs from ours: main.gd loads it, then calls level_ready().
signal level_required(level: String)
## Connection lost mid-heist: main.gd re-enters the level and joins (ip, port) again.
signal rejoin_requested(ip: String, port: int)

## Bump whenever RPC signatures, synced properties or replicated scenes change, so old builds get a clear message.
const PROTOCOL: int = 6 ## 6: Player.lean replicated. 5: Player.crouching replicated (move_cfg) for the crouch clips
const CONNECT_TIMEOUT: float = 8.0
const PEER_TIMEOUT_MIN_MS: int = 3000
const PEER_TIMEOUT_MAX_MS: int = 8000
const REJOIN_ATTEMPTS: int = 3
const RESTORE_DELAY: float = 1.0
const STATS_INTERVAL: float = 5.0

var last_message: String = ""
var last_ip: String = "127.0.0.1"
var last_port: int = 7777
var token: String = ""

var _protocol: int = PROTOCOL
var _timeout_min_ms: int = PEER_TIMEOUT_MIN_MS
var _timeout_max_ms: int = PEER_TIMEOUT_MAX_MS
var _tokens: Dictionary = {} # host: peer_id -> token (handshake passed)
var _names: Dictionary = {} # host: peer_id -> name
var _saved: Dictionary = {} # host: token -> {name, color_index, pos, slots}
var _connect_started: float = -1.0
var _rejected_text: String = ""
var _host_ending: bool = false
var _was_in_game: bool = false
var _rejoin_tries: int = 0
var _joining: bool = false
var _stats_accum: float = 0.0
var _overlay: Node


func _ready() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.randomize()
	token = Cli.get_value("net-token", "%08x%08x" % [rng.randi(), rng.randi()])
	if Log.enabled and Cli.has("net-version"): # test helper: pretend to be an older/newer build
		_protocol = Cli.get_int("net-version", PROTOCOL)
	if Log.enabled and Cli.has("net-peer-timeout"): # test helper: a host slow to notice drops (stale-peer path)
		_timeout_max_ms = Cli.get_int("net-peer-timeout", PEER_TIMEOUT_MAX_MS)
		_timeout_min_ms = _timeout_max_ms
	Net.connection_failed.connect(_on_connection_failed)
	Net.disconnected_from_host.connect(_on_disconnected_from_host)
	Net.player_joined.connect(_on_player_joined)
	Net.player_left.connect(_on_player_left)
	multiplayer.peer_connected.connect(_on_peer_connected)
	var sm: SceneMultiplayer = multiplayer as SceneMultiplayer
	sm.auth_callback = _on_auth
	sm.auth_timeout = 10.0
	sm.peer_authenticating.connect(_on_peer_authenticating)
	sm.peer_authentication_failed.connect(_on_auth_failed)
	_overlay = preload("res://net_extra/net_overlay.gd").new()
	add_child(_overlay)


func _process(delta: float) -> void:
	if _connect_started >= 0.0 and Time.get_ticks_msec() / 1000.0 - _connect_started > CONNECT_TIMEOUT:
		_connect_started = -1.0
		Log.event("net_connect_timeout", {"ip": last_ip, "port": last_port})
		_fail("No answer from %s:%d after %d s. Check the IP and port, that the host pressed Host, and that both of you are on Tailscale (or the host's firewall allows UDP %d)." % [last_ip, last_port, int(CONNECT_TIMEOUT), last_port])
	_stats_accum += delta
	if _stats_accum >= STATS_INTERVAL:
		_stats_accum = 0.0
		if Log.enabled and Net.is_online and multiplayer.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED:
			Log.event("net_stats", stats(true))


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		before_shutdown() # window closed with the X: still tell the clients


# --- called from Net.gd ------------------------------------------------------

## Net.host: a host error turned into words.
func host_failed(port: int, err: Error) -> void:
	last_message = "Couldn't host on port %d (%s). Another copy of the game or another app may be using it: close it or pick another port." % [port, error_string(err)]
	Log.event("net_host_failed", {"port": port, "err": error_string(err)})


## Net.join, right after create_client succeeded (or failed with err).
func join_started(ip: String, port: int, err: Error = OK) -> void:
	last_ip = ip
	last_port = port
	_rejected_text = ""
	_host_ending = false
	if err != OK:
		last_message = "Couldn't start joining %s:%d (%s). Check the IP address." % [ip, port, error_string(err)]
		return
	_joining = true
	_connect_started = Time.get_ticks_msec() / 1000.0
	last_message = "Connecting to %s:%d..." % [ip, port]


## main.gd, after it loaded the level the host asked for: finish the handshake.
func level_ready() -> void:
	var sm: SceneMultiplayer = multiplayer as SceneMultiplayer
	if Net.is_online and sm.get_authenticating_peers().has(1):
		sm.complete_auth(1)


## Net._register: only peers that passed the handshake may register.
func is_verified(peer_id: int) -> bool:
	return _tokens.has(peer_id)


## Net._add_player: a rejoining player gets their old colour back (if still free), else -1.
func preferred_color(peer_id: int, used: Array) -> int:
	var snap: Dictionary = _snapshot_for(peer_id)
	if snap.is_empty() or used.has(int(snap["color_index"])):
		return -1
	return int(snap["color_index"])


## Net.shutdown, before the peer is closed: the host says goodbye so clients don't wait for a timeout.
func before_shutdown() -> void:
	var enet: ENetMultiplayerPeer = multiplayer.multiplayer_peer as ENetMultiplayerPeer
	var connected: bool = enet != null and enet.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED
	if connected and multiplayer.is_server() and not multiplayer.get_peers().is_empty():
		Log.event("net_host_ending")
		_host_leaving.rpc()
		# Keep pumping ~150 ms so the goodbye is delivered and processed before the disconnect itself arrives
		# (the client drops anything still queued once it sees the disconnect).
		for i: int in 10:
			enet.host.flush()
			multiplayer.poll()
			OS.delay_msec(15)
	if connected and not multiplayer.is_server():
		_was_in_game = false # still connected, so we are leaving on purpose: no auto-rejoin
	_joining = false
	_connect_started = -1.0


## Current link numbers. Client: to the host. Host: worst ping/loss over all clients, total bandwidth.
## pop = true resets the byte counters (use for one owner only: the stats line or the overlay).
func stats(pop: bool = false) -> Dictionary:
	var out: Dictionary = {"ping_ms": 0, "loss_pct": 0.0, "up_kbps": 0.0, "down_kbps": 0.0, "peers": 0}
	var enet: ENetMultiplayerPeer = multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if enet == null or enet.host == null:
		return out
	# A client's ENet link is only to the host (other clients are relayed through it).
	var ids: Array = multiplayer.get_peers() if multiplayer.is_server() else ([1] if multiplayer.get_peers().has(1) else [])
	for id: int in ids:
		var p: ENetPacketPeer = enet.get_peer(id)
		if p == null:
			continue
		out["peers"] += 1
		out["ping_ms"] = maxi(out["ping_ms"], int(p.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME)))
		out["loss_pct"] = maxf(out["loss_pct"], snappedf(p.get_statistic(ENetPacketPeer.PEER_PACKET_LOSS) / ENetPacketPeer.PACKET_LOSS_SCALE * 100.0, 0.1))
	if pop:
		var secs: float = STATS_INTERVAL
		out["up_kbps"] = snappedf(enet.host.pop_statistic(ENetConnection.HOST_TOTAL_SENT_DATA) * 8.0 / 1000.0 / secs, 0.1)
		out["down_kbps"] = snappedf(enet.host.pop_statistic(ENetConnection.HOST_TOTAL_RECEIVED_DATA) * 8.0 / 1000.0 / secs, 0.1)
	return out


# --- handshake (SceneMultiplayer authentication) ------------------------------------
# Until both sides call complete_auth the new peer gets no RPCs and no replication, so a client that picked another
# level can switch to the host's level before a single spawn or sync packet arrives.

func _on_peer_authenticating(peer_id: int) -> void:
	if not multiplayer.is_server() and peer_id == 1:
		_connect_started = -1.0
		_send(1, {"type": "hello", "protocol": _protocol, "level": Game.level_name, "token": token, "name": Net.local_name})


func _on_auth(peer_id: int, data: PackedByteArray) -> void:
	var msg: Variant = JSON.parse_string(data.get_string_from_utf8())
	if not msg is Dictionary:
		return
	if multiplayer.is_server():
		_host_hello(peer_id, msg)
	elif msg.get("type") == "reject":
		Log.event("net_rejected", {"reason": msg.get("reason", "")})
		_rejected_text = String(msg.get("text", "The host refused the connection."))
	elif msg.get("type") == "welcome":
		var level: String = String(msg.get("level", Game.level_name))
		Log.event("net_welcome", {"level": level, "mine": Game.level_name})
		last_message = ""
		if level != Game.level_name:
			Game.level_name = level
			level_required.emit(level) # main.gd swaps the level, then calls level_ready()
		else:
			(multiplayer as SceneMultiplayer).complete_auth(1)


func _host_hello(sender: int, msg: Dictionary) -> void:
	var protocol: int = int(msg.get("protocol", -1))
	var peer_token: String = String(msg.get("token", ""))
	var player_name: String = String(msg.get("name", "Player")).left(16)
	Log.event("net_hello", {"id": sender, "protocol": protocol, "level": msg.get("level", ""), "name": player_name})
	if protocol != PROTOCOL:
		var which: String = "newer" if protocol < PROTOCOL else "older"
		_reject(sender, "version", "Version mismatch: the host has a %s build of CAPERS (network v%d, yours v%d). Everyone needs the same version: download the latest ZIP again." % [which, PROTOCOL, protocol])
		return
	# Same token still connected = that player's old, dead connection: drop it so they can come back now.
	for old: int in _tokens.keys():
		if _tokens[old] == peer_token and old != sender and multiplayer.get_peers().has(old):
			Log.event("net_stale_peer", {"old": old, "new": sender})
			# SceneMultiplayer.disconnect_peer drops it AND emits peer_disconnected right away, so Net saves their
			# state and frees the slot now. (ENet's own disconnect_peer leaves the engine syncing to a dead peer.)
			(multiplayer as SceneMultiplayer).disconnect_peer(old)
			Net._on_peer_disconnected(old) # no-op if the signal already handled it
	if Net.players.size() >= Net.MAX_PLAYERS:
		_reject(sender, "full", "The heist is full (%d/%d players). Ask the host to make room, then join again." % [Net.players.size(), Net.MAX_PLAYERS])
		return
	_tokens[sender] = peer_token
	_names[sender] = player_name
	_send(sender, {"type": "welcome", "level": Game.level_name})
	(multiplayer as SceneMultiplayer).complete_auth(sender)


func _reject(peer_id: int, code: String, text: String) -> void:
	Log.event("net_reject", {"id": peer_id, "reason": code})
	_send(peer_id, {"type": "reject", "reason": code, "text": text})
	# Give the message time to arrive before the door closes.
	get_tree().create_timer(0.5).timeout.connect(func() -> void:
		var enet: ENetMultiplayerPeer = multiplayer.multiplayer_peer as ENetMultiplayerPeer
		if enet != null and enet.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED:
			enet.disconnect_peer(peer_id))


func _send(peer_id: int, msg: Dictionary) -> void:
	(multiplayer as SceneMultiplayer).send_auth(peer_id, JSON.stringify(msg).to_utf8_buffer())


@rpc("authority", "call_remote", "reliable")
func _host_leaving() -> void:
	Log.event("net_host_leaving")
	_host_ending = true


# --- client side endings ---------------------------------------------------------

func _on_auth_failed(peer_id: int) -> void:
	Log.event("net_auth_failed", {"id": peer_id})
	if not multiplayer.is_server():
		# Deferred: replacing the multiplayer peer inside its own poll() crashes the engine.
		_fail.call_deferred(_rejected_text if not _rejected_text.is_empty() else "The host did not accept the connection.")


func _on_connection_failed() -> void:
	_connect_started = -1.0
	_joining = false
	if last_message.begins_with("Connecting") or last_message.is_empty():
		last_message = "Couldn't connect to %s:%d. Check the IP and port and that the host is in the game." % [last_ip, last_port]
	_maybe_retry()


func _on_disconnected_from_host() -> void:
	_joining = false
	var reason: String = "lost"
	if not _rejected_text.is_empty():
		reason = "rejected"
		last_message = _rejected_text
		_was_in_game = false
	elif _host_ending:
		reason = "host_ended"
		last_message = "The host ended the game."
		_was_in_game = false
	else:
		last_message = "Lost connection to the host."
	Log.event("net_disconnected", {"reason": reason, "rejoin": _was_in_game})
	_maybe_retry()


func _maybe_retry() -> void:
	if not _was_in_game:
		return
	if _rejoin_tries >= REJOIN_ATTEMPTS:
		_was_in_game = false
		last_message += " Rejoining failed %d times: press Join to try again." % REJOIN_ATTEMPTS
		return
	_rejoin_tries += 1
	last_message = "Connection lost. Rejoining (%d/%d)..." % [_rejoin_tries, REJOIN_ATTEMPTS]
	Log.event("net_rejoin_try", {"try": _rejoin_tries})
	get_tree().create_timer(1.0).timeout.connect(func() -> void: rejoin_requested.emit(last_ip, last_port))


func _fail(text: String) -> void:
	_joining = false
	Net.shutdown()
	last_message = text
	Net.connection_failed.emit()


# --- host side: remember leavers, restore rejoiners --------------------------------

func _on_peer_connected(peer_id: int) -> void:
	_tighten_timeout(peer_id) # host: each client; client: the host (other ids are relayed and skipped)


func _on_player_joined(peer_id: int, _info: Dictionary) -> void:
	if peer_id == multiplayer.get_unique_id() and not Net.is_host():
		_was_in_game = true
		_rejoin_tries = 0
		last_message = ""
	if not Net.is_host():
		return
	var snap: Dictionary = _snapshot_for(peer_id)
	if snap.is_empty():
		return
	_saved.erase(_tokens.get(peer_id, ""))
	_saved.erase(_name_key(String(snap.get("name", ""))))
	get_tree().create_timer(RESTORE_DELAY).timeout.connect(_restore.bind(peer_id, snap))


func _on_player_left(peer_id: int) -> void:
	if not Net.is_host() or peer_id == 1:
		return
	var snap: Dictionary = {"name": _names.get(peer_id, ""), "color_index": Net.get_color_index(peer_id)}
	var p: Player = _find_player(peer_id)
	if p != null:
		snap["pos"] = p.global_position
		snap["slots"] = p.power_slots.duplicate()
	var key: String = _tokens.get(peer_id, "")
	if key != "":
		_saved[key] = snap
	if snap["name"] != "":
		_saved[_name_key(snap["name"])] = snap # restart-the-game rejoin: same name, new token
	_tokens.erase(peer_id)
	_names.erase(peer_id)
	Log.event("net_saved_leaver", {"id": peer_id, "has_pos": snap.has("pos")})


func _restore(peer_id: int, snap: Dictionary) -> void:
	var p: Player = _find_player(peer_id)
	if p == null:
		return
	var slots: Array = snap.get("slots", [])
	for i: int in slots.size():
		if StringName(slots[i]) != &"":
			p.give_power(i, StringName(slots[i]))
	if snap.has("pos"):
		var powers: Node = p.get_node_or_null("Powers")
		if powers != null:
			powers.rpc_teleport.rpc_id(peer_id, snap["pos"])
	var pos: Vector3 = snap.get("pos", Vector3.ZERO)
	Log.event("net_rejoin_restored", {"id": peer_id, "slots": slots.map(func(s: StringName) -> String: return String(s)), "x": snappedf(pos.x, 0.01), "z": snappedf(pos.z, 0.01)})


func _snapshot_for(peer_id: int) -> Dictionary:
	var key: String = _tokens.get(peer_id, "")
	if _saved.has(key):
		return _saved[key]
	return _saved.get(_name_key(_names.get(peer_id, "")), {})


func _name_key(n: String) -> String:
	return "name:" + n.to_lower()


func _find_player(peer_id: int) -> Player:
	for n: Node in get_tree().get_nodes_in_group(&"players"):
		if n is Player and (n as Player).peer_id == peer_id and not n.is_queued_for_deletion():
			return n
	return null


func _tighten_timeout(peer_id: int) -> void:
	var enet: ENetMultiplayerPeer = multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if enet == null or not multiplayer.get_peers().has(peer_id) or (not multiplayer.is_server() and peer_id != 1):
		return
	var p: ENetPacketPeer = enet.get_peer(peer_id)
	if p != null:
		p.set_timeout(32, _timeout_min_ms, _timeout_max_ms)
