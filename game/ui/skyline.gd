extends Control
## Illustrated city plate for the title screen.

const FRAME := Vector2(1600, 900)
const INK := Color("080e25")
const GOLD := Color("ffbf57")
const CYAN := Color("42e2ed")
var _time := 0.0
var _motion: Control

class LightLayer extends Control:
	var phase := 0.0
	func _draw() -> void:
		draw_set_transform(Vector2.ZERO, 0, size / Vector2(1600, 900))
		for i in range(3):
			var x := [160.0, 610.0, 970.0][i] as float
			var tip := Vector2(x, 630)
			var end := Vector2(x + sin(phase * 0.35 + i * 2.1) * 330, 130 - i * 35)
			var side := Vector2(76 + i * 12, 0)
			var tint := Color(0.32, 0.89, 1, 0.065) if i != 1 else Color(1, 0.72, 0.34, 0.07)
			draw_colored_polygon(PackedVector2Array([tip, end - side, end + side]), tint)
			draw_line(tip, end + side, Color(tint, 0.10), 1.5, true)
		for p in [Vector2(91, 420), Vector2(381, 335), Vector2(751, 398), Vector2(935, 291), Vector2(1122, 438)]:
			var a := pow(maxf(0, sin(phase * 1.5 + p.x)), 12) as float
			if a > 0.02:
				draw_line(p - Vector2(7, 0) * a, p + Vector2(7, 0) * a, Color(0.65, 0.98, 1, a), 1.5, true)
				draw_line(p - Vector2(0, 10) * a, p + Vector2(0, 10) * a, Color(0.65, 0.98, 1, a), 1.5, true)

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(queue_redraw)
	_motion = LightLayer.new()
	_motion.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_motion)
	_motion.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _process(delta: float) -> void:
	_time += delta
	if _time >= 10000:
		_time = 0
	(_motion as LightLayer).phase = _time
	_motion.queue_redraw()

func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0, size / FRAME)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7139
	# Painted sky, with bands of atmospheric haze.
	for y in range(0, 900, 6):
		var t := float(y) / 900.0
		var c := Color("101632").lerp(Color("363f75"), minf(t * 1.5, 1))
		c = c.lerp(Color("11182f"), maxf(0, (t - 0.58) / 0.42))
		draw_rect(Rect2(0, y, 1600, 6), c)
	for i in range(230):
		var p := Vector2(rng.randf_range(0, 1600), rng.randf_range(12, 510))
		var r := rng.randf_range(0.7, 2.0)
		draw_circle(p, r, Color(0.68, 0.83, 1, rng.randf_range(0.18, 0.72)))
	# Moon and etched crater marks.
	var moon := Vector2(795, 182)
	for r in range(150, 90, -3):
		draw_circle(moon, r, Color(0.38, 0.74, 0.87, 0.016))
	draw_circle(moon, 91, INK)
	draw_circle(moon, 87, Color("bce9dc"))
	draw_circle(moon + Vector2(-9, -9), 76, Color("d8f2d8"))
	for i in range(31):
		var p := Vector2.from_angle(rng.randf_range(0, TAU)) * rng.randf_range(8, 66)
		var r := rng.randf_range(2, 10)
		draw_arc(moon + p, r, 0.1, 4.9, 16, Color(0.27, 0.55, 0.59, 0.23), 1.5, true)
	# Halftone clouds and wind streaks.
	for i in range(26):
		var x := rng.randf_range(-60, 1560)
		var y := rng.randf_range(65, 440)
		var length := rng.randf_range(35, 155)
		draw_line(Vector2(x, y), Vector2(x + length, y - 5), Color(0.42, 0.60, 0.85, 0.19), 1.4, true)
		for dx in range(0, int(length), 8):
			for dy in range(0, 16, 6):
				draw_circle(Vector2(x + dx + (dy % 4), y + dy - dx * 0.035), 1.25, Color(0.46, 0.65, 0.88, 0.17))
	# Three distinct depths of city blocks.
	for depth in range(3):
		var x := -30.0
		while x < 1640:
			var w := rng.randf_range(38, 88) + depth * 17
			var base := [570.0, 670.0, 778.0][depth] as float
			var h := rng.randf_range(85, 205) + depth * 26
			var top := base - h
			var body: Color = [Color("343d69"), Color("222b50"), Color("111b35")][depth]
			draw_rect(Rect2(x - 3, top - 3, w + 6, h + 5), INK)
			draw_rect(Rect2(x, top, w, h), body)
			draw_rect(Rect2(x + w * 0.78, top, w * 0.22, h), body.darkened(0.3))
			draw_line(Vector2(x, top), Vector2(x + w, top), Color("526084"), 2)
			var kind := rng.randi_range(0, 3)
			if kind == 0:
				draw_rect(Rect2(x + w * 0.23, top - 13, w * 0.5, 13), body, true)
				draw_line(Vector2(x + w * 0.48, top - 13), Vector2(x + w * 0.48, top - 37), INK, 3)
				draw_circle(Vector2(x + w * 0.48, top - 37), 3, GOLD)
			elif kind == 1 and depth > 0:
				# Rooftop water tank and crossed supports.
				var tx := x + w * 0.3
				draw_line(Vector2(tx, top), Vector2(tx + 22, top - 20), INK, 3)
				draw_line(Vector2(tx + 22, top), Vector2(tx, top - 20), INK, 3)
				draw_rect(Rect2(tx - 3, top - 39, 28, 21), INK)
				draw_rect(Rect2(tx, top - 37, 22, 17), Color("45516b"))
				draw_line(Vector2(tx - 4, top - 39), Vector2(tx + 26, top - 39), CYAN.darkened(0.5), 2)
			elif kind == 2:
				draw_colored_polygon(PackedVector2Array([Vector2(x, top), Vector2(x + w * 0.5, top - 19), Vector2(x + w, top)]), body)
			for wy in range(int(top + 12), int(base - 7), 14 - depth):
				for wx in range(int(x + 7), int(x + w * 0.76), 10):
					if rng.randf() < 0.61:
						var light := GOLD if rng.randf() < 0.68 else CYAN
						draw_rect(Rect2(wx, wy, 4 if depth < 2 else 5, 5), light.darkened(0.42 + (2 - depth) * 0.1))
			if depth == 2 and rng.randf() < 0.55:
				draw_line(Vector2(x + 3, top + 7), Vector2(x + w * 0.75, top + 7), CYAN.darkened(0.2), 2)
			x += w + rng.randf_range(4, 13)
	# Foreground parapet with graphic edge highlights.
	draw_rect(Rect2(0, 758, 1600, 142), INK)
	draw_rect(Rect2(0, 760, 1600, 8), Color("394569"))
	draw_rect(Rect2(0, 771, 1600, 4), Color("1f3051"))
	for x in range(-30, 1640, 92):
		draw_line(Vector2(x, 779), Vector2(x - 18, 900), Color("1e2946"), 3)
		draw_circle(Vector2(x + 8, 788), 3, Color("49567a"))
	for x in range(0, 1600, 7):
		for y in range(818, 900, 7):
			draw_circle(Vector2(x + (3 if y % 2 else 0), y), 1.3, Color(0.22, 0.31, 0.48, 0.35))
