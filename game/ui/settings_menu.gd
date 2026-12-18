class_name SettingsMenu
extends Control
## Settings (reached from the main menu and the pause menu), three tabs: VIDEO (quality preset, vsync, FPS cap, render scale),
## AUDIO (volume sliders) and ACCESSIBILITY (HUD safe area, reduce motion, caption size and background, FPS counter).
## Video changes apply immediately through the Gfx autoload (saved to user://settings.cfg); HUD options go through HudSettings.

signal closed

const AA_LABELS: Dictionary = {"": "Preset default", "none": "Off", "fxaa": "FXAA", "smaa": "SMAA", "taa": "TAA", "fsr2": "FSR 2 (upscaled TAA)", "msaa": "MSAA 2x"}
const UPSCALE_LABELS: Array[String] = ["Preset default", "Off (native)", "Quality (FSR 2, 67%)", "Balanced (FSR 2, 59%)", "Performance (FSR 2, 50%)"]
const SCALE_CHOICES: Array[float] = [0.0, 0.5, 0.67, 0.75, 0.85, 1.0]

var _preset: OptionButton
var _fps: OptionButton
var _scale: OptionButton
var _upscale: OptionButton
var _aa: OptionButton
var _vsync: CheckBox
var _info: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade: ColorRect = ColorRect.new()
	shade.color = Color(0.06, 0.1, 0.23, 0.96)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel: PanelContainer = Comic.panel(&"ComicNavy")
	panel.custom_minimum_size = Vector2(560, 0)
	center.add_child(panel)
	var outer: VBoxContainer = VBoxContainer.new()
	outer.add_theme_constant_override("separation", 12)
	panel.add_child(outer)
	var title: Label = Label.new()
	title.text = "SETTINGS"
	title.theme_type_variation = &"HeaderLabel"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	outer.add_child(title)
	var tabs: HBoxContainer = HBoxContainer.new()
	tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	outer.add_child(tabs)
	var box: VBoxContainer = VBoxContainer.new() # VIDEO page
	box.add_theme_constant_override("separation", 10)
	outer.add_child(box)
	var audio_page: VBoxContainer = VBoxContainer.new()
	audio_page.add_child(AudioSliders.new())
	outer.add_child(audio_page)
	var access_page: VBoxContainer = _build_access()
	outer.add_child(access_page)
	var pages: Array[Control] = [box, audio_page, access_page]
	var tab_buttons: Array[Button] = []
	for i: int in 3:
		var tb: Button = Button.new()
		tb.text = ["VIDEO", "AUDIO", "ACCESSIBILITY"][i]
		tb.theme_type_variation = &"SmallButton"
		tb.toggle_mode = true
		tb.pressed.connect(func() -> void:
			Sfx.play(&"ui_click", -6.0)
			for j: int in 3:
				pages[j].visible = j == i
				tab_buttons[j].button_pressed = j == i)
		tabs.add_child(tb)
		tab_buttons.append(tb)
	tab_buttons[0].button_pressed = true
	audio_page.visible = false
	access_page.visible = false

	_label(box, "Quality preset")
	_preset = OptionButton.new()
	for p: String in Gfx.PRESET_NAMES:
		_preset.add_item(p.capitalize())
	_preset.select(Gfx.PRESET_NAMES.find(Gfx.preset))
	_preset.item_selected.connect(func(_i: int) -> void: _commit())
	box.add_child(_preset)

	_label(box, "Upscaler preset")
	_upscale = OptionButton.new()
	for u: String in UPSCALE_LABELS:
		_upscale.add_item(u)
	_upscale.select(maxi(Gfx.UPSCALE_NAMES.find(Gfx.upscale_preset), 0))
	_upscale.item_selected.connect(func(_i: int) -> void:
		_scale.select(0) # the preset brings its own scale
		_commit())
	box.add_child(_upscale)

	_label(box, "Render scale")
	_scale = OptionButton.new()
	for s: float in SCALE_CHOICES:
		_scale.add_item("Preset default" if s == 0.0 else "%d%%" % roundi(s * 100.0))
	_scale.select(_closest(SCALE_CHOICES, Gfx.render_scale))
	_scale.item_selected.connect(func(_i: int) -> void: _commit())
	box.add_child(_scale)

	_label(box, "Anti-aliasing")
	_aa = OptionButton.new()
	for m: String in Gfx.AA_MODES:
		_aa.add_item(AA_LABELS[m])
	_aa.select(maxi(Gfx.AA_MODES.find(Gfx.aa_mode), 0))
	_aa.item_selected.connect(func(_i: int) -> void: _commit())
	box.add_child(_aa)

	_label(box, "Max FPS")
	_fps = OptionButton.new()
	for f: int in Gfx.FPS_CHOICES:
		_fps.add_item("Uncapped" if f == 0 else str(f))
	_fps.select(maxi(Gfx.FPS_CHOICES.find(Gfx.max_fps), 0))
	_fps.item_selected.connect(func(_i: int) -> void: _commit())
	box.add_child(_fps)

	_vsync = CheckBox.new()
	_vsync.text = "VSync"
	_vsync.button_pressed = Gfx.vsync
	_vsync.toggled.connect(func(_on: bool) -> void: _commit())
	box.add_child(_vsync)

	_info = Label.new()
	_info.theme_type_variation = &"SubtleLabel"
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info.custom_minimum_size = Vector2(400, 0)
	box.add_child(_info)
	_refresh_info()

	var back: Button = Button.new()
	back.text = "Back"
	back.theme_type_variation = &"GhostButton"
	back.pressed.connect(func() -> void:
		Sfx.play(&"ui_back")
		HudSettings.save()
		closed.emit()
		queue_free())
	outer.add_child(back)
	back.grab_focus()


func _commit() -> void:
	Gfx.set_options({
		"preset": Gfx.PRESET_NAMES[_preset.selected],
		"render_scale": SCALE_CHOICES[_scale.selected],
		"max_fps": Gfx.FPS_CHOICES[_fps.selected],
		"aa_mode": Gfx.AA_MODES[_aa.selected],
		"upscale_preset": Gfx.UPSCALE_NAMES[_upscale.selected],
		"vsync": _vsync.button_pressed,
	})
	_refresh_info()


func _refresh_info() -> void:
	var d: Dictionary = Gfx.data()
	var aa: String = "MSAA %dx" % (1 << int(d["msaa"])) if int(d["msaa"]) > 0 else ("TAA" if d["taa"] else ("FXAA" if d["fxaa"] else "no AA"))
	if Gfx.aa_mode != "":
		aa = String(AA_LABELS[Gfx.aa_mode])
	var fx: Array[String] = []
	for key: String in ["ssao", "ssil", "ssr", "glow", "vfog"]:
		if _on(d[key]):
			fx.append(key.to_upper() if key != "vfog" else "volumetric fog")
	_info.text = "%s, up to %d shadowed lights, shadow maps %d. Effects: %s. Takes effect now; a level reload refreshes lights and probes." % [
		aa, int(d["shadow_lights"]), int(d["atlas"]), ", ".join(fx)]


static func _on(v: Variant) -> bool:
	return bool(v) if v is bool else int(v) > 0


static func _closest(values: Array[float], v: float) -> int:
	var best: int = 0
	for i: int in values.size():
		if absf(values[i] - v) < absf(values[best] - v):
			best = i
	return best


func _label(parent: Control, text: String) -> void:
	var l: Label = Label.new()
	l.text = text
	l.theme_type_variation = &"SubtleLabel"
	parent.add_child(l)


func _build_access() -> VBoxContainer:
	HudSettings.ensure_loaded()
	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	_label(v, "HUD safe area")
	var safe: HSlider = HSlider.new()
	safe.min_value = 0.9
	safe.max_value = 1.0
	safe.step = 0.01
	safe.value = HudSettings.safe_area
	safe.value_changed.connect(func(x: float) -> void: HudSettings.safe_area = x)
	v.add_child(safe)
	var motion: CheckBox = CheckBox.new()
	motion.text = "Reduce motion (fades only, no pops or shakes)"
	motion.button_pressed = HudSettings.reduce_motion
	motion.toggled.connect(func(on: bool) -> void: HudSettings.reduce_motion = on)
	v.add_child(motion)
	_label(v, "Caption size")
	var size: OptionButton = OptionButton.new()
	for sc: String in ["100%", "125%", "150%"]:
		size.add_item(sc)
	size.select([1.0, 1.25, 1.5].find(HudSettings.caption_scale) if [1.0, 1.25, 1.5].has(HudSettings.caption_scale) else 0)
	size.item_selected.connect(func(i: int) -> void: HudSettings.caption_scale = [1.0, 1.25, 1.5][i])
	v.add_child(size)
	var bg: CheckBox = CheckBox.new()
	bg.text = "Caption background"
	bg.button_pressed = HudSettings.caption_background
	bg.toggled.connect(func(on: bool) -> void: HudSettings.caption_background = on)
	v.add_child(bg)
	var fps: CheckBox = CheckBox.new()
	fps.text = "Show FPS counter"
	fps.button_pressed = HudSettings.show_fps
	fps.toggled.connect(func(on: bool) -> void: HudSettings.show_fps = on)
	v.add_child(fps)
	return v
