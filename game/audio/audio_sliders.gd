class_name AudioSliders
extends VBoxContainer
## Drop-in volume panel for the settings menu: one labelled slider per bus (Master, Music, Sound effects, Voices,
## Ambience, Menus and HUD). Changes apply live and are saved to user://settings.cfg when the slider is released.
## Usage (one line in SettingsMenu._ready, before the Back button): box.add_child(AudioSliders.new())


func _ready() -> void:
	AudioBuses.ensure()
	add_theme_constant_override("separation", 6)
	var title: Label = Label.new()
	title.text = "AUDIO"
	title.theme_type_variation = &"HeaderLabel"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(title)
	for row: Array in AudioBuses.SLIDERS:
		add_child(_row(row[0], row[2]))


func _row(key: String, text: String) -> Control:
	var h: HBoxContainer = HBoxContainer.new()
	h.name = "Row_%s" % key
	var label: Label = Label.new()
	label.text = text
	label.custom_minimum_size = Vector2(150, 0)
	h.add_child(label)
	var s: HSlider = HSlider.new()
	s.name = "Slider"
	s.min_value = 0.0
	s.max_value = 1.0
	s.step = 0.05
	s.value = AudioBuses.get_volume(key)
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.custom_minimum_size = Vector2(180, 0)
	h.add_child(s)
	var pct: Label = Label.new()
	pct.custom_minimum_size = Vector2(48, 0)
	pct.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	pct.text = "%d%%" % roundi(s.value * 100.0)
	h.add_child(pct)
	s.value_changed.connect(func(v: float) -> void:
		AudioBuses.set_volume(key, v, false)
		pct.text = "%d%%" % roundi(v * 100.0)
		# Audible preview on the bus being changed (music and ambience preview themselves).
		if key == "sfx" or key == "voice":
			Sfx.play(&"pickup" if key == "sfx" else &"guard_radio")
		elif key == "ui" or key == "master":
			Sfx.play(&"ui_slider"))
	s.drag_ended.connect(func(_changed: bool) -> void: AudioBuses.save_settings())
	s.focus_exited.connect(AudioBuses.save_settings)
	return h
