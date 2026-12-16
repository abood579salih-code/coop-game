extends InputSource
## Playtest bot for Level 01. Replaces a Player's InputSource at runtime (see playtest_main.gd), so no game file changes.
## Two kinds of bot, picked by --role:
##   route_*  : walks a scripted list of goals (go to an interactable, use it, check it worked) over the navmesh.
##   explore  : picks random navmesh points, sprints/jumps/crouches/uses powers at random, hunts for stuck spots.
## Everything it notices goes to the test log as pt_* events; tools/playtest/analyze.py turns them into findings.

const ARRIVE_DIST: float = 0.6 ## horizontal distance at which a path corner counts as reached
const REPATH_EVERY: float = 1.5
const STUCK_WINDOW: float = 2.5 ## seconds without 0.5 m of progress while trying to move = stuck
const GIVE_UP_AFTER: float = 9.0 ## stuck this long on one goal: give up and log it
const GOAL_TIMEOUT: float = 60.0
const INTERACT_TRIES: int = 6
const UNDER_FLOOR_Y: float = -1.5
const SNAP_EVERY: float = 0.5

var player: Player
var level: Node
var role: String = "explore"
var rng: RandomNumberGenerator = RandomNumberGenerator.new()

# input state read by Player
var _move: Vector2 = Vector2.ZERO
var _yaw: float = 0.0
var _held: Dictionary = {}
var _just: Dictionary = {}

# goal machine
var _goals: Array[Dictionary] = []
var _goal: Dictionary = {}
var _goal_time: float = 0.0
var _path: PackedVector3Array = PackedVector3Array()
var _path_i: int = 0
var _repath_left: float = 0.0
var _progress_ref: Vector3 = Vector3.ZERO
var _progress_t: float = 0.0
var _stuck_total: float = 0.0
var _stuck_logged: bool = false
var _tries: int = 0
var _retry_left: float = 0.0
var _time: float = 0.0
var _snap_left: float = 0.0
var _below_logged: bool = false
var _nav_ready: bool = false
var _done: bool = false
var _explore_count: int = 0
var _inside_gate_logged: String = ""
var _closest: float = INF
var _scan_cache: Dictionary = {}


func setup(p: Player, lvl: Node, role_name: String, seed_value: int) -> void:
	player = p
	level = lvl
	role = role_name
	rng.seed = seed_value
	_goals = _plan_for(role)
	_ev("pt_start", {"role": role, "seed": seed_value, "goals": _goals.size()})


# --- InputSource ------------------------------------------------------------------

func get_move() -> Vector2:
	return _move


func is_pressed(action: StringName) -> bool:
	return _held.has(action) or _just.has(action)


func just_pressed(action: StringName) -> bool:
	return _just.has(action)


func has_look_yaw() -> bool:
	return true


func get_look_yaw() -> float:
	return _yaw


func poll(delta: float) -> void:
	_just.clear()
	_move = Vector2.ZERO
	_time += delta
	if player == null or not is_instance_valid(player):
		return
	_watch(delta)
	if not _nav_ready:
		_nav_ready = NavigationServer3D.map_get_iteration_id(_map()) > 0 and _time > 1.0
		if _nav_ready:
			_reachability_report()
		return
	if player.knocked_out:
		return
	if _goal.is_empty():
		if _goals.is_empty():
			if role == "explore":
				_goals.append(_random_goal())
			elif not _done:
				_done = true
				_ev("pt_route_done", {"role": role, "t": _time})
				return
			else:
				return
		_goal = _goals.pop_front()
		_start_goal()
	_run_goal(delta)


# --- plans ------------------------------------------------------------------------

## Goal kinds: {"go": node_name} walk to an interactable then interact; {"wait": cond} idle until a condition;
## {"exit": escape} walk into the exit zone; {"power": slot}; {"high_five": peer}; {"to": Vector3}.
func _plan_for(r: String) -> Array[Dictionary]:
	var g: Array[Dictionary] = []
	match r:
		"route_host": # plant the car, open the vault, take Grow, high-five Phase, grab the prize, leave by the car
			g = [{"go": "SpotCar", "check": "planted"}, {"go": "Keypad_k1", "check": "keypad"},
				{"go": "Canister_grow", "check": "power"}, {"power": 0},
				{"wait": "peer_near_vault"}, {"high_five": 0}, {"go": "VaultPrize", "check": "carry"},
				{"go": "GetawayTruck", "check": "once"}, {"wait": "won"}]
		"route_cases": # case lever upstairs, then both gallery cases
			g = [{"go": "Switch_L1", "check": "switch"}, {"go": "Canister_shrink", "check": "power"},
				{"go": "Canister_stretch", "check": "power"}, {"power": 0}, {"wait": "getaway"}, {"go": "GetawayTruck", "check": "once"}, {"wait": "won"}]
		"route_street": # Doodle on the street, then Phase in the vault once it is open, fuse with the host
			g = [{"go": "Canister_doodle", "check": "power"}, {"power": 0}, {"drop": 0}, {"wait": "gate:vault_door"},
				{"go": "Canister_phase", "check": "power"}, {"high_five": 1}, {"wait": "getaway"}, {"go": "GetawayTruck", "check": "once"}, {"wait": "won"}]
		"route_longway": # no plant: open the vault, grab the prize, carry it out the long way (gift shop window, street)
			g = [{"go": "Keypad_k1", "check": "keypad"}, {"go": "VaultPrize", "check": "carry"}, {"exit": "long_way"}]
		"idle":
			g = []
		"route_crown": # Swap off the statue crown from the mezzanine rail, then the dock lever
			g = [{"go": "Canister_swap", "check": "power", "min_y": 5.0}, {"power": 0}, {"go": "Switch_L2", "check": "switch"},
				{"wait": "getaway"}, {"go": "GetawayTruck", "check": "once"}, {"wait": "won"}]
		_:
			g = []
	return g


func _random_goal() -> Dictionary:
	_explore_count += 1
	# Only targets a walking player can get to: the roof is on the navmesh but joined only by ladders and the fire
	# escape, which the mesh does not link, so a random point there is not a level bug.
	var from: Vector3 = NavigationServer3D.map_get_closest_point(_map(), player.global_position)
	var p: Vector3 = from
	for _i: int in 12:
		p = NavigationServer3D.map_get_random_point(_map(), 0xFFFFFFFF, true)
		var path: PackedVector3Array = _gate_aware_path(from, p)
		if not path.is_empty() and path[path.size() - 1].distance_to(p) < 1.0:
			break
	return {"to": p, "explore": _explore_count}


# --- goal running -----------------------------------------------------------------

func _start_goal() -> void:
	_goal_time = 0.0
	_tries = 0
	_retry_left = 0.0
	_path = PackedVector3Array()
	_repath_left = 0.0
	_stuck_total = 0.0
	_stuck_logged = false
	_progress_ref = player.global_position
	_progress_t = 0.0
	_closest = INF
	if not _goal.has("explore"):
		_ev("pt_goal_start", {"goal": _goal_text()})


func _finish(ok: bool, why: String = "") -> void:
	if not _goal.has("explore") or not ok:
		_ev("pt_goal_done" if ok else "pt_goal_failed", {"goal": _goal_text(), "t_goal": snappedf(_goal_time, 0.1), "why": why})
	_goal = {}


func _run_goal(delta: float) -> void:
	_goal_time += delta
	if _goal.has("wait"):
		if _condition(str(_goal["wait"])):
			_finish(true)
		elif _goal_time > 120.0:
			_finish(false, "condition never true")
		return
	if _goal.has("power"):
		_just[&"power_1" if int(_goal["power"]) == 0 else &"power_2"] = true
		_finish(true)
		return
	if _goal.has("drop"):
		_just[&"drop_power"] = true
		_finish(true)
		return
	if _goal.has("high_five"):
		_run_high_five(delta)
		return
	if _goal_time > GOAL_TIMEOUT:
		_finish(false, "timeout" + (" (never in use range: closest %.1f m, range %.1f m)" % [_closest, (_find(str(_goal["go"])) as Interactable).interact_range] if _goal.has("go") and _find(str(_goal["go"])) != null else ""))
		return
	var target: Vector3
	var reach: float = ARRIVE_DIST
	var it: Interactable = null
	if _goal.has("go"):
		it = _find(str(_goal["go"])) as Interactable
		if it == null:
			_finish(false, "node %s not in level" % _goal["go"])
			return
		target = it.global_position
		reach = maxf(it.interact_range - 0.6, 0.8)
	elif _goal.has("exit"):
		var box: AABB = _exit_box(str(_goal["exit"]))
		if box.size == Vector3.ZERO:
			_finish(false, "no exit zone %s" % _goal["exit"])
			return
		target = box.get_center()
		if box.grow(-0.3).has_point(player.global_position) or Game.phase == Game.Phase.WON:
			_finish(true)
			return
		reach = 0.3
	else:
		target = _goal["to"]
	# close enough to use it?
	if it != null:
		_closest = minf(_closest, player.global_position.distance_to(target))
	if it != null and it.in_range(player, -0.05):
		_move = Vector2.ZERO
		_face(target)
		if _check_ok(it):
			_finish(true)
			return
		_retry_left -= delta
		if str(_goal.get("check", "")) == "keypad" and _tries == 0 and it.has_method("submit"):
			# The real player reads the code off the monitors; the bot cheats and types it (code is on every peer).
			_tries = 1
			_retry_left = 1.0
			it.call("submit", str(it.get("code")))
			return
		if _retry_left <= 0.0:
			if _tries >= INTERACT_TRIES:
				_finish(false, "interact did nothing (in range %.1f m, can_interact=%s)" % [player.global_position.distance_to(target), it.can_interact(player)])
				return
			_tries += 1
			_retry_left = 0.6
			_just[&"interact"] = true
		return
	_steer(delta, target, reach)


func _run_high_five(_delta: float) -> void:
	var partner: Player = _other_player(-1)
	if partner == null:
		_finish(false, "no partner")
		return
	if player.powers.fusion_def != null:
		_finish(true)
		return
	if _goal_time > 40.0:
		_finish(false, "no fusion after 40 s (partner %.1f m away)" % player.global_position.distance_to(partner.global_position))
		return
	if player.global_position.distance_to(partner.global_position) > 1.6:
		_steer(_delta, partner.global_position, 1.2)
		return
	_face(partner.global_position)
	_retry_left -= _delta
	if _retry_left <= 0.0:
		_retry_left = 0.4
		_just[&"high_five"] = true


## Path-follow toward `target`. Logs pt_stuck / pt_unreachable and gives up after GIVE_UP_AFTER seconds of no progress.
func _steer(delta: float, target: Vector3, reach: float) -> void:
	var pos: Vector3 = player.global_position
	var flat: Vector3 = Vector3(target.x - pos.x, 0.0, target.z - pos.z)
	if flat.length() < reach and absf(target.y - pos.y) < 2.5:
		if _goal.has("to"):
			_finish(true)
		return
	_repath_left -= delta
	if _path.is_empty() or _repath_left <= 0.0:
		_repath_left = REPATH_EVERY
		var from: Vector3 = NavigationServer3D.map_get_closest_point(_map(), pos)
		var to: Vector3 = _approach_point(target, float(_goal.get("min_y", -100.0)))
		_path = _gate_aware_path(from, to)
		_path_i = 1 if _path.size() > 1 else 0
		if _path.is_empty():
			_ev("pt_unreachable", {"goal": _goal_text(), "from": _v(pos), "target": _v(target), "why": "empty path"})
			_finish(false, "no navmesh path")
			return
		var end_gap: float = _path[_path.size() - 1].distance_to(to)
		if end_gap > 1.5 and _goal_time < 0.1:
			_ev("pt_unreachable", {"goal": _goal_text(), "from": _v(pos), "target": _v(target), "path_end": _v(_path[_path.size() - 1]), "gap": snappedf(end_gap, 0.1)})
	while _path_i < _path.size() - 1 and _flat_dist(pos, _path[_path_i]) < ARRIVE_DIST:
		_path_i += 1
	var aim: Vector3 = _path[_path_i] if not _path.is_empty() else target
	if _path_i == _path.size() - 1 and _flat_dist(pos, aim) < ARRIVE_DIST:
		aim = target # last corner reached: walk straight at the goal (interactables can sit off the mesh)
	_face(aim)
	_move = Vector2(0.0, -1.0)
	_held[&"sprint"] = true
	if role == "explore":
		_random_actions()
	# progress / stuck tracking
	_progress_t += delta
	if _flat_dist(pos, _progress_ref) > 0.5:
		_progress_ref = pos
		_progress_t = 0.0
		_stuck_logged = false
	elif _progress_t > STUCK_WINDOW:
		_stuck_total += delta
		if not _stuck_logged:
			_stuck_logged = true
			_ev("pt_stuck", {"goal": _goal_text(), "pos": _v(pos), "aim": _v(aim), "target": _v(target), "vel": _v(player.velocity),
				"closed_gate_near": _closed_gate_near(pos, 3.0), "phase": Game.phase_name()})
		if int(_progress_t * 2.0) % 3 == 0:
			_just[&"jump"] = true # try to hop over whatever holds us
		var gate: String = _closed_gate_near(pos, 3.0)
		if gate != "" and _stuck_total > 3.0 and _assist_past_gate(gate, pos):
			return
		if _stuck_total > GIVE_UP_AFTER:
			_ev("pt_gave_up", {"goal": _goal_text(), "pos": _v(pos), "target": _v(target)})
			_finish(false, "stuck at %s" % str(_v(pos)))


func _random_actions() -> void:
	var r: float = rng.randf()
	if r < 0.01:
		_just[&"jump"] = true
	elif r < 0.015:
		_just[&"power_1"] = true
	elif r < 0.018:
		_just[&"power_2"] = true
	elif r < 0.022:
		_just[&"interact"] = true
	if rng.randf() < 0.004:
		_held[&"crouch"] = true
	elif rng.randf() < 0.02:
		_held.erase(&"crouch")


func _check_ok(it: Interactable) -> bool:
	match str(_goal.get("check", "")):
		"planted":
			return Game.planted_escape != ""
		"switch":
			return bool(it.get("is_open"))
		"keypad":
			return level.has_method("is_gate_open") and level.is_gate_open(str(it.get("gate_id")))
		"once":
			return _tries >= 1
		"power":
			return player.power_slots.has(it.get("power_id"))
		"carry":
			return player.carried_id != &""
	return false


func _condition(c: String) -> bool:
	if c == "won":
		return Game.phase == Game.Phase.WON
	if c == "getaway":
		return Game.phase == Game.Phase.GETAWAY or Game.phase == Game.Phase.WON
	if c.begins_with("gate:"):
		return level.has_method("is_gate_open") and level.is_gate_open(c.substr(5))
	if c == "peer_near_vault":
		var partner: Player = _other_player(-1)
		return partner != null and partner.power_slots.has(&"phase")
	return false


# --- watchers (every bot, every tick) -------------------------------------------

func _watch(delta: float) -> void:
	var pos: Vector3 = player.global_position
	if pos.y < UNDER_FLOOR_Y and not _below_logged:
		_below_logged = true
		_ev("pt_below_floor", {"pos": _v(pos), "goal": _goal_text(), "phase": Game.phase_name()})
	elif pos.y > -0.5:
		_below_logged = false
	var inside: String = _closed_gate_near(pos, 0.45) if level != null and _nav_ready else ""
	if inside != "" and inside != _inside_gate_logged:
		_ev("pt_inside_closed_gate", {"gate": inside, "pos": _v(pos), "goal": _goal_text()})
	_inside_gate_logged = inside
	_snap_left -= delta
	if _snap_left <= 0.0:
		_snap_left = SNAP_EVERY
		_snapshot()


## World state as this peer sees it, stamped with wall-clock time so analyze.py can line peers up (same machine).
func _snapshot() -> void:
	var ps: Dictionary = {}
	for n: Node in get_tree().get_nodes_in_group(&"players"):
		var p: Player = n as Player
		if p != null:
			ps[str(p.peer_id)] = {"pos": _v(p.global_position), "ko": p.knocked_out, "slots": p.power_slots.map(func(x: StringName) -> String: return String(x)), "carry": String(p.carried_id)}
	var gates: Array = []
	if level != null and "_gates_open" in level:
		for k: String in level._gates_open:
			if level._gates_open[k]:
				gates.append(k)
	gates.sort()
	var carrier: int = level.prize.carrier if level != null and "prize" in level and level.prize != null else 0
	_ev("pt_snap", {"unix": Time.get_unix_time_from_system(), "phase": Game.phase_name(), "planted": Game.planted_escape,
		"alarm": Game.alarm_level, "collapse_left": snappedf(Game.collapse_time_left, 0.1), "gates": gates, "carrier": carrier, "players": ps})


## Once, at start: can the navmesh reach every interactable and exit from where this bot stands?
func _reachability_report() -> void:
	if role != "route_host":
		return
	var from: Vector3 = NavigationServer3D.map_get_closest_point(_map(), player.global_position)
	for n: Node in get_tree().get_nodes_in_group(Interactable.GROUP):
		var it: Interactable = n as Interactable
		if it == null or not level.is_ancestor_of(it):
			continue
		_reach_one(from, String(it.name), it.global_position, it.interact_range)
	if "_exits" in level:
		for e: Dictionary in level._exits:
			_reach_one(from, "exit_" + str(e["escape"]), (e["box"] as AABB).get_center(), 1.5)
	for g: Node in get_tree().get_nodes_in_group(&"gate"):
		if g is Node3D and level.is_ancestor_of(g):
			_ev("pt_gate", {"gate": str(g.get_meta("gate_id", "")), "type": str(g.get_meta("gate_type", "")), "pos": _v((g as Node3D).global_position)})


func _reach_one(from: Vector3, what: String, at: Vector3, rng_m: float) -> void:
	var to: Vector3 = NavigationServer3D.map_get_closest_point(_map(), at)
	var path: PackedVector3Array = NavigationServer3D.map_get_path(_map(), from, to, true)
	var end: Vector3 = path[path.size() - 1] if not path.is_empty() else from
	var gap: float = end.distance_to(at)
	_ev("pt_reach", {"what": what, "at": _v(at), "nav_end": _v(end), "gap": snappedf(gap, 0.1), "range": rng_m,
		"ok": gap <= rng_m + 0.5, "path_len": _path_len(path)})


## Where to stand for `target`: the closest walkable point to it, or for things up in the air (the statue crown) the
## closest walkable point on each floor below it, whichever ends up nearest in 3D.
func _approach_point(target: Vector3, min_y: float = -100.0) -> Vector3:
	var best: Vector3 = NavigationServer3D.map_get_closest_point(_map(), target)
	if min_y > -50.0:
		# A floor at or above min_y is required (Swap canister needs y >= 5): scan a grid around the target for walkable
		# points on that floor and take the one nearest the target (cached per target).
		if _scan_cache.has(target):
			return _scan_cache[target]
		var fy2: float = 6.0 if min_y < 11.0 else 12.0
		var pick: Vector3 = Vector3(target.x, -100.0, target.z)
		for dx: int in range(-12, 13):
			for dz: int in range(-12, 13):
				var q: Vector3 = NavigationServer3D.map_get_closest_point(_map(), Vector3(target.x + dx, fy2 + 0.5, target.z + dz))
				if absf(q.y - (fy2 + 0.5)) < 0.7 and q.distance_to(target) < pick.distance_to(target):
					pick = q
		if pick.y > -50.0:
			_scan_cache[target] = pick
			return pick
	for fy: float in [0.0, 6.0, 12.0]:
		if fy > target.y + 0.5 or fy + 0.5 < min_y:
			continue
		var p: Vector3 = NavigationServer3D.map_get_closest_point(_map(), Vector3(target.x, fy + 0.5, target.z))
		if absf(p.y - (fy + 0.5)) > 1.0:
			continue
		# walk from the projected point back toward the target along the floor: the closest edge point on that floor
		var edge: Vector3 = p
		for k: int in 40:
			var q: Vector3 = NavigationServer3D.map_get_closest_point(_map(), edge.lerp(Vector3(target.x, edge.y, target.z), 0.25))
			if absf(q.y - edge.y) > 0.6 or q.distance_to(target) >= edge.distance_to(target) - 0.01:
				break
			edge = q
		if edge.distance_to(target) < best.distance_to(target):
			best = edge
	return best


# --- gate-aware pathing ------------------------------------------------------------
# The navmesh runs through closed gates (README, "Guards and navmesh"). A player would walk round, so when the straight
# path crosses a closed gate we try every door/stair connection marker as a via point and keep the shortest clear path.

func _gate_aware_path(from: Vector3, to: Vector3) -> PackedVector3Array:
	var direct: PackedVector3Array = NavigationServer3D.map_get_path(_map(), from, to, true)
	if _closed_gates().is_empty() or not _crosses_closed_gate(direct):
		return direct
	var best: PackedVector3Array = PackedVector3Array()
	var best_len: float = INF
	for m: Node in get_tree().get_nodes_in_group(&"connection"):
		if not (m is Node3D) or not level.is_ancestor_of(m):
			continue
		var via: Vector3 = NavigationServer3D.map_get_closest_point(_map(), (m as Node3D).global_position)
		var a: PackedVector3Array = NavigationServer3D.map_get_path(_map(), from, via, true)
		var b: PackedVector3Array = NavigationServer3D.map_get_path(_map(), via, to, true)
		if a.is_empty() or b.is_empty() or _crosses_closed_gate(a) or _crosses_closed_gate(b):
			continue
		var l: float = _path_len(a) + _path_len(b)
		if l < best_len:
			best_len = l
			best = a
			best.append_array(b.slice(1))
	if OS.has_environment("PT_DEBUG"):
		print("gate-aware: closed=%s best_len=%s vias=%d" % [_closed_gates(), best_len, get_tree().get_nodes_in_group(&"connection").size()])
	return best if not best.is_empty() else direct


func _closed_gates() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for g: Node in get_tree().get_nodes_in_group(&"gate"):
		if g is Node3D and level.is_ancestor_of(g) and level.has_method("is_gate_open") \
				and not level.is_gate_open(str(g.get_meta("gate_id", ""))) and str(g.get_meta("gate_type", "")) != "display_case":
			out.append((g as Node3D).global_position)
	return out


func _crosses_closed_gate(path: PackedVector3Array) -> bool:
	var gates: Array[Vector3] = _closed_gates()
	for i: int in range(1, path.size()):
		var a: Vector3 = path[i - 1]
		var b: Vector3 = path[i]
		var steps: int = maxi(1, int(a.distance_to(b) / 0.5))
		for k: int in steps + 1:
			var q: Vector3 = a.lerp(b, float(k) / float(steps))
			for g: Vector3 in gates:
				if _flat_dist(q, g) < 1.3 and absf(q.y - g.y) < 3.0:
					return true
	return false


## Assisted step: the route needs a gate open that no bot can open yet (needs a power the bot does not script, or a
## keycard). Teleport just past the gate along the current path and log it, so the run can go on. Listed in the report.
func _assist_past_gate(gate_id: String, pos: Vector3) -> bool:
	var gpos: Vector3 = Vector3.INF
	for g: Node in get_tree().get_nodes_in_group(&"gate"):
		if g is Node3D and level.is_ancestor_of(g) and str(g.get_meta("gate_id", "")) == gate_id and (g as Node3D).global_position.distance_to(pos) < 3.5:
			gpos = (g as Node3D).global_position
	if gpos == Vector3.INF:
		return false
	var crossed: bool = false
	for i: int in range(1, _path.size()):
		var a: Vector3 = _path[i - 1]
		var b: Vector3 = _path[i]
		var steps: int = maxi(1, int(a.distance_to(b) / 0.3))
		for k: int in steps + 1:
			var q: Vector3 = a.lerp(b, float(k) / float(steps))
			var d: float = _flat_dist(q, gpos)
			if d < 1.0:
				crossed = true
			elif crossed and d > 2.0:
				_ev("pt_assist", {"gate": gate_id, "from": _v(pos), "to": _v(q), "goal": _goal_text(), "phase": Game.phase_name()})
				player.global_position = q + Vector3(0.0, 0.2, 0.0)
				player.velocity = Vector3.ZERO
				_path = PackedVector3Array()
				_progress_ref = player.global_position
				_progress_t = 0.0
				_stuck_total = 0.0
				return true
	return false


func _closed_gate_near(pos: Vector3, r: float) -> String:
	for g: Node in get_tree().get_nodes_in_group(&"gate"):
		if g is Node3D and level.is_ancestor_of(g) and level.has_method("is_gate_open") \
				and not level.is_gate_open(str(g.get_meta("gate_id", ""))) and _flat_dist((g as Node3D).global_position, pos) < r \
				and absf((g as Node3D).global_position.y - pos.y) < 2.5:
			return str(g.get_meta("gate_id", ""))
	return ""


# --- helpers ----------------------------------------------------------------------

func _map() -> RID:
	return player.get_world_3d().navigation_map


func _find(node_name: String) -> Node:
	return level.get_node_or_null(node_name) if level != null else null


func _exit_box(escape: String) -> AABB:
	if level != null and "_exits" in level:
		for e: Dictionary in level._exits:
			if str(e["escape"]) == escape:
				return e["box"]
	return AABB()


## 1 = the host, -1 = nearest other player.
func _other_player(which: int) -> Player:
	var best: Player = null
	var best_d: float = INF
	for n: Node in get_tree().get_nodes_in_group(&"players"):
		var p: Player = n as Player
		if p == null or p == player:
			continue
		if which == 1 and p.peer_id == 1:
			return p
		var d: float = p.global_position.distance_to(player.global_position)
		if which == -1 and d < best_d:
			best_d = d
			best = p
	return best


func _face(at: Vector3) -> void:
	var to: Vector3 = at - player.global_position
	if Vector2(to.x, to.z).length() > 0.05:
		_yaw = atan2(-to.x, -to.z)


func _goal_text() -> String:
	if _goal.is_empty():
		return ""
	if _goal.has("to"):
		return "explore#%d->%s" % [int(_goal.get("explore", 0)), _v(_goal["to"])]
	return JSON.stringify(_goal)


func _ev(n: String, data: Dictionary) -> void:
	data["peer"] = player.peer_id if player != null else 0
	Log.event(n, data)


static func _flat_dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


static func _path_len(path: PackedVector3Array) -> float:
	var l: float = 0.0
	for i: int in range(1, path.size()):
		l += path[i].distance_to(path[i - 1])
	return snappedf(l, 0.1)


static func _v(v: Vector3) -> Array:
	return [snappedf(v.x, 0.1), snappedf(v.y, 0.1), snappedf(v.z, 0.1)]
