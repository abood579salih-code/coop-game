class_name AlarmMeter
extends HBoxContainer
## Top-centre alarm pips (UX_DIRECTION 3.5): three bells that fill red left to right. Hidden at alarm 0, no text.
## Also owns the red screen-edge vignette that pulses at 1 Hz at max alarm (the vignette node is created by the Hud and handed in).

const PIPS: int = 3

var vignette: ColorRect
var _bells: Array[TextureRect] = []
var _level: int = -1
var _t: float = 0.0
var demo_level: int = -1


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 6)
	for i: int in PIPS:
		var t: TextureRect = TextureRect.new()
		t.texture = Comic.icon("bell")
		t.custom_minimum_size = Vector2(52, 52)
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		t.pivot_offset = Vector2(26, 26)
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(t)
		_bells.append(t)
	visible = false


func current_level() -> int:
	return demo_level if demo_level >= 0 else Game.alarm_level


func _process(delta: float) -> void:
	_t += delta
	var lvl: int = current_level()
	if lvl != _level:
		var rose: bool = lvl > _level and _level >= 0
		_level = lvl
		visible = lvl > 0
		for i: int in PIPS:
			_bells[i].modulate = Color.WHITE if i < lvl else Color(0.2, 0.22, 0.32, 0.7)
			if i == lvl - 1 and rose:
				Comic.slam(_bells[i])
		if rose:
			Comic.punch(self)
	if vignette != null:
		var mat: ShaderMaterial = vignette.material as ShaderMaterial
		var base: float = 0.0 if lvl <= 0 else (0.18 * float(lvl))
		var pulse: float = 0.12 * Comic.pulse01(_t) if lvl >= PIPS and not Comic.reduce_motion() else 0.0
		mat.set_shader_parameter(&"strength", base + pulse)
