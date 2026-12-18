extends SceneTree
## Combat: element defs, heat, ray vs capsule, guard hp / KO / burn / stagger. Pure logic, no scenes.
## Run: godot --headless --path game -s res://tests/test_combat.gd

const DT: float = 1.0 / 60.0
var failures: int = 0

func check(cond: bool, what: String) -> void:
	if not cond:
		failures += 1
		print("  FAIL: ", what)

func make_manager(n: int = 1) -> GuardManager:
	var m := GuardManager.new()
	m.spawn_agents = false
	root.add_child(m)
	var defs: Array = []
	for i: int in n:
		defs.append({"id": StringName("g%d" % i), "pos": Vector3(i * 10.0, 0, 0), "facing_deg": 0.0})
	m.target_provider = func() -> Array: return []
	m.los_func = Callable()
	m.setup(defs)
	return m

func _initialize() -> void:
	await process_frame
	test_defs()
	test_capsule()
	test_heat()
	test_hp_ko()
	test_burn()
	test_stagger_and_wake()
	test_aim_clamp()
	test_aim_point()
	test_tide_gale()
	print("test_combat: %s (%d failures)" % ["PASS" if failures == 0 else "FAIL", failures])
	quit(1 if failures > 0 else 0)

func test_defs() -> void:
	check(ElementDefs.element_for_color(0) == ElementDefs.EMBER and ElementDefs.element_for_color(4) == ElementDefs.EMBER, "color 0 mod 4 is ember")
	check(ElementDefs.element_for_color(1) == ElementDefs.STONE and ElementDefs.element_for_color(5) == ElementDefs.STONE, "color 1 mod 4 is stone")
	check(ElementDefs.element_for_color(2) == ElementDefs.TIDE and ElementDefs.element_for_color(3) == ElementDefs.GALE and ElementDefs.element_for_color(4) == ElementDefs.EMBER, "colors 2/3/4 cycle tide, gale, ember")
	check(ElementDefs.ALL.size() == 4 and ElementDefs.ALL.has(ElementDefs.TIDE) and ElementDefs.ALL.has(ElementDefs.GALE), "ALL has four elements")
	for el: StringName in ElementDefs.ALL:
		var d: Dictionary = ElementDefs.get_def(el)
		var p: Dictionary = d["primary"]
		check(float(p["damage"]) > 0.0 and float(p["rate"]) > 0.0 and float(p["range"]) > 0.0, "%s primary sane" % el)
		check(float(d["q"]["cooldown"]) > 0.0 and float(d["r"]["cooldown"]) > 0.0, "%s cooldowns positive" % el)
	var e: Dictionary = ElementDefs.primary(ElementDefs.EMBER)
	check(is_equal_approx(float(e["damage"]), 10.0) and is_equal_approx(float(e["rate"]), 0.22) and is_equal_approx(float(e["range"]), 14.0), "ember bolt 10 / 0.22 / 14")
	var s: Dictionary = ElementDefs.primary(ElementDefs.STONE)
	check(is_equal_approx(float(s["damage"]), 20.0) and is_equal_approx(float(s["rate"]), 1.0) and is_equal_approx(float(s["range"]), 18.0) and is_equal_approx(float(s["stagger"]), 0.8), "stone rock 20 / 1.0 / 18 / stagger 0.8")
	check(float(s["heat_per_shot"]) == 0.0, "stone has no heat")
	check(is_equal_approx(float(ElementDefs.get_def(ElementDefs.EMBER)["q"]["cooldown"]), 12.0) and is_equal_approx(float(ElementDefs.get_def(ElementDefs.EMBER)["r"]["damage"]), 35.0), "ember q 12 s, r 35 dmg")
	check(is_equal_approx(float(ElementDefs.get_def(ElementDefs.STONE)["r"]["radius"]), 5.0) and is_equal_approx(float(ElementDefs.get_def(ElementDefs.STONE)["q"]["cooldown"]), 8.0), "stone slam 5 m, bulwark 8 s")
	check(ElementDefs.shots_to_ko(ElementDefs.EMBER, GuardBrain.MAX_HP) == 4, "40 hp = 4 ember hits")
	check(ElementDefs.shots_to_ko(ElementDefs.STONE, GuardBrain.MAX_HP) == 2, "40 hp = 2 rocks")
	check(ElementDefs.in_wall(Vector3(0, 0, 0.2), Vector3.ZERO, Vector3.RIGHT, 3.0, 0.5), "point inside wall box")
	check(not ElementDefs.in_wall(Vector3(4, 0, 0), Vector3.ZERO, Vector3.RIGHT, 3.0, 0.5), "point beyond wall end")

func test_tide_gale() -> void:
	var t: Dictionary = ElementDefs.get_def(ElementDefs.TIDE)
	check(is_equal_approx(float(t["primary"]["damage"]), 5.0) and is_equal_approx(float(t["primary"]["soak"]), 4.0), "tide jet 5 dmg, soaked 4 s")
	check(is_equal_approx(float(t["q"]["diameter"]), 5.0) and is_equal_approx(float(t["q"]["duration"]), 8.0) and is_equal_approx(float(t["q"]["stagger"]), 1.5) and is_equal_approx(float(t["q"]["cooldown"]), 10.0), "slick 5 m, 8 s, 1.5 s, 10 s cd")
	check(is_equal_approx(float(t["r"]["range"]), 15.0) and is_equal_approx(float(t["r"]["cooldown"]), 20.0) and is_equal_approx(float(t["r"]["radius"]), 3.0), "lifeline 15 m, 20 s cd, 3 m short radius")
	var g: Dictionary = ElementDefs.get_def(ElementDefs.GALE)
	check(is_equal_approx(float(g["primary"]["damage"]), 4.0) and is_equal_approx(float(g["primary"]["push"]), 2.0), "gale puff 4 dmg, push 2 m")
	check(is_equal_approx(float(g["q"]["range"]), 8.0) and is_equal_approx(float(g["q"]["shove"]), 3.0) and is_equal_approx(float(g["q"]["stagger"]), 0.6) and is_equal_approx(float(g["q"]["cooldown"]), 6.0), "gust 8 m, shove 3, stagger 0.6, 6 s cd")
	check(is_equal_approx(float(g["r"]["lift"]), 6.0) and is_equal_approx(float(g["r"]["glide"]), 3.0), "updraft 6 m lift, 3 s glide")
	check(is_equal_approx(float(g["r"]["launch_speed"]) * float(g["r"]["launch_time"]), 6.0), "updraft launch speed x time = 6 m")
	check(ElementDefs.steam_triggers(2.0, ElementDefs.EMBER) and not ElementDefs.steam_triggers(0.0, ElementDefs.EMBER) and not ElementDefs.steam_triggers(2.0, ElementDefs.STONE), "steam: soaked + ember only")
	check(ElementDefs.freeze_triggers(1.0, ElementDefs.GALE, &"gust") and not ElementDefs.freeze_triggers(1.0, ElementDefs.GALE, &"puff") and not ElementDefs.freeze_triggers(0.0, ElementDefs.GALE, &"gust"), "freeze: soaked + gale gust only")
	check(is_equal_approx(ElementDefs.STEAM_BLIND, 5.0) and is_equal_approx(ElementDefs.STEAM_RADIUS, 3.0) and is_equal_approx(ElementDefs.FREEZE_STAGGER, 3.0), "combo numbers")
	check(ElementDefs.in_cone(Vector3.ZERO, Vector3.FORWARD, Vector3(0, 0, -7), 8.0, 35.0) and not ElementDefs.in_cone(Vector3.ZERO, Vector3.FORWARD, Vector3(0, 0, -9), 8.0, 35.0) and not ElementDefs.in_cone(Vector3.ZERO, Vector3.FORWARD, Vector3(5, 0, -2), 8.0, 35.0), "cone range and angle")
	check(ElementDefs.in_puddle(Vector3(2.0, 0, 0), Vector3.ZERO, 5.0) and not ElementDefs.in_puddle(Vector3(2.6, 0, 0), Vector3.ZERO, 5.0), "puddle is 5 m across")
	check(is_equal_approx(ElementDefs.push_travel(2.0, -1.0), 2.0) and is_equal_approx(ElementDefs.push_travel(2.0, 1.2), 0.7) and ElementDefs.push_travel(2.0, 0.2) == 0.0, "push stops short of walls")
	check(ElementDefs.ray_near_point(Vector3.ZERO, Vector3.FORWARD, 15.0, Vector3(0.5, 0, -10), 1.3) > 0.0 and ElementDefs.ray_near_point(Vector3.ZERO, Vector3.FORWARD, 15.0, Vector3(0, 0, -16), 1.3) < 0.0, "lifeline ray pick")
	# soaked status on the manager: ticks down, steam clears it, freeze staggers
	var m: GuardManager = make_manager(2)
	m.apply_soaked(&"g0", 4.0)
	check(is_equal_approx(m.soaked_left(&"g0"), 4.0), "soaked applied")
	m.tick_statuses(1.0)
	check(is_equal_approx(m.soaked_left(&"g0"), 3.0), "soaked ticks down")
	check(ElementDefs.steam_triggers(m.soaked_left(&"g0"), ElementDefs.EMBER), "soaked guard + ember = steam")
	m.clear_soaked(&"g0")
	check(m.soaked_left(&"g0") == 0.0 and not ElementDefs.steam_triggers(m.soaked_left(&"g0"), ElementDefs.EMBER), "steam consumes soaked")
	m.apply_soaked(&"g1", 4.0)
	if ElementDefs.freeze_triggers(m.soaked_left(&"g1"), ElementDefs.GALE, &"gust"):
		m.clear_soaked(&"g1")
		m.apply_stagger(&"g1", ElementDefs.FREEZE_STAGGER)
	check(is_equal_approx(float(m.get_status(&"g1")["stagger"]), 3.0) and m.soaked_left(&"g1") == 0.0, "soaked + gust = 3 s stagger")
	m.queue_free()

func test_capsule() -> void:
	var base := Vector3(0, 0, -5)
	var o := Vector3(0, 1.0, 0)
	check(absf(ElementDefs.ray_vs_capsule(o, Vector3.FORWARD, 20.0, base) - 4.55) < 0.01, "straight hit at the near surface (4.55)")
	check(ElementDefs.ray_vs_capsule(o, Vector3.FORWARD, 4.0, base) < 0.0, "too short misses")
	check(ElementDefs.ray_vs_capsule(Vector3(1.0, 1.0, 0), Vector3.FORWARD, 20.0, base) < 0.0, "1 m to the side misses")
	check(ElementDefs.ray_vs_capsule(Vector3(0.4, 1.0, 0), Vector3.FORWARD, 20.0, base) > 0.0, "0.4 m off axis hits")
	check(ElementDefs.ray_vs_capsule(Vector3(0, 2.5, 0), Vector3.FORWARD, 20.0, base) < 0.0, "above the head misses")
	check(ElementDefs.ray_vs_capsule(Vector3(0, 1.7, 0), Vector3.FORWARD, 20.0, base) > 0.0, "head cap hit")
	check(ElementDefs.ray_vs_capsule(Vector3(0, 5, -5), Vector3.DOWN, 20.0, base) > 0.0, "from above hits the head")
	check(ElementDefs.ray_vs_capsule(o, Vector3.BACK, 20.0, base) < 0.0, "shooting away misses")

func test_heat() -> void:
	var p: Dictionary = ElementDefs.primary(ElementDefs.EMBER)
	var st: Dictionary = ElementDefs.new_heat()
	var over: bool = false
	var shots: int = 0
	while not over and shots < 100:
		over = ElementDefs.heat_fire(st, p)
		shots += 1
	check(shots == 13, "overheats on shot 13 (13 x 0.08 >= 1.0), got %d" % shots)
	check(not ElementDefs.heat_can_fire(st), "locked after overheat")
	ElementDefs.heat_tick(st, p, 1.0)
	check(not ElementDefs.heat_can_fire(st), "still locked after 1 s")
	ElementDefs.heat_tick(st, p, 1.01)
	check(ElementDefs.heat_can_fire(st), "unlocked after 2 s")
	var st2: Dictionary = ElementDefs.new_heat()
	ElementDefs.heat_fire(st2, p)
	ElementDefs.heat_tick(st2, p, 1.0)
	check(float(st2["heat"]) == 0.0, "0.08 cools out in under a second at 0.3/s")
	var stone: Dictionary = ElementDefs.new_heat()
	check(not ElementDefs.heat_fire(stone, ElementDefs.primary(ElementDefs.STONE)) and float(stone["heat"]) == 0.0, "stone never heats")
	# sustained fire at the 0.22 s rate: +0.08 per 0.22 s vs 0.066 cooled, so it still overheats
	var sus: Dictionary = ElementDefs.new_heat()
	var t: float = 0.0
	while ElementDefs.heat_can_fire(sus) and t < 60.0:
		ElementDefs.heat_fire(sus, p)
		ElementDefs.heat_tick(sus, p, 0.22)
		t += 0.22
	check(t > 5.0 and t < 20.0, "held fire overheats after a while (%.1f s)" % t)

func test_hp_ko() -> void:
	var m: GuardManager = make_manager()
	var hits: Array = []
	var downs: Array = []
	m.guard_hit.connect(func(id: StringName, hp: float, peer: int) -> void: hits.append([id, hp, peer]))
	m.guard_down.connect(func(id: StringName, peer: int) -> void: downs.append([id, peer]))
	check(is_equal_approx(m.get_hp(&"g0"), 40.0), "guard starts at 40 hp")
	for i: int in 3:
		check(not m.damage_guard(&"g0", 10.0, 7, Vector3(5, 0, 5)), "hit %d does not KO" % (i + 1))
	check(is_equal_approx(m.get_hp(&"g0"), 10.0) and hits.size() == 3, "10 hp left after 3 hits, 3 signals")
	check(downs.is_empty(), "no guard_down yet")
	check(m.damage_guard(&"g0", 10.0, 7), "4th Ember hit knocks out")
	check(downs.size() == 1 and downs[0][1] == 7, "guard_down emitted once with the shooter")
	var b: GuardBrain = m.get_guard(&"g0")
	check(b.knocked_out and b.state == GuardBrain.State.STUNNED, "KO = STUNNED")
	check(not m.damage_guard(&"g0", 10.0, 7), "KO'd guard ignores more damage")
	# a stunned guard must not catch a player standing right next to it
	var caught: Array = []
	b.caught.connect(func(pid: int) -> void: caught.append(pid))
	var hero: GuardTarget = GuardTarget.make(2, Vector3(0, 0, -0.5), 1.0)
	for i: int in 120:
		b.sense([hero], DT, 0, Callable())
		b.move(DT, 0, Callable())
	check(caught.is_empty() and b.target_id == -1, "STUNNED guard cannot spot or catch")
	m.free()

func test_burn() -> void:
	var m: GuardManager = make_manager()
	m.apply_burn(&"g0", 3.0, 4, Vector3(0, 0, 8))
	for i: int in int(1.0 / DT):
		m.step(DT)
	check(absf(m.get_hp(&"g0") - 35.0) < 1.3, "burn does about 5 hp in 1 s (hp %.2f)" % m.get_hp(&"g0"))
	for i: int in int(3.0 / DT):
		m.step(DT)
	check(absf(m.get_hp(&"g0") - 25.0) < 0.8, "burn total about 15 hp over 3 s (hp %.2f)" % m.get_hp(&"g0"))
	check(m.get_status(&"g0").is_empty(), "burn status cleared")
	var before: float = m.get_hp(&"g0")
	for i: int in 120:
		m.step(DT)
	check(is_equal_approx(m.get_hp(&"g0"), before), "no damage after burn ends")
	# burn can kill, and signals fire
	var downs: Array = []
	m.guard_down.connect(func(id: StringName, peer: int) -> void: downs.append(peer))
	m.damage_guard(&"g0", 22.0, 4)
	m.apply_burn(&"g0", 3.0, 4)
	for i: int in int(2.0 / DT):
		m.step(DT)
	check(downs.size() == 1 and m.get_guard(&"g0").knocked_out, "burning can knock a guard out")
	m.free()

func test_stagger_and_wake() -> void:
	var m: GuardManager = make_manager()
	m.apply_stagger(&"g0", 0.8)
	var b: GuardBrain = m.get_guard(&"g0")
	check(b.state == GuardBrain.State.STUNNED, "stagger stuns")
	for i: int in int(0.9 / DT):
		m.step(DT)
	check(b.state != GuardBrain.State.STUNNED, "stagger over after 0.8 s")
	m.stun_guard(&"g0", 25.0)
	m.damage_guard(&"g0", 40.0, 1)
	check(b.knocked_out, "KO'd")
	for i: int in int(26.0 / DT):
		m.step(DT)
	check(not b.knocked_out and is_equal_approx(b.hp, 20.0) and b.state != GuardBrain.State.STUNNED, "wakes after 25 s with 20 hp")
	m.apply_stagger(&"g0", 5.0)
	m.damage_guard(&"g0", 40.0, 1)
	var left: float = 0.0
	for i: int in int(24.0 / DT):
		m.step(DT)
		left += DT
	check(b.knocked_out, "stagger on a KO'd guard never shortens the KO")
	m.free()

func test_aim_clamp() -> void:
	check(ElementDefs.clamp_dir(Vector3.ZERO) == Vector3.FORWARD, "zero dir falls back")
	check(absf(ElementDefs.clamp_dir(Vector3(3, 0, 4)).length() - 1.0) < 0.001, "dir normalised")
	check(absf(ElementDefs.clamp_dir(Vector3(0, 10, 0.1)).y) <= 0.985, "pitch clamped")
	var head := Vector3(0, 1.4, 0)
	check(ElementDefs.clean_origin(Vector3(1, 1.4, 0), head) == Vector3(1, 1.4, 0), "origin within 2 m kept")
	check(ElementDefs.clean_origin(Vector3(5, 1.4, 0), head) == head, "far origin snapped to the head")

func test_aim_point() -> void:
	# camera 0.55 m beside the head line, guard 10 m ahead under the crosshair, head at y 1.5
	var cam := Vector3(0.55, 1.6, 3.0)
	var base := Vector3(0, 0, -10)
	var cdir := (Vector3(0, 1.0, -10) - cam).normalized()
	var tgt: Vector3 = ElementDefs.aim_point(cam, cdir, -1.0, [base])
	check(cam.distance_to(tgt) < 20.0, "guard hit used as aim point, not 40 m")
	var head := Vector3(0, 1.5, 0)
	var d: Vector3 = (tgt - head).normalized()
	check(ElementDefs.ray_vs_capsule(head, d, 40.0, base) > 0.0, "shot from head toward aim point hits the guard")
	var far: Vector3 = ElementDefs.aim_point(cam, cdir, -1.0, [])
	check(absf(cam.distance_to(far) - 40.0) < 0.01, "no hit gives 40 m")
	check(absf(cam.distance_to(ElementDefs.aim_point(cam, cdir, 2.0, [])) - 6.0) < 0.01, "near wall clamped to 6 m")
	check(cam.distance_to(ElementDefs.aim_point(cam, cdir, 5.0, [base])) < 6.01, "wall before guard wins")
