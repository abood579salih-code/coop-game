class_name MutedInput
extends InputSource
## Wraps a player's real InputSource while a gadget panel has focus: the inner source keeps being polled (so a test
## bot's clock keeps running) but the player sees no movement, look or button presses.

var inner: InputSource


func _init(p_inner: InputSource = null) -> void:
	inner = p_inner


func poll(delta: float) -> void:
	if inner != null and is_instance_valid(inner):
		inner.poll(delta)
		inner.get_look_delta() # drain, so the view does not jump when the panel closes
