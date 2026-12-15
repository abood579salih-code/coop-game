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
	if menu.find_children("*", "OptionButton", true, false).size() != 3:
		failures += 1
		print("  FAIL: settings screen should have preset, scale and FPS dropdowns")
	menu.queue_free()
	world.queue_free()
	await process_frame
	print("PASS test_graphics_settings" if failures == 0 else "FAIL test_graphics_settings (%d)" % failures)
	quit(1 if failures > 0 else 0)
