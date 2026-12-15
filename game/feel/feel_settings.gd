class_name FeelSettings
extends RefCounted
## Player-facing feel options. Static so the Settings screen can set them from anywhere; saved to user://feel.cfg.
## mouse_sensitivity multiplies the base mouse look speed (1.0 = default). shake_scale is the global camera shake intensity (0 = off).

const PATH: String = "user://feel.cfg"

static var mouse_sensitivity: float = 1.0
static var invert_y: bool = false
static var shake_scale: float = 1.0
static var fov_kick: float = 1.0 ## 0 turns the sprint FOV kick off
static var _loaded: bool = false


static func ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	var cfg: ConfigFile = ConfigFile.new()
	if cfg.load(PATH) != OK:
		return
	mouse_sensitivity = clampf(float(cfg.get_value("feel", "mouse_sensitivity", 1.0)), 0.1, 5.0)
	invert_y = bool(cfg.get_value("feel", "invert_y", false))
	shake_scale = clampf(float(cfg.get_value("feel", "shake_scale", 1.0)), 0.0, 2.0)
	fov_kick = clampf(float(cfg.get_value("feel", "fov_kick", 1.0)), 0.0, 2.0)


static func save() -> void:
	var cfg: ConfigFile = ConfigFile.new()
	cfg.set_value("feel", "mouse_sensitivity", mouse_sensitivity)
	cfg.set_value("feel", "invert_y", invert_y)
	cfg.set_value("feel", "shake_scale", shake_scale)
	cfg.set_value("feel", "fov_kick", fov_kick)
	cfg.save(PATH)
