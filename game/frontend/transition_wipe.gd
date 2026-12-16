class_name TransitionWipe
extends CanvasLayer
## Comic diagonal wipe between screens: three slanted bands (gold, red, navy) sweep across, cover the screen, the swap
## happens while it is covered, then they sweep off. Total under 0.5 s.
##   await wipe.wipe_to(func(): swap_screens())     # cover, call, reveal
##   await wipe.cover(); ...; await wipe.reveal()    # when the swap needs several steps
## `instant = true` (tests, --no-wipe) skips the animation but still calls the callable.

signal covered
signal finished

const COVER_TIME: float = 0.2
const REVEAL_TIME: float = 0.22
const GOLD: Color = Color("f5b800")
const RED: Color = Color("e63946")
const NAVY: Color = Color("0b1330")

var instant: bool = false
var busy: bool = false
var progress: float = 0.0: set = _set_progress ## 0 clear, 1 fully covered
var _reveal_phase: bool = false
var _draw_node: WipeDraw


func _init() -> void:
	layer = 100
	name = "TransitionWipe"


func _ready() -> void:
	_draw_node = WipeDraw.new()
	_draw_node.wipe = self
	_draw_node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_draw_node.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_draw_node.visible = false
	add_child(_draw_node)


func is_covered() -> bool:
	return progress >= 0.999


## Cover, run `mid` (may be a coroutine), reveal.
func wipe_to(mid: Callable) -> void:
	await cover()
	if mid.is_valid():
		await mid.call()
	await reveal()


func cover() -> void:
	if is_covered():
		return
	busy = true
	_reveal_phase = false
	_draw_node.mouse_filter = Control.MOUSE_FILTER_STOP # no clicks into the screen being swapped
	if instant or not is_inside_tree():
		progress = 1.0
	else:
		progress = 0.0
		var tw: Tween = create_tween()
		tw.tween_property(self, "progress", 1.0, COVER_TIME)
		await tw.finished
	covered.emit()


func reveal() -> void:
	_reveal_phase = true
	if instant or not is_inside_tree():
		progress = 0.0
	else:
		progress = 1.0
		var tw: Tween = create_tween()
		tw.tween_property(self, "progress", 0.0, REVEAL_TIME)
		await tw.finished
	_draw_node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_draw_node.visible = false
	busy = false
	finished.emit()


func _set_progress(v: float) -> void:
	progress = v
	if _draw_node != null:
		_draw_node.visible = v > 0.0
		_draw_node.queue_redraw()


## Three bands. Cover: gold leads, red follows, navy (drawn on top) arrives last. Reveal: navy leaves first, gold last.
class WipeDraw extends Control:
	var wipe: TransitionWipe
	const SPREAD: float = 0.3 ## share of the timeline used to stagger the bands

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		var skew: float = h * 0.36
		var p: float = wipe.progress
		var bands: Array = [[TransitionWipe.GOLD, 0.0], [TransitionWipe.RED, 1.0], [TransitionWipe.NAVY, 2.0]]
		for b: Array in bands:
			var rank: float = b[1]
			var col: Color = b[0]
			var t: float
			if wipe._reveal_phase:
				# progress runs 1 -> 0; navy (rank 2) leaves first
				var delay: float = (2.0 - rank) * SPREAD * 0.5
				t = clampf(((1.0 - p) - delay) / (1.0 - SPREAD), 0.0, 1.0)
				var x0: float = lerpf(-skew, w + skew, ease(t, 0.55))
				_band(x0, w + skew + 4.0, skew, h, col)
			else:
				var delay2: float = rank * SPREAD * 0.5
				t = clampf((p - delay2) / (1.0 - SPREAD), 0.0, 1.0)
				var x1: float = lerpf(-skew, w + skew, ease(t, 0.55))
				_band(-skew - 4.0, x1, skew, h, col)
		if p > 0.2 and p < 0.98 and not wipe._reveal_phase:
			_speed_lines(w, h, p)

	func _band(x0: float, x1: float, skew: float, h: float, col: Color) -> void:
		if x1 <= x0:
			return
		draw_colored_polygon(PackedVector2Array([Vector2(x0 + skew, 0), Vector2(x1 + skew, 0), Vector2(x1, h), Vector2(x0, h)]), col)

	func _speed_lines(w: float, h: float, p: float) -> void:
		var skew: float = h * 0.36
		var edge: float = lerpf(-skew, w + skew, p)
		for i: int in 7:
			var y: float = h * (float(i) + 0.5) / 7.0
			var off: float = skew * (1.0 - y / h)
			draw_line(Vector2(edge + off - 60.0 - 30.0 * float(i % 3), y), Vector2(edge + off - 8.0, y), Color(1, 1, 1, 0.35), 3.0)
