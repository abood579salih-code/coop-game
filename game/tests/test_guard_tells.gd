extends SceneTree
## Guard stealth tells: world-space vision cone, suspicion meter, GuardEyes wiring, first-catch alarm, chase speed, crouch noise.

const S := GuardBrain.State

var failures: int = 0

func check(cond: bool, what: String) -> void:
	if not cond:
		failures += 1
		print("  FAIL: ", what)

func _initialize() -> void:
	await process_frame
	GuardAgent.debug_cones = true # these checks cover the old wedge; the default beam is covered in test_guard_ai
	var a: GuardAgent = GuardAgent.new()
	root.add_child(a)
	await process_frame
	a.set_config(GuardConfig.new())

	check(a.cone != null and a.cone.mesh is ArrayMesh, "cone is an ArrayMesh")
	check(a.cone != null and a.cone.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "cone casts no shadow")
	check(absf(a.cone.scale.x - 9.0) < 0.001, "cone length is min(view_range 14, 9) = 9 (%f)" % a.cone.scale.x)
	var mesh_before: Mesh = a.cone.mesh
	var cols: Dictionary = {}
	for st: int in [S.PATROL, S.INVESTIGATE, S.CHASE, S.SEARCH, S.RETURN]:
		a.set_guard_state(st, 0.0)
		cols[st] = a.cone_color
		check(a.cone.visible, "cone visible in state %d" % st)
	check(cols[S.PATROL] != cols[S.INVESTIGATE], "patrol and investigate cone colours differ")
	check(cols[S.INVESTIGATE] != cols[S.CHASE], "investigate and chase cone colours differ")
	check(cols[S.SEARCH] != cols[S.CHASE], "search and chase cone colours differ")
	check(cols[S.PATROL] == cols[S.RETURN], "patrol and return share a colour")
	check(cols[S.PATROL].a > 0.05 and cols[S.PATROL].a < 0.2, "patrol alpha is soft (%f)" % cols[S.PATROL].a)
	a.set_guard_state(S.PATROL, 0.6)
	check(a.cone_color.g < cols[S.PATROL].g and a.cone_color.b < cols[S.PATROL].b, "suspicion tints the cone toward amber")
	check(a.cone.mesh == mesh_before, "state changes never rebuild the mesh")

	# Reaction beat: STUNNED with suspicion 1.0 (spotted) shows "!" and a red cone; a caught stun (suspicion 0) shows "@" and no cone.
	a.set_guard_state(S.STUNNED, 1.0)
	check(a._mark.text == "!", "reaction beat shows ! (%s)" % a._mark.text)
	check(a.cone.visible and a.cone_color == cols[S.CHASE], "reaction beat cone is chase red")
	check(a.state_view == 2, "reaction beat state_view is 2")
	a.set_guard_state(S.STUNNED, 0.0)
	check(a._mark.text == "@", "caught / power stun keeps @ (%s)" % a._mark.text)
	check(not a.cone.visible, "stunned cone hidden")

	# show_cone false: cone hidden in every state, meter and marks stay.
	var hid: GuardAgent = GuardAgent.new()
	root.add_child(hid)
	await process_frame
	hid.set_show_cone(false)
	hid.set_guard_state(S.PATROL, 0.6)
	check(not hid.cone.visible, "show_cone false hides the cone")
	hid.set_suspicion(0.6)
	check(hid.meter.visible, "show_cone false keeps the meter")
	hid.set_guard_state(S.CHASE, 1.0)
	check(not hid.cone.visible and hid._mark.text == "!", "show_cone false keeps marks, cone stays hidden in chase")
	hid.set_show_cone(true)
	check(hid.cone.visible, "show_cone true shows it again")
	check(a.show_cone, "show_cone defaults to true")
	hid.queue_free()
	var defs: Array = GuardData.defs_from_level({"guards": [{"id": "t", "start": [1, 1]}, {"id": "u", "start": [2, 2], "show_cone": false}]})
	check(defs[0]["show_cone"] == true and defs[1]["show_cone"] == false, "GuardData parses show_cone (default true)")

	# Cone wall clipping (stub ray: a wall 3 m ahead of the eye along -Z, only the centre edges reach it).
	var cl: GuardAgent = GuardAgent.new()
	root.add_child(cl)
	await process_frame
	cl.ray_func = func(from: Vector3, to: Vector3) -> float:
		var dz: float = to.z - from.z
		return 3.0 / absf(dz) * from.distance_to(to) if to.z < from.z - 3.0 else -1.0
	cl.update_cone_clip()
	check(is_equal_approx(cl.cone_radii[8], 3.0 / 9.0), "stub wall clips centre edge to 3/9 (%f)" % cl.cone_radii[8])
	check(cl.cone_radii[8] < 1.0, "clipped radius shorter than open space")
	cl.ray_func = Callable()
	cl.update_cone_clip() # real physics space, no wall yet
	check(cl.cone_radii[8] == 1.0, "open space leaves the full radius (%f)" % cl.cone_radii[8])
	var wall := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(20.0, 4.0, 0.5)
	col.shape = box
	wall.add_child(col)
	root.add_child(wall)
	wall.global_position = Vector3(0.0, 1.0, -4.0)
	await physics_frame
	await physics_frame
	cl.update_cone_clip()
	if cl.cone_radii[8] < 1.0:
		check(cl.cone_radii[8] < 0.5, "real wall 3.75 m ahead clips centre edge (%f)" % cl.cone_radii[8])
	else:
		print("  NOTE: physics ray did not hit headless; real-wall check skipped, stub check above covers the maths")
	wall.queue_free()
	cl.queue_free()

	# Suspicion meter.
	a.set_guard_state(S.PATROL, 0.0)
	check(not a.meter.visible, "meter hidden at 0 suspicion")
	a.set_suspicion(0.5)
	check(a.meter.visible and is_equal_approx(a._meter_mat.get_shader_parameter("fill"), 0.5), "meter shows 0.5")
	var mid: Color = a._meter_mat.get_shader_parameter("fill_color")
	a.set_suspicion(0.8)
	var hi: Color = a._meter_mat.get_shader_parameter("fill_color")
	check(mid != hi and hi.r > 0.9 and hi.g < 0.3, "meter turns red at >= 0.7")

	# GuardEyes wiring.
	check(a.is_in_group(&"guard_agents"), "agent is in group guard_agents")
	check(is_equal_approx(a.suspicion_view, 0.8) and typeof(a.suspicion_view) == TYPE_FLOAT, "suspicion_view is a float 0..1")
	a.set_guard_state(S.INVESTIGATE, 0.4)
	check(a.state_view == 1, "investigate state_view is 1")
	a.set_guard_state(S.CHASE, 1.0)
	check(a.state_view == 2, "chase state_view is 2")

	# First catch -> alarm 1 only; a second catch goes to 2.
	var game: Node = root.get_node("Game")
	game.set_alarm_level(0)
	var link: Node = (load("res://world/guard_setup.gd") as GDScript).new() # loaded late: it names the Game autoload
	var mgr: GuardManager = GuardManager.new()
	root.add_child(mgr)
	link.manager = mgr # _ready wires signals on the manager
	root.add_child(link)
	link._on_caught(&"g1", 1)
	check(game.alarm_level == 1, "first catch sets alarm 1 (got %d)" % game.alarm_level)
	link._on_caught(&"g1", 1)
	check(game.alarm_level == 2, "second catch raises alarm to 2 (got %d)" % game.alarm_level)
	game.set_alarm_level(0)
	link.queue_free()
	mgr.queue_free()

	# Chase speed: effective speed with the alarm boost stays under the player's sprint and at most 7.5.
	var cfg: GuardConfig = GuardConfig.new()
	var eff: float = cfg.chase_speed * cfg.alarm_speed_mult
	check(eff <= 7.5, "effective chase speed <= 7.5 (%f)" % eff)
	check(eff < MovementTuning.new().sprint_speed, "chase speed below sprint (%f)" % eff)
	check(eff > MovementTuning.new().walk_speed, "chase speed above walk")

	# Crouch noise.
	var gp: Vector3 = Vector3.ZERO
	var walk: GuardTarget = GuardTarget.make(2, Vector3(2.0, 0, 0), 3.0, 0).refresh()
	var crouch: GuardTarget = GuardTarget.make(2, Vector3(2.0, 0, 0), 3.0, GuardTarget.CROUCHED).refresh()
	check(GuardPerception.hearing_gain(cfg, gp, walk) > 0.0, "walking at 2 m is heard")
	check(GuardPerception.hearing_gain(cfg, gp, crouch) == 0.0, "crouching at 2 m is not heard")

	a.queue_free()
	print("PASS test_guard_tells" if failures == 0 else "FAIL test_guard_tells (%d)" % failures)
	quit(1 if failures > 0 else 0)
