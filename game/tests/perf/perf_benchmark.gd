extends Node3D
## CAPERS performance benchmark. Target: 100+ FPS on an RTX 4060 laptop, 4 players.
##
## Builds a worst-case scene (4 heroes, a crowd of guards with flashlights, hundreds of props,
## every power effect firing non-stop), flies a fixed camera path through it, then writes
## avg / 1% low FPS, frame times, draw calls and memory to a report and prints PASS or FAIL.
##
## Run:  tools\run_perf.bat   (Windows)   or   tools/run_perf.sh
## Raw:  godot --path game res://tests/perf/perf_benchmark.tscn -- --duration=30
##
## Options (after `--`):
##   --duration=30      measured seconds (after warm-up)
##   --warmup=3         seconds skipped before measuring (shader compiles, loading)
##   --frames=0         if > 0, measure exactly this many frames instead of --duration
##   --target=100       FPS the run must hold
##   --guards=60        guard count          --props=400   prop count (a quarter are physics crates)
##   --res=1920x1080    window size          --fullscreen  exclusive fullscreen
##   --preset=recommended | project          recommended = settings from docs/PERFORMANCE.md
##   --no-vfx           skip power effects   --out-dir=<folder>   where the report goes
##
## Everything here is self-contained: it reads Mats/Cli and (if present) game/vfx/, and never
## touches gameplay code. Heroes and guards are stand-ins with the same meshes, collision and
## move_and_slide cost as the real Player, so the test runs without a network session.

const ARENA: float = 44.0 ## half-size of the floor, metres
const VFX_PERIOD: float = 0.25 ## all 4 players fire every 0.25 s (same as the VFX gallery stress loop)
const VFX_DIR: String = "res://vfx/"
const ONE_SHOT_VFX: Array[String] = ["shrink_vfx", "grow_vfx", "phase_vfx", "doodle_vfx"]

var _duration: float = 30.0
var _warmup: float = 3.0
var _frame_limit: int = 0
var _target: float = 100.0
var _guard_count: int = 60
var _prop_count: int = 400
var _preset: String = "recommended"
## --level=level_01: measure the real level (its own lighting, dressing and props) with a flythrough instead of the synthetic arena.
var _level: String = ""
const LEVEL_PATHS: Dictionary = {"level_01": "res://levels/level_01/level_01.tscn"}
var _use_vfx: bool = true
var _out_dir: String = "user://perf"

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _camera: Camera3D
var _players: Array[CharacterBody3D] = []
var _guards: Array[CharacterBody3D] = []
var _guard_targets: Array[Vector3] = []
var _real_vfx: bool = false
var _vfx_timer: float = 0.0
var _vfx_round: int = 0
var _stub_mat: StandardMaterial3D
var _stub_quad: QuadMesh
var _label: Label

var _elapsed: float = 0.0 ## scene time, drives camera and actors
var _measuring: bool = false
var _done: bool = false
var _last_usec: int = 0
var _frame_ms: PackedFloat32Array = PackedFloat32Array()
var _draw_calls_sum: float = 0.0
var _draw_calls_max: int = 0
var _prims_sum: float = 0.0
var _objects_sum: float = 0.0
var _mem_peak: int = 0
var _vram_peak: int = 0
var _nodes_peak: int = 0


func _ready() -> void:
	_read_args()
	_rng.seed = 20261215 # same layout every run, so results are comparable
	_apply_display()
	_apply_preset()
	_level = Cli.get_value("level", "")
	if _level != "" and LEVEL_PATHS.has(_level):
		_use_vfx = false
		Game.level_name = _level
		add_child((load(LEVEL_PATHS[_level]) as PackedScene).instantiate()) # builds its own dressing and lighting
	else:
		_level = ""
		_build_environment()
		_build_arena()
		_build_props()
		_build_players()
		_build_guards()
	_build_camera()
	_build_overlay()
	_real_vfx = _use_vfx and ResourceLoader.exists(VFX_DIR + "shrink_vfx.tscn")
	if _real_vfx:
		_start_sustained_vfx()
	print("[perf] CAPERS benchmark: %d players, %d guards, %d props, vfx=%s, preset=%s, renderer=%s" % [
		_players.size(), _guards.size(), _prop_count, _vfx_mode(), _preset, _renderer_name()])
	print("[perf] warm-up %.1f s, then measuring %s" % [_warmup, ("%d frames" % _frame_limit) if _frame_limit > 0 else ("%.0f s" % _duration)])


# --- setup ----------------------------------------------------------------

func _read_args() -> void:
	_duration = float(Cli.get_value("duration", "30"))
	_warmup = float(Cli.get_value("warmup", "3"))
	_frame_limit = Cli.get_int("frames", 0)
	_target = float(Cli.get_value("target", "100"))
	_guard_count = Cli.get_int("guards", 60)
	_prop_count = Cli.get_int("props", 400)
	_preset = Cli.get_value("preset", "recommended")
	_use_vfx = not Cli.has("no-vfx")
	_out_dir = Cli.get_value("out-dir", "user://perf")


func _is_headless() -> bool:
	return DisplayServer.get_name() == "headless"


func _renderer_name() -> String:
	if _is_headless():
		return "headless (no rendering)"
	return "%s / %s" % [RenderingServer.get_current_rendering_method(), RenderingServer.get_video_adapter_name()]


func _vfx_mode() -> String:
	if not _use_vfx:
		return "off"
	return "game/vfx" if _real_vfx else "stubs"


func _apply_display() -> void:
	# Uncapped: vsync or an FPS cap would hide the real frame rate.
	Engine.max_fps = 0
	if _is_headless():
		return
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var res: PackedStringArray = Cli.get_value("res", "1920x1080").split("x")
	if res.size() == 2 and res[0].is_valid_int() and res[1].is_valid_int():
		get_window().size = Vector2i(int(res[0]), int(res[1]))
	if Cli.has("fullscreen"):
		get_window().mode = Window.MODE_EXCLUSIVE_FULLSCREEN


## The settings docs/PERFORMANCE.md recommends, applied at runtime so project.godot stays untouched.
func _apply_preset() -> void:
	if _preset != "recommended" or _is_headless():
		return
	var vp: Viewport = get_viewport()
	vp.msaa_3d = Viewport.MSAA_2X
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	vp.use_taa = false
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	vp.scaling_3d_scale = 1.0
	vp.positional_shadow_atlas_size = 2048
	RenderingServer.directional_shadow_atlas_set_size(2048, true)
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_LOW)
	RenderingServer.positional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_LOW)


func _build_environment() -> void:
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Mats.PALETTE["navy"]
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("8d99ae")
	env.ambient_light_energy = 0.5
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	if _preset == "recommended":
		env.glow_enabled = true # cheap, and the power effects want it
		env.ssao_enabled = false
		env.ssil_enabled = false
		env.sdfgi_enabled = false
		env.ssr_enabled = false
		env.volumetric_fog_enabled = false
	var we: WorldEnvironment = WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, 35, 0)
	sun.light_energy = 0.9
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 60.0
	add_child(sun)

	# Museum spotlights: 8 shadow-casting spots over the exhibits.
	for i: int in 8:
		var spot: SpotLight3D = SpotLight3D.new()
		var a: float = TAU * i / 8.0
		spot.position = Vector3(cos(a) * 18.0, 9.0, sin(a) * 18.0)
		spot.rotation_degrees = Vector3(-90, 0, 0)
		spot.spot_range = 14.0
		spot.spot_angle = 38.0
		spot.light_energy = 3.0
		spot.light_color = Mats.PALETTE["gold"].lerp(Color.WHITE, 0.6)
		spot.shadow_enabled = true
		add_child(spot)


func _box(size: Vector3, pos: Vector3, color_name: String, parent: Node) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = Mats.get_mat(color_name)
	mi.position = pos
	parent.add_child(mi)
	var col: CollisionShape3D = CollisionShape3D.new()
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = size
	col.shape = shape
	col.position = pos
	parent.add_child(col)
	return mi


func _build_arena() -> void:
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "Arena"
	add_child(body)
	_box(Vector3(ARENA * 2.0, 1.0, ARENA * 2.0), Vector3(0, -0.5, 0), "dark", body)
	for side: int in 4:
		var along_x: bool = side < 2
		var sgn: float = -1.0 if side % 2 == 0 else 1.0
		var size: Vector3 = Vector3(ARENA * 2.0, 6.0, 1.0) if along_x else Vector3(1.0, 6.0, ARENA * 2.0)
		var pos: Vector3 = Vector3(0, 3.0, sgn * ARENA) if along_x else Vector3(sgn * ARENA, 3.0, 0)
		_box(size, pos, "navy", body)
	# Gallery partition walls, so the camera passes real occluders.
	for i: int in 10:
		var a: float = TAU * i / 10.0
		var w: MeshInstance3D = _box(Vector3(8.0, 4.0, 0.5), Vector3(cos(a) * 28.0, 2.0, sin(a) * 28.0), "gray", body)
		w.rotation.y = -a
		body.get_child(body.get_child_count() - 1).rotation.y = -a


func _random_floor_pos(margin: float = 4.0) -> Vector3:
	return Vector3(_rng.randf_range(-ARENA + margin, ARENA - margin), 0.0, _rng.randf_range(-ARENA + margin, ARENA - margin))


## Three quarters static exhibits (pedestals, cases, pillars), one quarter loose physics crates.
func _build_props() -> void:
	var statics: StaticBody3D = StaticBody3D.new()
	statics.name = "StaticProps"
	add_child(statics)
	var colors: Array[String] = ["gray", "white", "orange", "purple", "gold", "blue"]
	var crate_count: int = _prop_count / 4
	for i: int in _prop_count - crate_count:
		var p: Vector3 = _random_floor_pos()
		if p.length() < 6.0:
			p += p.normalized() * 6.0 if p.length() > 0.1 else Vector3(6, 0, 0)
		var kind: int = i % 3
		var size: Vector3 = Vector3(1.0, 1.0, 1.0)
		if kind == 1:
			size = Vector3(0.6, 3.5, 0.6) # pillar
		elif kind == 2:
			size = Vector3(1.6, 0.8, 0.9) # display case
		_box(size, p + Vector3(0, size.y * 0.5, 0), colors[i % colors.size()], statics)
	var crate_mesh: BoxMesh = BoxMesh.new()
	crate_mesh.size = Vector3(0.7, 0.7, 0.7)
	var crate_shape: BoxShape3D = BoxShape3D.new()
	crate_shape.size = crate_mesh.size
	for i: int in crate_count:
		var rb: RigidBody3D = RigidBody3D.new()
		rb.position = _random_floor_pos() + Vector3(0, 1.0 + (i % 4) * 0.8, 0)
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = crate_mesh
		mi.material_override = Mats.get_mat("orange")
		rb.add_child(mi)
		var col: CollisionShape3D = CollisionShape3D.new()
		col.shape = crate_shape
		rb.add_child(col)
		add_child(rb)


## Same capsule mesh, nose and collision shape as player/player.tscn.
func _make_actor(color_name: String) -> CharacterBody3D:
	var body: CharacterBody3D = CharacterBody3D.new()
	var shape: CapsuleShape3D = CapsuleShape3D.new()
	shape.radius = 0.4
	shape.height = 1.8
	var col: CollisionShape3D = CollisionShape3D.new()
	col.shape = shape
	col.position.y = 0.9
	body.add_child(col)
	var mesh: CapsuleMesh = CapsuleMesh.new()
	mesh.radius = 0.4
	mesh.height = 1.8
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "Body"
	mi.mesh = mesh
	mi.position.y = 0.9
	mi.material_override = Mats.get_mat(color_name)
	body.add_child(mi)
	var nose: MeshInstance3D = MeshInstance3D.new()
	var nm: BoxMesh = BoxMesh.new()
	nm.size = Vector3(0.3, 0.2, 0.3)
	nose.mesh = nm
	nose.position = Vector3(0, 0.6, -0.4)
	nose.material_override = Mats.get_mat("white")
	mi.add_child(nose)
	return body


func _build_players() -> void:
	for i: int in 4:
		var p: CharacterBody3D = _make_actor(Mats.PLAYER_COLORS[i])
		p.name = "Hero%d" % (i + 1)
		var a: float = TAU * i / 4.0
		p.position = Vector3(cos(a) * 5.0, 0.1, sin(a) * 5.0)
		var tag: Label3D = Label3D.new()
		tag.text = "P%d" % (i + 1)
		tag.position.y = 2.2
		tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		p.add_child(tag)
		add_child(p)
		_players.append(p)


func _build_guards() -> void:
	for i: int in _guard_count:
		var g: CharacterBody3D = _make_actor("dark")
		g.name = "Guard%d" % i
		g.position = _random_floor_pos() + Vector3(0, 0.1, 0)
		# Every guard carries a flashlight cone; one in six casts shadows.
		var torch: SpotLight3D = SpotLight3D.new()
		torch.position = Vector3(0, 1.4, -0.4)
		torch.rotation_degrees.x = -12.0
		torch.spot_range = 9.0
		torch.spot_angle = 26.0
		torch.light_energy = 2.0
		torch.shadow_enabled = i % 6 == 0
		g.add_child(torch)
		add_child(g)
		_guards.append(g)
		_guard_targets.append(_random_floor_pos())


func _build_camera() -> void:
	_camera = Camera3D.new()
	_camera.fov = 80.0 # same as the player camera
	_camera.far = 200.0 if _level == "" else 400.0
	add_child(_camera)
	_camera.make_current()
	_update_camera(0.0)


func _build_overlay() -> void:
	_label = Label.new()
	_label.position = Vector2(16, 12)
	_label.add_theme_font_size_override("font_size", 24)
	var layer: CanvasLayer = CanvasLayer.new()
	layer.add_child(_label)
	add_child(layer)


# --- simulation -----------------------------------------------------------

## Fixed flythrough: a slow orbit that dips to player height, swings wide, then overflies the
## whole hall. Depends only on scene time, so every run sees the same shots.
const LEVEL_PATH: Array[Vector3] = [Vector3(40, 2.2, 46), Vector3(14, 2.0, 12), Vector3(14, 3.0, 28), Vector3(40, 2.2, 10),
		Vector3(40, 4.0, 30), Vector3(66, 2.2, 28), Vector3(40, 8.0, 25), Vector3(66, 8.5, 14), Vector3(40, 2.2, 46)]
const LEVEL_LOOK: Array[Vector3] = [Vector3(40, 4.0, 40), Vector3(14, 2.0, 2), Vector3(4, 2.5, 18), Vector3(40, 3.0, 25),
		Vector3(40, 4.0, 25), Vector3(66, 2.0, 14), Vector3(40, 8.0, 20), Vector3(66, 7.0, 20), Vector3(40, 4.0, 40)]
const LEVEL_LEG: float = 3.5 # seconds per waypoint leg


func _update_level_camera(t: float) -> void:
	var f: float = fposmod(t / LEVEL_LEG, float(LEVEL_PATH.size() - 1))
	var i: int = int(f)
	var u: float = smoothstep(0.0, 1.0, f - float(i))
	_camera.position = LEVEL_PATH[i].lerp(LEVEL_PATH[i + 1], u)
	_camera.look_at(LEVEL_LOOK[i].lerp(LEVEL_LOOK[i + 1], u), Vector3.UP)


func _update_camera(t: float) -> void:
	if _level != "":
		_update_level_camera(t)
		return
	var a: float = t * 0.21
	var radius: float = 20.0 + 14.0 * sin(t * 0.13)
	var height: float = 7.0 + 5.5 * sin(t * 0.17 + 1.0)
	_camera.position = Vector3(cos(a) * radius, height, sin(a) * radius)
	var look: Vector3 = Vector3(cos(a * 0.5) * 4.0, 1.0, sin(a * 0.7) * 4.0)
	_camera.look_at(look, Vector3.UP)


func _physics_process(delta: float) -> void:
	if _done:
		return
	var t: float = _elapsed
	for i: int in _players.size():
		var p: CharacterBody3D = _players[i]
		# Heroes sprint in circles around the vault at Player.SPRINT_SPEED and hop now and then.
		var a: float = t * 0.9 + TAU * i / 4.0
		var want: Vector3 = Vector3(cos(a) * 7.0, 0, sin(a) * 7.0) - Vector3(p.position.x, 0, p.position.z)
		_drive(p, want, 9.0, delta, p.is_on_floor() and fmod(t + i * 0.7, 2.8) < delta)
	for i: int in _guards.size():
		var g: CharacterBody3D = _guards[i]
		var to: Vector3 = _guard_targets[i] - g.position
		to.y = 0.0
		if to.length() < 1.0:
			_guard_targets[i] = _random_floor_pos()
		_drive(g, to, 3.5, delta, false)


func _drive(body: CharacterBody3D, to: Vector3, speed: float, delta: float, jump: bool) -> void:
	var dir: Vector3 = to.normalized() if to.length() > 0.05 else Vector3.ZERO
	body.velocity.x = dir.x * speed
	body.velocity.z = dir.z * speed
	body.velocity.y = 9.0 if jump else body.velocity.y - 26.0 * delta
	if dir != Vector3.ZERO:
		body.rotation.y = lerp_angle(body.rotation.y, atan2(-dir.x, -dir.z), minf(1.0, 14.0 * delta))
	body.move_and_slide()


func _process(delta: float) -> void:
	if _done:
		return
	var now: int = Time.get_ticks_usec()
	var frame_ms: float = (now - _last_usec) / 1000.0
	_last_usec = now
	_elapsed += delta
	_update_camera(_elapsed)
	if _use_vfx:
		_vfx_timer -= delta
		if _vfx_timer <= 0.0:
			_vfx_timer = VFX_PERIOD
			_fire_vfx_round()
	_label.text = "CAPERS benchmark   %d FPS   %s" % [Engine.get_frames_per_second(), "measuring" if _measuring else "warming up"]

	if not _measuring:
		if _elapsed >= _warmup:
			_measuring = true
		return
	_frame_ms.append(frame_ms)
	var calls: int = int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	_draw_calls_sum += calls
	_draw_calls_max = maxi(_draw_calls_max, calls)
	_prims_sum += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	_objects_sum += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME)
	_mem_peak = maxi(_mem_peak, int(Performance.get_monitor(Performance.MEMORY_STATIC)))
	_vram_peak = maxi(_vram_peak, int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)))
	_nodes_peak = maxi(_nodes_peak, get_tree().get_node_count())

	var finished: bool = _frame_ms.size() >= _frame_limit if _frame_limit > 0 else _elapsed >= _warmup + _duration
	if finished:
		_done = true
		_finish()


# --- power effects --------------------------------------------------------

func _feet(i: int) -> Vector3:
	return _players[i].global_position


func _player_color(i: int) -> Color:
	return Mats.PALETTE[Mats.PLAYER_COLORS[i]]


## Phase aura, Grow aura and Shrink trail stay on for the whole run (the three sustained effects).
func _start_sustained_vfx() -> void:
	var sustained: Array[String] = ["phase_vfx", "grow_vfx", "shrink_vfx"]
	for i: int in sustained.size():
		var fx: Node3D = (load(VFX_DIR + sustained[i] + ".tscn") as PackedScene).instantiate()
		_players[i].add_child(fx)
		fx.set("tint", _player_color(i))
		fx.call("set_active", true)


## Worst case: every player fires a power, plus a swap and a high-five fusion, 4 times a second.
func _fire_vfx_round() -> void:
	var n: int = _vfx_round
	_vfx_round += 1
	if not _real_vfx:
		for i: int in 4:
			_stub_burst(_feet(i) + Vector3(0, 1.0, 0), _player_color(i), 44)
		_stub_burst(_feet(n % 4) + Vector3(0, 1.0, 2.0), Color.WHITE, 80)
		return
	for i: int in 4:
		var scene: PackedScene = load(VFX_DIR + ONE_SHOT_VFX[(i + n) % ONE_SHOT_VFX.size()] + ".tscn")
		var fx: Node3D = scene.instantiate()
		add_child(fx)
		fx.global_position = _feet(i)
		fx.call("play", _player_color(i))
	# Called through the loaded scripts so this file still parses when game/vfx/ is not there.
	var swap: Variant = load(VFX_DIR + "swap_vfx.gd")
	var fusion: Variant = load(VFX_DIR + "fusion_burst_vfx.gd")
	if swap != null:
		swap.play_swap(self, _feet(n % 4), _feet((n + 2) % 4), _player_color(n % 4))
	if fusion != null:
		fusion.play_fusion(self, (_feet(n % 4) + _feet((n + 1) % 4)) * 0.5 + Vector3(0, 1.0, 0), _player_color(n % 4), _player_color((n + 1) % 4))


## Stand-in used until game/vfx/ is merged: unshaded additive billboards, same particle budget.
func _stub_burst(at: Vector3, color: Color, amount: int) -> void:
	if _stub_mat == null:
		_stub_mat = StandardMaterial3D.new()
		_stub_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_stub_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_stub_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		_stub_mat.vertex_color_use_as_albedo = true
		_stub_quad = QuadMesh.new()
		_stub_quad.size = Vector2(0.18, 0.18)
		_stub_quad.material = _stub_mat
	var pm: ParticleProcessMaterial = ParticleProcessMaterial.new()
	pm.direction = Vector3.UP
	pm.spread = 180.0
	pm.initial_velocity_min = 2.0
	pm.initial_velocity_max = 5.0
	pm.gravity = Vector3(0, -6.0, 0)
	pm.color = color
	var ps: GPUParticles3D = GPUParticles3D.new()
	ps.amount = amount
	ps.lifetime = 0.8
	ps.one_shot = true
	ps.explosiveness = 0.9
	ps.process_material = pm
	ps.draw_pass_1 = _stub_quad
	ps.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ps)
	ps.global_position = at
	ps.emitting = true
	get_tree().create_timer(1.0, false).timeout.connect(ps.queue_free)


# --- report ---------------------------------------------------------------

func _finish() -> void:
	var n: int = _frame_ms.size()
	var total_ms: float = 0.0
	for v: float in _frame_ms:
		total_ms += v
	var sorted: PackedFloat32Array = _frame_ms.duplicate()
	sorted.sort()
	# 1% low = average FPS over the slowest 1% of frames (the stutters players actually feel).
	var worst_n: int = maxi(1, n / 100)
	var worst_ms: float = 0.0
	for i: int in worst_n:
		worst_ms += sorted[n - 1 - i]
	var avg_ms: float = total_ms / n
	var avg_fps: float = 1000.0 / avg_ms
	var low_fps: float = 1000.0 / (worst_ms / worst_n)
	var headless: bool = _is_headless()

	var verdict: String = "PASS"
	if headless:
		verdict = "NOT MEASURED" # no GPU work happens in headless mode, FPS would be meaningless
	elif avg_fps < _target or low_fps < _target:
		verdict = "FAIL"

	var r: Dictionary = {
		"verdict": verdict,
		"target_fps": _target,
		"avg_fps": snappedf(avg_fps, 0.1),
		"low_1pct_fps": snappedf(low_fps, 0.1),
		"frame_ms_avg": snappedf(avg_ms, 0.001),
		"frame_ms_p99": snappedf(sorted[mini(n - 1, int(n * 0.99))], 0.001),
		"frame_ms_max": snappedf(sorted[n - 1], 0.001),
		"frames": n,
		"seconds": snappedf(total_ms / 1000.0, 0.01),
		"draw_calls_avg": int(_draw_calls_sum / n),
		"draw_calls_max": _draw_calls_max,
		"primitives_avg": int(_prims_sum / n),
		"objects_avg": int(_objects_sum / n),
		"memory_static_peak_mb": snappedf(_mem_peak / 1048576.0, 0.1),
		"video_memory_peak_mb": snappedf(_vram_peak / 1048576.0, 0.1),
		"nodes_peak": _nodes_peak,
		"scene": {"players": _players.size(), "guards": _guards.size(), "props": _prop_count, "vfx": _vfx_mode()},
		"preset": _preset,
		"resolution": "%dx%d" % [get_window().size.x, get_window().size.y],
		"renderer": _renderer_name(),
		"cpu": OS.get_processor_name(),
		"os": OS.get_name(),
		"godot": Engine.get_version_info()["string"],
		"time": Time.get_datetime_string_from_system(),
	}

	var lines: PackedStringArray = PackedStringArray([
		"CAPERS performance benchmark   %s" % r["time"],
		"Scene:      %d players, %d guards, %d props, power effects: %s" % [_players.size(), _guards.size(), _prop_count, _vfx_mode()],
		"Renderer:   %s at %s, preset %s" % [r["renderer"], r["resolution"], _preset],
		"CPU:        %s (%s), Godot %s" % [r["cpu"], r["os"], r["godot"]],
		"",
		"Average FPS:    %.1f" % avg_fps,
		"1%% low FPS:     %.1f" % low_fps,
		"Frame time:     avg %.2f ms, 99th percentile %.2f ms, worst %.2f ms" % [avg_ms, r["frame_ms_p99"], r["frame_ms_max"]],
		"Draw calls:     avg %d, max %d  (%d primitives, %d objects per frame)" % [r["draw_calls_avg"], _draw_calls_max, r["primitives_avg"], r["objects_avg"]],
		"Memory:         %.1f MB RAM peak, %.1f MB video memory peak, %d nodes" % [r["memory_static_peak_mb"], r["video_memory_peak_mb"], _nodes_peak],
		"Measured:       %d frames over %.1f s" % [n, r["seconds"]],
		"",
	])
	if headless:
		lines.append("RESULT: NOT MEASURED (headless run draws nothing; run tools/run_perf on the laptop for a real number)")
	else:
		lines.append("RESULT: %s  (target %d FPS: average %s, 1%% low %s)" % [
			verdict, int(_target), "ok" if avg_fps >= _target else "too low", "ok" if low_fps >= _target else "too low"])
	var text: String = "\n".join(lines)
	print("\n" + text + "\n")

	var dir: String = ProjectSettings.globalize_path(_out_dir) if _out_dir.begins_with("user://") or _out_dir.begins_with("res://") else _out_dir
	DirAccess.make_dir_recursive_absolute(dir)
	var stamp: String = String(r["time"]).replace(":", "-")
	for path: String in [dir.path_join("perf_%s.txt" % stamp), dir.path_join("latest.txt")]:
		var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
		if f != null:
			f.store_string(text + "\n")
	for path: String in [dir.path_join("perf_%s.json" % stamp), dir.path_join("latest.json")]:
		var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
		if f != null:
			f.store_string(JSON.stringify(r, "  ") + "\n")
	print("[perf] report saved to %s" % dir.path_join("latest.txt"))
	get_tree().quit(1 if verdict == "FAIL" else 0)
