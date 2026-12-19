extends SceneTree
## GpuWatchdog's step-down decision (pure function) and Gfx's first-run adapter choice.


func _initialize() -> void:
	var f: int = 0
	var W: GDScript = load("res://render/gpu_watchdog.gd")
	var G: GDScript = load("res://render/graphics_settings.gd")
	var st: Dictionary = {"low_secs": 0, "cooldown": 0}
	var fired: Array[int] = []
	# 30 s at 5 FPS after startup: lowers at the 8th low second, then again only after the 10 s cooldown.
	for t: int in range(20, 50):
		st = W.decide(st, 5.0, 1 << 30, t, true)
		if st["lower"]:
			fired.append(t)
	if fired != [27, 38, 49] and fired != [27, 37, 47]:
		f += 1
		print("  FAIL: low FPS step times %s" % [fired])
	if fired.size() >= 2 and fired[1] - fired[0] < W.STEP_COOLDOWN_SECONDS:
		f += 1
		print("  FAIL: cooldown not respected")
	# One good second resets the streak.
	st = {"low_secs": 0, "cooldown": 0}
	for t: int in range(20, 27):
		st = W.decide(st, 5.0, 0, t, true)
	st = W.decide(st, 60.0, 0, 27, true)
	st = W.decide(st, 5.0, 0, 28, true)
	if st["lower"] or st["low_secs"] != 1:
		f += 1
		print("  FAIL: streak should reset on a good second")
	# VRAM over 8 GB triggers at once, good FPS or not.
	st = W.decide({"low_secs": 0, "cooldown": 0}, 144.0, W.VRAM_LIMIT_BYTES + 1, 40, true)
	if not st["lower"]:
		f += 1
		print("  FAIL: VRAM over the limit should lower")
	# Exactly at the limit does not.
	st = W.decide({"low_secs": 0, "cooldown": 0}, 144.0, W.VRAM_LIMIT_BYTES, 40, true)
	if st["lower"]:
		f += 1
		print("  FAIL: VRAM at the limit should not lower")
	# Nothing left to give up: never fires.
	st = W.decide({"low_secs": 99, "cooldown": 0}, 1.0, W.VRAM_LIMIT_BYTES * 2, 99, false)
	if st["lower"]:
		f += 1
		print("  FAIL: must not lower when can_lower is false")
	# Startup grace: low FPS while loading is ignored.
	st = W.decide({"low_secs": 0, "cooldown": 0}, 2.0, 0, 3, true)
	if st["low_secs"] != 0:
		f += 1
		print("  FAIL: startup grace ignored")
	# First-run preset: never ultra, weak cards low, modern cards high.
	for c: Array in [["NVIDIA GeForce RTX 5070", "high"], ["NVIDIA GeForce RTX 4060 Laptop GPU", "high"], ["Intel(R) UHD Graphics 620", "low"],
			["NVIDIA GeForce GTX 1060 6GB", "medium"], ["", "high"], ["AMD Radeon RX 7800 XT", "high"]]:
		var got: String = G.preset_for_adapter(c[0])
		if got != c[1] or got == "ultra":
			f += 1
			print("  FAIL: adapter '%s' -> %s, expected %s" % [c[0], got, c[1]])
	# Gfx auto-lowering walks high -> medium -> low then stops, and does not touch the saved preset.
	var gfx: Node = root.get_node_or_null("Gfx")
	if gfx == null:
		f += 1
		print("  FAIL: Gfx autoload missing")
	else:
		gfx.preset = "ultra"
		var seq: Array[String] = []
		while gfx.can_auto_lower():
			seq.append(gfx.auto_lower())
		if seq != ["high", "medium", "low"] or gfx.auto_lower() != "":
			f += 1
			print("  FAIL: step sequence %s" % [seq])
		if gfx.effective_scale() != 0.5:
			f += 1
			print("  FAIL: auto level should force scale 0.5")
		gfx.auto_level = 0
		gfx.preset = gfx.DEFAULT_PRESET
	if f == 0:
		print("PASS test_gpu_watchdog")
		quit(0)
	else:
		print("FAIL test_gpu_watchdog (%d)" % f)
		quit(1)
