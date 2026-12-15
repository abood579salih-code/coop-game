extends Node
## Connection + player registry. Listen server (peer 1 is host and a player), ENet, max 4 players.
## registry: {peer_id: {"name": String, "color_index": int}}. Host owns it; clients get full copies via RPC.

signal player_joined(peer_id: int, info: Dictionary)
signal player_left(peer_id: int)
signal connected_to_host
signal connection_failed
signal disconnected_from_host

const MAX_PLAYERS: int = 4
const DEFAULT_PORT: int = 7777

var players: Dictionary = {}
var local_name: String = "Player"
var is_online: bool = false


func _ready() -> void:
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)


func is_host() -> bool:
	return is_online and multiplayer.is_server()


func local_id() -> int:
	return multiplayer.get_unique_id()


func host(port: int = DEFAULT_PORT) -> Error:
	var peer: ENetMultiplayerPeer = ENetMultiplayerPeer.new()
	var err: Error = peer.create_server(port, MAX_PLAYERS + 1) # 2 spare slots so a 5th or stale peer gets a "full" message
	if err != OK:
		NetGuard.host_failed(port, err)
		push_warning("Net.host failed on port %d: %s" % [port, error_string(err)])
		return err
	multiplayer.multiplayer_peer = peer
	is_online = true
	Log.event("hosting", {"port": port})
	_add_player(1, local_name)
	return OK


func join(ip: String, port: int = DEFAULT_PORT) -> Error:
	var peer: ENetMultiplayerPeer = ENetMultiplayerPeer.new()
	var err: Error = peer.create_client(ip, port)
	if err != OK:
		NetGuard.join_started(ip, port, err)
		push_warning("Net.join failed: %s" % error_string(err))
		return err
	multiplayer.multiplayer_peer = peer
	is_online = true
	NetGuard.join_started(ip, port)
	return OK


func shutdown() -> void:
	NetGuard.before_shutdown()
	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	is_online = false
	players.clear()


func get_color_index(peer_id: int) -> int:
	return int(players.get(peer_id, {}).get("color_index", 0))


func get_player_name(peer_id: int) -> String:
	return String(players.get(peer_id, {}).get("name", "?"))


# --- host side -------------------------------------------------------------

func _add_player(peer_id: int, player_name: String) -> void:
	if players.has(peer_id):
		return
	var used: Array = []
	for info: Dictionary in players.values():
		used.append(info["color_index"])
	var color: int = NetGuard.preferred_color(peer_id, used) # a rejoining player keeps their colour
	if color < 0:
		color = 0
	while used.has(color):
		color += 1
	players[peer_id] = {"name": player_name, "color_index": color}
	Log.event("player_joined", {"id": peer_id, "name": player_name, "color_index": color, "count": players.size()})
	player_joined.emit(peer_id, players[peer_id])
	_sync_players.rpc(players)


func _on_peer_disconnected(peer_id: int) -> void:
	if not multiplayer.is_server() or not players.has(peer_id):
		return
	players.erase(peer_id)
	Log.event("player_left", {"id": peer_id, "count": players.size()})
	player_left.emit(peer_id)
	_sync_players.rpc(players)


@rpc("any_peer", "call_remote", "reliable")
func _register(player_name: String) -> void:
	if not multiplayer.is_server():
		return
	var sender: int = multiplayer.get_remote_sender_id()
	if not NetGuard.is_verified(sender) or players.size() >= MAX_PLAYERS:
		multiplayer.multiplayer_peer.disconnect_peer(sender)
		return
	_add_player(sender, player_name.left(16))


# --- client side -----------------------------------------------------------

func _on_connected_to_server() -> void:
	Log.event("connected", {"id": multiplayer.get_unique_id()})
	connected_to_host.emit()
	_register.rpc_id(1, local_name)


func _on_connection_failed() -> void:
	Log.event("connection_failed")
	is_online = false
	connection_failed.emit()


func _on_server_disconnected() -> void:
	shutdown()
	Log.event("host_disconnected") # after shutdown: the dead ENet peer has no unique id any more
	disconnected_from_host.emit()


@rpc("authority", "call_remote", "reliable")
func _sync_players(full: Dictionary) -> void:
	var old: Dictionary = players
	players = full
	for id: int in full:
		if not old.has(id):
			Log.event("player_joined", {"id": id, "name": full[id]["name"], "color_index": full[id]["color_index"], "count": full.size()})
			player_joined.emit(id, full[id])
	for id: int in old:
		if not full.has(id):
			Log.event("player_left", {"id": id, "count": full.size()})
			player_left.emit(id)
