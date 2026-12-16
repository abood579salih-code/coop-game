class_name PowerTile
extends Control
## One tilted sticker tile for a power slot (UX_DIRECTION 3.4): 96 px, icon fills it, mouse-glyph tab on the corner,
## radial cooldown wipe with seconds in Bangers, dashed outline with a faint plus when empty, gold border while active.

const SIZE: float = 96.0
const WIPE: Shader = preload("res://ui_theme/shaders/wipe.gdshader")

var icon: TextureRect
var wipe: ColorRect
var cd_label: Label
var name_label: Label
var cap: KeyCap
var empty: bool = true
var active: bool = false
var fused: bool = false
var _wipe_mat: ShaderMaterial
var _name_left: float = 0.0
var _last_id: StringName = &"-"
var _was_cooling: bool = false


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
	icon = TextureRect.new()
	icon.position = Vector2(8, 8)
	icon.size = Vector2(SIZE - 20, SIZE - 20)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(icon)
	wipe = ColorRect.new()
	wipe.position = Vector2(4, 4)
	wipe.size = Vector2(SIZE - 11, SIZE - 11)
	wipe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wipe_mat = ShaderMaterial.new()
	_wipe_mat.shader = WIPE
	wipe.material = _wipe_mat
	wipe.visible = false
	add_child(wipe)
	cd_label = Comic.label(self, "", &"HudCooldown")
	cd_label.size = Vector2(SIZE, SIZE)
	cd_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cd_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cd_label.visible = false
	cap = KeyCap.make(action, 20)
	cap.position = Vector2(-10, -16)
	add_child(cap)
	name_label = Comic.label(self, "", &"HudNameplate")
	name_label.position = Vector2(0, SIZE + 4)
	name_label.size = Vector2(SIZE, 28)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.visible = false


## data: {id, cd (s left), cd_total, active, active_left, fusion_name ("" if not a fusion tile), icon (override name)}
func set_data(data: Dictionary, action: StringName, delta: float) -> void:
	cap.set_action(action)
	var id: StringName = StringName(data.get("id", &""))
	fused = String(data.get("fusion_name", "")) != ""
	var shown_id: StringName = StringName("fusion:" + String(data["fusion_name"])) if fused else id
	empty = id == &"" and not fused
	active = bool(data.get("active", false))
	if shown_id != _last_id:
		if not empty and _last_id != &"-":
			_name_left = 3.0
			Comic.punch(self)
		_last_id = shown_id
		var icon_name: String = String(data.get("icon", "fusion" if fused else String(id)))
		icon.texture = Comic.icon("power_" + icon_name) if not fused and icon_name != "fusion" else Comic.icon("fusion")
		name_label.text = String(data.get("name", "")).to_upper()
		queue_redraw()
	icon.visible = not empty
	icon.modulate = Color.WHITE
	var cd: float = float(data.get("cd", 0.0))
	var total: float = maxf(float(data.get("cd_total", cd)), 0.01)
	var cooling: bool = cd > 0.0 and not empty
	wipe.visible = cooling
	cd_label.visible = cooling or (active and float(data.get("active_left", 0.0)) > 0.0)
	if cooling:
		_wipe_mat.set_shader_parameter(&"remaining", clampf(cd / total, 0.0, 1.0))
		cd_label.text = "%d" % ceili(cd) if cd >= 10.0 else "%.1f" % cd
		cd_label.modulate = Color.WHITE
	elif active:
		cd_label.text = "%d" % ceili(float(data.get("active_left", 0.0)))
		cd_label.modulate = Comic.GOLD
	if _was_cooling and not cooling and not empty:
		Comic.punch(self)
		Sfx.play(&"power_ready", -8.0)
	_was_cooling = cooling
	if _name_left > 0.0:
		_name_left -= delta
	name_label.visible = _name_left > 0.0 and not empty and not fused # a fusion's name is on the gold banner, not under each tile
	queue_redraw()


func _draw() -> void:
	var r: Rect2 = Rect2(Vector2.ZERO, Vector2(SIZE, SIZE) - Vector2(6, 6))
	draw_rect(Rect2(r.position + Vector2(6, 6), r.size), Comic.INK)
	if empty:
		draw_rect(r, Color(Comic.NAVY, 0.55))
		_dashed_rect(r.grow(-3.0), Color(Comic.CREAM, 0.55))
		var c: Vector2 = r.size * 0.5
		draw_line(c - Vector2(14, 0), c + Vector2(14, 0), Color(Comic.CREAM, 0.4), 5.0)
		draw_line(c - Vector2(0, 14), c + Vector2(0, 14), Color(Comic.CREAM, 0.4), 5.0)
		return
	draw_rect(r, Comic.INK)
	var frame: Color = Comic.GOLD if (active or fused) else Comic.CREAM
	draw_rect(r.grow(-4.0), frame)
	draw_rect(r.grow(-8.0), Comic.NAVY if not fused else Color("2b3f7a"))
	draw_line(Vector2(12, 12), Vector2(r.size.x - 14, 12), Color(1, 1, 1, 0.3), 2.0)


func _dashed_rect(r: Rect2, col: Color) -> void:
	var step: float = 12.0
	var x: float = r.position.x
	while x < r.end.x:
		var x2: float = minf(x + step * 0.55, r.end.x)
		draw_line(Vector2(x, r.position.y), Vector2(x2, r.position.y), col, 3.0)
		draw_line(Vector2(x, r.end.y), Vector2(x2, r.end.y), col, 3.0)
		x += step
	var y: float = r.position.y
	while y < r.end.y:
		var y2: float = minf(y + step * 0.55, r.end.y)
		draw_line(Vector2(r.position.x, y), Vector2(r.position.x, y2), col, 3.0)
		draw_line(Vector2(r.end.x, y), Vector2(r.end.x, y2), col, 3.0)
		y += step
