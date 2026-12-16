class_name Hud
extends ScaledLayer
## The in-heist HUD (docs/UX_DIRECTION.md section 3). Builds every piece in code on a 1920x1080 design canvas:
## objective tracker and hint chip (top left), world waypoint, alarm pips and collapse watch (top centre), crew strip (top right).
## Power slots, prompts and toasts live in PromptHud (game/input/). Reads game state only.

var tracker: ObjectiveTracker
var waypoint: WaypointLayer
var _fps: Label
var demo: Dictionary = {} ## HudDemo screenshots only


func _ready() -> void:
	layer = 4
	HudSettings.ensure_loaded()
	make_root()
	waypoint = WaypointLayer.new()
	waypoint.name = "Waypoint"
	waypoint.layer = self
	root.add_child(waypoint)
	tracker = ObjectiveTracker.new()
	tracker.name = "Objectives"
	root.add_child(tracker)
	_fps = Comic.label(root, "", &"HudMinor")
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
	tracker.position = r.position
	_fps.position = Vector2(r.end.x - 90.0, r.position.y)


func _process(_delta: float) -> void:
	_fps.visible = HudSettings.show_fps
	if _fps.visible:
		_fps.text = "%d FPS" % Engine.get_frames_per_second()
