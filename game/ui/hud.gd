class_name Hud
extends ScaledLayer
## The in-heist HUD (docs/UX_DIRECTION.md section 3). Builds every piece in code on a 1920x1080 design canvas:
## objective tracker (top left), alarm meter (top centre), collapse timer (top right), crew strip with quick chat (bottom left),
## world waypoint and the edge halftone vignette (HUD_STYLE_V2 section 5).
## Power slots, prompts and toasts live in PromptHud (game/input/). Reads game state only.

var tracker: ObjectiveTracker
var waypoint: WaypointLayer
var alarm: AlarmMeter
var watch: WatchTimer
var crew: CrewStrip
var plates: NameplateLayer
var vignette: ColorRect
var eyes: GuardEyes
var knock: KnockoutOverlay
var _fps: Label
var demo: Dictionary = {} ## HudDemo screenshots only


func _ready() -> void:
	layer = 4
	HudSettings.ensure_loaded()
	make_root()
	vignette = ColorRect.new()
	vignette.name = "AlarmVignette"
	vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vm: ShaderMaterial = Comic.edge_halftone_material(Comic.RED)
	vignette.material = vm
	vignette.visible = false # AlarmMeter shows it only while its amount is above 0
	root.add_child(vignette)
	plates = NameplateLayer.new()
	plates.name = "Nameplates"
	plates.layer = self
	root.add_child(plates)
	knock = KnockoutOverlay.new()
	knock.name = "Knockout"
	add_child(knock)
	eyes = GuardEyes.new()
	eyes.name = "GuardEyes"
	eyes.layer = self
	root.add_child(eyes)
	waypoint = WaypointLayer.new()
	waypoint.name = "Waypoint"
	waypoint.layer = self
	root.add_child(waypoint)
	tracker = ObjectiveTracker.new()
	tracker.name = "Objectives"
	root.add_child(tracker)
	alarm = AlarmMeter.new()
	alarm.name = "Alarm"
	alarm.vignette = vignette
	root.add_child(alarm)
	watch = WatchTimer.new()
	watch.name = "Watch"
	root.add_child(watch)
	crew = CrewStrip.new()
	crew.name = "Crew"
	root.add_child(crew)
	_fps = Comic.label(root, "", &"TLabel")
	_fps.visible = false
	_layout()
	if Cli.has("hud-demo"):
		var d: HudDemo = HudDemo.new()
		d.hud = self
		add_child(d)


func _on_rescaled() -> void:
	if tracker != null:
		_layout()


func _layout() -> void:
	var r: Rect2 = safe_rect()
	var cs: Vector2 = canvas_size()
	alarm.position = Vector2((cs.x - AlarmMeter.WIDTH) * 0.5, r.position.y)
	watch.position = Vector2(r.end.x - watch.size.x, r.position.y)
	crew.size = Vector2(crew.size.x, crew.custom_minimum_size.y)
	crew.position = Vector2(r.position.x, r.end.y - crew.custom_minimum_size.y)
	_fps.position = Vector2(r.end.x - 90.0, r.end.y - 30.0)


func _process(_delta: float) -> void:
	_layout() # cheap: a few position assignments; keeps the timer's right edge put as its plate grows
	_fps.visible = HudSettings.show_fps
	if _fps.visible:
		_fps.text = "%d FPS" % Engine.get_frames_per_second()
