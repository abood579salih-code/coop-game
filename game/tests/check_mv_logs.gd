extends SceneTree
## Asserts on the movement scenario (`mv_*`, level move_lab). Usage: -s tests/check_mv_logs.gd -- <scenario> <host.log> <client.log>
## mv_mantle: the host sprints over a 0.3 m kerb (step-up), mantles a 2.0 m platform, runs along it; the client watches.
## The client's interpolated visual of the host (net_vis) must stay within 0.5 m of the host's true position
## (net_true) as it was 100 ms earlier (the interpolation delay), and must not stutter.

const BUFFER: float = 0.1
const MAX_ERR: float = 0.5

var failures: int = 0
var scenario: String = ""


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	scenario = args[0]
	var host: Array = _load(args[1])
	var client: Array = _load(args[2])
	if scenario == "mv_teleport":
		_teleport(host, client)
	else:
		_mantle(host, client)
	quit(1 if failures > 0 else 0)


func check(ok: bool, msg: String) -> void:
	if not ok:
		failures += 1
	print("%s %s: %s" % ["PASS" if ok else "FAIL", scenario, msg])


func _load(path: String) -> Array:
	var out: Array = []
	if not FileAccess.file_exists(path):
		return out
	for line: String in FileAccess.get_file_as_string(path).split("\n", false):
		var parsed: Variant = JSON.parse_string(line)
		if parsed is Dictionary:
			out.append(parsed)
	return out


func _named(events: Array, event_name: String, id: int = -1) -> Array:
	return events.filter(func(e: Dictionary) -> bool: return e["name"] == event_name and (id < 0 or int(e["data"].get("id", -1)) == id))


func _mantle(host: Array, client: Array) -> void:
	var host_id: int = 1
	var mantles: Array = _named(host, "mantle", host_id)
	check(mantles.size() >= 1, "host mantled at least once (%d)" % mantles.size())
	if not mantles.is_empty():
		var h: float = float(mantles[0]["data"]["height"])
		check(h >= 0.5 and h <= 1.7, "mantle ledge height %.2f m is within reach" % h)
	var truth: Array = _named(host, "net_true", host_id)
	var top: float = -INF
	var min_z: float = INF
	for e: Dictionary in truth:
		top = maxf(top, float(e["data"]["y"]))
		min_z = minf(min_z, float(e["data"]["z"]))
	check(top > 1.95, "host ended up on the 2.0 m platform (max y %.2f)" % top)
	check(min_z < -1.5, "host walked over the kerb and reached the platform (min z %.2f)" % min_z)
	# Remote interpolation: compare the client's visual of the host with the host's own position 100 ms earlier.
	var vis: Array = _named(client, "net_vis", host_id)
	check(truth.size() > 40 and vis.size() > 30, "enough samples (truth %d, visual %d)" % [truth.size(), vis.size()])
	var worst: float = 0.0
	var checked: int = 0
	var prev: Vector3 = Vector3.INF
	var max_step: float = 0.0
	for e: Dictionary in vis:
		var t: float = float(e["data"]["t"]) - BUFFER
		var p: Vector3 = Vector3(float(e["data"]["x"]), float(e["data"]["y"]), float(e["data"]["z"]))
		var want: Variant = _truth_at(truth, t)
		if want == null:
			continue
		checked += 1
		worst = maxf(worst, p.distance_to(want as Vector3))
		if prev != Vector3.INF:
			max_step = maxf(max_step, p.distance_to(prev))
		prev = p
	check(checked > 30, "%d visual samples overlap the host's motion" % checked)
	check(worst < MAX_ERR, "remote visual stays within %.1f m of the delayed truth (worst %.2f m)" % [MAX_ERR, worst])
	check(max_step < 1.6, "no snaps between 10 Hz samples (largest step %.2f m, sprint is 0.9 m)" % max_step)


## Host position at unix time `t`, linearly interpolated between 10 Hz samples; null outside the recorded span.
func _truth_at(truth: Array, t: float) -> Variant:
	for i: int in range(1, truth.size()):
		var a: Dictionary = truth[i - 1]["data"]
		var b: Dictionary = truth[i]["data"]
		var ta: float = float(a["t"])
		var tb: float = float(b["t"])
		if t >= ta and t <= tb and tb > ta:
			var k: float = (t - ta) / (tb - ta)
			return Vector3(float(a["x"]), float(a["y"]), float(a["z"])).lerp(Vector3(float(b["x"]), float(b["y"]), float(b["z"])), k)
	return null


## mv_teleport: each peer warps (8.4 m, 2.5 m, 8.4 m back); the OTHER peer's interpolated visual of the warper (net_vis) must be at the
## destination within SNAP_MAX of the warper's own arrival (one sync interval 0.033 s plus the 10 Hz log sampling), and never
## show the warper somewhere between the two spots for longer than that.
const SNAP_MAX: float = 0.3


func _teleport(host: Array, client: Array) -> void:
	_snap_check("host", host, client)
	_snap_check("client", client, host)


func _snap_check(who: String, own: Array, other: Array) -> void:
	var warps: Array = _named(own, "test_warp")
	check(warps.size() >= 3, "%s warped %d times" % [who, warps.size()])
	var id: int = int(warps[0]["data"]["id"]) if not warps.is_empty() else -1
	var truth: Array = _named(own, "net_true", id)
	var vis: Array = _named(other, "net_vis", id)
	for w: Dictionary in warps:
		var d: Vector3 = Vector3(float(w["data"]["x"]), float(w["data"]["y"]), float(w["data"]["z"]))
		var arrived: float = -1.0
		for e: Dictionary in truth:
			if Vector3(float(e["data"]["x"]), float(e["data"]["y"]), float(e["data"]["z"])).distance_to(d) < 0.6:
				arrived = float(e["data"]["t"])
				break
		var seen: float = -1.0
		for e: Dictionary in vis:
			if arrived > 0.0 and float(e["data"]["t"]) >= arrived - 0.2 and Vector3(float(e["data"]["x"]), float(e["data"]["y"]), float(e["data"]["z"])).distance_to(d) < 0.8:
				seen = float(e["data"]["t"])
				break
		check(arrived > 0.0 and seen > 0.0 and seen - arrived <= SNAP_MAX, "%s warp to %s shows on the other peer within %.1f s (arrived %.3f, seen %.3f, delay %.2f s)" % [who, str(d), SNAP_MAX, arrived, seen, seen - arrived])
