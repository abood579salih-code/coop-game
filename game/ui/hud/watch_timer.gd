class_name WatchTimer
extends Control
## Top-centre wristwatch (UX_DIRECTION 3.6): a ring that drains, M:SS in Bangers 72, an exit icon beside it when an escape is
## planted. Shown only in GETAWAY. Under 20 s it turns red and pulses at 1 Hz.

const FACE: float = 132.0
const WARN_SECONDS: float = 20.0

var _ring: ColorRect
var _mat: ShaderMaterial
var _time: Label
var _exit: TextureRect
var _total: float = 0.0
var _t: float = 0.0
## Demo hook: {left, total, exit}
var demo: Dictionary = {}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(FACE + 150.0, FACE)
	_ring = ColorRect.new()
	_ring.size = Vector2(FACE, FACE)
	_ring.position = Vector2(75, 0)
	_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mat = Comic.ring_material(Comic.CREAM)
	_mat.set_shader_parameter(&"inner", 0.8)
	_ring.material = _mat
	add_child(_ring)
	_time = Comic.label(self, "0:00", &"HudTimer")
	_time.size = Vector2(FACE, FACE)
	_time.position = _ring.position
	_time.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_time.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_exit = TextureRect.new()
	_exit.texture = Comic.icon("exit")
	_exit.custom_minimum_size = Vector2(64, 64)
	_exit.size = Vector2(64, 64)
	_exit.position = Vector2(75 + FACE + 14, FACE * 0.5 - 32)
	_exit.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_exit.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_exit.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_exit)
	visible = false


static func format_time(seconds: float) -> String:
	var s: int = maxi(ceili(seconds), 0)
	return "%d:%02d" % [s / 60, s % 60]


func _process(delta: float) -> void:
	_t += delta
	var on: bool = (Game.phase == Game.Phase.GETAWAY) or not demo.is_empty()
	if not on:
		visible = false
		_total = 0.0
		return
	var left: float = float(demo.get("left", Game.collapse_time_left))
	if _total <= 0.0 or left > _total:
		_total = float(demo.get("total", maxf(left, 1.0)))
	if not visible:
		visible = true
		Comic.slam(self)
	var danger: bool = left < WARN_SECONDS
	_time.text = format_time(left)
	_mat.set_shader_parameter(&"progress", clampf(left / _total, 0.0, 1.0))
	var col: Color = Comic.RED if danger else Comic.CREAM
	_mat.set_shader_parameter(&"fill_color", col)
	_time.add_theme_color_override(&"font_color", col if danger else Comic.CREAM)
	modulate.a = 1.0
	if danger and not Comic.reduce_motion():
		_time.scale = Vector2.ONE * (1.0 + 0.06 * Comic.pulse01(_t))
		_time.pivot_offset = _time.size * 0.5
	var plant: String = String(demo.get("exit", Game.planted_escape))
	_exit.visible = plant != ""
