extends SceneTree
## Quality presets are complete and obey the light budget, headless apply is a no-op, LevelLighting returns early,
## and the Settings screen builds. Needs the autoloads (Gfx, Game, Sfx via Menu theme).


func _initialize() -> void:
	var failures: int = 0
	var gfx: Node = root.get_node_or_null("Gfx")
	if gfx == null:
		print("  FAIL: Gfx autoload missing")
		print("FAIL test_graphics_settings (1)")
		quit(1)
		return
	var keys: Array = (gfx.PRESETS["high"] as Dictionary).keys()
	for name: String in gfx.PRESET_NAMES:
		var d: Dictionary = gfx.PRESETS[name]
		for k: Variant in keys:
			if not d.has(k):
				failures += 1
				print("  FAIL: preset %s lacks %s" % [name, k])
		if name != "ultra" and int(d["shadow_lights"]) > 8:
			failures += 1
			print("  FAIL: preset %s allows %d shadowed lights (budget 8)" % [name, d["shadow_lights"]])
	if gfx.DEFAULT_PRESET != "high" or not gfx.PRESETS.has(gfx.preset):
		failures += 1
		print("  FAIL: default preset should be high and valid")
	for pair: Array in [[0, 3], [1, 5], [2, 8]]:
		var lo: int = int(gfx.PRESETS[gfx.PRESET_NAMES[pair[0]]]["shadow_lights"])
		if lo != pair[1]:
			failures += 1
			print("  FAIL: shadow light budget for %s is %d, expected %d" % [gfx.PRESET_NAMES[pair[0]], lo, pair[1]])
	var world: Node3D = Node3D.new()
	root.add_child(world)
	var level_lighting: GDScript = load("res://render/level_lighting.gd")
	if level_lighting.apply(world, "level_01") != null or world.get_child_count() != 0:
		failures += 1
		print("  FAIL: LevelLighting must do nothing headless")
	var mesh_holder: MeshInstance3D = MeshInstance3D.new()
	(load("res://render/player_readability.gd") as GDScript).apply(mesh_holder)
	if mesh_holder.material_overlay != null:
		failures += 1
		print("  FAIL: PlayerReadability must do nothing headless")
	mesh_holder.free()
	var menu: Control = (load("res://ui/settings_menu.gd") as GDScript).new()
	root.add_child(menu)
	await process_frame
	# The menu has many dropdowns (tabs, text size, ...): look for the graphics ones by their contents.
	var found: Dictionary = {"preset": false, "scale": false, "fps": false, "aa": false}
	for ob: Node in menu.find_children("*", "OptionButton", true, false):
		var b: OptionButton = ob as OptionButton
		var items: Array[String] = []
		for i: int in b.item_count:
			items.append(b.get_item_text(i))
		if items == ["Low", "Medium", "High", "Ultra"]:
			found["preset"] = true
		elif items.has("Preset default") and items.has("50%") and items.has("100%"):
			found["scale"] = true
		elif items.has("Uncapped") and items.has("60"):
			found["fps"] = true
		elif items.has("SMAA") and items.has("TAA") and items.has("FXAA") and items.has("Off"):
			found["aa"] = true
			for m: String in ["FSR 2 (upscaled TAA)", "MSAA 2x"]:
				if not items.has(m):
					failures += 1
					print("  FAIL: AA dropdown lacks %s" % m)
	for k: String in found:
		if not found[k]:
			failures += 1
			print("  FAIL: settings screen lacks the %s dropdown" % k)
	menu.queue_free()
	world.queue_free()
	await process_frame
	print("PASS test_graphics_settings" if failures == 0 else "FAIL test_graphics_settings (%d)" % failures)
	quit(1 if failures > 0 else 0)
