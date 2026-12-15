class_name SettingsMenu
extends Control
## Graphics settings screen (reached from the main menu): quality preset, vsync, FPS cap, render scale.
## Changes apply immediately through the Gfx autoload and are saved to user://settings.cfg.

signal closed

const SCALE_CHOICES: Array[float] = [0.0, 0.5, 0.67, 0.75, 0.85, 1.0]

var _preset: OptionButton
var _fps: OptionButton
var _scale: OptionButton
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
	var panel: PanelContainer = PanelContainer.new()
	panel.custom_minimum_size = Vector2(440, 0)
	center.add_child(panel)
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	var title: Label = Label.new()
	title.text = "GRAPHICS"
	title.theme_type_variation = &"HeaderLabel"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)

	_label(box, "Quality preset")
	_preset = OptionButton.new()
	for p: String in Gfx.PRESET_NAMES:
		_preset.add_item(p.capitalize())
	_preset.select(Gfx.PRESET_NAMES.find(Gfx.preset))
	_preset.item_selected.connect(func(_i: int) -> void: _commit())
	box.add_child(_preset)

	_label(box, "Render scale")
	_scale = OptionButton.new()
	for s: float in SCALE_CHOICES:
		_scale.add_item("Preset default" if s == 0.0 else "%d%%" % roundi(s * 100.0))
	_scale.select(_closest(SCALE_CHOICES, Gfx.render_scale))
	_scale.item_selected.connect(func(_i: int) -> void: _commit())
	box.add_child(_scale)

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

	box.add_child(AudioSliders.new())

	var back: Button = Button.new()
	back.text = "Back"
	back.theme_type_variation = &"GhostButton"
	back.pressed.connect(func() -> void:
		Sfx.play(&"ui_back")
		closed.emit()
		queue_free())
	box.add_child(back)
	back.grab_focus()


func _commit() -> void:
	Gfx.set_options({
		"preset": Gfx.PRESET_NAMES[_preset.selected],
		"render_scale": SCALE_CHOICES[_scale.selected],
		"max_fps": Gfx.FPS_CHOICES[_fps.selected],
		"vsync": _vsync.button_pressed,
	})
	_refresh_info()


func _refresh_info() -> void:
	var d: Dictionary = Gfx.data()
	var aa: String = "MSAA %dx" % (1 << int(d["msaa"])) if int(d["msaa"]) > 0 else ("TAA" if d["taa"] else ("FXAA" if d["fxaa"] else "no AA"))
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
