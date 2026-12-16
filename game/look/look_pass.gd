class_name LookPass
extends CanvasLayer
## CAPERS signature post-process: ONE cheap full-screen canvas_item pass (hint_screen_texture) that adds subtle comic-ink
## edge darkening (Sobel on luma), split-toning, soft vignette, edge chromatic aberration and light film grain, tinted per
## level by a preset (see LookPresets). Sits at layer -2 (below ScreenFinish at -1 and the HUD), so it grades the pure 3D image.
## Everything no-ops under the headless display driver.
##   var look := LookPass.attach(self, &"museum_gold")
##   look.set_preset(&"clockwork_amber", 1.5)
##   look.pulse(&"alarm")   # &"slowmo", &"impact"

const SHADER: Shader = preload("res://look/look_pass.gdshader")

var preset: StringName = &"neutral"
var enabled: bool = true
var _mat: ShaderMaterial
var _rect: ColorRect
var _params: Dictionary = {}
var _tween: Tween
var _pulse_tweens: Dictionary = {}
var _noop: bool = false


static func attach(parent: Node, preset_name: StringName = &"neutral") -> LookPass:
	var lp := LookPass.new()
	parent.add_child(lp)
	lp.set_preset(preset_name, 0.0)
	return lp


func _init() -> void:
	layer = -2
	name = "LookPass"
	_noop = DisplayServer.get_name() == "headless"
	if _noop:
		return
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_rect = ColorRect.new()
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.material = _mat
	add_child(_rect)


func set_enabled(on: bool) -> void:
	enabled = on
	visible = on and not _noop


## Tween every preset uniform to the named preset over blend_time seconds (0 = instant).
func set_preset(preset_name: StringName, blend_time: float = 1.0) -> void:
	preset = preset_name
	if _noop:
		return
	var target: Dictionary = LookPresets.get_preset(preset_name)
	if _tween and _tween.is_valid():
		_tween.kill()
	if blend_time <= 0.0 or _params.is_empty():
		for k in target:
			_put(k, target[k])
		return
	var from: Dictionary = _params.duplicate()
	_tween = create_tween()
	_tween.tween_method(func(t: float) -> void:
		for k in target:
			var a: Variant = from.get(k, target[k])
			_put(k, lerp(a, target[k], t)), 0.0, 1.0, blend_time).set_trans(Tween.TRANS_SINE)


## Override one uniform directly (also cancels nothing; use after set_preset for tweaks).
func set_param(key: String, value: Variant) -> void:
	if not _noop:
		_put(key, value)


## Moment grades: &"alarm" red flash that eases to a faint wash, &"slowmo" desaturate + vignette push, &"impact" aberration kick.
## For &"slowmo" pass hold seconds (default 1.2) then it releases.
func pulse(kind: StringName, hold: float = 1.2) -> void:
	if _noop:
		return
	match kind:
		&"alarm": _run_pulse("flash", [[1.0, 0.08], [0.25, 0.5], [0.0, 1.2]])
		&"slowmo": _run_pulse("slowmo", [[1.0, 0.25], [1.0, hold], [0.0, 0.6]])
		&"impact": _run_pulse("kick", [[1.0, 0.03], [0.0, 0.28]])


## Hold the alarm wash on (amount 0..1), e.g. while Game.alarm_level > 0; 0 releases.
func set_alarm_hold(amount: float, time: float = 0.4) -> void:
	if _noop:
		return
	_run_pulse("flash", [[amount, time]])


func _run_pulse(param: String, steps: Array) -> void:
	if _pulse_tweens.has(param) and (_pulse_tweens[param] as Tween).is_valid():
		(_pulse_tweens[param] as Tween).kill()
	var tw := create_tween()
	for s in steps:
		tw.tween_method(func(v: float) -> void: _mat.set_shader_parameter(param, v), float(_mat.get_shader_parameter(param)), float(s[0]), float(s[1])).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_pulse_tweens[param] = tw


func _put(key: String, value: Variant) -> void:
	_params[key] = value
	_mat.set_shader_parameter(key, value)
