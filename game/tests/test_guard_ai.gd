extends SceneTree
## Guard AI module (game/ai): data loading, patrol, vision, hearing, suspicion, states, power reactions,
## nav, snapshot encoding and a CPU budget check. Pure logic, no level or network needed.

const S := GuardBrain.State
const DT: float = 1.0 / 60.0

var failures: int = 0
var barks: Array = []

func check(cond: bool, what: String) -> void:
	if not cond:
		failures += 1
		print("  FAIL: ", what)

func make(def: Dictionary = {}) -> GuardBrain:
	var d: Dictionary = {"id": &"g", "pos": Vector3.ZERO, "facing_deg": 0.0} # faces -Z
	d.merge(def, true)
	var b: GuardBrain = GuardBrain.new().configure(d)
	barks = []
	b.bark.connect(func(id: StringName) -> void: barks.append(id))
	return b

## Runs sense at 10 Hz and move at 60 Hz for `seconds`.
func run(b: GuardBrain, targets: Array, seconds: float, alarm: int = 0, los: Callable = Callable(), nav: Callable = Callable()) -> void:
	var acc: float = 0.0
	for i: int in int(round(seconds / DT)):
		acc += DT
		if acc >= 0.1:
			acc -= 0.1
			b.sense(targets, 0.1, alarm, los)
		b.move(DT, alarm, nav)

func time_to_chase(flags: int, dist: float) -> float:
	var b: GuardBrain = make()
	var t: GuardTarget = GuardTarget.make(2, Vector3(0, 0, -dist), 3.0, flags)
	var elapsed: float = 0.0
	while elapsed < 30.0 and b.target_id == -1:
		b.sense([t], 0.1, 0, Callable())
		elapsed += 0.1
	return elapsed

func level() -> Dictionary:
	return {
		"units": {"cell_m": 2.0, "grid": [12, 6], "floors": {"ground": 0.0, "upper": 6.0}},
		"rooms": [
			{"id": "a", "floor": "ground", "rect": [0, 0, 4, 5]},
			{"id": "b", "floor": "ground", "rect": [6, 0, 11, 5]},
		],
		"connections": [
			{"id": "d", "floor": "ground", "cell": [5, 4], "type": "door"},
			{"id": "v", "floor": "ground", "cell": [5, 0], "type": "vent"},
		],
		"guards": [
			{"id": "g1", "name": "Dale", "floor": "ground", "start": [8, 2], "route": [], "look_sweep_deg": 70,
				"look_period_s": 6, "sneeze_period_s": 30, "sneeze_s": 2},
			{"id": "g2", "name": "Gary", "floor": "upper", "start": [1, 1], "route": [[1, 1], [3, 1], [3, 3]],
				"wait_s": {"3,1": 4}, "speed_mps": 2.2, "likes": ["snack"]},
		],
	}

func _initialize() -> void:
	await process_frame
	test_data()
	test_patrol()
	test_vision_and_suspicion()
	test_powers()
	test_chase_cycle()
	test_hearing()
	test_alarm()
	test_swap_lure_sneeze()
	test_nav()
	test_manager()
	test_real_level()
	test_perf()
	print("PASS test_guard_ai" if failures == 0 else "FAIL test_guard_ai (%d)" % failures)
	quit(1 if failures > 0 else 0)

func test_data() -> void:
	var defs: Array = GuardData.defs_from_level(level())
	check(defs.size() == 2, "two guard defs")
	check(defs[0]["pos"] == Vector3(17, 0, 5), "cell [8,2] is world (17,0,5), got %s" % defs[0]["pos"])
	check(defs[1]["pos"].y == 6.0, "upper floor y")
	check(defs[1]["route"].size() == 3 and defs[1]["waits"][1] == 4.0 and defs[1]["waits"][0] == 0.0, "route + waits")
	check(defs[0]["blind_period"] == 30.0 and defs[1]["likes"] == [&"snack"], "optional extras")

func test_patrol() -> void:
	var b: GuardBrain = make({"route": PackedVector3Array([Vector3(0, 0, 0), Vector3(4, 0, 0), Vector3(4, 0, 4)]),
		"waits": PackedFloat32Array([0, 2, 0]), "speed": 2.0})
	run(b, [], 2.1)
	check(b.pos.is_equal_approx(Vector3(4, 0, 0)), "reached waypoint 1, at %s" % b.pos)
	run(b, [], 1.5)
	check(b.pos.is_equal_approx(Vector3(4, 0, 0)), "waits 2 s at waypoint 1")
	run(b, [], 2.6)
	check(b.pos.distance_to(Vector3(4, 0, 4)) < 0.3, "reached waypoint 2, at %s" % b.pos)
	run(b, [], 2.0)
	check(b.pos.distance_to(Vector3(0, 0, 0)) < 2.5 and b.state == S.PATROL, "loops back toward start, at %s" % b.pos)
	var s: GuardBrain = make({"sweep_deg": 70.0, "sweep_period": 6.0})
	run(s, [], 1.5)
	check(absf(s.yaw - deg_to_rad(35.0)) < 0.05 and s.pos == Vector3.ZERO, "static guard sweeps, yaw %f" % s.yaw)

func test_vision_and_suspicion() -> void:
	var cfg := GuardConfig.new()
	var front: GuardTarget = GuardTarget.make(2, Vector3(0, 0, -6), 3.0)
	var behind: GuardTarget = GuardTarget.make(3, Vector3(0, 0, 6), 0.0)
	var far: GuardTarget = GuardTarget.make(4, Vector3(0, 0, -20), 3.0)
	var upstairs: GuardTarget = GuardTarget.make(5, Vector3(0, 6, -3), 3.0)
	var bump: GuardTarget = GuardTarget.make(6, Vector3(0, 0, 1.5), 0.0)
	check(GuardPerception.vision_gain(cfg, Vector3.ZERO, 0.0, front, 0) > 0.0, "sees in front")
	check(GuardPerception.vision_gain(cfg, Vector3.ZERO, 0.0, behind, 0) == 0.0, "blind behind")
	check(GuardPerception.vision_gain(cfg, Vector3.ZERO, 0.0, far, 0) == 0.0, "blind past range")
	check(GuardPerception.vision_gain(cfg, Vector3.ZERO, 0.0, upstairs, 0) == 0.0, "blind to other floor")
	check(GuardPerception.vision_gain(cfg, Vector3.ZERO, 0.0, bump, 0) > 0.0, "notices a bump from behind")
	check(GuardPerception.vision_gain(cfg, Vector3.ZERO, PI, behind, 0) > 0.0, "yaw turns the cone")

	var b: GuardBrain = make()
	b.sense([front], 0.1, 0, Callable())
	check(b.suspicion > 0.0 and b.state == S.PATROL, "suspicion starts to fill")
	run(b, [front], 0.5)
	check(b.state == S.INVESTIGATE and barks.has(&"huh"), "investigates at threshold (state %d)" % b.state)
	var walled: GuardBrain = make()
	run(walled, [front], 3.0, 0, func(_e: Vector3, _p: Vector3, _t: GuardTarget) -> bool: return false)
	check(walled.suspicion == 0.0 and walled.state == S.PATROL, "a wall blocks sight")
	var calm: GuardBrain = make()
	calm.sense([front], 0.1, 0, Callable())
	run(calm, [], 4.0)
	check(calm.suspicion == 0.0, "suspicion decays when nothing is around")

func test_powers() -> void:
	var normal: float = time_to_chase(0, 5.0)
	var shrunk: float = time_to_chase(GuardTarget.SHRUNK, 5.0)
	var grown: float = time_to_chase(GuardTarget.GROWN, 5.0)
	var stretched: float = time_to_chase(GuardTarget.STRETCHED, 5.0)
	var phased: float = time_to_chase(GuardTarget.PHASED, 5.0)
	var disguised: float = time_to_chase(GuardTarget.DISGUISED, 5.0)
	check(shrunk > normal * 1.8, "shrunk takes much longer to spot (%.1f vs %.1f)" % [shrunk, normal])
	check(grown < normal * 0.7, "grown is spotted faster (%.1f vs %.1f)" % [grown, normal])
	check(stretched < normal and phased > normal and disguised > normal * 4.0, "stretch/phase/disguise multipliers")
	check(time_to_chase(GuardTarget.SHRUNK, 9.0) >= 30.0, "shrunk hero is invisible past half range")
	check(time_to_chase(GuardTarget.GROWN, 19.0) < 30.0, "grown hero is seen past normal range")
	check(time_to_chase(GuardTarget.DOWNED, 3.0) >= 30.0, "downed heroes are ignored")
	var b: GuardBrain = make()
	run(b, [GuardTarget.make(2, Vector3(0, 0, -4), 3.0, GuardTarget.SHRUNK)], 6.0)
	check(barks.has(&"spotted_shrunk"), "power-specific spotted bark, got %s" % [barks])

func test_chase_cycle() -> void:
	var b: GuardBrain = make({"route": PackedVector3Array([Vector3(0, 0, 0), Vector3(0, 0, -2)]), "speed": 2.0})
	var spotted: Array = []
	var caught: Array = []
	b.spotted.connect(func(p: int) -> void: spotted.append(p))
	b.caught.connect(func(p: int) -> void: caught.append(p))
	var t: GuardTarget = GuardTarget.make(7, Vector3(0, 0, -8), 3.0)
	run(b, [t], 1.6)
	check(spotted == [7] and b.target_id == 7, "chase starts on full suspicion")
	check(b.state == S.CHASE or b.state == S.STUNNED, "in chase (or its reaction beat)")
	t.pos = Vector3(5, 0, -14)
	t.flags = GuardTarget.PHASED
	t.refresh()
	run(b, [t], 1.0)
	check(b.state == S.CHASE and b.pos.x > 0.5, "follows the hero, at %s" % b.pos)
	# hero phases through a wall: gone
	run(b, [], 4.3)
	check(b.state == S.SEARCH and barks.has(&"lost_phase"), "loses a phased hero with the right bark (state %d, %s)" % [b.state, barks])
	run(b, [], 4.2)
	check(b.state == S.RETURN, "gives up and returns (state %d)" % b.state)
	run(b, [], 12.0)
	check(b.state == S.PATROL and b.pos.distance_to(Vector3.ZERO) < 2.1, "back on patrol, at %s" % b.pos)
	# catch
	var c: GuardBrain = make()
	c.caught.connect(func(p: int) -> void: caught.append(p))
	var slow: GuardTarget = GuardTarget.make(9, Vector3(0, 0, -5), 1.0)
	run(c, [slow], 3.5)
	check(caught == [9] and barks.has(&"caught"), "catches a hero who stands still (%s)" % [caught])

func test_hearing() -> void:
	var b: GuardBrain = make()
	var sprinter: GuardTarget = GuardTarget.make(2, Vector3(0, 0, 6), 9.0) # behind
	run(b, [sprinter], 3.0)
	check(b.state != S.PATROL and b.target_id == -1 and b.suspicion <= b.cfg.hear_cap + 0.001, "sprint behind a guard is heard but never a chase by itself")
	check(barks.has(&"heard"), "heard bark")
	var q: GuardBrain = make()
	run(q, [GuardTarget.make(2, Vector3(0, 0, 6), 9.0, GuardTarget.SHRUNK)], 3.0)
	check(q.suspicion == 0.0, "shrunk sprint at 6 m is silent")
	var w: GuardBrain = make()
	run(w, [GuardTarget.make(2, Vector3(0, 0, 6), 5.0)], 3.0)
	check(w.suspicion == 0.0, "walking at 6 m is silent")
	var n: GuardBrain = make()
	n.hear_noise(Vector3(5, 0, 5), 0.5)
	check(n.state == S.INVESTIGATE and barks.has(&"heard_noise"), "one-off noise is investigated")
	run(n, [], 5.0)
	check(n.pos.distance_to(Vector3(5, 0, 5)) < 0.2, "walks to the noise, at %s" % n.pos)

func test_alarm() -> void:
	var b: GuardBrain = make()
	b.sense([GuardTarget.make(2, Vector3(0, 0, -10), 0.0)], 0.1, 2, Callable())
	check(b.target_id == 2, "lockdown: chase on sight")
	var cfg := GuardConfig.new()
	var edge: GuardTarget = GuardTarget.make(2, Vector3(0, 0, -16), 3.0)
	check(GuardPerception.vision_gain(cfg, Vector3.ZERO, 0.0, edge, 0) == 0.0 and GuardPerception.vision_gain(cfg, Vector3.ZERO, 0.0, edge, 1) > 0.0, "alarm 1 widens range by 30%")

func test_swap_lure_sneeze() -> void:
	var b: GuardBrain = make()
	var t: GuardTarget = GuardTarget.make(2, Vector3(0, 0, -9), 3.0)
	run(b, [t], 2.5)
	check(b.state == S.CHASE, "chasing before swap")
	b.on_swap(2, 3)
	check(b.state == S.STUNNED and barks.has(&"swap"), "swap causes a double take")
	var before: Vector3 = b.pos
	run(b, [t], 1.0)
	check(b.pos == before, "stands still during the double take")
	run(b, [t], 0.5)
	check(b.state == S.CHASE or b.state == S.STUNNED and barks.has(&"caught"), "then carries on")

	var g: GuardBrain = make({"likes": [&"snack"]})
	check(g.notice_lure(Vector3(0, 0, -6), &"snack", 6.0) and g.state == S.INVESTIGATE and barks.has(&"lure_snack"), "walks to a Doodled donut")
	run(g, [], 3.0)
	check(g.state == S.SEARCH, "stares at the lure")
	run(g, [], 9.5)
	check(g.state == S.SEARCH, "snack lover lingers twice as long")
	run(g, [], 3.0)
	check(g.state != S.SEARCH, "eventually leaves")

	var d: GuardBrain = make({"blind_period": 3.0, "blind_time": 2.0})
	var front: GuardTarget = GuardTarget.make(2, Vector3(0, 0, -3), 3.0)
	run(d, [], 3.05)
	check(d.is_blind() and barks.has(&"sneeze"), "sneeze window opens")
	run(d, [front], 1.5)
	check(d.suspicion == 0.0, "sees nothing mid-sneeze")
	run(d, [front], 1.0)
	check(d.suspicion > 0.0, "sees again afterwards")

func test_nav() -> void:
	var nav: GuardNav = GuardNav.from_level(level())
	var from := Vector3(3, 0, 1)   # room a, top
	var to := Vector3(15, 0, 1)    # room b, top; the wall column 5 is only open at the door [5,4]
	var path: PackedVector3Array = nav.path(from, to)
	var through_door: bool = path.has(Vector3(9, 0, 9)) and path.has(Vector3(13, 0, 9)) # either side of door [5,4]
	check(through_door and path[path.size() - 1] == to, "path goes through the door, not the vent: %s" % [path])
	nav.set_cell_solid(0.0, Vector2i(5, 4), true)
	check(nav.path(from, to).size() == 1, "no route when the door is shut: falls back to a straight line")
	var b: GuardBrain = make({"pos": from})
	nav.set_cell_solid(0.0, Vector2i(5, 4), false)
	b.hear_noise(to, 0.9)
	var crossed_wall: bool = false
	for i: int in 900:
		b.move(DT, 0, nav.path)
		if b.pos.x > 10.0 and b.pos.x < 12.0 and (b.pos.z < 8.0 or b.pos.z > 10.0):
			crossed_wall = true
		if b.state == S.SEARCH:
			break
	check(not crossed_wall and b.pos.distance_to(to) < 0.2, "guard walks the path, ends at %s" % b.pos)

func test_manager() -> void:
	var m := GuardManager.new()
	m.name = "Guards"
	root.add_child(m)
	var hero: GuardTarget = GuardTarget.make(2, Vector3(17, 0, 11), 3.0) # 6 m south of Dale, who faces south
	m.target_provider = func() -> Array: return [hero]
	m.los_func = Callable()
	m.setup_from_level(level())
	check(m.brains.size() == 2 and m.agents.size() == 2 and m.get_guard(&"g2").display_name == "Gary", "setup from level data")
	var lines: Array = []
	var spotted: Array = []
	m.bark.connect(func(gid: StringName, bid: StringName, line: String) -> void: lines.append([gid, bid, line]))
	m.player_spotted.connect(func(gid: StringName, peer: int) -> void: spotted.append([gid, peer]))
	for i: int in 240:
		m.step(DT)
	check(spotted == [[&"g1", 2]], "manager raises player_spotted once (%s)" % [spotted])
	check(lines.size() > 0 and String(lines[0][2]) != "", "bark signal carries a line (%s)" % [lines])
	check(m.get_guard(&"g2").state == S.PATROL, "guard on the other floor did not notice")
	# snapshot round trip into a second manager, as a client would do
	var c := GuardManager.new()
	c.spawn_agents = false
	root.add_child(c)
	c.setup_from_level(level())
	c.apply_snapshot(m.encode_snapshot())
	var a: GuardBrain = m.get_guard(&"g1")
	var z: GuardBrain = c.get_guard(&"g1")
	check(m.encode_snapshot().size() == 12, "6 bytes per guard")
	check(z.state == a.state and z.pos.distance_to(a.pos) < 0.03 and absf(angle_difference(z.yaw, a.yaw)) < 0.03 and absf(z.suspicion - a.suspicion) < 0.02,
		"snapshot round trip (%s vs %s)" % [z.pos, a.pos])
	# lure + noise + swap through the manager
	m.setup_from_level(level())
	hero.pos = Vector3(100, 0, 100)
	m.add_lure(Vector3(17, 0, 9), &"door", 5.0)
	for i: int in 30:
		m.step(DT)
	check(m.get_guard(&"g1").state == S.INVESTIGATE, "manager shows lures to guards in view")
	m.emit_noise(Vector3(3, 6, 3), 20.0, 0.6)
	check(m.get_guard(&"g2").state == S.INVESTIGATE, "noise reaches guards on that floor only")
	m.free()
	c.free()

func test_real_level() -> void:
	var path: String = ProjectSettings.globalize_path("res://").path_join("../docs/levels/level_01_opening_night.json")
	var lvl: Dictionary = GuardData.load_json(path)
	if lvl.is_empty():
		print("  (level 01 JSON not in this checkout, skipped)")
		return
	var defs: Array = GuardData.defs_from_level(lvl)
	var nav: GuardNav = GuardNav.from_level(lvl)
	check(defs.size() == 6, "level 01 has six guards")
	# Darlene (g2) must look away from the keycard for >= 2 s in one stretch so it can be grabbed unseen.
	var card := Vector3.ZERO
	for it: Dictionary in lvl.get("markers", []):
		if it.get("type", "") == "keycard":
			card = GuardData.cell_to_world(it["cell"], 2.0, 0.0)
	check(card.distance_to(Vector3(61.0, 0.0, 22.5)) < 1.0, "keycard is near world (61, 22.5): %s" % card)
	for def: Dictionary in defs:
		if def["id"] == &"g2":
			var dar: GuardBrain = GuardBrain.new().configure(def)
			var cfg := GuardConfig.new()
			var best: float = 0.0
			var cur: float = 0.0
			for i: int in 60 * 40:
				dar.move(DT, 0, Callable())
				if GuardPerception.sees_point(cfg, dar.pos, dar.yaw, card, 0):
					cur = 0.0
				else:
					cur += DT
					best = maxf(best, cur)
			check(best >= 2.0, "Darlene's cone leaves the keycard for >= 2 s (best %.2f s)" % best)
	for def: Dictionary in defs:
		var b: GuardBrain = GuardBrain.new().configure(def)
		var route: PackedVector3Array = def["route"]
		for i: int in route.size():
			var p: PackedVector3Array = nav.path(route[i], route[(i + 1) % route.size()])
			check(p.size() >= 1, "%s leg %d has a path" % [def["id"], i])
		for i: int in 3600:
			b.move(DT, 0, nav.path)
		check(b.state == S.PATROL, "%s patrols for a minute" % def["id"])

func test_perf() -> void:
	var m := GuardManager.new()
	m.spawn_agents = false
	root.add_child(m)
	var defs: Array = []
	for i: int in 200:
		var o := Vector3((i % 20) * 6.0, 0, (i / 20) * 6.0)
		defs.append({"id": StringName("p%d" % i), "pos": o, "speed": 2.0,
			"route": PackedVector3Array([o, o + Vector3(4, 0, 0), o + Vector3(4, 0, 4), o + Vector3(0, 0, 4)])})
	var heroes: Array = []
	for i: int in 4:
		heroes.append(GuardTarget.make(i + 1, Vector3(20 + i * 25, 0, 20 + i * 5), 6.0))
	m.target_provider = func() -> Array: return heroes
	m.los_func = Callable()
	m.setup(defs)
	var t0: int = Time.get_ticks_usec()
	for i: int in 600:
		heroes[i % 4].pos.x += 0.1
		m.step(DT)
	var per_tick_us: float = float(Time.get_ticks_usec() - t0) / 600.0
	print("  perf: 200 guards, 4 heroes: %.0f us per physics tick (%.2f us per guard)" % [per_tick_us, per_tick_us / 200.0])
	check(per_tick_us < 3000.0, "200 guards cost under 3 ms per tick on a slow CI core (%.0f us)" % per_tick_us)
	m.free()
