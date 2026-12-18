class_name CombatHud
extends CanvasLayer
## Owner-only combat HUD: heat bar under the crosshair, a hit-marker X, and two cooldown pips (Q, R). No other text.

const BAR_SIZE: Vector2 = Vector2(120.0, 6.0)
const BAR_DROP: float = 28.0 ## px below screen centre
const HIT_TIME: float = 0.18

var heat: float = 0.0
var locked: bool = false
var show_heat: bool = true
var cd_frac: Array[float] = [0.0, 0.0] ## 0 ready .. 1 just used

var _hit_left: float = 0.0
var _hit_down: bool = false
var _canvas: Control


func _ready() -> void:
	layer = 20
	_canvas = Control.new()
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_draw_hud)
	add_child(_canvas)


func set_state(p_heat: float, p_locked: bool, p_show_heat: bool, q_frac: float, r_frac: float) -> void:
	heat = p_heat
	locked = p_locked
	show_heat = p_show_heat
	cd_frac = [q_frac, r_frac]
	if _canvas != null:
		_canvas.queue_redraw()


func flash_hit(down: bool = false) -> void:
	_hit_left = HIT_TIME
	_hit_down = down
	if _canvas != null:
		_canvas.queue_redraw()


func _process(delta: float) -> void:
	if _hit_left > 0.0:
		_hit_left -= delta
		_canvas.queue_redraw()


func _draw_hud() -> void:
	var centre: Vector2 = _canvas.size * 0.5
	if show_heat:
		var tl: Vector2 = centre + Vector2(-BAR_SIZE.x * 0.5, BAR_DROP)
		_canvas.draw_rect(Rect2(tl - Vector2(1, 1), BAR_SIZE + Vector2(2, 2)), Color(0, 0, 0, 0.6))
		var col: Color = Color(1.0, 0.2, 0.1) if locked else Color(1.0, 0.65, 0.1).lerp(Color(1.0, 0.25, 0.1), heat)
		_canvas.draw_rect(Rect2(tl, Vector2(BAR_SIZE.x * clampf(heat, 0.0, 1.0), BAR_SIZE.y)), col)
	var font: Font = ThemeDB.fallback_font
	var labels: Array[String] = ["Q", "R"]
	for i: int in 2:
		var c: Vector2 = centre + Vector2(-16.0 + 32.0 * float(i), BAR_DROP + 22.0)
		var ready_amt: float = 1.0 - clampf(cd_frac[i], 0.0, 1.0)
		_canvas.draw_circle(c, 9.0, Color(0, 0, 0, 0.55))
		_canvas.draw_arc(c, 8.0, -PI * 0.5, -PI * 0.5 + TAU * ready_amt, 24, Color(0.95, 0.95, 0.9) if ready_amt >= 1.0 else Color(0.6, 0.6, 0.6), 3.0)
		_canvas.draw_string(font, c + Vector2(-4.0, 4.5), labels[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1, 1, 1, 0.9))
	if _hit_left > 0.0:
		var a: float = clampf(_hit_left / HIT_TIME, 0.0, 1.0)
		var col2: Color = Color(1.0, 0.25, 0.2, a) if _hit_down else Color(1.0, 1.0, 1.0, a)
		var d: float = 9.0
		_canvas.draw_line(centre + Vector2(-d, -d), centre + Vector2(d, d), col2, 2.5)
		_canvas.draw_line(centre + Vector2(-d, d), centre + Vector2(d, -d), col2, 2.5)
