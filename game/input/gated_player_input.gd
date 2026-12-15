class_name GatedPlayerInput
extends PlayerInput
## PlayerInput plus: (1) goes silent while a menu holds InputGate, (2) optional toggle sprint / toggle crouch
## (Bindings.sprint_toggle / crouch_toggle), (3) keeps the mouse free while a menu is open.
## ControlsLayer swaps the local player's PlayerInput for this at runtime; player.gd can also create it directly.

const TOGGLES: Array[StringName] = [&"sprint", &"crouch"]

var _toggled: Dictionary = {} ## action -> bool


func _input(event: InputEvent) -> void:
	if InputGate.blocked():
		_mouse_delta = Vector2.ZERO
		return
	super(event)


func poll(delta: float) -> void:
	if InputGate.blocked():
		_stick_delta = Vector2.ZERO
		return
	super(delta)
	for a: StringName in TOGGLES:
		if _is_toggle(a) and Input.is_action_just_pressed(a):
			_toggled[a] = not bool(_toggled.get(a, false))
	# Sprinting and crouching cancel each other in toggle mode, like most shooters.
	if _is_toggle(&"crouch") and _is_toggle(&"sprint") and Input.is_action_just_pressed(&"sprint"):
		_toggled[&"crouch"] = false
	if _is_toggle(&"sprint") and get_move() == Vector2.ZERO:
		_toggled[&"sprint"] = false


func get_move() -> Vector2:
	return Vector2.ZERO if InputGate.blocked() else super()


func get_look_delta() -> Vector2:
	if InputGate.blocked():
		_mouse_delta = Vector2.ZERO
		_stick_delta = Vector2.ZERO
		return Vector2.ZERO
	return super()


func is_pressed(action: StringName) -> bool:
	if InputGate.blocked():
		return false
	if _is_toggle(action):
		return bool(_toggled.get(action, false))
	return super(action)


func just_pressed(action: StringName) -> bool:
	return false if InputGate.blocked() else super(action)


func _is_toggle(action: StringName) -> bool:
	return (action == &"sprint" and Bindings.sprint_toggle) or (action == &"crouch" and Bindings.crouch_toggle)
