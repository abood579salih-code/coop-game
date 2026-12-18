class_name CameraWall
extends CanvasLayer
## Owner-only overlay opened by SecurityTerminal: top-down minimap of Level 1 (world x 0..80, z 0..56), the 4 camera spots with their
## 12 m radius, and the guards the host says those cameras see (grey calm, amber suspicious, red hunting). Holds InputGate while open.
## A/D or arrows pick the camera, 1/2/3 spend a pip, E or Esc close. Live video feeds can replace the map later (SubViewports, 320x180).

signal closed
signal spend_pressed(slot: int, cam: int)

const GATE: StringName = &"security_terminal"
const WORLD: Vector2 = Vector2(80.0, 56.0)
const SCALE: float = 10.0 ## px per metre
const COL_CALM: Color = Color(0.6, 0.62, 0.66)
const COL_SUSPECT: Color = Color(1.0, 0.72, 0.15)
const COL_HUNT: Color = Color(0.95, 0.2, 0.2)

var selected: int = 0
var _pips: float = 3.0
var _guards: PackedVector3Array = PackedVector3Array()
var _states: PackedByteArray = PackedByteArray()
var _map: Control


func _init() -> void:
	layer = 36 # above the pause layer (35) so Esc is ours first
	name = "CameraWall"


func _ready() -> void:
	InputGate.hold(GATE)
	add_to_group(&"modal_overlay")
	_map = Control.new()
	_map.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_map.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map.draw.connect(_draw_map)
	add_child(_map)


func _exit_tree() -> void:
	InputGate.release(GATE)


func set_pips(p: float) -> void:
	_pips = p
	if _map != null:
		_map.queue_redraw()


func set_feed(p: float, guard_pos: PackedVector3Array, states: PackedByteArray) -> void:
	_pips = p
	_guards = guard_pos
	_states = states
	if _map != null:
		_map.queue_redraw()


func _input(event: InputEvent) -> void:
	var k: InputEventKey = event as InputEventKey
	if k == null or not k.pressed or k.echo:
		return
	get_viewport().set_input_as_handled()
	match k.physical_keycode:
		KEY_ESCAPE, KEY_E:
			closed.emit()
			queue_free()
		KEY_A, KEY_LEFT:
			selected = (selected + SecurityTerminal.CAM_SPOTS.size() - 1) % SecurityTerminal.CAM_SPOTS.size()
		KEY_D, KEY_RIGHT:
			selected = (selected + 1) % SecurityTerminal.CAM_SPOTS.size()
		KEY_1, KEY_2, KEY_3:
			spend_pressed.emit(int(k.physical_keycode) - KEY_1 + 1, selected)
	_map.queue_redraw()


func _to_map(p: Vector3, origin: Vector2) -> Vector2:
	return origin + Vector2(p.x, p.z) * SCALE


func _draw_map() -> void:
	var vp: Vector2 = _map.size
	_map.draw_rect(Rect2(Vector2.ZERO, vp), Color(0.0, 0.0, 0.0, 0.72))
	var origin: Vector2 = (vp - WORLD * SCALE) * 0.5
	_map.draw_rect(Rect2(origin, WORLD * SCALE), Color(0.07, 0.1, 0.09), true)
	_map.draw_rect(Rect2(origin, WORLD * SCALE), Color(0.3, 0.6, 0.45), false, 2.0)
	var font: Font = ThemeDB.fallback_font
	for i: int in SecurityTerminal.CAM_SPOTS.size():
		var c: Vector2 = _to_map(SecurityTerminal.CAM_SPOTS[i], origin)
		var on: bool = i == selected
		var col: Color = Color(0.3, 0.9, 0.6) if on else Color(0.3, 0.6, 0.45)
		_map.draw_arc(c, SecurityTerminal.RADIUS * SCALE, 0.0, TAU, 48, Color(col, 0.7 if on else 0.35), 2.0 if on else 1.0)
		_map.draw_circle(c, 6.0, col)
		_map.draw_string(font, c + Vector2(10.0, -8.0), SecurityTerminal.CAM_NAMES[i], HORIZONTAL_ALIGNMENT_LEFT, -1.0, 16, col)
	for i: int in _guards.size():
		var st: int = _states[i] if i < _states.size() else 0
		var gc: Color = COL_CALM if st == 0 else (COL_SUSPECT if st == 1 else COL_HUNT)
		_map.draw_circle(_to_map(_guards[i], origin), 5.0, gc)
	# power pips and key hints
	var base: Vector2 = Vector2(origin.x, origin.y + WORLD.y * SCALE + 14.0)
	for i: int in 3:
		var fill: float = clampf(_pips - float(i), 0.0, 1.0)
		var r: Rect2 = Rect2(base + Vector2(float(i) * 34.0, 0.0), Vector2(28.0, 14.0))
		_map.draw_rect(r, Color(0.15, 0.2, 0.18))
		_map.draw_rect(Rect2(r.position, Vector2(r.size.x * fill, r.size.y)), Color(0.3, 0.95, 0.6))
		_map.draw_rect(r, Color(0.3, 0.6, 0.45), false, 1.0)
	_map.draw_string(font, base + Vector2(120.0, 13.0), "[1] Lock door    [2] Loop cameras    [3] PA call", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 18, Color(0.85, 0.95, 0.9))
