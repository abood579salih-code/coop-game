class_name PhotoMode
extends Node
## HQ photo mode. P toggles it anywhere in HQ. Free camera within 6 m of the player, FOV 20 to 90, roll +-30 degrees.
## Poses 1 to 8, five filters, an optional masthead stamp, saves PNG to user://photos/CAPERS_YYYY-MM-DD_HHMMSS.png and
## keeps the last 12 paths for the Break Room corkboard.
## Controls: P toggle | WASD + Q/E... see CONTROLS below | mouse look | wheel FOV | 1-8 pose | F filter | G stamp | T look at camera | Enter or Space shoot.
## CONTROLS: W/A/S/D move, R/F up and down, Z/X roll, wheel zoom (FOV), mouse look (hold right mouse), 1-8 pose,
## V cycle filter, G stamp on/off, T look-at-camera, Enter or Space take the photo, P leave.

signal toggled(on: bool)
signal photo_saved(path: String)
signal pose_changed(index: int)

const RADIUS: float = 6.0
const FOV_MIN: float = 20.0
const FOV_MAX: float = 90.0
const ROLL_MAX: float = 30.0
const KEEP: int = 12
const DIR: String = "user://photos"
const FILTERS: Array[String] = ["None", "Newsprint", "Mugshot", "Instant", "Night Edition"]
## pose key 1..8 -> {name, clip (existing crew animation), hold: freeze the clip at this fraction of its length (-1 loops), drop: model sinks by this many metres}
const POSES: Array[Dictionary] = [
	{"name": "Hero landing", "clip": "jump", "hold": 0.85, "drop": 0.0},
	{"name": "Arms crossed", "clip": "idle", "hold": -1.0, "drop": 0.0},
	{"name": "Peace sign", "clip": "high_five", "hold": 0.3, "drop": 0.0},
	{"name": "Flex", "clip": "power_up", "hold": 0.6, "drop": 0.0},
	{"name": "Point", "clip": "high_five", "hold": 0.1, "drop": 0.0},
	{"name": "Shrug", "clip": "idle", "hold": -1.0, "drop": 0.0},
	{"name": "Salute", "clip": "high_five", "hold": 0.2, "drop": 0.0},
	{"name": "Sit", "clip": "idle", "hold": -1.0, "drop": 0.45},
]

var active: bool = false
var camera: Camera3D
var filter_index: int = 0
var stamp_on: bool = false
var look_at_camera: bool = false
var pose_index: int = -1
var recent: Array = [] ## newest first, at most KEEP paths
var player_getter: Callable ## returns the local Player (Node3D) or null
var headline_text: String = "CREW CAUGHT POSING"

var _center: Vector3 = Vector3.ZERO
var _yaw: float = 0.0
var _pitch: float = 0.0
var _roll: float = 0.0
var _ui: CanvasLayer
var _filter_rect: ColorRect
var _hints: Label
var _stamp: Control
var _flash: ColorRect
var _prev_camera: Camera3D
var _model: Node3D
var _model_base: Vector3 = Vector3.ZERO
var _anim: AnimationPlayer
var _saving: bool = false


# --- pure maths (tested) ---------------------------------------------------------------------------------------------

## `p` pulled back inside the sphere of `radius` round `center`.
static func clamp_position(center: Vector3, p: Vector3, radius: float = RADIUS) -> Vector3:
	var d: Vector3 = p - center
	return p if d.length() <= radius else center + d.normalized() * radius


static func clamp_fov(fov: float) -> float:
	return clampf(fov, FOV_MIN, FOV_MAX)


static func clamp_roll(deg: float) -> float:
	return clampf(deg, -ROLL_MAX, ROLL_MAX)


static func filename(dt: Dictionary) -> String:
	return "CAPERS_%04d-%02d-%02d_%02d%02d%02d.png" % [dt["year"], dt["month"], dt["day"], dt["hour"], dt["minute"], dt["second"]]


static func date_stamp_text(dt: Dictionary) -> String:
	return "%02d.%02d.%04d" % [dt["day"], dt["month"], dt["year"]]


## New list after pinning `path` (newest first, no duplicates, at most `limit`).
static func push_recent(list: Array, path: String, limit: int = KEEP) -> Array:
	var out: Array = list.duplicate()
	out.erase(path)
	out.push_front(path)
	while out.size() > limit:
		out.pop_back()
	return out


## The newest `limit` CAPERS_*.png files in `dir`, newest first (names sort by time).
static func scan_recent(dir: String = DIR, limit: int = KEEP) -> Array:
	var names: Array = []
	var d: DirAccess = DirAccess.open(dir)
	if d == null:
		return []
	for f: String in d.get_files():
		if f.begins_with("CAPERS_") and f.ends_with(".png"):
			names.append(f)
	names.sort()
	names.reverse()
	var out: Array = []
	for f: String in names.slice(0, limit):
		out.append(dir.path_join(f))
	return out


static func pose_for_key(n: int) -> Dictionary:
	return POSES[clampi(n, 1, POSES.size()) - 1]


# --- toggle -----------------------------------------------------------------------------------------------------------

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	recent = scan_recent()
	_build_ui()


func _build_ui() -> void:
	_ui = CanvasLayer.new()
	_ui.name = "PhotoUi"
	_ui.layer = 20
	_ui.visible = false
	add_child(_ui)
	_filter_rect = ColorRect.new()
	_filter_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_filter_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sm: ShaderMaterial = ShaderMaterial.new()
	sm.shader = load("res://hq/photo_filter.gdshader")
	_filter_rect.material = sm
	_ui.add_child(_filter_rect)
	_stamp = Control.new()
	_stamp.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_stamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stamp.visible = false
	_ui.add_child(_stamp)
	var strip: ColorRect = ColorRect.new()
	strip.color = HqLayout.PALETTE["cream"]
	strip.anchor_right = 1.0
	strip.offset_bottom = 54.0
	_stamp.add_child(strip)
	var red: ColorRect = ColorRect.new()
	red.color = HqLayout.PALETTE["red"]
	red.anchor_right = 1.0
	red.offset_top = 54.0
	red.offset_bottom = 60.0
	_stamp.add_child(red)
	var mast: Label = Label.new()
	mast.text = "THE DAILY CAPER"
	mast.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	mast.offset_bottom = 54.0
	mast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mast.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	mast.add_theme_font_size_override("font_size", 38)
	mast.add_theme_color_override("font_color", HqLayout.PALETTE["ink"])
	_stamp.add_child(mast)
	var head: Label = Label.new()
	head.name = "Headline"
	head.text = headline_text
	head.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	head.offset_top = -120.0
	head.offset_bottom = -50.0
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.add_theme_font_size_override("font_size", 52)
	head.add_theme_color_override("font_color", Color.WHITE)
	head.add_theme_color_override("font_outline_color", HqLayout.PALETTE["ink"])
	head.add_theme_constant_override("outline_size", 12)
	_stamp.add_child(head)
	var date: Label = Label.new()
	date.name = "Date"
	date.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	date.offset_left = -240.0
	date.offset_top = -44.0
	date.offset_right = -18.0
	date.offset_bottom = -12.0
	date.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	date.add_theme_font_size_override("font_size", 22)
	date.add_theme_color_override("font_color", Color.WHITE)
	date.add_theme_color_override("font_outline_color", HqLayout.PALETTE["ink"])
	date.add_theme_constant_override("outline_size", 8)
	_stamp.add_child(date)
	_hints = Label.new()
	_hints.position = Vector2(16, 70)
	_hints.add_theme_font_size_override("font_size", 16)
	_hints.add_theme_color_override("font_color", Color.WHITE)
	_hints.add_theme_color_override("font_outline_color", HqLayout.PALETTE["ink"])
	_hints.add_theme_constant_override("outline_size", 6)
	_ui.add_child(_hints)
	_flash = ColorRect.new()
	_flash.color = Color(1, 1, 1, 0)
	_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(_flash)
	_update_filter()


func toggle() -> void:
	if active:
		_exit()
	else:
		_enter()


func _local_player() -> Node3D:
	return player_getter.call() as Node3D if player_getter.is_valid() else null


func _enter() -> void:
	var cam_parent: Node = get_parent()
	if cam_parent == null or not is_inside_tree():
		return
	var pl: Node3D = _local_player()
	_center = pl.global_position + Vector3(0, 1.4, 0) if pl != null else Vector3(0, 1.4, 0)
	_prev_camera = get_viewport().get_camera_3d()
	camera = Camera3D.new()
	camera.name = "PhotoCamera"
	camera.fov = 60.0
	camera.near = 0.05
	cam_parent.add_child(camera)
	var start: Vector3 = _center + Vector3(0, 0.2, 3.0)
	if _prev_camera != null:
		start = clamp_position(_center, _prev_camera.global_position)
		_yaw = _prev_camera.global_rotation.y
		_pitch = _prev_camera.global_rotation.x
	else:
		_yaw = 0.0
		_pitch = 0.0
	camera.global_position = start
	_roll = 0.0
	_apply_rot()
	camera.make_current()
	active = true
	_ui.visible = true
	InputGate.hold(&"photo_mode")
	_find_model(pl)
	_update_hints()
	toggled.emit(true)


func _exit() -> void:
	active = false
	_ui.visible = false
	InputGate.release(&"photo_mode")
	if _model != null and is_instance_valid(_model):
		_model.position = _model_base
	if _anim != null and is_instance_valid(_anim):
		_anim.speed_scale = 1.0
		_anim.play(&"idle")
	if camera != null:
		camera.queue_free()
		camera = null
	if _prev_camera != null and is_instance_valid(_prev_camera):
		_prev_camera.make_current()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if _prev_camera != null else Input.mouse_mode
	toggled.emit(false)


func _find_model(pl: Node3D) -> void:
	_model = null
	_anim = null
	if pl == null:
		return
	_anim = pl.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if _anim != null:
		_model = _anim.get_parent() as Node3D
		if _model != null:
			_model_base = _model.position


func _apply_rot() -> void:
	camera.global_rotation = Vector3(_pitch, _yaw, deg_to_rad(_roll))


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var k: int = (event as InputEventKey).physical_keycode
		if k == KEY_P:
			toggle()
			get_viewport().set_input_as_handled()
			return
		if not active:
			return
		if k >= KEY_1 and k <= KEY_8:
			set_pose(k - KEY_1 + 1)
		elif k == KEY_V:
			filter_index = (filter_index + 1) % FILTERS.size()
			_update_filter()
		elif k == KEY_G:
			stamp_on = not stamp_on
			_update_filter()
		elif k == KEY_T:
			look_at_camera = not look_at_camera
		elif k == KEY_ENTER or k == KEY_SPACE or k == KEY_KP_ENTER:
			capture()
		get_viewport().set_input_as_handled()
	elif active and event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		var mm: InputEventMouseMotion = event
		_yaw -= mm.relative.x * 0.003
		_pitch = clampf(_pitch - mm.relative.y * 0.003, -1.4, 1.4)
		_apply_rot()
	elif active and event is InputEventMouseButton and event.pressed:
		var mb: InputEventMouseButton = event
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			camera.fov = clamp_fov(camera.fov - 3.0)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			camera.fov = clamp_fov(camera.fov + 3.0)
		_update_hints()


func _process(delta: float) -> void:
	if not active or camera == null:
		return
	var move: Vector3 = Vector3.ZERO
	if Input.is_physical_key_pressed(KEY_W): move.z -= 1.0
	if Input.is_physical_key_pressed(KEY_S): move.z += 1.0
	if Input.is_physical_key_pressed(KEY_A): move.x -= 1.0
	if Input.is_physical_key_pressed(KEY_D): move.x += 1.0
	if Input.is_physical_key_pressed(KEY_R): move.y += 1.0
	if Input.is_physical_key_pressed(KEY_F): move.y -= 1.0
	if move != Vector3.ZERO:
		var speed: float = 3.0 * (2.5 if Input.is_physical_key_pressed(KEY_SHIFT) else 1.0)
		var yawb: Basis = Basis(Vector3.UP, _yaw)
		var fwd: Basis = Basis.from_euler(Vector3(_pitch, _yaw, 0.0))
		var dir: Vector3 = fwd * Vector3(move.x, 0, move.z) + Vector3.UP * move.y
		camera.global_position = clamp_position(_center, camera.global_position + dir * speed * delta)
		yawb = yawb
	var rollv: float = 0.0
	if Input.is_physical_key_pressed(KEY_Z): rollv -= 1.0
	if Input.is_physical_key_pressed(KEY_X): rollv += 1.0
	if rollv != 0.0:
		_roll = clamp_roll(_roll + rollv * 40.0 * delta)
		_apply_rot()
	if look_at_camera and _model != null and is_instance_valid(_model):
		var to: Vector3 = camera.global_position - _model.global_position
		_model.global_rotation.y = atan2(to.x, to.z)


func _update_filter() -> void:
	if _filter_rect == null:
		return
	var sm: ShaderMaterial = _filter_rect.material as ShaderMaterial
	sm.set_shader_parameter("mode", filter_index)
	var vs: Vector2 = Vector2(1280, 720)
	if is_inside_tree():
		vs = get_viewport().get_visible_rect().size
	sm.set_shader_parameter("res", vs)
	_stamp.visible = stamp_on
	var dt: Dictionary = Time.get_datetime_dict_from_system()
	(_stamp.get_node("Date") as Label).text = date_stamp_text(dt)
	(_stamp.get_node("Headline") as Label).text = headline_text.to_upper()
	_update_hints()


func _update_hints() -> void:
	if _hints == null:
		return
	var pn: String = String(POSES[pose_index]["name"]) if pose_index >= 0 else "none"
	_hints.text = "PHOTO MODE   [P] exit   [Enter] shoot   [1-8] pose: %s   [V] filter: %s   [G] stamp: %s   [T] look at camera: %s\nWASD move   R/F up/down   Z/X roll (%+d)   wheel FOV (%d)   hold right mouse: look   %d of %d recent shots pinned" % [
		pn, FILTERS[filter_index], "on" if stamp_on else "off", "on" if look_at_camera else "off", int(_roll), int(camera.fov) if camera != null else 60, recent.size(), KEEP]


# --- poses ----------------------------------------------------------------------------------------------------------

## Play pose 1..8 on the local player's crew model. Uses the existing clips (idle, jump, high_five, power_up);
## the sit pose sinks the model as a fallback. TODO asset: dedicated pose clips (arms crossed, peace, point, shrug, salute, sit).
func set_pose(n: int) -> void:
	pose_index = clampi(n, 1, POSES.size()) - 1
	var p: Dictionary = POSES[pose_index]
	if _anim != null and is_instance_valid(_anim):
		var clip: StringName = StringName(String(p["clip"]))
		if not _anim.has_animation(clip):
			clip = &"idle" if _anim.has_animation(&"idle") else clip
		if _anim.has_animation(clip):
			_anim.play(clip)
			var hold: float = float(p["hold"])
			if hold >= 0.0:
				_anim.seek(_anim.get_animation(clip).length * hold, true)
				_anim.speed_scale = 0.0
			else:
				_anim.speed_scale = 1.0
	if _model != null and is_instance_valid(_model):
		_model.position = _model_base - Vector3(0, float(p["drop"]), 0)
	pose_changed.emit(pose_index)
	_update_hints()


# --- capture ----------------------------------------------------------------------------------------------------------

## Saves the current view (filter and stamp included, hints hidden). Returns the path, "" on failure.
func capture() -> String:
	if _saving or not active:
		return ""
	_saving = true
	var dt: Dictionary = Time.get_datetime_dict_from_system()
	var path: String = DIR.path_join(filename(dt))
	_hints.visible = false
	_flash.color = Color(1, 1, 1, 0)
	await get_tree().process_frame
	await get_tree().process_frame
	var img: Image = get_viewport().get_texture().get_image()
	_hints.visible = true
	DirAccess.make_dir_recursive_absolute(DIR)
	var err: Error = img.save_png(path)
	_saving = false
	if err != OK:
		return ""
	recent = push_recent(recent, path)
	var tw: Tween = create_tween()
	_flash.color = Color(1, 1, 1, 0.9)
	tw.tween_property(_flash, "color:a", 0.0, 0.35)
	_update_hints()
	photo_saved.emit(path)
	return path
