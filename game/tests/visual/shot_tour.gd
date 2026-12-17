class_name ShotTour
extends Node
## Screenshot tour for visual review. Added by main.gd when --shot-tour=<out dir> is given (host mode).
## Reads viewpoints from res://../tools/shots/<level>.json (or --shots=<file>), renders each, saves PNGs, quits.
## Run with a real renderer (see docs/MASTER_PROMPT.md "Seeing your work"); tools/shots.sh wraps it.

const SETTLE_FRAMES: int = 6

var out_dir: String = ""
## --perf-log: print draw calls, primitives and objects per viewpoint (see docs/PERFORMANCE.md).
var perf_log: bool = Cli.has("perf-log")
## The HUD is hidden for every shot except player_view (the real gameplay frame); --hide-hud hides it there too.
var hide_hud_always: bool = Cli.has("hide-hud")


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	# Let the level, lighting and the local player spawn settle.
	await get_tree().create_timer(1.5).timeout
	var shots_file: String = Cli.get_value("shots", ProjectSettings.globalize_path("res://").path_join("../tools/shots/%s.json" % Game.level_name))
	var shots: Array = []
	if FileAccess.file_exists(shots_file):
		shots = JSON.parse_string(FileAccess.get_file_as_string(shots_file))
	if shots.is_empty():
		shots = [{"name": "player_view", "player_view": true}]
	var cam: Camera3D = Camera3D.new()
	cam.far = 600.0
	add_child(cam)
	if Cli.has("shot-dummies"):
		shots.append(_spawn_dummies())
	if Cli.has("shot-run"):
		shots = [_spawn_runners()] # --shot-run: a side-on line of heroes: stand, jog, sprint, crouch-walk (movement feel review)
	if Cli.has("shot-run"):
		await get_tree().create_timer(2.5).timeout # let the runners reach their steady gait
	if Cli.has("shot-fx"):
		await _fx_shots(cam)
		OS.kill(OS.get_process_id())
		return
	for s: Dictionary in shots:
		if s.has("plant"): # {"plant": "car"}: plant that escape first (getaway marker review)
			Game.set_planted_escape(String(s["plant"]))
		if s.get("after_arrival", false): # first gameplay frame after the van arrival cinematic (hero hand-off check)
			var hooks: CineHooks = CineHooks.new()
			add_child(hooks)
			hooks.play_van()
			if hooks._current != null:
				hooks._current.skip()
			for i: int in 8:
				await get_tree().process_frame
		if s.get("player_view", false):
			var vp_cam: Camera3D = get_viewport().get_camera_3d()
			if vp_cam != null and vp_cam != cam:
				vp_cam.make_current()
		else:
			var f: Array = s["from"]
			var a: Array = s["at"]
			cam.fov = float(s.get("fov", 70.0))
			cam.position = Vector3(f[0], f[1], f[2])
			cam.look_at(Vector3(a[0], a[1], a[2]))
			cam.make_current()
		_set_hud_visible(s.get("player_view", false) and not hide_hud_always and bool(s.get("hud", true)))
		if s.has("moment"): # {"id": "fusion", "vars": {...}, "new": true}: a moment card over this view (game/moments)
			for n: Node in get_tree().root.find_children("*", "CanvasLayer", true, false): # card over the bare world, no briefing overlays
				(n as CanvasLayer).visible = n == Moments
			Moments.still = true
			Moments.shown_id = ""
			Moments.play(StringName(s["moment"]["id"]), s["moment"].get("vars", {}), bool(s["moment"].get("new", false)))
		for i: int in SETTLE_FRAMES:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var img: Image = get_viewport().get_texture().get_image()
		var path: String = out_dir.path_join("%s.png" % s["name"])
		img.save_png(path)
		print("shot ", path)
		if perf_log:
			# Monitors report the frame that was just drawn. Format is parsed by tools/perf_shots.sh.
			print("perf %s quality=%s draws=%d prims=%d objects=%d" % [s["name"], Gfx.preset,
				int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
				int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)),
				int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME))])
	_set_hud_visible(true)
	# The software Vulkan driver can deadlock while tearing down on a normal quit: all shots are on disk and printed, so end hard.
	OS.kill(OS.get_process_id())


## Layers that were hidden before the tour touched them (F3 net readout, pause) stay hidden when the HUD is "on".
var _layer_was_visible: Dictionary = {}


func _set_hud_visible(on: bool) -> void:
	for n: Node in get_tree().root.find_children("*", "CanvasLayer", true, false): # the Hud and a level's own overlay (slice)
		var cl: CanvasLayer = n as CanvasLayer
		if not _layer_was_visible.has(cl):
			_layer_was_visible[cl] = cl.visible
		cl.visible = on and bool(_layer_was_visible[cl])


## --shot-dummies: three extra visual-only crew models beside the host (colour_index 1..3, the last two with powers)
## and an extra "crew_lineup" viewpoint in front of the line. Screenshot aid only.
func _spawn_dummies() -> Dictionary:
	var host: Player = null
	for p: Node in get_tree().get_nodes_in_group(&"players"):
		host = p as Player
		break
	if host == null:
		return {"name": "crew_lineup", "player_view": true}
	var fwd: Vector3 = -host.global_basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var right: Vector3 = fwd.cross(Vector3.UP)
	var powers: Array = [[&"grow", &"phase"], [], [&"stretch", &"swap"]]
	for i: int in 3:
		var d: Player = load("res://player/player.tscn").instantiate() as Player
		d.name = str(9001 + i)
		d.color_index = i + 1
		d.display_name = "Crew%d" % (i + 1)
		d.position = host.global_position + right * 1.35 * (i + 1) * -1.0
		host.get_parent().add_child(d)
		d.rotation.y = host.rotation.y
		for slot: int in powers[i].size():
			d.give_power(slot, powers[i][slot])
	var center: Vector3 = host.global_position - right * 1.35 * 1.5 + Vector3(0.0, 1.0, 0.0)
	var from: Vector3 = center + fwd * 4.6 + Vector3(0.0, 0.5, 0.0)
	return {"name": "crew_lineup", "from": [from.x, from.y, from.z], "at": [center.x, center.y + 0.1, center.z], "fov": 50}


var _runners: Array[Player] = []
var _runner_home: Array[Vector3] = []
var _run_dir: Vector3 = Vector3.FORWARD


## --shot-run: four heroes in a row along the run direction (host idle, then jog, sprint, crouch-walk), shot side-on.
## The dummies are remote-style bodies: `_process` feeds each a steady velocity and the gait follows from it.
func _spawn_runners() -> Dictionary:
	var host: Player = null
	for p: Node in get_tree().get_nodes_in_group(&"players"):
		host = p as Player
		break
	if host == null:
		return {"name": "run_line", "player_view": true}
	var fwd: Vector3 = -host.global_basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var right: Vector3 = fwd.cross(Vector3.UP)
	_runners.append(host)
	_runner_home.append(host.global_position)
	for i: int in 3:
		var d: Player = load("res://player/player.tscn").instantiate() as Player
		d.name = str(9001 + i)
		d.color_index = i + 1
		d.display_name = "Run%d" % (i + 1)
		d.position = host.global_position - fwd * 2.6 * (i + 1)
		host.get_parent().add_child(d)
		d.rotation.y = host.rotation.y
		d.crouching = i == 2
		d.crouch_amount = 1.0 if i == 2 else 0.0
		_runners.append(d)
		_runner_home.append(d.global_position)
	_run_dir = fwd
	set_process(true)
	var center: Vector3 = host.global_position - fwd * 2.6 * 1.5 + Vector3(0.0, 0.95, 0.0)
	var from: Vector3 = center - right * 8.0 + fwd * 1.0
	return {"name": "run_line", "from": [from.x, from.y, from.z], "at": [center.x, center.y, center.z], "fov": 38}


func _process(_delta: float) -> void:
	var speeds: Array[float] = [0.0, 5.0, 8.0, 2.5] # idle host, jog, sprint, crouch-walk
	for i: int in range(1, _runners.size()):
		var d: Player = _runners[i]
		if is_instance_valid(d):
			d.velocity = _run_dir * speeds[i] # dummies are remote-style bodies: the gait comes from this velocity alone


## --shot-fx: the power effects (Grow, Stretch, Swap, Phase, fusion) played through the real PowerFx glue in the level,
## with the real crew models, from one fixed camera ~9 m away. --fx-delay=<s> sets how long after the trigger each shot is taken.
func _fx_shots(cam: Camera3D) -> void:
	var host: Player = null
	for p: Node in get_tree().get_nodes_in_group(&"players"):
		host = p as Player
		break
	if host == null:
		return
	PowerFx.shake_enabled = false
	var delay: float = float(Cli.get_value("fx-delay", "0.35"))
	var fwd: Vector3 = -host.global_basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var right: Vector3 = fwd.cross(Vector3.UP)
	var base: Vector3 = host.global_position
	var crew: Array[Player] = []
	for i: int in 3:
		var d: Player = load("res://player/player.tscn").instantiate() as Player
		d.name = str(9001 + i)
		d.color_index = i + 1
		d.display_name = "Crew%d" % (i + 1)
		host.get_parent().add_child(d)
		d.rotation.y = host.rotation.y
		crew.append(d)
	var slots: Array[Vector3] = [base + right * 2.2, base + right * 4.6, base + right * 7.2 + fwd * 0.5]
	for i: int in 3:
		crew[i].global_position = slots[i]
	if host.knocked_out:
		host.revive(1)
	var center: Vector3 = base + right * 3.6 + Vector3(0, 1.1, 0)
	var from: Vector3 = center + fwd * 9.0 + Vector3(0, 1.4, 0)
	cam.fov = 50.0
	cam.position = from
	cam.look_at(center)
	cam.make_current()
	_set_hud_visible(false)
	await get_tree().create_timer(1.0).timeout
	var up: Vector3 = Vector3.UP * 1.2
	var steps: Array = [
		["grow", func() -> void: host.body_scale = 2.2, func() -> void: host.body_scale = 1.0],
		["stretch", func() -> void: PowerFx.play(host, &"stretch_vfx", host.global_position + up, crew[1].global_position + up), Callable()],
		["swap", func() -> void: PowerFx.play(host, &"swap_vfx", crew[0].global_position + up, crew[2].global_position + up), Callable()],
		["phase", func() -> void: crew[0].phasing = true, func() -> void: crew[0].phasing = false],
		["fusion", func() -> void: PowerFx.play(host, &"fusion_vfx", (crew[0].global_position + crew[1].global_position) * 0.5 + up, Vector3(1, 2, 0)), Callable()],
	]
	for st: Array in steps:
		(st[1] as Callable).call()
		await get_tree().create_timer(delay).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out_dir.path_join("fx_%s.png" % st[0]))
		print("shot ", out_dir.path_join("fx_%s.png" % st[0]))
		if (st[2] as Callable).is_valid():
			(st[2] as Callable).call()
		await get_tree().create_timer(2.0).timeout
