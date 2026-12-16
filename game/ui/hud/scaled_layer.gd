class_name ScaledLayer
extends CanvasLayer
## A CanvasLayer that lays its UI out on a fixed 1920x1080 design canvas and scales it to the real window (the project has no
## stretch mode, so every HUD layer does it itself). Subclasses build into `root`. Positions that come from the 3D camera
## (Camera3D.unproject_position) are viewport pixels: pass them through to_canvas().

const DESIGN: Vector2 = Vector2(1920.0, 1080.0)

var root: Control
var k: float = 1.0 ## viewport pixels per canvas unit


## Call from _ready of the subclass. Returns the root Control (full canvas, ignores the mouse).
func make_root() -> Control:
	root = Control.new()
	root.name = "Canvas"
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	get_viewport().size_changed.connect(_rescale)
	_rescale()
	return root


func _rescale() -> void:
	var vp: Vector2 = get_viewport().get_visible_rect().size
	k = maxf(minf(vp.x / DESIGN.x, vp.y / DESIGN.y), 0.25)
	scale = Vector2(k, k)
	if root != null:
		root.position = Vector2.ZERO
		root.size = vp / k
	_on_rescaled()


func _on_rescaled() -> void:
	pass


func canvas_size() -> Vector2:
	return get_viewport().get_visible_rect().size / k


func to_canvas(viewport_px: Vector2) -> Vector2:
	return viewport_px / k


func safe_rect() -> Rect2:
	return HudSettings.safe_rect(canvas_size())
