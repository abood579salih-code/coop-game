class_name VictoryScreen
extends EndScreenBase
## The win screen: gold sunburst, "CAPER COMPLETE!" slam, the loot counting up digit by digit, the crew cards popping in with a
## comedic award each, falling confetti and banknotes, then a READ ALL ABOUT IT button that leads to the newspaper.
## Usage: var s := VictoryScreen.new() (or instance victory_screen.tscn), add_child(s), s.show_summary(summary).
## Signal: newspaper_pressed. Button: NewspaperButton.

signal newspaper_pressed

const TILTS: Array[float] = [-2.2, 1.6, -1.2, 2.4]

var cards: Array[CrewCard] = []
var counter: LootCounter
var title_group: Control
var title_burst: BurstArt
var sub_label: Control
var loot_panel: Control
var chips: Array[Control] = []
var newspaper_button: Button
var rain: CPUParticles2D
var notes: CPUParticles2D
var burst: CPUParticles2D
var _card_rest: Array[Vector2] = []
var _count_t: float = 0.0
var _last_tick: int = 0
var _pulse: Tween
var _rays_mat: ShaderMaterial


class LootCounter extends Control:
	var value: float = 0.0
	var target: int = 0
	var unit: float = 1.0
	var font_px: int = 90
	var punch: float = 0.0

	func setup(t: int, u: float, px: int) -> void:
		target = t
		unit = u
		font_px = px

	func _draw() -> void:
		var f: Font = ScreenKit.bangers()
		var final_text: String = RunSummary.format_money(target)
		var shown_digits: String = str(int(value))
		var final_digits: int = str(target).length()
		var digit_w: float = f.get_string_size("0", HORIZONTAL_ALIGNMENT_LEFT, -1, font_px).x * 1.02
		var sep_w: float = digit_w * 0.46
		var total: float = 0.0
		for ch: String in final_text:
			total += _cell(ch, digit_w, sep_w)
		var x: float = (size.x - total) * 0.5
		var base_y: float = (size.y - f.get_height(font_px)) * 0.5 + f.get_ascent(font_px)
		var offset: int = final_digits - shown_digits.length()
		var di: int = 0
		for i: int in final_text.length():
			var fc: String = final_text[i]
			var w: float = _cell(fc, digit_w, sep_w)
			var s: String = fc
			var live: bool = true
			if fc.is_valid_int():
				live = di >= offset
				if live:
					s = shown_digits[di - offset]
				di += 1
			elif fc == ",":
				live = di > offset
			var ts: Vector2 = f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, font_px)
			var pos: Vector2 = Vector2(x + (w - ts.x) * 0.5, base_y)
			if live:
				draw_string(f, pos + Vector2(0, 5.0 * unit), s, HORIZONTAL_ALIGNMENT_LEFT, -1, font_px, Color(0.03, 0.05, 0.12, 0.9))
				draw_string_outline(f, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, font_px, int(10.0 * unit), ScreenKit.NAVY)
				draw_string(f, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, font_px, ScreenKit.GOLD)
			elif fc.is_valid_int():
				draw_string(f, pos, "0", HORIZONTAL_ALIGNMENT_LEFT, -1, font_px, Color(0.96, 0.72, 0.0, 0.14))
			x += w

	func _cell(ch: String, dw: float, sw: float) -> float:
		return sw if ch == "," else (dw * 0.8 if ch == "$" else dw)


func _demo_summary() -> RunSummary:
	return RunSummary.demo(true, 4, 1)


func _make_backdrop() -> Control:
	var c: ColorRect = ColorRect.new()
	c.color = Color.WHITE
	_rays_mat = ShaderMaterial.new()
	_rays_mat.shader = load("res://screens/shaders/rays.gdshader") as Shader
	_rays_mat.set_shader_parameter("aspect", maxf(1.0, size.x / maxf(1.0, size.y)))
	c.material = _rays_mat
	return c


func _build_content() -> void:
	cards.clear()
	chips.clear()
	_card_rest.clear()
	var sw: float = stage.size.x
	var vname: String = summary.villain_display_name()
	var n: int = maxi(1, summary.player_count())

	# --- title
	title_group = Control.new()
	title_group.name = "Title"
	title_group.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_group.size = Vector2(sw, 150 * u)
	title_group.position = Vector2(0, 8 * u)
	title_group.pivot_offset = title_group.size * 0.5
	stage.add_child(title_group)
	title_burst = BurstArt.new()
	title_burst.unit = u
	title_burst.size = Vector2(1100, 270) * u
	title_burst.position = (title_group.size - title_burst.size) * 0.5 + Vector2(0, 6 * u)
	title_burst.pivot_offset = title_burst.size * 0.5
	title_burst.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_group.add_child(title_burst)
	var tsize: Vector2 = Vector2(sw * 0.94, 140 * u)
	var shadow: Label = ScreenKit.shout("CAPER COMPLETE!", ScreenKit.bangers(), ScreenKit.RED, Vector2((sw - tsize.x) * 0.5 + 7 * u, 9 * u), tsize, int(128 * u), ScreenKit.NAVY, int(16 * u))
	title_group.add_child(shadow)
	var title: Label = ScreenKit.shout("CAPER COMPLETE!", ScreenKit.bangers(), ScreenKit.CREAM, Vector2((sw - tsize.x) * 0.5, 2 * u), tsize, int(128 * u), ScreenKit.NAVY, int(16 * u))
	title.name = "TitleText"
	title_group.add_child(title)
	title_group.rotation_degrees = -2.5

	var sub_lines: Array[String] = [
		"%s has been robbed. Politely." % vname,
		"%s would like to speak to the manager." % vname,
		"%s is calling it 'a learning experience'." % vname,
		"%s's insurance is not covering this." % vname,
	]
	var sub_text: String = sub_lines[summary.rng_seed() % sub_lines.size()]
	sub_label = ScreenKit.shout(sub_text.to_upper(), ScreenKit.nunito(900), ScreenKit.CREAM, Vector2(0, 158 * u), Vector2(sw, 28 * u), int(22 * u), ScreenKit.NAVY, int(5 * u))
	stage.add_child(sub_label)

	# --- loot panel
	loot_panel = Control.new()
	loot_panel.name = "LootPanel"
	loot_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var psize: Vector2 = Vector2(820, 112) * u
	loot_panel.size = psize
	loot_panel.position = Vector2((sw - psize.x) * 0.5, 196 * u)
	loot_panel.pivot_offset = psize * 0.5
	stage.add_child(loot_panel)
	var pbg: LootPanelBG = LootPanelBG.new()
	pbg.unit = u
	pbg.size = psize
	pbg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	loot_panel.add_child(pbg)
	var lbl: Label = ScreenKit.label("TOTAL HAUL%s" % ("" if summary.loot_name == "" else "  ·  " + summary.loot_display_name().to_upper()), ScreenKit.nunito(900), Color("cfd6ee"), Vector2(24, 8) * u, Vector2(psize.x - 48 * u, 20 * u), int(15 * u), 8, HORIZONTAL_ALIGNMENT_CENTER)
	loot_panel.add_child(lbl)
	counter = LootCounter.new()
	counter.name = "LootCounter"
	counter.setup(summary.loot_value, u, int(84 * u))
	counter.size = Vector2(psize.x - 20 * u, psize.y - 26 * u)
	counter.position = Vector2(10 * u, 26 * u)
	counter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	loot_panel.add_child(counter)

	# --- stat chips
	var chip_defs: Array = [
		["timer", "TIME LEFT", RunSummary.format_time(summary.time_left)],
		["alarm", "ALARMS", str(summary.alarms)],
		["knocked_out", "K.O.s", str(summary.knockouts)],
		["fusion", "FUSIONS", str(summary.fusions)],
	]
	var cwid: float = 190.0 * u
	var cgap: float = 14.0 * u
	var cx0: float = (sw - (cwid * 4 + cgap * 3)) * 0.5
	for i: int in chip_defs.size():
		var chip: Control = _make_chip(chip_defs[i][0], chip_defs[i][1], chip_defs[i][2], Vector2(cwid, 34 * u))
		chip.position = Vector2(cx0 + i * (cwid + cgap), 316 * u)
		chip.pivot_offset = chip.size * 0.5
		stage.add_child(chip)
		chips.append(chip)

	# --- crew award cards
	var cw: float = (236.0 if n >= 4 else 256.0) * u
	var ch: float = 262.0 * u
	var gap: float = 20.0 * u
	var total_w: float = n * cw + (n - 1) * gap
	var x0: float = (sw - total_w) * 0.5
	for i: int in n:
		var p: Dictionary = summary.players[i] if i < summary.players.size() else {"name": "Mystery Hero", "color": i, "award": "Moral Support", "award_stat": ""}
		var card: CrewCard = CrewCard.create(CrewCard.Mode.AWARD, p, i, u, Vector2(cw, ch))
		card.name = "Card%d" % (i + 1)
		card.position = Vector2(x0 + i * (cw + gap), 366 * u)
		card.rotation_degrees = TILTS[i % 4]
		stage.add_child(card)
		cards.append(card)
		_card_rest.append(card.position)

	# --- button
	newspaper_button = make_button("READ ALL ABOUT IT!", "NewspaperButton", Rect2((sw - 440 * u) * 0.5, 644 * u, 440 * u, 62 * u))
	newspaper_button.pivot_offset = newspaper_button.size * 0.5
	newspaper_button.pressed.connect(func() -> void: newspaper_pressed.emit())
	stage.add_child(newspaper_button)

	# --- particles (above the stage, below nothing: purely visual)
	var tex_c: Texture2D = ScreenKit.rect_texture()
	rain = _make_rain(tex_c, 110, false)
	add_child(rain)
	move_child(rain, 1)
	notes = _make_rain(ScreenKit.banknote_texture(), 12, true)
	add_child(notes)
	move_child(notes, 2)
	burst = CPUParticles2D.new()
	burst.name = "BurstConfetti"
	burst.texture = tex_c
	burst.amount = 90
	burst.lifetime = 2.6
	burst.one_shot = true
	burst.explosiveness = 1.0
	burst.emitting = false
	burst.position = stage.position + Vector2(sw * 0.5, 120 * u)
	burst.direction = Vector2(0, -1)
	burst.spread = 75.0
	burst.gravity = Vector2(0, 900.0 * u)
	burst.initial_velocity_min = 380.0 * u
	burst.initial_velocity_max = 880.0 * u
	burst.angular_velocity_min = -540.0
	burst.angular_velocity_max = 540.0
	burst.scale_amount_min = 0.9 * u
	burst.scale_amount_max = 1.6 * u
	burst.color_initial_ramp = _confetti_ramp()
	burst.damping_min = 40.0
	burst.damping_max = 90.0
	add_child(burst)


class BurstArt extends Control:
	var unit: float = 1.0

	func _draw() -> void:
		var c: Vector2 = size * 0.5
		var spikes: int = 26
		for layer: int in 2:
			var pts: PackedVector2Array = PackedVector2Array()
			var k: float = 1.0 if layer == 0 else 0.80
			for i: int in spikes * 2:
				var a: float = i * PI / spikes
				var rr: float = 1.0 if i % 2 == 0 else 0.80
				if i % 4 == 0:
					rr = 1.08
				pts.append(c + Vector2(cos(a) * size.x * 0.5, sin(a) * size.y * 0.5) * rr * k)
			draw_colored_polygon(pts, ScreenKit.GOLD if layer == 0 else ScreenKit.RED)
			var closed: PackedVector2Array = pts.duplicate()
			closed.append(pts[0])
			draw_polyline(closed, ScreenKit.NAVY, 5.0 * unit, true)


class LootPanelBG extends Control:
	var unit: float = 1.0

	func _draw() -> void:
		var sb: StyleBoxFlat = StyleBoxFlat.new()
		sb.bg_color = ScreenKit.NAVY
		sb.set_corner_radius_all(int(18 * unit))
		sb.border_color = ScreenKit.GOLD
		sb.set_border_width_all(int(6 * unit))
		sb.shadow_color = Color(0, 0, 0, 0.5)
		sb.shadow_size = int(14 * unit)
		sb.shadow_offset = Vector2(0, 8 * unit)
		draw_style_box(sb, Rect2(Vector2.ZERO, size))
		var inner: StyleBoxFlat = StyleBoxFlat.new()
		inner.bg_color = Color(0, 0, 0, 0)
		inner.set_corner_radius_all(int(12 * unit))
		inner.border_color = Color(0.96, 0.72, 0.0, 0.35)
		inner.set_border_width_all(int(2 * unit))
		draw_style_box(inner, Rect2(Vector2.ONE * 10.0 * unit, size - Vector2.ONE * 20.0 * unit))


func _confetti_ramp() -> Gradient:
	var g: Gradient = Gradient.new()
	g.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	var cols: Array[Color] = [ScreenKit.GOLD, ScreenKit.RED, ScreenKit.CREAM, Color("3a86ff"), Color("52b788"), Color("ff8fb1"), Color("9d4edd")]
	var offs: PackedFloat32Array = PackedFloat32Array()
	var cs: PackedColorArray = PackedColorArray()
	for i: int in cols.size():
		offs.append(float(i) / cols.size())
		cs.append(cols[i])
	g.offsets = offs
	g.colors = cs
	return g


func _make_rain(tex: Texture2D, amount: int, is_note: bool) -> CPUParticles2D:
	var p: CPUParticles2D = CPUParticles2D.new()
	p.name = "Banknotes" if is_note else "Confetti"
	p.texture = tex
	p.amount = amount
	p.lifetime = 5.5 if is_note else 4.6
	p.preprocess = 0.0
	p.emitting = false
	p.position = Vector2(size.x * 0.5, -30 * u)
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(size.x * 0.5, 4.0)
	p.direction = Vector2(0.15, 1)
	p.spread = 18.0
	p.gravity = Vector2(0, (150.0 if is_note else 260.0) * u)
	p.initial_velocity_min = 30.0 * u
	p.initial_velocity_max = 110.0 * u
	p.angular_velocity_min = -300.0
	p.angular_velocity_max = 300.0
	p.angle_min = 0.0
	p.angle_max = 360.0
	p.scale_amount_min = (0.7 if is_note else 0.9) * u
	p.scale_amount_max = (1.0 if is_note else 1.9) * u
	if not is_note:
		p.color_initial_ramp = _confetti_ramp()
	return p


func _make_chip(icon_name: String, caption: String, value: String, csize: Vector2) -> Control:
	var c: Control = Control.new()
	c.size = csize
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg: ChipBG = ChipBG.new()
	bg.size = csize
	bg.unit = u
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(bg)
	var ic: TextureRect = TextureRect.new()
	ic.texture = load("res://ui_theme/icons/%s.svg" % icon_name) as Texture2D
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.size = Vector2(26, 26) * u
	ic.position = Vector2(8 * u, (csize.y - 26 * u) * 0.5)
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(ic)
	c.add_child(ScreenKit.label(caption, ScreenKit.nunito(900), Color("9fb0e0"), Vector2(40 * u, 2 * u), Vector2(csize.x * 0.5 - 20 * u, csize.y - 4 * u), int(13 * u), 7, HORIZONTAL_ALIGNMENT_LEFT))
	c.add_child(ScreenKit.shout(value, ScreenKit.bangers(), ScreenKit.CREAM, Vector2(csize.x * 0.5, 0), Vector2(csize.x * 0.5 - 12 * u, csize.y), int(26 * u), ScreenKit.NAVY, 0, HORIZONTAL_ALIGNMENT_RIGHT))
	return c


class ChipBG extends Control:
	var unit: float = 1.0

	func _draw() -> void:
		var sb: StyleBoxFlat = StyleBoxFlat.new()
		sb.bg_color = Color(0.06, 0.10, 0.23, 0.92)
		sb.set_corner_radius_all(int(size.y * 0.5))
		sb.border_color = Color(0.96, 0.72, 0.0, 0.8)
		sb.set_border_width_all(int(2.5 * unit))
		draw_style_box(sb, Rect2(Vector2.ZERO, size))


func _process(delta: float) -> void:
	super._process(delta)
	if counter != null:
		counter.queue_redraw()


# ------------------------------------------------------------------ animation

func _play() -> void:
	title_group.modulate.a = 0.0
	title_group.scale = Vector2.ONE * 2.6
	sub_label.modulate.a = 0.0
	loot_panel.modulate.a = 0.0
	loot_panel.position.y += 60 * u
	counter.value = 0.0
	for c: Control in chips:
		c.scale = Vector2.ZERO
	for i: int in cards.size():
		cards[i].scale = Vector2.ZERO
		cards[i].modulate.a = 0.0
	newspaper_button.modulate.a = 0.0
	newspaper_button.disabled = true
	var seq: Tween = tw()
	seq.tween_interval(0.25)
	seq.tween_callback(_slam_title)
	seq.tween_interval(0.75)
	seq.tween_callback(_show_loot)
	seq.tween_interval(2.35)
	seq.tween_callback(_show_chips)
	seq.tween_interval(0.55)
	for i: int in cards.size():
		seq.tween_callback(_pop_card.bind(i))
		seq.tween_interval(0.24)
	seq.tween_interval(0.35)
	seq.tween_callback(_show_button)
	seq.tween_interval(0.5)
	seq.tween_callback(finish)


func _start_rain() -> void:
	rain.emitting = true
	notes.emitting = true


func _slam_title() -> void:
	Sfx.play(&"win")
	title_group.modulate.a = 1.0
	var t: Tween = tw()
	t.set_parallel(true)
	t.tween_property(title_group, "scale", Vector2.ONE, 0.26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.chain().tween_callback(func() -> void:
		shake(10.0, 0.35)
		flash(0.55, 0.3)
		burst.emitting = true
		_start_rain())
	var s: Tween = tw()
	s.tween_property(sub_label, "modulate:a", 1.0, 0.4).set_delay(0.45)
	# the burst behind the title slowly turns
	var spin: Tween = tw()
	spin.set_loops()
	title_burst.pivot_offset = title_burst.size * 0.5
	spin.tween_property(title_burst, "scale", Vector2.ONE * 1.04, 1.1).set_trans(Tween.TRANS_SINE)
	spin.tween_property(title_burst, "scale", Vector2.ONE * 0.97, 1.1).set_trans(Tween.TRANS_SINE)


func _show_loot() -> void:
	var t: Tween = tw()
	t.set_parallel(true)
	t.tween_property(loot_panel, "modulate:a", 1.0, 0.25)
	t.tween_property(loot_panel, "position:y", loot_panel.position.y - 60 * u, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var c: Tween = tw()
	c.tween_interval(0.35)
	c.tween_method(_set_count, 0.0, 1.0, 1.75).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	c.tween_callback(_count_done)


func _set_count(k: float) -> void:
	counter.value = float(summary.loot_value) * k
	var tick: int = int(k * 26.0)
	if tick != _last_tick:
		_last_tick = tick
		Sfx.play(&"pickup", -14.0, 0.8 + k * 0.7)


func _count_done() -> void:
	counter.value = float(summary.loot_value)
	loot_panel.pivot_offset = loot_panel.size * 0.5
	var t: Tween = tw()
	t.tween_property(loot_panel, "scale", Vector2.ONE * 1.07, 0.08)
	t.tween_property(loot_panel, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	Sfx.play(&"ui_confirm")
	flash(0.18, 0.2)


func _show_chips() -> void:
	for i: int in chips.size():
		var t: Tween = tw()
		t.tween_property(chips[i], "scale", Vector2.ONE, 0.3).set_delay(i * 0.08).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _pop_card(i: int) -> void:
	var c: CrewCard = cards[i]
	Sfx.play(&"power_ready", -6.0, 0.9 + i * 0.08)
	c.modulate.a = 1.0
	c.rotation_degrees = TILTS[i % 4] + (14.0 if i % 2 == 0 else -14.0)
	var t: Tween = tw()
	t.set_parallel(true)
	t.tween_property(c, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	t.tween_property(c, "rotation_degrees", TILTS[i % 4], 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _show_button() -> void:
	newspaper_button.disabled = false
	newspaper_button.grab_focus()
	var t: Tween = tw()
	t.tween_property(newspaper_button, "modulate:a", 1.0, 0.3)
	_pulse = tw()
	_pulse.set_loops()
	_pulse.tween_property(newspaper_button, "scale", Vector2.ONE * 1.06, 0.55).set_trans(Tween.TRANS_SINE)
	_pulse.tween_property(newspaper_button, "scale", Vector2.ONE, 0.55).set_trans(Tween.TRANS_SINE)


func _apply_final() -> void:
	title_group.modulate.a = 1.0
	title_group.scale = Vector2.ONE
	sub_label.modulate.a = 1.0
	loot_panel.modulate.a = 1.0
	loot_panel.position.y = 196 * u
	loot_panel.scale = Vector2.ONE
	counter.value = float(summary.loot_value)
	for c: Control in chips:
		c.scale = Vector2.ONE
	for i: int in cards.size():
		cards[i].modulate.a = 1.0
		cards[i].scale = Vector2.ONE
		cards[i].rotation_degrees = TILTS[i % 4]
		cards[i].position = _card_rest[i]
	newspaper_button.modulate.a = 1.0
	newspaper_button.scale = Vector2.ONE
	newspaper_button.disabled = false
	newspaper_button.grab_focus.call_deferred()
	if flash_rect != null:
		flash_rect.color.a = 0.0
	# confetti already in the air
	for p: CPUParticles2D in [rain, notes]:
		p.preprocess = 3.0
		p.emitting = true
