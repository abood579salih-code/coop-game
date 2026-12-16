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
