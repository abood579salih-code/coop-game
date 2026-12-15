class_name TitleScreen
extends Control
## CAPERS title screen: logo sting (~4 s, skippable) -> idle ("PRESS ANY KEY") -> menu (PLAY / SETTINGS / CREDITS / QUIT).
## Everything is built in code (no images): shader sky with comic speed rays and halftone, skyline, searchlights,
## four caped silhouettes on the roof, and the CapersLogo. Foreground is laid out in a 1280x720 stage that is scaled to fit,
## the backdrop always fills the window, so it works at any resolution / aspect.
##
## Hookup: add it, connect play_pressed (-> show your host/join Menu), settings_pressed, credits_pressed, quit_pressed.

signal play_pressed
signal settings_pressed
signal credits_pressed
signal quit_pressed
signal intro_finished  ## the logo sting is done (or skipped) and the screen is idling on "PRESS ANY KEY"

enum State { INTRO, IDLE, MENU }

const STAGE: Vector2 = Vector2(1280.0, 720.0)
const BG_SHADER: Shader = preload("res://cinematics/title/title_bg.gdshader")
const LOGO_SCENE: PackedScene = preload("res://cinematics/title/capers_logo.tscn")
const FONT: Font = preload("res://ui_theme/fonts/Bangers-Regular.ttf")
const NAVY: Color = Color("0f1a3a")
const NAVY_DEEP: Color = Color("070d24")
const GOLD: Color = Color("f5b800")
const RED: Color = Color("e63946")
const CREAM: Color = Color("fff4d6")
const IDLE_LOGO_W: float = 960.0
const IDLE_LOGO_Y: float = 316.0
const MENU_LOGO_W: float = 640.0
const MENU_LOGO_Y: float = 176.0

## Start playing the sting automatically when added to the tree.
@export var autoplay: bool = true
## Standalone preview behaviour (quit button quits the game). Auto-detected: true when this is the running scene.
var standalone: bool = false

var state: State = State.INTRO

var _bg: ColorRect
var _bg_mat: ShaderMaterial
var _world: Control
var _lights: Searchlights
var _skyline: Skyline
var _crew: Crew
var _stage: Control
var _logo: CapersLogo
var _prompt: Label
var _menu: VBoxContainer
var _footer: Label
var _flash: ColorRect
var _buttons: Array[Button] = []
var _shake: float = 0.0
var _t: float = 0.0
var _tweens: Array[Tween] = []
var _hover_tweens: Dictionary = {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_PASS
	standalone = get_tree().current_scene == self
	_build()
	resized.connect(_layout)
	_layout()
	if standalone:
		quit_pressed.connect(func() -> void: get_tree().quit())
	if autoplay:
		play_intro()


## (Re)starts the logo sting from the top.
func play_intro() -> void:
	_kill_tweens()
	state = State.INTRO
	_menu.visible = false
	_prompt.modulate.a = 0.0
	_footer.modulate.a = 0.0
	_set_burst(0.0)
	_place_logo(IDLE_LOGO_W, IDLE_LOGO_Y)
	_logo.play_intro()
	_tween_burst(1.0, 1.8, 0.3)
	_tween_burst(0.55, 1.0, 2.6)
	_lights.intensity = 0.0
	_tween_prop(_lights, "intensity", 1.0, 1.4, 0.2)
	_crew.modulate.a = 0.0
	_tween_prop(_crew, "modulate:a", 1.0, 0.8, 1.2)


## Jump straight to the idle "PRESS ANY KEY" state (what any key does during the sting).
func skip_to_idle() -> void:
	_kill_tweens()
	state = State.IDLE
	_logo.set_settled()
	_place_logo(IDLE_LOGO_W, IDLE_LOGO_Y)
	_menu.visible = false
	_set_burst(0.55)
	_lights.intensity = 1.0
	_crew.modulate.a = 1.0
	_prompt.modulate.a = 1.0
	_footer.modulate.a = 1.0


## Logo shrinks up, buttons pop in. Called by any key from idle.
func enter_menu() -> void:
	if state == State.MENU:
		return
	if state == State.INTRO:
		skip_to_idle()
	_kill_tweens()
	state = State.MENU
	_sfx(&"ui_confirm", 0.0, 1.0)
	var tw: Tween = _new_tween()
	tw.set_parallel(true)
	var target_scale: float = MENU_LOGO_W / CapersLogo.DESIGN_SIZE.x
	tw.tween_property(_logo, "scale", Vector2(target_scale, target_scale), 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_logo, "position:y", MENU_LOGO_Y - CapersLogo.DESIGN_SIZE.y * 0.5, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_prompt, "modulate:a", 0.0, 0.15)
	_menu.visible = true
	for i: int in _buttons.size():
		var b: Button = _buttons[i]
		b.modulate.a = 0.0
		b.position.x = -80.0
		b.rotation_degrees = -6.0
		var bt: Tween = _new_tween()
		bt.tween_interval(0.12 + 0.08 * float(i))
		bt.tween_callback(func() -> void: _sfx(&"ui_hover", -6.0, 1.0 + 0.1 * float(i)))
		bt.set_parallel(true)
		bt.tween_property(b, "modulate:a", 1.0, 0.18)
		bt.tween_property(b, "position:x", 0.0, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		bt.tween_property(b, "rotation_degrees", _button_tilt(i), 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_buttons[0].grab_focus.call_deferred()


## Back from menu to the idle "PRESS ANY KEY" state.
func leave_menu() -> void:
	if state != State.MENU:
		return
	_kill_tweens()
	state = State.IDLE
	var tw: Tween = _new_tween()
	tw.set_parallel(true)
	var s: float = IDLE_LOGO_W / CapersLogo.DESIGN_SIZE.x
	tw.tween_property(_logo, "scale", Vector2(s, s), 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_logo, "position:y", IDLE_LOGO_Y - CapersLogo.DESIGN_SIZE.y * 0.5, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_prompt, "modulate:a", 1.0, 0.3)
	tw.tween_property(_menu, "modulate:a", 0.0, 0.15)
	tw.chain().tween_callback(func() -> void:
		_menu.visible = false
		_menu.modulate.a = 1.0)


func _input(event: InputEvent) -> void:
	var pressed: bool = false
	if event is InputEventKey:
		var k: InputEventKey = event as InputEventKey
		pressed = k.pressed and not k.echo
		if pressed and k.keycode == KEY_ESCAPE and state == State.MENU:
			leave_menu()
			get_viewport().set_input_as_handled()
			return
	elif event is InputEventMouseButton:
		pressed = (event as InputEventMouseButton).pressed
	elif event is InputEventJoypadButton:
		pressed = (event as InputEventJoypadButton).pressed
	if not pressed:
		return
	match state:
		State.INTRO:
			skip_to_idle()
			intro_finished.emit()
			get_viewport().set_input_as_handled()
		State.IDLE:
			enter_menu()
			get_viewport().set_input_as_handled()
		State.MENU:
			pass


func _process(delta: float) -> void:
	_t += delta
	if _shake > 0.01:
		_shake = maxf(0.0, _shake - delta * 34.0)
		_world.position = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * _shake * size.y / 720.0
	elif _world.position != Vector2.ZERO:
		_world.position = Vector2.ZERO
	if state == State.IDLE:
		var blink: float = 0.55 + 0.45 * sin(_t * 4.2)
		_prompt.modulate.a = lerpf(_prompt.modulate.a, blink, minf(1.0, delta * 12.0))
		var ps: float = 1.0 + 0.025 * sin(_t * 4.2)
		_prompt.scale = Vector2(ps, ps)


# ---------------------------------------------------------------- build

func _build() -> void:
	_bg = ColorRect.new()
	_bg.name = "Backdrop"
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bg_mat = ShaderMaterial.new()
	_bg_mat.shader = BG_SHADER
	_bg.material = _bg_mat
	add_child(_bg)
	_world = _full_rect("World")
	add_child(_world)
	_skyline = Skyline.new()
	_skyline.name = "Skyline"
	_setup_layer(_skyline)
	_world.add_child(_skyline)
	_lights = Searchlights.new()
	_lights.name = "Searchlights"
	_setup_layer(_lights)
	var add_mat: CanvasItemMaterial = CanvasItemMaterial.new()
	add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_lights.material = add_mat
	_world.add_child(_lights)
	_crew = Crew.new()
	_crew.name = "Crew"
	_setup_layer(_crew)
	_world.add_child(_crew)
	_stage = Control.new()
	_stage.name = "Stage"
	_stage.size = STAGE
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_world.add_child(_stage)
	_logo = LOGO_SCENE.instantiate() as CapersLogo
	_logo.name = "Logo"
	_stage.add_child(_logo)
	_logo.impact.connect(_on_logo_impact)
	_logo.intro_finished.connect(_on_logo_finished)
	_prompt = Label.new()
	_prompt.name = "PressAnyKey"
	_prompt.text = "PRESS ANY KEY"
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.add_theme_font_override("font", FONT)
	_prompt.add_theme_font_size_override("font_size", 40)
	_prompt.add_theme_color_override("font_color", CREAM)
	_prompt.add_theme_color_override("font_outline_color", NAVY_DEEP)
	_prompt.add_theme_constant_override("outline_size", 12)
	_prompt.add_theme_color_override("font_shadow_color", Color(RED, 1.0))
	_prompt.add_theme_constant_override("shadow_offset_x", 3)
	_prompt.add_theme_constant_override("shadow_offset_y", 4)
	_prompt.position = Vector2(STAGE.x * 0.5 - 300.0, 584.0)
	_prompt.size = Vector2(600.0, 56.0)
	_prompt.pivot_offset = _prompt.size * 0.5
	_prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(_prompt)
	_menu = VBoxContainer.new()
	_menu.name = "Menu"
	_menu.add_theme_constant_override("separation", 16)
	_menu.position = Vector2(STAGE.x * 0.5 - 200.0, 322.0)
	_menu.size = Vector2(400.0, 300.0)
	_menu.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(_menu)
	_add_button("PlayButton", "PLAY", 0, play_pressed)
	_add_button("SettingsButton", "SETTINGS", 1, settings_pressed)
	_add_button("CreditsButton", "CREDITS", 2, credits_pressed)
	_add_button("QuitButton", "QUIT", 3, quit_pressed)
	_footer = Label.new()
	_footer.name = "Footer"
	_footer.text = "1-4 HEROES  ·  ONLINE CO-OP  ·  NO CAPES WERE HARMED"
	_footer.add_theme_font_override("font", FONT)
	_footer.add_theme_font_size_override("font_size", 22)
	_footer.add_theme_color_override("font_color", Color(CREAM, 0.75))
	_footer.add_theme_color_override("font_outline_color", NAVY_DEEP)
	_footer.add_theme_constant_override("outline_size", 6)
	_footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_footer.position = Vector2(STAGE.x * 0.5 - 400.0, 676.0)
	_footer.size = Vector2(800.0, 30.0)
	_footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(_footer)
	_flash = ColorRect.new()
	_flash.name = "Flash"
	_flash.color = Color(1, 1, 1, 0)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_flash)


func _full_rect(n: String) -> Control:
	var c: Control = Control.new()
	c.name = n
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return c


func _setup_layer(c: Control) -> void:
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _button_tilt(i: int) -> float:
	return [-1.2, 0.9, -0.7, 1.1][i]


func _add_button(node_name: String, text: String, idx: int, sig: Signal) -> void:
	var b: Button = Button.new()
	b.name = node_name
	b.text = text
	b.custom_minimum_size = Vector2(400.0, 70.0 if idx == 0 else 62.0)
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font", FONT)
	b.add_theme_font_size_override("font_size", 44 if idx == 0 else 36)
	var bg: Color = GOLD if idx == 0 else (RED if idx == 3 else Color("1a2a66"))
	var fg: Color = NAVY_DEEP if idx == 0 else CREAM
	var rim: Color = CREAM if idx != 0 else NAVY_DEEP
	b.add_theme_stylebox_override("normal", _btn_style(bg, rim, false))
	b.add_theme_stylebox_override("hover", _btn_style(bg.lightened(0.18), rim, true))
	b.add_theme_stylebox_override("pressed", _btn_style(bg.darkened(0.15), rim, false))
	b.add_theme_stylebox_override("focus", _btn_style(bg.lightened(0.18), CREAM if idx == 0 else GOLD, true))
	for c: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(c, fg)
	b.rotation_degrees = _button_tilt(idx)
	b.resized.connect(func() -> void: b.pivot_offset = b.size * 0.5)
	b.mouse_entered.connect(func() -> void: b.grab_focus())
	b.focus_entered.connect(func() -> void: _hover_button(b, true))
	b.focus_exited.connect(func() -> void: _hover_button(b, false))
	b.pressed.connect(func() -> void:
		_sfx(&"ui_click", 0.0, 1.0)
		sig.emit())
	_menu.add_child(b)
	_buttons.append(b)


func _btn_style(bg: Color, rim: Color, hot: bool) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_border_width_all(5)
	sb.border_color = NAVY_DEEP if rim == NAVY_DEEP else rim
	sb.set_corner_radius_all(10)
	sb.shadow_color = NAVY_DEEP
	sb.shadow_size = 1
	sb.shadow_offset = Vector2(7.0, 8.0) if hot else Vector2(5.0, 6.0)
	sb.content_margin_top = 2.0
	return sb


func _hover_button(b: Button, on: bool) -> void:
	var old: Tween = _hover_tweens.get(b) as Tween
	if old != null and old.is_valid():
		old.kill()
	var tw: Tween = create_tween()
	_hover_tweens[b] = tw
	tw.set_parallel(true)
	var s: float = 1.07 if on else 1.0
	tw.tween_property(b, "scale", Vector2(s, s), 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if on and state == State.MENU:
		_sfx(&"ui_hover", -8.0, 1.0)


# ---------------------------------------------------------------- layout / helpers

func _layout() -> void:
	if _stage == null:
		return
	var s: float = minf(size.x / STAGE.x, size.y / STAGE.y)
	_stage.scale = Vector2(s, s)
	_stage.position = (size - STAGE * s) * 0.5
	_bg_mat.set_shader_parameter("px_scale", maxf(0.5, size.y / 720.0))
	_bg_mat.set_shader_parameter("aspect", size.x / maxf(size.y, 1.0))
	# burst centre follows the logo (UV space)
	var c: Vector2 = _stage.position + Vector2(STAGE.x * 0.5, IDLE_LOGO_Y) * s
	_bg_mat.set_shader_parameter("burst_center", c / size)
	if state != State.MENU:
		_place_logo(IDLE_LOGO_W, IDLE_LOGO_Y)
	else:
		_place_logo(MENU_LOGO_W, MENU_LOGO_Y)


func _place_logo(width: float, center_y: float) -> void:
	_logo.scale_to(width)
	_logo.position = Vector2(STAGE.x * 0.5, center_y) - CapersLogo.DESIGN_SIZE * 0.5


func _on_logo_impact(strength: float, _pos: Vector2) -> void:
	_shake = maxf(_shake, 16.0 * strength)
	_flash.color.a = 0.22 * strength
	var tw: Tween = create_tween()
	tw.tween_property(_flash, "color:a", 0.0, 0.18)
	_bg_mat.set_shader_parameter("pulse", 1.0)
	var tp: Tween = create_tween()
	tp.tween_method(func(v: float) -> void: _bg_mat.set_shader_parameter("pulse", v), 1.0, 0.0, 0.4)
	_sfx(&"ui_click", 2.0, 0.55 + randf() * 0.1)


func _on_logo_finished() -> void:
	if state == State.INTRO:
		state = State.IDLE
		var tw: Tween = _new_tween()
		tw.tween_property(_prompt, "modulate:a", 1.0, 0.3)
		tw.parallel().tween_property(_footer, "modulate:a", 1.0, 0.6)
		intro_finished.emit()


func _set_burst(v: float) -> void:
	_bg_mat.set_shader_parameter("burst", v)


func _tween_burst(to: float, dur: float, delay: float) -> void:
	var tw: Tween = _new_tween()
	tw.tween_interval(delay)
	tw.tween_method(_set_burst, float(_bg_mat.get_shader_parameter("burst")), to, dur)


func _tween_prop(obj: Object, prop: String, to: Variant, dur: float, delay: float) -> void:
	var tw: Tween = _new_tween()
	tw.tween_interval(delay)
	tw.tween_property(obj, prop, to, dur)


func _new_tween() -> Tween:
	var tw: Tween = create_tween()
	_tweens.append(tw)
	return tw


func _kill_tweens() -> void:
	for tw: Tween in _tweens:
		if tw != null and tw.is_valid():
			tw.kill()
	_tweens.clear()


func _sfx(id: StringName, vol: float, pitch: float) -> void:
	if Sfx.available() and ResourceLoader.exists(Sfx.BASE + String(Sfx.FILES.get(id, "none.ogg"))):
		Sfx.play(id, vol, pitch)


# ---------------------------------------------------------------- backdrop pieces

## Night skyline with a moon, drawn once (cached) and redrawn on resize.
class Skyline extends Control:
	func _init() -> void:
		resized.connect(queue_redraw)

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		var u: float = h / 720.0
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = 77
		# moon with halo
		var mc: Vector2 = Vector2(w * 0.86, h * 0.17)
		for i: int in 6:
			draw_circle(mc, (120.0 - float(i) * 14.0) * u, Color(0.9, 0.85, 0.7, 0.025 + 0.012 * float(i)))
		draw_circle(mc, 40.0 * u, Color("f6ecc8"))
		draw_circle(mc + Vector2(-10.0, -6.0) * u, 8.0 * u, Color("e3d6a8"))
		draw_circle(mc + Vector2(12.0, 10.0) * u, 5.0 * u, Color("e3d6a8"))
		# two building layers
		_layer(rng, u, w, h, h * 0.86, 40.0, 80.0, 190.0, 330.0, Color("1c2356"), Color(0.45, 0.5, 0.9, 0.35), 0.18)
		_layer(rng, u, w, h, h * 0.9, 56.0, 120.0, 110.0, 230.0, Color("0b1031"), Color(1.0, 0.82, 0.35, 0.9), 0.14)
		# dark fade under the prompt / buttons for legibility
		draw_polygon(PackedVector2Array([Vector2(0, h * 0.55), Vector2(w, h * 0.55), Vector2(w, h * 0.905), Vector2(0, h * 0.905)]),
				PackedColorArray([Color(0.02, 0.03, 0.1, 0.0), Color(0.02, 0.03, 0.1, 0.0), Color(0.02, 0.03, 0.1, 0.55), Color(0.02, 0.03, 0.1, 0.55)]))
		# foreground rooftop ledge
		draw_rect(Rect2(-20.0, h * 0.905, w + 40.0, h), Color("050818"))
		draw_rect(Rect2(-20.0, h * 0.905, w + 40.0, 4.0 * u), Color("33408f"))
		draw_rect(Rect2(-20.0, h * 0.905 + 4.0 * u, w + 40.0, 3.0 * u), Color("0e1540"))

	func _layer(rng: RandomNumberGenerator, u: float, w: float, h: float, base: float, wmin: float, wmax: float,
			hmin: float, hmax: float, col: Color, win_col: Color, lit_chance: float) -> void:
		var x: float = -30.0
		while x < w + 30.0:
			var bw: float = rng.randf_range(wmin, wmax) * u
			var bh: float = rng.randf_range(hmin, hmax) * u
			var top: float = base - bh
			draw_rect(Rect2(x, top, bw, base - top + 4.0), col)
			# roof details
			var roll: float = rng.randf()
			if roll < 0.25:
				draw_rect(Rect2(x + bw * 0.5 - 1.5 * u, top - 34.0 * u, 3.0 * u, 34.0 * u), col)
			elif roll < 0.4:
				draw_rect(Rect2(x + bw * 0.2, top - 16.0 * u, bw * 0.25, 16.0 * u), col)
				draw_rect(Rect2(x + bw * 0.2 + 2.0 * u, top - 28.0 * u, bw * 0.25 - 4.0 * u, 12.0 * u), col)
			# windows
			var wx: float = x + 8.0 * u
			while wx + 6.0 * u < x + bw - 6.0 * u:
				var wy: float = top + 10.0 * u
				while wy + 8.0 * u < base - 10.0 * u:
					if rng.randf() < lit_chance:
						draw_rect(Rect2(wx, wy, 6.0 * u, 8.0 * u), win_col)
					wy += 17.0 * u
				wx += 14.0 * u
			x += bw + rng.randf_range(0.0, 6.0) * u


## Additive searchlight beams sweeping the sky, plus twinkling stars.
class Searchlights extends Control:
	var intensity: float = 1.0
	var _t: float = 0.0
	var _stars: Array[Vector3] = []

	func _init() -> void:
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = 5
		for i: int in 70:
			_stars.append(Vector3(rng.randf(), rng.randf() * 0.55, rng.randf() * 6.28))

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _ready() -> void:
		set_process(true)

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		var u: float = h / 720.0
		for s: Vector3 in _stars:
			var a: float = 0.25 + 0.35 * (0.5 + 0.5 * sin(_t * 1.7 + s.z))
			draw_circle(Vector2(s.x * w, s.y * h), (1.0 + 0.8 * fmod(s.z, 1.0)) * u, Color(1, 0.95, 0.8, a * intensity))
		_beam(Vector2(w * 0.27, h * 0.9), deg_to_rad(-16.0 + 20.0 * sin(_t * 0.55)), 1.0, u)
		_beam(Vector2(w * 0.73, h * 0.9), deg_to_rad(14.0 + 20.0 * sin(_t * 0.47 + 2.0)), 1.0, u)
		_beam(Vector2(w * 0.5, h * 0.9), deg_to_rad(-26.0 * sin(_t * 0.38 + 1.0)), 0.55, u)

	func _beam(origin: Vector2, ang: float, k: float, u: float) -> void:
		var dir: Vector2 = Vector2(sin(ang), -cos(ang))
		var perp: Vector2 = Vector2(-dir.y, dir.x)
		var length: float = size.y * 1.1
		var tip_w: float = 120.0 * u
		var base_w: float = 10.0 * u
		var a: float = 0.20 * k * intensity
		var pts: PackedVector2Array = PackedVector2Array([
			origin + perp * base_w, origin + dir * length + perp * tip_w,
			origin + dir * length - perp * tip_w, origin - perp * base_w])
		var cols: PackedColorArray = PackedColorArray([Color(1.0, 0.95, 0.7, a), Color(1.0, 0.95, 0.7, 0.0),
				Color(1.0, 0.95, 0.7, 0.0), Color(1.0, 0.95, 0.7, a)])
		draw_polygon(pts, cols)
		for i: int in 5:
			draw_circle(origin, (22.0 - float(i) * 4.0) * u, Color(1.0, 0.95, 0.75, 0.10 * intensity))


## Four caped silhouettes on the rooftop: the Big Guy, the Menace, the Professional and the Showoff.
class Crew extends Control:
	var _t: float = 0.0

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _ready() -> void:
		set_process(true)

	func _draw() -> void:
		var w: float = size.x
		var u: float = size.y / 720.0
		var base_y: float = size.y * 0.908
		var spots: Array[float] = [0.06, 0.135, 0.865, 0.94]
		var kinds: Array[int] = [0, 2, 3, 1]
		for i: int in 4:
			_hero(Vector2(w * spots[i], base_y), kinds[i], u * 1.15, 1.0 if i < 2 else -1.0, float(i))

	func _hero(b: Vector2, kind: int, s: float, facing: float, seed_v: float) -> void:
		var ink: Color = Color("04071a")
		var rim: Color = Color(1.0, 0.8, 0.3, 0.55)
		var flap: float = sin(_t * 2.6 + seed_v * 1.7)
		var leg_h: float = 34.0
		var torso_h: float = 46.0
		var sh_w: float = 17.0
		var head_r: float = 11.0
		var cape_len: float = 60.0
		var cape_col: Color = RED_CAPE
		match kind:
			0:
				sh_w = 28.0; torso_h = 50.0; head_r = 11.0; cape_len = 0.0; leg_h = 32.0
			1:
				sh_w = 15.0; torso_h = 58.0; leg_h = 40.0; cape_len = 86.0; head_r = 10.0
			2:
				sh_w = 17.0; torso_h = 48.0; cape_len = 44.0
			3:
				sh_w = 18.0; torso_h = 46.0; cape_len = 84.0; head_r = 12.0
		var hip: Vector2 = b + Vector2(0.0, -leg_h * s)
		var neck: Vector2 = hip + Vector2(0.0, -torso_h * s)
		# cape (behind, streaming away from facing)
		if cape_len > 0.0:
			var cx: float = -facing
			var sway: float = (14.0 + 10.0 * flap) * s
			var cape: PackedVector2Array = PackedVector2Array([
				neck + Vector2(-cx * sh_w * 0.7 * s, 4.0 * s), neck + Vector2(cx * sh_w * 0.7 * s, 4.0 * s),
				neck + Vector2(cx * (cape_len * 0.6 * s + sway), cape_len * 0.55 * s),
				hip + Vector2(cx * (cape_len * 0.8 * s + sway * 1.5), 14.0 * s),
				hip + Vector2(cx * 2.0 * s, 16.0 * s)])
			draw_colored_polygon(cape, cape_col)
		# legs
		var lw: float = (10.0 if kind != 0 else 15.0) * s
		draw_rect(Rect2(b.x - lw * 1.05, hip.y, lw, leg_h * s), ink)
		draw_rect(Rect2(b.x + lw * 0.05, hip.y, lw, leg_h * s), ink)
		# torso (trapezoid, wide shoulders)
		var torso: PackedVector2Array = PackedVector2Array([
			hip + Vector2(-sh_w * 0.55 * s, 0.0), hip + Vector2(sh_w * 0.55 * s, 0.0),
			neck + Vector2(sh_w * s, 0.0), neck + Vector2(-sh_w * s, 0.0)])
		draw_colored_polygon(torso, ink)
		# head
		var hc: Vector2 = neck + Vector2(0.0, -head_r * s * 0.9)
		draw_circle(hc, head_r * s, ink)
		draw_polyline(PackedVector2Array([hc + Vector2(-head_r * 0.8, -head_r * 0.6) * s, hc + Vector2(0.0, -head_r) * s, hc + Vector2(head_r * 0.8, -head_r * 0.6) * s]), rim, 1.5 * s, true)
		# mask eyes
		for e: float in [-1.0, 1.0]:
			draw_rect(Rect2(hc.x + e * head_r * 0.42 * s - 2.2 * s + facing * 2.0 * s, hc.y - 1.5 * s, 4.4 * s, 2.6 * s), CREAM)
		# arms and props
		match kind:
			0:  # hands on hips
				for e: float in [-1.0, 1.0]:
					var arm: PackedVector2Array = PackedVector2Array([
						neck + Vector2(e * sh_w * s, 0.0), neck + Vector2(e * (sh_w + 12.0) * s, 10.0 * s),
						hip + Vector2(e * (sh_w * 0.7 + 8.0) * s, 2.0 * s), hip + Vector2(e * sh_w * 0.4 * s, 0.0)])
					draw_colored_polygon(arm, ink)
			1:  # hood point + folded arms
				draw_colored_polygon(PackedVector2Array([hc + Vector2(-head_r * 0.9, -2.0) * s, hc + Vector2(0.0, -head_r * 2.0) * s, hc + Vector2(head_r * 0.9, -2.0) * s]), ink)
				draw_rect(Rect2(b.x - sh_w * s, neck.y + 12.0 * s, sh_w * 2.0 * s, 8.0 * s), ink)
			2:  # briefcase
				var hand: Vector2 = hip + Vector2(facing * (sh_w + 4.0) * s, 6.0 * s)
				draw_line(neck + Vector2(facing * sh_w * s, 2.0 * s), hand, ink, 7.0 * s, true)
				draw_rect(Rect2(hand.x - 11.0 * s, hand.y, 22.0 * s, 17.0 * s), ink)
				draw_rect(Rect2(hand.x - 11.0 * s, hand.y, 22.0 * s, 2.0 * s), rim)
			3:  # arm up, victory pose
				var hand2: Vector2 = neck + Vector2(facing * 30.0 * s, -34.0 * s - 4.0 * s * flap)
				draw_line(neck + Vector2(facing * sh_w * 0.9 * s, 2.0 * s), hand2, ink, 8.0 * s, true)
				draw_circle(hand2, 5.5 * s, ink)
				draw_line(neck + Vector2(-facing * sh_w * s, 2.0 * s), neck + Vector2(-facing * 28.0 * s, 28.0 * s), ink, 8.0 * s, true)
				# sparkle
				var sp: Vector2 = hand2 + Vector2(0.0, -16.0 * s)
				var sa: float = 0.5 + 0.5 * sin(_t * 5.0 + seed_v)
				draw_line(sp + Vector2(-7.0, 0.0) * s, sp + Vector2(7.0, 0.0) * s, Color(1, 0.95, 0.6, sa), 2.0 * s, true)
				draw_line(sp + Vector2(0.0, -7.0) * s, sp + Vector2(0.0, 7.0) * s, Color(1, 0.95, 0.6, sa), 2.0 * s, true)

	const RED_CAPE: Color = Color("5c1226")
