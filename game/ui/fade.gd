class_name Fade
extends CanvasLayer
## Full-screen fade-to-black used between scenes (menu, lobby, level). `cover()` fades to black, `reveal()` fades back.
## Zero-length in headless runs so tests are not slowed down.

const DURATION: float = 0.28

var _rect: ColorRect
var _tween: Tween


func _init() -> void:
	layer = 120
	name = "Fade"
	_rect = ColorRect.new()
	_rect.color = Color("0f1a3a", 0.0)
	_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_rect)


static func _instant() -> bool:
	return DisplayServer.get_name() == "headless"


## Fade to the dark navy. Await it.
func cover() -> void:
	await _to(1.0)


## Fade back to the scene. Await it (or don't).
func reveal() -> void:
	await _to(0.0)


func _to(alpha: float) -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_rect.mouse_filter = Control.MOUSE_FILTER_STOP if alpha > 0.0 else Control.MOUSE_FILTER_IGNORE
	if _instant() or not is_inside_tree():
		_rect.color.a = alpha
		return
	_tween = create_tween()
	_tween.tween_property(_rect, "color:a", alpha, DURATION)
	await _tween.finished
