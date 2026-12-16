class_name BustedScreen
extends EndScreenBase
## The loss screen. A police lineup of the crew's mugshots (height lines, name placards, a funny charge each) and a giant red
## stamp that slams over the top: "BUSTED!" when the guards got you, "FLATTENED!" when the lair came down on you.
## Usage: var s := BustedScreen.new() (or instance busted_screen.tscn), add_child(s), s.show_summary(summary).
## Signals: retry_pressed, lobby_pressed. Buttons: RetryButton, LobbyButton.

signal retry_pressed
signal lobby_pressed

const TILTS: Array[float] = [-2.6, 1.8, -1.4, 2.7]

var cards: Array[CrewCard] = []
var stamp: StampArt
var splat: InkSplat
var buttons: Control
var note: Control
var header: Control
var retry_button: Button
var lobby_button: Button
var _stamp_center: Vector2
var _stamp_rot: float = -0.105
var _card_rest: Array[Vector2] = []
var _wall_mat: ShaderMaterial


class StampArt extends Control:
	var text: String = "BUSTED!"
	var sub: String = "CASE CLOSED"
	var col: Color = Color("e63946")
	var unit: float = 1.0

	var font_px: int = 150

	## Sizes the stamp around its text: call after setting text/sub/unit.
	func fit_to_text(max_w: float, h: float) -> void:
		var f: Font = ScreenKit.bangers()
		font_px = int(h * 0.78)
		while font_px > 20 and f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_px).x > max_w - 120.0 * unit:
			font_px -= 2
		var tw: float = f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_px).x
		size = Vector2(minf(max_w, tw + 120.0 * unit), h)
		pivot_offset = size * 0.5

	func _draw() -> void:
		var f: Font = ScreenKit.bangers()
		draw_rect(Rect2(Vector2.ZERO, size), col, false, 11.0 * unit)
		draw_rect(Rect2(Vector2.ONE * 19.0 * unit, size - Vector2.ONE * 38.0 * unit), col, false, 4.0 * unit)
		var ts: Vector2 = f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_px)
		var top: float = 22.0 * unit
		var avail_h: float = size.y - top - 56.0 * unit
		var base_y: float = top + (avail_h - f.get_height(font_px)) * 0.5 + f.get_ascent(font_px)
		draw_string(f, Vector2((size.x - ts.x) * 0.5, base_y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_px, col)
		var sf: Font = ScreenKit.nunito(900)
		var sfs: int = int(18.0 * unit)
		var ss: Vector2 = sf.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, sfs)
		draw_string(sf, Vector2((size.x - ss.x) * 0.5, size.y - 33.0 * unit), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, sfs, col)
		for sx: float in [-1.0, 1.0]:
			var cx: float = size.x * 0.5 + sx * (ss.x * 0.5 + 22.0 * unit)
			draw_circle(Vector2(cx, size.y - 39.0 * unit), 5.0 * unit, col)


class InkSplat extends Control:
	var col: Color = Color("e63946")
	var seed_v: int = 11
	var unit: float = 1.0

	func _blob(c: Vector2, r: float, rng: RandomNumberGenerator) -> void:
		var pts: PackedVector2Array = PackedVector2Array()
		for i: int in 14:
			var a: float = i * TAU / 14.0
			pts.append(c + Vector2(cos(a), sin(a)) * r * (0.72 + 0.5 * rng.randf()))
		draw_colored_polygon(pts, col)

	func _draw() -> void:
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = seed_v
		var c: Vector2 = size * 0.5
		for i: int in 26:
			var a: float = rng.randf() * TAU
			var ring: float = 1.02 + 0.42 * rng.randf() * rng.randf()
			var dir: Vector2 = Vector2(cos(a), sin(a))
			var p: Vector2 = c + Vector2(dir.x * 430.0, dir.y * 118.0) * unit * ring
			var r: float = (5.0 + 17.0 * rng.randf() * rng.randf()) * unit
			_blob(p, r, rng)
			if r > 9.0 * unit:
				var d2: Vector2 = (p - c).normalized()
				var perp: Vector2 = Vector2(-d2.y, d2.x)
				var l: float = r * (2.0 + 3.0 * rng.randf())
				draw_colored_polygon(PackedVector2Array([p + perp * r * 0.45, p + d2 * l, p - perp * r * 0.45]), col)
		for i: int in 80:
			var a2: float = rng.randf() * TAU
			var d3: float = 1.1 + 0.7 * rng.randf()
			draw_circle(c + Vector2(cos(a2) * 430.0, sin(a2) * 118.0) * unit * d3, (1.5 + 3.5 * rng.randf()) * unit, col)


func _demo_summary() -> RunSummary:
	return RunSummary.demo(false, 4, 1, "caught")


func _make_backdrop() -> Control:
	var c: ColorRect = ColorRect.new()
	c.color = Color.WHITE
	_wall_mat = ShaderMaterial.new()
	_wall_mat.shader = load("res://screens/shaders/wall.gdshader") as Shader
	c.material = _wall_mat
	return c


func _build_content() -> void:
	cards.clear()
	_card_rest.clear()
	var collapse: bool = summary.is_collapse()
	var vname: String = summary.villain_display_name()
	var n: int = maxi(1, summary.player_count())
	var cw: float = (250.0 if n >= 4 else 270.0) * u
	var ch: float = 336.0 * u
	var gap: float = 22.0 * u
	var total_w: float = n * cw + (n - 1) * gap
	var x0: float = (stage.size.x - total_w) * 0.5
	var y0: float = 232.0 * u

	# header strip
	header = Control.new()
	header.name = "Header"
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(header)
	var h1: Label = ScreenKit.label("PORT SUNDAY P.D.  ·  LINEUP  ·  %s v. THE CREW  ·  LOOT LOST: %s" % [vname.to_upper(), RunSummary.format_money(summary.loot_value)],
		ScreenKit.nunito(900), Color(0.78, 0.84, 0.95, 0.9), Vector2(0, 6 * u), Vector2(stage.size.x, 22 * u), int(16 * u), 8, HORIZONTAL_ALIGNMENT_CENTER)
	header.add_child(h1)

	# cards
	for i: int in n:
		var p: Dictionary = summary.players[i] if i < summary.players.size() else {"name": "Mystery Hero", "color": i}
		var card: CrewCard = CrewCard.create(CrewCard.Mode.MUGSHOT, p, i, u, Vector2(cw, ch))
		card.flat = collapse
		card.name = "Card%d" % (i + 1)
		card.position = Vector2(x0 + i * (cw + gap), y0)
		card.rotation_degrees = TILTS[i % 4]
		stage.add_child(card)
		cards.append(card)
		_card_rest.append(card.position)

	# ink splatter + stamp
	_stamp_center = Vector2(stage.size.x * 0.5, 156.0 * u)
	splat = InkSplat.new()
	splat.name = "InkSplat"
	splat.unit = u
	splat.size = Vector2(1400, 520) * u
	splat.position = _stamp_center - splat.size * 0.5
	splat.pivot_offset = splat.size * 0.5
	splat.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(splat)
	stamp = StampArt.new()
	stamp.name = "Stamp"
	stamp.unit = u
	stamp.text = "FLATTENED!" if collapse else "BUSTED!"
	stamp.sub = "STRUCTURALLY UNSOUND" if collapse else "CASE CLOSED"
	stamp.fit_to_text(stage.size.x * 0.86, 206.0 * u)
	stamp.position = _stamp_center - stamp.size * 0.5
	stamp.pivot_offset = stamp.size * 0.5
	stamp.rotation = _stamp_rot
	stamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sm: ShaderMaterial = ShaderMaterial.new()
	sm.shader = load("res://screens/shaders/stamp_ink.gdshader") as Shader
	sm.set_shader_parameter("wear", 0.30)
	stamp.material = sm
	stage.add_child(stamp)

	# case note taped under the cards
	note = Control.new()
	note.name = "Note"
	note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var nsize: Vector2 = Vector2(840, 54) * u
	note.size = nsize
	note.position = Vector2((stage.size.x - nsize.x) * 0.5, 586 * u)
	note.pivot_offset = nsize * 0.5
	note.rotation_degrees = -0.7
	stage.add_child(note)
	var ndraw: NoteBG = NoteBG.new()
	ndraw.size = nsize
	ndraw.unit = u
	ndraw.mouse_filter = Control.MOUSE_FILTER_IGNORE
	note.add_child(ndraw)
	var v: Dictionary = summary.villain()
	var line: String = ""
	if collapse:
		line = "%s came down on your heads. %s calls it 'renovations'. Nobody was hurt. Several were flat." % [NewspaperDebrief._cap(String(v.get("lair", "The lair"))), vname]
	else:
		line = "\"%s\" says %s, filing you under 'H' for Heroes (Unboxed)." % [String(v.get("caught_quote", "Don't struggle.")), vname]
	note.add_child(ScreenKit.label(line, ScreenKit.nunito(800), ScreenKit.INK, Vector2(16, 3) * u, nsize - Vector2(32, 6) * u, int(19 * u), 9, HORIZONTAL_ALIGNMENT_CENTER))

	# buttons
	buttons = Control.new()
	buttons.name = "Buttons"
	buttons.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(buttons)
	var bw: float = 290.0 * u
	var bh: float = 60.0 * u
	var bgap: float = 24.0 * u
	var bx: float = (stage.size.x - (bw * 2 + bgap)) * 0.5
	retry_button = make_button("TRY AGAIN!", "RetryButton", Rect2(bx, 652 * u, bw, bh))
	lobby_button = make_button("BACK TO LOBBY", "LobbyButton", Rect2(bx + bw + bgap, 652 * u, bw, bh), &"GhostButton")
	buttons.add_child(retry_button)
	buttons.add_child(lobby_button)
	retry_button.pressed.connect(func() -> void: retry_pressed.emit())
	lobby_button.pressed.connect(func() -> void: lobby_pressed.emit())
	retry_button.focus_neighbor_right = retry_button.get_path_to(lobby_button)


class NoteBG extends Control:
	var unit: float = 1.0

	func _draw() -> void:
		draw_rect(Rect2(Vector2(4, 6) * unit, size), Color(0, 0, 0, 0.3))
		draw_rect(Rect2(Vector2.ZERO, size), Color("f4ecd2"))
		draw_rect(Rect2(Vector2.ZERO, size), Color("a89b78"), false, 2.0 * unit)
		for sx: float in [0.0, 1.0]:
			var tp: PackedVector2Array = PackedVector2Array([Vector2(-22, 8) * unit, Vector2(14, -8) * unit, Vector2(30, 14) * unit, Vector2(-6, 30) * unit])
			var off: Vector2 = Vector2(sx * size.x, 0.0)
			var pts: PackedVector2Array = PackedVector2Array()
			for p: Vector2 in tp:
				pts.append(off + (p if sx == 0.0 else Vector2(-p.x, p.y)))
			draw_colored_polygon(pts, Color(0.95, 0.85, 0.5, 0.75))


func _play() -> void:
	# initial state
	for i: int in cards.size():
		cards[i].modulate.a = 0.0
		cards[i].position = _card_rest[i] + Vector2(0, 90 * u)
	stamp.modulate.a = 0.0
	stamp.scale = Vector2.ONE * 3.4
	stamp.rotation = _stamp_rot - 0.25
	splat.modulate.a = 0.0
	splat.scale = Vector2.ONE * 0.3
	note.modulate.a = 0.0
	header.modulate.a = 0.0
	buttons.modulate.a = 0.0
	buttons.position.y = 30 * u
	var t: Tween = tw()
	t.tween_property(header, "modulate:a", 1.0, 0.4)
	t.tween_interval(0.05)
	for i: int in cards.size():
		t.tween_callback(_pop_card.bind(i))
		t.tween_interval(0.17)
	t.tween_interval(0.75)
	t.tween_callback(_slam)
	t.tween_interval(0.95)
	t.tween_callback(_show_rest)
	t.tween_interval(0.5)
	t.tween_callback(finish)


func _pop_card(i: int) -> void:
	var c: CrewCard = cards[i]
	Sfx.play(&"ui_open", -8.0, 0.9 + i * 0.07)
	var t: Tween = tw()
	t.set_parallel(true)
	t.tween_property(c, "modulate:a", 1.0, 0.12)
	t.tween_property(c, "position", _card_rest[i], 0.42).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _slam() -> void:
	stamp.modulate.a = 1.0
	var t: Tween = tw()
	t.set_parallel(true)
	t.tween_property(stamp, "scale", Vector2.ONE, 0.17).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_IN)
	t.tween_property(stamp, "rotation", _stamp_rot, 0.17).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_IN)
	t.chain().tween_callback(_impact)


func _impact() -> void:
	Sfx.play(&"lose")
	shake(16.0, 0.45)
	flash(0.75, 0.32)
	splat.modulate.a = 1.0
	var t: Tween = tw()
	t.tween_property(splat, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var s: Tween = tw()
	s.tween_property(stamp, "scale", Vector2(1.05, 0.92), 0.06)
	s.tween_property(stamp, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	# every card gets knocked a bit
	for i: int in cards.size():
		var k: Tween = tw()
		var base: float = deg_to_rad(TILTS[i % 4])
		k.tween_property(cards[i], "rotation", base + deg_to_rad(2.2 if i % 2 == 0 else -2.2), 0.05)
		k.tween_property(cards[i], "rotation", base, 0.35).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


func _show_rest() -> void:
	var t: Tween = tw()
	t.set_parallel(true)
	t.tween_property(note, "modulate:a", 1.0, 0.35)
	t.tween_property(buttons, "modulate:a", 1.0, 0.35)
	t.tween_property(buttons, "position:y", 0.0, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _apply_final() -> void:
	for i: int in cards.size():
		cards[i].modulate.a = 1.0
		cards[i].position = _card_rest[i]
		cards[i].rotation_degrees = TILTS[i % 4]
	stamp.modulate.a = 1.0
	stamp.scale = Vector2.ONE
	stamp.rotation = _stamp_rot
	splat.modulate.a = 1.0
	splat.scale = Vector2.ONE
	note.modulate.a = 1.0
	header.modulate.a = 1.0
	buttons.modulate.a = 1.0
	buttons.position.y = 0.0
	if flash_rect != null:
		flash_rect.color.a = 0.0
	if retry_button != null:
		retry_button.grab_focus.call_deferred()
