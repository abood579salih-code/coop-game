class_name FeBackdrop
extends Control
## Night-city backdrop shared by the host/join screen and the lobby: the title screen's sky shader, skyline and searchlights
## (reused, not copied: TitleScreen.Skyline / Searchlights). `dim` darkens it so foreground cards stay readable.

var dim: float = 0.0: set = _set_dim
var _shade: ColorRect


func _init(dim_amount: float = 0.0) -> void:
	dim = dim_amount


func _ready() -> void:
	name = "Backdrop"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg: ColorRect = ColorRect.new()
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = TitleScreen.BG_SHADER
	bg.material = mat
	add_child(bg)
	resized.connect(func() -> void:
		mat.set_shader_parameter("px_scale", maxf(0.5, size.y / 720.0))
		mat.set_shader_parameter("aspect", size.x / maxf(size.y, 1.0)))
	var sky: Control = TitleScreen.Skyline.new()
	_layer(sky)
	var lights: Control = TitleScreen.Searchlights.new()
	_layer(lights)
	var add_mat: CanvasItemMaterial = CanvasItemMaterial.new()
	add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	lights.material = add_mat
	_shade = ColorRect.new()
	_shade.color = Color(0.03, 0.05, 0.14, dim)
	_layer(_shade)


func _layer(c: Control) -> void:
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(c)


func _set_dim(v: float) -> void:
	dim = v
	if _shade != null:
		_shade.color.a = v
