extends Node
## Headless smoke test: godot --headless --path game res://cinematics/moments_cine/test_cines.tscn  (exit 0 = pass)
## Plays every cinematic for real (Tween-driven), stand-alone and "in a level" (origin, stage off), checks the
## finished signal, skip(), camera hand-back and that Engine.time_scale always comes home.

const NAMES: Array[String] = ["van_arrival", "vault_reveal", "collapse_cine", "escape_cine", "highfive_fusion_cine"]
var _fail: int = 0


func _check(ok: bool, what: String) -> void:
	if not ok:
		_fail += 1
		printerr("FAIL ", what)


func _ready() -> void:
	var game_cam: Camera3D = Camera3D.new()
	add_child(game_cam)
	game_cam.make_current()
	Engine.time_scale = 1.0
	for cine_name: String in NAMES:
		var scene: PackedScene = load("res://cinematics/moments_cine/%s.tscn" % cine_name) as PackedScene
		# 1. stand-alone, sped up, runs to its natural end
		var c: CineMoment = scene.instantiate() as CineMoment
		add_child(c)
		var done: Array[bool] = [false]
		var said: Array[String] = []
		c.finished.connect(func() -> void: done[0] = true)
		c.caption.connect(func(text: String) -> void: said.append(text))
		c.play()
		_check(c.cam.current, cine_name + " takes the camera")
		var slowest: float = 1.0
		var frames: int = 0
		while not done[0] and frames < 4000:
			frames += 1
			slowest = minf(slowest, Engine.time_scale)
			c.seek(c.clock + 0.05) # fast-forward on top of the tween
			if c.clock >= c.duration:
				c.skip()
			await get_tree().process_frame
		_check(done[0], cine_name + " finished")
		_check(is_equal_approx(Engine.time_scale, 1.0), cine_name + " restores time scale (is %s)" % Engine.time_scale)
		_check(game_cam.current, cine_name + " hands the camera back")
		print(cine_name, ": ok, slowest time scale ", snappedf(slowest, 0.01), ", captions ", said)
		c.queue_free()
		# 2. in a level: origin target, no stage; skip half way; free while slowed
		var marker: Node3D = Node3D.new()
		add_child(marker)
		marker.position = Vector3(40, 2, -30)
		marker.rotation.y = 1.0
		var c2: CineMoment = scene.instantiate() as CineMoment
		add_child(c2)
		var t: Dictionary = {"origin": marker}
		if cine_name == "vault_reveal":
			var prize: Node3D = Node3D.new()
			marker.add_child(prize)
			prize.position = Vector3(0, 1.2, -6)
			t["prize_node"] = prize
		c2.play(t)
		_check(not c2.standalone, cine_name + " uses the level as its set")
		c2.seek(c2.duration * 0.45)
		await get_tree().process_frame
		var done2: Array[bool] = [false]
		c2.finished.connect(func() -> void: done2[0] = true)
		c2.skip()
		_check(done2[0] and is_equal_approx(Engine.time_scale, 1.0) and game_cam.current, cine_name + " skip restores everything")
		# 3. freed mid slow-motion
		var c3: CineMoment = scene.instantiate() as CineMoment
		add_child(c3)
		c3.play()
		c3.seek(c3.duration * 0.4)
		c3._ts.set_scale(0.1)
		c3.free()
		_check(is_equal_approx(Engine.time_scale, 1.0), cine_name + " restores time scale when freed")
		c2.queue_free()
		marker.queue_free()
		await get_tree().process_frame
	print("test_cines: ", "PASS" if _fail == 0 else "FAIL (%d)" % _fail)
	get_tree().quit(1 if _fail > 0 else 0)
