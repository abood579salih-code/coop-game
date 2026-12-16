class_name EndScreenBase
extends Control
## Shared plumbing for the three end screens: a 16:9 "stage" fitted inside whatever window size you have (backdrop fills the rest),
## one resolution scale `u` (1.0 = 1280x720) so text stays sharp at 1080p/1440p, tween bookkeeping, screen shake, white flash,
## click-to-skip, and a self-demo when the scene is run on its own.

signal animation_finished

var summary: RunSummary
var stage: Control
var backdrop: Control
var flash_rect: ColorRect
var u: float = 1.0
var finished: bool = false
var _tweens: Array[Tween] = []
var _shake_t: float = 0.0
var _shake_dur: float = 0.01
var _shake_amp: float = 0.0
var _stage_origin: Vector2 = Vector2.ZERO


func _ready() -> void:
	theme = load(ScreenKit.THEME_PATH) as Theme
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	resized.connect(_on_resized)
	if get_parent() == get_tree().root:
		show_summary.call_deferred(_demo_summary())


## Override: the summary used when the scene runs standalone.
func _demo_summary() -> RunSummary:
	return RunSummary.demo(true)


func show_summary(s: RunSummary) -> void:
	summary = s
	summary.ensure_awards()
	_rebuild(false)


## Jump straight to the finished state (also bound to a click on empty screen).
func skip_to_end() -> void:
	if finished or summary == null:
		return
	_kill_tweens()
	_shake_t = 0.0
	if stage != null:
		stage.position = _stage_origin
	_apply_final()
	finished = true
	animation_finished.emit()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		skip_to_end()


func _on_resized() -> void:
	if summary == null or stage == null:
		return
	var f: Vector2 = _stage_size()
	if absf(f.y / 720.0 - u) > 0.005:
		_rebuild(true)


func _stage_size() -> Vector2:
	var avail: Vector2 = size
	if avail.x < 200.0 or avail.y < 120.0:
		avail = get_viewport_rect().size
	var w: float = minf(avail.x, avail.y * 16.0 / 9.0)
	return Vector2(w, w * 9.0 / 16.0)


func _rebuild(final_state: bool) -> void:
	_kill_tweens()
	for c: Node in get_children():
		c.queue_free()
		remove_child(c)
	finished = false
	var avail: Vector2 = size
	if avail.x < 200.0 or avail.y < 120.0:
		avail = get_viewport_rect().size
	var ss: Vector2 = _stage_size()
	u = maxf(0.3, ss.y / 720.0)
	backdrop = _make_backdrop()
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(backdrop)
	stage = Control.new()
	stage.name = "Stage"
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.size = ss
	stage.position = ((avail - ss) * 0.5).floor()
	_stage_origin = stage.position
	add_child(stage)
	_build_content()
	flash_rect = ColorRect.new()
	flash_rect.name = "Flash"
	flash_rect.color = Color(1, 1, 1, 0)
	flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(flash_rect)
	if final_state:
		_apply_final()
		finished = true
	else:
		_play()


# ---- overridables
func _make_backdrop() -> Control:
	var c: ColorRect = ColorRect.new()
	c.color = ScreenKit.NAVY
	return c


func _build_content() -> void:
	pass


func _play() -> void:
	_apply_final()
	finished = true


func _apply_final() -> void:
	pass


# ---- helpers
func tw() -> Tween:
	var t: Tween = create_tween()
	_tweens.append(t)
	return t


func _kill_tweens() -> void:
	for t: Tween in _tweens:
		if t != null and t.is_valid():
			t.kill()
	_tweens.clear()


func shake(amount: float, duration: float) -> void:
	_shake_amp = amount * u
	_shake_dur = maxf(0.01, duration)
	_shake_t = duration


func flash(strength: float = 0.8, duration: float = 0.3) -> void:
	if flash_rect == null:
		return
	flash_rect.color = Color(1, 1, 1, strength)
	var t: Tween = tw()
	t.tween_property(flash_rect, "color:a", 0.0, duration)


func _process(delta: float) -> void:
	if _shake_t > 0.0 and stage != null:
		_shake_t -= delta
		var k: float = clampf(_shake_t / _shake_dur, 0.0, 1.0)
		stage.position = _stage_origin + Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * _shake_amp * k * k
		if _shake_t <= 0.0:
			stage.position = _stage_origin


func finish() -> void:
	finished = true
	animation_finished.emit()


## Gold (default) or ghost button, sized and fitted for the stage.
func make_button(label_text: String, node_name: String, rect: Rect2, variation: StringName = &"") -> Button:
	var b: Button = Button.new()
	b.name = node_name
	b.text = label_text
	b.position = rect.position
	b.size = rect.size
	b.custom_minimum_size = rect.size
	if variation != &"":
		b.theme_type_variation = variation
	b.add_theme_font_override("font", ScreenKit.bangers())
	var fs: int = int(rect.size.y * 0.52)
	while fs > 10 and ScreenKit.bangers().get_string_size(label_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > rect.size.x - 28.0 * u:
		fs -= 1
	b.add_theme_font_size_override("font_size", fs)
	b.focus_mode = Control.FOCUS_ALL
	return b


func make_label_in_stage(l: Label) -> Label:
	stage.add_child(l)
	return l
