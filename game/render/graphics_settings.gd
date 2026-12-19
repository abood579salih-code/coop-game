extends Node
## Autoload "Gfx". Quality presets (Low / Medium / High default / Ultra) plus vsync, FPS cap and render scale.
## Saved to user://settings.cfg ([graphics]). `--quality=<preset>` on the command line wins for that run and is never saved.
## Viewport-level settings (AA, scaling, shadow atlas, LOD) are applied here. Environment features (SSAO, SSIL, SSR,
## glow, fog, volumetric fog, SDFGI) are applied to an Environment by apply_to_environment(), called by LevelLighting's rig
## on level load and again whenever `changed` fires. Does nothing visual when the display is headless.

signal changed

const PATH: String = "user://settings.cfg"
const PRESET_NAMES: Array[String] = ["low", "medium", "high", "ultra"]
const DEFAULT_PRESET: String = "high"
const FPS_CHOICES: Array[int] = [0, 60, 120, 144, 165, 240]
## Anti-aliasing modes selectable in Settings; "" keeps the preset's own AA. Same names as `--aa=`.
## Upscaler presets (all FSR2; off = native, bilinear). "" keeps the quality preset's own upscaler and scale.
const UPSCALE_PRESETS: Dictionary = {
	"off": {"upscaler": 0, "scale": 1.0},
	"quality": {"upscaler": 2, "scale": 0.667},
	"balanced": {"upscaler": 2, "scale": 0.59},
	"performance": {"upscaler": 2, "scale": 0.5},
}
const UPSCALE_NAMES: Array[String] = ["", "off", "quality", "balanced", "performance"]
const AA_MODES: Array[String] = ["", "none", "fxaa", "smaa", "taa", "fsr2", "msaa"]

## msaa: 0 off, 1 2x, 2 4x, 3 8x. fxaa / smaa: post AA (SMAA 1x is 4.5+). taa: temporal AA. upscaler: 0 off (bilinear), 1 FSR1,
## 2 FSR2 (temporal, brings its own AA: apply() turns taa off while FSR2 is the active scaler, double TAA smears and costs time).
## finish: ScreenFinish film pass, 0 off, 1 vignette + light grain, 2 + edge aberration. rain: wet-street ripples (0 off, 1 on).
## contact: directional contact shadows on the moon (4.8). area: AreaLight3D ceiling panels (4.7+). shafts: lamp/skylight FogVolumes.
## shadow_lights: how many omni/spot lights may cast shadows. lod: mesh_lod_threshold (pixels; higher = coarser LODs).
## vfog: 0 off, 1 on. ssil: 0 off, 1 half res, 2 full res. ssao/ssr quality: 0 off.
const PRESETS: Dictionary = {
	"low": {
		"msaa": 0, "fxaa": true, "smaa": false, "taa": false, "upscaler": 1, "scale": 0.75,
		"atlas": 2048, "dir_atlas": 2048, "soft_shadow": 0, "shadow_lights": 3, "dir_splits": 2, "dir_distance": 50.0,
		"ssao": 0, "ssil": 0, "ssr": 0, "glow": true, "fog": true, "vfog": 0, "sdfgi": false,
		"lod": 3.0, "probes": false, "light_fade": 0.6,
		"finish": 0, "rain": 0, "contact": false, "area": false, "shafts": false,
	},
	"medium": {
		"msaa": 0, "fxaa": false, "smaa": true, "taa": false, "upscaler": 0, "scale": 1.0,
		"atlas": 4096, "dir_atlas": 4096, "soft_shadow": 1, "shadow_lights": 5, "dir_splits": 2, "dir_distance": 70.0,
		"ssao": 1, "ssil": 0, "ssr": 0, "glow": true, "fog": true, "vfog": 0, "sdfgi": false,
		"lod": 2.0, "probes": true, "light_fade": 0.8,
		"finish": 1, "rain": 0, "contact": false, "area": false, "shafts": false,
	},
	"high": {
		"msaa": 0, "fxaa": false, "smaa": false, "taa": true, "upscaler": 2, "scale": 0.667,
		"atlas": 4096, "dir_atlas": 4096, "soft_shadow": 2, "shadow_lights": 8, "dir_splits": 2, "dir_distance": 90.0,
		"ssao": 2, "ssil": 1, "ssr": 1, "glow": true, "fog": true, "vfog": 1, "sdfgi": false,
		"lod": 1.0, "probes": true, "light_fade": 1.0,
		"finish": 2, "rain": 1, "contact": true, "area": true, "shafts": true,
	},
	"ultra": {
		"msaa": 2, "fxaa": false, "smaa": false, "taa": true, "upscaler": 0, "scale": 1.0,
		"atlas": 8192, "dir_atlas": 8192, "soft_shadow": 3, "shadow_lights": 12, "dir_splits": 4, "dir_distance": 120.0,
		"ssao": 3, "ssil": 2, "ssr": 2, "glow": true, "fog": true, "vfog": 1, "sdfgi": true,
		"lod": 0.5, "probes": true, "light_fade": 1.4,
		"finish": 2, "rain": 1, "contact": true, "area": true, "shafts": true,
	},
}

var preset: String = DEFAULT_PRESET
var vsync: bool = false
var max_fps: int = 0
## 0 means "use the preset's render scale"; otherwise 0.5 .. 1.0.
var render_scale: float = 0.0
## True when --quality overrode the saved preset for this run.
var cli_override: bool = false
## One of AA_MODES; "" means the preset's anti-aliasing.
var aa_mode: String = ""
## One of UPSCALE_NAMES; "" means the quality preset's own upscaler and scale.
var upscale_preset: String = ""
## GpuWatchdog protection: 0 = none, 1+ = steps taken. While > 0 the preset was lowered in memory only (never saved; `_user_preset`
## is what settings.cfg keeps), FSR2 Performance 0.5 is forced, MSAA is off and SDFGI / SSIL / SSR are off.
var auto_level: int = 0
var _user_preset: String = DEFAULT_PRESET
var _watchdog: Node


func _ready() -> void:
	var first_run: bool = not FileAccess.file_exists(PATH)
	load_settings()
	if first_run:
		preset = preset_for_adapter(RenderingServer.get_video_adapter_name() if not is_headless() else "")
	var cli: String = Cli.get_value("quality", "").to_lower()
	if PRESETS.has(cli):
		preset = cli
		cli_override = true
	elif not cli.is_empty():
		push_warning("Unknown --quality=%s (use low, medium, high or ultra)" % cli)
	apply()
	if not is_headless():
		_watchdog = (load("res://render/gpu_watchdog.gd") as GDScript).new()
		_watchdog.name = "GpuWatchdog"
		add_child(_watchdog)


## First-run default from the GPU name (no saved settings yet). High unless the card is clearly weak; never Ultra.
## Dedicated VRAM size is not exposed by Godot's RenderingServer, so the name is all we have.
static func preset_for_adapter(adapter: String) -> String:
	var n: String = adapter.to_lower()
	if n.is_empty():
		return DEFAULT_PRESET
	for weak: String in ["uhd graphics", "iris", "hd graphics", "radeon(tm) graphics", "radeon graphics", "vega 8", "vega 11", "intel(r) graphics", "llvmpipe", "swiftshader", "microsoft basic"]:
		if n.contains(weak):
			return "low"
	for mid: String in ["gtx 9", "gtx 10", "gtx 16", "mx1", "mx2", "mx3", "rx 5", "rx 4", "gt 10", "gt 7"]:
		if n.contains(mid):
			return "medium"
	return DEFAULT_PRESET


## True while the watchdog still has something to give up (a lower preset, or the first-step overrides).
func can_auto_lower() -> bool:
	return auto_level == 0 or PRESET_NAMES.find(preset) > 0


## One step of protection (runtime only, not saved). Returns the preset name now in effect, or "" if nothing changed.
func auto_lower() -> String:
	if not can_auto_lower():
		return ""
	if auto_level == 0:
		_user_preset = preset
	auto_level += 1
	var i: int = PRESET_NAMES.find(preset)
	if i > 0:
		preset = PRESET_NAMES[i - 1]
	apply()
	return preset


func data() -> Dictionary:
	return PRESETS[preset]


func is_headless() -> bool:
	return DisplayServer.get_name() == "headless"


func load_settings() -> void:
	var cfg: ConfigFile = ConfigFile.new()
	if cfg.load(PATH) != OK:
		return
	var p: String = String(cfg.get_value("graphics", "preset", DEFAULT_PRESET))
	preset = p if PRESETS.has(p) else DEFAULT_PRESET
	vsync = bool(cfg.get_value("graphics", "vsync", false))
	max_fps = int(cfg.get_value("graphics", "max_fps", 0))
	render_scale = clampf(float(cfg.get_value("graphics", "render_scale", 0.0)), 0.0, 1.0)
	var am: String = String(cfg.get_value("graphics", "aa_mode", ""))
	aa_mode = am if AA_MODES.has(am) else ""
	var up: String = String(cfg.get_value("graphics", "upscale_preset", ""))
	upscale_preset = up if UPSCALE_NAMES.has(up) else ""


func save_settings() -> void:
	var cfg: ConfigFile = ConfigFile.new()
	cfg.load(PATH)  # keep other sections
	if auto_level > 0:
		cfg.set_value("graphics", "preset", _user_preset if not cli_override else String(cfg.get_value("graphics", "preset", DEFAULT_PRESET)))
	else:
		cfg.set_value("graphics", "preset", preset if not cli_override else String(cfg.get_value("graphics", "preset", DEFAULT_PRESET)))
	cfg.set_value("graphics", "vsync", vsync)
	cfg.set_value("graphics", "max_fps", max_fps)
	cfg.set_value("graphics", "render_scale", render_scale)
	cfg.set_value("graphics", "aa_mode", aa_mode)
	cfg.set_value("graphics", "upscale_preset", upscale_preset)
	cfg.save(PATH)


## Change one or more settings, persist and re-apply. Keys: preset, vsync, max_fps, render_scale.
func set_options(opts: Dictionary) -> void:
	if opts.has("preset") and PRESETS.has(String(opts["preset"])):
		preset = String(opts["preset"])
		cli_override = false
		auto_level = 0  # the player chose; protection starts over from their choice
	vsync = bool(opts.get("vsync", vsync))
	max_fps = int(opts.get("max_fps", max_fps))
	render_scale = clampf(float(opts.get("render_scale", render_scale)), 0.0, 1.0)
	var am: String = String(opts.get("aa_mode", aa_mode))
	aa_mode = am if AA_MODES.has(am) else aa_mode
	var up: String = String(opts.get("upscale_preset", upscale_preset))
	upscale_preset = up if UPSCALE_NAMES.has(up) else upscale_preset
	save_settings()
	apply()


## Render scale in effect: the manual Render scale, else the Upscaler preset's, else the quality preset's.
func effective_scale() -> float:
	if auto_level > 0:
		return float(UPSCALE_PRESETS["performance"]["scale"])
	if render_scale > 0.0:
		return render_scale
	if UPSCALE_PRESETS.has(upscale_preset):
		return float(UPSCALE_PRESETS[upscale_preset]["scale"])
	return float(data()["scale"])


## Applies the viewport and server level settings. Environment features follow via the `changed` signal.
func apply() -> void:
	if is_headless():
		changed.emit()
		return
	var d: Dictionary = data().duplicate()
	_apply_aa_override(d)
	if UPSCALE_PRESETS.has(upscale_preset) and Cli.get_value("aa", "").is_empty():
		d["upscaler"] = int(UPSCALE_PRESETS[upscale_preset]["upscaler"])
	if auto_level > 0:
		d["msaa"] = 0
		d["upscaler"] = 2
		d["taa"] = false
		d["smaa"] = false
		d["fxaa"] = false
	var vp: Viewport = get_tree().root
	vp.msaa_3d = int(d["msaa"]) as Viewport.MSAA
	if d["smaa"]:
		vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA
	elif d["fxaa"]:
		vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
	else:
		vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	var s: float = effective_scale()
	match int(d["upscaler"]):
		1: vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR
		2: vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR2
		_: vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	if s >= 0.999:
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	# FSR2 is itself temporal AA: running TAA on top smears and costs time, so TAA only stays on for the other modes.
	vp.use_taa = bool(d["taa"]) and vp.scaling_3d_mode != Viewport.SCALING_3D_MODE_FSR2
	vp.scaling_3d_scale = s
	vp.positional_shadow_atlas_size = int(d["atlas"])
	vp.positional_shadow_atlas_quad_0 = Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_4
	vp.positional_shadow_atlas_quad_1 = Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_16
	vp.positional_shadow_atlas_quad_2 = Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_16
	vp.positional_shadow_atlas_quad_3 = Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_64
	vp.mesh_lod_threshold = float(d["lod"])
	RenderingServer.directional_shadow_atlas_set_size(int(d["dir_atlas"]), true)
	RenderingServer.directional_soft_shadow_filter_set_quality(_soft_quality(int(d["soft_shadow"])))
	RenderingServer.positional_soft_shadow_filter_set_quality(_soft_quality(int(d["soft_shadow"])))
	RenderingServer.environment_set_ssao_quality(_ssao_quality(int(d["ssao"])), true, 0.5, 2, 50.0, 300.0)
	RenderingServer.environment_set_ssil_quality(_ssil_quality(int(d["ssil"])), true, 0.5, 4, 50.0, 300.0)
	RenderingServer.environment_set_volumetric_fog_filter_active(int(d["vfog"]) > 0)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = max_fps
	changed.emit()


## `--aa=smaa|taa|fsr2|msaa|fxaa|none` overrides the preset's anti-aliasing for one run (testing and comparison).
func _apply_aa_override(d: Dictionary) -> void:
	var m: String = Cli.get_value("aa", "").to_lower()
	if m.is_empty():
		m = aa_mode
	if m.is_empty():
		return
	d["fxaa"] = m == "fxaa"
	d["smaa"] = m == "smaa"
	d["taa"] = m == "taa" or m == "fsr2"
	d["msaa"] = 1 if m == "msaa" else int(d["msaa"]) if m == "" else 0
	d["upscaler"] = 2 if m == "fsr2" else 0
	d["scale"] = 0.667 if m == "fsr2" else 1.0


static func _soft_quality(i: int) -> RenderingServer.ShadowQuality:
	match i:
		0: return RenderingServer.SHADOW_QUALITY_HARD
		1: return RenderingServer.SHADOW_QUALITY_SOFT_LOW
		2: return RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM
		_: return RenderingServer.SHADOW_QUALITY_SOFT_HIGH


static func _ssao_quality(i: int) -> RenderingServer.EnvironmentSSAOQuality:
	match i:
		1: return RenderingServer.ENV_SSAO_QUALITY_LOW
		2: return RenderingServer.ENV_SSAO_QUALITY_MEDIUM
		3: return RenderingServer.ENV_SSAO_QUALITY_HIGH
		_: return RenderingServer.ENV_SSAO_QUALITY_VERY_LOW


static func _ssil_quality(i: int) -> RenderingServer.EnvironmentSSILQuality:
	match i:
		1: return RenderingServer.ENV_SSIL_QUALITY_LOW
		2: return RenderingServer.ENV_SSIL_QUALITY_MEDIUM
		3: return RenderingServer.ENV_SSIL_QUALITY_HIGH
		_: return RenderingServer.ENV_SSIL_QUALITY_VERY_LOW


## Switches the post-processing features of `env` to match the preset. The look (colours, densities) is set by the rig;
## this only decides what is on and how expensive it is. `fog_density` / `vfog_density` are the rig's tuned values.
func apply_to_environment(env: Environment, fog_density: float = 0.0, vfog_density: float = 0.0) -> void:
	var d: Dictionary = data().duplicate()
	if auto_level > 0:
		d["sdfgi"] = false
		d["ssil"] = 0
		d["ssr"] = 0
	env.ssao_enabled = int(d["ssao"]) > 0
	env.ssao_radius = 0.7
	env.ssao_intensity = 3.0
	env.ssao_power = 1.8
	env.ssao_detail = 0.8
	env.ssao_horizon = 0.06
	env.ssao_light_affect = 0.25
	env.ssil_enabled = int(d["ssil"]) > 0
	env.ssil_radius = 4.0
	env.ssil_intensity = 0.9
	env.ssil_sharpness = 0.9
	env.ssil_normal_rejection = 1.0
	env.ssr_enabled = int(d["ssr"]) > 0
	env.ssr_max_steps = 48 if int(d["ssr"]) >= 2 else 24
	env.ssr_fade_in = 0.15
	env.ssr_fade_out = 2.0
	env.ssr_depth_tolerance = 0.3
	env.glow_enabled = bool(d["glow"])
	env.fog_enabled = bool(d["fog"]) and fog_density > 0.0
	env.fog_density = fog_density
	env.volumetric_fog_enabled = int(d["vfog"]) > 0 and vfog_density > 0.0
	env.volumetric_fog_density = vfog_density
	env.sdfgi_enabled = bool(d["sdfgi"])
	if env.sdfgi_enabled:
		env.sdfgi_cascades = 4
		env.sdfgi_min_cell_size = 0.4
		env.sdfgi_use_occlusion = true
		env.sdfgi_energy = 0.8
		env.sdfgi_bounce_feedback = 0.4
		env.sdfgi_y_scale = Environment.SDFGI_Y_SCALE_75_PERCENT
