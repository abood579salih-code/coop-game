extends Node3D
## Preview every power effect in a loop. Open vfx/vfx_gallery.tscn in the editor and press F6.
## Command line: godot --path game vfx/vfx_gallery.tscn  [-- --shots=/tmp/vfx] (saves one PNG per effect, then quits)
## Also prints FPS every 2 s: use it as the VFX stress check (it runs 4 players' worth of effects at once
## with --stress).

const COLORS: Array[Color] = [Color("e63946"), Color("f5b800"), Color("3a86ff"), Color("52b788")]

var _shots_dir: String = ""
var _stress: bool = false
var _dummies: Array[MeshInstance3D] = []
var _fps_t: float = 0.0
var _label: Label


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			_shots_dir = a.substr(8)
		elif a == "--stress":
			_stress = true
	_build_stage()
	if _stress:
		_stress_loop()
	else:
		_showcase()


func _build_stage() -> void:
	var env: WorldEnvironment = WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("0f1a3a")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.6, 0.6, 0.7)
	add_child(env)
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	add_child(sun)
	var floor_mi: MeshInstance3D = MeshInstance3D.new()
	var pm: PlaneMesh = PlaneMesh.new()
	pm.size = Vector2(30, 30)
	floor_mi.mesh = pm
	floor_mi.material_override = Mats.get_mat("gray")
	add_child(floor_mi)
	var cam: Camera3D = Camera3D.new()
	cam.position = Vector3(0, 3.2, 7.5)
	cam.rotation_degrees = Vector3(-16, 0, 0)
	add_child(cam)
	for i: int in 4:
		var d: MeshInstance3D = MeshInstance3D.new()
		var cap: CapsuleMesh = CapsuleMesh.new()
		cap.radius = 0.4
		cap.height = 1.7
		d.mesh = cap
		d.material_override = Mats.player_mat(i)
		d.position = Vector3(-4.5 + i * 3.0, 0.85, 0)
		add_child(d)
		_dummies.append(d)
	_label = Label.new()
	_label.position = Vector2(16, 12)
	_label.add_theme_font_size_override("font_size", 28)
	var cl: CanvasLayer = CanvasLayer.new()
	cl.add_child(_label)
	add_child(cl)


func _feet(i: int) -> Vector3:
	return _dummies[i].position - Vector3(0, 0.85, 0)


func _fx(path: String, i: int) -> PowerVFX:
	return PowerVFX.spawn(load(path), self, _feet(i))


func _shot(name: String) -> void:
	if _shots_dir == "":
		return
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(_shots_dir)
	get_viewport().get_texture().get_image().save_png(_shots_dir.path_join(name + ".png"))


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _showcase() -> void:
	while true:
		_label.text = "Shrink"
		var s: PowerVFX = _fx("res://vfx/shrink_vfx.tscn", 0)
		s.play(COLORS[0])
		await _wait(0.2)
		await _shot("shrink")
		await _wait(0.8)

		_label.text = "Grow"
		_fx("res://vfx/grow_vfx.tscn", 1).play(COLORS[1])
		await _wait(0.15)
		await _shot("grow")
		await _wait(1.0)

		_label.text = "Stretch"
		var st: StretchVFX = _fx("res://vfx/stretch_vfx.tscn", 2) as StretchVFX
		st.tint = COLORS[2]
		st.set_active(true)
		for k: int in 20:
			st.set_endpoints(_dummies[2].position + Vector3(0.4, 0.3, 0), _dummies[2].position + Vector3(0.4 + k * 0.15, 1.2, -k * 0.05))
			await get_tree().process_frame
		st.play()
		await _wait(0.1)
		await _shot("stretch")
		await _wait(0.6)
		st.set_active(false)
		st.queue_free()

		_label.text = "Phase"
		var ph: PhaseVFX = _fx("res://vfx/phase_vfx.tscn", 3) as PhaseVFX
		ph.tint = Color("9d4edd")
		ph.set_active(true)
		ph.play()
		await _wait(0.6)
		await _shot("phase")
		await _wait(0.6)
		ph.set_active(false)
		await _wait(0.3)
		ph.queue_free()

		_label.text = "Swap"
		SwapVFX.play_swap(self, _feet(0), _feet(3), COLORS[0])
		await _wait(0.2)
		await _shot("swap")
		await _wait(0.7)

		_label.text = "Doodle"
		var dd: DoodleVFX = _fx("res://vfx/doodle_vfx.tscn", 1) as DoodleVFX
		var box: MeshInstance3D = MeshInstance3D.new()
		var bm: BoxMesh = BoxMesh.new()
		bm.size = Vector3(1.4, 2.0, 0.2)
		box.mesh = bm
		box.position = Vector3(-1.5, 1.0, 1.5)
		add_child(box)
		dd.draw_in(box)
		await _wait(0.9)
		await _shot("doodle")
		dd.erase(box)
		await _wait(0.7)
		box.queue_free()
		dd.queue_free()

		_label.text = "High-five fusion"
		FusionBurstVFX.play_fusion(self, (_feet(1) + _feet(2)) * 0.5, COLORS[1], COLORS[2])
		await _wait(0.18)
		await _shot("fusion")
		await _wait(1.2)

		_label.text = "High-five fail"
		FusionBurstVFX.play_fail(self, (_feet(1) + _feet(2)) * 0.5)
		await _wait(0.3)
		await _shot("fusion_fail")
		await _wait(0.9)
		if _shots_dir != "":
			get_tree().quit()
			return


## Worst case: all 4 players firing effects constantly, with sustained effects up the whole time.
func _stress_loop() -> void:
	var paths: Array[String] = ["res://vfx/shrink_vfx.tscn", "res://vfx/grow_vfx.tscn", "res://vfx/phase_vfx.tscn", "res://vfx/doodle_vfx.tscn"]
	var phase: PhaseVFX = _fx("res://vfx/phase_vfx.tscn", 0) as PhaseVFX
	phase.set_active(true)
	var grow: GrowVFX = _fx("res://vfx/grow_vfx.tscn", 1) as GrowVFX
	grow.set_active(true)
	var shrink: ShrinkVFX = _fx("res://vfx/shrink_vfx.tscn", 2) as ShrinkVFX
	shrink.set_active(true)
	var n: int = 0
	while true:
		for i: int in 4:
			var fx: PowerVFX = _fx(paths[(i + n) % paths.size()], i)
			fx.play(COLORS[i])
		SwapVFX.play_swap(self, _feet(n % 4), _feet((n + 2) % 4), COLORS[n % 4])
		FusionBurstVFX.play_fusion(self, _feet(n % 4) + Vector3(0, 0, 2), COLORS[0], COLORS[1])
		n += 1
		await _wait(0.25)


func _process(delta: float) -> void:
	_fps_t += delta
	if _fps_t >= 2.0:
		_fps_t = 0.0
		print("FPS %d  nodes %d" % [Engine.get_frames_per_second(), get_tree().get_node_count()])
