extends SceneTree

var _fails: int = 0


func _check(cond: bool, label: String) -> void:
	if not cond:
		print("FAIL ", label)
		_fails += 1


func _near(a: float, b: float, eps: float = 0.05) -> bool:
	return absf(a - b) <= eps


func _run(m: GeraldModel, seconds: float) -> void:
	var n: int = roundi(seconds / 0.5)
	for i in n:
		m.step(0.5)


func _make(bonus: float = 0.0) -> GeraldModel:
	var path: String = ProjectSettings.globalize_path("res://").path_join("../docs/levels/level_03_deep_sleeper.json")
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	var d: Dictionary = JSON.parse_string(f.get_as_text())
	var m: GeraldModel = GeraldModel.new().configure(d["noise"], d["tilt"], Vector3(43, 0, 19))
	m.sedation_bonus = bonus
	return m


func _initialize() -> void:
	var east: Vector3 = Vector3(63, 0, 19)
	var north: Vector3 = Vector3(43, 0, 1)
	var m: GeraldModel = _make()
	_check(m.stir_at == 35.0 and m.max_wake == 18.0 and m.cooldown_s == 6.0, "config loaded")

	# decay timing: nothing for 3 s of quiet, then 1/s
	m.add_noise(20.0, Vector3(43, 0, 19))
	_run(m, 3.0)
	_check(_near(m.noise, 20.0), "no decay within 3 s")
	_run(m, 5.0)
	_check(_near(m.noise, 15.0), "decays 1/s after delay")
	m.add_noise(-10.0, Vector3.ZERO)
	_check(_near(m.noise, 5.0), "negative lowers")
	m.add_noise(500.0, Vector3(43, 0, 19))
	_check(m.noise == 100.0, "clamped to 100")

	# tiers and sedation bonus
	m = _make()
	m.add_noise(34.0, east)
	m.step(0.1)
	_check(m.tier == &"calm", "34 calm")
	m.add_noise(1.0, east)
	m.step(0.1)
	_check(m.tier == &"stir", "35 stir")
	m.add_noise(30.0, east)
	m.step(0.1)
	_check(m.tier == &"shift", "65 shift")
	m = _make(15.0)
	m.add_noise(20.0, east)
	m.step(0.1)
	_check(m.tier == &"stir", "bonus: 20 is stir")
	m.add_noise(30.0, east)
	m.step(0.1)
	_check(m.tier == &"shift", "bonus: 50 is shift")

	# direction rule
	m = _make()
	m.add_noise(70.0, east)
	_run(m, 1.0)
	_check(m.lean_dir == Vector2(1, 0), "bell east -> (1,0)")
	m = _make()
	m.add_noise(70.0, north)
	_run(m, 1.0)
	_check(m.lean_dir == Vector2(0, -1), "gong north -> (0,-1)")
	m = _make()
	m.add_noise(70.0, Vector3(43, 0, 37))
	_run(m, 1.0)
	_check(m.lean_dir == Vector2(0, 1), "south -> (0,1)")

	# ramp / hold / ramp out / cooldown (noise 99 stays in shift for the whole test)
	m = _make()
	m.add_noise(99.0, east)
	_run(m, 1.0)
	_check(m.tier == &"shift" and _near(m.lean_deg, 4.0), "ramp in halfway 4 deg")
	_run(m, 1.0)
	_check(_near(m.lean_deg, 8.0), "ramp in done 8 deg")
	_run(m, 8.0)
	_check(_near(m.lean_deg, 8.0), "hold at 8 deg")
	_run(m, 1.5)
	_check(_near(m.lean_deg, 4.0), "ramp out halfway")
	_run(m, 1.5)
	_check(m.lean_deg == 0.0 and m.lean_dir == Vector2.ZERO, "flat after ramp out")
	m.add_noise(1.0, east)
	_run(m, 5.0)
	_check(m.lean_deg == 0.0, "cooldown blocks new lean")
	_run(m, 1.5)
	_check(m.lean_deg > 0.0, "new lean after cooldown")

	# wake
	m = _make()
	m.add_noise(100.0, east)
	m.step(0.1)
	_check(m.woke_this_step and m.noise == 60.0 and m.tier == &"wake", "wake and drop to 60")
	_run(m, 2.0)
	_check(_near(m.lean_deg, 18.0), "wake lean 18 deg")
	m.step(0.1)
	_check(not m.woke_this_step, "woke flag clears")

	# snore cycle
	m = _make()
	_run(m, 3.0)
	_check(m.is_inhaling() and m.lean_dir == Vector2(-1, 0) and _near(m.lean_deg, 2.0), "inhale west 2 deg")
	_run(m, 6.0)
	_check(not m.is_inhaling() and m.lean_dir == Vector2(1, 0) and _near(m.lean_deg, 2.0), "exhale east 2 deg")
	_run(m, 11.0)
	_check(m.lean_deg == 0.0 and not m.is_inhaling(), "flat between breaths")
	_run(m, 20.0)
	_check(m.is_inhaling(), "second inhale at 40 s")

	# force_lean override
	m = _make()
	m.force_lean(Vector2(1, 0), 12.0, 8.0)
	_run(m, 4.0)
	_check(_near(m.lean_deg, 12.0) and m.lean_dir == Vector2(1, 0), "forced lean 12 deg east")
	_run(m, 12.0)
	_check(m.lean_deg == 0.0, "forced lean ends")

	# lock_noise
	m = _make()
	m.lock_noise(50.0, 10.0)
	m.add_noise(30.0, east)
	_run(m, 8.0)
	_check(m.noise == 50.0, "locked ignores adds and decay")
	_run(m, 4.0)
	m.add_noise(10.0, east)
	_check(m.noise == 60.0 or m.noise > 50.0, "unlocked after time")

	# encode / decode
	m = _make()
	m.add_noise(70.0, north)
	_run(m, 3.0)
	var bytes: PackedByteArray = m.encode()
	_check(bytes.size() == 5, "snapshot is 5 bytes")
	var r: GeraldModel = _make()
	r.decode(bytes)
	_check(r.noise == roundf(m.noise) and r.tier == m.tier and r.lean_dir == m.lean_dir and _near(r.lean_deg, m.lean_deg, 0.1), "round trip")

	# gravity vector
	m = _make()
	m.add_noise(70.0, east)
	_run(m, 3.0)
	var g: Vector3 = m.gravity_vector()
	_check(_near(g.length(), 1.0, 0.0001) and g.x > 0.0 and g.y < 0.0, "gravity unit and toward east")
	_check(m.slide_dir() == m.lean_dir, "slide_dir")

	if _fails == 0:
		print("PASS test_gerald_model")
		quit(0)
	else:
		print("FAIL test_gerald_model (", _fails, ")")
		quit(1)
