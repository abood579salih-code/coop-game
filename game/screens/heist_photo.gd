class_name HeistPhoto
extends Control
## The code-drawn "press photo" for the newspaper: the crew fleeing with the loot (win), lined up under a spotlight (caught) or
## sticking out of the rubble (collapse). Rendered once into a SubViewport and printed through the halftone shader.

var summary: RunSummary
var variant: String = "win"


func setup(s: RunSummary) -> void:
	summary = s
	variant = "win"
	if not s.won:
		variant = "collapse" if s.is_collapse() else "caught"
	queue_redraw()


func _draw() -> void:
	if summary == null:
		return
	match variant:
		"caught":
			_draw_caught()
		"collapse":
			_draw_collapse()
		_:
			_draw_win()


func _gradient(top: Color, bottom: Color, y0: float, y1: float) -> void:
	draw_polygon(PackedVector2Array([Vector2(0, y0), Vector2(size.x, y0), Vector2(size.x, y1), Vector2(0, y1)]), PackedColorArray([top, top, bottom, bottom]))


func _skyline(rng: RandomNumberGenerator, base_y: float, hmin: float, hmax: float, col: Color, window: Color, x0: float = 0.0, x1: float = -1.0) -> void:
	var x: float = x0
	var end_x: float = size.x if x1 < 0.0 else x1
	while x < end_x:
		var w: float = size.x * (0.05 + 0.06 * rng.randf())
		var h: float = size.y * (hmin + (hmax - hmin) * rng.randf())
		draw_rect(Rect2(x, base_y - h, w, h), col)
		var wy: float = base_y - h + size.y * 0.03
		while wy < base_y - size.y * 0.04:
			var wx: float = x + w * 0.15
			while wx < x + w * 0.85:
				if rng.randf() < 0.55:
					draw_rect(Rect2(wx, wy, w * 0.1, size.y * 0.02), window)
				wx += w * 0.25
			wy += size.y * 0.055
		x += w


func _players_colors() -> Array[Color]:
	var out: Array[Color] = []
	for i: int in maxi(1, summary.player_count()):
		out.append(RunSummary.color_of(summary.players[i], i) if i < summary.players.size() else RunSummary.color_of({}, i))
	return out


func _draw_win() -> void:
	var W: float = size.x
	var H: float = size.y
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 31
	_gradient(Color("4a3478"), Color("ffb86b"), 0.0, H * 0.72)
	draw_circle(Vector2(W * 0.80, H * 0.30), H * 0.10, Color("fff1c8"))
	draw_circle(Vector2(W * 0.80, H * 0.30), H * 0.16, Color(1, 0.95, 0.75, 0.25))
	_skyline(rng, H * 0.78, 0.18, 0.46, Color("3d2d62"), Color("ffd45c"), W * 0.40)
	# museum
	var mx: float = W * 0.01
	var mw: float = W * 0.42
	var top: float = H * 0.30
	draw_rect(Rect2(mx, top, mw, H * 0.52), Color("756493"))
	draw_colored_polygon(PackedVector2Array([Vector2(mx - W * 0.015, top), Vector2(mx + mw * 0.5, top - H * 0.15), Vector2(mx + mw + W * 0.015, top)]), Color("8a79a8"))
	draw_rect(Rect2(mx + mw * 0.18, top + H * 0.02, mw * 0.64, H * 0.07), Color("2b1f47"))
	var sign_txt: String = {1: "MUSEUM", 2: "MANOR", 3: "GERALD"}.get(summary.level_id, "VAULT")
	var f: Font = ScreenKit.bangers()
	var fs: int = int(H * 0.075)
	var ts: Vector2 = f.get_string_size(sign_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
	draw_string(f, Vector2(mx + (mw - ts.x) * 0.5, top + H * 0.077), sign_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("ffd45c"))
	for i: int in 6:
		var cx: float = mx + mw * (0.10 + i * 0.16)
		draw_rect(Rect2(cx, top + H * 0.11, mw * 0.07, H * 0.38), Color("c9bfdc"))
		draw_rect(Rect2(cx, top + H * 0.11, mw * 0.025, H * 0.38), Color(1, 1, 1, 0.35))
	for i: int in 4:
		draw_rect(Rect2(mx - W * 0.01 + i * W * 0.004, H * 0.76 + i * H * 0.015, mw + W * 0.02 - i * W * 0.008, H * 0.016), Color("9d8cba"))
	# alarm flasher
	draw_circle(Vector2(mx + mw * 0.5, top - H * 0.03), H * 0.028, Color("ff3b4a"))
	draw_circle(Vector2(mx + mw * 0.5, top - H * 0.03), H * 0.075, Color(1, 0.2, 0.25, 0.28))
	# street
	draw_rect(Rect2(0, H * 0.82, W, H * 0.18), Color("2a2140"))
	draw_rect(Rect2(0, H * 0.82, W, H * 0.012), Color("ffcf6b"))
	for i: int in 8:
		draw_rect(Rect2(W * (0.02 + i * 0.13), H * 0.935, W * 0.07, H * 0.012), Color(1, 1, 1, 0.6))
	# a guard, tiny and far behind
	var gx: float = W * 0.30
	var gy: float = H * 0.84
	draw_rect(Rect2(gx - W * 0.012, gy - H * 0.13, W * 0.024, H * 0.12), Color("18142a"))
	draw_circle(Vector2(gx, gy - H * 0.145), H * 0.02, Color("18142a"))
	draw_rect(Rect2(gx - W * 0.018, gy - H * 0.17, W * 0.036, H * 0.015), Color("18142a"))
	draw_string(ScreenKit.bangers(), Vector2(gx - W * 0.01, gy - H * 0.19), "!?", HORIZONTAL_ALIGNMENT_LEFT, -1, int(H * 0.09), Color("fff1c8"))
	# speed lines
	for i: int in 14:
		var ly: float = H * (0.50 + 0.36 * rng.randf())
		var lx: float = W * (0.36 + 0.3 * rng.randf())
		draw_line(Vector2(lx, ly), Vector2(lx + W * (0.08 + 0.12 * rng.randf()), ly), Color(1, 1, 1, 0.5), maxf(1.5, H * 0.006))
	# crew running right
	var cols: Array[Color] = _players_colors()
	var n: int = cols.size()
	for i: int in n:
		var idx: int = n - 1 - i
		var fx: float = W * (0.36 + idx * 0.185)
		var fy: float = H * (0.93 - 0.025 * idx)
		var fh: float = H * (0.56 - 0.035 * idx)
		ScreenKit.draw_hero(self, Vector2(fx, fy), fh, cols[idx], 2, maxf(2.0, H * 0.011), idx * 1.9)
	# coins in the air
	for i: int in 9:
		draw_circle(Vector2(W * (0.35 + 0.5 * rng.randf()), H * (0.52 + 0.3 * rng.randf())), H * 0.017, Color("ffd45c"))
		draw_arc(Vector2(W * (0.35 + 0.5 * rng.randf()), H * (0.55 + 0.25 * rng.randf())), H * 0.012, 0, TAU, 8, Color("a8760f"), 1.5)


func _draw_caught() -> void:
	var W: float = size.x
	var H: float = size.y
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 7
	_gradient(Color("26325e"), Color("5a6a9e"), 0.0, H)
	# brick wall
	for r: int in 14:
		for c: int in 14:
			var off: float = 0.5 * (r % 2)
			draw_rect(Rect2((c + off) * W / 12.0, r * H / 14.0, W / 12.0 - 2.0, H / 14.0 - 2.0), Color(0.22 + 0.1 * rng.randf(), 0.24, 0.40, 0.55))
	# police glows
	draw_circle(Vector2(0, H * 0.35), H * 0.7, Color(1, 0.15, 0.2, 0.22))
	draw_circle(Vector2(W, H * 0.35), H * 0.7, Color(0.2, 0.4, 1, 0.26))
	draw_rect(Rect2(0, H * 0.84, W, H * 0.16), Color("1d2342"))
	# spotlight cone
	draw_colored_polygon(PackedVector2Array([Vector2(W * 0.30, -H * 0.1), Vector2(W * 0.55, -H * 0.1), Vector2(W * 0.95, H * 0.92), Vector2(W * 0.05, H * 0.92)]), Color(1, 0.97, 0.82, 0.22))
	draw_circle(Vector2(W * 0.5, H * 0.90), W * 0.42, Color(1, 0.98, 0.85, 0.10))
	var cols: Array[Color] = _players_colors()
	var n: int = cols.size()
	for i: int in n:
		var fx: float = W * (0.5 + (i - (n - 1) * 0.5) * 0.19)
		ScreenKit.draw_hero(self, Vector2(fx, H * 0.91), H * 0.52, cols[i], 0 if i % 2 == 0 else 6, maxf(2.0, H * 0.011), i * 1.4)
	# guards at the edges: dark shapes with caps and flashlights
	for side: float in [-1.0, 1.0]:
		var gx: float = W * (0.06 if side < 0.0 else 0.94)
		var col: Color = Color("0d0f22")
		draw_rect(Rect2(gx - W * 0.04, H * 0.50, W * 0.08, H * 0.42), col)
		draw_circle(Vector2(gx, H * 0.43), H * 0.075, col)
		draw_rect(Rect2(gx - W * 0.055, H * 0.33, W * 0.11, H * 0.045), col)
		draw_rect(Rect2(gx - W * 0.045, H * 0.27, W * 0.09, H * 0.07), col)
		draw_circle(Vector2(gx - side * W * 0.05, H * 0.30), H * 0.012, Color("f5b800"))
		draw_colored_polygon(PackedVector2Array([Vector2(gx - side * W * 0.055, H * 0.62), Vector2(gx - side * W * 0.30, H * 0.56), Vector2(gx - side * W * 0.30, H * 0.74)]), Color(1, 1, 0.8, 0.2))
	# flash bulb star
	var c: Vector2 = Vector2(W * 0.5, H * 0.25)
	for k: int in 8:
		var a: float = k * TAU / 8.0
		draw_line(c, c + Vector2(cos(a), sin(a)) * H * 0.07, Color(1, 1, 1, 0.8), H * 0.008)


func _draw_collapse() -> void:
	var W: float = size.x
	var H: float = size.y
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 19
	_gradient(Color("7a6a5a"), Color("d9c3a0"), 0.0, H)
	# the leaning wreck behind
	draw_colored_polygon(PackedVector2Array([Vector2(W * 0.12, H * 0.85), Vector2(W * 0.18, H * 0.12), Vector2(W * 0.62, H * 0.04), Vector2(W * 0.70, H * 0.85)]), Color("6d5a52"))
	for r: int in 5:
		for c: int in 6:
			draw_rect(Rect2(W * (0.22 + c * 0.07), H * (0.18 + r * 0.13), W * 0.04, H * 0.07), Color("2a2028"))
	draw_colored_polygon(PackedVector2Array([Vector2(W * 0.50, H * 0.10), Vector2(W * 0.64, H * 0.03), Vector2(W * 0.74, H * 0.30), Vector2(W * 0.58, H * 0.36)]), Color("d9c3a0"))
	# falling chunks
	for i: int in 12:
		var cx: float = W * (0.10 + 0.8 * rng.randf())
		var cy: float = H * (0.05 + 0.5 * rng.randf())
		var s: float = H * (0.025 + 0.05 * rng.randf())
		var a: float = rng.randf() * TAU
		var pts: PackedVector2Array = PackedVector2Array()
		for k: int in 4:
			pts.append(Vector2(cx, cy) + Vector2(cos(a + k * PI * 0.5), sin(a + k * PI * 0.5)) * s * (0.7 + 0.5 * rng.randf()))
		draw_colored_polygon(pts, Color("584a44"))
		draw_line(Vector2(cx, cy - s * 2.4), Vector2(cx, cy - s * 1.4), Color(1, 1, 1, 0.45), 2.0)
	# rubble mound
	var mound: PackedVector2Array = PackedVector2Array([Vector2(-W * 0.05, H * 1.02), Vector2(W * 0.05, H * 0.78), Vector2(W * 0.25, H * 0.68), Vector2(W * 0.5, H * 0.62), Vector2(W * 0.75, H * 0.70), Vector2(W * 0.95, H * 0.78), Vector2(W * 1.05, H * 1.02)])
	draw_colored_polygon(mound, Color("4a3f3a"))
	for i: int in 40:
		var mx: float = W * rng.randf()
		var my: float = H * (0.70 + 0.28 * rng.randf())
		draw_circle(Vector2(mx, my), H * (0.012 + 0.02 * rng.randf()), Color(0.33 + 0.2 * rng.randf(), 0.29 + 0.15 * rng.randf(), 0.26, 1))
	# crew boots sticking out
	var cols: Array[Color] = _players_colors()
	var n: int = cols.size()
	for i: int in n:
		var bx: float = W * (0.5 + (i - (n - 1) * 0.5) * 0.2)
		var by: float = H * (0.70 + 0.05 * (i % 2))
		var tilt: float = (i - (n - 1) * 0.5) * 0.14
		for leg: int in 2:
			var lx: float = bx + (leg - 0.5) * H * 0.07
			var a: Vector2 = Vector2(lx, by)
			var b: Vector2 = a + Vector2(sin(tilt + (leg - 0.5) * 0.3) * H * 0.28, -H * 0.27)
			ScreenKit._capsule(self, a, b, H * 0.06, cols[i], ScreenKit.NAVY, maxf(2.0, H * 0.01))
			draw_circle(b, H * 0.052, ScreenKit.NAVY)
			draw_rect(Rect2(b.x - H * 0.05, b.y - H * 0.012, H * 0.1, H * 0.03), ScreenKit.NAVY)
		# dizzy stars
		var sc: Vector2 = Vector2(bx, by - H * 0.40)
		for k: int in 3:
			var a2: float = k * TAU / 3.0 + i
			ScreenKit._star(self, sc + Vector2(cos(a2), sin(a2) * 0.5) * H * 0.06, H * 0.03, Color("ffd45c"))
	# dust clouds
	for i: int in 26:
		draw_circle(Vector2(W * rng.randf(), H * (0.45 + 0.5 * rng.randf())), H * (0.05 + 0.10 * rng.randf()), Color(0.92, 0.86, 0.76, 0.28))
