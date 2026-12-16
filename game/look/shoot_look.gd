extends Node3D
## Look-dev stage. Renders every look preset as a still plus a with/without comparison.
## VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1600x900x24" godot --path game --rendering-driver vulkan \
##   --resolution 1600x900 res://look/preview_look.tscn -- --out=/tmp/look
## Optional: --only=name  (one preset).  Not headless-safe by design (needs a renderer); quits immediately if headless.

const MOOD_LIGHT: Dictionary = { # stand-in key/practical colours per preset (the real levels bring their own via LevelLighting)
	&"neutral": [Color(0.7, 0.78, 1.0), 0.35, Color(1.0, 0.9, 0.8), 6.0],
	&"street_night": [Color(0.55, 0.68, 1.0), 0.5, Color(1.0, 0.66, 0.30), 9.0],
	&"museum_gold": [Color(0.8, 0.7, 0.8), 0.25, Color(1.0, 0.8, 0.45), 10.0],
	&"clockwork_amber": [Color(0.4, 0.6, 0.7), 0.15, Color(1.0, 0.6, 0.25), 6.0],
	&"abyss_green": [Color(0.2, 0.5, 0.5), 0.12, Color(0.4, 0.9, 0.4), 4.0],
	&"getaway_red": [Color(0.8, 0.4, 0.5), 0.3, Color(1.0, 0.25, 0.15), 10.0],
}

var _out: String = "/tmp/look"
var _env: Environment
var _moon: DirectionalLight3D
var _lamp: OmniLight3D
var _look: LookPass
var _mood: LightMoodRig


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		get_tree().quit()
		return
	var only: String = ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
		elif a.begins_with("--only="):
			only = a.substr(7)
	DirAccess.make_dir_recursive_absolute(_out)
	print("build"); _build_stage()
	_look = LookPass.attach(self, &"neutral")
	await _settle()
	var names: Array = LookPresets.NAMES.duplicate()
	if only != "":
		names = [StringName(only)]
	var offs: Dictionary = {}
	for n: StringName in names:
		print("shoot ", n)
		await _apply(n, false)
		offs[n] = await _grab()
		await _apply(n, true)
		var on: Image = await _grab()
		on.save_png("%s/look_%s.png" % [_out, n])
		_compare(offs[n], on).save_png("%s/compare_%s.png" % [_out, n])
	print("look shots written to ", _out)
	get_tree().quit()


func _apply(n: StringName, on: bool) -> void:
	var ml: Array = MOOD_LIGHT[n]
	_moon.light_color = ml[0]
	_moon.light_energy = ml[1]
	_lamp.light_color = ml[2]
	_lamp.light_energy = ml[3]
	if _mood:
		_mood.queue_free()
		_mood = null
	if n == &"clockwork_amber" or n == &"abyss_green":
		_mood = LightMoodRig.build(self, n, Vector3(0, 0, 1.0), Vector3(14, 6, 12))
	LookPresets.apply_environment(_env, n, 1.0 if on else 0.0)
	_look.set_preset(n, 0.0)
	_look.set_enabled(on)
	await _settle()


func _settle() -> void:
	for i in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw


func _grab() -> Image:
	await RenderingServer.frame_post_draw
	return get_viewport().get_texture().get_image()


## Left = without, right = with, both cropped to the same centre 800px so the lighting is identical on each side.
func _compare(off: Image, on: Image) -> Image:
	var w: int = on.get_width()
	var h: int = on.get_height()
	var cx: int = w / 2 - w / 4
	var img := Image.create(w, h, false, on.get_format())
	img.blit_rect(off, Rect2i(cx, 0, w / 2, h), Vector2i(0, 0))
	img.blit_rect(on, Rect2i(cx, 0, w / 2, h), Vector2i(w / 2, 0))
	img.fill_rect(Rect2i(w / 2 - 1, 0, 2, h), Color(1, 1, 1, 0.9))
	return img


func _build_stage() -> void:
	_env = Environment.new()
	_env.background_mode = Environment.BG_COLOR
	_env.background_color = Color(0.015, 0.025, 0.05)
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = Color(0.25, 0.3, 0.45)
	_env.ambient_light_energy = 0.8
	_env.tonemap_mode = Environment.TONE_MAPPER_AGX
	_env.tonemap_exposure = 1.2
	_env.tonemap_white = 7.0
	_env.glow_enabled = true
	_env.glow_intensity = 0.8
	_env.glow_bloom = 0.08
	_env.adjustment_enabled = true
	_env.fog_enabled = true
	_env.fog_density = 0.004
	_env.fog_light_color = Color(0.1, 0.14, 0.25)
	_env.volumetric_fog_enabled = Cli_has_vfog()
	_env.volumetric_fog_density = 0.012
	var we := WorldEnvironment.new()
	we.environment = _env
	add_child(we)

	_moon = DirectionalLight3D.new()
	_moon.rotation_degrees = Vector3(-42, 35, 0)
	_moon.shadow_enabled = true
	add_child(_moon)

	var cam := Camera3D.new()
	cam.fov = 52
	add_child(cam)
	cam.position = Vector3(0.0, 1.5, 6.0)
	cam.look_at(Vector3(0.2, 1.15, 0.0))

	var floor_mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(40, 40)
	floor_mi.mesh = pm
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.13, 0.14, 0.16)
	fm.roughness = 0.38
	fm.metallic_specular = 0.7
	floor_mi.material_override = fm
	add_child(floor_mi)
	var wall := MeshInstance3D.new()
	var bx := BoxMesh.new()
	bx.size = Vector3(30, 9, 0.5)
	wall.mesh = bx
	var wm := StandardMaterial3D.new()
	wm.albedo_color = Color(0.30, 0.28, 0.28)
	wm.roughness = 0.85
	wall.material_override = wm
	wall.position = Vector3(0, 4.5, -4.5)
	add_child(wall)

	_prop("streetlamp", Vector3(-3.2, 0, -1.2))
	_prop("bench", Vector3(2.6, 0, -2.4), 0.3)
	_prop("car", Vector3(-6.2, 0, -3.2), 0.5)
	_prop("trash_bin", Vector3(3.3, 0, -1.4))
	_prop("hydrant", Vector3(-1.6, 0, 1.4))
	_prop("stanchion", Vector3(1.8, 0, 1.6))
	_prop("frame", Vector3(0.0, 1.9, -4.2))

	var fill := OmniLight3D.new() # cool fill on the right so the split-tone has something to chew on
	fill.position = Vector3(4.5, 3.0, 3.0)
	fill.light_color = Color(0.55, 0.68, 1.0)
	fill.light_energy = 1.6
	fill.omni_range = 12.0
	add_child(fill)
	_lamp = OmniLight3D.new()
	_lamp.position = Vector3(-3.2, 4.2, -0.6)
	_lamp.omni_range = 11.0
	_lamp.shadow_enabled = true
	_lamp.light_volumetric_fog_energy = 1.2
	add_child(_lamp)

	var crew: Array[String] = ["showoff", "heavy", "menace", "professional"]
	var xs: Array[float] = [-1.5, -0.5, 0.55, 1.55]
	for i in 4:
		var scn: PackedScene = load("res://assets/models/crew/%s.glb" % crew[i])
		var m: Node3D = scn.instantiate()
		m.position = Vector3(xs[i], 0, 1.0 - 0.25 * (i % 2))
		m.rotation_degrees.y = 180.0 + 14.0 - 9.0 * i
		add_child(m)


func _prop(kind: String, pos: Vector3, yaw: float = 0.0) -> void:
	var mi: MeshInstance3D = PropFactory.instance(kind, 0)
	mi.position = pos
	mi.rotation.y = yaw
	add_child(mi)


func Cli_has_vfog() -> bool:
	return "--vfog" in OS.get_cmdline_user_args()
