class_name AlarmMeter
extends Control
## Top-centre alarm meter (HUD_STYLE_V2 5.6): a red bell block and three slanted segments. Hidden at alarm 0. A step up slams the
## new segment, rocks the bell and pulses the edge vignette once; level 3 pulses the segments at 1 Hz, jitters the bell plate and
## holds the vignette. The vignette ColorRect is created by the Hud and handed in; it is hidden whenever its amount is 0.

const PIPS: int = 3
const BLOCK: float = 44.0
const SEG: Vector2 = Vector2(56.0, 24.0)
const SEG_GAP: float = 6.0
const WIDTH: float = 234.0 ## 843 to 1077 on the design canvas
const HIDE_DELAY: float = 3.0
const STEP_PULSE: float = 0.4

var vignette: ColorRect
var _block: Control
var _segs: Array[Control] = []
var _level: int = -1
var _t: float = 0.0
var _step_t: float = -1.0
var _zero_t: float = 0.0
var _jittering: bool = false
var demo_level: int = -1


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(WIDTH, BLOCK)
	size = custom_minimum_size
	_block = Comic.plate(&"PlateDanger", Comic.RED)
	var c: MarginContainer = Comic.plate_content(_block)
	for m: StringName in [&"margin_left", &"margin_top", &"margin_right", &"margin_bottom"]:
		c.add_theme_constant_override(m, 6)
	var icon: TextureRect = TextureRect.new()
	icon.texture = Comic.icon("bell")
	icon.custom_minimum_size = Vector2(32, 32)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(icon)
	add_child(_block)
	_block.pivot_offset = Vector2(BLOCK, BLOCK) * 0.5
	for i: int in PIPS:
		var s: Control = _make_seg()
		s.position = Vector2(BLOCK + 10.0 + float(i) * (SEG.x + SEG_GAP), (BLOCK - SEG.y) * 0.5)
		add_child(s)
		_segs.append(s)
	visible = false


func _make_seg() -> Control:
	var s: Control = Control.new()
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	s.custom_minimum_size = SEG
	s.size = SEG
	s.pivot_offset = SEG * 0.5
	var off: Panel = Panel.new()
	off.name = "Offset"
	off.mouse_filter = Control.MOUSE_FILTER_IGNORE
	off.add_theme_stylebox_override(&"panel", _seg_style(Comic.CREAM, 0))
	s.add_child(off)
	off.set_anchors_preset(Control.PRESET_FULL_RECT)
	off.offset_left = 3.0
	off.offset_top = 3.0
	off.offset_right = 3.0
	off.offset_bottom = 3.0
	var face: Panel = Panel.new()
	face.name = "Face"
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	s.add_child(face)
	face.set_anchors_preset(Control.PRESET_FULL_RECT)
	face.pivot_offset = Vector2.ZERO
	_paint(s, false)
	return s


static func _seg_style(fill: Color, border: int) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = fill
	sb.skew = Vector2(-0.3, 0.0)
	sb.set_border_width_all(border)
	sb.border_color = Comic.INK
	sb.anti_aliasing = true
	sb.corner_detail = 1
	return sb


func _paint(s: Control, on: bool) -> void:
	(s.get_node("Face") as Panel).add_theme_stylebox_override(&"panel", _seg_style(Comic.RED if on else Comic.INK_2, 3))
	(s.get_node("Offset") as Panel).visible = on


func current_level() -> int:
	return demo_level if demo_level >= 0 else Game.alarm_level


func _process(delta: float) -> void:
	_t += delta
	var lvl: int = current_level()
	if lvl != _level:
		_on_level(lvl)
	if lvl <= 0 and _level == 0 and visible and _zero_t >= 0.0:
		_zero_t += delta
		if _zero_t >= HIDE_DELAY:
			_zero_t = -1.0
			Comic.fade_out(self)
	var max_level: bool = lvl >= PIPS
	if max_level and not _jittering and not Comic.reduce_motion():
		_jittering = true
		Comic.jitter(_block)
	elif _jittering and (not max_level or Comic.reduce_motion()):
		_jittering = false
		Comic.jitter_stop(_block)
	var k: float = 1.0 + (0.06 * Comic.pulse01(_t) if max_level and not Comic.reduce_motion() else 0.0)
	if max_level or _segs[0].scale.x != 1.0:
		for s: Control in _segs:
			s.scale = Vector2(k, k)
	_update_vignette(delta, lvl)


func _on_level(lvl: int) -> void:
	var rose: bool = lvl > _level and _level >= 0
	var fell: bool = lvl < _level and _level >= 0
	var was_hidden: bool = not visible
	_level = lvl
	_zero_t = 0.0
	if lvl > 0 and was_hidden:
		modulate.a = 1.0
		visible = true
		Comic.pop_in(_block)
	for i: int in PIPS:
		var on: bool = i < lvl
		var s: Control = _segs[i]
		if fell and not on and (s.get_node("Face") as Panel).get_theme_stylebox(&"panel") is StyleBoxFlat \
				and ((s.get_node("Face") as Panel).get_theme_stylebox(&"panel") as StyleBoxFlat).bg_color == Comic.RED:
			_drain(s)
		else:
			_paint(s, on)
		if on and rose and i == lvl - 1:
			Comic.slam(s)
	if rose:
		_step_t = 0.0
		_rock()


## The segment empties right to left in 200 ms, then shows its off look.
func _drain(s: Control) -> void:
	var face: Panel = s.get_node("Face")
	face.pivot_offset = Vector2(0.0, SEG.y * 0.5)
	var tw: Tween = face.create_tween()
	tw.tween_property(face, "scale:x", 0.0, 0.0 if Comic.reduce_motion() else 0.2)
	tw.tween_callback(func() -> void:
		face.scale = Vector2.ONE
		_paint(s, false))


## The bell block rocks +12 then -12 degrees over 200 ms.
func _rock() -> void:
	if Comic.reduce_motion():
		return
	var tw: Tween = _block.create_tween()
	tw.tween_property(_block, "rotation_degrees", 12.0, 0.05)
	tw.tween_property(_block, "rotation_degrees", -12.0, 0.1)
	tw.tween_property(_block, "rotation_degrees", 0.0, 0.05)


func _update_vignette(delta: float, lvl: int) -> void:
	if vignette == null:
		return
	var amount: float = 0.0
	if _step_t >= 0.0:
		_step_t += delta
		if _step_t >= STEP_PULSE:
			_step_t = -1.0
		else:
			amount = 0.5 * sin(PI * _step_t / STEP_PULSE)
	if lvl >= PIPS:
		var hold: float = 0.45 + 0.25 * (Comic.pulse01(_t) if not Comic.reduce_motion() else 1.0)
		amount = maxf(amount, hold)
	vignette.visible = amount > 0.001
	if vignette.visible:
		(vignette.material as ShaderMaterial).set_shader_parameter(&"amount", amount)
