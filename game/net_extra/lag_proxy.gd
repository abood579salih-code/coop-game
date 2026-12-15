extends SceneTree
## Bad-network simulator: a UDP relay that sits between clients and the host and adds delay, jitter, loss and
## outages to every ENet packet in both directions. Works on Windows, Linux and macOS (no admin rights needed).
##
##   godot --headless --path game -s res://net_extra/lag_proxy.gd -- --listen=7778 --target=127.0.0.1:7777 \
##         --delay=100 --jitter=30 --loss=2 [--cut=1:8:5] [--quit-after=60] [--stats=/tmp/proxy.json]
##
## Clients then join port 7778 instead of 7777. Numbers are ONE-WAY, so --delay=100 gives ~200 ms round trip.
##   --delay=ms     base one-way delay           --jitter=ms  extra random 0..ms per packet (packets may reorder)
##   --loss=pct     random drop per packet        --cut=N:start:secs  drop everything for client N (1 = first to
##                                                 connect) from `start` seconds after it connected, for `secs`
##                                                 (several: --cut=1:8:5,2:20:3). Simulates Wi-Fi dropouts.
##   --stats=file   on exit, write packet/byte counts per direction as JSON (bandwidth measurement).

var listen_port: int = 7778
var target_ip: String = "127.0.0.1"
var target_port: int = 7777
var delay_ms: float = 0.0
var jitter_ms: float = 0.0
var loss_pct: float = 0.0
var cuts: Array[Dictionary] = [] # {client, start, secs}
var quit_after: float = -1.0
var stats_path: String = ""

var _listen: PacketPeerUDP = PacketPeerUDP.new()
var _clients: Dictionary = {} # "ip:port" -> {ip, port, up: PacketPeerUDP, index, t0}
var _queue: Array[Dictionary] = [] # {at, data, to_host: bool, key}
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _t: float = 0.0
var _stats_accum: float = 0.0
var _stats: Dictionary = {"up_packets": 0, "up_bytes": 0, "down_packets": 0, "down_bytes": 0, "dropped": 0, "cut": 0}


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		var kv: PackedStringArray = arg.trim_prefix("--").split("=", true, 1)
		var v: String = kv[1] if kv.size() > 1 else ""
		match kv[0]:
			"listen": listen_port = int(v)
			"target":
				var parts: PackedStringArray = v.rsplit(":", true, 1)
				target_ip = parts[0] if parts.size() > 1 else "127.0.0.1"
				target_port = int(parts[-1])
			"delay": delay_ms = float(v)
			"jitter": jitter_ms = float(v)
			"loss": loss_pct = float(v)
			"quit-after": quit_after = float(v)
			"stats": stats_path = v
			"seed": _rng.seed = int(v)
			"cut":
				for c: String in v.split(",", false):
					var p: PackedStringArray = c.split(":")
					if p.size() == 3:
						cuts.append({"client": int(p[0]), "start": float(p[1]), "secs": float(p[2])})
	var err: Error = _listen.bind(listen_port, "*")
	if err != OK:
		push_error("lag_proxy: cannot listen on %d: %s" % [listen_port, error_string(err)])
		quit(1)
		return
	print("lag_proxy: %d -> %s:%d  delay=%.0fms jitter=%.0fms loss=%.1f%% cuts=%s" % [listen_port, target_ip, target_port, delay_ms, jitter_ms, loss_pct, cuts])


func _process(delta: float) -> bool:
	_t += delta
	# Client -> host.
	while _listen.get_available_packet_count() > 0:
		var data: PackedByteArray = _listen.get_packet()
		var key: String = "%s:%d" % [_listen.get_packet_ip(), _listen.get_packet_port()]
		if not _clients.has(key):
			var up: PacketPeerUDP = PacketPeerUDP.new()
			up.connect_to_host(target_ip, target_port)
			_clients[key] = {"ip": _listen.get_packet_ip(), "port": _listen.get_packet_port(), "up": up, "index": _clients.size() + 1, "t0": _t}
			print("lag_proxy: client %d = %s" % [_clients.size(), key])
		_stats["up_packets"] += 1
		_stats["up_bytes"] += data.size()
		_enqueue(data, true, key)
	# Host -> each client.
	for key: String in _clients:
		var up: PacketPeerUDP = _clients[key]["up"]
		while up.get_available_packet_count() > 0:
			var data: PackedByteArray = up.get_packet()
			_stats["down_packets"] += 1
			_stats["down_bytes"] += data.size()
			_enqueue(data, false, key)
	# Release due packets (queue is unsorted on purpose: jitter may reorder, like real networks).
	var i: int = 0
	while i < _queue.size():
		var q: Dictionary = _queue[i]
		if q["at"] <= _t:
			var c: Dictionary = _clients[q["key"]]
			if q["to_host"]:
				(c["up"] as PacketPeerUDP).put_packet(q["data"])
			else:
				_listen.set_dest_address(c["ip"], c["port"])
				_listen.put_packet(q["data"])
			_queue.remove_at(i)
		else:
			i += 1
	_stats_accum += delta
	if _stats_accum >= 1.0:
		_stats_accum = 0.0
		_write_stats() # every second, so a killed proxy still leaves numbers behind
	if quit_after > 0.0 and _t >= quit_after:
		_finish()
		return true
	return false


func _enqueue(data: PackedByteArray, to_host: bool, key: String) -> void:
	var c: Dictionary = _clients[key]
	var since: float = _t - float(c["t0"])
	for cut: Dictionary in cuts:
		if cut["client"] == c["index"] and since >= cut["start"] and since < cut["start"] + cut["secs"]:
			_stats["cut"] += 1
			return
	if loss_pct > 0.0 and _rng.randf() * 100.0 < loss_pct:
		_stats["dropped"] += 1
		return
	var at: float = _t + (delay_ms + _rng.randf() * jitter_ms) / 1000.0
	_queue.append({"at": at, "data": data, "to_host": to_host, "key": key})


func _finish() -> void:
	_write_stats()
	print("lag_proxy stats: ", JSON.stringify(_stats))


func _write_stats() -> void:
	_stats["seconds"] = snappedf(_t, 0.01)
	_stats["clients"] = _clients.size()
	_stats["down_kbps"] = snappedf(_stats["down_bytes"] * 8.0 / 1000.0 / maxf(_t, 0.01), 0.1)
	_stats["up_kbps"] = snappedf(_stats["up_bytes"] * 8.0 / 1000.0 / maxf(_t, 0.01), 0.1)
	if stats_path != "":
		var f: FileAccess = FileAccess.open(stats_path, FileAccess.WRITE)
		if f != null:
			f.store_string(JSON.stringify(_stats))


func _finalize() -> void:
	if quit_after <= 0.0 or _t < quit_after:
		_finish()
