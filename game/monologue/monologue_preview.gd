extends Control
## Standalone preview of THE MONOLOGUE, no network, no level. Keys: 1/2/3 pick, TAB swap between the caught hero's
## view and a teammate's view, V cycle villain, I toggle Insomniac, B toggle Vain, R rescue.
## Screenshots: xvfb-run -a godot --path game --rendering-driver opengl3 --resolution 1280x720 res://monologue/monologue_preview.tscn -- --shots=/abs/dir

var _m: Monologue
var _stage: MonologueStage
var _strip: MonologueStrip
var _villains: Array = []
var _vi: int = 0
var _traits: Array = []
var _status: Label
var _shots_dir: String = ""


func _ready() -> void:
	theme = load("res://ui_theme/capers_theme.tres") as Theme
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			_shots_dir = a.substr(8)
	_villains = MonologueData.villain_ids()
	var bg: ColorRect = ColorRect.new()
	bg.color = Color("3a4a6b")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var floor_r: ColorRect = ColorRect.new()
	floor_r.color = Color("22304f")
	floor_r.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	floor_r.offset_top = -260
	add_child(floor_r)
	_status = Label.new()
	_status.theme_type_variation = &"SubtleLabel"
	_status.position = Vector2(16, 690)
	add_child(_status)
	_m = Monologue.new()
	_m.auto_ui = false
	_m.outcome = func(pid: int, reason: String) -> void: _status.text = "OUTCOME for peer %d: %s (would call player.knock_out())" % [pid, reason]
	add_child(_m)
	_m.ended.connect(func(_p: int, r: String) -> void: print("ended: ", r))
	_begin()
	if _shots_dir != "":
		_run_shots()


func _begin() -> void:
	for n: Node in [_stage, _strip]:
		if n != null:
			n.queue_free()
	_stage = MonologueStage.new()
	_stage.bind(_m)
	add_child(_stage)
	_strip = MonologueStrip.new()
	_strip.bind(_m)
	add_child(_strip)
	_strip.visible = false
	_m.start(1, _villains[_vi], _traits)


func _unhandled_input(event: InputEvent) -> void:
	var k: InputEventKey = event as InputEventKey
	if k == null or not k.pressed or k.echo:
		return
	match k.keycode:
		KEY_TAB:
			_stage.visible = not _stage.visible
			_strip.visible = not _stage.visible
		KEY_V:
			_m.stop("stopped")
			_vi = (_vi + 1) % _villains.size()
			_begin()
		KEY_I:
			_toggle_trait("insomniac")
		KEY_B:
			_toggle_trait("vain")
		KEY_R:
			_m.rescue(2)
		KEY_ENTER:
			if not _m.active:
				_begin()


func _toggle_trait(t: String) -> void:
	if _traits.has(t):
		_traits.erase(t)
	else:
		_traits.append(t)
	_m.stop("stopped")
	_begin()


func _run_shots() -> void:
	DirAccess.make_dir_recursive_absolute(_shots_dir)
	await get_tree().create_timer(1.3).timeout
	await _shot("stage_choices")
	# pick the GREAT option (find it by text; the preview peeks at the data)
	var cs: Array = MonologueData.villain(_villains[_vi]).get("choices", [])
	var slot: int = 0
	for i: int in _m.options.size():
		for c: Dictionary in cs:
			if c.get("great", "") == _m.options[i]:
				slot = i
	_m.submit_pick(slot)
	await get_tree().create_timer(0.5).timeout
	await _shot("stage_flattered")
	_stage.visible = false
	_strip.visible = true
	await get_tree().create_timer(0.3).timeout
	await _shot("teammate_strip")
	_stage.visible = true
	_strip.visible = false
	# let him run out of patience for the finale shot
	_m._meter.patience = 1.0
	await get_tree().create_timer(1.2).timeout
	await _shot("stage_finale")
	get_tree().quit()


func _shot(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_shots_dir, shot_name])
