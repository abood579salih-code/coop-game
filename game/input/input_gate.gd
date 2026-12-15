class_name InputGate
extends RefCounted
## Who is holding gameplay input right now (pause menu, Controls screen). While anything holds it, GatedPlayerInput
## reports no movement, look or presses, and a mouse click does not grab the mouse back.

static var _holders: Dictionary = {} ## reason -> true


static func hold(reason: StringName) -> void:
	_holders[reason] = true


static func release(reason: StringName) -> void:
	_holders.erase(reason)


static func blocked() -> bool:
	return not _holders.is_empty()


static func clear() -> void:
	_holders.clear()
