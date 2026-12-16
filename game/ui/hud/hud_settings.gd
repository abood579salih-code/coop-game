class_name HudSettings
extends RefCounted
## Player-facing HUD options (accessibility and layout). Saved to user://hud.cfg, applied live: every HUD piece reads
## these statics each time it lays out, so a change in the pause or settings menu shows up on the next refresh.

const PATH: String = "user://hud.cfg"

static var safe_area: float = 1.0 ## 0.90 .. 1.00 of the screen the HUD may use
static var reduce_motion: bool = false
static var show_fps: bool = false
static var caption_scale: float = 1.0 ## 1.0, 1.25, 1.5
static var caption_background: bool = true
static var _loaded: bool = false


static func ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	var cf: ConfigFile = ConfigFile.new()
	if cf.load(PATH) != OK:
		return
	safe_area = clampf(float(cf.get_value("hud", "safe_area", 1.0)), 0.9, 1.0)
	reduce_motion = bool(cf.get_value("hud", "reduce_motion", false))
	show_fps = bool(cf.get_value("hud", "show_fps", false))
	caption_scale = clampf(float(cf.get_value("hud", "caption_scale", 1.0)), 1.0, 1.5)
	caption_background = bool(cf.get_value("hud", "caption_background", true))


static func save() -> void:
	var cf: ConfigFile = ConfigFile.new()
	cf.set_value("hud", "safe_area", safe_area)
	cf.set_value("hud", "reduce_motion", reduce_motion)
	cf.set_value("hud", "show_fps", show_fps)
	cf.set_value("hud", "caption_scale", caption_scale)
	cf.set_value("hud", "caption_background", caption_background)
	cf.save(PATH)


## The rectangle (in canvas units of the 1920x1080 design) inside the margin: 64 px sides, 48 px top and bottom, scaled by safe_area.
static func safe_rect(canvas: Vector2) -> Rect2:
	ensure_loaded()
	var mx: float = 64.0 + canvas.x * (1.0 - safe_area) * 0.5
	var my: float = 48.0 + canvas.y * (1.0 - safe_area) * 0.5
	return Rect2(mx, my, canvas.x - mx * 2.0, canvas.y - my * 2.0)
