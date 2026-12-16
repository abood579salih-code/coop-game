class_name ScreenFinish
extends CanvasLayer
## Fullscreen film pass (vignette, grain, edge chromatic aberration) drawn on the finished 3D image, below the HUD
## (layer -1). Strength follows the Gfx preset ("finish": 0 off, 1 light, 2 full) and the alarm blend. Windowed only.

const SHADER: Shader = preload("res://render/screen_finish.gdshader")

var _mat: ShaderMaterial
var _rect: ColorRect


func _init() -> void:
	layer = -1
	name = "ScreenFinish"
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_rect = ColorRect.new()
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.material = _mat
	add_child(_rect)


func _ready() -> void:
	Gfx.changed.connect(apply_quality)
	apply_quality()


func apply_quality() -> void:
	var level: int = int(Gfx.data().get("finish", 0))
	visible = level > 0
	_mat.set_shader_parameter("grain", 0.022 if level == 1 else 0.028)
	_mat.set_shader_parameter("vignette", 0.14 if level == 1 else 0.17)
	_mat.set_shader_parameter("aberration", 0.0 if level == 1 else 0.0014)


func set_alarm(a: float) -> void:
	_mat.set_shader_parameter("alarm", a)
