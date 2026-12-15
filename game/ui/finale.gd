extends Control
## Full-screen illustrated end card.

signal exit_requested

const DISPLAY: Font = preload("res://ui_theme/fonts/Bangers-Regular.ttf")
const BODY: Font = preload("res://ui_theme/fonts/Nunito-Variable.ttf")
const INK := Color("101a35")
const CREAM := Color("fff0ce")
const GOLD := Color("ffc64b")
const AQUA := Color("56dfcd")
const RED := Color("ff665e")
const DESIGN := Vector2(1000, 660)

var won := true
var age := 0.0
var _button: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.24)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_button = Button.new()
	_button.text = "RETURN TO HIDEOUT"
	_button.add_theme_font_override("font", DISPLAY)
	_button.add_theme_font_size_override("font_size", 23)
	_button.add_theme_color_override("font_color", INK)
	_button.add_theme_color_override("font_hover_color", INK)
	_button.add_theme_color_override("font_pressed_color", INK)
	for state: String in ["normal", "hover", "pressed", "focus"]:
		var style := StyleBoxFlat.new()
		style.bg_color = CREAM if state == "hover" else (AQUA if won else GOLD)
		style.border_color = INK if state != "focus" else CREAM
		style.set_border_width_all(3)
		style.shadow_color = INK
		style.shadow_size = 3
		style.shadow_offset = Vector2(3, 4)
		_button.add_theme_stylebox_override(state, style)
	add_child(_button)
	_button.pressed.connect(func() -> void: exit_requested.emit())
	resized.connect(_layout)
	_layout()
	_button.grab_focus()



func _layout() -> void:
	if _button == null:
		return
	var s := minf(size.x / DESIGN.x, size.y / DESIGN.y)
	var origin := (size - DESIGN * s) * 0.5
	_button.position = origin + Vector2(360, 558) * s
	_button.size = Vector2(280, 54) * s
	_button.add_theme_font_size_override("font_size", maxi(12, int(23 * s)))
	queue_redraw()

func _process(delta: float) -> void:
	age += delta
	queue_redraw()

func _center_text(font: Font, words: String, y: float, font_size: int, color: Color) -> void:
	draw_string(font, Vector2(0, y), words, HORIZONTAL_ALIGNMENT_CENTER, 1000, font_size, color)

func _poly(points: PackedVector2Array, color: Color) -> void:
	draw_colored_polygon(points, color)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), INK)
	var s := minf(size.x / DESIGN.x, size.y / DESIGN.y)
	if s <= 0:
		return
	draw_set_transform((size - DESIGN * s) * 0.5, 0, Vector2.ONE * s)
	var accent := GOLD if won else RED
	var center := Vector2(500, 254)
	# Radial print texture and rotating spotlight wedges.
	for i in 24:
		var a := TAU * float(i) / 24.0 + sin(age * 0.25) * 0.08
		var p := PackedVector2Array([center, center + Vector2.RIGHT.rotated(a) * 800, center + Vector2.RIGHT.rotated(a + 0.075) * 800])
		_poly(p, Color(accent, 0.09 if won else 0.11))
	for x in range(0, 1000, 16):
		for y in range(0, 660, 16):
			var opacity := clampf(absf(float(x) - 500.0) / 500.0 * 0.16, 0.0, 0.16)
			draw_circle(Vector2(x + (8 if y % 32 == 0 else 0), y), 2.0, Color(CREAM, opacity))
	# Confetti follows individual looping trajectories.
	if won:
		for i in 42:
			var x := fposmod(float(i * 137) + sin(age * 1.5 + i) * 24, 1000.0)
			var y := fposmod(float(i * 83) + age * (35 + i % 5 * 9), 720.0) - 30
			draw_set_transform((size - DESIGN * s) * 0.5 + Vector2(x, y) * s, age * 0.5 + i, Vector2.ONE * s)
			draw_rect(Rect2(-3, -7, 6, 14), [GOLD, AQUA, RED, CREAM][i % 4])
	else:
		for i in 2:
			var x := 95.0 if i == 0 else 905.0
			var glow := 0.15 + 0.11 * sin(age * 5 + i * PI)
			draw_set_transform((size - DESIGN * s) * 0.5, 0, Vector2.ONE * s)
			draw_circle(Vector2(x, 235), 64 + 10 * sin(age * 5 + i * PI), Color(RED, glow))
			draw_arc(Vector2(x, 235), 48, 0, TAU, 48, RED, 3)
			draw_circle(Vector2(x, 235), 27, RED)
	draw_set_transform((size - DESIGN * s) * 0.5, 0, Vector2.ONE * s)
	draw_rect(Rect2(24, 24, 952, 612), accent, false, 3)
	_center_text(BODY, "CAPERS   /   FIELD REPORT     •     CASE CLOSED", 67, 16, CREAM)
	# Emblem bobs gently above the headline.
	var intro := clampf(age / 0.58, 0.0, 1.0)
	var punch := 1.0 + 2.70158 * pow(intro - 1.0, 3) + 1.70158 * pow(intro - 1.0, 2)
	var origin := (size - DESIGN * s) * 0.5
	draw_set_transform(origin + center * s * (1.0 - punch), 0, Vector2.ONE * s * punch)
	var bob := sin(age * 2.4) * 5
	var c := center + Vector2(0, bob)
	draw_circle(c, 102, INK)
	draw_arc(c, 102, 0, TAU, 80, accent, 4, true)
	var top := c + Vector2(0, -69)
	var left := c + Vector2(-76, -20)
	var right := c + Vector2(76, -20)
	var tip := c + Vector2(0, 72)
	var mid := c + Vector2(0, -20)
	_poly(PackedVector2Array([top, left, mid]), AQUA if won else RED)
	_poly(PackedVector2Array([top, mid, right]), CREAM if won else GOLD)
	_poly(PackedVector2Array([left, tip, mid]), Color("249d9d") if won else Color("ad3546"))
	_poly(PackedVector2Array([mid, tip, right]), AQUA if won else RED)
	if not won:
		var crack := PackedVector2Array([c + Vector2(9,-63), c + Vector2(-11,-20), c + Vector2(12,-7), c + Vector2(-8,19), tip])
		draw_polyline(crack, INK, 9, true)
	else:
		draw_line(c + Vector2(-60,-45), c + Vector2(-42,-60), CREAM, 4, true)
	var slide := (1.0 - smoothstep(0.16, 0.54, age)) * 180
	draw_set_transform(origin + Vector2(slide if won else -slide, 0) * s, 0, Vector2.ONE * s)
	_center_text(DISPLAY, "HEIST COMPLETE!" if won else "BUSTED!", 435, 76, INK)
	_center_text(DISPLAY, "HEIST COMPLETE!" if won else "BUSTED!", 428, 76, accent)
	draw_set_transform(origin, 0, Vector2.ONE * s)
	_center_text(BODY, "The crew got away with the prize." if won else "Time ran out. The prize stays here.", 473, 23, CREAM)
	_center_text(BODY, "MISSION SUCCESS" if won else "MISSION FAILED", 523, 15, AQUA if won else RED)
