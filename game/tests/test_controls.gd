extends SceneTree
## Controls (game/input/): key names, rebinding with conflict swap, reserved keys, save/load, the input gate,
## toggle sprint/crouch and the Controls screen building headless. Never touches the player's real controls.cfg.


var failures: int = 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		failures += 1
		print("  FAIL: ", msg)


func _initialize() -> void:
	Bindings.path = "user://test_controls_tmp.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Bindings.path))
	Bindings.ensure_loaded()
	check(Bindings.glyph(&"power_1") == "1" and Bindings.glyph(&"power_2") == "2", "powers on 1 / 2")
	check(Bindings.glyph(&"fire") == "LMB" and Bindings.glyph(&"aim") == "RMB" and Bindings.glyph(&"element_1") == "Q" and Bindings.glyph(&"element_2") == "R" and Bindings.glyph(&"drop_power") == "G", "fire LMB, aim RMB, element Q/R, drop G")
	check(Bindings.glyph(&"interact") == "E" and Bindings.glyph(&"jump") == "Space", "interact E, jump Space")
	check(Bindings.glyphs(&"crouch") == "Ctrl / C", "crouch shows both keys (%s)" % Bindings.glyphs(&"crouch"))
	check(Bindings.glyph(&"ping") == "MMB" and Bindings.glyph(&"quick_chat") == "T", "ping MMB, chat T")

	# No two rebindable actions share a key or button by default.
	var seen: Dictionary = {}
	for a: StringName in Bindings.action_ids():
		for ev: InputEvent in Bindings.kbm_events(a):
			var k: String = Bindings.encode(ev)
			check(not seen.has(k), "default conflict: %s and %s both on %s" % [seen.get(k, ""), a, k])
			seen[k] = a
		check(not Bindings.kbm_events(a).is_empty(), "%s has a key" % a)

	# Rebinding to a used key swaps the two actions.
	var q: InputEventKey = InputEventKey.new()
	q.physical_keycode = KEY_Q
	q.pressed = true
	var swapped: StringName = Bindings.rebind(&"interact", q)
	check(swapped == &"element_1", "rebinding interact to Q reports element_1 (%s)" % swapped)
	check(Bindings.glyph(&"interact") == "Q" and Bindings.glyph(&"element_1") == "E", "interact and drop swapped keys")
	# Gamepad bindings survive a keyboard rebind.
	var pad: bool = false
	for ev: InputEvent in InputMap.action_get_events(&"interact"):
		pad = pad or ev is InputEventJoypadButton
	check(pad, "gamepad binding kept")

	# Reserved keys are refused.
	var esc: InputEventKey = InputEventKey.new()
	esc.physical_keycode = KEY_ESCAPE
	esc.pressed = true
	check(not Bindings.bindable(esc) and Bindings.rebind(&"jump", esc) == &"" and Bindings.glyph(&"jump") == "Space", "Esc cannot be bound")
	var one: InputEventKey = InputEventKey.new()
	one.physical_keycode = KEY_1
	one.pressed = true
	check(not Bindings.bindable(one), "1 is reserved for quick chat")

	# Mouse buttons can be bound; a release is not a binding.
	var m4: InputEventMouseButton = InputEventMouseButton.new()
	m4.button_index = MOUSE_BUTTON_XBUTTON1
	m4.pressed = true
	check(Bindings.rebind(&"high_five", m4) == &"" and Bindings.glyph(&"high_five") == "Mouse 4", "high-five on Mouse 4")
	m4.pressed = false
	check(not Bindings.bindable(m4), "button release is not bindable")

	# Save, wipe, load.
	Bindings.sprint_toggle = true
	Bindings.save()
	Bindings.reset_all()
	check(Bindings.glyph(&"interact") == "E" and Bindings.glyph(&"high_five") == "F" and not Bindings.sprint_toggle, "reset_all restores defaults")
	Bindings._loaded = false
	Bindings.ensure_loaded()
	check(Bindings.glyph(&"interact") == "Q" and Bindings.glyph(&"element_1") == "E", "swap survives save/load")
	check(Bindings.glyph(&"high_five") == "Mouse 4" and Bindings.sprint_toggle, "mouse binding and toggle survive save/load")
	check(Bindings.decode(Bindings.encode(m4)) is InputEventMouseButton, "encode/decode mouse")
	check(Bindings.decode("junk") == null, "bad saved value ignored")
	Bindings.reset_all()
	Bindings.save()

	# Input gate + gated input.
	var g: GatedPlayerInput = GatedPlayerInput.new()
	root.add_child(g)
	Input.action_press(&"move_forward")
	check(g.get_move().y < -0.5, "move works when nothing holds the gate")
	InputGate.hold(&"test")
	check(InputGate.blocked() and g.get_move() == Vector2.ZERO and not g.is_pressed(&"move_forward"), "gate blocks movement")
	InputGate.release(&"test")
	check(not InputGate.blocked(), "gate released")
	Input.action_release(&"move_forward")

	# Toggle crouch: one press latches, a second press releases.
	Bindings.crouch_toggle = true
	Input.action_press(&"crouch")
	g.poll(0.016)
	Input.action_release(&"crouch")
	await process_frame
	await process_frame
	g.poll(0.016)
	check(g.is_pressed(&"crouch"), "toggle crouch stays on after release")
	Input.action_press(&"crouch")
	g.poll(0.016)
	Input.action_release(&"crouch")
	check(not g.is_pressed(&"crouch"), "second press turns toggle crouch off")
	Bindings.crouch_toggle = false
	g.queue_free()

	# Controls screen builds and holds the gate while open.
	var menu: RebindMenu = RebindMenu.new()
	root.add_child(menu)
	await process_frame
	check(InputGate.blocked(), "Controls screen holds input")
	check((menu._buttons[&"power_1"] as Button).text == "1", "Controls screen shows 1 for power 1")
	menu.close()
	await process_frame
	check(not InputGate.blocked(), "closing Controls releases input")

	DirAccess.remove_absolute(ProjectSettings.globalize_path(Bindings.path))
	print("PASS test_controls" if failures == 0 else "FAIL test_controls (%d)" % failures)
	quit(1 if failures > 0 else 0)
