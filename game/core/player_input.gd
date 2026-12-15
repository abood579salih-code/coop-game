class_name PlayerInput
extends InputSource
## Real devices: keyboard + mouse and gamepad. The only gameplay-adjacent file allowed to call Input.*.

const MOUSE_SENS: float = 0.0025
const STICK_SENS: float = 3.2 ## rad/s at full deflection

var _mouse_delta: Vector2 = Vector2.ZERO
var _stick_delta: Vector2 = Vector2.ZERO


func _ready() -> void:
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		FeelSettings.ensure_loaded()
		var rel: Vector2 = (event as InputEventMouseMotion).relative * MOUSE_SENS * FeelSettings.mouse_sensitivity
		if FeelSettings.invert_y:
			rel.y = -rel.y
		_mouse_delta += rel
	elif event.is_action_pressed(&"ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and event.pressed and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func poll(delta: float) -> void:
	_stick_delta = Input.get_vector(&"look_left", &"look_right", &"look_up", &"look_down") * STICK_SENS * delta


func get_move() -> Vector2:
	return Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")


func get_look_delta() -> Vector2:
	var d: Vector2 = _mouse_delta + _stick_delta
	_mouse_delta = Vector2.ZERO
	_stick_delta = Vector2.ZERO
	return d


func is_pressed(action: StringName) -> bool:
	return Input.is_action_pressed(action)


func just_pressed(action: StringName) -> bool:
	return Input.is_action_just_pressed(action)
