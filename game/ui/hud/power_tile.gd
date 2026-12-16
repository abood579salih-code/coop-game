class_name PowerTile
extends Control
## One power slot sticker (HUD_STYLE_V2 5.5): 104 px cream tile rotated a few degrees, gold offset plate behind it, 76 px icon,
## slot_wipe shader over it (radial cooldown with gold sweep hand, ready sheen), whole seconds in Bowlby One, 40 px mouse-glyph
## key cap overlapping the top-left corner. Empty slots are a plain INK_2 tile. No permanent name label: a new power is
## announced through `picked_up` (PromptHud turns it into a toast).

signal picked_up(power_name: String)

const SIZE: float = 104.0
const ICON: float = 76.0
const REST_OFFSET: Vector2 = Vector2(6, 6)
const ACTIVE_OFFSET: Vector2 = Vector2(10, 12)
const LIFT: float = 6.0

var icon: TextureRect
var wipe: ColorRect
var cd_label: Label
var cap: KeyCap
var empty: bool = true
var active: bool = false
var fused: bool = false
var _body: Control
var _offset: Panel
var _face: Panel
var _face_style: StyleBoxFlat
var _offset_style: StyleBoxFlat
var _wipe_mat: ShaderMaterial
var _last_id: StringName = &"-"
var _was_cooling: bool = false
var _was_active: bool = false
var _cooling: bool = false
var _lift: float = 0.0
var _sep: Vector2 = REST_OFFSET
var _flash: Color = Color.TRANSPARENT ## temporary offset-plate colour (ready flash, denied press)
var _flash_left: float = 0.0
var _jitter_t: float = 0.0
var _sheen_tween: Tween
var _shake_tween: Tween


static func make(action: StringName, tilt_deg: float) -> PowerTile:
	var t: PowerTile = PowerTile.new()
	t.custom_minimum_size = Vector2(SIZE, SIZE)
	t.size = Vector2(SIZE, SIZE)
	t.pivot_offset = Vector2(SIZE, SIZE) * 0.5
	t.rotation_degrees = tilt_deg
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t._build(action)
	return t


func _build(action: StringName) -> void:
	_offset_style = StyleBoxFlat.new()
	_offset_style.bg_color = Comic.GOLD
	_offset_style.set_corner_radius_all(10)
	_offset_style.anti_aliasing = true
	_offset = Panel.new()
	_offset.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_offset.add_theme_stylebox_override(&"panel", _offset_style)
	_offset.size = Vector2(SIZE, SIZE)
	add_child(_offset)
	_body = Control.new()
	_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_body.size = Vector2(SIZE, SIZE)
	add_child(_body)
	_face_style = StyleBoxFlat.new()
	_face_style.bg_color = Comic.CREAM
	_face_style.set_border_width_all(4)
	_face_style.border_color = Comic.INK
	_face_style.set_corner_radius_all(10)
	_face_style.anti_aliasing = true
	_face = Panel.new()
	_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face.add_theme_stylebox_override(&"panel", _face_style)
	_face.size = Vector2(SIZE, SIZE)
	_body.add_child(_face)
	icon = TextureRect.new()
	icon.position = Vector2((SIZE - ICON) * 0.5, (SIZE - ICON) * 0.5)
	icon.size = Vector2(ICON, ICON)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_body.add_child(icon)
	wipe = ColorRect.new()
	wipe.position = Vector2(4, 4)
	wipe.size = Vector2(SIZE - 8, SIZE - 8)
	wipe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wipe_mat = Comic.slot_wipe_material()
	wipe.material = _wipe_mat
	wipe.visible = false
	_body.add_child(wipe)
	cd_label = Comic.label(_body, "", &"TNumeral40")
	cd_label.size = Vector2(SIZE, SIZE)
	cd_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cd_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cd_label.visible = false
	cap = KeyCap.make(action, 20)
	cap.position = Vector2(-12, -12)
	add_child(cap)
	_apply_state()


## data: {id, cd (s left), cd_total, active, active_left, fusion_name ("" if not a fusion tile), icon (override name)}
func set_data(data: Dictionary, action: StringName, _delta: float) -> void:
	cap.set_action(action)
	var id: StringName = StringName(data.get("id", &""))
	fused = String(data.get("fusion_name", "")) != ""
	var shown_id: StringName = StringName("fusion:" + String(data["fusion_name"])) if fused else id
	empty = id == &"" and not fused
	active = bool(data.get("active", false))
	if shown_id != _last_id:
		if not empty and _last_id != &"-":
			Comic.punch(self)
			picked_up.emit(String(data.get("name", "")))
		_last_id = shown_id
		var icon_name: String = String(data.get("icon", "fusion" if fused else String(id)))
		icon.texture = Comic.icon("power_" + icon_name) if not fused and icon_name != "fusion" else Comic.icon("fusion")
	icon.visible = not empty
	var cd: float = float(data.get("cd", 0.0))
	var total: float = maxf(float(data.get("cd_total", cd)), 0.01)
	var cooling: bool = cd > 0.0 and not empty
	var left: float = float(data.get("active_left", 0.0))
	cd_label.visible = cooling or (active and left > 0.0)
	if cooling:
		_wipe_mat.set_shader_parameter(&"charge", clampf(1.0 - cd / total, 0.0, 1.0))
		cd_label.text = "%d" % ceili(cd) if cd >= 3.0 else "%.1f" % cd
		cd_label.add_theme_color_override(&"font_color", Comic.CREAM)
	elif active:
		cd_label.text = "%d" % ceili(left)
		cd_label.add_theme_color_override(&"font_color", Comic.INK)
	if not cooling and not (_sheen_tween != null and _sheen_tween.is_valid()):
		_wipe_mat.set_shader_parameter(&"charge", 1.0)
	if _was_cooling and not cooling and not empty:
		_become_ready()
	_was_cooling = cooling
	wipe.visible = cooling or (_sheen_tween != null and _sheen_tween.is_valid())
	if active != _was_active:
		_was_active = active
		_set_lift(LIFT if active else 0.0)
	_cooling = cooling
	_apply_state()


func _become_ready() -> void:
	Comic.punch(self)
	Sfx.play(&"power_ready", -8.0)
	flash_offset(Comic.CREAM, 0.08)
	if Comic.reduce_motion():
		return
	if _sheen_tween != null and _sheen_tween.is_valid():
		_sheen_tween.kill()
	wipe.visible = true
	_wipe_mat.set_shader_parameter(&"sheen", 0.0)
	_sheen_tween = create_tween()
	_sheen_tween.tween_method(func(v: float) -> void: _wipe_mat.set_shader_parameter(&"sheen", v), 0.0, 1.0, 0.24)
	_sheen_tween.tween_callback(func() -> void: wipe.visible = false)


## Denied press (5.5): 6 px horizontal shake, 3 cycles in 180 ms, offset plate red for 180 ms.
func deny() -> void:
	flash_offset(Comic.RED, 0.18)
	if Comic.reduce_motion():
		return
	if _shake_tween != null and _shake_tween.is_valid():
		_shake_tween.kill()
	var x0: float = position.x
	_shake_tween = create_tween()
	for i: int in 3:
		_shake_tween.tween_property(self, "position:x", x0 + 6.0, 0.03)
		_shake_tween.tween_property(self, "position:x", x0 - 6.0, 0.03)
	_shake_tween.tween_property(self, "position:x", x0, 0.0)


func flash_offset(c: Color, secs: float) -> void:
	_flash = c
	_flash_left = secs
	_apply_state()


func _set_lift(target: float) -> void:
	if Comic.reduce_motion():
		_lift = target
		return
	var tw: Tween = create_tween()
	tw.tween_method(func(v: float) -> void: _lift = v, _lift, target, 0.08)


func _process(delta: float) -> void:
	var want: Vector2 = ACTIVE_OFFSET if active else REST_OFFSET
	if fused and not empty and not Comic.reduce_motion():
		_jitter_t += delta
		want = [REST_OFFSET, Vector2(9, 4), Vector2(4, 8)][int(_jitter_t / 0.08) % 3]
	_sep = want
	if _flash_left > 0.0:
		_flash_left -= delta
		if _flash_left <= 0.0:
			_flash = Color.TRANSPARENT
			_apply_state()
	_body.position = Vector2(0, -_lift)
	_offset.position = _body.position + _sep


func _apply_state() -> void:
	if _offset == null:
		return
	_offset.visible = not empty
	_face_style.bg_color = Comic.INK_2 if empty else Comic.CREAM
	_face_style.set_border_width_all(3 if empty else 4)
	var col: Color = Comic.GOLD
	if _cooling:
		col = Comic.INK_2
	if _flash_left > 0.0:
		col = _flash
	_offset_style.bg_color = col
